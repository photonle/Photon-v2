if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "SGM",
	Code = "Schmal"
}

COMPONENT.Title = [[SoundOff Signal nForce (48")]]
COMPONENT.Category = "Lightbar"
COMPONENT.Model = "models/photon/sentry/nforce.mdl"

-- Light meshes: models/schmal/sos_nforce_48_lights.mdl (source: .src/modelsrc/sos_nforce)
-- They are modeled in place on the bar, so elements take no position or angle. An element's
-- MeshSubIndex is its own number.

COMPONENT.Preview = {
	Position = Vector(),
	Angles = Angle( 0, 90, 0 ),
	Zoom = 1
}

COMPONENT.Materials = {
    ["sentry/props/nforce/glass"] = {
        EmissiveRefract = true,
        EmissiveRefractTint = Vector( 1, 1, 1 )
    },
	["sentry/props/nforce/glass_side"] = {
        EmissiveRefract = true,
        EmissiveRefractTint = Vector( 1, 1, 1 )
    },
}

local lightsModel = "models/schmal/sos_nforce_48_lights.mdl"

-- Shared by name between the nForce components.
local moduleEmissive = PhotonMaterial.New({
	Name = "photon_sos_nforce_module_lit",
	Shader = "UnlitGeneric",
	Mipmaps = true,
	Parameters = {
		["$basetexture"] = "photon/lights/sos_nforce_mesh.png",
		["$translucent"] = 0,
		["$nocull"] = 1,
		["$additive"] = 0
	}
}).MaterialName

COMPONENT.Templates = {
	["Mesh"] = {
		Main = {
			Model = lightsModel,
			MeshName = "schmal/photon/sos_nforce/light",
			DrawMaterial = moduleEmissive
		},
		Corner3 = {
			Model = lightsModel,
			MeshName = "schmal/photon/sos_nforce/light",
			DrawMaterial = moduleEmissive
		}
	},
	["Projected"] = {
		Illumination = {
			Material = "photon/flashlight/led_linear.png",
			NearZ = 100,
			FOV = 50,
			Brightness = 1.5
		}
	}
}

COMPONENT.States = {
	[1] = "R",
	[2] = "B",
	[3] = "W",
	[4] = "A"
}

COMPONENT.StateMap = "[1/3/4] 1 3 5 7 9 11 13 15 17 19 21 23 25 [2/3/4] 2 4 6 8 10 12 14 16 18 20 22 24 26"

COMPONENT.Elements = {
	[1] = { "Main", MeshSubIndex = 1 },
	[2] = { "Main", MeshSubIndex = 2 },
	
	[3] = { "Main", MeshSubIndex = 3 },
	[4] = { "Main", MeshSubIndex = 4 },

	[5] = { "Main", MeshSubIndex = 5 },
	[6] = { "Main", MeshSubIndex = 6 },
	
	[7] = { "Corner3", MeshSubIndex = 7 },
	[8] = { "Corner3", MeshSubIndex = 8 },

	[9] = { "Corner3", MeshSubIndex = 9 },
	[10] = { "Corner3", MeshSubIndex = 10 },

	[11] = { "Corner3", MeshSubIndex = 11 },
	[12] = { "Corner3", MeshSubIndex = 12 },

	[13] = { "Corner3", MeshSubIndex = 13 },
	[14] = { "Corner3", MeshSubIndex = 14 },

	[15] = { "Corner3", MeshSubIndex = 15 },
	[16] = { "Corner3", MeshSubIndex = 16 },

	[17] = { "Corner3", MeshSubIndex = 17 },
	[18] = { "Corner3", MeshSubIndex = 18 },

	[19] = { "Main", MeshSubIndex = 19 },
	[20] = { "Main", MeshSubIndex = 20 },

	[21] = { "Main", MeshSubIndex = 21 },
	[22] = { "Main", MeshSubIndex = 22 },

	[23] = { "Main", MeshSubIndex = 23 },
	[24] = { "Main", MeshSubIndex = 24 },

	[25] = { "Corner3", MeshSubIndex = 25 },
	[26] = { "Corner3", MeshSubIndex = 26 },

	[27] = { "Illumination", Vector( 0, 6.6, -0.2 ), Angle( 5, 0, 0 ) },
	[28] = { "Illumination", Vector( 0, 6.6, -0.2 ), Angle( 2, 0, 0 ), FOV = 90, Material = "photon/flashlight/wide.png" },

	[29] = { "Illumination", Vector( -27.65, 0, -0.2 ), Angle( 0, 90, 0 ), FOV = 90 },
	[30] = { "Illumination", Vector( 27.65, 0, -0.2 ), Angle( 5, -90, 0 ), FOV = 90 },
}

local sequence = Photon2.SequenceBuilder.New

COMPONENT.ElementGroups = {

}

COMPONENT.Segments = {
	All = {
		Frames = {
			[1] = "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 [2] 25 26",
			[2] = "[1] 1 5 7 9 11 13 15 17 19 21 23 25 [2] 3",
			[3] = "2 6 8 10 12 14 16 18 20 22 24 [2] 4 26",
			
		},
		Sequences = {
			["STEADY"] = { 3 },
			-- ["MODE6"] = sequence():SingleFlash( 2, 6 ):Do( 8 ):DoubleFlash( 2, 6 ):Do( 4 ):TripleFlash( 2, 6 ):Do( 2 )
		}
	},
	ForwardIllumination = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 1 2 3 4 5 6 7 8 9 10 11 12 28",
			[2] = "[W] 1 2 27",
		},
		Sequences = {
			["FLOOD"] = { 1 },
			["TKDN"] = { 2 }
		}
	},
	LeftAlley = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 7 9 11 25 13 15 17 29"
		},
		Sequences = {
			["ON"] = { 1 }
		}
	},
	RightAlley = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 8 10 12 26 14 16 18 30"
		},
		Sequences = {
			["ON"] = { 1 }
		}
	},
	Traffic = {
		Frames = {
			[1] = "[3] 20",
			[2] = "[3] 22 20",
			[3] = "[3] 24 22 20",
			[4] = "[3] 23 24 22 20",
			[5] = "[3] 21 23 24 22 20",
			[6] = "[3] 19 21 23 24 22 20",
			[7] = "[3] 19 21 23 24 22",
			[8] = "[3] 19 21 23 24",
			[9] = "[3] 19 21 23",
			[10] = "[3] 19 21",
			[11] = "[3] 19",
			[12] = "[3] 23 24",
			[13] = "[3] 21 23 24 22",
			[14] = "[3] 19 21 23 24 22 20",
			[15] = "[3] 19 21 22 20",
			[16] = "[3] 19 20"
 		},
		Sequences = {
			["LEFT"] = sequence():Sequential( 1, 11 ):Add( 0 ):SetTiming( .273 ),
			["RIGHT"] = sequence():Sequential( 11, 1 ):Add( 0 ):SetTiming( .273 ),
			["CENOUT"] = sequence():Sequential( 12, 16 ):Add( 0 ):SetTiming( .273 ),
		}
	},
	-- "Wireless Advanced Communications" patterns
	WAC = {
		Frames = {
			[1] = "[1] 1 5 25 19 23 7 9 11 [3] 21 [2] 3 13 15 17",
			[2] = "[1] 2 6 26 20 24 8 10 12 [3] 22 [2] 4 14 16 18",
			[3] = "[2] 5 25 [3] 19 23 [1] 1 21 3 7 9 11 13 15 17",
			[4] = "[2] 6 26 [3] 20 24 [1] 2 22 4 8 10 12 14 16 18",
			[5] = "6 2 7 9 11 23 18 16 14 [2] 3 [3] 19 22",
			[6] = "5 1 8 10 12 24 17 15 13 [2] 4 [3] 20 21"
		},
		Sequences = {
			["MODE2"] = sequence():SingleFlash( 5, 6 ):Do( 8 ):DoubleFlash( 5, 6 ):Do( 4 ):TripleFlash( 5, 6 ):Do( 2 ),
			["MODE3"] = sequence()
						:SingleFlash( 1, 2 ):Do( 4 ):DoubleFlash( 1, 2 ):Do( 3 ):TripleFlash( 1, 2 ):Do( 2 )
						:SingleFlash( 3, 4 ):Do( 4 ):DoubleFlash( 3, 4 ):Do( 3 ):TripleFlash( 3, 4 ):Do( 2 ),
		}
	},
	WACFront = {
		Frames = {
			[1] = "6 2 3 7 9 11 19 23 18 16 14 [3] 22",
			[2] = "5 1 4 8 10 12 20 24 17 15 13 [3] 21",
			[3] = "19 23 18 16 14 [3] 22",
			[4] = "20 24 17 15 13 [3] 21",
			[5] = "1 2"
		},
		Sequences = {
			["MODE1"] = { 5 },
			["MODE2"] = sequence()
						:SingleFlash( 1, 2 ):Do( 4 ):DoubleFlash( 1, 2 ):Do( 3 ):TripleFlash( 1, 2 ):Do( 2 ),
			["DEV"] = { 4 }
		},
	},
	WACRear = {
		Frames = {
			[1] = "19 23 22 18 16 14",
			[2] = "20 24 21 17 15 13",
			[3] = "18 16 14 [3] 19 23 22",
			[4] = "17 15 13 [3] 20 24 21",
		},
		Sequences = {
			["MODE1"] = sequence()
					:SingleFlash( 1, 2 ):Do( 4 ):DoubleFlash( 1, 2 ):Do( 3 ):TripleFlash( 1, 2 ):Do( 2 )
					:SingleFlash( 3, 4 ):Do( 4 ):DoubleFlash( 3, 4 ):Do( 3 ):TripleFlash( 3, 4 ):Do( 2 ),
		}
	},
	WACBrake = {
		Frames = {
			[1] = "19 20 21 22 23 24"
		},
		Sequences = {
			["BRAKE"] = { 1 }
		}
	}
}

COMPONENT.InputPriorities = {
	["Virtual.Warning+Brake"] = 101,
}

COMPONENT.VirtualOutputs = {
	["Virtual.Warning+Brake"] = {
		{
			Mode = "BRAKE",
			Conditions = {
				["Emergency.Warning"] = { "MODE2", "MODE3" },
				["Vehicle.Brake"] = { "BRAKE" }
			}
		}
	}
}

COMPONENT.Inputs = {
	["Virtual.Warning+Brake"] = {
		["BRAKE"] = {
			WACBrake = "BRAKE"
		}
	},
	["Emergency.Warning"] = {
		["MODE1"] = {
			WACFront = "MODE1",
			WACRear = "MODE1"
		},
		["MODE2"] = {
			WACFront = "MODE2",
			WACRear = "MODE1"
		},
		["MODE3"] = {
			WAC = "MODE3"
		}
	},
	["Emergency.SceneForward"] = {
		["ON"] = { ForwardIllumination = "TKDN" },
		["FLOOD"] = { ForwardIllumination = "FLOOD" }
	},
	["Emergency.SceneLeft"] = {
		["ON"] = { LeftAlley = "ON" },
	},
	["Emergency.SceneRight"] = {
		["ON"] = { RightAlley = "ON" },
	},
	["Emergency.Directional"] = {
        ["LEFT"] = { Traffic = "LEFT" },
        ["RIGHT"] = { Traffic = "RIGHT" },
        ["CENOUT"] = { Traffic = "CENOUT" }
	},
}