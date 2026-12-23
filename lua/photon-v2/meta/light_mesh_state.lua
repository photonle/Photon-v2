if (exmeta.ReloadFile()) then return end

NAME = "PhotonElementMeshState"
BASE = "PhotonElementState"

---@class PhotonElementMeshState : PhotonElementState
---@field DrawColor? PhotonBlendColor 
---@field BloomColor? PhotonBlendColor
---@field Intensity? number
---@field IntensityTransitions? boolean
---@field DrawMaterial? string | IMaterial Material the light is drawn with in this state. A name until an element that can use the state spawns.
---@field BloomMaterial? string | IMaterial Material the light's bloom is drawn with in this state. A name until an element that can use the state spawns.
local State = exmeta.New()

-- DrawMaterial and BloomMaterial stay names here. See State.ResolveMaterials.
---@return PhotonElementMeshState
function State.New( self, name, data, collection )
	return PhotonElementState.New( PhotonElementMeshState, name, data, collection ) --[[@as PhotonElementMeshState]]
end

-- By name.
local materials = {}

-- The material of a name, as the same object for every light that names it. Material() makes a new
-- object on every call, and two objects of one material are not equal, so the draw passes would
-- take each light for one of another material and set everything again
-- (Photon2.RenderLightMesh.Render).
---@param name string
---@return IMaterial
function State.GetMaterial( name )
	local material = materials[name]
	if ( not material ) then
		material = Material( name )
		-- One that is missing is looked up again: a PhotonMaterial's is there once it is generated.
		if ( not material:IsError() ) then materials[name] = material end
	end
	return material
end

-- State tables whose material names have been looked up. Weak, so the tables of a component
-- that was compiled again are not kept alive.
local resolvedTables = setmetatable( {}, { __mode = "k" } )

-- Turns the DrawMaterial and BloomMaterial names of every state an element can use into
-- IMaterial objects: the states in the given table and in each table it inherits from (the
-- element's, its template's, the component's and the class's). An element calls this when it
-- spawns, so a state change never has to check. It is not done when a state is made: states
-- are made while the libraries load, before any PhotonMaterial is generated, and Material()
-- returns the error material for a name that does not exist yet.
-- Each table is done once. A table already done has had its parents done with it, so for
-- every later element this is a single lookup. A state generated afterwards (~R, R*0.5) has no
-- material of its own and reads its parent's.
---@param states table<string | integer, PhotonElementMeshState> An element's States table.
function State.ResolveMaterials( states )
	if ( SERVER ) then return end
	while ( istable( states ) and ( not resolvedTables[states] ) ) do
		resolvedTables[states] = true
		for _, state in pairs( states ) do
			if ( istable( state ) ) then
				local drawMaterial = rawget( state, "DrawMaterial" )
				if ( isstring( drawMaterial ) ) then
					state.DrawMaterial = State.GetMaterial( drawMaterial )
				end
				local bloomMaterial = rawget( state, "BloomMaterial" )
				if ( isstring( bloomMaterial ) ) then
					state.BloomMaterial = State.GetMaterial( bloomMaterial )
				end
			end
		end
		local meta = getmetatable( states )
		states = meta and meta.__index
	end
end