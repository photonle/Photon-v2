if (exmeta.ReloadFile()) then return end

NAME = "PhotonSequence"
--- Frames are stored in the numerical indexes of the table.
---@class PhotonSequence
---@field Name string
---@field Segment PhotonElementingSegment
---@field CurrentFrame integer Currently active frame of the sequence.
---@field IsRepeating boolean
---@field RestartFrame integer Step the sequence goes back to after its last one. Any steps before it only play once, when the sequence starts.
---@field FramesByIndex integer[]
---@field UsedLightsByIndex table<integer, boolean>
---@field UsedLights PhotonElement[]
---@field Rank number Sequence's rank in an input pattern.
---@field PriorityScore number
---@field AcceptControllerPulse boolean (Internal) If the sequence is configured to utilize pulses (used for variable frame timing).
---@field FrameDuration number
---@field Synchronize boolean If the sequence should always synchronize to its controller's rolling frame index.
---@field UseVariableFrameDuration boolean
---@field VariableFrameDurationTime number
---@field VariableFrameDurationSlow number
---@field VariableFrameDurationFast number
---@field VariableFrameDurationRate number
---@field DriftInterval? number If set, the elements drift out of step with each other. Average seconds between each one's picks.
---@field LateElements? boolean[] (Drift) If each of the UsedLights is one step late.
---@field StepBefore? table<PhotonElement, string> (Drift) The step played before the active one.
local Sequence = exmeta.New()

local _, warn = Photon2.Debug.Declare( "Sequence" )

local print = Photon2.Debug.Print
local printf = Photon2.Debug.PrintF

local RealTime = RealTime
local random = math.random

-- Of sequences without a timing of their own, which the controller steps
local REGULAR_FRAME_DURATION = 1/24

Sequence.IsRepeating = true
Sequence.RestartFrame = 1
Sequence.FrameDuration = nil
Sequence.PhaseOffset = 0

-- Returns the step to play at a position that may be past the sequence's end.
---@param sequence PhotonSequence
---@param position integer
---@return integer
local function getStepIndex( sequence, position )
	local restart = sequence.RestartFrame
	if ( restart == 1 ) then return ( ( position - 1 ) % #sequence ) + 1 end
	-- Position is 0 until a sequence takes its first step
	if ( position < 1 ) then return 1 end
	if ( position <= #sequence ) then return position end
	return restart + ( ( position - restart ) % ( #sequence - restart + 1 ) )
end

-- Returns initialized Sequence for a spawned component.
---@param segment PhotonElementingSegment
---@return PhotonSequence
function Sequence:Initialize( name, segment, priorityScore, rank, phase )
	---@type PhotonSequence
	local instance = {
		Name = name,
		Segment = segment,
		CurrentFrame = 1,
		UsedLights = {},
		PriorityScore = priorityScore or 0,
		Rank = rank or 0
	}

	if ( phase ) then
		-- ErrorNoHalt("\n\n\nSequence initialized with a PHASE OFFSET: " .. tostring( phase ) .. "\n\n\n")
		-- Degrees are of the part that repeats
		instance.PhaseOffset = Photon2.Util.PhaseOffset( #self.FramesByIndex - self.RestartFrame + 1, phase )
		-- print("Actual phase offset: " .. tostring( instance.PhaseOffset ) )
	end

	local lights = segment.Elements

	for i=1, #self.UsedLightsByIndex do
		instance.UsedLights[#instance.UsedLights+1] = lights[self.UsedLightsByIndex[i]]
	end

	-- Setup instance frame mapping.
	-- Uses Sequence object to act as array of direct frame references instead of repeated table look-ups.
	for i=1, #self.FramesByIndex do
		instance[i] = segment.InitializedFrames[self.FramesByIndex[i]]
	end

	return setmetatable( instance, { __index = self } )
end


-- Returns new Sequence for compiled component.
---@param name string
---@param frameSequence table
---@param segment PhotonElementingSegment
---@param data? table What the fuck is this for?
---@return PhotonSequence
function Sequence.New( name, frameSequence, segment, data )
	---@type PhotonSequence

	-- unclear why this is needed
	frameSequence._previous = nil

	local shouldRepeat = true

	if ( frameSequence.IsRepeating ~= nil ) then
		shouldRepeat = frameSequence.IsRepeating
	end

	local sequence = {
		Name = name,
		IsRepeating = shouldRepeat,
		Synchronize = frameSequence.Synchronize,
		FrameDuration = frameSequence.FrameDuration,
		DriftInterval = frameSequence.DriftInterval
	}

	if ( frameSequence.VariableFrameDuration ) then
		local var = frameSequence.VariableFrameDuration
		sequence.Synchronize = false
		sequence.UseVariableFrameDuration = true
		sequence.VariableFrameDurationSlow = var.Slow or 0.1
		sequence.VariableFrameDurationFast = var.Fast or 1
		sequence.VariableFrameDurationRate = var.Rate or 0.5
		sequence.AcceptControllerPulse = true
		if ( sequence.VariableFrameDurationSlow > sequence.VariableFrameDurationFast ) then
			local slow = sequence.VariableFrameDurationFast
			sequence.VariableFrameDurationFast = sequence.VariableFrameDurationSlow
			sequence.VariableFrameDurationSlow = slow
		end
	end

	-- If not set, sequence will use the Segment's setting
	if ( sequence.Synchronize == nil ) then 
		sequence.Synchronize = segment.Synchronize
	end

	if ( frameSequence.FrameDuration == nil ) then
		sequence.FrameDuration = segment.FrameDuration
	end

	if ( sequence.FrameDuration ) then
		sequence.AcceptControllerPulse = true
		sequence.Synchronize = false
	end

	local usedLightsByKey = {}
	local checkedFrames = {}
	local rebuiltFrameSequence = {}

	for key, frame in ipairs( frameSequence ) do
		rebuiltFrameSequence[key] = frame
		if (checkedFrames[frame]) then continue end
		if ( not segment.Frames[frame] ) then
			error("Frame #" .. tostring(frame) .. " does not exist.")
		end
		for lightIndex, state in pairs( segment.Frames[frame] ) do
			usedLightsByKey[lightIndex] = true
		end
		checkedFrames[frame] = true
	end

	local usedLights = {}
	for lightIndex, _ in pairs( usedLightsByKey ) do
		usedLights[#usedLights+1] = lightIndex
	end

	if ( shouldRepeat and frameSequence.RestartFrame ) then
		if ( rebuiltFrameSequence[frameSequence.RestartFrame] ) then
			sequence.RestartFrame = frameSequence.RestartFrame
		else
			warn( "Sequence [%s] can't restart at [%s], as it has %s steps. It will restart at its first one.", tostring( name ), tostring( frameSequence.RestartFrame ), #rebuiltFrameSequence )
		end
	end

	sequence.UsedLightsByIndex = usedLights
	sequence.FramesByIndex = rebuiltFrameSequence

	return setmetatable( sequence, { __index = PhotonSequence } )
end

function Sequence:OnPulse()
	if ( ( self.NextFrame <= RealTime() ) ) then
		self:IncrementFrame()
		return true
	end
	return false
end

-- Sends the active step to the elements of a drifting sequence. Late elements get the step before
-- it. An element only changes between late and on time while both steps are the same to it, so it
-- never skips a flash.
---@param isNewStep? boolean
function Sequence:ApplyDriftingFrame( isNewStep )
	if ( isNewStep ) then self.StepBefore = self.PreviousFrame end

	local active = self.ActiveFrame
	local before = self.StepBefore or active
	local late = self.LateElements
	local chance = ( self.FrameDuration or REGULAR_FRAME_DURATION ) / self.DriftInterval

	local usedLights = self.UsedLights
	for i=1, #usedLights do
		local light = usedLights[i]
		local stateId = active[light]
		if ( isNewStep and ( stateId == before[light] ) and ( random() < chance ) ) then
			late[i] = random() < 0.5
		end
		if ( late[i] ) then stateId = before[light] end
		if ( stateId ) then light:SetInput( self.Name, stateId ) end
	end
end

function Sequence:ApplyCurrentFrame( frame )

	-- allow empty sequences to silently fail
	if ( #self < 1 ) then return end

	if ( ( not self.Synchronize ) and ( not force ) ) then
		frame = self.CurrentFrame
	end

	if ( self.IsRepeating and self.RestartFrame == 1 ) then
		self.CurrentFrame = (frame - 1 % #self) + 1
	elseif ( not self.IsRepeating ) then
		if ( not self.PreviousFrame ) then self.CurrentFrame = 1 end
		if ( self.CurrentFrame >= #self ) then
			self.CurrentFrame = #self
		else
			self.CurrentFrame = self.CurrentFrame
		end
	else
		self.CurrentFrame = (frame - 1 % #self) + 1
	end

	local phasedCurrentFrame = getStepIndex( self, self.CurrentFrame + self.PhaseOffset )

	self.ActiveFrame = self[phasedCurrentFrame]
	if ( self.DriftInterval ) then
		self:ApplyDriftingFrame()
	elseif not (self.PreviousFrame == self.ActiveFrame) then
		if ( not self.ActiveFrame ) then
			error( "Invalid frame [" .. tostring( self.CurrentFrame ) .. "]" )
		end
		for light, stateId in pairs( self.ActiveFrame ) do
			light:SetInput( self.Name, stateId )
		end
	end
	self.PreviousFrame = self.ActiveFrame
end

---comment
---@param frame? number Parent frame count. Will be ignored if sequence isn't synchronized.
---@param force? boolean If true, forces squence to use frame parameter and not discard it. (Used for previewing.)
function Sequence:IncrementFrame( frame, force )
	-- print("Frame parameter: " .. tostring( frame ))
	if ( self.FrameDuration ) then
		if ( self.UseVariableFrameDuration ) then
			self:UpdateVariableFrameDuration()
		end
		local nextFrame = self.NextFrame + self.FrameDuration
		-- Resets frame timing in case things get fucked
		if ( nextFrame < RealTime() ) then
			nextFrame = RealTime() + self.FrameDuration
		elseif ( self.NextFrame + .01 > ( RealTime() + self.FrameDuration ) ) then
			nextFrame = self.NextFrame
		end
		self.NextFrame = nextFrame
	end

	-- allow empty sequences to silently fail
	if ( #self < 1 ) then return end

	if ( ( not self.Synchronize ) and ( not force ) ) then
		frame = self.CurrentFrame
	end

	if ( self.IsRepeating and self.RestartFrame == 1 ) then
		self.CurrentFrame = (frame % #self) + 1
		-- print("Normal current frame: " .. tostring( self.CurrentFrame ) .. " Frame: " .. tostring( frame ) )
	elseif ( not self.IsRepeating ) then

		if ( not self.PreviousFrame ) then self.CurrentFrame = 0 end
		
		if ( self.CurrentFrame >= #self ) then
			self.CurrentFrame = #self
		else
			self.CurrentFrame = self.CurrentFrame + 1
		end

	else
		self.CurrentFrame = getStepIndex( self, frame + 1 )
	end

	-- self.CurrentFrame = frame
	-- if (self.CurrentFrame > #self) then
	-- 	if (self.IsRepeating) then
	-- 		print("sequence should repeat")
	-- 		self.CurrentFrame = self.RestartFrame
	-- 	else
	-- 		print("sequence should not repeat")
	-- 		self.CurrentFrame = #self
	-- 	end
	-- end
	local phasedCurrentFrame = getStepIndex( self, self.CurrentFrame + self.PhaseOffset )
	-- print("======\nCurrentFrame: " .. tostring( self.CurrentFrame ) .. "\nNew: " .. tostring(( )) )
	self.ActiveFrame = self[phasedCurrentFrame]
	if ( self.DriftInterval ) then
		self:ApplyDriftingFrame( true )
	elseif not (self.PreviousFrame == self.ActiveFrame) then
		-- print( "current frame: " .. tostring(self.CurrentFrame) )
		if ( not self.ActiveFrame ) then
			error( "Invalid frame [" .. tostring( self.CurrentFrame ) .. "]" )
		end
		for light, stateId in pairs( self.ActiveFrame ) do
			light:SetInput( self.Name, stateId )
			-- light:SetState( stateId, self.Segment.Name, self.PriorityScore, self.Rank )
		end
	end
	self.PreviousFrame = self.ActiveFrame
end

function Sequence:Activate()
	if ( not self.Synchronize ) then
		self.CurrentFrame = 0
		if ( self.UseVariableFrameDuration ) then
			self.VariableFrameDurationTime = self.VariableFrameDurationTime or RealTime()
			self:UpdateVariableFrameDuration()
		end
		if ( self.FrameDuration ) then
			self.NextFrame = RealTime() + self.FrameDuration
		end
	end
	if ( self.DriftInterval ) then
		-- Every element starts in step
		self.LateElements = {}
		self.StepBefore = nil
	end
	local usedLights = self.UsedLights
	for i=1, #usedLights do
		-- usedLights[i]:Activate()
		usedLights[i]:AddInput( self.Name, (self.PriorityScore * 100 + self.Rank )  )
	end
end

function Sequence:UpdateVariableFrameDuration()
	self.FrameDuration = Photon2.Util.DynamicTimer( self.VariableFrameDurationTime, self.VariableFrameDurationRate, self.VariableFrameDurationSlow, self.VariableFrameDurationFast )
end

function Sequence:Deactivate() 
	self.VariableFrameDurationTime = nil
	local usedLights = self.UsedLights
	for i=1, #usedLights do
		-- usedLights[i].Deactivate = true
		usedLights[i]:RemoveInput( self.Name )
	end
	self.PreviousFrame = nil
end


function Sequence:Clear()
	for i = 1, #self do
		self[i] = nil
	end
end