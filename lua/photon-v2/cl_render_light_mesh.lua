Photon2.RenderLightMesh = Photon2.RenderLightMesh or {
	---@type PhotonElementMesh[]
	Active = {},
}

local alternateActive = {}

local this = Photon2.RenderLightMesh

local info = Photon2.Debug.Declare( "RenderLightMesh" )

-- Shader bloom capture colours (cl_render_bloom_shader.lua).
--
-- The capture is 8-bit, so nothing can be drawn above full scale. Its decode squares it, so
-- a colour drawn at half scale carries a quarter of the energy. A light of Brightness 1
-- therefore draws its bloom colour at CAPTURE_REFERENCE of full scale (about 0.35, an eighth
-- of the energy), which leaves room above it: Brightness 8 (MAX_BRIGHTNESS) lands on full
-- scale. The shader bloom multiplies the capture back up by 1 / CAPTURE_REFERENCE ^ 2, so a
-- Brightness 1 light gives the glow it always did.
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

--[[
		Dynamically lit mesh lights (PhotonElementMesh.DLight)
--]]

-- The point light a DLight mesh is drawn under. One set of tables, filled in for each draw:
-- the engine copies the light when it is set.
local dLightColor = Vector()
local dLight = {
	type = MATERIAL_LIGHT_POINT,
	color = dLightColor,
	pos = Vector(),
	quadraticFalloff = 0.06,
}
local dLights = { dLight }

-- Clears the point light after the draw. The engine keeps local lights set for every later
-- draw, so without this a lit material on the next mesh light would be lit by it too.
local noLights = {}

-- Sets a DLight mesh's point light: at the light's position, in the given colour times the
-- light's intensity.
-- The engine rescales the light to give its colour at 100 units, so near its position it is
-- far past full scale (hundreds of times within a few units) and a lit material clips. In
-- the shader bloom capture a lit bloom material therefore sits at full scale whatever the
-- light's Brightness.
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
-- By flipHorizontal + 2 * flipVertical.
local quadMeshes = {}

local function quadVertex( y, z, flipHorizontal, flipVertical )
	return {
		pos = Vector( 0, y, z ),
		normal = quadNormal,
		u = flipHorizontal and ( 0.5 - y ) or ( 0.5 + y ),
		v = flipVertical and ( 0.5 + z ) or ( 0.5 - z ),
	}
end

-- One of the four unit quads a PhotonElement2DMesh draws: in the local YZ plane, facing +X,
-- scaled to the light's width and height by its matrix. A flip is its own mesh rather than a
-- negative scale, which would reverse the winding and cull the quad. Built on first use and
-- never destroyed: every converted light shares them.
---@param flipHorizontal boolean
---@param flipVertical boolean
---@return IMesh
function Photon2.RenderLightMesh.GetQuadMesh( flipHorizontal, flipVertical )
	local key = ( flipHorizontal and 1 or 0 ) + ( flipVertical and 2 or 0 )
	local quad = quadMeshes[key]
	if ( quad ) then return quad end

	-- Corners as ( y, z ). Seen from +X, a is top right, b top left, c bottom left and
	-- d bottom right.
	local a = quadVertex(  0.5,  0.5, flipHorizontal, flipVertical )
	local b = quadVertex( -0.5,  0.5, flipHorizontal, flipVertical )
	local c = quadVertex( -0.5, -0.5, flipHorizontal, flipVertical )
	local d = quadVertex(  0.5, -0.5, flipHorizontal, flipVertical )

	-- Clockwise as seen from +X, the side a 2D light shows from, so those are the front faces.
	quad = Mesh()
	quad:BuildFromTriangles( { c, b, a, d, c, a } )
	quadMeshes[key] = quad

	info( "Built quad mesh (flip horizontal: %s, flip vertical: %s).", tostring( flipHorizontal ), tostring( flipVertical ) )
	return quad
end

-- Part of each quad material's name. CreateMaterial hands back the material it already made
-- for a name and ignores new parameters, so bump this when the parameters below change.
local QUAD_MATERIAL_VERSION = 1
-- By texture name.
local quadMaterials = {}

-- The material a PhotonElement2DMesh draws with: the texture of a 2D light's Shape or Detail
-- material, additive, and culled from behind. The 2D light materials themselves are $nocull 1,
-- so a converted light would show from behind. Memoized by texture.
-- Returns nil if the material or its texture is missing, e.g. a PhotonMaterial that has not
-- been generated yet.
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

	-- Lights that share a placement work it out once per pass (PhotonElementMesh.UpdatePlacement).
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

local light

local rawequal = rawequal
local cam = cam
local render = render

local white = Vector( 1, 1, 1 )

--[[
	Both passes below set a matrix, a material or a color only when it differs from the last
	light's. Setting them all again for every light is over half of what a light costs to draw,
	and the lights of a bar mostly have them in common. The lights are drawn in the order they
	are listed in, never sorted: where lights overlap, the order shows.

	Matrices and materials are compared by identity (rawequal). Lights at the same place share
	their matrix (PhotonElementMesh.FindPlacement), and lights that name the same material share
	its object (PhotonElementMeshState.GetMaterial). Two that are equal but not the same object
	only cost a set that was not needed.
--]]

-- Draws every active mesh light in its flat bloom colour.
-- With capture set (the shader bloom's capture), each light uses its capture colour: its
-- bloom colour at the capture reference, scaled by its Brightness (see GetCaptureColor).
---@param capture? boolean
function Photon2.RenderLightMesh.DrawBloom( capture )
	local activeLights = this.Active

	-- What is set now. The color is that of the material, so nil after a change of material.
	local matrix, material, red, green, blue

	for i=1, #activeLights do
		local light = activeLights[i]
		-- if ( light.CurrentStateId == "OFF" ) then print("light is off") end
		if ( not light or ( light.Intensity <= 0 ) or light.UIMode ) then continue end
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

		if ( light.BloomKnockout ) then
			-- A mesh light's bloom draw is opaque and replaces what is under it. A 2D texture
			-- is RGB on black with no alpha, so drawn that way it would glow as a rectangle.
			-- Instead the shape is knocked out of the target here, and the draw below adds it
			-- back through the material's own $additive: inside the shape that is the opaque
			-- result, and outside it the target is left alone.
			bloomMaterial:SetVector( "$color", white )
			red = nil
			render.OverrideBlend( true, BLEND_ZERO, BLEND_ONE_MINUS_SRC_COLOR, BLENDFUNC_ADD, BLEND_ZERO, BLEND_ONE, BLENDFUNC_ADD )
			mesh:Draw()
			render.OverrideBlend( false )
		end

		-- light.BloomMaterial--[[@as IMaterial]]:SetVector( "$color", Vector(1, 0, 0) )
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
	end

	if ( matrix ) then cam.PopModelMatrix() end
end

local glowTest = Material("photon/common/glow_test")

local drawOverexposure 		= GetConVar("ph2_enable_overexposure_sprites")

local lightLevel = 0
local lightLevelLerped = 0

local whiteAmount = 128

local math_min = math.min
-- The color of the light being drawn, as its material takes it.
local drawColorVector = Vector()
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

	-- What is set now, as in DrawBloom.
	local matrix, material, red, green, blue, alpha

	for i=1, #activeLights do
		local light = activeLights[i]
		if ( not light ) then continue end
		local intensity = light.Intensity
		if ( ( intensity <= 0 ) or ( not light.EnableDraw ) or light.UIMode ) then continue end
		local mesh = light.Mesh
		if ( not mesh ) then continue end
		-- light.Matrix:Scale(Vector(1.5,1.5,1.5))

		local lightMatrix = light.Matrix
		if ( not rawequal( lightMatrix, matrix ) ) then
			if ( matrix ) then cam.PopModelMatrix() end
			cam.PushModelMatrix( lightMatrix, true )
			matrix = lightMatrix
		end

		-- render.SetMaterial( glowTest --[[@as IMaterial]] )
		local drawMaterial = light.DrawMaterial --[[@as IMaterial]]
		if ( not rawequal( drawMaterial, material ) ) then
			render.SetMaterial( drawMaterial )
			material, red, alpha = drawMaterial, nil, nil
		end

		-- light.DrawMaterial--[[@as IMaterial]]:SetVector( "$color", Vector( 0, 0, 1 ) )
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

		-- light.DrawMaterial--[[@as IMaterial]]:SetFloat( "$alpha", 0 )
		local lightAlpha = light.ManipulateAlpha and intensity or 1
		if ( alpha ~= lightAlpha ) then
			drawMaterial:SetFloat( "$alpha", lightAlpha )
			alpha = lightAlpha
		end

		if ( light.DLight ) then
			setDLight( light, drawColorVector )
			mesh:Draw()
			render.SetLocalModelLights( noLights )
		else
			mesh:Draw()
		end

		-- light.DrawMaterial--[[@as IMaterial]]:SetInt( "$alpha", light.Intensity )
		-- local cMatrix = Matrix({{512, 512, 512, 512}, {512, 512, 512, 512}, {512,512,512,512}, {512,512,512,512}})
		-- cMatrix:Translate(Vector(1024, 1024, 0))
		-- l
		-- glowTest:SetVector( "$color", Vector(1, 1, 1))
		-- glowTest:SetString( "$color2", "{255 512 512}")
		-- light.DrawMaterial:SetVector( "$color2", Vector(1, 5, 1))
		-- light.DrawMaterial:SetMatrix( "$color2", cMatrix )
	end

	if ( matrix ) then cam.PopModelMatrix() end
	Photon2.RenderLightMesh.RenderTime = SysTime() - start
end
hook.Add( "PreDrawTranslucentRenderables", "Photon2.RenderLightMesh", Photon2.RenderLightMesh.Render )

function Photon2.RenderLightMesh.DrawUI()
	local activeLights = this.Active
	for i=1, #activeLights do
		light = activeLights[i]
		if ( not light or ( light.CurrentStateId == "OFF" ) or ( not light.EnableDraw ) or ( not light.UIMode ) or ( not light.Mesh ) ) then continue end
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