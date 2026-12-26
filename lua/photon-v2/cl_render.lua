Photon2.Render = Photon2.Render or {}

local Render = Photon2.Render

local _, warn = Photon2.Debug.Declare( "Render" )

local surface = surface
local render = render
local cam = cam
local hook = hook
local ScrH = ScrH
local ScrW = ScrW

local mat_Copy		= Material("pp/copy")
local mat_BlurX		= Material("pp/blurx")
local mat_BlurY		= Material("pp/blury")
local mat_Bloom 	= Material("pp/bloom")
local mat_Blank 	= Material("photon/common/blank")

local rt_Store		= GetRenderTarget( "photon2/rt/store/" .. math.Round( CurTime() ), ScrW(), ScrH() )
local rt_Scene		= nil

local overlayConVar = GetConVar("ph2_debug_light_overlay")

-- Returns how much light reaches the eye from above, for the overexposure effect. Only sampled
-- once per frame.
local eyeLightFrame = -1
local eyeLightLevel = 0
local eyeLightNormal = Vector( 0, 0, 1 )

---@return number
function Photon2.Render.GetEyeLightLevel()
	local frame = FrameNumber()
	if ( frame ~= eyeLightFrame ) then
		eyeLightFrame = frame
		eyeLightLevel = render.ComputeLighting( EyePos(), eyeLightNormal ):Length()
	end
	return eyeLightLevel
end

--[[
	Preview views

	A preview view draws a single component inside a panel (see PhotonBaseEntity:CreateForUI),
	through the same passes as the world's lights and bloom. With a view, a pass only draws
	that component's lights, seen from the view's camera. Without one, it draws the world's.
--]]

---@class PhotonPreviewView
---@field Entity Entity The component's entity.
---@field Origin Vector
---@field Angles Angle
---@field FOV number
---@field X number The panel's place on the screen, in pixels.
---@field Y number
---@field W number
---@field H number
---@field ZNear number
---@field ZFar number
---@field ScreenWidth number
---@field ScreenHeight number
---@field Clip number[] Left, top, right and bottom of the part of the screen the view may change: the panel, less what its parents cut off.

-- Starts the camera a pass draws its lights with: the view's, or the current one.
---@param view? PhotonPreviewView
function Photon2.Render.StartCamera( view )
	if ( view ) then
		cam.Start3D( view.Origin, view.Angles, view.FOV, view.X, view.Y, view.W, view.H, view.ZNear, view.ZFar )
	else
		cam.Start3D()
	end
end

-- Shows a texture's stored values unchanged.
local screenCopyMaterial = CreateMaterial( "ph2_preview_screen_copy", "UnlitGeneric", {
	["$basetexture"] = "_rt_FullFrameFB",
	["$ignorez"] = "1",
	["$gammacolorread"] = "1",
	["$linearwrite"] = "1",
} )

-- Updates the copy of the screen that Refract materials sample. With a view, it only holds the
-- view's part of the screen.
---@param view? PhotonPreviewView
function Photon2.Render.UpdateRefractTexture( view )
	if ( view ) then render.UpdateScreenEffectTexture() end
	-- Refract samples whichever copy was updated last.
	render.UpdateRefractTexture()
	if ( not view ) then return end
	local width, height = view.ScreenWidth, view.ScreenHeight
	local target = render.GetPowerOfTwoTexture()
	render.PushRenderTarget( target )
	cam.Start2D()
		surface.SetDrawColor( 255, 255, 255, 255 )
		surface.SetMaterial( screenCopyMaterial )
		surface.DrawTexturedRectUV( 0, 0, target:Width(), target:Height(), view.X / width, view.Y / height, ( view.X + view.W ) / width, ( view.Y + view.H ) / height )
	cam.End2D()
	render.PopRenderTarget()
end

-- function Photon2.Render.RunQueue( domain, alternateTable )
-- 	local activeLights = domain.Active
-- 	local nextTable = alternateTable

-- 	for i=1, #activeLights do 
-- 		if ( activeLights[i] ) then
-- 			nextTable[#nextTable+1] = activeLights[i]:DoPreRender()
-- 		end
-- 		activeLights[i] = nil
-- 	end

-- 	alternateTable = activeLights
-- 	domain.Active = nextTable
-- end

function Photon2.Render.Paint2D( id, func, callback)
	local hookId = "Photon2:Paint2D/" .. tostring(id)
	hook.Add( "HUDPaint", hookId, function()
		hook.Remove( "HUDPaint", hookId )
		local success, err = pcall( func )
		if ( not success ) then
			ErrorNoHaltWithStack( err )
		end
		if ( isfunction ( callback ) ) then callback( id ) end
	end)
end


function Photon2.Render.RenderToMaterial( id, material, textureType, renderTarget, renderFunc, renderFuncParams, callback )
	Render.Paint2D( "RenderToMaterial/" .. tostring(id), function()
		surface.DisableClipping( true )
		render.PushRenderTarget( renderTarget )
		cam.Start2D()
			render.Clear( 0, 0, 0, 0, true, true )
			render.OverrideAlphaWriteEnable( true, true )
			renderFunc( renderFuncParams )
		cam.End2D()
		material:SetTexture( textureType, renderTarget )
		render.PopRenderTarget()
		surface.DisableClipping( false )
	end, callback )
end


-- Blurs render target without down sampling (for higher fidelity).
function Photon2.Render.BlurRenderTargetFullRes( rt, sizeX, sizeY, passes )
	mat_BlurX:SetTexture( "$basetexture", rt )
	mat_BlurY:SetTexture( "$basetexture", rt )
	mat_BlurX:SetFloat( "$size", sizeX )
	mat_BlurY:SetFloat( "$size", sizeY )

	render.SetColorModulation( 1, 1, 1 )
	for i=0, passes do
		render.SetMaterial( mat_BlurY )
		render.DrawScreenQuad()
		render.SetMaterial( mat_BlurX )
		render.DrawScreenQuad()
	end

end


function Photon2.Render.DrawScreenMaterial( material )
	surface.SetDrawColor( 255, 255, 255 )
	surface.SetMaterial( material )
	surface.DrawTexturedRect( 0, 0, ScrW(), ScrH() )
end

---@param texture ITexture
---@param blurSize number
---@param passes integer
function Photon2.Render.GenerateBlurredTexture( texture, blurSize, passes )
	local id = string.format("%s(blur:%s,%s)", texture:GetName(), blurSize, passes )
	local blurredTexture = GetRenderTarget( id, texture:Width(), texture:Height())
	Render.Paint2D("BlurTexture" .. tostring(id), function()
		render.CopyTexture( texture, blurredTexture )
		DisableClipping( true )
		render.PushRenderTarget( blurredTexture )
		cam.Start2D()
			-- render.Clear( 0, 0, 0, 255, true, true )
			render.OverrideAlphaWriteEnable( true, true )
			Render.BlurRenderTargetFullRes( blurredTexture, blurSize, blurSize, passes )
		cam.End2D()
		render.PopRenderTarget()
		DisableClipping( false )
	end)
	return blurredTexture
end


--[[
	Dynamic Light Manager
--]]

Photon2.Render.DynamicLighting = Photon2.Render.DynamicLighting or {
	Active = {},
	Index = 800000
}

local DynamicLighting = Photon2.Render.DynamicLighting

local dynamicLightAlternatveActive = {}

function DynamicLighting.GetNextIndex()
	DynamicLighting.Index = DynamicLighting.Index + 1
	return DynamicLighting.Index
end

function DynamicLighting.Update()
	local activeLights = DynamicLighting.Active
	local nextTable = dynamicLightAlternatveActive
	
	for i=1, #activeLights do 
		if ( activeLights[i] ) then
			nextTable[#nextTable+1] = activeLights[i]:DoPreRender()
		end
		activeLights[i] = nil
	end
	
	dynamicLightAlternatveActive = activeLights
	DynamicLighting.Active = nextTable
	
	DynamicLighting.DrawDebug()
	
end
hook.Add( "PreRender", "Photon2.ElementDynamicLight:Update", DynamicLighting.Update )

function DynamicLighting.DrawDebug()
	if ( not overlayConVar:GetBool() ) then return end
	
	local activeLights = DynamicLighting.Active
	
	local light
	cam.Start3D()
	for i=1, #activeLights do 
		light = activeLights[i]
		local angles = light.Angles
		local position = light.Position
		render.DrawLine(position, position + angles:Up() * 3, Color(0,0,255))
		render.DrawLine(position, position + angles:Right() * 3, Color(255,0,0))
		render.DrawLine(position, position + angles:Forward() * 3, Color(0,255,0))
		debugoverlay.Text( position, light.Id, 0, false )
	end
	cam.End3D()
end

hook.Add( "HUDPaint", "Photon2.DrawDynamicLightOverlay", DynamicLighting.DrawDebug )

local defaultBloomOptions = {
	HighPerformance = {
		AdditiveSourcePasses 	= 1,
		AdditiveOuterPasses 	= 1,
		AdditiveInnerPasses 	= 1,

		OuterBlurPasses 		= 1,
		OuterBlurX 				= 1,
		OuterBlurY 				= 1,

		InnerBlurPasses 		= 1,
		InnerBlurX 				= 1,
		InnerBlurY 				= 1,
		Draw2DSubtractive 		= 0,
		Draw2DAdditive 			= 0
	},
	Default = {
		AdditiveSourcePasses 	= 2,
		AdditiveOuterPasses 	= 2,
		AdditiveInnerPasses 	= 4,

		OuterBlurPasses 		= 1,
		OuterBlurX 				= 5,
		OuterBlurY 				= 5,

		InnerBlurPasses 		= 1,
		InnerBlurX 				= 1,
		InnerBlurY 				= 1,

		Draw2DSubtractive 		= 1,
		Draw2DAdditive 			= 1
	},
	Vivid = {
		AdditiveSourcePasses 	= 4,
		AdditiveOuterPasses 	= 4,
		AdditiveInnerPasses 	= 8,

		OuterBlurPasses 		= 1,
		OuterBlurX 				= 5,
		OuterBlurY 				= 5,

		InnerBlurPasses 		= 4,
		InnerBlurX 				= 1,
		InnerBlurY 				= 1,

		Draw2DSubtractive 		= 1,
		Draw2DAdditive 			= 1
	},
	Cinematic = {
		AdditiveSourcePasses 	= 4,
		AdditiveOuterPasses 	= 16,
		AdditiveInnerPasses 	= 16,

		OuterBlurPasses 		= 1,
		OuterBlurX 				= 5,
		OuterBlurY 				= 5,

		InnerBlurPasses 		= 8,
		InnerBlurX 				= 4,
		InnerBlurY 				= 0.1,

		Draw2DSubtractive 		= 1,
		Draw2DAdditive 			= 1
	},
}

-- Preset key -> the ConVar it sets and the ConVar setter to use. A preset sets only the keys
-- it lists; anything it leaves out keeps the user's current value.
local bloomPresetConVars = {
	-- 2D sprites (drawn the same way under either bloom shader)
	Draw2DSubtractive 		= { "ph2_enable_subtractive_sprites", "Int" },
	Draw2DAdditive 			= { "ph2_enable_additive_sprites", "Int" },

	-- Legacy bloom (cl_render_bloom.lua)
	AdditiveSourcePasses 	= { "ph2_bloom_add_src_passes", "Int" },
	AdditiveOuterPasses 	= { "ph2_bloom_add_outer_passes", "Float" },
	AdditiveInnerPasses 	= { "ph2_bloom_add_inner_passes", "Float" },
	OuterBlurPasses 		= { "ph2_bloom_outer_blur_passes", "Int" },
	OuterBlurX 				= { "ph2_bloom_outer_blur_x", "Float" },
	OuterBlurY 				= { "ph2_bloom_outer_blur_y", "Float" },
	InnerBlurPasses 		= { "ph2_bloom_inner_blur_passes", "Int" },
	InnerBlurX 				= { "ph2_bloom_inner_blur_x", "Float" },
	InnerBlurY 				= { "ph2_bloom_inner_blur_y", "Float" },

	-- Experimental shader bloom (cl_render_bloom_shader.lua). The presets above leave these
	-- out until their values have been tuned, so applying a preset does not touch the shader
	-- bloom. Which shader is in use (ph2_bloom_shader) is never part of a preset.
	ShaderIntensity 		= { "ph2_bloom_shader_intensity", "Float" },
	ShaderSource 			= { "ph2_bloom_shader_source", "Float" },
	ShaderSpread 			= { "ph2_bloom_shader_spread", "Float" },
	ShaderRadius 			= { "ph2_bloom_shader_radius", "Float" },
	ShaderShoulder 			= { "ph2_bloom_shader_shoulder", "Float" },
	ShaderSpill 			= { "ph2_bloom_shader_spill", "Float" },
	ShaderFringe 			= { "ph2_bloom_shader_fringe", "Float" },
	ShaderLevels 			= { "ph2_bloom_shader_levels", "Int" },
}

function Photon2.Render.GetBloomPresets()
	return defaultBloomOptions
end

---@param options string|table A preset name, or a table using the keys of bloomPresetConVars.
function Photon2.Render.ApplyBloomSettings( options )
	local preset = options
	if ( isstring( options ) ) then preset = defaultBloomOptions[options] end
	if ( not istable( preset ) ) then Error( "Invalid bloom settings: " .. tostring( options ) ); return end

	for key, value in pairs( preset --[[@as table]] ) do
		local target = bloomPresetConVars[key]
		if ( target ) then
			local convar = GetConVar( target[1] )
			convar["Set" .. target[2]]( convar, value )
		else
			warn( "Unknown bloom setting [%s] ignored.", tostring( key ) )
		end
	end
end