--[[
	Experimental shader-based bloom.

	A second bloom path, switched against the one in cl_render_bloom.lua by ph2_bloom_shader
	(the dispatch is in that file's PostDrawEffects hook). Emitters are captured in place the
	same way, then blurred through a downsample/upsample mip chain and composited in a single
	pass. All blurring and compositing happens in custom pixel shaders: sources and the build
	script are in .src/shadersrc/, compiled output in shaders/fxc/.

	Three global tone mapping effects change the colour across a glow. All are off at 0, where
	the shaders reduce to plain blur and shoulder.
	  ph2_bloom_shader_spill   Color Bleed, in the composite. Where a channel overexposes, part
	                           of its excess moves into the other channels, so the hue shifts
	                           near a light's centre and the edge of the glow keeps its colour.
	                           The excess is what the soft clip takes off, so this does nothing
	                           with ph2_bloom_shader_shoulder at 0.
	  ph2_bloom_shader_fringe  Fringe, in the upsample. Each channel gets its own spread, so one
	                           reaches further than the others and tints the wide part of the
	                           glow at any brightness.
	  ph2_bloom_shader_burn    Highlight Burn, in the composite. Where the glow overexposes,
	                           the bright detail of a mesh light's own texture burns out to
	                           white, or to the colour the burn weights give, so it still
	                           reads against the coloured glow that Color Bleed has filled in
	                           around it. Scaled by what the soft clip takes off the glow, so
	                           this too does nothing with ph2_bloom_shader_shoulder at 0.
	Color Bleed and Fringe act on the blurred result. Lens refraction
	(cl_render_bloom_refract.lua) acts on the capture before the blur, so they compose.
	Highlight Burn acts on the sharp mesh term, which otherwise keeps its authored colours, as
	do the 2D sprites drawn into the scene. Nothing after the capture knows which light a
	pixel came from, so all three are global rules; per-light variety comes from emitted colour.

	Brightness: a mesh light's Brightness (1 by default, up to 8) is how much light it gives
	per unit of area, so a small light can out-glow a large one. The capture is 8-bit and has
	no room above full scale, so the scale is moved instead: a Brightness 1 light draws its
	bloom colour at 1 / sqrt( 8 ) of full scale, about 0.35
	(Photon2.RenderLightMesh.CaptureReference), which the squaring decode makes an eighth of
	the energy, and a Brightness 8 light draws at full scale. The composite's gain is
	multiplied back up by 8, so a Brightness 1 light glows as it always did. Everything else
	in the capture is brought to the same scale: whatever the mesh lights' own draw leaves
	under a see-through bloom material is multiplied down in place (scaleCapture), and the
	2D shapes are drawn at the reference.

	Test convars, not saved, hold the weights:
	  ph2_bloom_shader_spill_r "g b"        shares of overexposed red that go to green, to blue
	  ph2_bloom_shader_spill_g "r b"        shares of overexposed green that go to red, to blue
	  ph2_bloom_shader_spill_b "r g"        shares of overexposed blue that go to red, to green
	  ph2_bloom_shader_fringe_tint "r g b"  per-channel multiplier on the spread at fringe 1
	  ph2_bloom_shader_burn_threshold       brightness of the mesh light as drawn (0 to 1)
	                                        above which Highlight Burn starts
	  ph2_bloom_shader_burn_r "g b"         how far burning red lifts green, blue
	  ph2_bloom_shader_burn_g "r b"         how far burning green lifts red, blue
	  ph2_bloom_shader_burn_b "r g"         how far burning blue lifts red, green
	                                        (all at 1 burns every colour to white; red's
	                                        at "1 0" burns red to yellow)

	If a compiled shader is missing or a material fails to load, Ready is set to false, one
	warning is logged and the standard path keeps running.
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

-- Every target name requested this session, so the build log can say which were reused.
-- Assigned here rather than above so it is also added on auto-refresh.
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

-- Fringe: when true, the level 1 upsample rescales each channel so that its total weight over
-- the chain equals the scalar spread's. A light large enough to fill every level then keeps
-- its colour at the centre, and only how each channel spreads over the radius differs. When
-- false, the output scale is 1 1 1 everywhere and a channel with a larger spread is also
-- brighter overall.
local NORMALISE_FRINGE = true

-- ph2_bloom_shader_debug view that leaves the scene out of the composite (scene gain 0). The
-- composite draws it, so it never reaches drawDebugView.
local DEBUG_VIEW_LIGHT_ONLY = 4

-- Targets are reused by name for the whole session (see buildChain), so a change to either
-- flag set below takes effect only after a restart, like a recompiled shader.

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

-- Every convar made by createNumbersConVar, by name.
local numbersConVars = {}

-- A test convar holding a fixed count of numbers, as many as its default has. Read it with
-- readNumbers.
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
		-- The current numbers, refilled in place by readNumbers.
		Values = {},
		-- The string Values was parsed from. nil until the first read.
		Text = nil,
	}
	numbersConVars[name] = entry
	return entry
end

local cvarSpillRed = createNumbersConVar( "ph2_bloom_shader_spill_r", "0.20 0.01", "Test: shader bloom Color Bleed. Shares of overexposed red that go to green and to blue." )
local cvarSpillGreen = createNumbersConVar( "ph2_bloom_shader_spill_g", "0.10 0.10", "Test: shader bloom Color Bleed. Shares of overexposed green that go to red and to blue." )
local cvarSpillBlue = createNumbersConVar( "ph2_bloom_shader_spill_b", "0.03 0.25", "Test: shader bloom Color Bleed. Shares of overexposed blue that go to red and to green." )
local cvarFringeTint = createNumbersConVar( "ph2_bloom_shader_fringe_tint", "1 1 1.15", "Test: shader bloom Fringe. Per-channel multiplier (r g b) on the spread at ph2_bloom_shader_fringe 1." )
-- A single number, so a plain convar. A test convar like the ones above: not saved.
local cvarBurnThreshold = CreateClientConVar( "ph2_bloom_shader_burn_threshold", "0.5", false, false, "Test: shader bloom Highlight Burn. Brightness of a mesh light as drawn (0 to 1) above which its detail starts to turn white.", 0, 1 )
local cvarBurnRed = createNumbersConVar( "ph2_bloom_shader_burn_r", "1 1", "Test: shader bloom Highlight Burn. How far burning red lifts green and blue. 1 1 burns to white, 1 0 to yellow." )
local cvarBurnGreen = createNumbersConVar( "ph2_bloom_shader_burn_g", "1 1", "Test: shader bloom Highlight Burn. How far burning green lifts red and blue. 1 1 burns to white." )
local cvarBurnBlue = createNumbersConVar( "ph2_bloom_shader_burn_b", "1 1", "Test: shader bloom Highlight Burn. How far burning blue lifts red and green. 1 1 burns to white." )

-- The convar's numbers, each clamped at 0. Parsed again only when the string changes, into
-- the same table, so nothing is allocated per frame. A string that does not give exactly as
-- many numbers as the default uses the default and logs one warning.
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

-- The numbers a test convar holds, as this path reads them (see readNumbers), for the tone
-- mapping window (ph2_bloom_tonemap.lua). The table is reused: copy what you keep.
---@param name string
---@return number[]? values nil if the name is not a test convar of this file.
function Photon2.RenderBloomShader.ReadNumbersConVar( name )
	local entry = numbersConVars[name]
	if ( not entry ) then return nil end
	return readNumbers( entry )
end

-- Screen size the chain is built for. Captured outside rendering because ScrW()/ScrH() inside
-- a render hook can report the active viewport, which for a secondary view (an RT camera, a
-- mirror) is not the screen.
this.ScreenWidth, this.ScreenHeight = ScrW(), ScrH()

-- Auto-refresh: build again with the reloaded code on the next frame.
this.Chain = nil
this.Ready = nil
this.FailReason = nil

function Photon2.RenderBloomShader.IsEnabled()
	return cvarEnabled:GetBool()
end

-- Drops the chain so the next Render() builds a new one. Also clears a failed state, so a
-- settings or screen size change gets another attempt.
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

	-- Compiled shaders first, before anything is allocated.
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
	-- seen and ignore the new parameters.
	--
	-- Targets are named only by what they are made from (label, size, format). A level's size
	-- depends on the screen and its own index, not on the level count, so a rebuild at the same
	-- screen size gets back the targets it already made. The engine never frees a render
	-- target; this caps the memory at one set per screen size and chain format, however often
	-- the chain is rebuilt. Every pass overwrites its whole target, so no contents carry over.
	--
	-- Materials carry the build number instead: what an upsample material reads depends on the
	-- level count, and materials hold no texture memory of their own.
	--
	-- No dots: render target names are treated like paths and lose anything after one.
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

	-- Full resolution, same parameters as the existing scene targets.
	chain.Store = createTarget( "store", width, height, SCENE_TEXTURE_FLAGS, CREATERENDERTARGETFLAGS_HDR, IMAGE_FORMAT_BGRA8888, "BGRA8888" )
	-- Mesh lights only, copied before the bloom draws paint over them (rtMeshSource in the
	-- standard path). This is the sharp term the composite adds back on top.
	chain.MeshSource = createTarget( "meshsource", width, height, SCENE_TEXTURE_FLAGS, CREATERENDERTARGETFLAGS_HDR, IMAGE_FORMAT_BGRA8888, "BGRA8888" )
	-- Everything the emitters draw. Input to the blur chain.
	chain.Capture = createTarget( "capture", width, height, SCENE_TEXTURE_FLAGS, CREATERENDERTARGETFLAGS_HDR, IMAGE_FORMAT_BGRA8888, "BGRA8888" )

	for i = 1, levels do
		chain.Down[i] = createTarget( "down" .. i, sizes[i][1], sizes[i][2], CHAIN_TEXTURE_FLAGS, 0, chainFormat, chainFormatName )
	end
	for i = 1, levels - 1 do
		chain.Up[i] = createTarget( "up" .. i, sizes[i][1], sizes[i][2], CHAIN_TEXTURE_FLAGS, 0, chainFormat, chainFormatName )
	end
	-- up[N] = down[N]. Nothing writes to it during the upsample, so it needs no target of its own.
	chain.Up[levels] = chain.Down[levels]

	if ( #badTargets > 0 ) then
		local reason = "render target could not be created: " .. table.concat( badTargets, ", " )
		if ( useFloat ) then reason = reason .. " (try ph2_bloom_shader_float 0)" end
		return nil, reason
	end

	local badMaterials = {}

	-- One material per pass per level, textures and sizes baked in at creation.
	-- Only the global tunables change per frame (see applyTunables).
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
			-- No automatic sRGB conversion anywhere. Gamma is handled in the shaders.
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
	-- The burn weights are set per frame through $viewprojmat (see burnWeights).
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

	-- Multiplies the scene target by the capture reference (see scaleCapture). Its $color is
	-- set when it is drawn.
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

-- Half-pixel UV correction in the shaders: 1 on, 0 off. It is off because the bloom lines up
-- without it, and with it on the bloom is offset the other way.
local UV_FIX = 0

-- The composite's c0 to c3 are all in use, so the six burn weights go in through
-- $viewprojmat. A matrix set on it reaches the pixel shader one row per register from c11,
-- its columns as x y z w (checked in game). Rows 1 to 3 hold the pairs of red, green and
-- blue; the rest is not read.
local burnWeights = Matrix()

-- Per-frame values, reused to avoid allocating every frame.
local tunables = {
	UVFix = UV_FIX,
	-- The scalar spread, also while Fringe gives each channel its own.
	Spread = 0,
	Intensity = 0,
	-- What brings the capture back to full scale: 1 / reference ^ 2 (see scaleCapture).
	CaptureGain = 1,
}

local referenceColor = Vector( 1, 1, 1 )

-- Multiplies everything on the scene target by the capture reference, in place: one
-- full-screen quad with a multiply blend. The mesh lights' bloom colours are drawn after it,
-- already at that scale (Photon2.RenderLightMesh.DrawBloom), so this is for what their own
-- draw left behind, which shows through a bloom material that is not opaque. A constant
-- multiply gives the same stored value whether the target blends in linear or gamma space.
local function scaleCapture( chain, reference )
	if ( reference == 1 ) then return end
	local material = chain.ReferenceMaterial
	referenceColor:SetUnpacked( reference, reference, reference )
	material:SetVector( "$color", referenceColor )
	-- Colour: destination times source. Alpha: destination kept.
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
	-- The capture holds a Brightness 1 light at the reference, and the decode squares it.
	local captureGain = 1 / ( reference * reference )
	local intensity = cvarIntensity:GetFloat() / spreadSum * captureGain

	-- Fringe. Each channel's spread is the scalar spread times 1 + fringe * ( tint - 1 ),
	-- clamped at 0: with fringe at 0 all three are the scalar spread.
	local fringe = math.max( cvarFringe:GetFloat(), 0 )
	local tint = readNumbers( cvarFringeTint )
	local spreadR = spread * math.max( 1 + fringe * ( tint[1] - 1 ), 0 )
	local spreadG = spread * math.max( 1 + fringe * ( tint[2] - 1 ), 0 )
	local spreadB = spread * math.max( 1 + fringe * ( tint[3] - 1 ), 0 )

	-- Output scale on the level 1 upsample: brings each channel's sum of spread^k back to the
	-- scalar spread's, so the composite intensity above suits all three. Each sum is at least 1.
	local scaleR, scaleG, scaleB = 1, 1, 1
	if ( NORMALISE_FRINGE ) then
		scaleR = spreadSum / sumOfSpreadPowers( spreadR, levels )
		scaleG = spreadSum / sumOfSpreadPowers( spreadG, levels )
		scaleB = spreadSum / sumOfSpreadPowers( spreadB, levels )
	end

	-- Color Bleed. The six weights times the amount: all 0 when it is 0.
	local spill = math.max( cvarSpill:GetFloat(), 0 )
	local fromRed = readNumbers( cvarSpillRed )
	local fromGreen = readNumbers( cvarSpillGreen )
	local fromBlue = readNumbers( cvarSpillBlue )

	-- Highlight Burn. The strength is the slope of the ramp above the threshold: 0 is off.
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
--   1       capture: everything the emitters draw, input to the chain (gamma space, shown raw)
--   2       up[1] times the composite intensity, before Color Bleed and the shoulder
--   3       mesh source: mesh lights only, the sharp term added on top (gamma space, shown raw)
--   4       light only: the composite without the scene, so the light exactly as it is added,
--           on black. The composite draws it (DEBUG_VIEW_LIGHT_ONLY), not this function.
--   10 + i  down[i]
--   20 + i  up[i], divided by its sum of spread^k so it reads on the same scale as down[i]
-- The 20 + i views divide by the scalar spread's sum. While Fringe is on, each channel has its
-- own spread (and up[1] its own output scale), so these read slightly off per channel.
-- The chain views are multiplied by the capture gain, so a Brightness 1 light reads at full
-- scale. Views 1 and 3 show their textures as stored: the capture at the capture reference.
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
	-- Set once per frame, right before the only draw that uses it.
	material:SetFloat( "$c0_x", gain )
	material:SetFloat( "$c0_z", destinationWidth )
	material:SetFloat( "$c0_w", destinationHeight )
	material:SetFloat( "$c1_x", tunables.UVFix )
	render.SetMaterial( material )
	render.DrawScreenQuad()
end

-- Draws the frame's bloom with the shader path. Called from the PostDrawEffects hook in
-- cl_render_bloom.lua, on the scene render target.
-- Returns false, having drawn nothing, when the chain is not usable. The caller then runs
-- the standard path for this frame.
---@return boolean drawn
function Photon2.RenderBloomShader.Render()
	if ( this.Ready == false ) then return false end
	if ( not this.Chain ) then
		if ( not this.BuildChain() ) then return false end
	end
	local chain = this.Chain

	-- The fraction of full scale a Brightness 1 light is captured at (see the header). 1, so
	-- no change of scale, if the mesh light renderer loaded does not have capture colours.
	local reference = Photon2.RenderLightMesh.CaptureReference or 1

	-- 1. Capture the emitters in place, on black, depth-tested against the real scene.
	render.CopyRenderTargetToTexture( chain.Store )
	render.Clear( 0, 0, 0, 255, false, true )
	local refract = Photon2.RenderBloomRefract
	if ( refract and refract.IsActive() ) then
		-- Lens refraction (ph2_bloom_shader_refract, cl_render_bloom_refract.lua): the lens surfaces
		-- are redrawn over the emitters, so each lens bends and tints the light behind it
		-- before the blur and the gain. 2D shapes go on after the glass, as 2D lights do in
		-- the scene. Each capture starts from black so nothing is refracted twice.
		cam.Start3D()
			Photon2.RenderLightMesh.Render()
			refract.DrawGlass()
			render.CopyRenderTargetToTexture( chain.MeshSource )
		cam.End3D()
		render.Clear( 0, 0, 0, 255, false, true )
		cam.Start3D()
			Photon2.RenderLightMesh.Render()
		cam.End3D()
		scaleCapture( chain, reference )
		cam.Start3D()
			Photon2.RenderLightMesh.DrawBloom( true )
			refract.DrawGlass()
			Photon2.RenderLight2D.DrawBloom( reference )
		cam.End3D()
	else
		cam.Start3D()
			Photon2.RenderLightMesh.Render()
			-- Mesh lights alone, before DrawBloom() redraws the same meshes in their flat bloom
			-- colour over the top (same point as rtMeshSource in the standard path).
			render.CopyRenderTargetToTexture( chain.MeshSource )
		cam.End3D()
		scaleCapture( chain, reference )
		cam.Start3D()
			Photon2.RenderLightMesh.DrawBloom( true )
			Photon2.RenderLight2D.DrawBloom( reference )
		cam.End3D()
	end

	-- 2. 8-bit, gamma space, emitters on black, a Brightness 1 light at the capture reference.
	render.CopyRenderTargetToTexture( chain.Capture )

	-- In a render hook ScrW()/ScrH() give the active viewport: the composite's destination.
	local destinationWidth, destinationHeight = ScrW(), ScrH()
	-- Read before applyTunables, which sets the composite's scene gain for the light only view.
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

	-- 5. Composite on the scene target: restores the scene and adds the bloom in one opaque pass.
	render.SetMaterial( chain.CompositeMaterial )
	render.DrawScreenQuad()

	if ( ( view ~= 0 ) and ( view ~= DEBUG_VIEW_LIGHT_ONLY ) ) then
		drawDebugView( chain, view, destinationWidth, destinationHeight )
	end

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
