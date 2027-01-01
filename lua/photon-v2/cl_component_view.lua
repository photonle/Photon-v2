Photon2.ComponentView = Photon2.ComponentView or {}

--[[
	Works out how to show a component by itself: which way it faces, how large it is and
	where to look at it from.

	A component can set this with COMPONENT.Preview. Otherwise, its front is:

	1. The way that most of its lights point.
	2. For a lightbar (lights point both ways), the side with takedowns and high beams, or
	   opposite the traffic and brake lights.
	3. One of its long sides.

	Every function takes a component made with CreateForUI.
--]]

local ComponentView = Photon2.ComponentView

---@class PhotonComponentPreview
---@field Position Vector
---@field Angles Angle
---@field Zoom number The entity's scale.
---@field IsAutomatic? boolean Worked out here, not set by the component.

-- Camera angles of each view. Left and right are the component's own, so the left of a lightbar
-- is the driver's side.
ComponentView.Views = {
	{ Name = "Front",	Angles = Angle( 0, 0, 0 ) },
	{ Name = "Rear",	Angles = Angle( 0, 180, 0 ) },
	{ Name = "Left",	Angles = Angle( 0, 90, 0 ) },
	{ Name = "Right",	Angles = Angle( 0, -90, 0 ) },
	{ Name = "Top",		Angles = Angle( 90, 0, 0 ) },
	{ Name = "Bottom",	Angles = Angle( -90, 0, 0 ) }
}

-- How many degrees left of the front the lights of each channel point.
local CHANNEL_DIRECTIONS = {
	["Emergency.SceneForward"] = 0,
	["Vehicle.HighBeam"] = 0,
	["Emergency.SceneLeft"] = 90,
	["Emergency.SceneRight"] = -90,
	["Emergency.Directional"] = 180,
	["Vehicle.Brake"] = 180
}

local UNLIT_STATES = { ["OFF"] = true, ["~OFF"] = true, ["PASS"] = true, ["0"] = true }

-- The size that an automatic preview is scaled to fit in.
local PREVIEW_WIDTH, PREVIEW_HEIGHT, PREVIEW_DEPTH = 54, 24, 40
local PREVIEW_MAX_ZOOM = 12

-- Below this, a lit surface faces too many ways to tell the front (such as a dome or a tube).
local MIN_FACING = 0.15

-- Returns the direction each light points, in the component's space.
---@param ent PhotonLightingComponent
---@return table<any, Vector>
local function getLightDirections( ent )
	local directions = {}
	local entity = ent.Entity
	for id, element in pairs( ent.Elements ) do
		local direction
		if ( ( element.Class == "2D" ) or ( element.Class == "Projected" ) ) then
			direction = element.TranslatedLocalAngles:Forward()
		elseif ( element.Class == "2DMesh" ) then
			direction = element.LocalAngles:Forward()
		elseif ( element.Class == "Mesh" ) then
			direction = Vector( Photon2.MeshCache.GetFacing( element.Model, element.MeshName, element.MeshSubIndex ) )
			direction:Rotate( element.LocalAngles )
			if ( direction:Length() < MIN_FACING ) then direction = nil end
		end
		if ( direction and isnumber( element.BoneParent ) and ( element.BoneParent >= 0 ) ) then
			local matrix = entity:GetBoneMatrix( element.BoneParent )
			if ( matrix ) then
				direction:Rotate( matrix:GetAngles() )
				direction = entity:WorldToLocal( entity:GetPos() + direction ) / entity:GetModelScale()
			end
		end
		directions[id] = direction
	end
	return directions
end

-- Returns the direction of the front, according to the channels that turn on each light.
---@param ent PhotonLightingComponent
---@param directions table<any, Vector>
---@return Vector
local function getFrontFromChannels( ent, directions )
	local sum = Vector()
	for _, segment in pairs( ent.Segments ) do
		for channelMode, sequenceName in pairs( segment.Inputs ) do
			local turn = CHANNEL_DIRECTIONS[string.match( channelMode, "^(.*):" ) or channelMode]
			local sequence = turn and segment.Sequences[sequenceName]
			if ( not sequence ) then continue end
			local lit = {}
			for _, frame in ipairs( sequence.FramesByIndex or {} ) do
				for id, state in pairs( segment.Frames[frame] or {} ) do
					if ( not UNLIT_STATES[tostring( state )] ) then lit[id] = true end
				end
			end
			for id in pairs( lit ) do
				if ( not directions[id] ) then continue end
				local direction = Vector( directions[id] )
				direction:Rotate( Angle( 0, -turn, 0 ) )
				sum = sum + direction
			end
		end
	end
	return sum
end

-- Returns the side that a component's front is on: along X or Y, or straight up.
---@param ent PhotonLightingComponent
---@return Vector
function ComponentView.GetFront( ent )
	local mins, maxs = ComponentView.GetBounds( ent )
	local size = maxs - mins
	-- The long sides of a lightbar are its front and rear.
	local longFront = ( size.y >= size.x ) and Vector( 1, 0, 0 ) or Vector( 0, 1, 0 )

	local directions = getLightDirections( ent )
	local sum, total = Vector(), Vector()
	for _, direction in pairs( directions ) do
		sum = sum + direction
		for axis = 1, 3 do total[axis] = total[axis] + math.abs( direction[axis] ) end
	end

	local axis = 1
	if ( total.y > total[axis] ) then axis = 2 end
	if ( total.z > total[axis] ) then axis = 3 end
	if ( total[axis] == 0 ) then return longFront end

	-- Lights that point down are ignored, as they aren't looked at from below.
	if ( ( math.abs( sum[axis] ) >= total[axis] * 0.5 ) and ( ( axis ~= 3 ) or ( sum.z > 0 ) ) ) then
		local front = Vector()
		front[axis] = ( sum[axis] > 0 ) and 1 or -1
		return front
	end

	local hint = getFrontFromChannels( ent, directions )
	axis = ( math.abs( hint.y ) > math.abs( hint.x ) ) and 2 or 1
	if ( math.abs( hint[axis] ) > 0.5 ) then
		local front = Vector()
		front[axis] = ( hint[axis] > 0 ) and 1 or -1
		return front
	end

	return longFront
end

-- Some models have bones that are tens of thousands of units away. Those are left out.
local MAX_BONE_DISTANCE = 1000

-- For each model, a box around the parts on each bone, in the space of the mesh.
local modelBoxes = {}

hook.Add( "Photon2.MeshCache:Purge", "Photon2:ComponentView", function() modelBoxes = {} end )

local function getModelBoxes( model )
	if ( modelBoxes[model] ) then return modelBoxes[model] end
	local meshes, bindPoses = util.GetModelMeshes( model )
	local boxes = {}
	for _, part in ipairs( meshes or {} ) do
		for _, vertex in ipairs( part.verticies or {} ) do
			local position = vertex.pos
			local bone = vertex.weights and vertex.weights[1] and vertex.weights[1].bone or 0
			local box = boxes[bone]
			if ( not box ) then
				boxes[bone] = { Mins = Vector( position ), Maxs = Vector( position ), BindPose = bindPoses and bindPoses[bone] and bindPoses[bone].matrix }
			else
				local mins, maxs = box.Mins, box.Maxs
				local x, y, z = position:Unpack()
				if ( x < mins.x ) then mins.x = x elseif ( x > maxs.x ) then maxs.x = x end
				if ( y < mins.y ) then mins.y = y elseif ( y > maxs.y ) then maxs.y = y end
				if ( z < mins.z ) then mins.z = z elseif ( z > maxs.z ) then maxs.z = z end
			end
		end
	end
	modelBoxes[model] = boxes
	return boxes
end

---@param mins Vector
---@param maxs Vector
---@return Vector[]
local function getCorners( mins, maxs )
	local corners = {}
	for i = 0, 7 do
		corners[i + 1] = Vector( ( i % 2 == 0 ) and mins.x or maxs.x, ( math.floor( i / 2 ) % 2 == 0 ) and mins.y or maxs.y, ( i < 4 ) and mins.z or maxs.z )
	end
	return corners
end

-- Returns the bounds of what is visible of a component, at a scale of 1. The bounds in a model's
-- file are often far larger.
---@param ent PhotonLightingComponent
---@return Vector mins
---@return Vector maxs
function ComponentView.GetBounds( ent )
	if ( ent.ViewMins ) then return ent.ViewMins, ent.ViewMaxs end
	local entity = ent.Entity
	entity:SetupBones()
	local scale = entity:GetModelScale()
	local mins, maxs
	for bone, box in pairs( getModelBoxes( entity:GetModel() ) ) do
		local matrix = entity:GetBoneMatrix( bone )
		if ( not ( matrix and box.BindPose ) ) then continue end
		if ( matrix:GetTranslation():Distance( entity:GetPos() ) > MAX_BONE_DISTANCE ) then continue end
		matrix = matrix * box.BindPose
		for _, corner in ipairs( getCorners( box.Mins, box.Maxs ) ) do
			local position = entity:WorldToLocal( matrix * corner ) / scale
			mins, maxs = mins or Vector( position ), maxs or Vector( position )
			for axis = 1, 3 do
				mins[axis] = math.min( mins[axis], position[axis] )
				maxs[axis] = math.max( maxs[axis], position[axis] )
			end
		end
	end
	if ( not mins ) then mins, maxs = entity:GetModelBounds() end
	ent.ViewMins, ent.ViewMaxs = mins, maxs
	return mins, maxs
end

-- Returns the component's own COMPONENT.Preview, or one that fits it and faces the camera.
---@param ent PhotonLightingComponent
---@return PhotonComponentPreview
function ComponentView.GetPreview( ent )
	if ( ent.Preview ~= PhotonBaseEntity.Preview ) then return ent.Preview end

	local front = ComponentView.GetFront( ent )
	local mins, maxs = ComponentView.GetBounds( ent )
	local size = maxs - mins
	local rotation = Matrix()
	if ( front.z > 0 ) then
		-- Tilt what faces up (such as a controller) towards the camera.
		rotation:Rotate( Angle( -45, 0, 0 ) )
		rotation:Rotate( Angle( 0, ( size.y >= size.x ) and 180 or 90, 0 ) )
	else
		rotation:Rotate( Angle( 0, 180 - front:Angle().y, 0 ) )
	end
	local extent = Vector()
	for _, corner in ipairs( getCorners( size * -0.5, size * 0.5 ) ) do
		corner = rotation * corner
		for axis = 1, 3 do extent[axis] = math.max( extent[axis], corner[axis] * 2 ) end
	end
	local zoom = math.min( PREVIEW_DEPTH / extent.x, PREVIEW_WIDTH / extent.y, PREVIEW_HEIGHT / extent.z, PREVIEW_MAX_ZOOM )

	return {
		Position = rotation * ( ( mins + maxs ) * -0.5 * zoom ),
		Angles = rotation:GetAngles(),
		Zoom = zoom,
		IsAutomatic = true
	}
end

-- Returns where the middle of a component is in a preview.
---@param ent PhotonLightingComponent
---@param preview PhotonComponentPreview
---@return Vector
function ComponentView.GetCenter( ent, preview )
	local mins, maxs = ComponentView.GetBounds( ent )
	return LocalToWorld( ( mins + maxs ) * 0.5 * preview.Zoom, angle_zero, preview.Position, preview.Angles )
end

-- Returns where to put a camera to see one side of a component.
---@param ent PhotonLightingComponent
---@param preview PhotonComponentPreview How the component is shown.
---@param viewAngles Angle One of ComponentView.Views.
---@param fov number The camera's horizontal field of view.
---@param aspect number The picture's width over its height.
---@return Vector position
---@return Angle angles
function ComponentView.GetCamera( ent, preview, viewAngles, fov, aspect )
	local rotation = Matrix()
	rotation:SetAngles( preview.Angles )
	local camera = rotation * Matrix()
	camera:Rotate( Angle( 0, -preview.Angles.y, 0 ) )
	camera:Rotate( viewAngles )
	local forward, right, up = camera:GetForward(), camera:GetRight(), camera:GetUp()

	local mins, maxs = ComponentView.GetBounds( ent )
	local halfSize = ( maxs - mins ) * 0.5 * preview.Zoom
	local slopeX = math.tan( math.rad( fov * 0.5 ) )
	local slopeY = slopeX / aspect
	local distance = 0
	for _, corner in ipairs( getCorners( -halfSize, halfSize ) ) do
		corner = rotation * corner
		-- Leave some room around it.
		local needed = math.max( math.abs( corner:Dot( right ) ) / slopeX * 1.15, math.abs( corner:Dot( up ) ) / slopeY * 1.15, 8 )
		distance = math.max( distance, needed - corner:Dot( forward ) )
	end

	return ComponentView.GetCenter( ent, preview ) - forward * distance, camera:GetAngles()
end
