--[[
	Lens refraction for the shader bloom.

	Redraws Refract lenses over the bloom's emitter capture before it is blurred, so that a
	lens bends and tints the glow of the lights behind it.

	Components declare which materials of their model (or of the vehicle, for a virtual
	component) are redrawn:

		COMPONENT.Materials = {
			["sentry/91caprice/lights_refract"] = {
				EmissiveRefract = true,
				EmissiveRefractTint = Vector( 1, 1, 1 ),
			},
		}

		EmissiveRefract			Redraws this material's surfaces. It must use the Refract shader.
		EmissiveRefractTint		(Optional) Multiplies the lens's $refracttint, in the bloom only.

	ph2_bloom_shader_refract turns this on or off ("Lens Refraction" in the settings).
	The ph2_lens_* convars are for testing and are not saved.
--]]

Photon2.RenderBloomRefract = Photon2.RenderBloomRefract or {}

local this = Photon2.RenderBloomRefract

-- Scan again after an auto-refresh.
---@type table<string, table>
this.ModelCache = {}
this.Lenses = {}
this.GlassCount = 0
this.NextRefresh = 0
this.Failed = false

local info, warn, warnOnce = Photon2.Debug.Declare( "BloomRefract" )

local cvarRefract = GetConVar( "ph2_bloom_shader_refract" )
local cvarTest = CreateClientConVar( "ph2_lens_test", "0", false, false, "Test: 1 lens surfaces magenta, 2 lens surfaces with their Refract material." )
local cvarTransform = CreateClientConVar( "ph2_lens_transform", "0", false, false, "Test: 0 bone x bind, 1 bone x inverse bind, 2 entity transform only.", 0, 2 )
local cvarFormat = CreateClientConVar( "ph2_lens_format", "0", false, false, "Test: 0 mesh format from the Refract material, 1 default mesh format.", 0, 1 )
local cvarAuto = CreateClientConVar( "ph2_lens_auto", "0", false, false, "Test: 1 also redraws every Refract material on a Photon vehicle that no component declares.", 0, 1 )

local cvarLod = CreateClientConVar( "ph2_lens_lod", "0", false, false, "Test: 0 off, 1 swaps Refract lenses for plain materials when small on screen, 2 always.", 0, 2 )
local cvarLodSize = CreateClientConVar( "ph2_lens_lod_size", "2", false, false, "Test: screen pixels per world unit below which an entity's Refract lenses are swapped.", 0 )

-- Lenses return to Refract above the threshold times this, so they don't flicker near it.
local LOD_HYSTERESIS = 1.25

-- [entity] = { Slots = { [sub-material index] = material name }, Stamp = number }
this.LodState = this.LodState or {}

-- Seconds between rebuilding the list of entities that have a lens.
local REFRESH_INTERVAL = 1

local flatMaterial = CreateMaterial( "photon2_lens_flat_mesh", "UnlitGeneric", {
	["$basetexture"] = "color/white",
	["$nocull"] = 1,
	["$color"] = "[1 0 1]",
} )

local cvarTintScale = CreateClientConVar( "ph2_lens_tint_scale", "1 1 1", false, false, "Test: per-channel multiplier on every lens's EmissiveRefractTint, for trying values live." )

local zeroTint = Vector( 0, 0, 0 )
local whiteTint = Vector( 1, 1, 1 )

-- Material names are compared in lower case, with forward slashes, and without "materials/"
-- or ".vmt".
local function normalizePath( path )
	local key = string.lower( string.Trim( path ) )
	key = string.gsub( key, "\\", "/" )
	key = string.gsub( key, "^materials/", "" )
	key = string.gsub( key, "%.vmt$", "" )
	return key
end

local tintScaleText, tintScaleR, tintScaleG, tintScaleB
local tintScaleVersion = 0
local function getTintScale()
	local text = cvarTintScale:GetString()
	if ( text ~= tintScaleText ) then
		local parts = {}
		for number in string.gmatch( text, "[%d%.]+" ) do
			parts[#parts + 1] = tonumber( number )
		end
		tintScaleText = text
		tintScaleR = parts[1] or 1
		tintScaleG = parts[2] or tintScaleR
		tintScaleB = parts[3] or tintScaleR
		tintScaleVersion = tintScaleVersion + 1
	end
	return tintScaleR, tintScaleG, tintScaleB
end

-- The engine reads a $refracttint of up to 1 as a gamma color, and anything above as linear.
local TINT_GAMMA = 2.2

local function tintToLinear( value )
	if ( value > 1 ) then return value end
	if ( value >= 0.95 ) then return 1 end
	return math.max( value, 0 ) ^ TINT_GAMMA
end

-- Returns the $refracttint that gives a linear tint.
local function linearToTint( linear )
	if ( linear > 1 ) then return linear end
	if ( linear >= 0.945 ) then return 1 end
	return math.min( linear ^ ( 1 / TINT_GAMMA ), 0.949 )
end

-- Tints used in the glass pass, by combination.
---@type table<string, { Tint: Vector, Linear: Vector }>
this.ScaledTints = {}

local function getScaledTint( entry, authored )
	local scaleR, scaleG, scaleB = getTintScale()
	local key = string.format( "%s|%g %g %g|%s", entry.Key, authored.x, authored.y, authored.z, tintScaleText )
	local scaled = this.ScaledTints[key]
	if ( not scaled ) then
		local base = entry.LinearTint
		local linear = Vector(
			base.x * math.max( authored.x * scaleR, 0 ) ^ TINT_GAMMA,
			base.y * math.max( authored.y * scaleG, 0 ) ^ TINT_GAMMA,
			base.z * math.max( authored.z * scaleB, 0 ) ^ TINT_GAMMA
		)
		scaled = {
			Linear = linear,
			Tint = Vector( linearToTint( linear.x ), linearToTint( linear.y ), linearToTint( linear.z ) ),
		}
		this.ScaledTints[key] = scaled
		info( "%s with EmissiveRefractTint %g %g %g and ph2_lens_tint_scale \"%s\" passes %.4f %.4f %.4f of the red, green and blue behind it%s (unscaled: %.4f %.4f %.4f).", entry.Path, authored.x, authored.y, authored.z, tintScaleText, linear.x, linear.y, linear.z, entry.HasTintTexture and ", times twice its tint texture" or "", base.x, base.y, base.z )
	end
	return scaled
end

-- The bone a vertex is weighted to most.
local function primaryBone( vertex )
	local bone, weight
	for _, entry in ipairs( vertex.weights or {} ) do
		if ( ( not weight ) or ( entry.weight > weight ) ) then
			bone, weight = entry.bone, entry.weight
		end
	end
	return bone
end

-- Refract needs a tangent on every vertex. BuildFromTriangles reads it from userdata.
local function prepareTriangles( triangles )
	for i = 1, #triangles do
		local vertex = triangles[i]
		local tangent = vertex.tangent
		if ( not vertex.userdata ) then
			if ( isvector( tangent ) ) then
				vertex.userdata = { tangent.x, tangent.y, tangent.z, 1 }
			elseif ( istable( tangent ) ) then
				vertex.userdata = tangent
			end
		end
		if ( ( not vertex.binormal ) and isvector( tangent ) and isvector( vertex.normal ) ) then
			vertex.binormal = vertex.normal:Cross( tangent )
		end
	end
end

-- Splits triangles by the bone they follow (-1 for none), as one mesh can be on several, such
-- as the doors and the trunk. Returns the groups by bone, and the bones in order.
local function splitByBone( triangles )
	local groups, bones = {}, {}
	for i = 1, #triangles - 2, 3 do
		local bone = primaryBone( triangles[i] ) or -1
		local group = groups[bone]
		if ( not group ) then
			group = {}
			groups[bone] = group
			bones[#bones + 1] = bone
		end
		local count = #group
		group[count + 1], group[count + 2], group[count + 3] = triangles[i], triangles[i + 1], triangles[i + 2]
	end
	table.sort( bones )
	return groups, bones
end

-- Average vertex position, in the model's rest pose.
local function centerOf( triangles )
	local sum = Vector( 0, 0, 0 )
	for i = 1, #triangles do
		sum:Add( triangles[i].pos )
	end
	sum:Div( #triangles )
	return sum
end

local function describeVertex( vertex )
	local fields = {}
	for key, value in pairs( vertex ) do
		fields[#fields + 1] = tostring( key ) .. ":" .. type( value )
	end
	table.sort( fields )
	return table.concat( fields, " " )
end

-- Reads a colour parameter as written in a .vmt: "{200 15 10}" (0 to 255), "[0.5 0.5 0.5]" or
-- a single number. Returns a Vector in 0 to 1, or nil.
local function parseVmtColor( value )
	if ( isnumber( value ) ) then return Vector( value, value, value ) end
	if ( not isstring( value ) ) then return nil end
	local divisor = string.find( value, "{", 1, true ) and 255 or 1
	local numbers = {}
	for number in string.gmatch( value, "[%d%.%-]+" ) do
		numbers[#numbers + 1] = tonumber( number )
	end
	if ( #numbers == 1 ) then numbers[2], numbers[3] = numbers[1], numbers[1] end
	if ( #numbers < 3 ) then return nil end
	return Vector( numbers[1] / divisor, numbers[2] / divisor, numbers[3] / divisor )
end

-- One entry for each lens material. The original values are read from the .vmt, as the live
-- material may already have been changed by the glass pass.
---@type table<string, table>
this.Materials = {}

local function getMaterialInfo( path, material )
	local key = normalizePath( path )
	local entry = this.Materials[key]
	if ( entry ) then return entry end

	local text = file.Read( "materials/" .. path .. ".vmt", "GAME" )
	local values = text and util.KeyValuesToTable( text ) or nil
	local refractTint = values and parseVmtColor( values["$refracttint"] )
	local envmapTint = values and parseVmtColor( values["$envmaptint"] )
	if ( not values ) then
		warn( "Could not read materials/%s.vmt; using the material's current tints as its originals.", path )
		refractTint = material:GetVector( "$refracttint" )
		envmapTint = material:GetVector( "$envmaptint" )
	end

	entry = {
		Key = key,
		Path = path,
		Material = material,
		-- The shader also multiplies the light by twice this texture.
		HasTintTexture = ( values and values["$refracttinttexture"] ~= nil ) or false,
		RefractTint = refractTint or Vector( 1, 1, 1 ),
		EnvmapTint = envmapTint or Vector( 1, 1, 1 ),
		TintTexture = values and values["$refracttinttexture"] or nil,
		NormalMap = values and values["$normalmap"] or nil,
		Envmap = values and values["$envmap"] or nil,
	}
	local tint = entry.RefractTint
	entry.LinearTint = Vector( tintToLinear( tint.x ), tintToLinear( tint.y ), tintToLinear( tint.z ) )
	-- A lens that passes everything behind it unchanged.
	entry.Clear = ( not entry.TintTexture ) and ( math.min( entry.LinearTint.x, entry.LinearTint.y, entry.LinearTint.z ) >= 0.98 )
	material:SetVector( "$refracttint", entry.RefractTint )
	material:SetVector( "$envmaptint", entry.EnvmapTint )
	info( "Lens material %s: refract tint %s, envmap tint %s", path, tostring( entry.RefractTint ), tostring( entry.EnvmapTint ) )

	this.Materials[key] = entry
	return entry
end

--[[
	Lens LOD (prototype, ph2_lens_lod)

	Swaps the lenses of an entity that is small on screen for one of two plain materials,
	which don't need a copy of the screen:

		Tint	Modulate. Multiplies what is behind the lens by its tint.
		Clear	Additive VertexLitGeneric that only adds reflections, for lenses without a tint.
--]]

local function tintToGamma( linear )
	return math.max( linear, 0 ) ^ ( 1 / TINT_GAMMA )
end

-- Returns the $color2 that multiplies by a linear tint. It can't be $color, as the engine sets
-- that to the entity's color before every draw.
local function lodColor( linear, twice )
	local scale = twice and 2 or 1
	local x, y, z = tintToGamma( linear.x * scale ), tintToGamma( linear.y * scale ), tintToGamma( linear.z * scale )
	local passes = 1
	local highest = math.max( x, y, z )
	while ( ( highest ^ ( 1 / passes ) > 2 ) and ( passes < 4 ) ) do
		passes = passes + 1
	end
	local power = 1 / passes
	return Vector( math.min( x ^ power, 2 ) * 0.5, math.min( y ^ power, 2 ) * 0.5, math.min( z ^ power, 2 ) * 0.5 ), passes
end

local function getTintMaterial( entry )
	if ( not entry.TintMaterial ) then
		entry.TintMaterialName = "photon2_lens_lod_tint_" .. util.CRC( entry.Key )
		entry.TintMaterial = CreateMaterial( entry.TintMaterialName, "Modulate", {
			["$basetexture"] = entry.TintTexture or "color/white",
			["$mod2x"] = 1,
			["$model"] = 1,
		} )
		entry.SceneColor = lodColor( entry.LinearTint, entry.TintTexture ~= nil )
		entry.TintMaterial:SetVector( "$color2", entry.SceneColor )
	end
	return entry.TintMaterial
end

-- Returns the name of the material that replaces a lens in the scene.
local function getSceneFallback( entry )
	if ( entry.SceneFallback ) then return entry.SceneFallback end
	if ( entry.Clear ) then
		local name = "photon2_lens_lod_clear_" .. util.CRC( entry.Key )
		local tint = entry.EnvmapTint
		entry.ClearMaterial = CreateMaterial( name, "VertexLitGeneric", {
			["$basetexture"] = "color/white",
			["$color2"] = "[0 0 0]",
			["$additive"] = 1,
			["$model"] = 1,
			["$envmap"] = entry.Envmap,
			["$envmaptint"] = string.format( "[%g %g %g]", tint.x, tint.y, tint.z ),
			["$bumpmap"] = entry.NormalMap,
			["$normalmapalphaenvmapmask"] = entry.NormalMap and 1 or nil,
		} )
		entry.SceneFallback = name
	else
		getTintMaterial( entry )
		entry.SceneFallback = entry.TintMaterialName
	end
	info( "Lens LOD: %s is replaced by %s (%s).", entry.Path, entry.SceneFallback, entry.Clear and "clear: reflection only" or "tint" )
	return entry.SceneFallback
end

-- Returns the color and number of passes for a swapped lens in the glass pass.
local function getGlassLod( entry, scaled )
	local lod = scaled.Lod
	if ( not lod ) then
		local linear = scaled.Linear
		local twice = entry.TintTexture ~= nil
		local color, passes = lodColor( linear, twice )
		if ( ( not twice ) and ( math.abs( linear.x - 1 ) < 0.02 ) and ( math.abs( linear.y - 1 ) < 0.02 ) and ( math.abs( linear.z - 1 ) < 0.02 ) ) then
			passes = 0
		end
		lod = { Color = color, Passes = passes }
		scaled.Lod = lod
	end
	return lod
end

local function restoreEntity( ent )
	local state = this.LodState[ent]
	if ( not state ) then return end
	if ( IsValid( ent ) ) then
		-- Entity:GetSubMaterial only returns what the server set, so client-side changes by
		-- other code can't be detected.
		for index in pairs( state.Slots ) do
			ent:SetSubMaterial( index, nil )
		end
	end
	this.LodState[ent] = nil
end

local function swapEntity( ent, lens )
	local state = { Slots = {} }
	local materials = ent:GetMaterials()
	for i = 1, #materials do
		local entry = lens.Keys[normalizePath( materials[i] )]
		if ( entry and ( ent:GetSubMaterial( i - 1 ) == "" ) ) then
			local name = "!" .. getSceneFallback( entry )
			ent:SetSubMaterial( i - 1, name )
			state.Slots[i - 1] = name
		end
	end
	this.LodState[ent] = state
	return state
end

local lodStamp = 0

-- Decides which entities have their lenses swapped. Scale is the number of pixels that one
-- unit covers at a distance of one unit.
local function updateLod( origin, scale )
	local mode = cvarLod:GetInt()
	local states = this.LodState
	if ( ( mode == 0 ) and ( next( states ) == nil ) ) then return end
	local threshold = cvarLodSize:GetFloat()
	lodStamp = lodStamp + 1
	local lenses = this.Lenses
	for i = 1, #lenses do
		local lens = lenses[i]
		local ent = lens.Entity
		if ( IsValid( ent ) ) then
			local state = states[ent]
			local out = ( mode == 2 )
			if ( mode == 1 ) then
				local size = scale / math.max( ent:WorldSpaceCenter():Distance( origin ), 1 )
				lens.Size = size
				out = size < ( state and ( threshold * LOD_HYSTERESIS ) or threshold )
			end
			lens.Out = out
			if ( out ) then
				state = state or swapEntity( ent, lens )
				state.Stamp = lodStamp
			end
		end
	end
	for ent, state in pairs( states ) do
		if ( state.Stamp ~= lodStamp ) then restoreEntity( ent ) end
	end
end

local lodMode = 0

hook.Add( "RenderScene", "Photon2.RenderBloomRefract:LensLOD", function( origin, angles, fov )
	local mode = cvarLod:GetInt()
	if ( mode ~= lodMode ) then
		lodMode = mode
		this.NextRefresh = 0
	end
	if ( ( mode == 0 ) and ( next( this.LodState ) == nil ) ) then return end
	if ( this.Failed ) then return end
	if ( mode ~= 0 ) then this.RefreshIfDue() end
	-- The horizontal angle, already widened for the screen's aspect ratio.
	local scale = ( ScrW() * 0.5 ) / math.tan( math.rad( fov ) * 0.5 )
	this.ViewScale = scale
	local ok, problem = pcall( updateLod, origin, scale )
	if ( not ok ) then
		this.Failed = true
		warn( "Lens LOD failed and is off until this file is reloaded: %s", tostring( problem ) )
	end
end )

-- What is known about a model:
--   Lenses    array of lens meshes, one per Refract material and bone
--   LensKeys  [material key] = true for each Refract material
--   Shaders   [material key] = shader name, for every material of the model
-- Only the default bodygroups are read.
local function scanModel( model )
	local cached = this.ModelCache[model]
	if ( cached ~= nil ) then return cached end

	local result = { Lenses = {}, LensKeys = {}, Shaders = {} }
	local lenses = result.Lenses
	local meshes, bindPoses = util.GetModelMeshes( model )
	for i, data in ipairs( meshes or {} ) do
		local material = Material( data.material )
		local shader = string.lower( material:GetShader() or "" )
		local triangles = data.triangles
		local key = normalizePath( data.material )
		result.Shaders[key] = material:GetShader() or "unknown"
		if ( ( string.sub( shader, 1, 7 ) == "refract" ) and istable( triangles ) and ( #triangles > 0 ) ) then
			info( "    first vertex fields: %s", describeVertex( triangles[1] ) )
			prepareTriangles( triangles )
			local entry = getMaterialInfo( data.material, material )
			result.LensKeys[key] = true
			local groups, bones = splitByBone( triangles )
			local summary = {}
			for _, bone in ipairs( bones ) do
				local group = groups[bone]
				local bind = ( bone >= 0 ) and bindPoses and bindPoses[bone] and bindPoses[bone].matrix
				summary[#summary + 1] = string.format( "bone %d x%d%s", bone, #group, bind and "" or " (no bind matrix)" )
				lenses[#lenses + 1] = {
					Key = key,
					Entry = entry,
					Path = data.material,
					Material = material,
					Triangles = group,
					Bone = ( bone >= 0 ) and bone or nil,
					Bind = bind or nil,
					BindInverse = bind and bind:GetInverse() or nil,
					Center = centerOf( group ),
				}
			end
			info( "%s mesh %d %s: %d vertices; %s", model, i, data.material, #triangles, table.concat( summary, ", " ) )
		end
	end

	info( "%s: %d meshes, %d lens parts.", model, #( meshes or {} ), #lenses )
	this.ModelCache[model] = result
	return result
end

-- Copies a component's EmissiveRefract declarations into declared, as
-- [material key] = EmissiveRefractTint.
local function readDeclarations( materials, declared )
	for path, properties in pairs( materials ) do
		if ( isstring( path ) and istable( properties ) and properties.EmissiveRefract ) then
			local tint = properties.EmissiveRefractTint
			if ( tint == nil ) then
				tint = whiteTint
			elseif ( not isvector( tint ) ) then
				warnOnce( "EmissiveRefractTint of [%s] is not a Vector. Using 1 1 1.", path )
				tint = whiteTint
			end
			declared[normalizePath( path )] = tint
		end
	end
end

-- The record of one entity's lenses, or nil if it has none to redraw.
---@param ent Entity
---@param declared table<string, Vector> The declared lenses: [material key] = EmissiveRefractTint.
---@param auto boolean Also takes the Refract materials nobody declared.
---@param wide boolean Lists every Refract material in Keys, declared or not.
local function makeLens( ent, declared, auto, wide )
	local model = ent:GetModel()
	local scan = model and scanModel( model )
	if ( not scan ) then return nil end

	local meshes, authored = {}, {}
	for i = 1, #scan.Lenses do
		local lensMesh = scan.Lenses[i]
		local tint = declared[lensMesh.Key] or ( auto and whiteTint )
		if ( tint ) then
			meshes[#meshes + 1] = lensMesh
			authored[#meshes] = tint
		end
	end
	for key in pairs( declared ) do
		if ( not scan.LensKeys[key] ) then
			local shader = scan.Shaders[key]
			if ( shader ) then
				warnOnce( "[%s] has EmissiveRefract set, but on %s it uses the %s shader. Only Refract materials can be redrawn.", key, model, shader )
			else
				warnOnce( "[%s] has EmissiveRefract set, but %s has no such material (with its default bodygroups).", key, model )
			end
		end
	end
	-- Meshes are what the glass pass redraws. Keys are what Lens LOD swaps, which
	-- may be more.
	local keys
	if ( wide ) then
		keys = {}
		for i = 1, #scan.Lenses do
			keys[scan.Lenses[i].Key] = scan.Lenses[i].Entry
		end
	end
	if ( ( #meshes == 0 ) and not ( keys and next( keys ) ) ) then return nil end
	return { Entity = ent, Meshes = meshes, Authored = authored, Tints = {}, Scaled = {}, Keys = keys or {} }
end

-- Rebuilds the list of entities that have a lens to redraw.
local function refresh()
	local auto = cvarAuto:GetBool()
	-- Lens LOD uses every Refract material, declared or not.
	local wide = auto or ( cvarLod:GetInt() ~= 0 )
	-- [entity] = { [material key] = EmissiveRefractTint }
	local declaredBy = {}
	local entities = {}

	local function declaredFor( ent )
		local declared = declaredBy[ent]
		if ( not declared ) then
			declared = {}
			declaredBy[ent] = declared
			entities[#entities + 1] = ent
		end
		return declared
	end

	local function isUsable( ent )
		return isentity( ent ) and IsValid( ent )
	end

	for _, controller in ipairs( ents.FindByClass( "photon_controller" ) ) do
		for _, component in pairs( controller.Components or {} ) do
			-- A virtual component is a table whose .Entity is the vehicle. Any other component
			-- is its own entity.
			local ent = istable( component ) and component.Entity or component
			if ( isUsable( ent ) ) then
				local materials = component.Materials
				if ( istable( materials ) ) then
					readDeclarations( materials, declaredFor( ent ) )
				elseif ( wide ) then
					declaredFor( ent )
				end
			end
		end
		if ( wide ) then
			local parent = controller.GetComponentParent and controller:GetComponentParent() or controller:GetParent()
			if ( isUsable( parent ) ) then
				declaredFor( parent )
				for _, child in ipairs( parent:GetChildren() ) do
					if ( isUsable( child ) ) then declaredFor( child ) end
				end
			end
			for _, prop in pairs( controller.Props or {} ) do
				local ent = istable( prop ) and prop.Entity or prop
				if ( isUsable( ent ) ) then declaredFor( ent ) end
			end
		end
	end

	local lenses = {}
	local glassCount = 0
	for _, ent in ipairs( entities ) do
		local lens = makeLens( ent, declaredBy[ent], auto, wide )
		if ( lens ) then
			lenses[#lenses + 1] = lens
			if ( #lens.Meshes > 0 ) then glassCount = glassCount + 1 end
		end
	end

	if ( #lenses ~= #this.Lenses ) then
		info( "Entities with a lens: %d.", #lenses )
	end
	for i = 1, #lenses do
		lenses[i].Out = this.LodState[lenses[i].Entity] ~= nil
	end
	this.Lenses = lenses
	this.GlassCount = glassCount
end

local function refreshIfDue()
	local now = RealTime()
	if ( now < this.NextRefresh ) then return end
	this.NextRefresh = now + REFRESH_INTERVAL
	refresh()
end
this.RefreshIfDue = refreshIfDue

-- Builds the mesh on first use.
local function getMesh( lensMesh, fromMaterial )
	local key = fromMaterial and "MeshFromMaterial" or "MeshDefault"
	if ( not lensMesh[key] ) then
		local built = fromMaterial and Mesh( lensMesh.Material ) or Mesh()
		built:BuildFromTriangles( lensMesh.Triangles )
		lensMesh[key] = built
	end
	return lensMesh[key]
end

-- Model-to-world matrix for a lens mesh. The vertices are in the model's bind pose.
local function getMatrix( ent, lensMesh )
	local mode = cvarTransform:GetInt()
	local boneMatrix = ( mode ~= 2 ) and lensMesh.Bone and ent:GetBoneMatrix( lensMesh.Bone )
	if ( not boneMatrix ) then return ent:GetWorldTransformMatrix() end
	if ( not lensMesh.Bind ) then return boneMatrix end
	if ( mode == 0 ) then return boneMatrix * lensMesh.Bind end
	return boneMatrix * lensMesh.BindInverse
end

-- Draws an entity's lenses, with flatMaterial or with their own Refract material.
local function drawLens( lens, flat, tinted )
	local ent = lens.Entity
	-- A preview's entity is never drawn by the engine, only by its panel.
	if ( ( not IsValid( ent ) ) or ( ent:GetNoDraw() and ( not lens.IsPreview ) ) ) then return end
	local fromMaterial = ( not flat ) and ( cvarFormat:GetInt() == 0 )
	local tints
	if ( tinted ) then
		getTintScale()
		if ( lens.TintVersion ~= tintScaleVersion ) then
			for i = 1, #lens.Meshes do
				local scaled = getScaledTint( lens.Meshes[i].Entry, lens.Authored[i] )
				lens.Tints[i] = scaled.Tint
				lens.Scaled[i] = scaled
			end
			lens.TintVersion = tintScaleVersion
		end
		tints = lens.Tints
	end
	local swapped = tints and lens.Out
	for i = 1, #lens.Meshes do
		local lensMesh = lens.Meshes[i]
		if ( swapped ) then
			local lod = getGlassLod( lensMesh.Entry, lens.Scaled[i] )
			if ( lod.Passes > 0 ) then
				local material = getTintMaterial( lensMesh.Entry )
				material:SetVector( "$color2", lod.Color )
				local built = getMesh( lensMesh, false )
				cam.PushModelMatrix( getMatrix( ent, lensMesh ), true )
					render.SetMaterial( material )
					for pass = 1, lod.Passes do
						built:Draw()
					end
				cam.PopModelMatrix()
			end
		else
			-- Set for each draw, as two vehicles may give the same material different tints.
			if ( tints ) then lensMesh.Material:SetVector( "$refracttint", tints[i] ) end
			cam.PushModelMatrix( getMatrix( ent, lensMesh ), true )
				render.SetMaterial( flat and flatMaterial or lensMesh.Material )
				getMesh( lensMesh, fromMaterial ):Draw()
			cam.PopModelMatrix()
		end
	end
end

local function restoreMaterials()
	for _, entry in pairs( this.Materials ) do
		entry.Material:SetVector( "$envmaptint", entry.EnvmapTint )
		entry.Material:SetVector( "$refracttint", entry.RefractTint )
		if ( entry.TintMaterial ) then
			entry.TintMaterial:SetVector( "$color2", entry.SceneColor )
		end
	end
end

local savedFogMode

---@param lenses table[] this.Lenses, or a preview's.
---@param view? PhotonPreviewView
local function drawGlass( lenses, view )
	-- The lenses sample a copy of the screen. render.UpdateRefractTexture() makes a 512x512 one. The
	-- full-size copy below makes distant lenses flicker less. Swapped lenses use neither.
	-- render.UpdateScreenEffectTexture( 0 )
	for i = 1, #lenses do
		if ( ( not lenses[i].Out ) and ( #lenses[i].Meshes > 0 ) ) then
			Photon2.Render.UpdateRefractTexture( view )
			this.CopyCount = ( this.CopyCount or 0 ) + 1
			break
		end
	end
	savedFogMode = render.GetFogMode()
	render.FogMode( MATERIAL_FOG_NONE )
	render.OverrideDepthEnable( true, false )
	for _, entry in pairs( this.Materials ) do
		-- Reflections must not end up in the capture, or every lens would glow.
		entry.Material:SetVector( "$envmaptint", zeroTint )
	end
	for i = 1, #lenses do
		drawLens( lenses[i], false, true )
	end
	restoreMaterials()
	render.OverrideDepthEnable( false, false )
	render.FogMode( savedFogMode )
	savedFogMode = nil
end

local function cleanUpAfterError()
	render.OverrideDepthEnable( false, false )
	restoreMaterials()
	if ( savedFogMode ) then
		render.FogMode( savedFogMode )
		savedFogMode = nil
	end
end

-- The lenses of components in a preview, by entity.
---@type table<Entity, table[]>
this.PreviewLenses = setmetatable( {}, { __mode = "k" } )

---@param view PhotonPreviewView
local function getPreviewLenses( view )
	local ent = view.Entity
	local lenses = this.PreviewLenses[ent]
	if ( not lenses ) then
		lenses = {}
		if ( istable( ent.Materials ) ) then
			local declared = {}
			readDeclarations( ent.Materials, declared )
			local lens = makeLens( ent, declared, false, false )
			if ( lens ) then
				lens.IsPreview = true
				lenses[1] = lens
			end
		end
		this.PreviewLenses[ent] = lenses
	end
	return lenses
end

-- True when the bloom capture should run the glass pass this frame.
---@param view? PhotonPreviewView
---@return boolean
function Photon2.RenderBloomRefract.IsActive( view )
	if ( this.Failed or ( not cvarRefract:GetBool() ) ) then return false end
	if ( view ) then return #getPreviewLenses( view ) > 0 end
	refreshIfDue()
	return this.GlassCount > 0
end

-- Redraws every lens over the current render target. Call inside cam.Start3D(), after the
-- emitters are drawn on black.
---@param view? PhotonPreviewView Redraws a preview's lenses instead of the world's.
function Photon2.RenderBloomRefract.DrawGlass( view )
	local ok, problem = pcall( drawGlass, view and getPreviewLenses( view ) or this.Lenses, view )
	if ( not ok ) then
		cleanUpAfterError()
		this.Failed = true
		warn( "Glass pass failed and is off until this file is reloaded: %s", tostring( problem ) )
	end
end

local function report( text, ... )
	text = string.format( text, ... )
	MsgN( text )
	info( "%s", text )
end

concommand.Add( "ph2_lens_dump", function()
	refresh()
	report( "Glass pass: ph2_bloom_shader_refract %d, failed %s, entities with a lens %d, ph2_lens_auto %d, ph2_lens_transform %d, ph2_lens_format %d.", cvarRefract:GetInt(), tostring( this.Failed ), #this.Lenses, cvarAuto:GetInt(), cvarTransform:GetInt(), cvarFormat:GetInt() )
	local scaleR, scaleG, scaleB = getTintScale()
	report( "ph2_lens_tint_scale \"%s\" read as %g %g %g.", tintScaleText, scaleR, scaleG, scaleB )
	report( "Lens LOD: ph2_lens_lod %d, ph2_lens_lod_size %g, entities in the glass pass %d.", cvarLod:GetInt(), cvarLodSize:GetFloat(), this.GlassCount )
	if ( #this.Lenses < 1 ) then
		report( "  No lens to redraw. A component declares one with COMPONENT.Materials[\"path\"] = { EmissiveRefract = true }; ph2_lens_auto 1 takes every Refract material." )
	end
	for i = 1, #this.Lenses do
		local lens = this.Lenses[i]
		local ent = lens.Entity
		if ( IsValid( ent ) ) then
			report( "  %s %s, drawn: %s", tostring( ent ), tostring( ent:GetModel() ), tostring( not ent:GetNoDraw() ) )
			local state = this.LodState[ent]
			if ( cvarLod:GetInt() ~= 0 ) then
				local slots = {}
				for index, name in pairs( state and state.Slots or {} ) do
					slots[#slots + 1] = string.format( "%d %s", index, name )
				end
				table.sort( slots )
				report( "    Lens LOD: %s px per unit, %s%s", lens.Size and string.format( "%.2f", lens.Size ) or "?", state and "swapped: " or "Refract", table.concat( slots, ", " ) )
			end
			for j = 1, #lens.Meshes do
				local lensMesh = lens.Meshes[j]
				local authored = lens.Authored[j]
				local linear = getScaledTint( lensMesh.Entry, authored ).Linear
				-- More than 0 on a bone that hasn't moved means the mesh is placed wrongly.
				local shift = ent:WorldToLocal( getMatrix( ent, lensMesh ) * lensMesh.Center ):Distance( lensMesh.Center )
				local boneName = lensMesh.Bone and ent:GetBoneName( lensMesh.Bone ) or "none"
				report( "    %s: EmissiveRefractTint %g %g %g, passes %.4f %.4f %.4f of red, green, blue%s.", lensMesh.Path, authored.x, authored.y, authored.z, linear.x, linear.y, linear.z, lensMesh.Entry.HasTintTexture and ", times twice its tint texture" or "" )
				report( "      %d vertices on bone %s (%s), drawn %.2f units from its rest place.", #lensMesh.Triangles, tostring( lensMesh.Bone ), tostring( boneName ), shift )
			end
		end
	end
end, nil, "Test: prints the state of the Refract glass pass to the console and the Photon log." )

local function drawTest( mode )
	if ( mode ~= 1 ) then
		render.UpdateScreenEffectTexture( 0 )
	end
	render.OverrideDepthEnable( true, false )
	for i = 1, #this.Lenses do
		drawLens( this.Lenses[i], mode == 1 )
	end
	render.OverrideDepthEnable( false, false )
end

hook.Add( "PostDrawEffects", "Photon2.RenderBloomRefract:Test", function()
	local mode = cvarTest:GetInt()
	if ( ( mode == 0 ) or this.Failed ) then return end
	refreshIfDue()
	if ( #this.Lenses < 1 ) then return end
	cam.Start3D()
		local ok, problem = pcall( drawTest, mode )
	cam.End3D()
	if ( not ok ) then
		cleanUpAfterError()
		this.Failed = true
		warn( "Lens test failed and is off until this file is reloaded: %s", tostring( problem ) )
	end
end )
