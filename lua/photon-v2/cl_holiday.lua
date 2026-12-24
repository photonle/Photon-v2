--[[
		Holiday Mode

		Client-side cosmetic recolor of emergency lighting (blue -> green,
		amber -> white), based on Photon 1's Christmas mode.

		ph2_holiday_mode: 0 = Off, 1 = On, 2 = Automatic (Dec 24 - 28)
		ph2_holiday_mode_enabled (server): 0 = Off for everyone, 1 = Player's choice

		Lights are recolored when they render a state (see PhotonElement:GetRenderState).
		A state is recolored when its root state (the end of its Inherit chain) is
		listed in Holiday.ColorMap, so derived states such as "~B", "B*0.5" or a
		component's custom { Inherit = "A" } are covered automatically. Only color
		fields are swapped; intensity and transition behavior come from the original.
--]]

Photon2.Holiday = Photon2.Holiday or {}
local Holiday = Photon2.Holiday

local MODE_ON = 1
local MODE_AUTO = 2

-- Root light state -> replacement light state.
Holiday.ColorMap = {
	["B"] = "G",
	["A"] = "W",
}

-- Element classes whose states define light colors.
Holiday.ElementClasses = {
	["2D"] = true,
	["Mesh"] = true,
	["2DMesh"] = true, -- Added in v2.2, where most 2D lights compile as this class.
	["Projected"] = true,
	["DynamicLight"] = true,
}

-- Per-category color maps that replace Holiday.ColorMap for components in that category.
-- Vehicle components recolor blue but keep amber (turn signals, side markers, etc.).
Holiday.CategoryColorMaps = {
	["Vehicle"] = {
		["B"] = "G",
	},
}

-- Automatic mode window (inclusive).
Holiday.AutoMonth = 12
Holiday.AutoStartDay = 24
Holiday.AutoEndDay = 28

-- State fields that always come from the original state, even if a color
-- state happens to define them.
local nonColorFields = {
	Name = true,
	Inherit = true,
	Intensity = true,
	IntensityTransitions = true,
	IntensityGainFactor = true,
	IntensityLossFactor = true,
	Proxy = true,
	DeactivationState = true,
	SuppressInheritanceFailure = true,
	Undefined = true,
}

local active = false

function Holiday.IsActive()
	return active
end

function Holiday.IsAutoWindow()
	local date = os.date( "*t" )
	return ( date.month == Holiday.AutoMonth )
		and ( date.day >= Holiday.AutoStartDay )
		and ( date.day <= Holiday.AutoEndDay )
end

-- Follows a state's Inherit chain and returns the state it ultimately derives from.
local function findRootState( state )
	local current = state
	for _ = 1, 32 do
		if ( rawget( current, "Inherit" ) == nil ) then return current end
		local meta = getmetatable( current )
		local parent = meta and meta.__index
		if ( not istable( parent ) ) then return current end
		current = parent
	end
	return current
end

local function addColorFields( fields, state )
	if ( not istable( state ) ) then return end
	for key, _ in pairs( state ) do
		if ( not nonColorFields[key] ) then fields[key] = true end
	end
end

-- cache[originalState][targetState] = substitute state
local cache = setmetatable( {}, { __mode = "k" } )

local function buildSubstitute( state, root, rootName, target, classStates )
	-- Every color field either state may set, so no original color leaks through.
	local fields = {}
	addColorFields( fields, root )
	addColorFields( fields, classStates[rootName] )
	addColorFields( fields, target )

	return setmetatable( {}, {
		__index = function( _, key )
			if ( fields[key] ) then return target[key] end
			return state[key]
		end
	})
end

-- Returns the holiday version of a light state, or the state unchanged if it should not be recolored.
---@param element PhotonElement
---@param state PhotonElementState
function Holiday.GetState( element, state )
	if ( not istable( state ) ) or ( state.Undefined ) then return state end
	if ( not Holiday.ElementClasses[element.Class] ) then return state end

	local component = element.Component
	local colorMap = ( component and Holiday.CategoryColorMaps[component.Category] ) or Holiday.ColorMap

	local root = findRootState( state )
	-- Components may define a transition state such as "~B" outright instead of inheriting "B".
	local rootName = isstring( root.Name ) and string.gsub( root.Name, "^~", "" ) or nil
	local targetName = rootName and colorMap[rootName]
	if ( not targetName ) then return state end

	local classStates = PhotonElement.FindClass( element.Class ).States

	-- Prefer the element's own version of the target color (component overrides),
	-- falling back to the class default. If neither exists, keep the original color.
	local target = element.States[targetName]
	if ( not istable( target ) ) or ( target.Undefined ) then target = classStates[targetName] end
	if ( not istable( target ) ) then return state end

	local stateCache = cache[state]
	if ( not stateCache ) then
		stateCache = setmetatable( {}, { __mode = "k" } )
		cache[state] = stateCache
	end

	local substitute = stateCache[target]
	if ( not substitute ) then
		substitute = buildSubstitute( state, root, rootName, target, classStates )
		stateCache[target] = substitute
	end

	return substitute
end

--[[
		Live re-application when Holiday Mode turns on or off
--]]

local components = setmetatable( {}, { __mode = "k" } )

hook.Add( "Photon2:ComponentCreated", "Photon2.Holiday", function( component )
	components[component] = true
end)

-- Re-renders every element whose current state is affected by Holiday Mode.
function Holiday.ReapplyAll()
	for component, _ in pairs( components ) do
		if ( IsValid( component.Entity ) ) and ( istable( component.Elements ) ) then
			for _, element in pairs( component.Elements ) do
				local state = element.CurrentStateId and element.States[element.CurrentStateId]
				-- Proxy states resolve their color elsewhere, so always refresh those.
				if ( state ) and ( element.StateProxy or ( Holiday.GetState( element, state ) ~= state ) ) then
					element.CurrentStateProxyId = nil
					element:ReapplyState()
				end
			end
		end
	end
end

---@param serverEnabled? boolean Server setting, if just changed. Defaults to the ConVar's current value.
function Holiday.Refresh( serverEnabled )
	if ( serverEnabled == nil ) then
		local serverConVar = GetConVar( "ph2_holiday_mode_enabled" )
		serverEnabled = ( not serverConVar ) or serverConVar:GetBool()
	end

	local convar = GetConVar( "ph2_holiday_mode" )
	local mode = convar and convar:GetInt() or MODE_AUTO
	local shouldBeActive = serverEnabled
		and ( ( mode == MODE_ON ) or ( ( mode == MODE_AUTO ) and Holiday.IsAutoWindow() ) )

	if ( shouldBeActive == active ) then return end
	active = shouldBeActive
	Holiday.ReapplyAll()
end

cvars.AddChangeCallback( "ph2_holiday_mode", function() Holiday.Refresh() end, "Photon2.Holiday" )

-- Uses the supplied value because the update notification (see Photon2:ConVarUpdate) may
-- arrive before the replicated ConVar itself has changed on the client.
cvars.AddChangeCallback( "ph2_holiday_mode_enabled", function( _, _, newValue )
	Holiday.Refresh( tobool( newValue ) )
end, "Photon2.Holiday" )

-- Checked again once fully connected in case the server's value wasn't available at load.
hook.Add( "InitPostEntity", "Photon2.Holiday", function() Holiday.Refresh() end )

-- Runs once when Photon 2 loads (i.e. on joining a game or server). The automatic
-- window is not re-checked mid-session; changing the convar re-evaluates it.
Holiday.Refresh()
