if (exmeta.ReloadFile()) then return end

NAME = "PhotonElementSound"
BASE = "PhotonElement"

local info, warn, warn_once = Photon2.Debug.Declare( "SoundElement")

---@type PhotonElementSound
local Sound = exmeta.New()

Sound.Class = "Sound"

Sound.Volume = 1
Sound.VolumeTransition = 0.1
Sound.Pitch = 100
Sound.PitchTransition = 0.01
Sound.Level = 85
Sound.DSP = 118
-- Sound.DSP = 1
Sound.Muted = false

-- Speeds are in units per second. 13503 is the speed of sound, at 1 unit = 1 inch.
Sound.DopplerEnabled = true
Sound.DopplerSpeedOfSound = 13503
Sound.DopplerStrength = 1
Sound.DopplerMinMultiplier = 0.75
Sound.DopplerMaxMultiplier = 1.35
Sound.DopplerPitchTransition = 0.05

-- Time constant of the filter that smooths the measured speed, in seconds.
local dopplerSmoothing = 0.15
-- A faster reading (about 340 mph) is a view change or a teleport, and is ignored.
local dopplerMaxRadialSpeed = 6000
-- Pitch changes smaller than this are not sent to the sound.
local dopplerPitchStep = 0.25

-- Only playing sounds are updated. One shared hook handles every sound element.
local activeSounds = setmetatable( {}, { __mode = "k" } )

-- Restarts the speed measurement.
local function resetDopplerTracking( element )
	element.DopplerPreviousDistance = nil
	element.DopplerPreviousTime = nil
	element.DopplerRadialSpeed = nil
end

-- Clears all Doppler state, when a sound starts or stops.
local function clearDoppler( element )
	resetDopplerTracking( element )
	element.DopplerMultiplier = nil
	element.AppliedPitch = nil
	element.PitchTransitionEnd = nil
end

-- Measures speed from the change in distance between EyePos() and the source. GetVelocity()
-- isn't used, as a camera entity can move on its own.
local function getDopplerMultiplier( element, listenerPos, now )
	local distance = listenerPos:Distance( element.Parent:GetPos() )
	local previousDistance = element.DopplerPreviousDistance
	local previousTime = element.DopplerPreviousTime
	element.DopplerPreviousDistance = distance
	element.DopplerPreviousTime = now

	local radialSpeed = element.DopplerRadialSpeed or 0

	if ( previousDistance and previousTime ) then
		local dt = now - previousTime
		if ( dt > 0.0001 ) then
			-- Positive while approaching.
			local measured = ( previousDistance - distance ) / dt
			if ( math.abs( measured ) <= dopplerMaxRadialSpeed ) then
				-- Frame-to-frame differences are noisy, so the speed is smoothed.
				radialSpeed = radialSpeed + ( measured - radialSpeed ) * ( 1 - math.exp( -dt / dopplerSmoothing ) )
				element.DopplerRadialSpeed = radialSpeed
			end
		end
	end

	local c = element.DopplerSpeedOfSound
	if ( c <= 0 ) then return 1 end

	local denominator = math.max( c - radialSpeed * element.DopplerStrength, c * 0.1 )
	return math.Clamp( c / denominator, element.DopplerMinMultiplier, element.DopplerMaxMultiplier )
end

if ( CLIENT ) then
	local dopplerEnabled = GetConVar( "ph2_enable_doppler" )
	local dopplerOwnVehicle = GetConVar( "ph2_enable_doppler_own_vehicle" )

	hook.Add( "Think", "Photon2:SoundElementDoppler", function()
		if ( next( activeSounds ) == nil ) then return end

		local ply = LocalPlayer()
		if ( not IsValid( ply ) ) then return end

		local listenerPos = EyePos()
		local now = RealTime()
		local enabled = dopplerEnabled:GetBool()

		-- Sounds on the player's own vehicle move with them, so there is no shift to hear. Measuring
		-- one would pick up the third-person camera, and the siren would warble with the mouse.
		local ownController
		if ( enabled and not dopplerOwnVehicle:GetBool() ) then
			local seat = ply:GetVehicle()
			if ( IsValid( seat ) ) then ownController = seat:GetPhotonControllerFromAncestor() end
		end

		for element in pairs( activeSounds ) do
			local patch = element.Sound
			if ( not patch or not IsValid( element.Parent ) or not patch:IsPlaying() ) then
				activeSounds[element] = nil
				clearDoppler( element )
			else
				local multiplier = 1
				if ( enabled and ( element.DopplerEnabled ~= false ) and not ( ownController and element.Component.PhotonController == ownController ) ) then
					multiplier = getDopplerMultiplier( element, listenerPos, now )
				else
					resetDopplerTracking( element )
				end
				element.DopplerMultiplier = multiplier

				-- Don't cut a pitch transition short.
				if ( now >= ( element.PitchTransitionEnd or 0 ) ) then
					local pitch = math.Clamp( ( element.Pitch or 100 ) * multiplier, 0, 255 )
					local applied = element.AppliedPitch
					-- Small changes are skipped, except the last one back to the sound's own pitch.
					if ( ( not applied ) or ( math.abs( pitch - applied ) >= dopplerPitchStep ) or ( multiplier == 1 and pitch ~= applied ) ) then
						patch:ChangePitch( pitch, element.DopplerPitchTransition )
						element.AppliedPitch = pitch
					end
				end
			end
		end
	end )
end

---@param element PhotonElementSound
---@param template any
function Sound.New( element, template )
	if ( isstring( element[2] ) ) then
		element.File = element[2]
	end
	setmetatable( element, { __index = ( template or PhotonElementSound ) } )
	return element
end

Sound.States = {
	["OFF"] = {
		Mute = true,
		Play = false,
	},
	["ON"] = {
		Mute = false,
		Play = true
	},
	["HORN"] = {
		Mute = false,
		Play = true,
	},
	["MUTE"] = {
		Mute = true,
		Play = true
	}
}

function Sound.NewTemplate( data )
	return setmetatable( data, { __index = PhotonElementSound })
end

function Sound:Initialize( id, component )
	---@type PhotonElementSound
	self = PhotonElement.Initialize( self, id, component )
	self.SoundIdentifier = "SoundElement[" .. id .. "]"
	if ( self.Tone ) then self:SetTone( self.Tone ) end
	return self
end

function Sound:SetTone( tone )
	if ( self.Component.Siren ) then
		local siren = Photon2.GetSiren(self.Component.Siren)
		if ( not siren ) then warn_once( "Unable to locate siren [%s]", self.Component.Siren ) return end
		local data = siren.Tones[tone]
		if ( data ) then
			self.File = data.Sound
			self.ToneData = data
		end
	else
		ErrorNoHalt("Component does not have .Siren defined.")
	end
	-- local data = Photon2.GetSirenTone( tone )

	-- self.File = data.Sound
end

---@param state PhotonElementSoundState
function Sound:OnStateChange( state )
	if ( state.Name ~= "OFF" ) and ( not self.IsActivated ) then
		self:Activate()
	end
	self.Volume = state.Volume
	self.Pitch = state.Pitch
	self.DSP = state.DSP
	self.Level = state.Level
	self.Playing = state.Play
	self.PitchTransition = state.PitchTransition
	self.VolumeTransition = state.VolumeTransition
	self:Sync()
end

function Sound:Sync()
	self:SetPlay( self.Playing )
	self:SetVolume( self.Volume, self.VolumeTransition )
	self:SetLevel( self.Level )
	self:SetPitch( self.Pitch, self.PitchTransition )
	self:SetMute( self.Muted )
	self:SetDSP( self.DSP )
end

function Sound:Activate()
	self.Deactivate = false
	if (self.IsActivated) then return end
	self.IsActivated = true
	if ( self.File ) then
		if ( not self.Sound ) then
			self.Sound = CreateSound( self.Parent, self.File )
			self:Sync()
		end
	end
end

function Sound:DeactivateNow()
	self.IsActivated = false
	self.Deactivate = false
	if ( self.Sound ) then self.Sound:Stop() end
	self.Sound = nil
	activeSounds[self] = nil
	clearDoppler( self )
end

function Sound:SetVolume( volume, transition )
	transition = transition or 0
	-- self.Volume = volume
	if ( self.Muted ) then volume = 0; transition = 0; end
	if ( self.Sound ) then self.Sound:ChangeVolume( volume, transition ) end
end

function Sound:SetPitch( pitch, transition )
	transition = transition or 0
	-- self.Pitch = pitch
	if ( self.Sound ) then
		-- Keep the Doppler shift through the transition.
		pitch = math.Clamp( pitch * ( self.DopplerMultiplier or 1 ), 0, 255 )
		self.Sound:ChangePitch( pitch, transition )
		self.AppliedPitch = pitch
		self.PitchTransitionEnd = RealTime() + transition
	end
end

function Sound:SetDSP( dsp )
	-- self.DSP = dsp
	if ( self.Sound ) then self.Sound:SetDSP( dsp ) end
end

function Sound:SetLevel( level )
	-- self.Level = level
	if ( self.Sound ) then self.Sound:SetSoundLevel( level ) end
end

function Sound:SetMute( mute )
	if ( mute ) then
		-- self.Muted = true
		-- if ( self.Sound ) then self.Sound:ChangeVolume( 0, 0 ) end
			self:SetLevel( 0.0001 )
		return
	end
	self:SetLevel( self.Level )
	-- self.Muted = false
	-- if ( self.Sound ) then self.Sound:ChangeVolume( self.Volume, 0 ) end
end

function Sound:SetPlay( play )
	if ( play ) then
		self.Playing = true
		if ( self.Sound and self.Sound:IsPlaying() ) then return end
		if ( not self.Sound ) then return end
		self.Sound:PlayEx( self.Volume, self.Pitch )
		activeSounds[self] = true
		clearDoppler( self )
		self.AppliedPitch = self.Pitch
		self.Parent:CallOnRemove( self.SoundIdentifier, function()
			self:DeactivateNow()
		end)
		return
	else
		self.Playing = false
		if ( self.Sound ) then
			self.Sound:FadeOut( 0 )
			self.Sound:Stop()
			self.Parent:RemoveCallOnRemove( self.SoundIdentifier )
			activeSounds[self] = nil
			clearDoppler( self )
		end
	end

end

function Sound.OnLoad()
	for key, value in pairs( Sound.States ) do
		Sound.States[key] = PhotonElementSoundState:New( key, value, Sound.States )
	end
end

Sound.OnLoad()
