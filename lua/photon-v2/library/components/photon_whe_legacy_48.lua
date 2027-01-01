if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()
local sequence = Photon2.SequenceBuilder.New

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "OfficerFive0",
	Code = "Schmal"
}

COMPONENT.Title = [[Whelen Legacy (48")]]
COMPONENT.Category = "Lightbar"
COMPONENT.Model = "models/schmal/whelen_legacy_48.mdl"

--[[
	Lights (source: .src/modelsrc/whelen_legacy)
		The linear modules and the TIR3 takedowns and alleys are meshes from
		models/schmal/whelen_legacy_48_lights.mdl: each module's stretch of the reflector
		trough behind it (each TIR3's three cones), taken from the bar's model, set a
		little inside it and mapped with the texture the light used to draw as a sprite.
		Lit, a mesh is drawn opaque with that texture in the light's color. The meshes are
		modeled in place, so their elements take no position or angle, and they scale with
		the bar. An element finds its mesh by its template's MeshName and its
		MeshSubIndex: front modules count 1 to 18 from the center out on each face and
		round the corner, rear modules go on from 19 round the corner and in to the center
		(MeshSubIndex = id - 18), TIR3s in id order (the lights model's QC lists them).
		The TIR3 meshes belong to the takedown and alley body groups' TIR options (0).
		That model is generated from the bar's; when the bar's lights change, generate it
		again.
--]]

COMPONENT.Preview = {
	Position = Vector( 0, 0, -0.5 ),
	Angles = Angle( 0, 180, 0 ),
	Zoom = 1
}

COMPONENT.States = {
	[1] = "R",
	[2] = "B",
	[3] = "A"
}

local lightsModel = "models/schmal/whelen_legacy_48_lights.mdl"

-- What the light meshes are drawn with: the textures of the 2D lights they replaced,
-- opaque over the reflector they cover, in the light's color. The modules' is the 2D
-- light's detail lifted off black (.src/modelsrc/whelen_legacy/lit_texture.py makes it),
-- so the dark of the sprite does not paint the trough black. The 44", 48" and 54"
-- share these materials by name.
local function emissive( name, texture )
	return PhotonMaterial.New({
		Name = name,
		Shader = "UnlitGeneric",
		Mipmaps = true,
		Parameters = {
			["$basetexture"] = texture,
			["$translucent"] = 0,
			["$nocull"] = 1,
			["$additive"] = 0
		}
	}).MaterialName
end

local moduleEmissive = emissive( "photon_whe_legacy_module_lit", "photon/lights/legacy_module_mesh.png" )
local tirEmissive = emissive( "photon_whe_legacy_tir3_lit", "photon/lights/legacy_tir3_shape.png" )

COMPONENT.Templates = {
	["Mesh"] = {
		-- Front face and front corners: MeshSubIndex = id
		Primary = {
			Model = lightsModel,
			MeshName = "schmal/photon/whelen_legacy/light_front",
			DrawMaterial = moduleEmissive,
			IntensityGainFactor = 3,
			IntensityLossFactor = 3
		},
		-- Rear face and rear corners: MeshSubIndex = id - 18
		PrimaryRear = {
			Model = lightsModel,
			MeshName = "schmal/photon/whelen_legacy/light_rear",
			DrawMaterial = moduleEmissive,
			IntensityGainFactor = 3,
			IntensityLossFactor = 3
		},
		-- Takedowns and alleys
		TIR3 = {
			Model = lightsModel,
			MeshName = "schmal/photon/whelen_legacy/light_tir3",
			DrawMaterial = tirEmissive,
			Brightness = 4
		}
	},
	["Projected"] = {
		Illumination = {
			Material = "photon/flashlight/led_linear.png",
			NearZ = 100,
			FOV = 50,
			Brightness = 3
		}
	}
}


COMPONENT.Elements = {
	[1] = { "Primary", MeshSubIndex = 1 },
	[2] = { "Primary", MeshSubIndex = 2 },

	[3] = { "Primary", MeshSubIndex = 3 },
	[4] = { "Primary", MeshSubIndex = 4 },

	[5] = { "Primary", MeshSubIndex = 5 },
	[6] = { "Primary", MeshSubIndex = 6 },
	
	[7] = { "Primary", MeshSubIndex = 7 },
	[8] = { "Primary", MeshSubIndex = 8 },
	
	[9] = { "Primary", MeshSubIndex = 9 },
	[10] = { "Primary", MeshSubIndex = 10 },

	[11] = { "Primary", MeshSubIndex = 11 },
	[12] = { "Primary", MeshSubIndex = 12 },

	[13] = { "Primary", MeshSubIndex = 13 },
	[14] = { "Primary", MeshSubIndex = 14 },
	
	[15] = { "Primary", MeshSubIndex = 15 },
	[16] = { "Primary", MeshSubIndex = 16 },
	
	[17] = { "Primary", MeshSubIndex = 17 },
	[18] = { "Primary", MeshSubIndex = 18 },

	[19] = { "PrimaryRear", MeshSubIndex = 1 },
	[20] = { "PrimaryRear", MeshSubIndex = 2 },

	[21] = { "PrimaryRear", MeshSubIndex = 3 },
	[22] = { "PrimaryRear", MeshSubIndex = 4 },

	[23] = { "PrimaryRear", MeshSubIndex = 5 },
	[24] = { "PrimaryRear", MeshSubIndex = 6 },

	[25] = { "PrimaryRear", MeshSubIndex = 7 },
	[26] = { "PrimaryRear", MeshSubIndex = 8 },

	[27] = { "PrimaryRear", MeshSubIndex = 9 },
	[28] = { "PrimaryRear", MeshSubIndex = 10 },

	[29] = { "PrimaryRear", MeshSubIndex = 11 },
	[30] = { "PrimaryRear", MeshSubIndex = 12 },

	[31] = { "PrimaryRear", MeshSubIndex = 13 },
	[32] = { "PrimaryRear", MeshSubIndex = 14 },

	[33] = { "PrimaryRear", MeshSubIndex = 15 },
	[34] = { "PrimaryRear", MeshSubIndex = 16 },

	[35] = { "PrimaryRear", MeshSubIndex = 17 },
	[36] = { "PrimaryRear", MeshSubIndex = 18 },

	[37] = { "PrimaryRear", MeshSubIndex = 19 },
	[38] = { "PrimaryRear", MeshSubIndex = 20 },

	[39] = { "TIR3", MeshSubIndex = 1, RequiredBodyGroups = { ["takedown"] = 0 } },
	[40] = { "TIR3", MeshSubIndex = 2, RequiredBodyGroups = { ["takedown"] = 0 } },

	[41] = { "TIR3", MeshSubIndex = 3, RequiredBodyGroups = { ["alley"] = 0 } },
	[42] = { "TIR3", MeshSubIndex = 4, RequiredBodyGroups = { ["alley"] = 0 } },

	[43] = { "Illumination", Vector( 7.5, 0, 0.23 ), Angle( 5, -90, 0 ), },
	[44] = { "Illumination", Vector( 7.5, 0, 0.23 ), Angle( 2, -90, 0 ), FOV = 90, Brightness = 1.5, Material = "photon/flashlight/wide.png" },

	[45] = { "Illumination", Vector( 0, 31, 0.23 ), Angle( 0, 0, 0 ), FOV = 90, Brightness = 1.5},
	[46] = { "Illumination", Vector( 0, -31, 0.23 ), Angle( 5, 180, 0 ), FOV = 90, Brightness = 1.5 },
}


COMPONENT.ElementStates = {
	["Mesh"] = {
		["~TA"] = {
			Inherit = "3",
			IntensityTransitions = true,
			IntensityGainFactor = 5,
			IntensityLossFactor = 5,
		}
	},
	["Bone"] = {
		[1] = {
			Inherit = "B",
			SuppressInheritanceFailure = true
		}
	}
}

COMPONENT.ElementGroups = {
	["@01"] = { 1, 3 },
	["@02"] = { 2, 4 },
	["@03"] = { 5, 7 },
	["@04"] = { 6, 8 },
	["@05"] = { 9, 11 },
	["@06"] = { 10, 12 },
	["@07"] = { 13, 15, 17 },
	["@08"] = { 14, 16, 18 },
	["@09"] = { 19, 21, 23 },
	["@10"] = { 20, 22, 24 },
	["@11"] = { 25, 27 },
	["@12"] = { 26, 28 },
	["@13"] = { 29, 31 },
	["@14"] = { 30, 32 },
	["@15"] = { 33, 35 },
	["@16"] = { 34, 36 },
	["@17"] = { 37 },
	["@18"] = { 38 },
	["Takedown"] = { 39, 40 },
	["Left"] = { 1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31, 33, 35, 37 },
	["Left_Front"] = { 1, 3, 5, 7, 9, 11, 13, 15, 17 },
	["Left_Rear"] = { 19, 21, 23, 25, 27, 29, 31, 33, 35, 37 },
	["Left_Corner"] = { 13, 15, 17, 19, 21, 23 },
	["Left_Alley"] = { 41 },
	["Right"] = { 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30, 32, 34, 36, 38 },
	["Right_Front"] = { 2, 4, 6, 8, 10, 12, 14, 16, 18 },
	["Right_Rear"] = { 20, 22, 24, 26, 28, 30, 32, 34, 36, 38 },
	["Right_Alley"] = { 42 },
	["Right_Corner"] = { 14, 16, 18, 20, 22, 24 },
}

COMPONENT.StateMap = "[1/2/3] 1 3 5 7 9 11 13 15 17 19 21 23 25 27 29 31 33 35 37 [1/2/3] 2 4 6 8 10 12 14 16 18 20 22 24 26 28 30 32 34 36 38 [W] 39 40 41 42"

COMPONENT.Segments = {
	All = {
		Frames = {
			[1] = "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40 41 42",
			[2] = "[1] Left_Front [2] Right_Rear",
			[3] = "[2] Right_Front [1] Left_Rear",
			[4] = "[1] Left_Front Left_Rear [2] Right_Front Right_Rear",

		},
		Sequences = {
			["ON"] = { 1 },
			["ALT"] = sequence():Alternate( 2, 3, 2 ),
			["BLINK"] = sequence():Alternate( 4, 0, 4 ),
			-- ["ALT"] = sequence():Alternate( 4, 5, 12 )
		}
	},
	Cut = {
		Frames = {
			[1] = "[OFF] Left_Front Right_Front",			
		},
		Sequences = {
			["FRONT"] = { 1 },
		}
	},
	Cut_Front = {
		Frames = {
			[1] = "[OFF] Left_Front Right_Front 39 40 43 44"
		},
		Sequences = {
			["ENABLED"] = { 1 }
		}
	},
	Cut_Rear = {
		Frames = {
			[1] = "[OFF] Left_Rear Right_Rear"
		},
		Sequences = {
			["ENABLED"] = { 1 }
		}
	},
	DVI = {
		Off = "~OFF",
		Frames = {
			[1] = "[~1] @01 @03 @05 @07 @09 @11 @13 @15 @17",
			[2] = "[~2] @02 @04 @06 @08 @10 @12 @14 @16 @18",

			[3] = "[~1] @01 @03 @13 @15 @17 [~2] @02 @04 @14 @16 @18",
			[4] = "[~1] @05 @07 @09 @11 [~2] @06 @08 @10 @12",

			[5] = "[~1] @01 @05 @09 @13 @17 [~2] @04 @08 @12 @16",
			[6] = "[~1] @03 @07 @11 @15 [~2] @02 @06 @10 @14 @18",
		},
		Sequences = {
			["ALT"] = sequence():Alternate( 01, 02, 12 ),
			["CEN"] = sequence():Alternate( 03, 04, 12 ),
			["MIX"] = sequence():Alternate( 05, 06, 12 ),
		}
	},
	DVI_Marker = {
		Frames = {
			[0] = "[~1*0.5] Left [~2*0.5] Right",
			[1] = "[~1] @01 @03 @13 @15 @17 [~2] @02 @04 @14 @16 @18",
			[2] = "[~1] @05 @07 @09 @11 [~2] @06 @08 @10 @12",
		},
		Sequences = {
			["CEN"] = sequence():Alternate( 1, 2, 12 ),
		}
	},
	Full = {
		Frames = {
			[1] = "[1] Left_Front [2] Right_Rear",
			[2] = "[2] Right_Front [1] Left_Rear",

			[3] = "[1] @01 @03 @13 @15 @17 [2] @02 @04 @14 @16 @18",
			[4] = "[1] @05 @07 @09 @11 [2] @06 @08 @10 @12",

			[5] = "[1] @01 @05 @09 @13 @17 [2] @04 @08 @12 @16",
			[6] = "[1] @03 @07 @11 @15 [2] @02 @06 @10 @14 @18",

			[7] = "[1] Left [2] Right",

			[8] = "[1] @01 @03 @05 @09 [2] @08 @18 @16 @14 @12",
			[9] = "[2] @02 @04 @06 @10 [1] @11 @13 @15 @17 @07"
		},
		Sequences = {
			["SCAN"] = sequence()
				:FlashHold( { 5, 6 }, 2, 4 ):Do( 2 ):Gap()
				:Alternate( 3, 4, 9 ):Do( 2 ):Gap()
				:FlashHold( 7, 3, 6 ):Gap( 6 ):FlashHold( 7, 3, 6 ):Gap( 6 )
				:Alternate( 1, 2, 9 ):Do( 2 ):Gap(),
			["SCAN_FAST"] = sequence()
				:FlashHold( { 5, 6 }, 2, 2 ):Do( 2 ):Gap()
				:Alternate( 3, 4, 4 ):Do( 2 ):Gap()
				:FlashHold( 7, 3, 4 ):Gap( 3 ):FlashHold( 7, 3, 4 ):Gap( 3 )
				:Alternate( 1, 2, 4 ):Do( 2 ):Gap(),
			["STEADYBURN"] = { 7 },
			["YELP"] = { 7, 7, 7, 0, 0, 7, 7, 7, 0, 0 },
			["WAIL"] = sequence():Add( 1, 1, 0, 2, 2, 0 ):SetVariableTiming( 1/32, 1/12, 0.66 ),
			["ALERT"] = { 7, 7, 0 },
			["PIER"] = { 7, 0 },
			["TIMING"] = sequence():Alternate( 1, 2 ):SetVariableTiming( 1/24, 1/4, 1 ),
			["HORN"] = { 7 },
			["T4"] = sequence():FlashHold( { 1, 2 }, 3, 4 ),
			-- Based on USCP patterns
			["QUAD"] = sequence():QuadFlash( 1, 2 ),
			["QUAD_MODIFIED"] = sequence():QuadFlash( 8, 9 ),
			["TRIP_MODIFIED"] = sequence():TripleFlash( 8, 9 ),
		}
	},
	Takedown = {
		Frames = {
			[1] = "[W] 39",
			[2] = "[W] 40",
			[3] = "[W] 39 40 43",
		},
		Sequences = {
			["OFF"] = { 0 },
			["ON"] = { 3 },
			["ALT"] = sequence():Alternate( 1, 2, 8 ),
			["TRI_FLASH"] = sequence():TripleFlash( 2, 1 ),
		}
	},
	Flood = {
		Frames = {
			[1] = "[W] Left_Front Right_Front 39 40 44"
		},
		Sequences = {
			["FLOOD"] = { 1 },
		}
	},
	Flood_Left = {
		Frames = {
			[1] = "[W] 41 @07 @09 45"
		},
		Sequences = {
			["FULL"] = { 1 },
		}
	},
	Flood_Right = {
		Frames = {
			[1] = "[W] 42 @08 @10 46"
		},
		Sequences = {
			["FULL"] = { 1 },
		}
	},
	Alley_Left = {
		Frames = {
			[1] = "[W] 41",
		},
		Sequences = {
			["OFF"] = { 0 },
			["ON"] = { 1 },
			["ALT"] = sequence():Alternate( 0, 1, 8 )
		}
	},
	Alley_Right = {
		Frames = {
			[1] = "[W] 42",
		},
		Sequences = {
			["OFF"] = { 0 },
			["ON"] = { 1 },
			["ALT"] = sequence():Alternate( 0, 1, 8 )
		}
	},
	Left = {
		Frames = {
			[1] = "[1] Left_Front Left_Rear"
		},
		Sequences = {
			["FLASH"] = sequence():Alternate( 1, 0, 16 )
		}
	},
	Right = {
		Frames = {
			[1] = "[2] Right_Front Right_Rear"
		},
		Sequences = {
			["FLASH"] = sequence():Alternate( 1, 0, 16 )
		}
	},
	White = {
		Off = "PASS",
		-- FrameDuration = 1/24,
		Frames = {
			[1] = "[W] @01 @05 @04 @08 @09",
			[2] = "[W] @02 @06 @03 @07 @10",
			[3] = "[W] @01 @08 @09",
			[4] = "[W] @03 @06",
			[5] = "[W] @04 @05",
			[6] = "[W] @02 @07 @10",
			[7] = "[W] Left_Front @10",
			[8] = "[W] Right_Front @09",
			[9] = "[W] @07 @05 @02 @04 @10",
			[10] = "[W] @05 @03 @04 @06",
			[11] = "[W] @03 @01 @06 @08 @09",
			[12] = "[W] Left_Front @10 Right_Front @09",
			[13] = "[W] @09 @07 @05 @02 @04",
			[14] = "[W] @01 @03 @05 @07 @09 @02 @04 @06 @08 @10",
			[15] = "[W] @03 @01 @06 @08 @10",
			[16] = "[W] @07 @09 @08 @10 @01 @02",
			[17] = "[W] @07 @05 @06 @08",
			[18] = "[W] @05 @03 @04 @06",
			[19] = "[W] @03 @01 @02 @04",
		},
		Sequences = {
			["FLASH"] = sequence()
							:Add( 9, 9, 0, 10, 10, 0, 11, 11, 0, 10, 10, 0 ):Do( 4 )
							:FlashHold( { 1, 2 }, 3, 4 ):Do( 2 )
							:Add( 9, 9, 0, 10, 10, 0, 11, 11, 0, 10, 10, 0 ):Do( 4 )
							:Alternate( 7, 8, 10 ):Do( 2 ),
			["YELP"] = sequence():Add( 1, 1, 1, 0, 0, 2, 2, 2, 0, 0 ),
			["WAIL"] = sequence():Add( 8, 8, 0, 7, 7, 0 ):SetVariableTiming( 1/32, 1/12, 0.66 ),
			["PIER"] = sequence():Add( 16, 17, 18, 19 ),
			-- ["PIER"] = sequence():Add( 13, 0, 13, 0, 14, 0, 15, 0, 15, 0, 14, 0 ),
			["ALERT"] = sequence():Add( 0, 12 ),
			["T4"] = sequence():FlashHold( { 8, 7 }, 3, 4 ),
			["HORN"] = { 12 }
		}
	},
	Traffic_DVI = {
		Off = "~OFF",
		Frames = {
			-- [0] = "[~R] @11 @13 @15 @17 [~B] @18 @16 @14 @12",
			[1] = "[~TA] @12",
			[2] = "[~TA] @12 @14",
			[3] = "[~TA] @12 @14 @16",
			[4] = "[~TA] @12 @14 @16 @18 @17",
			[5] = "[~TA] @12 @14 @16 @18 @17 @15",
			[6] = "[~TA] @12 @14 @16 @18 @17 @15 @13",
			[7] = "[~TA] @12 @14 @16 @18 @17 @13 @15 @11",
			[8] = "[~TA] @14 @16 @18 @17 @13 @15 @11",
			[9] = "[~TA] @16 @18 @17 @13 @15 @11",
			[10] = "[~TA] @18 @17 @15 @13 @11",
			[11] = "[~TA] @15 @13 @11",
			[12] = "[~TA] @13 @11",
			[13] = "[~TA] @11",
			[14] = "[~TA] @17 @18",
			[15] = "[~TA] @15 @17 @18 @16",
			[16] = "[~TA] @13 @15 @17 @18 @16 @14",
			[17] = "[~TA] @11 @13 @15 @17 @18 @16 @14 @12",
			[18] = "[~TA] @11 @13 @15 @16 @14 @12",
			[19] = "[~TA] @11 @13 @14 @12",
			[20] = "[~TA] @11 @12",
		},
		Sequences = {
			["LEFT"] = sequence():Sequential( 1, 13 ):Add( 0, 13, 0, 13, 0 ):StretchAll( 4 ),
			["RIGHT"] = sequence():Sequential( 13, 1 ):Add( 0, 1, 0, 1, 0 ):StretchAll( 4 ),
			["CENOUT"] = sequence():Sequential( 14, 20 ):Add( 0, 20, 0, 20, 0 ):StretchAll( 6 )
		}
	},
	Traffic = {
		Frames = {
			-- [0] = "[~R] @11 @13 @15 @17 [~B] @18 @16 @14 @12",
			[1] = "[3] @12",
			[2] = "[3] @12 @14",
			[3] = "[3] @12 @14 @16",
			[4] = "[3] @12 @14 @16 @18 @17",
			[5] = "[3] @12 @14 @16 @18 @17 @15",
			[6] = "[3] @12 @14 @16 @18 @17 @15 @13",
			[7] = "[3] @12 @14 @16 @18 @17 @13 @15 @11",
			[8] = "[3] @14 @16 @18 @17 @13 @15 @11",
			[9] = "[3] @16 @18 @17 @13 @15 @11",
			[10] = "[3] @18 @17 @15 @13 @11",
			[11] = "[3] @15 @13 @11",
			[12] = "[3] @13 @11",
			[13] = "[3] @11",
			[14] = "[3] @17 @18",
			[15] = "[3] @15 @17 @18 @16",
			[16] = "[3] @13 @15 @17 @18 @16 @14",
			[17] = "[3] @11 @13 @15 @17 @18 @16 @14 @12",
			[18] = "[3] @11 @13 @15 @16 @14 @12",
			[19] = "[3] @11 @13 @14 @12",
			[20] = "[3] @11 @12",
		},
		Sequences = {
			["LEFT"] = sequence():Sequential( 1, 13 ):Add( 0, 13, 0, 13, 0 ):StretchAll( 3 ),
			["RIGHT"] = sequence():Sequential( 13, 1 ):Add( 0, 1, 0, 1, 0 ):StretchAll( 3 ),
			["CENOUT"] = sequence():Sequential( 14, 20 ):Add( 0, 20, 0, 20, 0 ):StretchAll( 4 )
		}
	},
	Brake = {
		Frames = {
			[1] = "[1] @11 @13 @15 @17 [2] @18 @16 @14 @12"
		},
		Sequences = {
			BRAKE = sequence():Add( 1, 0, 1, 0, 1 ):SetRepeating( false )
		}
	},
	Test = {
		Frames = {
			[1] = "[~(1,1)B*0.5] @01 @02 @03 @04",
			[2] = "[~(1,1)B*0.9] @01 @02 @03 @04",
			[3] = "[B] @01 @02 @03 @04 @05 @06 @07 @08 @09",
			[4] = "[G] @01 @02 @03 @04 @05 @06 @07 @08 @09",
		},
		Sequences = {
			["TEST"] = sequence():Alternate( 1, 2 ):SetTiming( 1 ),
			["PHASE"] = sequence():Alternate( 3, 4, 16 ),
			["PHASE:A"] = sequence():Alternate( 3, 4, 16 ),
		}
	},
	Marker = {
		Frames = {
			[1] = "[1*0.6] @07 @09 [2*0.6] @08 @10",
			[2] = "[1*0.6] @01 @03 @05 @07 @09 @11 @13 @15 @17 [2*0.6] @02 @04 @06 @08 @10 @12 @14 @16 @18",
		},
		Sequences = {
			["CORNER"] = { 1 },
			["FULL"] = { 2 }
		}
	}
}


COMPONENT.Patterns = {
	["DVI/ALT"] = { { "DVI", "ALT" } },
	["DVI/CEN"] = { { "DVI", "CEN" } },
	["DVI/MIX"] = { { "DVI", "MIX" } },
	["DVI/REAR_ALT"] = { 
		{ "DVI", "ALT" },
		{ "Cut", "FRONT" }
	},
	["DVI/REAR_MIX"] = { 
		{ "DVI", "MIX" },
		{ "Cut", "FRONT" }
	},
	["SCAN"] = { { "Full", "SCAN" } },
	["PHASETEST"] = {
		{ "Left", "FLASH:180" },
		{ "Right", "FLASH" },
	},
	["CLEAR"] = {
		{ "Full", "SCAN_FAST" },
		{ "White", "FLASH" },
		{ "Takedown", "ALT" },
		{ "Alley_Left", "ALT" },
		{ "Alley_Right", "ALT" }
	},
	["WAIL"] = {
		{ "Full", "WAIL" },
		{ "White", "WAIL" }
	},
	["YELP"] = {
		{ "Full", "YELP" },
		{ "White", "YELP" }
	},
	["PIER"] = {
		{ "Full", "PIER" },
		{ "White", "PIER" }
	},
	["ALERT"] = {
		{ "Full", "ALERT" },
		{ "White", "ALERT" },
	},
	["T4"] = {
		{ "Full", "T4" },
		{ "White", "T4" }
	}
}

COMPONENT.InputPriorities = {
	["Virtual.WarningSiren"] = 63,
	["Virtual.Brake"] = 101,
	["Virtual.ParkedWarning"] = 64,
	["Virtual.NightParkedWarning"] = 65,
}

COMPONENT.VirtualOutputs = {
	["Virtual.WarningSiren"] = {
		{
			Mode = "AIR",
			Conditions = {
				["Emergency.Warning"] = { "MODE3" },
				["Emergency.SirenOverride"] = { "AIR", "MAN" }
			}
		},
		{
			Mode = "T1",
			Conditions = {
				["Emergency.Warning"] = { "MODE3" },
				["Emergency.Siren"] = { "T1" }
			}
		},
		{
			Mode = "T2",
			Conditions = {
				["Emergency.Warning"] = { "MODE3" },
				["Emergency.Siren"] = { "T2" }
			}
		},
		{
			Mode = "T3",
			Conditions = {
				["Emergency.Warning"] = { "MODE3" },
				["Emergency.Siren"] = { "T3" }
			}
		},
		{
			Mode = "T4",
			Conditions = {
				["Emergency.Warning"] = { "MODE3" },
				["Emergency.Siren"] = { "T4" }
			}
		},
	},
	["Virtual.Brake"] = {
		{
			Mode = "BRAKE",
			Conditions = {
				["Vehicle.Brake"] = { "BRAKE" },
				["Emergency.Warning"] = { "MODE1", "MODE2", "MODE3" }
			}
		}
	},
	["Virtual.ParkedWarning"] = {
		{
			Mode = "MODE3",
			Conditions = {
				["Vehicle.Transmission"] = { "PARK" },
				["Emergency.Warning"] = { "MODE3" }
			}
		}
	},
	["Virtual.NightParkedWarning"] = {
		{
			Mode = "MODE3",
			Conditions = {
				["Vehicle.Transmission"] = { "PARK" },
				["Emergency.Warning"] = { "MODE3" },
				["Vehicle.Ambient"] = { "DARK" }
			}
		}
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		-- ["MODE1"] = { ["DVI_Marker"] = "CEN" },
		["MODE1"] = "DVI/REAR_ALT",
		["MODE2"] = "SCAN",
		["MODE3"] = "CLEAR",
	},
	["Virtual.WarningSiren"] = {
		["T1"] = "WAIL",
		["T2"] = "YELP",
		["T3"] = "PIER",
		["T4"] = "T4",
		["AIR"] = "ALERT",
	},
	["Emergency.SirenOverride"] = {
		["AIR"] = { White = "HORN" },
		["MAN"] = { Full = "STEADYBURN" }
	},
	["Emergency.SceneForward"] = {
		["ON"] = { Takedown = "ON" },
		["FLOOD"] = { Flood = "FLOOD" }
	},
	["Emergency.SceneLeft"] = {
		["ON"] = { Flood_Left = "FULL" }
	},
	["Emergency.SceneRight"] = {
		["ON"] = { Flood_Right = "FULL" }
	},
	["Emergency.Directional"] = {
		["LEFT"] = { Traffic = "LEFT" },
		["RIGHT"] = { Traffic = "RIGHT" },
		["CENOUT"] = { Traffic = "CENOUT" }
	},
	["Emergency.Marker"] = {
		["ON"] = { Marker = "CORNER" }
	},
	["Virtual.Brake"] = {
		["BRAKE"] = { Brake = "BRAKE" }
	},
	["Emergency.Cut"] = {
		["FRONT"] = { Cut_Front = "ENABLED" },
		["REAR"] = { Cut_Rear = "ENABLED" }
	},
	["Virtual.ParkedWarning"] = {
		["MODE3"] = { 
			DVI_Marker = "CEN",
			Takedown = "OFF",
			Alley_Left = "OFF",
			Alley_Right = "OFF"
		},
	},
	["Virtual.NightParkedWarning"] = {
		["MODE3"] = { 
			DVI_Marker = "CEN",
			Takedown = "OFF",
			Alley_Left = "OFF",
			Alley_Right = "OFF"
		},
	}
}