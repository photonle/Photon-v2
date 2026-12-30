if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "Noble",
	Code = "Noble"
}

COMPONENT.Title = [[Federal Signal MB1]]
COMPONENT.Category = "Matrix"
COMPONENT.Model = "models/noble/fedsig_mb1.mdl"

--[[
	Federal Signal MB1 Message Board

	The messages are text, set by Options on a vehicle's equipment entry:

		Options = {
			Color = "A",								-- "B" (default), "R", "A" or "G"
			Mode1 = { "SHERIFF", "KEEP", "BACK" },		-- several texts flash one after the other
			Mode2 = "SHERIFF EMERGENCY  KEEP BACK",		-- text that is too long scrolls
			Mode3 = { { Text = "ROAD CLOSED", Font = "Standard", Effect = "Flash", On = 0.5 } },
			Marker = "SHERIFF",
			Mirror = true,								-- reversed, to be read in a mirror (not Left, Right and CenterOut)
		}

	Mode1, Mode2, Mode3, Marker, Left, Right and CenterOut are the messages. One in its own table can
	also set Font ("Standard" or "Bold"), Effect ("Steady", "Flash", "Scroll", "Loop", "Wipe" or
	"Slide"), Direction, Speed, On, Off, Align and Mirror: see PhotonMatrixMessage in sh_matrix.lua. Bold fits 8
	letters and Standard 16. "<<" and ">>" are solid arrows. A text in a table can have its own Effect:

		CenterOut = { "KEEP", "CLEAR", { Text = "<< <<  >> >>", Effect = "Slide", Direction = "Out" } },

	A message can also be changed on one vehicle while the game runs, on the client:

		component.Elements[1]:SetMessage( "MARKER", "K9 UNIT" )

	The control head on the same vehicle shows these messages by itself.

	Bodygroup "brackets": 0 none, 1 the standalone mounting brackets.
--]]

COMPONENT.Preview = {
	Position = Vector( 0, 0, -2 ),
	Angles = Angle( 0, -90, 0 ),
	Zoom = 1.4
}

-- Default messages
local MESSAGES = {
	["MODE1"] = { "POLICE", "KEEP", "BACK" },
	["MODE2"] = { Text = "POLICE  EMERGENCY  KEEP BACK", Effect = "Scroll" },
	["MODE3"] = { Text = "POLICE  EMERGENCY  KEEP BACK", Effect = "Scroll" },
	["MARKER"] = "POLICE",
	-- TA: LEFT ARROW, RIGHT ARROW and SPLIT TRAFFIC
	["LEFT"] = { Text = "<< << << <<", Effect = "Slide", Direction = "Left" },
	["RIGHT"] = { Text = ">> >> >> >>", Effect = "Slide", Direction = "Right" },
	["CENOUT"] = {
		"SPLIT", "TRAFFIC",
		{ Text = "<< <<  >> >>", Effect = "Slide", Direction = "Out", On = 1 },
		On = 0.6
	},
	-- NYPD messages
	["NYPD"] = "N Y P D",
	["NYPD_ANIM"] = { Text = "DO YOUR PART - STAY 6 FEET APART", Effect = "Scroll" },
}

COMPONENT.Templates = {
	["Matrix"] = {
		["Board"] = {
			Model = "models/noble/fedsig_mb1_lights.mdl",
			MeshName = "noble/photon/fedsig_mb1/light_led",
			FarMeshName = "noble/photon/fedsig_mb1/light_led_far",
			Columns = 96,
			Rows = 7,
			Color = "B",
			Messages = MESSAGES,
			-- Hooks into the controller component to display the same messages.
			MessageGroup = "fedsig_mb1",
		}
	}
}

-- A state for each message, of the same name
COMPONENT.ElementStates = { ["Matrix"] = {} }
for name in pairs( MESSAGES ) do
	COMPONENT.ElementStates["Matrix"][name] = { Message = name }
end

COMPONENT.Elements = {
	[1] = { "Board" },
}

local function messageOption( state, description )
	return {
		Arguments = { { "text", "string" } },
		Description = description,
		Action = function( self, ... )
			local message = Photon2.Matrix.FromArguments( ... )
			if ( message ~= nil ) then self.Elements[1].Messages[state] = message end
		end
	}
end

COMPONENT.DefineOptions = {
	["Color"] = {
		Arguments = { { "color", "string" } },
		Description = "The LEDs' color: \"B\", \"R\", \"A\" or \"G\".",
		Action = function( self, color ) self.Elements[1].Color = color end
	},
	["Mirror"] = {
		Arguments = { { "mirror", "boolean" } },
		Description = "Reverses the messages, to be read in a mirror. The traffic arrows stay as they are.",
		Action = function( self, mirror )
			if ( mirror == false ) then return end
			self.Elements[1].Mirrored = { ["MODE1"] = true, ["MODE2"] = true, ["MODE3"] = true, ["MARKER"] = true, ["NYPD"] = true, ["NYPD_ANIM"] = true }
		end
	},
	["Mode1"] = messageOption( "MODE1", "The message in stage 1." ),
	["Mode2"] = messageOption( "MODE2", "The message in stage 2." ),
	["Mode3"] = messageOption( "MODE3", "The message in stage 3." ),
	["Marker"] = messageOption( "MARKER", "The message with the marker (cruise) lights." ),
	["Left"] = messageOption( "LEFT", "The message while directing traffic left." ),
	["Right"] = messageOption( "RIGHT", "The message while directing traffic right." ),
	["CenterOut"] = messageOption( "CENOUT", "The message while directing traffic to both sides." ),
}

COMPONENT.Segments = {
	LEDs = {
		Frames = {
			[1] = "1:MODE1",
			[2] = "1:MODE2",
			[3] = "1:MODE3",
			[4] = "1:MARKER",
			[5] = "1:LEFT",
			[6] = "1:RIGHT",
			[7] = "1:CENOUT",
			[8] = "1:NYPD",
			[9] = "1:NYPD_ANIM",
		},
		Sequences = {
			["MODE1"] = { 1 },
			["MODE1:NYPD"] = { 9 },
			["MODE2"] = { 2 },
			["MODE2:NYPD"] = { 9 },
			["MODE3"] = { 3 },
			["MODE3:NYPD"] = { 9 },
			["MARKER"] = { 4 },
			["MARKER:NYPD"] = { 8 },
			["ARROW_LEFT"] = { 5 },
			["ARROW_RIGHT"] = { 6 },
			["SPLIT_TRAFFIC"] = { 7 },
		}
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE1"] = { LEDs = "MODE1" },
		["MODE2"] = { LEDs = "MODE2" },
		["MODE3"] = { LEDs = "MODE3" }
	},
	["Emergency.Directional"] = {
		["LEFT"] = { LEDs = "ARROW_LEFT" },
		["RIGHT"] = { LEDs = "ARROW_RIGHT" },
		["CENOUT"] = { LEDs = "SPLIT_TRAFFIC" },
	},
	["Emergency.Marker"] = {
		["ON"] = { LEDs = "MARKER" }
	},
}
