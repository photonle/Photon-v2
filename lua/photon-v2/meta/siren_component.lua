if (exmeta.ReloadFile()) then return end

NAME = "PhotonSirenComponent"
BASE = "PhotonLightingComponent"

local print = Photon2.Debug.Print
local printf = Photon2.Debug.PrintF

---@class PhotonSirenComponent : PhotonLightingComponent
---@field Siren number | string
local Component = exmeta.New()

---@param ent photon_entity
---@param controller PhotonController
---@param uiMode? boolean
---@return PhotonLightingComponent
function Component:Initialize( ent, controller, uiMode )
	-- Calls the base constructor but passes LightingComponent as "self"
	-- so LightingComponent is what's actually used for the metatable,
	-- not PhotonBaseEntity.
	local component = PhotonBaseEntity.Initialize( self, ent, controller, uiMode ) --[[@as PhotonSirenComponent]]

	-- A number is one of the vehicle's sirens, which can't be looked up without a controller.
	if ( isnumber( component.Siren ) and IsValid( controller ) ) then
		local sirenName = controller.CurrentProfile.Siren[component.Siren]
		component.Siren = sirenName
	end

	if ( IsValid( controller ) ) then
		if ( self.UseControllerModes ) then
			component.CurrentModes = controller.CurrentModes
		else
			component.CurrentModes = table.Copy( controller.CurrentModes )
		end
	else
		-- Set on this instance, as every copy of the component shares the compiled one.
		component.UseControllerModes = false
		component.CurrentModes = {}
	end

	component.Elements = {}
	component.Segments = {}
	component.ActiveSequences = {}
	component.ActiveIndependentSequences = {}
	component.ActiveDependentSequences = {}

	-- Process light table
	for key, light in pairs(self.Elements) do
		component.Elements[key] = light:Initialize( key, component )
	end

	component.ElementList = {}
	for _, element in SortedPairs( component.Elements ) do
		component.ElementList[#component.ElementList+1] = element
	end

	-- Process segments
	for name, segment in pairs(self.Segments) do
		component.Segments[name] = segment:Initialize( component )
	end

	return component
end

function Component:GetNetworkedChannels()
	local channels = {}
	for channel, _ in pairs( self.InputActions ) do
		if ( istable( self.VirtualOutputs ) ) then
			if ( ( not self.VirtualOutputs[channel] ) ) then
				channels[channel] = true
			end
		else
			channels[channel] = true
		end
	end
	return channels
end