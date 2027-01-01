if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Author = "Schmal"

COMPONENT.Credits = {
	Code = "Schmal",
	Model = "Mighty, Schmal, et. al",
}

COMPONENT.Title = [[Setina Push Bumper - 2016 Ford Police Utility]]
COMPONENT.Category = "Bumper"
COMPONENT.Model = "models/schmal/fpiu16_setina.mdl"

-- Light meshes: models/schmal/light_optics.mdl (source: .src/modelsrc/light_optics)
-- An element's position is the middle of the light's front. It faces +X at Angle( 0, 0, 0 ).

COMPONENT.Preview = {
	Position = Vector(),
	Angles = Angle( 0, -90, 0 ),
	Zoom = 0.3
}

local impaxxEmissive = PhotonMaterial.New({
	Name = "photon_fedsig_impaxx_lit",
	Shader = "UnlitGeneric",
	Mipmaps = true,
	Parameters = {
		["$basetexture"] = "photon/lights/fs_impaxx_mesh.png",
		["$translucent"] = 0,
		["$nocull"] = 1,
		["$additive"] = 0
	}
}).MaterialName

COMPONENT.Templates = {
	["Mesh"] = {
		Impaxx = {
			Model = "models/schmal/light_optics.mdl",
			MeshName = "schmal/photon/light_optics/fedsig_impaxx",
			DrawMaterial = impaxxEmissive
		}
	}
}

COMPONENT.Elements = {
	[1] = { "Impaxx", Vector( 10.807, 1.389, 17.07 ), Angle( 0, -90, 0 ), Scale = 1.048 },
	[2] = { "Impaxx", Vector( -10.807, 1.389, 17.07 ), Angle( 0, -90, 0 ), Scale = 1.048 },

	[3] = { "Impaxx", Vector( 22.241, -0.196, 9.972 ), Angle( 0, 0, 90 ), Scale = 1.048 },
	[4] = { "Impaxx", Vector( -22.241, -0.196, 9.972 ), Angle( 0, 180, -90 ), Scale = 1.048 },
}

COMPONENT.States = {
	[1] = "R",
	[2] = "B",
	[3] = "W"
}

COMPONENT.StateMap = "[1/3] 1 [2/3] 2 [1/2] 3 [2/1] 4"

COMPONENT.ElementStates = {}

local sequence = Photon2.SequenceBuilder.New

COMPONENT.Segments = {
	Upper = {
		Frames = {
			[1] = "[1] 1",
			[2] = "[1] 2",
			[3] = "[2] 1",
			[4] = "[2] 2",
			[5] = "[W] 1 2",
			[6] = "[1] 1 2",
		},
		Sequences = {
			ALL = { 1 },
			FLASH = sequence()
					:Blink( 1, 4 ):Hold( 2 )
					:Blink( 2, 4 ):Hold( 2 )
					:Blink( 3, 4 ):Hold( 2 )
					:Blink( 4, 4 ):Hold( 2 ),
			ILLUM = { 5 },
			STEADY = { 6 }
			-- FLASH = sequence():Alternate( 1, 2, 8 ):Alternate( 3, 4, 8 )
		}
	},
	Side = {
		Frames = {
			[1] = "[1] 3 [2] 4",
			[2] = "[2] 3 [1] 4",
			[3] = "[1] 3 4",
		},
		Sequences = {
			FLASH = sequence()
			:TripleFlash( 1, 0 ):Hold( 3 ):Add( 0 ):Hold( 5 )
			:TripleFlash( 2, 0 ):Hold( 3 ):Add( 0 ):Hold( 5 ),
			STEADY = { 3 }
		}
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE2"] = { Upper = "FLASH", Side = "FLASH" },
		["MODE3"] = { Upper = "FLASH", Side = "FLASH" },
	},
	["Emergency.SceneForward"] = {
		["ON"] = { Upper = "ILLUM" },
		["FLOOD"] = { Upper = "ILLUM" },
	},
	["Emergency.Marker"] = {
		["ON"] = {
			Upper = "STEADY",
			Side = "STEADY"
		}
	}
}