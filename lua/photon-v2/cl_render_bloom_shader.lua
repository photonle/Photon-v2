--[[
	Experimental shader-based bloom.

	A second bloom path, switched against the one in cl_render_bloom.lua by ph2_bloom_shader
	(the dispatch is in that file's PostDrawEffects hook). Emitters are captured in place the
	same way, then blurred through a downsample/upsample mip chain and composited in a single
	pass. All blurring and compositing happens in custom pixel shaders: sources and the build
	script are in .src/shadersrc/, compiled output in shaders/fxc/.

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
local SHADER_VERSION = 1

-- Deepest chain allowed (also the number of levels listed in the debug menu).
local MAX_LEVELS = 8
-- The smallest level must be at least this many pixels on its short side.
local MIN_LEVEL_SIZE = 8

-- shoulder(x) = 1 - exp( -x * k ). With k = 1 the curve starts with the same slope as plain x.
local SHOULDER_K = 1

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
local cvarLevels = GetConVar( "ph2_bloom_shader_levels" )
local cvarFloat = GetConVar( "ph2_bloom_shader_float" )
local cvarDebug = GetConVar( "ph2_bloom_shader_debug" )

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

	-- Upsample. c0 = lower level texel size, destination size. c1 = uv fix, radius, spread.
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
			["$c1_z"] = 0,
		} )
	end

	-- Composite. c0 = intensity, source gain, shoulder, k. c1 = destination size, uv fix.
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
	} )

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

-- Per-frame values, reused to avoid allocating every frame.
local tunables = {
	UVFix = UV_FIX,
	Spread = 0,
	Intensity = 0,
}

-- Pushes the global tunables into the chain's materials.
local function applyTunables( chain, destinationWidth, destinationHeight )
	local uvFix = UV_FIX
	local spread = math.max( cvarSpread:GetFloat(), 0 )
	local radius = math.max( cvarRadius:GetFloat(), 0 )
	local intensity = cvarIntensity:GetFloat() / sumOfSpreadPowers( spread, chain.Levels )

	for i = 1, chain.Levels do
		chain.DownMaterials[i]:SetFloat( "$c1_x", uvFix )
	end

	for i = 1, chain.Levels - 1 do
		local material = chain.UpMaterials[i]
		material:SetFloat( "$c1_x", uvFix )
		material:SetFloat( "$c1_y", radius )
		material:SetFloat( "$c1_z", spread )
	end

	local composite = chain.CompositeMaterial
	composite:SetFloat( "$c0_x", intensity )
	composite:SetFloat( "$c0_y", cvarSource:GetFloat() )
	composite:SetFloat( "$c0_z", math.Clamp( cvarShoulder:GetFloat(), 0, 1 ) )
	composite:SetFloat( "$c0_w", SHOULDER_K )
	composite:SetFloat( "$c1_x", destinationWidth )
	composite:SetFloat( "$c1_y", destinationHeight )
	composite:SetFloat( "$c1_z", uvFix )

	tunables.UVFix = uvFix
	tunables.Spread = spread
	tunables.Intensity = intensity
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
--   2       up[1] times the composite intensity, before the shoulder (the bloom as added)
--   3       mesh source: mesh lights only, the sharp term added on top (gamma space, shown raw)
--   10 + i  down[i]
--   20 + i  up[i], divided by its sum of spread^k so it reads on the same scale as down[i]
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
		return chain.DebugMaterials.Down[view - 10], 1
	elseif ( ( view > 20 ) and ( view <= 20 + levels ) ) then
		local level = view - 20
		return chain.DebugMaterials.Up[level], 1 / sumOfSpreadPowers( tunables.Spread, levels - level + 1 )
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
			Photon2.RenderLightMesh.DrawBloom()
			refract.DrawGlass()
			Photon2.RenderLight2D.DrawBloom()
		cam.End3D()
	else
		cam.Start3D()
			Photon2.RenderLightMesh.Render()
			-- Mesh lights alone, before DrawBloom() redraws the same meshes in their flat bloom
			-- colour over the top (same point as rtMeshSource in the standard path).
			render.CopyRenderTargetToTexture( chain.MeshSource )
			Photon2.RenderLightMesh.DrawBloom()
			Photon2.RenderLight2D.DrawBloom()
		cam.End3D()
	end

	-- 2. 8-bit, gamma space, emitters on black.
	render.CopyRenderTargetToTexture( chain.Capture )

	-- In a render hook ScrW()/ScrH() give the active viewport: the composite's destination.
	local destinationWidth, destinationHeight = ScrW(), ScrH()
	applyTunables( chain, destinationWidth, destinationHeight )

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

	local view = cvarDebug:GetInt()
	if ( view ~= 0 ) then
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
