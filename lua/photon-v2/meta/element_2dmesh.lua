if (exmeta.ReloadFile()) then return end

NAME = "PhotonElement2DMesh"
BASE = "PhotonElementMesh"

local info, warn, warnOnce = Photon2.Debug.Declare( "Element2DMesh" )

--[[
	Draws a 2D light as a mesh light.

	Uses the template of a 2D light (Shape, Detail, Width, Height, Rotation, flips and states)
	to draw a quad through the mesh light renderer: Detail in the scene, and Shape in the
	bloom.

	["2D"] templates are compiled as this class, unless they set LegacyRender = true or don't
	have a texture or size to draw (see PhotonLightingComponent.New).

	These 2D fields are ignored: Scale, Ratio, InnerSpread, LightMatrix,
	LightMatrixScaleMultiplier, ForwardBloomOffset, ForwardVisibilityOffset,
	VisibilityRadius, Persist, DrawLightPoints, DrawSource and DrawGlow.
--]]

---@class PhotonElement2DMesh : PhotonElementMesh
---@field Shape string | IMaterial The 2D light's shape material. Its texture is the bloom draw.
---@field Detail string | IMaterial The 2D light's detail material. Its texture is the scene draw.
---@field Width number Width of the quad. Negative flips it horizontally.
---@field Height number Height of the quad. Negative flips it vertically.
---@field Rotation Angle Turns the quad before the element's own angles, as on a 2D light.
---@field FlipHorizontal? boolean
---@field FlipVertical? boolean
---@field BloomKnockout boolean (Default = `true`) Knocks the shape out of the bloom target before adding it, so the glow takes the shape's outline instead of the quad's. See Photon2.RenderLightMesh.DrawBloom.
---@field AuthoredLocalAngles? Angle The element's angles as authored. LocalAngles holds them combined with Rotation.
---@field QuadResolved? boolean (Internal) Set on a compiled element once its quad mesh and materials are resolved.
---@field States table<string, PhotonElement2DMeshState>
local Light = exmeta.New()

Light.Class = "2DMesh"

-- A 2D light faces +Y unless it is rotated.
Light.Rotation = Angle( 0, 90, 0 )

Light.Width = 1
Light.Height = 1
Light.Shape = "photon/common/blank"
Light.Detail = "photon/common/blank"

-- The same as PhotonElement2D, to keep the timing of existing fades.
Light.IntensityGainFactor = 1
Light.IntensityLossFactor = 10

Light.BloomKnockout = true

local BLANK = "photon/common/blank"

local redHalogen = { r = 255, g = 50, b = 70 }

-- 2D states that PhotonElementMesh.States doesn't have.
local states = {
	["HR"] = {
		Title = "Halogen Red",
		DrawColor = PhotonColor( 255, 225, 0 ):Blend( redHalogen ):GetBlendColor(),
		BloomColor = PhotonColor( 255, 48, 48 ):Blend( redHalogen ):GetBlendColor(),
	},
	["#DEBUG"] = {
		DrawColor = Color( 0, 255, 0 ),
		BloomColor = Color( 0, 0, 0 ),
		Intensity = 0.5,
	},
}

function Light.OnFileLoad()
	setmetatable( states, { __index = PhotonElementMesh.States } )
	for key, value in pairs( states ) do
		states[key] = PhotonElement2DMeshState:New( key, value, states )
	end
end

-- Set once the class has loaded, as exmeta would otherwise merge these into
-- PhotonElementMesh.States.
hook.Add( "EXMeta.TableLoaded", "Photon2.Element2DMesh:States", function( name, class )
	if ( name ~= "PhotonElement2DMesh" ) then return end
	rawset( class, "States", states )
end )

---@param data table
---@return PhotonElement2DMesh
function Light.NewTemplate( data )
	return setmetatable( data, { __index = PhotonElement2DMesh } )
end

---@param light table
---@param template? PhotonElement2DMesh
---@return PhotonElement2DMesh
function Light.New( light, template )
	-- Shorthand position and angles
	if ( not light.LocalPosition and isvector( light[2] ) ) then
		light.LocalPosition = light[2]
	else
		light.LocalPosition = Vector()
	end

	if ( not light.LocalAngles and isangle( light[3] ) ) then
		light.LocalAngles = light[3]
	else
		light.LocalAngles = Angle()
	end

	setmetatable( light, { __index = ( template or PhotonElement2DMesh ) } )

	-- A 2D light turns its Rotation by its own angles. PhotonElementMesh only uses LocalAngles, so
	-- they are combined here.
	local matrix = Matrix()
	matrix:SetAngles( light.Rotation )
	matrix:Rotate( light.LocalAngles )
	light.AuthoredLocalAngles = light.LocalAngles
	light.LocalAngles = matrix:GetAngles()

	return light --[[@as PhotonElement2DMesh]]
end

local fallbackMaterial

local function sourceName( source )
	if ( isstring( source ) ) then return source end
	if ( type( source ) == "IMaterial" ) then return source:GetName() end
	return tostring( source )
end

-- Gives the compiled element (shared by every copy of the component) its quad mesh and
-- materials.
---@param light PhotonElement2DMesh A spawned element.
local function resolveQuad( light )
	---@type PhotonElement2DMesh
	local element = getmetatable( light ).__index
	if ( rawget( element, "QuadResolved" ) ) then return end

	local manager = Photon2.RenderLightMesh
	local detail, shape = element.Detail, element.Shape

	local drawSource, bloomSource = detail, shape
	if ( detail == BLANK ) then drawSource = shape end
	if ( shape == BLANK ) then bloomSource = detail end

	local drawMaterial = manager.GetQuadMaterial( drawSource )
	local bloomMaterial = manager.GetQuadMaterial( bloomSource )

	if ( not ( drawMaterial and bloomMaterial ) ) then
		-- Not marked as resolved, so the next spawn tries again. The render passes need valid
		-- IMaterials until then.
		fallbackMaterial = fallbackMaterial or Material( "photon/common/glow" )
		element.DrawMaterial = fallbackMaterial
		element.BloomMaterial = fallbackMaterial
		warnOnce( "Component [%s], template [%s]: no quad material from Detail [%s] / Shape [%s] (draw: %s, bloom: %s). The light is not drawn until the component spawns again.",
			tostring( light.Component and light.Component.Name ), tostring( element[1] ),
			sourceName( detail ), sourceName( shape ),
			tostring( drawMaterial ~= nil ), tostring( bloomMaterial ~= nil ) )
		return
	end

	-- A negative size flips as FlipHorizontal and FlipVertical do.
	local flipHorizontal = ( element.FlipHorizontal and true or false ) ~= ( element.Width < 0 )
	local flipVertical = ( element.FlipVertical and true or false ) ~= ( element.Height < 0 )

	element.Mesh = manager.GetQuadMesh( flipHorizontal, flipVertical )
	element.DrawMaterial = drawMaterial
	element.BloomMaterial = bloomMaterial
	element.QuadResolved = true
end

---@param id number
---@param component PhotonLightingComponent
---@return PhotonElement2DMesh
function Light:Initialize( id, component )
	-- PhotonElementMesh.Initialize isn't used, as it looks up a model's mesh.
	self = PhotonElement.Initialize( self, id, component ) --[[@as PhotonElement2DMesh]]
	self.Matrix = Matrix()
	self.DrawColor = PhotonElementColor()
	self.BloomColor = PhotonElementColor()
	self.CaptureColor = PhotonElementColor()

	-- The quad faces along X, so only Y and Z carry the size.
	self.FinalScale = Vector( 1, math.abs( self.Width ), math.abs( self.Height ) )

	local scale = component.Entity:GetModelScale()
	if ( scale ~= 1 ) then
		self:SetLightScale( scale )
	end

	if ( CLIENT ) then
		resolveQuad( self )
		PhotonElementMeshState.ResolveMaterials( self.States )
	end

	return self
end

-- Uses the compiled element's own values, as this is called again when the component's scale
-- changes.
---@param scale number
function Light:SetLightScale( scale )
	self.FinalScale = Vector( 1, math.abs( self.Width ), math.abs( self.Height ) ) * scale
	self.LocalPosition = nil
	self.LocalPosition = self.LocalPosition * scale
	self.Placement = nil
end

-- The quad is centered on the light's own position.
function Light:GetMeshCenter()
	return vector_origin
end

Light.OnFileLoad()