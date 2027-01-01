if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()
local sequence = Photon2.SequenceBuilder.New

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "Tyler Designs, Roegen, Schmal; ALPR: Paolo, SGM",
	Code = "Schmal"
}

COMPONENT.Title = [[Whelen Liberty (48")]]
COMPONENT.Category = "Lightbar"
COMPONENT.Model = "models/schmal/whelen_liberty_48.mdl"

--[[
	Model body groups (source: .src/modelsrc/whelen_liberty_48)
		front_inner		0 linear, 1 takedown, 2 double takedown, 3 full takedown, 4 blank,
						5 center (one module centered on the bar, a takedown pod each side)
		front_middle,
		front_outer		0 linear, 1 takedown, 2 double takedown, 3 full takedown, 4 blank
		rear_inner		0 linear, 1 blank, 2 center (as front_inner 5)
		rear_middle,
		rear_outer		0 linear, 1 blank
		feet, straps	0 shown, 1 hidden
		front_frame,
		rear_frame		0 two 24" sections joined at the center,
						1 three 16" sections joined either side of the inner modules
		alpr			0 none, 1 license plate reader cameras: a plate under each foot
						bends up past the bar's faces and carries a camera at each end
						(front ones aimed forward and out, rear ones out to the side).
						They follow the foot_l / foot_r bones.

	The center options were made for Bellingham, WA's bars; pair them with the
	three-section frame on the same face. State slots 5 and 6 color the front and
	rear center modules. The ALT_MASS pattern does not drive the center modules.

	Lights (source: .src/modelsrc/whelen_liberty_48_lights)
		Every light but the projected takedown illumination is a mesh from
		models/schmal/whelen_liberty_48_lights.mdl: the reflector (or LED cups) behind
		it, taken from the bar's model, lifted a little off it and mapped with the
		detail texture the light used to draw as a sprite. Lit, a mesh is drawn opaque
		with that texture in the light's color, like the Vision SLR's pods. The meshes
		are modeled in place, so their elements take no position or angle, and they
		scale with the bar. An element finds its mesh by its template's MeshName and its MeshSubIndex:
		its place among the lights of that template (the lights model's QC lists
		them). That model is generated from the bar's; when the bar's lights change,
		generate it again.
--]]

COMPONENT.States = {
	[1] = "R",
	[2] = "B",
	[3] = "R",
	[4] = "B",
	[5] = "W",
	[6] = "A"
}

local lightsModel = "models/schmal/whelen_liberty_48_lights.mdl"

-- What the light meshes are drawn with: the textures of the 2D lights they replaced,
-- opaque over the reflector they cover, in the light's color. Added over it instead,
-- the detail washed out against the chrome.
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

local moduleEmissive = emissive( "photon_whe_liberty_48_module_lit", "photon/lights/whe_lib_detail.png" )
local cornerEmissive = emissive( "photon_whe_liberty_48_corner_lit", "photon/lights/whe_lib_corner_detail.png" )
-- Each LED of a takedown, alley or pod maps onto one disc of this texture.
local ledEmissive = emissive( "photon_whe_liberty_48_led_lit", "photon/lights/whe_lib_tkdn_shape.png" )

COMPONENT.Templates = {
	["Mesh"] = {
		["Main"] = {
			Model = lightsModel,
			MeshName = "schmal/photon/whelen_liberty/light_main",
			DrawMaterial = moduleEmissive
		},
		["Corner"] = {
			Model = lightsModel,
			MeshName = "schmal/photon/whelen_liberty/light_corner",
			DrawMaterial = cornerEmissive
		},
		-- Alleys, single takedowns and the center sections' pods
		["Takedown"] = {
			Model = lightsModel,
			MeshName = "schmal/photon/whelen_liberty/light_takedown",
			DrawMaterial = ledEmissive,
			Brightness = 8
		},
		["TakedownDouble"] = {
			Model = lightsModel,
			MeshName = "schmal/photon/whelen_liberty/light_takedown_double",
			DrawMaterial = ledEmissive,
			Brightness = 4
		},
		["TakedownFull"] = {
			Model = lightsModel,
			MeshName = "schmal/photon/whelen_liberty/light_takedown_full",
			DrawMaterial = ledEmissive,
			Brightness = 3
		}
	},
	["Projected"] = {
		TakedownIllumination = {
			Material = "photon/flashlight/led_linear.png",
			Brightness = 2
		},
		-- Inner takedown only uses one projected texture
		InnerTakedown = {
			Material = "photon/flashlight/led_linear.png",
			Brightness = 4
		},
	}
}

COMPONENT.StateMap = "[1] 1 3 5 7 [3] 9 11 13 15 [2] 2 4 6 8 10 [4] 12 14 16 [5] 44 [6] 47"

COMPONENT.Elements = {
	[1] = { "Main", MeshSubIndex = 1, RequiredBodyGroups = { ["front_inner"] = 0 } },
	[2] = { "Main", MeshSubIndex = 2, RequiredBodyGroups = { ["front_inner"] = 0 } },

	[3] = { "Main", MeshSubIndex = 3, RequiredBodyGroups = { ["front_middle"] = 0 } },
	[4] = { "Main", MeshSubIndex = 4, RequiredBodyGroups = { ["front_middle"] = 0 } },

	[5] = { "Main", MeshSubIndex = 5, RequiredBodyGroups = { ["front_outer"] = 0 } },
	[6] = { "Main", MeshSubIndex = 6, RequiredBodyGroups = { ["front_outer"] = 0 } },

	[7] = { "Corner", MeshSubIndex = 1 },
	[8] = { "Corner", MeshSubIndex = 2 },

	[9] = { "Corner", MeshSubIndex = 3 },
	[10] = { "Corner", MeshSubIndex = 4 },

	[11] = { "Main", MeshSubIndex = 7, RequiredBodyGroups = { ["rear_outer"] = 0 } },
	[12] = { "Main", MeshSubIndex = 8, RequiredBodyGroups = { ["rear_outer"] = 0 } },

	[13] = { "Main", MeshSubIndex = 9, RequiredBodyGroups = { ["rear_middle"] = 0 } },
	[14] = { "Main", MeshSubIndex = 10, RequiredBodyGroups = { ["rear_middle"] = 0 } },

	[15] = { "Main", MeshSubIndex = 11, RequiredBodyGroups = { ["rear_inner"] = 0 } },
	[16] = { "Main", MeshSubIndex = 12, RequiredBodyGroups = { ["rear_inner"] = 0 } },

	[17] = { "Takedown", MeshSubIndex = 1 },
	[18] = { "Takedown", MeshSubIndex = 2 },

	[19] = { "Takedown", MeshSubIndex = 3, RequiredBodyGroups = { ["front_inner"] = 1 } },
	[20] = { "Takedown", MeshSubIndex = 4, RequiredBodyGroups = { ["front_inner"] = 1 } },

	[21] = { "TakedownDouble", MeshSubIndex = 1, RequiredBodyGroups = { ["front_inner"] = 2 } },
	[22] = { "TakedownDouble", MeshSubIndex = 2, RequiredBodyGroups = { ["front_inner"] = 2 } },

	[23] = { "TakedownFull", MeshSubIndex = 1, RequiredBodyGroups = { ["front_inner"] = 3 } },
	[24] = { "TakedownFull", MeshSubIndex = 2, RequiredBodyGroups = { ["front_inner"] = 3 } },

	[25] = { "Takedown", MeshSubIndex = 5, RequiredBodyGroups = { ["front_middle"] = 1 } },
	[26] = { "Takedown", MeshSubIndex = 6, RequiredBodyGroups = { ["front_middle"] = 1 } },

	[27] = { "TakedownDouble", MeshSubIndex = 3, RequiredBodyGroups = { ["front_middle"] = 2 } },
	[28] = { "TakedownDouble", MeshSubIndex = 4, RequiredBodyGroups = { ["front_middle"] = 2 } },

	[29] = { "TakedownFull", MeshSubIndex = 3, RequiredBodyGroups = { ["front_middle"] = 3 } },
	[30] = { "TakedownFull", MeshSubIndex = 4, RequiredBodyGroups = { ["front_middle"] = 3 } },

	[31] = { "Takedown", MeshSubIndex = 7, RequiredBodyGroups = { ["front_outer"] = 1 } },
	[32] = { "Takedown", MeshSubIndex = 8, RequiredBodyGroups = { ["front_outer"] = 1 } },

	[33] = { "TakedownDouble", MeshSubIndex = 5, RequiredBodyGroups = { ["front_outer"] = 2 } },
	[34] = { "TakedownDouble", MeshSubIndex = 6, RequiredBodyGroups = { ["front_outer"] = 2 } },

	[35] = { "TakedownFull", MeshSubIndex = 5, RequiredBodyGroups = { ["front_outer"] = 3 } },
	[36] = { "TakedownFull", MeshSubIndex = 6, RequiredBodyGroups = { ["front_outer"] = 3 } },

	[37] = { "TakedownIllumination", Vector( 8.6, 16.5, 1.38 ), Angle( 0, -90, 0 ), RequiredBodyGroups = { ["front_outer"] = { 1, 2, 3 } } },
	[38] = { "TakedownIllumination", Vector( 8.6, -16.5, 1.38 ), Angle( 0, -90, 0 ), RequiredBodyGroups = { ["front_outer"] = { 1, 2, 3 } } },

	[39] = { "TakedownIllumination", Vector( 8.6, 10.1, 1.38 ), Angle( 0, -90, 0 ), RequiredBodyGroups = { ["front_middle"] = { 1, 2, 3 } } },
	[40] = { "TakedownIllumination", Vector( 8.6, -10.1, 1.38 ), Angle( 0, -90, 0 ), RequiredBodyGroups = { ["front_middle"] = { 1, 2, 3 } } },

	[41] = { "TakedownIllumination", Vector( 0, 34.2, 1.37 ), Angle( 0, 0, 0 ) },
	[42] = { "TakedownIllumination", Vector( 0, -34.2, 1.37 ), Angle( 0, 180, 0 ) },

	[43] = { "TakedownIllumination", Vector( 8.6, 0, 1.38 ), Angle( 0, -90, 0 ), RequiredBodyGroups = { ["front_inner"] = { 1, 2, 3, 5 } } },

	-- Center sections (front_inner 5, rear_inner 2)
	[44] = { "Main", MeshSubIndex = 13, RequiredBodyGroups = { ["front_inner"] = 5 } },
	[45] = { "Takedown", MeshSubIndex = 9, RequiredBodyGroups = { ["front_inner"] = 5 } },
	[46] = { "Takedown", MeshSubIndex = 10, RequiredBodyGroups = { ["front_inner"] = 5 } },

	[47] = { "Main", MeshSubIndex = 14, RequiredBodyGroups = { ["rear_inner"] = 2 } },
	[48] = { "Takedown", MeshSubIndex = 11, RequiredBodyGroups = { ["rear_inner"] = 2 } },
	[49] = { "Takedown", MeshSubIndex = 12, RequiredBodyGroups = { ["rear_inner"] = 2 } },
	[50] = { "TakedownIllumination", Vector( -8.6, 0, 1.38 ), Angle( 0, 90, 0 ), RequiredBodyGroups = { ["rear_inner"] = 2 } },
}

COMPONENT.ElementGroups = {
	["TakedownLeft"] = { 19, 21, 23, 25, 27, 29, 31, 33, 35, 45 },
	["TakedownRight"] = { 20, 22, 24, 26, 28, 30, 32, 34, 36, 46 },
	["TakedownLeftIllum"] = { 37, 39, 43 },
	["TakedownRightIllum"] = { 38, 40, 43 },
	["AlleyLeft"] = { 17 },
	["AlleyRight"] = { 18 },
	["AlleyLeftIllum"] = { 41 },
	["AlleyRightIllum"] = { 42 },
	["RearTakedown"] = { 48, 49 },
	["RearTakedownIllum"] = { 50 }
}

local sequence = Photon2.SequenceBuilder.New

COMPONENT.Segments = {
	All = {
		Frames = {
			[1] = "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 47 [W] 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 45 46 48 49",
			-- The center modules (44, 47) flash with both sides.
			[2] = "1 3 5 7 9 11 13 15 47",
			[3] = "2 4 6 8 10 12 14 16 47",
			-- [1] = "17 18",
		},
		Sequences = {
			["ON"] = { 1 },
			["SINGLE_FLASH"] = sequence():Alternate( 2, 3, 8 ),
			["DOUBLE_FLASH"] = sequence():DoubleFlash( 2, 3 ),
			["TRIPLE_FLASH"] = sequence():TripleFlash( 2, 3 ),
		}
	},
	Takedown = {
		Frames = {
			[1] = "[W] TakedownLeft",
			[2] = "[W] TakedownRight",
			[3] = "[W] TakedownLeft TakedownRight TakedownLeftIllum TakedownRightIllum"
		},
		Sequences = {
			["ALT"] = sequence():Alternate( 1, 2, 7 ),
			["ALT2"] = sequence():Alternate( 1, 2, 7 ):Do( 4 ):Alternate( 1, 2, 3 ):Do( 8 ),
			["TRIPLE_FLASH"] = sequence():TripleFlash( 1, 2 ),
			["ILLUM"] = { 3 }
		}
	},
	Alley = {
		Frames = {
			[1] = "[W] AlleyLeft",
			[2] = "[W] AlleyRight",
		},
		Sequences = {
			["ALT"] = sequence():Alternate( 1, 2, 7 ),
			["TRIPLE_FLASH"] = sequence():TripleFlash( 1, 2 ),
			["DOUBLE_FLASH"] = sequence():DoubleFlash( 1, 2 ),
		}
	},
	AlleyLeft = {
		Frames = {
			[1] = "[W] AlleyLeft",
			[2] = "[W] AlleyLeft AlleyLeftIllum"
		},
		Sequences = {
			["ON"] = { 1 },
			["ILLUM"] = { 2 }
		}
	},
	AlleyRight = {
		Frames = {
			[1] = "[W] AlleyRight",
			[2] = "[W] AlleyRight AlleyRightIllum"
		},
		Sequences = {
			["ON"] = { 1 },
			["ILLUM"] = { 2 }
		}
	},
	-- Rear-facing takedown pods of the rear center section (rear_inner 2)
	RearTakedown = {
		Frames = {
			[1] = "[W] RearTakedown RearTakedownIllum",
			[2] = "[W] 48",
			[3] = "[W] 49",
		},
		Sequences = {
			["ILLUM"] = { 1 },
			["ALT"] = sequence():Alternate( 2, 3, 7 ),
			["TRIPLE_FLASH"] = sequence():TripleFlash( 2, 3 ),
		}
	},
	Marker = {
		Frames = {
			[1] = "7 8 9 10",
		},
		Sequences = {
			["CORNER"] = { 1 },
		}
	},
	Traffic = {
		Frames = {
			[1] = "12",
			[2] = "14",
			[3] = "16 47",
			[4] = "15 47",
			[5] = "13",
			[6] = "11",
			[7] = "15 16 47",
			[8] = "13 14",
			[9] = "11 12",
		},
		Sequences = {
			["LEFT"] = sequence():Sequential( 1, 6 ):Stretch( 2 ):Hold( 1 ):Alternate( 0, 6, 4):Do( 2 ):Off( 1 ),
			["RIGHT"] = sequence():Sequential( 6, 1 ):Stretch( 2 ):Hold( 1 ):Alternate( 0, 1, 4):Do( 2 ):Off( 1 ),
			["CENOUT"] = sequence():Sequential( 7, 9 ):Stretch( 3 ):Hold( 1 ):Alternate( 0, 9, 4):Do( 2 ):Off( 1 ),
		}
	},
	AmberTrafficFill = {
		Frames = {
			[1] = "[A] 12",
			[2] = "[A] 12 14",
			[3] = "[A] 12 14 16 47",
			[4] = "[A] 12 14 16 15 47",
			[5] = "[A] 12 14 16 15 13 47",
			[6] = "[A] 12 14 16 15 13 11 47",
			[7] = "[A] 11",
			[8] = "[A] 11 13",
			[9] = "[A] 11 13 15 47",
			[10] = "[A] 11 13 15 16 47",
			[11] = "[A] 11 13 15 16 14 47",
			[12] = "[A] 11 13 15 16 14 12 47",
			[13] = "[A] 15 16 47",
			[14] = "[A] 13 15 16 14 47",
			[15] = "[A] 11 13 15 16 14 12 47",
		},
		Sequences = {
			["LEFT"] = sequence():Sequential( 1, 6 ):Add( 5, 6, 5, 6, 5, 6 ):Off( 1 ):StretchAll( 3 ),
			["RIGHT"] = sequence():Sequential( 7, 12 ):Add( 11, 12, 11, 12, 11, 12 ):Off( 1 ):StretchAll( 3 ),
			["CENOUT"] = sequence():Sequential( 13, 15 ):Add( 14, 15, 14, 15 ):Off( 1 ):StretchAll( 4 ),
		}
	},
	FrontCut = {
		Frames = {
			[1] = "[OFF] 1 2 3 4 5 6 7 8 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40 41 42 43 44 45 46",
		},
		Sequences = {
			["CUT"] = { 1 },
		}
	},
	RearCut = {
		Frames = {
			[1] = "[OFF] 17 9 11 13 15 16 14 12 10 17 18 47 48 49 50",
		},
		Sequences = {
			["CUT"] = { 1 },
		}
	},
	Rear = {
		Frames = {
			[1] = "9 11 13 15 47",
			[2] = "10 12 14 16 47",
		},
		Sequences = {
			["ON"] = { 1 },
			["TRIPLE_FLASH"] = sequence():TripleFlash( 1, 2 ),
		}
	},
	ALT_REAR = {
		FrameDuration = 1/60,
		Frames = {
			[1] = "11 16 14 12 10",
			[2] = "16 12 10",
			[3] = "16 14",
			[4] = "16 14 10",
			[5] = "16 14 12 10",
			[6] = "15 16 14 12 10",
			[7] = "15 14",
			[8] = "15 14 10",
			[9] = "15 14 12 10",
			[10] = "12 10",
			[11] = "15 14 12",
			[12] = "14 12 10",
			[13] = "13 14 12 10",
			[14] = "13 15 12 10",
			[15] = "9 11 13 15 12 10",
			[16] = "9 11 13 15",
			[17] = "9 11 15",
			[18] = "13 15",
			[19] = "13 15 16",
			[20] = "13 16",
			[21] = "9 11 16",
			[22] = "9 11",
			[23] = "9 11 13 16",
			[24] = "9 11 13",
			[25] = "9 11 13 14",
			[26] = "9 11 16 14",
			[27] = "9 11 16 14 12 10",
		},
		Sequences = {
			["ON"] = {
				1,1,2,2,3,4,5,2,6,7,8,9,10,11,7,9,9,12,9,9,9,12,13,14,15,16,17,16,18,16,17,17,19,20,16,21,22,20,23,23,24,24,23,23,23,24,25,26,27
			},
		}
	},
	ALT_FRONT = {
		FrameDuration = 1/60,
		Frames = {
			[1] = "5 2 4 6 8",
			[2] = "2 6 8",
			[3] = "2 4",
			[4] = "2 4 8",
			[5] = "2 4 6 8",
			[6] = "1 2 4 6 8",
			[7] = "1 4",
			[8] = "1 4 8",
			[9] = "1 4 6 8",
			[10] = "6 8",
			[11] = "1 4 6",
			[12] = "4 6 8",
			[13] = "3 4 6 8",
			[14] = "3 1 6 8",
			[15] = "7 5 3 1 6 8",
			[16] = "7 5 3 1",
			[17] = "7 5 1",
			[18] = "3 1",
			[19] = "3 1 2",
			[20] = "3 1",
			[21] = "7 5 2",
			[22] = "7 5",
			[23] = "7 5 3 2",
			[24] = "7 5 3",
			[25] = "7 5 3 4",
			[26] = "7 5 2 4",
			[27] = "7 5 2 4 8 8",
		},
		Sequences = {
			["ON"] = {
				1,1,2,2,3,4,5,2,6,7,8,9,10,11,7,9,9,12,9,9,9,12,13,14,15,16,17,16,18,16,17,17,19,20,16,21,22,20,23,23,24,24,23,23,23,24,25,26,27
			},
		}
	},
}

COMPONENT.Patterns = {
	["ALT_W"] = {
		{ "All", "TRIPLE_FLASH" },
		{ "Takedown", "TRIPLE_FLASH" },
		{ "Alley", "TRIPLE_FLASH:180" }
	},
	["ALT"] = {
		{ "All", "TRIPLE_FLASH" },
	},
	["ALT_MASS"] = {
		{ "ALT_FRONT", "ON" },
		{ "ALT_REAR", "ON" },
	},
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE1"] = { 
			Rear = "TRIPLE_FLASH"
		},
		["MODE2"] = {
			"ALT"
		},
		["MODE3"] = {
			"ALT_W"
		}
	},
	["Emergency.SceneForward"] = {
		["ON"] = {
			Takedown = "ILLUM"
		},
		["FLOOD"] = {
			Takedown = "ILLUM"
		}
	},
	["Emergency.SceneLeft"] = {
		["ON"] = {
			AlleyLeft = "ILLUM"
		},
	},
	["Emergency.SceneRight"] = {
		["ON"] = {
			AlleyRight = "ILLUM"
		}
	},
	["Emergency.Marker"] = {
		["ON"] = {
			Marker = "CORNER"
		}
	},
	["Emergency.Directional"] = {
		["LEFT"] = {
			Traffic = "LEFT"
		},
		["RIGHT"] = {
			Traffic = "RIGHT"
		},
		["CENOUT"] = {
			Traffic = "CENOUT"
		}
	},
	["Emergency.Cut"] = {
		["FRONT"] = { FrontCut = "CUT" },
		["REAR"] = { RearCut = "CUT" },
	}
}