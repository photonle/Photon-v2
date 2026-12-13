--[[
	Refract lenses and the shader bloom (experimental).

	The engine's Refract lens bends and tints whatever is in the framebuffer when the lens is
	drawn. The bloom is added after that, so it never passes through the lens. Compositing the
	bloom earlier does pass it through, but the lens tint then caps its brightness and every
	other translucent covers it.

	This file redraws only the lens surfaces over the bloom's emitter capture (emitters on
	black, before the blur and before the intensity gain). The lens shapes and tints the light
	at its nominal brightness, the gain is applied afterwards, and the glow stays on top of
	everything as it is now.

	The lens surfaces are lifted out of each model with util.GetModelMeshes, the way
	cl_mesh_cache.lua does for mesh lights, and drawn as meshes with the lens's own Refract
	material. Redrawing the model itself with every other material hidden does not work:
	render.MaterialOverrideByIndex only reaches 32 materials and vehicles have more.

	Which lenses are redrawn is declared by components, per material of the component's model
	(the vehicle's model for a virtual component):

		COMPONENT.Materials = {
			["sentry/91caprice/lights_refract"] = {
				EmissiveRefract = true,
				EmissiveRefractTint = Vector( 1, 1, 1 ),
			},
		}

	EmissiveRefract        redraw this material's surfaces in the glass pass. It must use the
	                       Refract shader.
	EmissiveRefractTint    optional per-channel multiplier on the lens's $refracttint colour, in
	                       the glass pass only, as if the colour in the .vmt had been edited.
	                       Vector( 1, 6, 1 ) on a {200 15 10} lens acts like {200 90 10}.

	ph2_bloom_shader_refract     the glass pass in the shader bloom capture. On by default,
	                             and in the settings as "Lens Refraction".

	Test switches, none of them saved:
	ph2_lens_auto 1              also redraw every undeclared Refract material on a Photon
	                             vehicle, its children, components and props
	ph2_lens_test                draws over the finished frame, to check each step by eye:
	    1  lens surfaces, flat magenta (are the right surfaces found, and do they line up?)
	    2  lens surfaces with their own Refract material (does Refract work on a mesh?)
	ph2_lens_transform           how a lens mesh is placed, if test 1 does not line up:
	    0  bone matrix x bind matrix   1  bone matrix x inverse bind matrix   2  entity only
	ph2_lens_format              vertex format of the mesh drawn with Refract:
	    0  taken from the Refract material   1  default
	ph2_lens_tint_scale "r g b"  multiplies every lens's EmissiveRefractTint, for trying values
	                             live before writing them into a component
	ph2_lens_dump                prints the state of the glass pass, also to the log file

	What a tint can and cannot do. The capture is 8-bit, so a channel stops rising once
	light x tint reaches full. A red light is already at full red in the capture, so the red
	value has no effect past about 1.2 on a {200 15 10} lens. And a tint only multiplies: a
	channel the light does not have stays black at any value. Photon's red mesh states have
	green in DrawColor but none in BloomColor. A lens coloured by a $refracttinttexture has
	one tint for all its zones, so a value that suits its red zone also acts on its amber
	and clear zones.
--]]

Photon2.RenderBloomRefract = Photon2.RenderBloomRefract or {}

local this = Photon2.RenderBloomRefract

-- Auto-refresh: scan again with the reloaded code.
---@type table<string, table>
this.ModelCache = {}
this.Lenses = {}
this.NextRefresh = 0
this.Failed = false

local info, warn, warnOnce = Photon2.Debug.Declare( "BloomRefract" )

local cvarRefract = GetConVar( "ph2_bloom_shader_refract" )
local cvarTest = CreateClientConVar( "ph2_lens_test", "0", false, false, "Test: 1 lens surfaces magenta, 2 lens surfaces with their Refract material." )
local cvarTransform = CreateClientConVar( "ph2_lens_transform", "0", false, false, "Test: 0 bone x bind, 1 bone x inverse bind, 2 entity transform only.", 0, 2 )
local cvarFormat = CreateClientConVar( "ph2_lens_format", "0", false, false, "Test: 0 mesh format from the Refract material, 1 default mesh format.", 0, 1 )
local cvarAuto = CreateClientConVar( "ph2_lens_auto", "0", false, false, "Test: 1 also redraws every Refract material on a Photon vehicle that no component declares.", 0, 1 )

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

-- A material path as this file keys it: lower case, forward slashes, without "materials/"
-- or ".vmt".
local function normalizePath( path )
	local key = string.lower( string.Trim( path ) )
	key = string.gsub( key, "\\", "/" )
	key = string.gsub( key, "^materials/", "" )
	key = string.gsub( key, "%.vmt$", "" )
	return key
end

-- ph2_lens_tint_scale as three numbers. Parsed again only when the string changes.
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

-- How the engine reads $refracttint (CBaseVSShader::SetPixelShaderConstantGammaToLinear): a
-- value up to 1 is a gamma colour and is converted to linear, with 0.95 and above becoming 1;
-- a value above 1 is used as it is. The shader multiplies the light by the result in linear
-- space.
local TINT_GAMMA = 2.2

local function tintToLinear( value )
	if ( value > 1 ) then return value end
	if ( value >= 0.95 ) then return 1 end
	return math.max( value, 0 ) ^ TINT_GAMMA
end

-- The value to set so that the engine ends up with this linear tint.
local function linearToTint( linear )
	if ( linear > 1 ) then return linear end
	if ( linear >= 0.945 ) then return 1 end
	return math.min( linear ^ ( 1 / TINT_GAMMA ), 0.949 )
end

-- The tint a lens uses in the glass pass: its colour times its EmissiveRefractTint times
-- ph2_lens_tint_scale, carried through the same gamma curve past 1 so the response has no
-- flat spots or jumps of its own. Kept per combination and logged when first worked out, so
-- the log shows each new value arriving.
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

-- Splits a triangle list by the bone each triangle follows (the primary bone of its first
-- vertex; -1 when it has none). Returns the groups keyed by bone, and the bones in order.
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

-- One entry per lens material, however many meshes or entities use it. The glass pass
-- changes $envmaptint and $refracttint for its draws and puts them back afterwards. The
-- values to put back are read from the .vmt once, never from the live material: a material
-- shared by two meshes would otherwise be read while it is already changed, and the changed
-- value would be written back as the original.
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
		-- The shader then multiplies the light by twice this texture as well.
		HasTintTexture = ( values and values["$refracttinttexture"] ~= nil ) or false,
		-- Both default to white in the shader.
		RefractTint = refractTint or Vector( 1, 1, 1 ),
		EnvmapTint = envmapTint or Vector( 1, 1, 1 ),
	}
	local tint = entry.RefractTint
	entry.LinearTint = Vector( tintToLinear( tint.x ), tintToLinear( tint.y ), tintToLinear( tint.z ) )
	-- Also repairs a material an earlier version of this file left changed.
	material:SetVector( "$refracttint", entry.RefractTint )
	material:SetVector( "$envmaptint", entry.EnvmapTint )
	info( "Lens material %s: refract tint %s, envmap tint %s", path, tostring( entry.RefractTint ), tostring( entry.EnvmapTint ) )

	this.Materials[key] = entry
	return entry
end

-- Everything this file needs to know about a model, cached per model:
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
			-- One model mesh is every surface with that material, on whatever bones they are:
			-- the CVPI's red lens mesh covers the tail lights, the trunk and all four doors.
			-- Each bone's share becomes its own lens mesh, placed by that bone.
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

-- Rebuilds this.Lenses: one record per entity that has a lens to redraw, with its lens
-- meshes and each mesh's EmissiveRefractTint. Components are read again every time, so a
-- reloaded component file takes effect within REFRESH_INTERVAL.
local function refresh()
	local auto = cvarAuto:GetBool()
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
				elseif ( auto ) then
					declaredFor( ent )
				end
			end
		end
		if ( auto ) then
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
	for _, ent in ipairs( entities ) do
		local declared = declaredBy[ent]
		local model = ent:GetModel()
		local scan = model and scanModel( model )
		if ( scan ) then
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
			if ( #meshes > 0 ) then
				lenses[#lenses + 1] = { Entity = ent, Meshes = meshes, Authored = authored, Tints = {} }
			end
		end
	end

	if ( #lenses ~= #this.Lenses ) then
		info( "Entities with a lens: %d.", #lenses )
	end
	this.Lenses = lenses
end

local function refreshIfDue()
	local now = RealTime()
	if ( now < this.NextRefresh ) then return end
	this.NextRefresh = now + REFRESH_INTERVAL
	refresh()
end

-- Builds the mesh on first use. One per vertex format, so ph2_lens_format can be flipped live.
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

-- Draws every lens mesh of one entity, with flatMaterial or with its own Refract material.
-- With tinted, each mesh's $refracttint is set to its glass pass tint first; the caller
-- puts the materials back afterwards.
local function drawLens( lens, flat, tinted )
	local ent = lens.Entity
	if ( ( not IsValid( ent ) ) or ent:GetNoDraw() ) then return end
	local fromMaterial = ( not flat ) and ( cvarFormat:GetInt() == 0 )
	local tints
	if ( tinted ) then
		getTintScale()
		if ( lens.TintVersion ~= tintScaleVersion ) then
			for i = 1, #lens.Meshes do
				lens.Tints[i] = getScaledTint( lens.Meshes[i].Entry, lens.Authored[i] ).Tint
			end
			lens.TintVersion = tintScaleVersion
		end
		tints = lens.Tints
	end
	for i = 1, #lens.Meshes do
		local lensMesh = lens.Meshes[i]
		-- Per draw, not per material: two vehicles may give the same material different tints.
		if ( tints ) then lensMesh.Material:SetVector( "$refracttint", tints[i] ) end
		cam.PushModelMatrix( getMatrix( ent, lensMesh ), true )
			render.SetMaterial( flat and flatMaterial or lensMesh.Material )
			getMesh( lensMesh, fromMaterial ):Draw()
		cam.PopModelMatrix()
	end
end

local savedFogMode

local function drawGlass()
	-- The lens samples this copy: the emitters on black, as drawn so far.
	render.UpdateRefractTexture()
	savedFogMode = render.GetFogMode()
	render.FogMode( MATERIAL_FOG_NONE )
	render.OverrideDepthEnable( true, false )
	for _, entry in pairs( this.Materials ) do
		-- Reflections must not end up in the capture, or every lens would glow.
		entry.Material:SetVector( "$envmaptint", zeroTint )
	end
	-- Only the light is tinted with the scaled colour. The lens in the scene keeps its own.
	for i = 1, #this.Lenses do
		drawLens( this.Lenses[i], false, true )
	end
	for _, entry in pairs( this.Materials ) do
		entry.Material:SetVector( "$envmaptint", entry.EnvmapTint )
		entry.Material:SetVector( "$refracttint", entry.RefractTint )
	end
	render.OverrideDepthEnable( false, false )
	render.FogMode( savedFogMode )
	savedFogMode = nil
end

local function cleanUpAfterError()
	render.OverrideDepthEnable( false, false )
	for _, entry in pairs( this.Materials ) do
		entry.Material:SetVector( "$envmaptint", entry.EnvmapTint )
		entry.Material:SetVector( "$refracttint", entry.RefractTint )
	end
	if ( savedFogMode ) then
		render.FogMode( savedFogMode )
		savedFogMode = nil
	end
end

-- True when the bloom capture should run the glass pass this frame.
---@return boolean
function Photon2.RenderBloomRefract.IsActive()
	if ( this.Failed or ( not cvarRefract:GetBool() ) ) then return false end
	refreshIfDue()
	return #this.Lenses > 0
end

-- Redraws every lens over the current render target. Call inside cam.Start3D(), with the
-- emitters already drawn on black.
function Photon2.RenderBloomRefract.DrawGlass()
	local ok, problem = pcall( drawGlass )
	if ( not ok ) then
		cleanUpAfterError()
		this.Failed = true
		warn( "Glass pass failed and is off until this file is reloaded: %s", tostring( problem ) )
	end
end

-- Console and log file both, so the result can be read back afterwards.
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
	if ( #this.Lenses < 1 ) then
		report( "  No lens to redraw. A component declares one with COMPONENT.Materials[\"path\"] = { EmissiveRefract = true }; ph2_lens_auto 1 takes every Refract material." )
	end
	for i = 1, #this.Lenses do
		local lens = this.Lenses[i]
		local ent = lens.Entity
		if ( IsValid( ent ) ) then
			report( "  %s %s, drawn: %s", tostring( ent ), tostring( ent:GetModel() ), tostring( not ent:GetNoDraw() ) )
			for j = 1, #lens.Meshes do
				local lensMesh = lens.Meshes[j]
				local authored = lens.Authored[j]
				local linear = getScaledTint( lensMesh.Entry, authored ).Linear
				-- 0 when the bone is where the model's rest pose has it. More than that on a
				-- bone that has not moved means the mesh is being placed wrongly.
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
		render.UpdateRefractTexture()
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
