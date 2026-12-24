if (exmeta.ReloadFile()) then return end

NAME = "PhotonElementMesh"
BASE = "PhotonElement"

local manager = Photon2.RenderLightMesh
local print = Photon2.Debug.Print
local printf = Photon2.Debug.PrintF

---@type PhotonElementMesh
local Light = exmeta.New()

Light.Class = "Mesh"
Light.MeshSubIndex = 1
Light.LocalPosition = Vector()
Light.LocalAngles = Angle()

Light.ManipulateAlpha = true
Light.DrawMaterial = "photon/common/glow"
Light.BloomMaterial = "photon/common/glow"

Light.EnableDraw = true
Light.EnableBloom = true

-- How much light the mesh gives per unit of area, from 0 to 8, set on a template or on one
-- element. It scales the light's glow under the shader bloom, so a small light can out-glow
-- a large one; the light itself is drawn the same. See Photon2.RenderLightMesh.GetCaptureColor.
Light.Brightness = 1

Light.Intensity = 0
Light.IntensityGainFactor = 2
Light.IntensityLossFactor = 2
Light.TargetIntensity = 1
Light.IntensityTransitions = false

Light.Scale = Vector( 1, 1, 1 )
Light.BoneParent = -1

Light.DLight = false
Light.DLightFallOff = 0.06

local white = { r = 235, g = 235, b = 255 }
local softWhite = { r = 255, g = 235, b = 205 }
local red = { r = 255, g = 0, b = 0 }
local blue = { r = 0, g = 0, b = 255 }
local green = { r = 0, g = 255, b = 0 }
local amber = { r = 255, g = 128, b = 0 }
local black = { r = 0, g = 0, b = 0 }
local miku = { r = 0, g = 221, b = 192 }

Light.States = {
	["~OFF"] = {
		Intensity = 0,
		IntensityTransitions = true
	},
	["OFF"] = {
		Intensity = 0,
		BloomColor = PhotonColor( 0, 0, 0 ) --[[@as PhotonBlendColor]],
		DrawColor = PhotonColor( 0, 0, 0 ) --[[@as PhotonBlendColor]],
	},
	["R"] = {
		BloomColor = PhotonColor( 255, 0, 0 ):Blend( red ):GetBlendColor(),
		DrawColor = PhotonColor( 255, 128, 0 ):Blend( red ):GetBlendColor(),
	},
	["G"] = {
		BloomColor = PhotonColor( 0, 255, 0 ):Blend( green ):GetBlendColor(),
		DrawColor = PhotonColor( 128, 255, 128 ):Blend( green ):GetBlendColor(),
	},
	["B"] = {
		BloomColor = PhotonColor( 0, 0, 255 ):Blend( blue ):GetBlendColor(),
		DrawColor = PhotonColor( 0, 150, 255 ):Blend( blue ):GetBlendColor(),
	},
	["A"] = {
		BloomColor = PhotonColor( 255, 100, 0 ):Blend( amber ):GetBlendColor(),
		DrawColor = PhotonColor( 255, 180, 0 ):Blend( amber ):GetBlendColor(),
	},
	["W"] = {
		BloomColor = PhotonColor( 200, 200, 255 ):Blend( white ):GetBlendColor(),
		DrawColor = PhotonColor( 255, 255, 255 ):Blend( white ):GetBlendColor(),
	},
	["SW"] = {
		BloomColor = PhotonColor( 255, 195, 175 ):Blend( softWhite ):GetBlendColor(),
		DrawColor = PhotonColor( 255, 245, 205 ):Blend( softWhite ):GetBlendColor(),
	},
	["M"] = {
		BloomColor = PhotonColor( 0, 150, 120 ):Blend( miku ):GetBlendColor(),
		DrawColor = PhotonColor( 75, 225, 190 ):Blend( miku ):GetBlendColor(),
	},
}

function Light.New( light, template )

	-- Map shorthand parameters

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

	if ( not light.MeshName ) then
		if ( isstring( light[4] ) ) then
			light.MeshName = light[4]
		elseif ( istable( light[4] ) ) then
			light.MeshName = light[4][1]
			light.MeshSubIndex = light[4][2]
		end
	end
	
	setmetatable( light, { __index = (template or PhotonElementMesh ) } )

	-- DrawMaterial and BloomMaterial stay names here. Light:Initialize turns them into
	-- IMaterial objects.

	return light
end

function Light.OnFileLoad()
	-- Setup light states...
	for key, value in pairs( Light.States ) do
		Light.States[key] = PhotonElementMeshState:New( key, value, Light.States )
	end
end

function Light.NewTemplate( data )
	return setmetatable( data, { __index = PhotonElementMesh })
end

function Light:Initialize( id, component )
	-- Lazy loading of materials, as on PhotonElement2D. Here self is the compiled element, which
	-- every spawned copy shares, so each name is looked up once. It is not done when the
	-- component compiles: a vehicle's equipment entries compile while the libraries load, before
	-- any PhotonMaterial is generated, and Material() returns the error material for a name
	-- that does not exist yet.
	if ( isstring( self.DrawMaterial ) ) then
		self.DrawMaterial = PhotonElementMeshState.GetMaterial( self.DrawMaterial --[[@as string]] )
	end

	if ( isstring( self.BloomMaterial ) ) then
		self.BloomMaterial = PhotonElementMeshState.GetMaterial( self.BloomMaterial --[[@as string]] )
	end

	-- The same for the materials its states name.
	PhotonElementMeshState.ResolveMaterials( self.States )

	self = PhotonElement.Initialize( self, id, component ) --[[@as PhotonElementMesh]]
	local parentEntity = component.Entity
	self.Matrix = Matrix()
	self.DrawColor = PhotonElementColor()
	self.BloomColor = PhotonElementColor()
	-- BloomColor as the shader bloom's capture draws it: scaled for this light's Brightness.
	self.CaptureColor = PhotonElementColor()
	if ( isnumber( self.Scale ) ) then self.Scale = Vector( self.Scale --[[@as number]], self.Scale--[[@as number]], self.Scale--[[@as number]] ) end
	
	-- Fix for bizarre scaling bug in 64-bit game
	self.Scale = self.Scale + Vector( 0.0000000001, 0.0000000001, 0.0000000001 )
	self.FinalScale = self.Scale

	local scale = parentEntity:GetModelScale()
	if ( scale ~= 1 ) then
		self:SetLightScale( scale )
	end

	if ( isstring( self.BoneParent ) ) then
		self.BoneParent = parentEntity:LookupBone( self.BoneParent --[[@as string]] )
	end

	if ( not self.Mesh and CLIENT ) then
		self.Mesh = Photon2.MeshCache.GetMesh( self.Model, self.MeshName, self.MeshSubIndex )
	end

	return self
end

function Light:SetLightScale( scale )
	-- TODO
	self.FinalScale = self.Scale * scale
	-- UpdatePlacement finds the placement for the new scale.
	self.Placement = nil
end

-- Internal
function Light:Activate()
	if not PhotonElement.Activate( self ) then return end
	self.Deactivate = false
	if (self.IsActivated) then return end
	self.IsActivated = true
	manager.Active[#manager.Active+1] = self
end

-- Intenal
function Light:DeactivateNow()
	self.IsActivated = false
	self.Deactivate = false
end

local function interpolateY(ang, min, max)

	if ( min > max ) then
		if ( ang < max ) then
			ang = ang + 360
		end
		max = max + 360
	elseif min < 0 then
		min = min - min
		max = max - min
		ang = ang - min
	end

	-- Ensure X is within the valid range
	if ang < min then
		ang = min
	elseif ang > max then
		ang = max
	end

	-- Calculate Y using a sine wave with adjustable frequency
	local t = (ang - min) / (max - min)
	local Y = math.sin(math.pi * t)

	return math.Round(Y, 3)
end

--[[
		Placement

	Where a light is depends on its component (or the bone it is on), and on its own position,
	angles and scale there. The lights of a component for which all of that is the same share one
	placement, and so one matrix: lights modeled in place all do. Photon2.RenderLightMesh.OnPreRender
	then works each place out once, however many lights are there, and the draw passes set the
	matrix once for all of them.
--]]

---@class PhotonMeshRig What the mesh lights of one spawned component share.
---@field Anchors table<number, PhotonMeshAnchor> By bone, -1 for the component itself.
---@field Placements table<string, PhotonMeshPlacement>
---@field BonesPass? integer The pass the component's bones were last set up in.

---@class PhotonMeshAnchor Where a component, or one of its bones, is in the world.
---@field Rig PhotonMeshRig
---@field Parent Entity
---@field Bone number
---@field Position? Vector
---@field Angles? Angle
---@field Pass? integer The pass it was last worked out in.

---@class PhotonMeshPlacement Where one or more lights are in the world.
---@field Anchor PhotonMeshAnchor
---@field LocalPosition Vector
---@field LocalAngles Angle
---@field Scale Vector
---@field Matrix VMatrix
---@field Position? Vector
---@field Angles? Angle
---@field Pass? integer The pass it was last worked out in.

-- An entry goes when no light uses it any more, such as after a change of scale.
local weakValues = { __mode = "v" }

-- Internal. Finds the placement the light shares, or makes it.
---@return PhotonMeshPlacement
function Light:FindPlacement()
	local component = self.Component --[[@as table]]
	---@type PhotonMeshRig
	local rig = component.MeshRig
	if ( not rig ) then
		rig = { Anchors = setmetatable( {}, weakValues ), Placements = setmetatable( {}, weakValues ) }
		component.MeshRig = rig
	end

	local bone = self.BoneParent --[[@as number]]
	if ( bone < 0 ) then bone = -1 end

	local position, angles, scale = self.LocalPosition, self.LocalAngles, self.FinalScale
	-- Nine digits tell any two of the engine's numbers apart, so only equal ones share.
	local key = string.format( "%d %.9g %.9g %.9g %.9g %.9g %.9g %.9g %.9g %.9g", bone,
		position[1], position[2], position[3], angles[1], angles[2], angles[3], scale[1], scale[2], scale[3] )

	local placement = rig.Placements[key]
	if ( not placement ) then
		local anchor = rig.Anchors[bone]
		if ( not anchor ) then
			anchor = { Rig = rig, Parent = self.Parent, Bone = bone }
			rig.Anchors[bone] = anchor
		end
		placement = { Anchor = anchor, LocalPosition = position, LocalAngles = angles, Scale = scale, Matrix = Matrix() }
		rig.Placements[key] = placement
	end

	self.Placement = placement
	self.Matrix = placement.Matrix
	return placement
end

---@param anchor PhotonMeshAnchor
---@param pass? integer
local function updateAnchor( anchor, pass )
	local parent = anchor.Parent
	if ( anchor.Bone < 0 ) then
		anchor.Position, anchor.Angles = parent:GetPos(), parent:GetAngles()
	else
		local rig = anchor.Rig
		if ( ( not pass ) or ( rig.BonesPass ~= pass ) ) then
			parent:SetupBones()
			rig.BonesPass = pass
		end
		local matrix = parent:GetBoneMatrix( anchor.Bone )
		anchor.Position, anchor.Angles = matrix:GetTranslation(), matrix:GetAngles()
	end
	anchor.Pass = pass
end

-- Internal. Puts the light where its component is now.
function Light:UpdatePlacement()
	local placement = self.Placement or self:FindPlacement()
	-- Nil outside of OnPreRender. The component may have moved since then, so nothing is reused.
	local pass = manager.Pass

	if ( ( not pass ) or ( placement.Pass ~= pass ) ) then
		local anchor = placement.Anchor
		if ( ( not pass ) or ( anchor.Pass ~= pass ) ) then updateAnchor( anchor, pass ) end

		placement.Position, placement.Angles = LocalToWorld( placement.LocalPosition, placement.LocalAngles, anchor.Position, anchor.Angles )

		-- SetAngles keeps the matrix's old scale on the wrong axes, so a non-uniform scale (a
		-- PhotonElement2DMesh's width and height) would shear it. Reset first.
		local matrix = placement.Matrix
		matrix:Identity()
		matrix:SetTranslation( placement.Position )
		matrix:SetAngles( placement.Angles )
		matrix:SetScale( placement.Scale )
		placement.Pass = pass
	end

	self.Position, self.Angles = placement.Position, placement.Angles
end

-- Internal
function Light:DoPreRender()
	if ( #self.SortedInputActions < 1 ) and ( self.CurrentStateId == "OFF" ) then self.Deactivate = true end

	if ( self.Deactivate or ( not IsValid( self.Parent ) ) ) then self:DeactivateNow() end
	if ( not self.IsActivated ) then return nil end

	self:UpdateProxyState()

	
	if ( self.IntensityTransitions ) then
		local state = self.States[self.CurrentStateId]
		if ( self.Intensity > self.TargetIntensity ) then
			self.Intensity = self.Intensity - (RealFrameTime() * self.IntensityLossFactor)
			if ( ( self.Intensity < self.TargetIntensity ) ) then
				self.Intensity = self.TargetIntensity
				
				-- Fade out support
				if ( self.CurrentStateId == self.DeactivationState ) then
					self.Deactivate = true
				end
			else
			end
		else
			self.Intensity = self.Intensity + (RealFrameTime() * self.IntensityGainFactor)
			if (self.Intensity > self.TargetIntensity) then
				self.Intensity = self.TargetIntensity
			end
		end
		self.DrawColor:SetIntensity( self.Intensity )
		self.BloomColor:SetIntensity( self.Intensity )
		self.CaptureColor:SetIntensity( self.Intensity )
	end

	if ( self.Proxies ) then
		if (self.Mirror2) then

			local peak = self.Mirror2[1]
			local fov = self.Mirror2[2]
			
			local min = ( peak - ( fov / 2 ) ) % 360
			local max = ( peak + ( fov / 2 ) ) % 360

			local ang = (self:GetProxy("R")) % 360
			-- local shift = 

			-- print("Ang: " .. math.Round(ang) .. " Min: " .. tostring( min ) .. " Max: " .. tostring( max ) )

			-- print("Progress:" .. calculateProgress( peak, fov, ang ) )
			
			-- TODO: Proxy checking is causing meshes to stay in the render queue when they should be off.
			-- (low priority because actual impact seems negligible)
			self.Intensity = interpolateY( ang, min, max )
			-- print("proxy is overriding intensity: " .. tostring( self.Intensity ))
			-- self.Intensity = calculateProgress( peak, fov, ang )
		
		elseif ( self.Mirror ) then
			local proxAng = (self:GetProxy("R") + self.Mirror[3]) % 360
			self.Intensity = interpolateY( proxAng, self.Mirror[1], self.Mirror[2])
			
		end
		
		-- print( "PROXY!   ...   " .. tostring(self:GetProxy("R")))
		self.DrawColor:SetIntensity( self.Intensity )
		self.BloomColor:SetIntensity( self.Intensity )
		self.CaptureColor:SetIntensity( self.Intensity )
	end

	-- A light that is dark this frame is not drawn, so it needs no place. A preview's light does:
	-- its component runs after this, so the light can come on before it is drawn.
	if ( ( self.Intensity > 0 ) or self.UIMode ) then
		self:UpdatePlacement()
	end

	return self
end

-- Internal
function Light:OnStateChange( state )
	self.DrawColor:SetTarget( state.DrawColor )
	self.BloomColor:SetTarget( state.BloomColor )
	if ( manager and manager.GetCaptureColor ) then
		self.CaptureColor:SetTarget( manager.GetCaptureColor( state.BloomColor, self.Brightness ) )
	end

	self.IntensityTransitions = state.IntensityTransitions
	self.TargetIntensity = state.Intensity
	self.IntensityGainFactor = state.IntensityGainFactor
	self.IntensityLossFactor = state.IntensityLossFactor

	-- IMaterial objects or nil, never names: see PhotonElementMeshState.ResolveMaterials.
	self.DrawMaterial = state.DrawMaterial
	self.BloomMaterial = state.BloomMaterial

	if ( state.IntensityTransitions ) then

	elseif ( self.TargetIntensity ~= 1 or (self.TargetIntensity ~= self.Intensity) ) then
		self.Intensity = self.TargetIntensity
		self.DrawColor:SetIntensity( self.Intensity )
		self.BloomColor:SetIntensity( self.Intensity )
		self.CaptureColor:SetIntensity( self.Intensity )
	else
		self.Intensity = self.TargetIntensity
		self.DrawColor:SetIntensity( self.Intensity )
		self.BloomColor:SetIntensity( self.Intensity )
		self.CaptureColor:SetIntensity( self.Intensity )
	end

end

Light.OnFileLoad()