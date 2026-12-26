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
---@field TextureFrame? integer The texture frame to hold in this state, from 1.
local State = exmeta.New()

-- State.ResolveMaterials turns the material names into IMaterials.
---@return PhotonElementMeshState
function State.New( self, name, data, collection )
	return PhotonElementState.New( PhotonElementMeshState, name, data, collection ) --[[@as PhotonElementMeshState]]
end

local materials = {}

-- Returns the same IMaterial for every light that uses a name. Material() returns a new object on
-- every call, and the renderer compares materials by identity.
---@param name string
---@return IMaterial
function State.GetMaterial( name )
	local material = materials[name]
	if ( not material ) then
		material = Material( name )
		-- A missing PhotonMaterial may be generated later, so errors aren't stored.
		if ( not material:IsError() ) then materials[name] = material end
	end
	return material
end

local resolvedTables = setmetatable( {}, { __mode = "k" } )

-- Turns the material names of every state an element can use (including inherited ones) into
-- IMaterials. Called when an element spawns, as PhotonMaterials haven't been generated when the
-- states are made.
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