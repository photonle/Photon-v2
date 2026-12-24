if (exmeta.ReloadFile()) then return end

NAME = "PhotonElement2DMesh"
BASE = "PhotonElementMesh"

local info, warn, warnOnce = Photon2.Debug.Declare( "Element2DMesh" )

--[[
	A 2D light drawn as a mesh light.

	It takes a 2D light's authoring data unchanged (Shape, Detail, Width, Height, Rotation,
	flips, states) and draws one shared unit quad through the mesh light renderer
	(cl_render_light_mesh.lua), scaled to Width x Height. The scene draw uses the Detail
	texture and the bloom draw the Shape texture, each through an additive copy of the
	texture's material (Photon2.RenderLightMesh.GetQuadMaterial).

	PhotonLightingComponent.New compiles every ["2D"] template as this class unless the
	template sets LegacyRender = true or has no quad to draw: no Shape or Detail texture, or a
	Width or Height of 0. Such a template only draws the 2D glow sprites, which this class does
	not draw.

	Activation, pre-render (placement, fades, proxies) and state changes are PhotonElementMesh's
	own, so a light of this class sits in Photon2.RenderLightMesh.Active with the mesh lights
	and every mesh light pass draws it. Brightness works as on a mesh light.

	The 2D fields Scale, Ratio, InnerSpread, LightMatrix, LightMatrixScaleMultiplier,
	ForwardBloomOffset, ForwardVisibilityOffset, VisibilityRadius, Persist, DrawLightPoints,
	DrawSource and DrawGlow are ignored. Scale in particular is the 2D glow sprite size and is
	never read.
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

-- As on PhotonElement2D: a 2D light faces along its component's +Y unless turned.
Light.Rotation = Angle( 0, 90, 0 )

Light.Width = 1
Light.Height = 1
Light.Shape = "photon/common/blank"
Light.Detail = "photon/common/blank"

-- PhotonElement2D's values, so authored fades keep their timing.
Light.IntensityGainFactor = 1
Light.IntensityLossFactor = 10

Light.BloomKnockout = true

local BLANK = "photon/common/blank"

local redHalogen = { r = 255, g = 50, b = 70 }

-- The built-in 2D states the mesh palette lacks, translated as PhotonElement2DMeshState
-- translates an authored state. Every other state comes from PhotonElementMesh.States.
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

-- exmeta merges this file into the class with table.Merge, which follows __index. On the
-- class's first load it has no States table of its own yet, so a Light.States set in this
-- file would be merged into PhotonElementMesh.States instead. The table is put on the class
-- once exmeta has loaded it.
hook.Add( "EXMeta.TableLoaded", "Photon2.Element2DMesh:States", function( name, class )
	if ( name ~= "PhotonElement2DMesh" ) then return end
	rawset( class, "States", states )
end )

---@param data table
---@return PhotonElement2DMesh
function Light.NewTemplate( data )
	return setmetatable( data, { __index = PhotonElement2DMesh } )
end

-- Runs on both realms when a component compiles.
---@param light table
---@param template? PhotonElement2DMesh
---@return PhotonElement2DMesh
function Light.New( light, template )
	-- Shorthand position and angles, as PhotonElement2D.New maps them.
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

	-- A 2D light draws at Rotation turned by its own angles (PhotonElement2D's
	-- TranslatedLocalAngles). PhotonElementMesh:DoPreRender places a mesh at LocalAngles, so
	-- the combined angles go there.
	local matrix = Matrix()
	matrix:SetAngles( light.Rotation )
	matrix:Rotate( light.LocalAngles )
	light.AuthoredLocalAngles = light.LocalAngles
	light.LocalAngles = matrix:GetAngles()

	return light --[[@as PhotonElement2DMesh]]
end

local fallbackMaterial

-- Name of a Shape or Detail value, for the log.
local function sourceName( source )
	if ( isstring( source ) ) then return source end
	if ( type( source ) == "IMaterial" ) then return source:GetName() end
	return tostring( source )
end

-- Gives the compiled element (shared by every spawned copy of the component) its quad mesh
-- and materials, once. Client only.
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
		-- Not resolved, so the next spawn of the component tries again. The render passes set
		-- these materials before they check for a mesh, so they must be real IMaterials. They go
		-- on the element, not on this copy: a state change sets the copy's own DrawMaterial and
		-- BloomMaterial to the state's, which is nil unless the state names one.
		fallbackMaterial = fallbackMaterial or Material( "photon/common/glow" )
		element.DrawMaterial = fallbackMaterial
		element.BloomMaterial = fallbackMaterial
		warnOnce( "Component [%s], template [%s]: no quad material from Detail [%s] / Shape [%s] (draw: %s, bloom: %s). The light is not drawn until the component spawns again.",
			tostring( light.Component and light.Component.Name ), tostring( element[1] ),
			sourceName( detail ), sourceName( shape ),
			tostring( drawMaterial ~= nil ), tostring( bloomMaterial ~= nil ) )
		return
	end

	-- A negative size flips as FlipHorizontal / FlipVertical do; both together cancel out.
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
	-- Not PhotonElementMesh.Initialize: that reads Scale as the mesh size and looks up a model mesh.
	self = PhotonElement.Initialize( self, id, component ) --[[@as PhotonElement2DMesh]]
	self.Matrix = Matrix()
	self.DrawColor = PhotonElementColor()
	self.BloomColor = PhotonElementColor()
	-- BloomColor as the shader bloom's capture draws it: scaled for this light's Brightness.
	self.CaptureColor = PhotonElementColor()

	-- The unit quad's X is its facing, so only Y and Z carry the size. Flips are separate
	-- meshes (see resolveQuad): a negative scale would turn the quad's back to the viewer.
	self.FinalScale = Vector( 1, math.abs( self.Width ), math.abs( self.Height ) )

	local scale = component.Entity:GetModelScale()
	if ( scale ~= 1 ) then
		self:SetLightScale( scale )
	end

	if ( CLIENT ) then
		resolveQuad( self )
		-- As PhotonElementMesh.Initialize does, which this class does not call.
		PhotonElementMeshState.ResolveMaterials( self.States )
	end

	return self
end

-- Called again by PhotonLightingComponent:OnScaleChange, so each value is computed from the
-- element's own, never from one already scaled.
---@param scale number
function Light:SetLightScale( scale )
	self.FinalScale = Vector( 1, math.abs( self.Width ), math.abs( self.Height ) ) * scale
	self.LocalPosition = nil
	self.LocalPosition = self.LocalPosition * scale
	-- As PhotonElementMesh.SetLightScale does.
	self.Placement = nil
end

Light.OnFileLoad()