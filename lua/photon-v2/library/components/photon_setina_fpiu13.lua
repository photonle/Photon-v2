if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Author = "Schmal"

COMPONENT.Credits = {
	Code = "Schmal",
	Model = "Mighty, Schmal, et. al",
}

COMPONENT.States = {
	[1] = "R",
	[2] = "B"
}

COMPONENT.Title = [[Setina Push Bumper - 2013 Ford Police Utility]]
COMPONENT.Category = "Bumper"
COMPONENT.Model = "models/schmal/fpiu13_setina.mdl"

-- Light meshes: models/schmal/light_optics.mdl (source: .src/modelsrc/light_optics)
-- An element's position is the middle of the light's front. It faces +X at Angle( 0, 0, 0 ).
-- An Ion light is one half of the head, but its position is the middle of the whole one. The other
-- half has 180 degrees of roll.

COMPONENT.BodyGroups = {
	["Side"] = "vertical_ions",
	["Front"] = "horizontal_ions",
	["Wrap"] = "wrap"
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
local ionEmissive = PhotonMaterial.New({
	Name = "photon_whe_ion_lit",
	Shader = "UnlitGeneric",
	Mipmaps = true,
	Parameters = {
		["$basetexture"] = "photon/lights/whe_ion_mesh.png",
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
		},
		Ion = {
			Model = "models/schmal/light_optics.mdl",
			MeshName = "schmal/photon/light_optics/whelen_ion_half",
			DrawMaterial = ionEmissive
		}
	}
}

COMPONENT.Elements = {
	[1] = { "Impaxx", Vector( 10.807, 1.389, 17.07 ), Angle( 0, -90, 0 ), Scale = 1.048 },
	[2] = { "Impaxx", Vector( -10.807, 1.389, 17.07 ), Angle( 0, -90, 0 ), Scale = 1.048 },
	
	[3] = { "Impaxx", Vector( 22.241, -0.196, 9.972 ), Angle( 0, 0, 90 ), Scale = 1.048 },
	[4] = { "Impaxx", Vector( -22.241, -0.196, 9.972 ), Angle( 0, 180, -90 ), Scale = 1.048 },
	
	[5] = { "Ion", Vector( 10.807, 1.458, 17.116 ), Angle( 0, -90, 180 ), Scale = 0.931 },
	[6] = { "Ion", Vector( 10.807, 1.458, 17.116 ), Angle( 0, -90, 0 ), Scale = 0.931 },

	[7] = { "Ion", Vector( -10.807, 1.458, 17.116 ), Angle( 0, -90, 0 ), Scale = 0.931 },
	[8] = { "Ion", Vector( -10.807, 1.458, 17.116 ), Angle( 0, -90, 180 ), Scale = 0.931 },
	
	[9] = { "Ion", Vector( 22.475, -0.235, 9.768 ), Angle( 0, 0, 90 ), Scale = 0.94 },
	[10] = { "Ion", Vector( 22.475, -0.235, 9.768 ), Angle( 0, 0, -90 ), Scale = 0.94 },

	[11] = { "Ion", Vector( -22.475, -0.235, 9.768 ), Angle( 0, 180, 90 ), Scale = 0.94 },
	[12] = { "Ion", Vector( -22.475, -0.235, 9.768 ), Angle( 0, 180, -90 ), Scale = 0.94 },
}

COMPONENT.StateMap = "[1/2] 1 2 3 4 6 7 10 11 [2/1] 5 8 9 12"

COMPONENT.ElementStates = {}

local sequence = Photon2.SequenceBuilder.New

COMPONENT.Segments = {
	IonTest = {
		Frames = {
			[1] = "5 6 7 8 9 10 11 12",
			[2] = "5 8 10 11",
			[3] = "6 7 9 12",
		},
		Sequences = {
			["ON"] = { 2 },
			["ALT"] = sequence():FlashHold( { 2, 3 }, 2, 2 )
		}
	},
	IonUpperLeft = {
		Frames = {
			[1] = "8",
			[2] = "7",
		},
		Sequences = {
			["ALT_OFFSET"] = { 1, 0, 1, 0, 1, 1, 0, 2, 0, 2, 0, 2, 2, 0 },
		}
	},
	IonUpperRight = {
		Frames = {
			[1] = "5",
			[2] = "6",
		},
		Sequences = {
			["ALT_OFFSET"] = { 1, 0, 1, 1, 0, 2, 0, 2, 0, 2, 2, 0, 1, 0 },

		}
	},
	IonLowerLeft = {
		Frames = {
			[1] = "9",
			[2] = "10",
		},
		Sequences = {
			["ALT_OFFSET"] = { 1, 1, 0, 2, 0, 2, 0, 2, 2, 0, 1, 0, 1, 0,  },
		}
	},
	IonLowerRight = {
		Frames = {
			[1] = "12",
			[2] = "11",
		},
		Sequences = {
			["ALT_OFFSET"] = { 0, 2, 0, 2, 2, 0, 1, 0, 1, 0, 1, 1, 0, 2 },
		}
	},
	UpperLeft = {
		Frames = {
			[1] = "1:1",
			[2] = "1:2",
		},
		Sequences = {
			["SPD"] = { 
				1, 1, 0, 1, 1, 0, 2, 2, 0, 2, 2, 0,
				1, 1, 0, 2, 2, 0, 1, 1, 0, 2, 2, 0
			}
		}
	},
	UpperRight = {
		Frames = {
			[1] = "2:1",
			[2] = "2:2",
		},
		Sequences = {
			["SPD"] = { 
				0, 1, 1, 0, 2, 2, 0, 1, 1, 0, 2, 2,
				0, 1, 1, 0, 1, 1, 0, 2, 2, 0, 2, 2,
			}
		}
	},
	Upper = {
		Frames = {
			[1] = "[1] 1 [OFF] 2",
			[2] = "[1] 1 [1] 2",
			[3] = "[OFF] 1 [1] 2",
			[4] = "[2] 1 [1] 2",
			[5] = "[2] 1 [OFF] 2",
			[6] = "[2] 1 [2] 2",
			[7] = "[OFF] 1 [2] 2",
		},
		Sequences = {

		}
	},
	Side = {
		Frames = {
			[1] = "[1] 3 4",
			[2] = "[2] 3 4",
			[3] = "[1] 3 [2] 4",
		},
		Sequences = {
			FLASH = sequence()
			:TripleFlash( 1, 0 )
			:TripleFlash( 2, 0 ),
			STEADY = { 3 }
		}
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE1"] = { 
			-- IonTest = "ALT"
		},
		["MODE2"] = { 
			-- IonTest = "ALT"
			-- UpperLeft = "SPD",
			-- UpperRight = "SPD",
			-- Side = "FLASH",
			IonUpperLeft = "ALT_OFFSET",
			IonUpperRight = "ALT_OFFSET",
			IonLowerLeft = "ALT_OFFSET",
			IonLowerRight = "ALT_OFFSET",
		},
		["MODE3"] = {
			IonUpperLeft = "ALT_OFFSET",
			IonUpperRight = "ALT_OFFSET",
			IonLowerLeft = "ALT_OFFSET",
			IonLowerRight = "ALT_OFFSET",
			-- IonTest = "ALT"
			-- UpperLeft = "SPD",
			-- UpperRight = "SPD",
			-- Side = "FLASH"
		},
	},
	["Emergency.SceneForward"] = {
		["ON"] = { },
		["FLOOD"] = { },
	},
	["Emergency.Marker"] = {
		["ON"] = {

		}
	}
}