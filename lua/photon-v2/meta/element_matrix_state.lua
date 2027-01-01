if (exmeta.ReloadFile()) then return end

NAME = "PhotonElementMatrixState"
BASE = "PhotonElementMeshState"

---@class PhotonElementMatrixState : PhotonElementMeshState
---@field Message? string The name of the message to show, from the element's Messages.
---@field Color? string The state to take the colors from (Default = the element's Color).
local State = exmeta.New()

---@return PhotonElementMatrixState
function State.New( self, name, data, collection )
	return PhotonElementState.New( PhotonElementMatrixState, name, data, collection ) --[[@as PhotonElementMatrixState]]
end
