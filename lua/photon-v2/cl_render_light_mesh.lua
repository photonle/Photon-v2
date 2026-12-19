Photon2.RenderLightMesh = Photon2.RenderLightMesh or {
	---@type PhotonElementMesh[]
	Active = {},
}

local alternateActive = {}

local this = Photon2.RenderLightMesh

-- Shader bloom capture colours (cl_render_bloom_shader.lua).
--
-- The capture is 8-bit, so nothing can be drawn above full scale. Its decode squares it, so
-- a colour drawn at half scale carries a quarter of the energy. A light of Brightness 1
-- therefore draws its bloom colour at CAPTURE_REFERENCE of full scale, which leaves room
-- above it: Brightness 4 lands on full scale. The shader bloom multiplies the capture back
-- up by 1 / CAPTURE_REFERENCE ^ 2, so a Brightness 1 light gives the glow it always did.
local CAPTURE_REFERENCE = 1 / math.sqrt( 8 )
local MAX_BRIGHTNESS = 1 / ( CAPTURE_REFERENCE * CAPTURE_REFERENCE )

this.CaptureReference = CAPTURE_REFERENCE
this.MaxBrightness = MAX_BRIGHTNESS

-- Converted colours by source colour, then by brightness. Each is made once, the first time
-- a light of that brightness uses that colour. Weak keys: an entry goes when its colour does.
local captureColors = setmetatable( {}, { __mode = "k" } )

local function scaleRGB( color, scale )
	return { r = color.r * scale, g = color.g * scale, b = color.b * scale }
end

-- A state's bloom colour as the shader bloom capture draws it for a light of the given
-- Brightness (clamped to 0 .. MaxBrightness). Memoized, so a state change costs a lookup.
-- Keyed by the colour rather than stored on the state: a state inherits its parent's fields,
-- so a state with its own BloomColor would otherwise find its parent's converted colour.
---@param color PhotonBlendColor | RGB | nil
---@param brightness? number
---@return PhotonBlendColor | RGB | nil
function Photon2.RenderLightMesh.GetCaptureColor( color, brightness )
	if ( not color ) then return nil end
	brightness = brightness or 1

	local byBrightness = captureColors[color]
	if ( not byBrightness ) then
		byBrightness = {}
		captureColors[color] = byBrightness
	end

	local converted = byBrightness[brightness]
	if ( converted ) then return converted end

	-- The decode squares the capture, so the scale is the square root of the energy.
	local scale = CAPTURE_REFERENCE * math.sqrt( math.Clamp( brightness, 0, MAX_BRIGHTNESS ) )
	if ( color.IsPhotonBlendColor ) then
		converted = PhotonBlendColor.New( scaleRGB( color.From, scale ), scaleRGB( color.To, scale ), color.Blend, color.Inverted )
	else
		converted = scaleRGB( color, scale )
	end

	byBrightness[brightness] = converted
	return converted
end

function Photon2.RenderLightMesh.OnPreRender()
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
hook.Add( "PreRender", "Photon2.LightMesh:OnPreRender", this.OnPreRender )

local light

-- Draws every active mesh light in its flat bloom colour.
-- With capture set (the shader bloom's capture), each light uses its capture colour: its
-- bloom colour at the capture reference, scaled by its Brightness (see GetCaptureColor).
---@param capture? boolean
function Photon2.RenderLightMesh.DrawBloom( capture )
	local activeLights = this.Active
	for i=1, #activeLights do
		light = activeLights[i]
		-- if ( light.CurrentStateId == "OFF" ) then print("light is off") end
		if ( not light or ( light.Intensity <= 0 ) or ( light.UIMode ) ) then continue end
		cam.PushModelMatrix( light.Matrix, true )
		render.SetMaterial( light.BloomMaterial --[[@as IMaterial]] )
		-- light.BloomMaterial--[[@as IMaterial]]:SetVector( "$color", Vector(1, 0, 0) )
		light.BloomMaterial:SetFloat( "$alpha", 1 )
		light.BloomMaterial--[[@as IMaterial]]:SetVector( "$color", ( ( capture and light.CaptureColor ) or light.BloomColor ).Vector )
		if ( light.Mesh ) then
			if light.DLight then
				render.SetLocalModelLights(
					{
						{
							type = MATERIAL_LIGHT_POINT,
							color = light.BloomColor.Vector*light.Intensity,
							pos = light.Matrix:GetTranslation(),
							quadraticFalloff = light.DLightFallOff or 0.06
						}
					}
				)
			end
			light.Mesh:Draw()
		end
		cam.PopModelMatrix()
	end
end

local glowTest = Material("photon/common/glow_test")

local drawOverexposure 		= GetConVar("ph2_enable_overexposure_sprites")

local detailColShifted = Color(0,0,0)
local lightLevel = 0
local lightLevelLerped = 0

local whiteAmount = 128

local math_min = math.min
local shiftedColorVector = Vector()
-- True while the overexposure level is not being followed: no mesh light active, or the effect off.
local overexposureIdle = true

function Photon2.RenderLightMesh.Render( depth, sky )
	if ( depth or sky ) then return end
	local activeLights = this.Active
	if ( #activeLights == 0 ) then
		overexposureIdle = true
		Photon2.RenderLightMesh.RenderTime = 0
		return
	end
	local start = SysTime()

	local shouldDrawOverexposure = drawOverexposure:GetBool()
	if ( shouldDrawOverexposure ) then
		lightLevel = math.Clamp( whiteAmount - ( Photon2.Render.GetEyeLightLevel() * whiteAmount ), 0, whiteAmount )
		if ( overexposureIdle ) then
			-- The level was not followed while idle. Start from where it would have settled.
			lightLevelLerped = lightLevel
		else
			lightLevelLerped = Lerp( FrameTime() * 0.4, lightLevelLerped or lightLevel, lightLevel )
		end
	end
	overexposureIdle = not shouldDrawOverexposure
	--LocalPlayer():ChatPrint(tostring(lightLevelLerped))

	for i=1, #activeLights do
		light = activeLights[i]
		if ( not light or ( light.Intensity <= 0 ) or ( not light.EnableDraw ) or ( light.UIMode ) ) then continue end
		-- light.Matrix:Scale(Vector(1.5,1.5,1.5))
		
		cam.PushModelMatrix( light.Matrix, true )
		
		-- render.SetMaterial( glowTest --[[@as IMaterial]] )
		render.SetMaterial( light.DrawMaterial --[[@as IMaterial]] )
		-- light.DrawMaterial--[[@as IMaterial]]:SetVector( "$color", Vector( 0, 0, 1 ) )
		if ( shouldDrawOverexposure ) then
			local shift = lightLevelLerped * light.Intensity
			local drawColor = light.DrawColor
			shiftedColorVector:SetUnpacked(
				math_min( drawColor.r + shift, 255 ) / 255,
				math_min( drawColor.g + shift, 255 ) / 255,
				math_min( drawColor.b + shift, 255 ) / 255
			)
			detailColShifted = shiftedColorVector
		else
			detailColShifted = light.DrawColor.Vector
		end

		light.DrawMaterial--[[@as IMaterial]]:SetVector( "$color", detailColShifted )
		
		-- light.DrawMaterial--[[@as IMaterial]]:SetFloat( "$alpha", 0 )
		if ( light.ManipulateAlpha ) then
			light.DrawMaterial--[[@as IMaterial]]:SetFloat( "$alpha", light.Intensity )
		else
			light.DrawMaterial--[[@as IMaterial]]:SetFloat( "$alpha", 1 )
		end

		if ( light.Mesh ) then
			if light.DLight then
				render.SetLocalModelLights(
					{
						{
							type = MATERIAL_LIGHT_POINT,
							color = detailColShifted*light.Intensity,
							pos = light.Matrix:GetTranslation(),
							quadraticFalloff = light.DLightFallOff or 0.06
						}
					}
				)
			end
			light.Mesh:Draw() 
		end

		-- light.DrawMaterial--[[@as IMaterial]]:SetInt( "$alpha", light.Intensity )
		-- local cMatrix = Matrix({{512, 512, 512, 512}, {512, 512, 512, 512}, {512,512,512,512}, {512,512,512,512}})
		-- cMatrix:Translate(Vector(1024, 1024, 0))
		-- l
		-- glowTest:SetVector( "$color", Vector(1, 1, 1))
		-- glowTest:SetString( "$color2", "{255 512 512}")
		-- light.DrawMaterial:SetVector( "$color2", Vector(1, 5, 1))
		-- light.DrawMaterial:SetMatrix( "$color2", cMatrix )
		cam.PopModelMatrix()
	end
	Photon2.RenderLightMesh.RenderTime = SysTime() - start
end
hook.Add( "PreDrawTranslucentRenderables", "Photon2.RenderLightMesh", Photon2.RenderLightMesh.Render )

function Photon2.RenderLightMesh.DrawUI()
	local activeLights = this.Active
	for i=1, #activeLights do
		light = activeLights[i]
		if ( not light or ( light.CurrentStateId == "OFF" ) or ( not light.EnableDraw ) or ( not light.UIMode ) ) then continue end
		-- light.Matrix:Scale(Vector(1.5,1.5,1.5))
		render.SuppressEngineLighting( false )
		cam.PushModelMatrix( light.Matrix, true )
		-- render.SetMaterial( glowTest --[[@as IMaterial]] )
		render.SetMaterial( light.DrawMaterial --[[@as IMaterial]] )
		-- light.DrawMaterial--[[@as IMaterial]]:SetVector( "$color", Vector( 0, 0, 1 ) )
		light.DrawMaterial--[[@as IMaterial]]:SetVector( "$color", light.DrawColor:GetVector() * 1.3 )

		if ( light.ManipulateAlpha ) then
			light.DrawMaterial--[[@as IMaterial]]:SetFloat( "$alpha", light.Intensity )
		else
			light.DrawMaterial--[[@as IMaterial]]:SetFloat( "$alpha", 1 )
		end

		-- light.DrawMaterial:SetInt( "$additive", 1 )
		-- light.DrawMaterial:Recompute()

		light.Mesh:Draw()
		cam.PopModelMatrix()
	end
end