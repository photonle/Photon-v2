--[[
	Shader bloom.

	An alternative to the bloom in cl_render_bloom.lua, switched with ph2_bloom_shader. The
	lights are drawn on black, blurred through a downsample/upsample mip chain, and added to
	the scene in a single pass. The shaders' source is in .src/shadersrc/, and the compiled
	output in shaders/fxc/.

	Three effects change the color across a glow. Each is off at 0:

		ph2_bloom_shader_spill		Color Bleed: part of an overexposed channel moves into the
									others, which shifts the hue near a light's center.
		ph2_bloom_shader_fringe		Fringe: each channel spreads by a different amount, which
									tints the wide part of the glow.
		ph2_bloom_shader_burn		Highlight Burn: the bright detail of an overexposed mesh
									light burns out to white.

	Color Bleed and Highlight Burn act on what the soft clip takes off, so they do nothing
	with ph2_bloom_shader_shoulder at 0.

	The capture is 8-bit, so mesh lights are drawn to it at a fraction of full scale
	(Photon2.RenderLightMesh.CaptureReference) to leave room for a higher Brightness. The
	composite scales them back up.

	If a shader is missing or a material fails to load, the standard bloom is used instead.
--]]

Photon2.RenderBloomShader = Photon2.RenderBloomShader or {
	-- nil: not built yet. true: chain built and usable. false: failed, the standard path runs.
	---@type boolean?
	Ready = nil,
	---@type string?
	FailReason = nil,
	-- Kept across auto-refresh so material names never repeat within a session.
	BuildCount = 0,
}

local this = Photon2.RenderBloomShader

-- Names of the render targets requested this session, for the log.
---@type table<string, boolean>
this.TargetNames = this.TargetNames or {}

local info, warn, warnOnce = Photon2.Debug.Declare( "ShaderBloom" )

-- Bump after recompiling any shader. The engine caches a compiled shader by name for the
-- whole session, so a rebuilt shader under an old name is not picked up until a restart.
-- .src/shadersrc/build_shaders.ps1 reads this line to name its output.
local SHADER_VERSION = 4

-- Deepest chain allowed (also the number of levels listed in the debug menu).
local MAX_LEVELS = 8
-- The smallest level must be at least this many pixels on its short side.
local MIN_LEVEL_SIZE = 8

-- shoulder(x) = 1 - exp( -x * k ). With k = 1 the curve starts with the same slope as plain x.
local SHOULDER_K = 1

-- Rescales each channel so that Fringe doesn't change its total weight. The center of a large
-- light then keeps its color.
local NORMALISE_FRINGE = true

-- The ph2_bloom_shader_debug view that leaves the scene out.
local DEBUG_VIEW_LIGHT_ONLY = 4

-- Targets are reused by name for the whole session, so a change to either set of flags takes
-- effect only after a restart.

-- Same flags as the targets in cl_render_bloom.lua.
local SCENE_TEXTURE_FLAGS = 16 + 32768 + 32 + 4 + 8
-- Clamp S + clamp T + no mip + no LOD + render target. No point sampling, so bilinear stays on.
local CHAIN_TEXTURE_FLAGS = 4 + 8 + 256 + 512 + 32768

local function versionedShader( pass )
	return string.format( "photon2_bloom_%s_v%d_ps20b", pass, SHADER_VERSION )
end

local SHADERS = {
	Down = versionedShader( "down" ),
	Up = versionedShader( "up" ),
	Composite = versionedShader( "composite" ),
	Debug = versionedShader( "debug" ),
}
local SHADER_ORDER = { "Down", "Up", "Composite", "Debug" }

this.MaxLevels = MAX_LEVELS
this.Shaders = SHADERS

local cvarEnabled = GetConVar( "ph2_bloom_shader" )
local cvarIntensity = GetConVar( "ph2_bloom_shader_intensity" )
local cvarSource = GetConVar( "ph2_bloom_shader_source" )
local cvarSpread = GetConVar( "ph2_bloom_shader_spread" )
local cvarRadius = GetConVar( "ph2_bloom_shader_radius" )
local cvarShoulder = GetConVar( "ph2_bloom_shader_shoulder" )
local cvarSpill = GetConVar( "ph2_bloom_shader_spill" )
local cvarFringe = GetConVar( "ph2_bloom_shader_fringe" )
local cvarBurn = GetConVar( "ph2_bloom_shader_burn" )
local cvarLevels = GetConVar( "ph2_bloom_shader_levels" )
local cvarFloat = GetConVar( "ph2_bloom_shader_float" )
local cvarDebug = GetConVar( "ph2_bloom_shader_debug" )

local numbersConVars = {}

-- Creates a test convar that holds several numbers, as many as its default has.
local function createNumbersConVar( name, default, help )
	local defaults = {}
	for token in string.gmatch( default, "[^%s,]+" ) do
		defaults[#defaults + 1] = tonumber( token )
	end
	local entry = {
		ConVar = CreateClientConVar( name, default, false, false, help ),
		Name = name,
		Default = default,
		Defaults = defaults,
		Values = {},
		Text = nil,
	}
	numbersConVars[name] = entry
	return entry
end

local cvarSpillRed = createNumbersConVar( "ph2_bloom_shader_spill_r", "0.20 0.01", "Test: shader bloom Color Bleed. Shares of overexposed red that go to green and to blue." )
local cvarSpillGreen = createNumbersConVar( "ph2_bloom_shader_spill_g", "0.10 0.10", "Test: shader bloom Color Bleed. Shares of overexposed green that go to red and to blue." )
local cvarSpillBlue = createNumbersConVar( "ph2_bloom_shader_spill_b", "0.03 0.25", "Test: shader bloom Color Bleed. Shares of overexposed blue that go to red and to green." )
local cvarFringeTint = createNumbersConVar( "ph2_bloom_shader_fringe_tint", "1 1 1.15", "Test: shader bloom Fringe. Per-channel multiplier (r g b) on the spread at ph2_bloom_shader_fringe 1." )
local cvarBurnThreshold = CreateClientConVar( "ph2_bloom_shader_burn_threshold", "0.5", false, false, "Test: shader bloom Highlight Burn. Brightness of a mesh light as drawn (0 to 1) above which its detail starts to turn white.", 0, 1 )
local cvarBurnRed = createNumbersConVar( "ph2_bloom_shader_burn_r", "1 1", "Test: shader bloom Highlight Burn. How far burning red lifts green and blue. 1 1 burns to white, 1 0 to yellow." )
local cvarBurnGreen = createNumbersConVar( "ph2_bloom_shader_burn_g", "1 1", "Test: shader bloom Highlight Burn. How far burning green lifts red and blue. 1 1 burns to white." )
local cvarBurnBlue = createNumbersConVar( "ph2_bloom_shader_burn_b", "1 1", "Test: shader bloom Highlight Burn. How far burning blue lifts red and green. 1 1 burns to white." )

-- Returns the convar's numbers, or its defaults if the text isn't valid.
local function readNumbers( entry )
	local text = entry.ConVar:GetString()
	if ( text == entry.Text ) then return entry.Values end
	entry.Text = text

	local values, defaults = entry.Values, entry.Defaults
	local count, valid = 0, true
	for token in string.gmatch( text, "[^%s,]+" ) do
		count = count + 1
		local number = tonumber( token )
		if ( ( not number ) or ( number ~= number ) or ( number == math.huge ) or ( count > #defaults ) ) then
			valid = false
			break
		end
		values[count] = math.max( number, 0 )
	end

	if ( ( not valid ) or ( count ~= #defaults ) ) then
		for k = 1, #defaults do
			values[k] = defaults[k]
		end
		warn( "%s \"%s\" is not %d numbers. Using the default \"%s\".", entry.Name, text, #defaults, entry.Default )
	end
	return values
end

-- Returns the numbers of a test convar. The table is reused, so copy it to keep it.
---@param name string
---@return number[]? values nil if the name is not a test convar of this file.
function Photon2.RenderBloomShader.ReadNumbersConVar( name )
	local entry = numbersConVars[name]
	if ( not entry ) then return nil end
	return readNumbers( entry )
end

-- ScrW() and ScrH() can return the size of a secondary viewport inside a render hook, so the
-- screen size is read outside of rendering.
this.ScreenWidth, this.ScreenHeight = ScrW(), ScrH()

-- Rebuild the chain after an auto-refresh.
this.Chain = nil
this.Ready = nil
this.FailReason = nil

function Photon2.RenderBloomShader.IsEnabled()
	return cvarEnabled:GetBool()
end

-- Drops the chain, so the next Render() builds a new one.
---@param reason string
function Photon2.RenderBloomShader.Invalidate( reason )
	this.Chain = nil
	this.Ready = nil
	this.FailReason = nil
	info( "Chain invalidated: %s.", tostring( reason ) )
end

---@param reason string
local function fail( reason )
	this.Chain = nil
	this.Ready = false
	this.FailReason = reason
	warnOnce( "Shader bloom unavailable, using the standard bloom path: %s", reason )
end

-- Sum of spread^k for k = 0 .. count - 1. At least 1 for any spread >= 0.
local function sumOfSpreadPowers( spread, count )
	local sum = 0
	for k = 0, count - 1 do
		sum = sum + spread ^ k
	end
	return sum
end

-- Halves the size per level and stops before the short side drops below MIN_LEVEL_SIZE.
local function levelSizes( width, height, requested )
	local sizes = {}
	for i = 1, requested do
		width = math.floor( width / 2 )
		height = math.floor( height / 2 )
		if ( math.min( width, height ) < MIN_LEVEL_SIZE ) then break end
		sizes[i] = { width, height }
	end
	return sizes
end

-- Creates every target and material for the current screen size and settings.
-- Returns the chain, or nil and a reason.
local function buildChain()
	this.BuildCount = this.BuildCount + 1
	local build = this.BuildCount
	local width, height = this.ScreenWidth, this.ScreenHeight
	local useFloat = cvarFloat:GetBool()
	local chainFormat = useFloat and IMAGE_FORMAT_RGBA16161616F or IMAGE_FORMAT_BGRA8888
	local chainFormatName = useFloat and "RGBA16161616F" or "BGRA8888"

	info( "Building chain #%d for %dx%d, chain format %s (formats are as requested; ITexture cannot report its format).", build, width, height, chainFormatName )

	local missing = {}
	for _, key in ipairs( SHADER_ORDER ) do
		local path = "shaders/fxc/" .. SHADERS[key] .. ".vcs"
		local exists = file.Exists( path, "GAME" )
		info( "Shader file %s: %s", path, exists and "found" or "MISSING" )
		if ( not exists ) then
			missing[#missing + 1] = SHADERS[key]
		end
	end
	if ( #missing > 0 ) then
		return nil, "compiled shader not found: " .. table.concat( missing, ", " )
	end

	local requestedLevels = math.Clamp( cvarLevels:GetInt(), 1, MAX_LEVELS )
	local sizes = levelSizes( width, height, requestedLevels )
	local levels = #sizes
	if ( levels < 1 ) then
		return nil, string.format( "screen %dx%d is too small for the bloom chain", width, height )
	end
	if ( levels < requestedLevels ) then
		info( "Level count clamped from %d to %d to keep the smallest level at least %d px.", requestedLevels, levels, MIN_LEVEL_SIZE )
	end

	-- GetRenderTargetEx and CreateMaterial return the existing object for a name they have
	-- seen, and ignore the new parameters. Render targets are never freed, so they are named
	-- by size and format, to be reused when the chain is rebuilt. Materials have the build
	-- number in their name instead, as the textures they use depend on the number of levels.
	-- Names can't contain dots: anything after one is lost.
	local function targetName( label, w, h, formatName )
		return string.format( "photon2_bloomsh_%s_%dx%d_%s", label, w, h, formatName )
	end

	local function materialName( label, w, h, formatName )
		return string.format( "photon2_bloomsh_b%d_%s_%dx%d_%s", build, label, w, h, formatName )
	end

	local badTargets = {}

	local function createTarget( label, w, h, textureFlags, rtFlags, format, formatName )
		local name = targetName( label, w, h, formatName )
		local reused = this.TargetNames[name] or false
		this.TargetNames[name] = true
		local target = GetRenderTargetEx( name, w, h, RT_SIZE_NO_CHANGE, MATERIAL_RT_DEPTH_NONE, textureFlags, rtFlags, format )
		local isError = target:IsError()
		info( "Target %s: requested %dx%d %s, actual %dx%d, reused %s, IsError %s", name, w, h, formatName, target:Width(), target:Height(), tostring( reused ), tostring( isError ) )
		if ( isError ) then
			badTargets[#badTargets + 1] = name
		end
		return target
	end

	local chain = {
		Build = build,
		Width = width,
		Height = height,
		Format = chainFormatName,
		Levels = levels,
		---@type ITexture[]
		Down = {},
		---@type ITexture[]
		Up = {},
		---@type IMaterial[]
		DownMaterials = {},
		---@type IMaterial[]
		UpMaterials = {},
		DebugMaterials = { Down = {}, Up = {} },
	}

	chain.Store = createTarget( "store", width, height, SCENE_TEXTURE_FLAGS, CREATERENDERTARGETFLAGS_HDR, IMAGE_FORMAT_BGRA8888, "BGRA8888" )
	-- Mesh lights only. The composite adds these on top as the sharp part of the glow.
	chain.MeshSource = createTarget( "meshsource", width, height, SCENE_TEXTURE_FLAGS, CREATERENDERTARGETFLAGS_HDR, IMAGE_FORMAT_BGRA8888, "BGRA8888" )
	-- Everything the emitters draw. Input to the blur chain.
	chain.Capture = createTarget( "capture", width, height, SCENE_TEXTURE_FLAGS, CREATERENDERTARGETFLAGS_HDR, IMAGE_FORMAT_BGRA8888, "BGRA8888" )

	for i = 1, levels do
		chain.Down[i] = createTarget( "down" .. i, sizes[i][1], sizes[i][2], CHAIN_TEXTURE_FLAGS, 0, chainFormat, chainFormatName )
	end
	for i = 1, levels - 1 do
		chain.Up[i] = createTarget( "up" .. i, sizes[i][1], sizes[i][2], CHAIN_TEXTURE_FLAGS, 0, chainFormat, chainFormatName )
	end
	-- Nothing writes to down[N] during the upsample, so up[N] is the same target.
	chain.Up[levels] = chain.Down[levels]

	if ( #badTargets > 0 ) then
		local reason = "render target could not be created: " .. table.concat( badTargets, ", " )
		if ( useFloat ) then reason = reason .. " (try ph2_bloom_shader_float 0)" end
		return nil, reason
	end

	local badMaterials = {}

	local function createMaterial( label, shader, w, h, params )
		local name = materialName( label, w, h, chainFormatName )
		local data = {
			["$pixshader"] = shader,
			-- From the gmod_shader_guide screen-quad examples, drawn with render.DrawScreenQuad(Ex).
			["$ignorez"] = 1,
			["$vertextransform"] = 1,
			-- screenspace_general alpha-tests every pixel (alpha > 0) unless $copyalpha is set,
			-- which also disables blending. Every pass here is an opaque overwrite.
			["$copyalpha"] = 1,
			-- No automatic sRGB conversion. Gamma is handled in the shaders.
			["$linearwrite"] = 1,
			["$linearread_basetexture"] = 1,
			["$linearread_texture1"] = 1,
			["$linearread_texture2"] = 1,
		}
		for key, value in pairs( params ) do
			data[key] = value
		end
		local material = CreateMaterial( name, "screenspace_general", data )
		local isError = material:IsError()
		info( "Material %s (%s): IsError %s", name, shader, tostring( isError ) )
		if ( isError ) then
			badMaterials[#badMaterials + 1] = shader
		end
		return material
	end

	-- Downsample. c0 = source texel size, destination size. c1 = uv fix, linearise.
	for i = 1, levels do
		local source = ( i == 1 ) and chain.Capture or chain.Down[i - 1]
		local destination = chain.Down[i]
		chain.DownMaterials[i] = createMaterial( "down" .. i, SHADERS.Down, destination:Width(), destination:Height(), {
			["$basetexture"] = source:GetName(),
			["$c0_x"] = 1 / source:Width(),
			["$c0_y"] = 1 / source:Height(),
			["$c0_z"] = destination:Width(),
			["$c0_w"] = destination:Height(),
			["$c1_x"] = 1,
			["$c1_y"] = ( i == 1 ) and 1 or 0,
		} )
	end

	-- Upsample. c0 = lower level texel size, destination size. c1 = uv fix, radius.
	-- c2 = per-channel spread. c3 = per-channel output scale.
	for i = levels - 1, 1, -1 do
		local lower = chain.Up[i + 1]
		local destination = chain.Up[i]
		chain.UpMaterials[i] = createMaterial( "up" .. i, SHADERS.Up, destination:Width(), destination:Height(), {
			["$basetexture"] = lower:GetName(),
			["$texture1"] = chain.Down[i]:GetName(),
			["$c0_x"] = 1 / lower:Width(),
			["$c0_y"] = 1 / lower:Height(),
			["$c0_z"] = destination:Width(),
			["$c0_w"] = destination:Height(),
			["$c1_x"] = 1,
			["$c1_y"] = 1,
			["$c2_x"] = 0,
			["$c2_y"] = 0,
			["$c2_z"] = 0,
			["$c3_x"] = 1,
			["$c3_y"] = 1,
			["$c3_z"] = 1,
		} )
	end

	-- Composite. c0 = intensity, source gain, shoulder, k. c1 = destination size, uv fix,
	-- scene gain. c2 = spill red to green, red to blue, green to red, green to blue.
	-- c3 = spill blue to red, blue to green, burn strength, burn threshold.
	-- The burn weights are set through $viewprojmat (see burnWeights).
	chain.CompositeMaterial = createMaterial( "composite", SHADERS.Composite, width, height, {
		["$basetexture"] = chain.Store:GetName(),
		["$texture1"] = chain.Up[1]:GetName(),
		["$texture2"] = chain.MeshSource:GetName(),
		["$c0_x"] = 0,
		["$c0_y"] = 0,
		["$c0_z"] = 0,
		["$c0_w"] = SHOULDER_K,
		["$c1_x"] = width,
		["$c1_y"] = height,
		["$c1_z"] = 1,
		["$c1_w"] = 1,
		["$c2_x"] = 0,
		["$c2_y"] = 0,
		["$c2_z"] = 0,
		["$c2_w"] = 0,
		["$c3_x"] = 0,
		["$c3_y"] = 0,
		["$c3_z"] = 0,
		["$c3_w"] = 0,
	} )

	chain.ReferenceMaterial = CreateMaterial( "photon2_bloomsh_reference", "UnlitGeneric", {
		["$basetexture"] = "color/white",
		["$ignorez"] = 1,
		["$nocull"] = 1,
	} )
	if ( chain.ReferenceMaterial:IsError() ) then
		badMaterials[#badMaterials + 1] = "UnlitGeneric (capture reference)"
	end

	-- Debug views. c0 = gain, sqrt, destination size. c1 = uv fix.
	local function createDebugMaterial( label, texture, useSqrt )
		return createMaterial( "debug_" .. label, SHADERS.Debug, width, height, {
			["$basetexture"] = texture:GetName(),
			["$c0_x"] = 1,
			["$c0_y"] = useSqrt and 1 or 0,
			["$c0_z"] = width,
			["$c0_w"] = height,
			["$c1_x"] = 1,
		} )
	end

	chain.DebugMaterials.Store = createDebugMaterial( "store", chain.Store, false )
	-- The captures are gamma space already: shown raw.
	chain.DebugMaterials.Capture = createDebugMaterial( "capture", chain.Capture, false )
	chain.DebugMaterials.MeshSource = createDebugMaterial( "meshsource", chain.MeshSource, false )
	-- Chain levels are linear: shown through sqrt.
	for i = 1, levels do
		chain.DebugMaterials.Down[i] = createDebugMaterial( "down" .. i, chain.Down[i], true )
	end
	for i = 1, levels - 1 do
		chain.DebugMaterials.Up[i] = createDebugMaterial( "up" .. i, chain.Up[i], true )
	end
	chain.DebugMaterials.Up[levels] = chain.DebugMaterials.Down[levels]

	if ( #badMaterials > 0 ) then
		return nil, "material failed to load for shader: " .. table.concat( badMaterials, ", " )
	end

	return chain
end

---@return boolean ready
function Photon2.RenderBloomShader.BuildChain()
	this.Chain = nil
	local ok, chain, reason = pcall( buildChain )
	if ( not ok ) then
		fail( "error while building the chain: " .. tostring( chain ) )
	elseif ( not chain ) then
		fail( reason or "unknown reason" )
	else
		this.Chain = chain
		this.Ready = true
		this.FailReason = nil
	end
	info( "Chain #%d build finished. Ready: %s", this.BuildCount, tostring( this.Ready ) )
	return this.Ready
end

-- Half-pixel UV correction in the shaders: 1 on, 0 off.
local UV_FIX = 0

-- c0 to c3 are all in use, so the burn weights go through $viewprojmat, which reaches the pixel
-- shader one row per register from c11. Rows 1 to 3 hold the pairs of red, green and blue.
local burnWeights = Matrix()

local tunables = {
	UVFix = UV_FIX,
	Spread = 0,
	Intensity = 0,
	-- Brings the capture back to full scale: 1 / reference ^ 2.
	CaptureGain = 1,
}

local referenceColor = Vector( 1, 1, 1 )

-- Multiplies the scene target by the capture reference, for what the mesh lights' own draw left
-- behind under a translucent bloom material.
local function scaleCapture( chain, reference )
	if ( reference == 1 ) then return end
	local material = chain.ReferenceMaterial
	referenceColor:SetUnpacked( reference, reference, reference )
	material:SetVector( "$color", referenceColor )
	render.OverrideBlend( true, BLEND_DST_COLOR, BLEND_ZERO, BLENDFUNC_ADD, BLEND_ZERO, BLEND_ONE, BLENDFUNC_ADD )
		render.SetMaterial( material )
		render.DrawScreenQuad()
	render.OverrideBlend( false )
end

-- Pushes the global tunables into the chain's materials.
local function applyTunables( chain, destinationWidth, destinationHeight, view, reference )
	local uvFix = UV_FIX
	local levels = chain.Levels
	local spread = math.max( cvarSpread:GetFloat(), 0 )
	local radius = math.max( cvarRadius:GetFloat(), 0 )
	local spreadSum = sumOfSpreadPowers( spread, levels )
	local captureGain = 1 / ( reference * reference )
	local intensity = cvarIntensity:GetFloat() / spreadSum * captureGain

	-- Fringe
	local fringe = math.max( cvarFringe:GetFloat(), 0 )
	local tint = readNumbers( cvarFringeTint )
	local spreadR = spread * math.max( 1 + fringe * ( tint[1] - 1 ), 0 )
	local spreadG = spread * math.max( 1 + fringe * ( tint[2] - 1 ), 0 )
	local spreadB = spread * math.max( 1 + fringe * ( tint[3] - 1 ), 0 )

	-- Brings each channel's total weight back to that of the scalar spread.
	local scaleR, scaleG, scaleB = 1, 1, 1
	if ( NORMALISE_FRINGE ) then
		scaleR = spreadSum / sumOfSpreadPowers( spreadR, levels )
		scaleG = spreadSum / sumOfSpreadPowers( spreadG, levels )
		scaleB = spreadSum / sumOfSpreadPowers( spreadB, levels )
	end

	-- Color Bleed
	local spill = math.max( cvarSpill:GetFloat(), 0 )
	local fromRed = readNumbers( cvarSpillRed )
	local fromGreen = readNumbers( cvarSpillGreen )
	local fromBlue = readNumbers( cvarSpillBlue )

	-- Highlight Burn
	local burn = math.max( cvarBurn:GetFloat(), 0 )
	local burnThreshold = math.Clamp( cvarBurnThreshold:GetFloat(), 0, 1 )
	local burnRed = readNumbers( cvarBurnRed )
	local burnGreen = readNumbers( cvarBurnGreen )
	local burnBlue = readNumbers( cvarBurnBlue )
	burnWeights:SetField( 1, 1, burnRed[1] )
	burnWeights:SetField( 1, 2, burnRed[2] )
	burnWeights:SetField( 2, 1, burnGreen[1] )
	burnWeights:SetField( 2, 2, burnGreen[2] )
	burnWeights:SetField( 3, 1, burnBlue[1] )
	burnWeights:SetField( 3, 2, burnBlue[2] )

	local sceneGain = ( view == DEBUG_VIEW_LIGHT_ONLY ) and 0 or 1

	for i = 1, levels do
		chain.DownMaterials[i]:SetFloat( "$c1_x", uvFix )
	end

	for i = 1, levels - 1 do
		local material = chain.UpMaterials[i]
		local isFirst = ( i == 1 )
		material:SetFloat( "$c1_x", uvFix )
		material:SetFloat( "$c1_y", radius )
		material:SetFloat( "$c2_x", spreadR )
		material:SetFloat( "$c2_y", spreadG )
		material:SetFloat( "$c2_z", spreadB )
		material:SetFloat( "$c3_x", isFirst and scaleR or 1 )
		material:SetFloat( "$c3_y", isFirst and scaleG or 1 )
		material:SetFloat( "$c3_z", isFirst and scaleB or 1 )
	end

	local composite = chain.CompositeMaterial
	composite:SetFloat( "$c0_x", intensity )
	composite:SetFloat( "$c0_y", cvarSource:GetFloat() )
	composite:SetFloat( "$c0_z", math.Clamp( cvarShoulder:GetFloat(), 0, 1 ) )
	composite:SetFloat( "$c0_w", SHOULDER_K )
	composite:SetFloat( "$c1_x", destinationWidth )
	composite:SetFloat( "$c1_y", destinationHeight )
	composite:SetFloat( "$c1_z", uvFix )
	composite:SetFloat( "$c1_w", sceneGain )
	composite:SetFloat( "$c2_x", fromRed[1] * spill )
	composite:SetFloat( "$c2_y", fromRed[2] * spill )
	composite:SetFloat( "$c2_z", fromGreen[1] * spill )
	composite:SetFloat( "$c2_w", fromGreen[2] * spill )
	composite:SetFloat( "$c3_x", fromBlue[1] * spill )
	composite:SetFloat( "$c3_y", fromBlue[2] * spill )
	composite:SetFloat( "$c3_z", burn )
	composite:SetFloat( "$c3_w", burnThreshold )
	composite:SetMatrix( "$viewprojmat", burnWeights )

	tunables.UVFix = uvFix
	tunables.Spread = spread
	tunables.Intensity = intensity
	tunables.CaptureGain = captureGain
end

---@param target ITexture
---@param material IMaterial
local function drawToTarget( target, material )
	render.PushRenderTarget( target )
		render.SetMaterial( material )
		render.DrawScreenQuad()
	render.PopRenderTarget()
end

-- ph2_bloom_shader_debug views:
--   1       capture: everything the emitters draw
--   2       up[1] times the composite intensity, before Color Bleed and the shoulder
--   3       mesh lights only
--   4       the composite without the scene (DEBUG_VIEW_LIGHT_ONLY)
--   10 + i  down[i]
--   20 + i  up[i], scaled to match down[i]
-- Returns the material and its gain, or nil if the view does not exist.
local function getDebugView( chain, view )
	local levels = chain.Levels
	if ( view == 1 ) then
		return chain.DebugMaterials.Capture, 1
	elseif ( view == 2 ) then
		return chain.DebugMaterials.Up[1], tunables.Intensity
	elseif ( view == 3 ) then
		return chain.DebugMaterials.MeshSource, 1
	elseif ( ( view > 10 ) and ( view <= 10 + levels ) ) then
		return chain.DebugMaterials.Down[view - 10], tunables.CaptureGain
	elseif ( ( view > 20 ) and ( view <= 20 + levels ) ) then
		local level = view - 20
		return chain.DebugMaterials.Up[level], tunables.CaptureGain / sumOfSpreadPowers( tunables.Spread, levels - level + 1 )
	end
	return nil
end

local function drawDebugView( chain, view, destinationWidth, destinationHeight )
	local material, gain = getDebugView( chain, view )
	if ( not material ) then
		warnOnce( "ph2_bloom_shader_debug %d is not a view with %d levels. Showing normal output.", view, chain.Levels )
		return
	end
	material:SetFloat( "$c0_x", gain )
	material:SetFloat( "$c0_z", destinationWidth )
	material:SetFloat( "$c0_w", destinationHeight )
	material:SetFloat( "$c1_x", tunables.UVFix )
	render.SetMaterial( material )
	render.DrawScreenQuad()
end

-- Draws the frame's bloom. Returns false, having drawn nothing, if the chain isn't usable.
---@param preview? PhotonPreviewView Draws a preview's bloom instead of the world's.
---@return boolean drawn
function Photon2.RenderBloomShader.Render( preview )
	if ( this.Ready == false ) then return false end
	if ( not this.Chain ) then
		if ( not this.BuildChain() ) then return false end
	end
	local chain = this.Chain

	local reference = Photon2.RenderLightMesh.CaptureReference or 1

	-- 1. Capture the emitters in place, on black, depth-tested against the real scene.
	render.CopyRenderTargetToTexture( chain.Store )
	render.Clear( 0, 0, 0, 255, false, true )
	local startCamera = Photon2.Render.StartCamera
	local refract = Photon2.RenderBloomRefract
	if ( refract and refract.IsActive( preview ) ) then
		-- Each capture starts from black, so that nothing is refracted twice. 2D shapes are drawn
		-- after the lenses, as they are in the scene.
		startCamera( preview )
			Photon2.RenderLightMesh.DrawLights( preview )
			refract.DrawGlass( preview )
			render.CopyRenderTargetToTexture( chain.MeshSource )
		cam.End3D()
		render.Clear( 0, 0, 0, 255, false, true )
		startCamera( preview )
			Photon2.RenderLightMesh.DrawLights( preview )
		cam.End3D()
		scaleCapture( chain, reference )
		startCamera( preview )
			Photon2.RenderLightMesh.DrawBloom( true, preview )
			refract.DrawGlass( preview )
			Photon2.RenderLight2D.DrawBloom( reference, preview )
		cam.End3D()
	else
		startCamera( preview )
			Photon2.RenderLightMesh.DrawLights( preview )
			-- Mesh lights only, before DrawBloom() draws over them in their flat bloom color.
			render.CopyRenderTargetToTexture( chain.MeshSource )
		cam.End3D()
		scaleCapture( chain, reference )
		startCamera( preview )
			Photon2.RenderLightMesh.DrawBloom( true, preview )
			Photon2.RenderLight2D.DrawBloom( reference, preview )
		cam.End3D()
	end

	-- 2. Store the capture.
	render.CopyRenderTargetToTexture( chain.Capture )

	-- The active viewport, which is the composite's destination.
	local destinationWidth, destinationHeight = ScrW(), ScrH()
	local view = cvarDebug:GetInt()
	applyTunables( chain, destinationWidth, destinationHeight, view, reference )

	-- 3. Downsample. The first level also linearises.
	for i = 1, chain.Levels do
		drawToTarget( chain.Down[i], chain.DownMaterials[i] )
	end

	-- 4. Upsample, smallest level first. up[N] is down[N].
	for i = chain.Levels - 1, 1, -1 do
		drawToTarget( chain.Up[i], chain.UpMaterials[i] )
	end

	-- A preview's glow stays inside its panel, so the rest of the screen is put back first.
	if ( preview ) then
		local restore = chain.DebugMaterials.Store
		restore:SetFloat( "$c0_z", destinationWidth )
		restore:SetFloat( "$c0_w", destinationHeight )
		restore:SetFloat( "$c1_x", tunables.UVFix )
		render.SetMaterial( restore )
		render.DrawScreenQuad()
		local clip = preview.Clip
		render.SetScissorRect( clip[1], clip[2], clip[3], clip[4], true )
	end

	-- 5. Composite on the scene target: restores the scene and adds the bloom in one opaque pass.
	render.SetMaterial( chain.CompositeMaterial )
	render.DrawScreenQuad()

	if ( ( view ~= 0 ) and ( view ~= DEBUG_VIEW_LIGHT_ONLY ) ) then
		drawDebugView( chain, view, destinationWidth, destinationHeight )
	end

	if ( preview ) then render.SetScissorRect( 0, 0, 0, 0, false ) end

	return true
end

hook.Add( "OnScreenSizeChanged", "Photon2.RenderBloomShader:ScreenSize", function( oldWidth, oldHeight, newWidth, newHeight )
	this.ScreenWidth, this.ScreenHeight = newWidth or ScrW(), newHeight or ScrH()
	this.Invalidate( string.format( "screen size changed to %dx%d", this.ScreenWidth, this.ScreenHeight ) )
end )

cvars.AddChangeCallback( "ph2_bloom_shader_levels", function()
	this.Invalidate( "ph2_bloom_shader_levels changed" )
end, "Photon2.RenderBloomShader" )

cvars.AddChangeCallback( "ph2_bloom_shader_float", function()
	this.Invalidate( "ph2_bloom_shader_float changed" )
end, "Photon2.RenderBloomShader" )

-- Turning the path back on after a failure gets one more attempt.
cvars.AddChangeCallback( "ph2_bloom_shader", function( name, oldValue, newValue )
	if ( ( tonumber( newValue ) or 0 ) ~= 0 and ( this.Ready == false ) ) then
		this.Invalidate( "ph2_bloom_shader enabled after a failure" )
	end
end, "Photon2.RenderBloomShader" )
