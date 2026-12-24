if (exmeta.ReloadFile()) then return end

NAME = "PhotonElement2DMeshState"
BASE = "PhotonElementMeshState"

-- A state of a PhotonElement2DMesh: a mesh light state that also reads a 2D light's colours.
-- SourceDetailColor becomes DrawColor and ShapeGlowColor becomes BloomColor, unless the state
-- sets those itself. The other 2D colour fields are ignored.
---@class PhotonElement2DMeshState : PhotonElementMeshState
---@field SourceDetailColor? PhotonBlendColor | RGB Read as DrawColor.
---@field ShapeGlowColor? PhotonBlendColor | RGB Read as BloomColor.
local State = exmeta.New()

---@return PhotonElement2DMeshState
function State.New( self, name, data, collection )
	if ( ( rawget( data, "DrawColor" ) == nil ) and ( rawget( data, "SourceDetailColor" ) ~= nil ) ) then
		data.DrawColor = data.SourceDetailColor
	end
	if ( ( rawget( data, "BloomColor" ) == nil ) and ( rawget( data, "ShapeGlowColor" ) ~= nil ) ) then
		data.BloomColor = data.ShapeGlowColor
	end
	return PhotonElementMeshState.New( self, name, data, collection ) --[[@as PhotonElement2DMeshState]]
end