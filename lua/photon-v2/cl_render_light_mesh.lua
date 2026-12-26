Photon2.RenderLightMesh = Photon2.RenderLightMesh or {
	---@type PhotonElementMesh[]
	Active = {},
}

local alternateActive = {}

local this = Photon2.RenderLightMesh

local info = Photon2.Debug.Declare( "RenderLightMesh" )

-- The shader bloom's capture is 8-bit, so a light with a Brightness of 1 is drawn at this fraction
-- of full scale, which leaves room for a Brightness of up to 8. (The capture is squared when read.)
local CAPTURE_REFERENCE = 1 / math.sqrt( 8 )
local MAX_BRIGHTNESS = 1 / ( CAPTURE_REFERENCE * CAPTURE_REFERENCE )

this.CaptureReference = CAPTURE_REFERENCE
this.MaxBrightness = MAX_BRIGHTNESS

local captureColors = setmetatable( {}, { __mode = "k" } )

local function scaleRGB( color, scale )
	return { r = color.r * scale, g = color.g * scale, b = color.b * scale }
end

-- Returns a bloom color scaled by a light's Brightness, for the shader bloom's capture.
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

	-- The capture is squared when read, so the scale is the square root of the brightness.
	local scale = CAPTURE_REFERENCE * math.sqrt( math.Clamp( brightness, 0, MAX_BRIGHTNESS ) )
	if ( color.IsPhotonBlendColor ) then
		converted = PhotonBlendColor.New( scaleRGB( color.From, scale ), scaleRGB( color.To, scale ), color.Blend, color.Inverted )
	else
		converted = scaleRGB( color, scale )
	end

	byBrightness[brightness] = converted
	return converted
end

--[[
		Dynamically lit mesh lights (PhotonElementMesh.DLight)
--]]

-- Reused for each draw, as the engine copies the light when it is set.
local dLightColor = Vector()
local dLight = {
	type = MATERIAL_LIGHT_POINT,
	color = dLightColor,
	pos = Vector(),
	quadraticFalloff = 0.06,
}
local dLights = { dLight }

-- The engine keeps local lights for every later draw, so they have to be cleared.
local noLights = {}

-- Sets the point light of a DLight mesh, at the mesh light's own position. The engine rescales it
-- to give its color at 100 units, so it is far past full scale up close.
---@param light PhotonElementMesh
---@param color Vector
local function setDLight( light, color )
	local intensity = light.Intensity
	dLightColor:SetUnpacked( color[1] * intensity, color[2] * intensity, color[3] * intensity )
	dLight.pos = light.Position or light.Matrix:GetTranslation()
	dLight.quadraticFalloff = light.DLightFallOff or 0.06
	render.SetLocalModelLights( dLights )
end

--[[
		Quads for PhotonElement2DMesh (meta/element_2dmesh.lua)
--]]

local quadNormal = Vector( 1, 0, 0 )
-- Indexed by flipHorizontal + 2 * flipVertical.
local quadMeshes = {}

local function quadVertex( y, z, flipHorizontal, flipVertical )
	return {
		pos = Vector( 0, y, z ),
		normal = quadNormal,
		u = flipHorizontal and ( 0.5 - y ) or ( 0.5 + y ),
		v = flipVertical and ( 0.5 + z ) or ( 0.5 - z ),
	}
end

-- Returns a unit quad in the local YZ plane, facing +X. Each flip is its own mesh, as a negative
-- scale would reverse the winding and cull the quad.
---@param flipHorizontal boolean
---@param flipVertical boolean
---@return IMesh
function Photon2.RenderLightMesh.GetQuadMesh( flipHorizontal, flipVertical )
	local key = ( flipHorizontal and 1 or 0 ) + ( flipVertical and 2 or 0 )
	local quad = quadMeshes[key]
	if ( quad ) then return quad end

	-- Seen from +X, a is top right, b top left, c bottom left and d bottom right.
	local a = quadVertex(  0.5,  0.5, flipHorizontal, flipVertical )
	local b = quadVertex( -0.5,  0.5, flipHorizontal, flipVertical )
	local c = quadVertex( -0.5, -0.5, flipHorizontal, flipVertical )
	local d = quadVertex(  0.5, -0.5, flipHorizontal, flipVertical )

	-- Clockwise as seen from +X, which makes those the front faces.
	quad = Mesh()
	quad:BuildFromTriangles( { c, b, a, d, c, a } )
	quadMeshes[key] = quad

	info( "Built quad mesh (flip horizontal: %s, flip vertical: %s).", tostring( flipHorizontal ), tostring( flipVertical ) )
	return quad
end

-- CreateMaterial returns the existing material for a name and ignores new parameters, so
-- increase this when the parameters below change.
local QUAD_MATERIAL_VERSION = 1
local quadMaterials = {}

local proxyMaterials = {}

-- Returns if a material's .vmt has proxies, such as AnimatedTexture. An IMaterial doesn't tell.
---@param name string
---@return boolean
local function hasProxies( name )
	local result = proxyMaterials[name]
	if ( result == nil ) then
		local text = file.Read( "materials/" .. name .. ".vmt", "GAME" )
		local values = text and util.KeyValuesToTable( text )
		result = istable( values ) and istable( values.proxies )
		proxyMaterials[name] = result
	end
	return result
end

-- Returns an additive copy of a 2D light's material that is culled from behind, or nil if the
-- material or its texture is missing. A material with proxies is returned as it is, because a copy
-- would lose its animation.
---@param source string | IMaterial A material name or the material.
---@return IMaterial?
function Photon2.RenderLightMesh.GetQuadMaterial( source )
	local material
	if ( isstring( source ) ) then
		material = Material( source --[[@as string]] )
	elseif ( type( source ) == "IMaterial" ) then
		material = source --[[@as IMaterial]]
	end
	if ( ( not material ) or material:IsError() ) then return nil end

	local texture = material:GetTexture( "$basetexture" )
	if ( ( not texture ) or texture:IsError() ) then return nil end

	if ( hasProxies( material:GetName() ) ) then
		return PhotonElementMeshState.GetMaterial( material:GetName() )
	end

	local textureName = texture:GetName()
	local result = quadMaterials[textureName]
	if ( result ) then return result end

	local name = "photon2_quad_v" .. QUAD_MATERIAL_VERSION .. "_" .. ( string.gsub( textureName, "[^%w]", "_" ) )
	result = CreateMaterial( name, "UnlitGeneric", {
		["$basetexture"] = textureName,
		["$additive"] = 1,
		["$nocull"] = 0,
	} )
	quadMaterials[textureName] = result

	info( "Quad material [%s] for texture [%s] (from [%s], IsError: %s).", name, textureName, material:GetName(), tostring( result:IsError() ) )
	return result
end

function Photon2.RenderLightMesh.OnPreRender()
	local activeLights = this.Active
	local nextTable = alternateActive

	-- Lights that share a placement only update it once per pass (PhotonElementMesh.UpdatePlacement).
	this.PassCount = ( this.PassCount or 0 ) + 1
	this.Pass = this.PassCount

	for i=1, #activeLights do
		if ( activeLights[i] ) then
			nextTable[#nextTable+1] = activeLights[i]:DoPreRender()
		end
		activeLights[i] = nil
	end

	this.Pass = nil
	alternateActive = activeLights
	this.Active = nextTable
end
hook.Add( "PreRender", "Photon2.LightMesh:OnPreRender", this.OnPreRender )

local rawequal = rawequal
local cam = cam
local render = render

local white = Vector( 1, 1, 1 )

-- Both passes below only set a matrix, material or color when it is different from the last light's,
-- as that is most of what a light costs to draw. The lights can't be sorted by material, because
-- their order shows where they overlap.

-- Draws every active mesh light in its flat bloom color. With `capture` set, uses its capture
-- color instead (see GetCaptureColor).
---@param capture? boolean
---@param view? PhotonPreviewView Draws a preview's lights instead of the world's.
function Photon2.RenderLightMesh.DrawBloom( capture, view )
	local entity = view and view.Entity
	local activeLights = this.Active

	-- The color belongs to the material, so it is reset when the material changes.
	local matrix, material, red, green, blue

	for i=1, #activeLights do
		local light = activeLights[i]
		if ( not light or ( light.Intensity <= 0 ) or light.SweptAway ) then continue end
		if ( entity ) then
			-- A light switched on since the last PreRender has no position yet.
			if ( ( light.Parent ~= entity ) or ( not light.Position ) ) then continue end
		elseif ( light.UIMode ) then
			continue
		end
		local mesh = light.Mesh
		if ( not mesh ) then continue end

		local lightMatrix = light.Matrix
		if ( not rawequal( lightMatrix, matrix ) ) then
			if ( matrix ) then cam.PopModelMatrix() end
			cam.PushModelMatrix( lightMatrix, true )
			matrix = lightMatrix
		end

		local bloomMaterial = light.BloomMaterial --[[@as IMaterial]]
		if ( not rawequal( bloomMaterial, material ) ) then
			render.SetMaterial( bloomMaterial )
			bloomMaterial:SetFloat( "$alpha", 1 )
			material, red = bloomMaterial, nil
		end
		if ( light.Sweep ) then bloomMaterial:SetMatrix( "$basetexturetransform", light.TextureMatrix ) end

		local frame = light.ActiveTextureFrame
		if ( frame ) then bloomMaterial:SetInt( "$frame", frame ) end

		if ( light.BloomKnockout ) then
			-- The bloom draw is opaque, but a 2D texture is RGB on black with no alpha, and would glow as
			-- a rectangle. The shape is cut out of the target first, and then added by the material's own
			-- $additive.
			bloomMaterial:SetVector( "$color", white )
			red = nil
			render.OverrideBlend( true, BLEND_ZERO, BLEND_ONE_MINUS_SRC_COLOR, BLENDFUNC_ADD, BLEND_ZERO, BLEND_ONE, BLENDFUNC_ADD )
			mesh:Draw()
			render.OverrideBlend( false )
		end

		local color = ( capture and light.CaptureColor ) or light.BloomColor
		if ( ( red ~= color.r ) or ( green ~= color.g ) or ( blue ~= color.b ) ) then
			bloomMaterial:SetVector( "$color", color.Vector )
			red, green, blue = color.r, color.g, color.b
		end

		if ( light.DLight ) then
			setDLight( light, light.BloomColor.Vector )
			mesh:Draw()
			render.SetLocalModelLights( noLights )
		else
			mesh:Draw()
		end

		if ( frame ) then
			-- Another light may draw with the same material. Its proxies only run when it is set again.
			bloomMaterial:SetInt( "$frame", 0 )
			material = nil
		end
	end

	if ( matrix ) then cam.PopModelMatrix() end
end

local drawOverexposure 		= GetConVar("ph2_enable_overexposure_sprites")

local lightLevel = 0
local lightLevelLerped = 0

local whiteAmount = 128

local math_min = math.min
local drawColorVector = Vector()
-- True while no mesh light is active, or the effect is off.
local overexposureIdle = true

-- Draws every active mesh light as it looks before any bloom.
---@param view? PhotonPreviewView Draws a preview's lights instead of the world's.
function Photon2.RenderLightMesh.DrawLights( view )
	local entity = view and view.Entity
	local activeLights = this.Active
	if ( #activeLights == 0 ) then
		overexposureIdle = true
		Photon2.RenderLightMesh.RenderTime = 0
		return
	end
	local start = SysTime()

	-- The overexposure effect follows the player's surroundings, so previews don't have it.
	local shouldDrawOverexposure = ( not entity ) and drawOverexposure:GetBool()
	if ( shouldDrawOverexposure ) then
		lightLevel = math.Clamp( whiteAmount - ( Photon2.Render.GetEyeLightLevel() * whiteAmount ), 0, whiteAmount )
		if ( overexposureIdle ) then
			-- Start from where the level would have settled.
			lightLevelLerped = lightLevel
		else
			lightLevelLerped = Lerp( FrameTime() * 0.4, lightLevelLerped or lightLevel, lightLevel )
		end
	end
	if ( not entity ) then overexposureIdle = not shouldDrawOverexposure end

	local matrix, material, red, green, blue, alpha

	for i=1, #activeLights do
		local light = activeLights[i]
		if ( not light ) then continue end
		local intensity = light.Intensity
		if ( ( intensity <= 0 ) or ( not light.EnableDraw ) or light.SweptAway ) then continue end
		if ( entity ) then
			if ( ( light.Parent ~= entity ) or ( not light.Position ) ) then continue end
		elseif ( light.UIMode ) then
			continue
		end
		local mesh = light.Mesh
		if ( not mesh ) then continue end

		local lightMatrix = light.Matrix
		if ( not rawequal( lightMatrix, matrix ) ) then
			if ( matrix ) then cam.PopModelMatrix() end
			cam.PushModelMatrix( lightMatrix, true )
			matrix = lightMatrix
		end

		local drawMaterial = light.DrawMaterial --[[@as IMaterial]]
		if ( not rawequal( drawMaterial, material ) ) then
			render.SetMaterial( drawMaterial )
			material, red, alpha = drawMaterial, nil, nil
		end

		local color = light.DrawColor
		local r, g, b = color.r, color.g, color.b
		if ( shouldDrawOverexposure ) then
			local shift = lightLevelLerped * intensity
			r, g, b = math_min( r + shift, 255 ), math_min( g + shift, 255 ), math_min( b + shift, 255 )
		end
		if ( ( red ~= r ) or ( green ~= g ) or ( blue ~= b ) ) then
			drawColorVector:SetUnpacked( r / 255, g / 255, b / 255 )
			drawMaterial:SetVector( "$color", drawColorVector )
			red, green, blue = r, g, b
		end

		local lightAlpha = light.ManipulateAlpha and intensity or 1
		if ( alpha ~= lightAlpha ) then
			drawMaterial:SetFloat( "$alpha", lightAlpha )
			alpha = lightAlpha
		end

		if ( light.Sweep ) then drawMaterial:SetMatrix( "$basetexturetransform", light.TextureMatrix ) end

		local frame = light.ActiveTextureFrame
		if ( frame ) then drawMaterial:SetInt( "$frame", frame ) end

		if ( light.DLight ) then
			setDLight( light, drawColorVector )
			mesh:Draw()
			render.SetLocalModelLights( noLights )
		else
			mesh:Draw()
		end

		if ( frame ) then
			-- The same as in DrawBloom.
			drawMaterial:SetInt( "$frame", 0 )
			material = nil
		end
	end

	if ( matrix ) then cam.PopModelMatrix() end
	if ( not entity ) then Photon2.RenderLightMesh.RenderTime = SysTime() - start end
end

function Photon2.RenderLightMesh.Render( depth, sky )
	if ( depth or sky ) then return end
	this.DrawLights()
end
hook.Add( "PreDrawTranslucentRenderables", "Photon2.RenderLightMesh", Photon2.RenderLightMesh.Render )
