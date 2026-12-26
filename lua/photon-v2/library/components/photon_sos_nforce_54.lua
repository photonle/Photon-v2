if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "SGM",
	Code = "Schmal"
}

COMPONENT.Title = [[SoundOff Signal nForce (54")]]
COMPONENT.Category = "Lightbar"
COMPONENT.Model = "models/sentry/props/nforce_suv.mdl"

-- Light meshes: models/schmal/sos_nforce_54_lights.mdl (source: .src/modelsrc/sos_nforce)
-- They are modeled in place on the bar, so elements take no position or angle. An element's
-- MeshSubIndex is its own number.

COMPONENT.States = {
	[1] = "R",
	[2] = "B",
	[3] = "W",
	[4] = "A"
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

COMPONENT.Preview = {
	Position = Vector(),
	Angles = Angle( 0, 90, 0 ),
	Zoom = 1
}

local domeParameters = { 
	Shader = "VertexLitGeneric",
	["$basetexture"] 			= "sentry/props/nforce/top",
	["$bumpmap"] 				= "sentry/props/nforce/top_nm",
	["$phong"] 					= 1,
	["$phongexponent"] 			= 7,
	["$phongboost"] 			= 1,
	["$phongfresnelranges"] 	= Vector( 0.05, 0.3, 1 ),
	["$rimlight"]        		= 1,
	["$rimlightexponent"]   	= 17,
	["$rimlightboost"]   		= 1.2,
	["$blendtintbybasealpha"] 	= 1,
	["$color2"] 				= Vector( 0.14, 0.14, 0.14 )
}

local Domes = {
	Black = PhotonMaterial.GenerateWithTemplate( "ph2_sos_nforce_dome_blk", domeParameters, { ["$color2"] = Vector( 0.15, 0.15, 0.15 )} ).Name,
	Blue = PhotonMaterial.GenerateWithTemplate( "ph2_sos_nforce_dome_blu", domeParameters, { ["$color2"] = Vector( 0.18, 0.27, 0.64 )} ).Name,
	Amber = PhotonMaterial.GenerateWithTemplate( "ph2_sos_nforce_dome_amb", domeParameters, { ["$color2"] = Vector( 0.84, 0.49, 0.05 )} ).Name,
	Red = PhotonMaterial.GenerateWithTemplate( "ph2_sos_nforce_dome_red", domeParameters, { ["$color2"] = Vector( 0.64, 0.15, 0.0 )} ).Name,
	White = PhotonMaterial.GenerateWithTemplate( "ph2_sos_nforce_dome_whi", domeParameters, { ["$color2"] = Vector( 0.74, 0.74, 0.74 )} ).Name
}

COMPONENT.SubMaterials = {
	-- [1] = "photon/common/blank",
	-- [2] = "photon/common/blank",
	-- [6] = "photon/common/blank",
	[3] = Domes.Black,
	[4] = Domes.Black,
	[8] = Domes.Black,
	[10] = "photon/common/matte_dark",
}

COMPONENT.ElementStates = {
	["Mesh"] = {
		["B0.5"] = {
			Inherit = "B",
			Intensity = 0.75
		}
	}
}

local lightsModel = "models/schmal/sos_nforce_54_lights.mdl"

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

-- COMPONENT.StateMap = "[B] 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26"

COMPONENT.StateMap = "[1/2/3] 1 2 4 6 8 10 12 14 16 18 [1/2/4] 20 22 24 26 [2/1/3] 3 5 7 9 11 13 15 17 19 [2/1/4] 21 23 25"

COMPONENT.Elements = {
	[1] = { "Main", MeshSubIndex = 1 },
	[2] = { "Main", MeshSubIndex = 2 },
	[3] = { "Main", MeshSubIndex = 3 },

	[4] = { "Main", MeshSubIndex = 4 },
	[5] = { "Main", MeshSubIndex = 5 },

	[6] = { "Main", MeshSubIndex = 6 },
	[7] = { "Main", MeshSubIndex = 7 },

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
	[19] = { "Corner3", MeshSubIndex = 19 },

	[20] = { "Main", MeshSubIndex = 20 },
	[21] = { "Main", MeshSubIndex = 21 },

	[22] = { "Main", MeshSubIndex = 22 },
	[23] = { "Main", MeshSubIndex = 23 },

	[24] = { "Main", MeshSubIndex = 24 },
	[25] = { "Main", MeshSubIndex = 25 },

	[26] = { "Main", MeshSubIndex = 26 },

	[27] = { "Corner3", MeshSubIndex = 27 },
	[28] = { "Corner3", MeshSubIndex = 28 },

	[29] = { "Illumination", Vector( -7.7, 6.6, -0.2 ), Angle( 5, 0, 0 ) },
	[30] = { "Illumination", Vector( 7.7, 6.6, -0.2 ), Angle( 5, 0, 0 ) },
	[31] = { "Illumination", Vector( 0, 6.6, -0.2 ), Angle( 2, 0, 0 ), FOV = 90, Material = "photon/flashlight/wide.png" },

	[32] = { "Illumination", Vector( -31.8, 0, -0.2 ), Angle( 0, 90, 0 ), FOV = 90 },
	[33] = { "Illumination", Vector( 31.8, 0, -0.2 ), Angle( 5, -90, 0 ), FOV = 90 },
}

local sequence = Photon2.SequenceBuilder.New

COMPONENT.Segments = {
	All = {
		Frames = {
			[1] = "2 3 6 7",
			[2] = "1 4 5",
			[3] = "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26",
			[4]  = "3 5 7 9 11 13 15 17 19 21 23 25 [2] 1 26",
			[5]  = "2 4 6 8 10 12 14 16 18 20 22 24 1 26",
			[6]  = "[2] 3 5 7 9 11 13 15 17 19 21 23 25 [1] 1 26",
			[7]  = "[2] 2 4 6 8 10 12 14 16 18 20 22 24 1 26",
		},
		Sequences = {
			["STEADY"] = { 3 },
			["FLASH"] = sequence():Flash( 4, 5, 4 ),
			["FLASH_2"] = sequence():Flash(1, 2, 3):Do(3):Add( 1, 1, 3, 2, 2, 3 ):Do(5),
			["FLASH_3"] = sequence():Flash( 4, 5, 3 ):Flash( 6, 7, 3 ),
			["ALT"] = sequence():Alternate( 4, 5, 5 ),
			["PHOTO"] = { 3 },
			["TEASER"] = { }
		}
	},
	ForwardIllumination = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 1 2 3 4 5 6 7 8 9 10 11 12 13 31",
			[2] = "[W] 2 3 29 30"
		},
		Sequences = {
			["FLOOD"] = { 1 },
			["TKDN"] = { 2 }
		}
	},
	LeftAlley = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 8 10 12 28 14 16 18 32"
		},
		Sequences = {
			["ON"] = { 1 }
		}
	},
	RightAlley = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 9 11 13 27 15 17 19 33"
		},
		Sequences = {
			["ON"] = { 1 }
		}
	},
	Traffic = {
		Frames = {
			[1] = "[3] 21",
			[2] = "[3] 23 21",
			[3] = "[3] 25 23 21",
			[4] = "[3] 26 25 23 21",
			[5] = "[3] 24 26 25 23 21",
			[6] = "[3] 22 24 26 25 23 21",
			[7] = "[3] 20 22 24 26 25 23 21",
			[8] = "[3] 20 22 24 26 25 23",
			[9] = "[3] 20 22 24 26 25",
			[10] = "[3] 20 22 24 26",
			[11] = "[3] 20 22 24",
			[12] = "[3] 20 22",
			[13] = "[3] 20",
			[14] = "[3] 26",
			[15] = "[3] 24 26 25",
			[16] = "[3] 22 24 26 25 23",
			[17] = "[3] 20 22 24 26 25 23 21",
			[18] = "[3] 20 22 24 25 23 21",
			[19] = "[3] 20 22 23 21",
			[20] = "[3] 20 21",
		},
		Sequences = {
			["LEFT"] = sequence():Sequential( 1, 13 ):Add( 0 ):SetTiming( .273 ),
			["RIGHT"] = sequence():Sequential( 13, 1 ):Add( 0 ):SetTiming( .273 ),
			["CENOUT"] = sequence():Sequential( 14, 20 ):Add( 0 ):SetTiming( .273 ),
		}
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE1"] = {
			All = "ALT"
		},
		["MODE2"] = {
			All = "ALT"
		},
		["MODE3"] = {
			All = "ALT"
		}
	},
	["Emergency.Marker"] = {
		["CRUISE"] = {
			All = "STEADY"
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