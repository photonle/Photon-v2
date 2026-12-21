Photon2.RenderLightProjected = Photon2.RenderLightProjected or {
	---@type PhotonElementProjected
	Active = {}
}

local info, warn = Photon2.Debug.Declare( "PTX" )

local IsValid = IsValid
local RealTime = RealTime

local overlayConVar = GetConVar("ph2_debug_light_overlay")

local strengthConVar = GetConVar( "ph2_ptx_strength" )
local spEnabledConVar = GetConVar( "ph2_ptx_sp_enabled" )
local spEffectsConVar = GetConVar( "ph2_ptx_sp_effects" )
local mpModeConVar = GetConVar( "ph2_ptx_mp_mode" )
local otherStrengthConVar = GetConVar( "ph2_ptx_other_strength" )
local otherModeConVar = GetConVar( "ph2_ptx_other_mode" )
local optimizedDistanceConVar = GetConVar( "ph2_ptx_optimized_distance" )

local alternateActive = {}
local this = Photon2.RenderLightProjected

-- The settings, the policies and the ownership state below are all pushed to the
-- lights when they change. Nothing in this file is polled by a light while it renders.


--[[
		Channel purposes
--]]

-- What a projected light is for comes from the channel of each input that drives it.
-- "Illumination" is real scene lighting, "Effect" is everything else, and "Control"
-- inputs only ever force lights off, so they are never filtered out.
local defaultPurposes = {
	["Emergency.Illuminate"]   = "Illumination",
	["Emergency.SceneForward"] = "Illumination",
	["Emergency.SceneLeft"]    = "Illumination",
	["Emergency.SceneRight"]   = "Illumination",
	["Emergency.SceneRear"]    = "Illumination",
	["Vehicle.Lights"]         = "Illumination",
	["Vehicle.HighBeam"]       = "Illumination",
	["Emergency.Cut"]          = "Control",
}

-- For channels not in the tables, such as virtual ones ("Virtual.SceneLeft+Forward").
local illuminationPatterns = { "Scene", "Illuminat" }

local validPurposes = {
	["Illumination"] = true,
	["Effect"] = true,
	["Control"] = true,
}

-- Registered by other addons through SetChannelPurpose().
this.CustomPurposes = this.CustomPurposes or {}

-- [sequenceId] = purpose
local sequencePurposes = {}

---@param channel string
---@return "Illumination" | "Effect" | "Control"
function Photon2.RenderLightProjected.GetChannelPurpose( channel )
	local purpose = this.CustomPurposes[channel] or defaultPurposes[channel]
	if ( purpose ) then return purpose end
	for i = 1, #illuminationPatterns do
		if ( string.find( channel, illuminationPatterns[i], 1, true ) ) then return "Illumination" end
	end
	return "Effect"
end

-- A sequence name is "<channel>:<mode>/<segment>/<sequence>", for example
-- "Emergency.SceneForward:ON/Takedown/ILLUM", so the channel is everything before the
-- first ":". Called once per input (PhotonElementProjected:AddInput) and cached.
---@param sequenceId string
---@return "Illumination" | "Effect" | "Control"
function Photon2.RenderLightProjected.GetSequencePurpose( sequenceId )
	local purpose = sequencePurposes[sequenceId]
	if ( purpose ) then return purpose end
	local channel = string.match( sequenceId, "^([^:]+):" )
	purpose = this.GetChannelPurpose( channel or sequenceId )
	sequencePurposes[sequenceId] = purpose
	return purpose
end

-- Classifies a channel for the projected light settings, for example an addon's own
-- scene light channel as "Illumination". Applies to inputs added afterwards: a light
-- that is already lit keeps its class until its pattern next starts.
---@param channel string
---@param purpose "Illumination" | "Effect" | "Control"
function Photon2.RenderLightProjected.SetChannelPurpose( channel, purpose )
	if ( not validPurposes[purpose] ) then
		error( "Invalid projected light purpose [" .. tostring( purpose ) .. "] for channel [" .. tostring( channel ) .. "]. Use \"Illumination\", \"Effect\" or \"Control\"." )
	end
	this.CustomPurposes[channel] = purpose
	sequencePurposes = {}
end


--[[
		Settings
--]]

-- What each mode string means. "Optimized" is defined here and by the distance test in
-- refreshPolicy(); change both to change what it does.
local modes = {
	["all"]          = { Draw = true,  AllowEffects = true,  DistanceLimit = false },
	["illumination"] = { Draw = true,  AllowEffects = false, DistanceLimit = false },
	["optimized"]    = { Draw = true,  AllowEffects = false, DistanceLimit = true },
	["off"]          = { Draw = false, AllowEffects = false, DistanceLimit = false },
}

-- Rebuilt whenever a setting changes, and only ever mutated in place.
-- Own / Other: { Scale = number, AllowEffects = boolean, MaxDistanceSqr = number|false }
this.Settings = this.Settings or {
	Version = 0,
	SinglePlayer = false,
	Own = { Scale = 1, AllowEffects = true, MaxDistanceSqr = false },
	Other = { Scale = 1, AllowEffects = true, MaxDistanceSqr = false },
}


--[[
		Policies
--]]

-- A policy is the resolved answer for one controller. Lights hold a direct reference to
-- their controller's policy, so a policy table is created once and only ever mutated.
---@return PhotonProjectedPolicy
local function newPolicy()
	return {
		Scale = 1,
		AllowEffects = true,
		Own = true,
		InRange = true,
		Elements = setmetatable( {}, { __mode = "k" } ),
	}
end

---@type table<Entity, PhotonProjectedPolicy>
this.Policies = this.Policies or setmetatable( {}, { __mode = "k" } )

-- Used by lights without a valid controller (component previews, for example).
---@type PhotonProjectedPolicy
this.LocalPolicy = this.LocalPolicy or newPolicy()

-- The only way a light learns that its effect filter changed. Every write to a
-- policy's AllowEffects goes through here.
---@param policy PhotonProjectedPolicy
---@param allow boolean
local function setAllowEffects( policy, allow )
	if ( policy.AllowEffects == allow ) then return end
	policy.AllowEffects = allow
	for element in pairs( policy.Elements ) do
		element:ApplyEffectFilter()
	end
end


--[[
		Ownership
--]]

-- The controller of the vehicle the local player sits in (driver or passenger), and of
-- the last one they sat in. False when there is none.
this.CurrentController = this.CurrentController or false
this.LastController = this.LastController or false

local function updateLocalVehicle()
	local ply = LocalPlayer()
	if ( not IsValid( ply ) ) then return end
	local seat = ply:GetVehicle()
	local current = IsValid( seat ) and seat:GetPhotonControllerFromAncestor()
	if ( IsValid( current ) ) then
		if ( current ~= this.CurrentController ) then
			info( "Local player is in %s.", tostring( current ) )
		end
		this.CurrentController = current
		this.LastController = current
	else
		if ( this.CurrentController ) then
			info( "Local player left %s.", tostring( this.CurrentController ) )
		end
		this.CurrentController = false
	end
end

--[[
	Hook: Photon2:IsLocalPlayerVehicle( controller, vehicle )
	Realm: client

	Decides if a Photon vehicle counts as the local player's own vehicle for the
	projected light settings. Own vehicles use the "Multiplayer" setting, every other
	vehicle the "Other Players" settings.

	  controller   The vehicle's photon_controller entity.
	  vehicle      The entity the controller is parented to. Can be NULL.

	Return true or false to decide, or nil to leave it to the default rules below.

	Runs about four times a second for each vehicle that has projected lights, not every
	frame. Not called in single player, where every vehicle uses the same settings.
--]]

-- The default rules, in order: the hook; the player sits in it (own); somebody else is
-- driving it (not own); it is the last Photon vehicle the player sat in (own); the
-- player spawned it (own); a CPPI prop protection addon says the player owns it (own).
-- The last vehicle stops being theirs once somebody else drives it or they sit in
-- another one. There is no distance or time limit: a vehicle outside the PVS is already
-- suspended by its controller.
---@param controller Entity
---@return boolean
function Photon2.RenderLightProjected.IsOwnVehicle( controller )
	local vehicle = controller:GetParent()

	local result = hook.Run( "Photon2:IsLocalPlayerVehicle", controller, vehicle )
	if ( result ~= nil ) then return ( result and true ) or false end

	local ply = LocalPlayer()
	if ( not IsValid( ply ) ) then return false end

	if ( controller == this.CurrentController ) then return true end

	-- Bases without GetDriver skip this rule.
	local driver = IsValid( vehicle ) and vehicle.GetDriver and vehicle:GetDriver()
	if ( IsValid( driver ) and ( driver ~= ply ) ) then return false end

	if ( controller == this.LastController ) then return true end

	if ( controller:GetNW2Entity( "Photon2:Spawner" ) == ply ) then return true end

	if ( IsValid( vehicle ) and vehicle.CPPIGetOwner ) then
		local owner = vehicle:CPPIGetOwner()
		if ( owner == ply ) then return true end
	end

	return false
end

---@param controller Entity
---@param policy PhotonProjectedPolicy
---@param quiet? boolean Don't log ownership and range changes (a new policy logs once on its own).
local function refreshPolicy( controller, policy, quiet )
	local settings = this.Settings
	local source

	if ( settings.SinglePlayer ) then
		source = settings.Own
	else
		local own = this.IsOwnVehicle( controller )
		if ( own ~= policy.Own ) then
			policy.Own = own
			if ( not quiet ) then
				info( "%s is now %s.", tostring( controller ), own and "the local player's own vehicle" or "another player's vehicle" )
			end
		end
		source = ( own and settings.Own ) or settings.Other
	end

	local scale = source.Scale
	local maxDistanceSqr = source.MaxDistanceSqr

	if ( ( scale > 0 ) and maxDistanceSqr ) then
		-- "Optimized": a hard cut with hysteresis. Off beyond the distance, back on
		-- inside 90% of it.
		local distanceSqr = EyePos():DistToSqr( controller:GetPos() )
		local inRange
		if ( policy.InRange ) then
			inRange = ( distanceSqr <= maxDistanceSqr )
		else
			inRange = ( distanceSqr <= ( maxDistanceSqr * 0.81 ) )
		end
		if ( inRange ~= policy.InRange ) then
			policy.InRange = inRange
			if ( not quiet ) then
				info( "%s is now %s the optimized distance (%s units).", tostring( controller ), inRange and "within" or "beyond", tostring( math.Round( math.sqrt( distanceSqr ) ) ) )
			end
		end
		if ( not inRange ) then scale = 0 end
	else
		policy.InRange = true
	end

	policy.Scale = scale
	setAllowEffects( policy, source.AllowEffects )
end

-- Returns the policy for a controller, creating it on first use. Called once per light,
-- from PhotonElementProjected:Initialize().
---@param controller? Entity
---@return PhotonProjectedPolicy
function Photon2.RenderLightProjected.GetControllerPolicy( controller )
	if ( not IsValid( controller ) ) then return this.LocalPolicy end
	---@cast controller Entity
	local policy = this.Policies[controller]
	if ( not policy ) then
		policy = newPolicy()
		this.Policies[controller] = policy
		refreshPolicy( controller, policy, true )
		info( "New policy for %s: %s, scale %.2f, effects %s.",
			tostring( controller ),
			( this.Settings.SinglePlayer and "single player" ) or ( policy.Own and "own vehicle" ) or "other vehicle",
			policy.Scale,
			policy.AllowEffects and "allowed" or "filtered"
		)
	end
	return policy
end

local nextRefresh = 0

-- Re-resolves every policy. Runs four times a second from Update(), and at once when a
-- setting changes.
---@param force? boolean Refresh now, whenever the last refresh was.
local function refreshPolicies( force )
	local now = RealTime()
	if ( ( not force ) and ( now < nextRefresh ) ) then return end
	nextRefresh = now + 0.25

	updateLocalVehicle()

	-- Assigning nil to an existing key while iterating is allowed; adding keys is not.
	local policies = this.Policies
	for controller, policy in pairs( policies ) do
		if ( IsValid( controller ) ) then
			refreshPolicy( controller, policy )
		else
			policies[controller] = nil
		end
	end

	local settings = this.Settings
	local localPolicy = this.LocalPolicy
	localPolicy.Scale = settings.Own.Scale
	setAllowEffects( localPolicy, settings.Own.AllowEffects )
end
Photon2.RenderLightProjected.RefreshPolicies = refreshPolicies


--[[
		Settings rebuild
--]]

---@param conVar ConVar
---@return { Draw: boolean, AllowEffects: boolean, DistanceLimit: boolean }
local function readMode( conVar )
	local value = string.lower( string.Trim( conVar:GetString() ) )
	local mode = modes[value]
	if ( not mode ) then
		warn( "%s has an unknown value [%s]. Treating it as \"off\".", conVar:GetName(), value )
		mode = modes["off"]
	end
	return mode
end

---@param group { Scale: number, AllowEffects: boolean, MaxDistanceSqr: number|false }
local function describeGroup( group )
	local distance = "none"
	if ( group.MaxDistanceSqr ) then distance = tostring( math.Round( math.sqrt( group.MaxDistanceSqr ) ) ) end
	return string.format( "scale %.2f, effects %s, distance limit %s", group.Scale, group.AllowEffects and "allowed" or "filtered", distance )
end

local function rebuildSettings()
	local settings = this.Settings
	local own, other = settings.Own, settings.Other
	local strength = math.Clamp( strengthConVar:GetFloat(), 0, 2 )
	local singlePlayer = game.SinglePlayer()

	settings.SinglePlayer = singlePlayer

	if ( singlePlayer ) then
		own.Scale = ( spEnabledConVar:GetBool() and strength ) or 0
		own.AllowEffects = spEffectsConVar:GetBool()
		own.MaxDistanceSqr = false
		other.Scale = own.Scale
		other.AllowEffects = own.AllowEffects
		other.MaxDistanceSqr = false
	else
		local ownMode = readMode( mpModeConVar )
		-- "Optimized" isn't offered for the player's own vehicle.
		if ( ownMode == modes["optimized"] ) then ownMode = modes["illumination"] end
		own.Scale = ( ownMode.Draw and strength ) or 0
		own.AllowEffects = ownMode.AllowEffects
		own.MaxDistanceSqr = false

		local otherMode = readMode( otherModeConVar )
		other.Scale = ( otherMode.Draw and ( strength * math.Clamp( otherStrengthConVar:GetFloat(), 0, 2 ) ) ) or 0
		other.AllowEffects = otherMode.AllowEffects
		if ( otherMode.DistanceLimit ) then
			local distance = math.max( optimizedDistanceConVar:GetFloat(), 0 )
			other.MaxDistanceSqr = distance * distance
		else
			other.MaxDistanceSqr = false
		end
	end

	settings.Version = settings.Version + 1

	if ( singlePlayer ) then
		info( "Settings (single player): %s.", describeGroup( own ) )
	else
		info( "Settings (multiplayer): own vehicle %s; other vehicles %s.", describeGroup( own ), describeGroup( other ) )
	end

	refreshPolicies( true )
end

for _, name in ipairs( {
	"ph2_ptx_strength",
	"ph2_ptx_sp_enabled",
	"ph2_ptx_sp_effects",
	"ph2_ptx_mp_mode",
	"ph2_ptx_other_strength",
	"ph2_ptx_other_mode",
	"ph2_ptx_optimized_distance",
} ) do
	cvars.AddChangeCallback( name, rebuildSettings, "Photon2.RenderLightProjected" )
end


--[[
		Update loop, debug drawing, counters
--]]

function Photon2.RenderLightProjected.Update()
	refreshPolicies()

	local activeLights = this.Active
	local nextTable = alternateActive

	for i=1, #activeLights do 
		if ( activeLights[i] ) then
			nextTable[#nextTable+1] = activeLights[i]:DoPreRender()
		end
		activeLights[i] = nil
	end

	alternateActive = activeLights
	this.Active = nextTable
end
hook.Add( "PreRender", "Photon2.LightProjected:Update", this.Update )

-- How many active lights have a projected texture. Counted on demand, for the
-- performance overlay and ph2_ptx_status only.
---@return integer
function Photon2.RenderLightProjected.CountDrawn()
	local count = 0
	local activeLights = this.Active
	for i = 1, #activeLights do
		local light = activeLights[i]
		if ( light and IsValid( light.ProjectedTexture ) ) then count = count + 1 end
	end
	return count
end

function Photon2.RenderLightProjected.DrawDebug()
	if ( not overlayConVar:GetBool() ) then return end

	local activeLights = this.Active
	
	local light
	cam.Start3D()
		for i=1, #activeLights do 
			light = activeLights[i] --[[@as PhotonElementProjected]]
			local angles = light.Angles
			local position = light.Position
			-- An active light that hasn't been lit yet has no position.
			if ( position ) then
				render.DrawLine(position, position + angles:Up() * 3, Color(0,0,255))
				render.DrawLine(position, position + angles:Right() * 3, Color(255,0,0))
				render.DrawLine(position, position + angles:Forward() * 3, Color(0,255,0))
				debugoverlay.Text( position, tostring( light.Id ) .. " " .. light:GetPurpose(), 0, false )
			end
		end
	cam.End3D()
end
-- hook.Remove( "DrawOverlay", "Photon2.RenderLightProjected:DrawDebug" )
hook.Add( "PostDrawEffects", "Photon2.RenderLightProjected:DrawDebug", Photon2.RenderLightProjected.DrawDebug )


--[[
		Migration from ph2_enable_projectedtextures_mp
--]]

local function migrate()
	local migrated = GetConVar( "ph2_ptx_migrated" )
	if ( not migrated ) or ( migrated:GetBool() ) then return end
	local legacy = GetConVar( "ph2_enable_projectedtextures_mp" )
	if ( legacy and legacy:GetBool() ) then
		RunConsoleCommand( "ph2_ptx_mp_mode", "all" )
		RunConsoleCommand( "ph2_ptx_other_mode", "all" )
		info( "Carried over ph2_enable_projectedtextures_mp 1 to the ph2_ptx settings." )
	end
	migrated:SetBool( true )
end
hook.Add( "InitPostEntity", "Photon2.RenderLightProjected:Migrate", migrate )
if ( IsValid( LocalPlayer() ) ) then migrate() end -- the file was re-run by auto-refresh


--[[
		Debug command
--]]

local function out( text, ... )
	if ( select( "#", ... ) > 0 ) then text = string.format( text, ... ) end
	_G.print( text )
end

local function yesNo( value )
	return ( value and "yes" ) or "no"
end

concommand.Add( "ph2_ptx_status", function()
	local settings = this.Settings

	out( "" )
	out( "Photon 2 projected lights (%s, settings version %s)", settings.SinglePlayer and "single player" or "multiplayer", tostring( settings.Version ) )
	if ( settings.SinglePlayer ) then
		out( "  Every vehicle:    %s", describeGroup( settings.Own ) )
	else
		out( "  Own vehicle:      %s", describeGroup( settings.Own ) )
		out( "  Other vehicles:   %s", describeGroup( settings.Other ) )
	end
	out( "  Sitting in:       %s", tostring( this.CurrentController or "none" ) )
	out( "  Last sat in:      %s", tostring( this.LastController or "none" ) )
	out( "  No controller:    scale %.2f, effects %s", this.LocalPolicy.Scale, this.LocalPolicy.AllowEffects and "allowed" or "filtered" )

	out( "" )
	out( "Policies" )
	local policyCount = 0
	for controller, policy in pairs( this.Policies ) do
		policyCount = policyCount + 1
		local profile = IsValid( controller ) and controller.GetProfileName and controller:GetProfileName()
		local lights = 0
		for _ in pairs( policy.Elements ) do lights = lights + 1 end
		out( "  %s  %s", tostring( controller ), tostring( profile or "?" ) )
		out( "      own %s, scale %.2f, effects %s, in range %s, lights %s",
			yesNo( policy.Own ), policy.Scale, policy.AllowEffects and "allowed" or "filtered", yesNo( policy.InRange ), tostring( lights ) )
	end
	if ( policyCount == 0 ) then out( "  (none)" ) end

	local activeLights = this.Active
	out( "" )
	out( "Active lights: %s, drawn: %s", tostring( #activeLights ), tostring( this.CountDrawn() ) )
	for i = 1, #activeLights do
		local light = activeLights[i] --[[@as PhotonElementProjected]]
		local component = light.Component
		out( "  %s #%s  state %s, purpose %s, texture %s, wants texture %s",
			tostring( component and component.Name or "?" ),
			tostring( light.Id ),
			tostring( light.CurrentStateId ),
			light:GetPurpose(),
			yesNo( IsValid( light.ProjectedTexture ) ),
			yesNo( light.WantsTexture )
		)
		local inputs = light.SortedInputActions or {}
		for j = 1, #inputs do
			local input = inputs[j]
			out( "      %s = %s (%s)  %s", tostring( input.Sequence ), tostring( input.State ), tostring( input.RawState ), tostring( input.Purpose ) )
		end
	end
	out( "" )
end )


rebuildSettings()