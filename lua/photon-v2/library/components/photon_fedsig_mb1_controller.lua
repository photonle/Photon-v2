if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "Noble",
	Code = "Noble"
}

COMPONENT.Title = [[Federal Signal MB1 Controller]]
COMPONENT.Category = "Controller"
COMPONENT.Model = "models/noble/fedsig_mb1_controller.mdl"

--[[
	Federal Signal MB1 Message Board Controller

	Its LCD shows the text of the message on the vehicle's MB1 board.
	To show something else, it has options of its own: Mode1, Mode2, Mode3, Marker, Left, Right and
	CenterOut.

		ie: { Component = "photon_fedsig_mb1_controller", Options = { Mode2 = "MOVE OVER" }, ... },

--]]

local MODEL = "models/noble/fedsig_mb1_controller_lights.mdl"
local MATERIALS = "noble/photon/fedsig_mb1_controller/"

-- The status LED is lit as the CenCom Sapphire's LEDs are, with the same texture.
local LED_LIT = PhotonMaterial.New({
	Name = "photon_fedsig_mb1_controller_led",
	Shader = "UnlitGeneric",
	Mipmaps = true,
	Parameters = {
		["$basetexture"] = "photon/lights/whe_sapphire_mesh_g.png",
		["$translucent"] = 0,
		["$nocull"] = 1,
		["$additive"] = 0
	}
}).MaterialName

COMPONENT.Preview = {
	Position = Vector(),
	Angles = Angle( 0, -90, 45 ),
	Zoom = 4
}

-- What the LCD shows, and each message's number in Federal Signal's own list where it has one
local states = {
	["MODE1"] = 3, ["MODE2"] = 1, ["MODE3"] = 1, ["MARKER"] = 61,
	["LEFT"] = 5, ["RIGHT"] = 6, ["CENOUT"] = 11, ["NYPD"] = 62, ["NYPD_ANIM"] = 63
}

-- Without a board, and for messages that are only arrows
local MESSAGES = {
	["MODE1"] = "POLICE KEEP BACK",
	["MODE2"] = "POLICE EMERGENCY",
	["MODE3"] = "POLICE EMERGENCY",
	["MARKER"] = "POLICE",
	["LEFT"] = "LEFT ARROW",
	["RIGHT"] = "RIGHT ARROW",
	["CENOUT"] = "SPLIT TRAFFIC",
	["NYPD"] = "N Y P D",
	["NYPD_ANIM"] = "DO YOUR PART",
}

COMPONENT.Templates = {
	["Mesh"] = {
		["Keys"] = {
			Model = MODEL,
			MeshName = MATERIALS .. "light_key",
			DrawMaterial = MATERIALS .. "keys_lit",
			BloomMaterial = MATERIALS .. "keys_lit",
			BloomKnockout = true,
			Brightness = 0.05,
			States = {
				["R"] = { Inherit = "R", DrawColor = PhotonColor( 210, 210, 210 ), BloomColor = PhotonColor( 255, 255, 255 ) },
			}
		},
		["Status"] = {
			Model = MODEL,
			MeshName = MATERIALS .. "light_led",
			DrawMaterial = LED_LIT,
			Brightness = 0.3,
			States = {
				["G"] = { Inherit = "G", DrawColor = PhotonColor( 255, 255, 255 ), BloomColor = PhotonColor( 66, 164, 52 ) },
			}
		}
	},
	["Matrix"] = {
		["LCD"] = {
			Model = MODEL,
			MeshName = MATERIALS .. "light_lcd",
			Display = "LCD",
			Columns = 124,
			Rows = 20,
			Margin = 2,
			TextColor = { r = 14, g = 24, b = 74 },
			BackColor = { r = 96, g = 118, b = 150 },
			Uppercase = false,
			Color = "W",
			BloomKnockout = false,
			Brightness = 0.02,
			MessageGroup = "fedsig_mb1",
			DefaultMessages = MESSAGES,
		}
	}
}

COMPONENT.ElementStates = { ["Matrix"] = {} }
for name, number in pairs( states ) do
	-- White, as the LCD's own colors are in what it draws
	COMPONENT.ElementStates["Matrix"][name] = { Message = name, Number = number, DrawColor = PhotonColor( 255, 255, 255 ), BloomColor = PhotonColor( 60, 60, 60 ) }
end

COMPONENT.Elements = {
	[1] = { "Keys" },
	[2] = { "Status" },
	[3] = { "LCD" },
}

local function messageOption( state )
	return {
		Arguments = { { "text", "string" } },
		Description = "Shown on the LCD instead of the board's message.",
		Action = function( self, ... )
			local message = Photon2.Matrix.FromArguments( ... )
			if ( message ~= nil ) then self.Elements[3].Messages[state] = message end
		end
	}
end

COMPONENT.DefineOptions = {
	["Mode1"] = messageOption( "MODE1" ),
	["Mode2"] = messageOption( "MODE2" ),
	["Mode3"] = messageOption( "MODE3" ),
	["Marker"] = messageOption( "MARKER" ),
	["Left"] = messageOption( "LEFT" ),
	["Right"] = messageOption( "RIGHT" ),
	["CenterOut"] = messageOption( "CENOUT" ),
}

local frames, sequences = {}, {}
for index, name in ipairs( { "MODE1", "MODE2", "MODE3", "MARKER", "LEFT", "RIGHT", "CENOUT", "NYPD", "NYPD_ANIM" } ) do
	frames[index] = "1:R 2:G 3:" .. name
	sequences[name] = { index }
end
-- Before it showed the message, it only had this.
sequences["ON"] = { 1 }
for _, name in ipairs( { "MODE1", "MODE2", "MODE3" } ) do sequences[name .. ":NYPD"] = { 9 } end
sequences["MARKER:NYPD"] = { 8 }

COMPONENT.Segments = {
	Lights = {
		Frames = frames,
		Sequences = sequences
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE1"] = { Lights = "MODE1" },
		["MODE2"] = { Lights = "MODE2" },
		["MODE3"] = { Lights = "MODE3" }
	},
	["Emergency.Directional"] = {
		["LEFT"] = { Lights = "LEFT" },
		["RIGHT"] = { Lights = "RIGHT" },
		["CENOUT"] = { Lights = "CENOUT" },
	},
	["Emergency.Marker"] = {
		["ON"] = { Lights = "MARKER" }
	},
}
