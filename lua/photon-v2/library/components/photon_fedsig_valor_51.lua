if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()
local sequence = Photon2.SequenceBuilder.New

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "Twurtleee, Schmal",
	Code = "Schmal"
}

COMPONENT.Title = [[Federal Signal Valor (51")]]
COMPONENT.Category = "Lightbar"
COMPONENT.Model = "models/schmal/fedsig_valor_51.mdl"

-- Light meshes: models/schmal/fedsig_valor_51_lights.mdl (source: .src/modelsrc/fedsig_valor)
-- They are modeled in place on the bar, so elements take no position or angle. An element's
-- MeshSubIndex is its own number.

-- HotFeet meshes: models/schmal/light_optics.mdl (source: .src/modelsrc/light_optics)
-- An element's position is the middle of the light's front. It faces +X at Angle( 0, 0, 0 ).

COMPONENT.Preview = {
	Position = Vector( 0, 0, -0.5 ),
	Angles = Angle( 0, 180, 0 ),
	Zoom = 1.2
}

COMPONENT.States = {
	[1] = "R",
	[2] = "B",
	[3] = "W",
	[4] = "A",
	[5] = "A",
}

-- Shared by name between the Valor, Integrity, Legend, XStream, ILS and SignalMaster.
local moduleEmissive = PhotonMaterial.New({
	Name = "photon_fedsig_valor_module_lit",
	Shader = "UnlitGeneric",
	Mipmaps = true,
	Parameters = {
		["$basetexture"] = "photon/lights/fs_valor_mesh.png",
		["$translucent"] = 0,
		["$nocull"] = 1,
		["$additive"] = 0
	}
}).MaterialName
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
		Primary = {
			Model = "models/schmal/fedsig_valor_51_lights.mdl",
			MeshName = "schmal/photon/fedsig_integrity/light_module",
			DrawMaterial = moduleEmissive
		},
		HotFoot = {
			Model = "models/schmal/light_optics.mdl",
			MeshName = "schmal/photon/light_optics/fedsig_impaxx",
			DrawMaterial = impaxxEmissive
		}
	},
}


COMPONENT.ElementGroups = {
	["Group"] = { 1, 2, 3, 4 },
	["ODD"] = { 1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27 },
	["EVEN"] = { 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28 },
	["FR_ODD"] = { 1, 3, 5, 7, 9, 11, 13, 15 },
	["FR_EVEN"] = { 2, 4, 6, 8, 10, 12, 14, 16 },
	["OuterL"] = { 11, 13, 15, 17 },
	["OuterR"] = { 12, 14, 16, 18 },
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

	[19] = { "Primary", MeshSubIndex = 19 },
	[20] = { "Primary", MeshSubIndex = 20 },

	[21] = { "Primary", MeshSubIndex = 21 },
	[22] = { "Primary", MeshSubIndex = 22 },

	[23] = { "Primary", MeshSubIndex = 23 },
	[24] = { "Primary", MeshSubIndex = 24 },

	[25] = { "Primary", MeshSubIndex = 25 },
	[26] = { "Primary", MeshSubIndex = 26 },

	[27] = { "Primary", MeshSubIndex = 27 },
	[28] = { "Primary", MeshSubIndex = 28 },

	-- yes... the bones are erroneously named hootfoot instead of hotfoot. It took me a very long time to realize why shit wasn't working because of it.
	[29] = { "HotFoot", Vector( 0, -1.609, -0.084 ), Angle( 0, -90, 0 ), Scale = 0.894, BoneParent = "valor_51_hootfoot_fwd_left", RequiredBodyGroups = { ["forward_hotfeet"] = 0 }  },
	[30] = { "HotFoot", Vector( 0, -1.609, -0.084 ), Angle( 0, -90, 0 ), Scale = 0.894, BoneParent = "valor_51_hootfoot_fwd_right", RequiredBodyGroups = { ["forward_hotfeet"] = 0 }  },

	[31] = { "HotFoot", Vector( 1.606, -0.112, -0.394 ), Angle( 0, -5.3, 0 ), Scale = Vector( 0.953, 0.838, 0.892 ), BoneParent = "valor_51_hootfoot_alley_left", RequiredBodyGroups = { ["alley_hotfeet"] = 0 } },
	[32] = { "HotFoot", Vector( 1.606, -0.112, -0.394 ), Angle( 0, -5.3, 0 ), Scale = Vector( 0.953, 0.838, 0.892 ), BoneParent = "valor_51_hootfoot_alley_right", RequiredBodyGroups = { ["alley_hotfeet"] = 0 }  },

}

COMPONENT.StateMap = "[1] 1 3 5 7 9 11 13 15 17 19 21 23 25 27 29 31 [2] 2 4 6 8 10 12 14 16 18 20 22 24 26 28 30 32"

local sequence = Photon2.SequenceBuilder.New

COMPONENT.Segments = {
	["All"] = {
		Frames = {
			[1] = "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28",
			[2] = "1 3 5 7 9 11 13 15 17 19 21 23 25 27",
			[3] = "2 4 6 8 10 12 14 16 18 20 22 24 26 28",
			[4] = "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28",
			[5] = "1 5 9 13 17 21 25 4 8 12 16 20 24 28",
			[6] = "2 6 10 14 18 22 26 3 7 11 15 19 23 27",
			-- [7] = "1 5 9 13 17 21 25 4 8 12 16 20 24 28"
		},
		Sequences = {
			["DEV"] = { 2, 3 },
			-- ["DEV"] = sequence():Alternate( 2, 3, 10 ),
			-- ["T"] = { 6, 5 },
			["MIX"] = { 2, 0, 2, 0, 2, 2, 2, 2, 0, 3, 0, 3, 0, 3, 3, 3, 3 },
			-- ["MIX"] = sequence():Add(2):Do(16):Add(3):Do(16)
			-- ["MI2"] = { 5, 0, 5, 0, 5, 5, 5, 5, 0, 6, 0, 6, 0, 6, 6, 6, 6 }
			-- ["MIX"] = { 5, 0, 5, 0, 5, 5, 5, 5, 0, 6, 0, 6, 0, 6, 6, 6, 6 }
		}
	},
	["Cruise"] = {
		Frames = {
			[1] = "11 13 15 17 12 14 16 18"
		},
		Sequences = {
			["CRUISE"] = { 1 }
		}
	},
	["P26_EDGE"] = {
		Frames = {
			[1] = "9 11 13 15 17 19 10 12 14 16 18 20 29 30 31 32"
		},
		Sequences = {
			["P26"] = sequence():Steady( 1, 7 ):Off( 7 ):SetTiming( 3/140 ),
			["T13"] = sequence():Steady( 1, 4 ):Off( 5 ):SetTiming( 0.056 )
		}
	},
	["P26_FRONT"] = {
		Frames = {
			[1] = "1 2",
			[2] = "1 2 3 4",
			[3] = "1 2 3 4 5 6",
			[4] = "1 2 3 4 5 6 7 8",
			[5] = "1 2 3 4 5 6",
			[6] = "3 4 5 6",
			[7] = "5 6 7 8",
			[8] = "7 8",
		},
		Sequences = {
			["P26"] = sequence():Add( 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 7, 7, 8 ):SetTiming( 3/140 ),
			["T13"] = sequence():Add( 1, 2, 3, 4, 4, 6, 7, 8, 0 ):SetTiming( 0.056 )
		}
	},
	["P26_REAR"] = {
		Frames = {
			[1] = "27 28",
			[2] = "27 28 25 26",
			[3] = "27 28 25 26 23 24",
			[4] = "27 28 25 26 23 24 21 22",
			[5] = "27 28 25 26 23 24",
			[6] = "25 26 23 24",
			[7] = "23 24 21 22",
			[8] = "21 22",
		},
		Sequences = {
			["P26"] = sequence():Add( 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 7, 7, 8 ):SetTiming( 3/140 ),
			["T13"] = sequence():Add( 1, 2, 3, 4, 4, 6, 7, 8, 0 ):SetTiming( 0.056 )
		}
	},
	["P26_WOR"] = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 9 10 11 12 13 14 29 30 31 32",
			[2] = "[W] 9 10 11 12 13 14 15 16 29 30 31 32"
		},
		Sequences = {
			["P26"] = sequence():Off( 8 ):Add( 1, 1, 0, 1, 1, 0 ):SetTiming( 3/140 ),
			["T13"] = sequence():Add( 0, 0, 0, 0, 0, 2, 0, 2, 0 ):SetTiming( 0.056 )
		}
	},
	["Demo"] = {
		Frames = {
			[1] = "[1] 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28",
			[2] = "[2] 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28",
		},
		Sequences = {
			["1"] = { 1 },
			["2"] = { 2 }
		}
	},
	["SteadyBurn"] = {
		Frames = { 
			[1] = "[1] 9 10 11 12",
			[2] = "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28"
		},
		Sequences = {
			["STEADY"] = { 1 },
			["FULL"] = { 2 }
		}
	},
	["Flood"] = {
		Frames = {
			[1] = "[W] 1 2 3 4 5 6 7 8 9 10 11 12 13 14",
			[2] = "[W] 1 2 3 4 5 6 7 8 9 10 11 12 13 14",
		},
		Sequences = {
			["FLOOD"] = { 1 },
		}
	},
	-- Identical to flood but intended to skip illumination
	-- for performance.
	["Alert"] = {
		Frames = {
			[1] = "[W] 1 2 3 4 5 6 7 8 9 10 11 12 13 14",
		},
		Sequences = {
			["ALERT"] = { 1 },
		}
	},
	-- Takedown and flood should not be in the same segment
	-- or else the unused flood lights in takedown mode
	-- will be forcefully turned off
	["Takedown"] = {
		Frames = {
			[1] = "[W] 9 10 11 12",
		},
		Sequences = {
			["ON"] = { 1 },
		}
	},
	["AlleyLeft"] = {
		Frames = { [1] = "[W] 13 15", },
		Sequences = { ["ON"] = { 1 } }
	},
	["AlleyRight"] = {
		Frames = { [1] = "[W] 14 16", },
		Sequences = { ["ON"] = { 1 } }
	},
	-- RE = Recreational Electrical, an actual outfitter.
	-- These patterns are based on their setups.
	["RE_Rear"] = {
		Frames = {
			[1] = "17 19 21 28 26 24",
			[2] = "23 25 27 22 20 18",
			[3] = "17 21 25 28 24 20",
			[4] = "19 23 27 26 22 18"
		},
		Sequences = {
			["MODE1"] = sequence():FlashHold( { 3, 4, 3, 4, }, 2, 5 ):Alternate( 1, 2, 10 ):Do( 2 ),
			["MODE2"] = sequence():FlashHold( 4, 1, 5 ):FlashHold( 3, 1, 5 )
		}
	},
	["RE_Front"] = {
		Frames = {
			[1] = "2 6 10 14 3 7 11 15",
			[2] = "16 12 8 4 1 5 9 13",
		},
		Sequences = {
			["MODE2"] = sequence():FlashHold( 1, 1, 5 ):FlashHold( 2, 1, 5 )
		}
	},
	["RE_Traffic"] = {
		Frames = {
			-- LEFT AND RIGHT
			[1] = "[4] 19 21 23 25 27",
			[2] = "[4] 21 23 25 27 28",
			[3] = "[4] 23 25 27 28 26",
			[4] = "[4] 25 27 28 26 24",
			[5] = "[4] 27 28 26 24 22",
			[6] = "[4] 28 26 24 22 20",
			[7] = "[4] 26 24 22 20 19",
			[8] = "[4] 24 22 20 19 21",
			[9] = "[4] 22 20 19 21 23",
			[10] = "[4] 20 19 21 23 25",
			-- CENTER OUT
			[11] = "[4] 23 25 27 28 26 24",
			[12] = "[4] 21 23 25 26 24 22",
			[13] = "[4] 19 21 23 24 22 20",
			[14] = "[4] 27 19 21 22 20 28",
			[15] = "[4] 25 27 19 20 28 26",

		},
		Sequences = {
			["RIGHT"] = sequence():Sequential( 1, 10 ):Stretch( 2 ),
			["LEFT"] = sequence():Sequential( 10, 1 ):Stretch( 2 ),
			["CENOUT"] = sequence():Sequential( 11, 15 ):Stretch( 3 ),
		}
	},
	-- Dedicated to the "Pursuit" pattern
	["Pursuit"] = {
		Frames = {
			[0] = "[PASS] 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32",
			[1] = "1 5 9 13 17 21 25 4 8 12 16 20 24 28 30 31",
			[2] = "3 7 11 15 19 23 27 2 6 10 14 18 22 26 29 32",
			[3] = "1 3 5 7 9 11 13 15 17 19 21 23 25 27 29 31",
			[4] = "2 4 6 8 10 12 14 16 18 20 22 24 26 28 30 32",
		},
		Sequences = {
			["PURSUIT"] = sequence()
				:Steady( 3, 5 ):Off( 2 ):Steady( 4, 5 ):Off( 2 )
				:Steady( 3, 5 ):Off( 2 ):Steady( 4, 5 )
				:Add( 2, 0, 2, 0, 2, 0, 2, 1, 0, 1, 0, 1, 0, 1 )
				:Add( 2, 0, 2, 1, 0, 1 ):Do( 2 )
				:Alternate( 3, 4, 2 ):Do( 4 )
				:Alternate( 2, 1, 2 ):Do( 8 )
				:SetTiming( 0.05 )
		}
	},
	-- Pursuit - white override
	["PursuitWO"] = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 1 5 9 13 4 8 12 16 30 31",
			[2] = "[W] 3 7 11 15 2 6 10 14 29 32",
			[3] = "[W] 1 3 5 7 9 11 13 15 29 31",
			[4] = "[W] 2 4 6 8 10 12 14 16 30 32",
			[5] = "[W] 1 3 5 7 9 11 13 15",
			[6] = "[W] 2 4 6 8 10 12 14 16",
			[7] = "[W] 29 31",
			[8] = "[W] 30 32"
		},
		Sequences = {
			["PURSUIT"] = sequence()
				:Steady( 4, 5 ):Off( 2 ):Steady( 3, 5 ):Off( 2 )
				:Steady( 4, 5 ):Off( 2 ):Steady( 3, 5 )
				:Add( 0, 1, 0, 1, 0, 1, 0, 0, 2, 0, 2, 0, 2, 0 )
				:Add( 0, 1, 0, 0, 2, 0 ):Do( 2 )
				:Add( 4, 4, 5, 5, 0, 0, 7, 7, 6, 6, 5, 5, 8, 8, 7, 7 )
				:Add( 1, 1, 0, 0, 0, 0, 2, 2, 0, 0, 0, 0 ):Do( 2 )
				:Add( 1, 1, 0, 0, 0, 0, 2, 2 )
				:SetTiming( 0.05 )
		}
	},
	PoseTest = {
		Frames = {
			[1] = "30",
		},
		Sequences = {
			["ON"] = sequence():Alternate( 0, 1, 16 ),
		}
	},
	Command = {
		Frames = {
			[1] = "[G] 12 14 16 18 11 13 15 17"
		},
		Sequences = {
			["ON"] = { 1 }
		}
	},
	SplitFlash = {
		Frames = {
			[1] = "7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 29 30 31 32",
			[2] = "8 10 12 14 15 17 19 21 30 31",
			[3] = "7 9 11 13 16 18 20 22 29 32"
		},
		Sequences = {
			["SPLITFLASH"] = sequence():Add( 1, 0 ):Steady( 2, 5 ):Add( 1, 0 ):Steady( 3, 5 ):SetTiming( 0.05 )
		}
	},
	SplitFlashW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 1 3 5",
			[2] = "[W] 2 4 6",
			[3] = "[W] 1 3 5 30 32",
			[4] = "[W] 2 4 6 29 31"
		},
		Sequences = {
			["SPLITFLASH"] = sequence():Add( 1, 3 ):Off( 5 ):Add( 2, 4 ):Off( 5 ):SetTiming( 0.05 )
		}
	},
	PingPong = {
		Frames = {
			[1] = "1 3 5 7 9 11 13 15 18 20 22 24 26 28 29 31",
			[2] = "2 4 6 8 10 12 14 16 17 19 21 23 25 27 30 32"
		},
		Sequences = {
			["PINGPONG"] = sequence():Alternate( 1, 2, 8 ):SetTiming( 0.05 )
		}
	},
	PingPongW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 2 4 6 8 10 12 14 16 30 32",
			[2] = "[W] 1 3 5 7 9 11 13 15 29 31"
		},
		Sequences = {
			["PINGPONG"] = sequence():Add( 1, 0, 0, 0 ):Do( 2 ):Add( 2, 0, 0, 0 ):Do( 2 ):SetTiming( 0.05 )
		}
	},
	Breakout = {
		Frames = {
			[1] = "1 5 9 13 17 21 25 28 24 20 16 12 8 4 30 31",
			[2] = "3 7 11 15 19 23 27 26 22 18 14 10 6 2 29 32",
			[3] = "5 7 13 15 21 23 28 26 20 18 16 14 4 2 29 32",
			[4] = "1 3 9 11 17 19 25 27 24 22 12 10 8 6 30 31"
		},
		Sequences = {
			["BREAKOUT"] = sequence()
				:Alternate( 2, 1, 3 ):Do( 4 ):Steady( 2, 3 )
				:Alternate( 3, 4, 1 ):Do( 7 )
				:SetTiming( 0.05 )
		}
	},
	BreakoutW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 15",
			[2] = "[W] 16",
			[3] = "[W] 1 3 30",
			[4] = "[W] 13 15 2 4",
			[5] = "[W] 6 8",
			[6] = "[W] 5 7 14 16",
			[7] = "[W] 9 11 30",
			[8] = "[W] 1 3 6 8 31",
			[9] = "[W] 29 32",
			[10] = "[W] 30 31",
			[11] = "[W] 16 30 31",
			[12] = "[W] 1 3 31",
			[13] = "[W] 13 15 2 4 29",
			[14] = "[W] 13 15 2 4 32",
			[15] = "[W] 5 7 14 16 29",
			[16] = "[W] 5 7 14 16 32"
		},
		Sequences = {
			["BREAKOUT"] = sequence()
				:Off( 3 )
				:Add( 1, 1, 1, 2, 2, 2, 9, 9, 9, 10, 10, 10 )
				:Add( 1, 1, 1, 11, 11, 11, 9, 9, 9, 0, 0, 0 )
				:Add( 3, 14, 5, 15, 12, 4, 7, 16, 8, 13, 5, 6, 3, 13 )
				:SetTiming( 0.05 )
		}
	},
	Outer = {
		Frames = {
			[1] = "OuterL 29 31",
			[2] = "OuterR 30 32"
		},
		Sequences = {
			["ZIGZAG"] = sequence():Alternate( 1, 2, 9 ):SetTiming( 1/18 )
		}
	},
	Zigzag = {
		Frames = {
			[1] = "9 7 20 22",
			[2] = "7 5 22 24",
			[3] = "5 3 24 26",
			[4] = "3 1 26 28",
			[5] = "1 2 28 27",
			[6] = "2 4 27 25",
			[7] = "4 6 25 23",
			[8] = "6 8 23 21",
			[9] = "8 10 21 19",
		},
		Sequences = {
			["ZIGZAG"] = sequence():Sequential( 1, 9 ):Sequential( 9, 1 ):SetTiming( 1/18 )
		}
	},
	ZigzagW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 8 10",
			[2] = "[W] 6 8",
			[3] = "[W] 4 6",
			[4] = "[W] 2 4 12 14 16 30 32",
			[5] = "[W] 12 14 16 30 32",
			[6] = "[W] 1 3",
			[7] = "[W] 3 5",
			[8] = "[W] 5 7",
			[9] = "[W] 7 9",
			[10] = "[W] 1 3 11 13 15 29 31",
			[11] = "[W] 11 13 15 29 31",
			[12] = "[W] 2 4"
		},
		Sequences = {
			["ZIGZAG"] = sequence()
				:Sequential( 1, 9 )
				:Add( 9, 8, 7, 10, 11, 12, 3, 2, 1 )
				:SetTiming( 1/18 )
		}
	},
	Fragmented = {
		Frames = {
			[1] = "1 3 4 5 6 8 10 11 13 14 15 16 18 20 21 22 23 24 25 26 28 30",
			[2] = "1 2 8 10 11 15 17 18 19 20 21 27 28",
			[3] = "2 15 17 19 21 27 29 31",
			[4] = "2 3 4 14 17 19 25 26 27 29 31",
			[5] = "2 3 4 5 6 7 9 12 13 14 16 17 19 22 23 24 25 26 27 32",
			[6] = "1 2 5 6 13 16 17 18 19 20 22 23 24 27 28 32",
			[7] = "1 5 6 13 16 18 20 22 23 24 28 29 31",
			[8] = "1 5 6 7 8 9 10 11 12 13 15 16 18 20 21 22 23 24 28 29 31",
			[9] = "2 8 10 11 14 15 17 19 21 27 30 32",
			[10] = "2 3 4 7 9 12 14 16 17 19 22 25 26 27 31",
			[11] = "1 2 3 4 5 6 13 16 17 18 19 20 22 23 24 25 26 27 28 31",
			[12] = "1 13 16 18 20 22 28 30 32",
			[13] = "1 7 9 12 13 14 15 16 18 20 21 22 28 30 32",
			[14] = "3 4 7 9 12 14 15 16 21 22 25 26 32",
			[15] = "1 2 5 6 14 15 17 18 19 20 21 23 24 27 28 29",
			[16] = "2 8 10 11 15 17 19 21 27 29",
			[17] = "2 3 4 8 10 11 14 15 17 19 21 25 26 27 30 32",
			[18] = "2 5 6 7 9 12 13 16 17 19 22 23 24 27 29 31",
			[19] = "1 2 5 6 13 14 15 16 17 18 19 20 21 22 23 24 27 28 30",
		},
		Sequences = {
			["FRAGMENTED"] = sequence()
				:Steady( 1, 2 ):Add( 2 ):Steady( 3, 2 ):Add( 4 ):Steady( 5, 3 ):Steady( 6, 2 )
				:Add( 7 ):Steady( 8, 4 ):Steady( 9, 4 ):Steady( 10, 2 ):Steady( 11, 2 ):Steady( 12, 2 )
				:Add( 13 ):Steady( 14, 2 ):Steady( 15, 2 ):Steady( 16, 3 ):Add( 17 ):Steady( 18, 5 )
				:Steady( 19, 2 )
				:SetTiming( 0.025 )
		}
	},
	FragmentedW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 14",
			[2] = "[W] 13",
			[3] = "[W] 8 10 11",
			[4] = "[W] 7 9 12",
			[5] = "[W] 29 32",
			[6] = "[W] 14 29 32",
			[7] = "[W] 30 31",
			[8] = "[W] 13 30 31",
			[9] = "[W] 14 30 31",
		},
		Sequences = {
			["FRAGMENTED"] = sequence()
				:Steady( 5, 2 ):Add( 6 ):Steady( 2, 2 ):Add( 3 ):Steady( 7, 3 ):Off( 2 ):Add( 4 )
				:Steady( 1, 4 ):Steady( 2, 4 ):Steady( 5, 2 ):Steady( 4, 2 ):Steady( 1, 2 ):Off( 1 )
				:Steady( 3, 2 ):Steady( 8, 2 ):Steady( 9, 3 ):Add( 4 ):Steady( 3, 5 ):Steady( 4, 2 )
				:SetTiming( 0.025 )
		}
	},
	Scan = {
		Frames = {
			[1] = "5 7 10 12",
			[2] = "3 5 6 8 9 11 12 18 20 22 24 28 29 30 31 32",
			[3] = "1 3 13 14 15 16 17 19 23 25 27",
			[4] = "1 2 5 6 7 8 9 10 11 12 13 14 15 16 29 30 31 32",
			[5] = "2 4 13 14 15 16 17 19 21 23 27",
			[6] = "4 5 6 7 9 10 12 17 18 19 20 21 22 27 28 29 30 31 32",
			[7] = "6 8 9 11 23 24 25 26",
			[8] = "8 11 13 14 15 16 17 18 19 20 21 22 27 28",
			[9] = "8 11 13 14 15 16 18 20 24 26 28",
			[10] = "6 8 9 11",
			[11] = "4 5 6 7 9 10 12 18 20 22 24 28 29 30 31 32",
			[12] = "2 4 13 14 15 16 17 19 23 25 27",
			[13] = "1 3 13 14 15 16 17 19 21 23 27",
			[14] = "3 5 6 8 9 11 12 17 18 19 20 21 22 27 28 29 30 31 32",
			[15] = "5 7 10 12 23 24 25 26",
			[16] = "7 10 13 14 15 16 17 18 19 20 21 22 27 28",
			[17] = "7 10 13 14 15 16 18 20 24 26 28",
		},
		Sequences = {
			["SCAN"] = sequence():Sequential( 1, 12 ):Add( 4 ):Sequential( 13, 17 ):SetTiming( 0.05 )
		}
	},
	ScanW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 1 3 5 7 10 12 29 30 31 32",
			[2] = "[W] 9 11 2 4 6 8 29 30 31 32"
		},
		Sequences = {
			["SCAN"] = sequence():Off( 7 ):Add( 1, 1 ):Off( 7 ):Add( 2, 2 ):SetTiming( 0.05 )
		}
	},
	TwoStep = {
		Frames = {
			[1] = "1 5 9 13 17 21 25 28 24 20 16 12 8 4 29 30",
			[2] = "3 7 11 15 19 23 27 26 22 18 14 10 6 2 31 32",
			[3] = "3 1 2 4 13 11 12 14 17 19 25 27 28 26 20 18 29 32",
			[4] = "9 7 5 6 8 10 15 16 21 23 24 22 30 31"
		},
		Sequences = {
			["TWOSTEP"] = sequence()
				:Alternate( 1, 2, 8 ):Do( 3 )
				:Steady( 3, 5 ):Off( 2 ):Steady( 3, 5 )
				:Steady( 4, 5 ):Off( 2 ):Steady( 4, 5 )
				:SetTiming( 0.025 )
		}
	},
	TwoStepW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 1 5 9 13 16 12 8 4 29 30",
			[2] = "[W] 3 7 11 15 14 10 6 2 31 32",
			[3] = "[W] 9 7 5 6 8 10 15 16 30 31",
			[4] = "[W] 3 1 2 4 13 11 12 14 29 32"
		},
		Sequences = {
			["TWOSTEP"] = sequence()
				:Steady( 2, 8 ):Steady( 1, 8 ):Off( 8 )
				:Steady( 1, 8 ):Steady( 2, 8 ):Off( 8 )
				:Off( 3 ):Steady( 3, 6 ):Off( 3 )
				:Off( 3 ):Steady( 4, 6 ):Off( 3 )
				:SetTiming( 0.025 )
		}
	},
	Sequence = {
		Frames = {
			[1] = "1 3 5 7 9 11 13 15 17 19 21 23 25 27 29 31",
			[2] = "2 4 6 8 10 12 14 16 18 20 22 24 26 28 30 32",

			[3] = "1 3 5 7 23 25 27 2 4 6 8 24 26 28",
			[4] = "9 11 13 15 17 19 21 10 12 14 16 18 20 22 29 30 31 32",

			[5] = "1 3 5 7 23 25 27 10 12 14 16 18 20 22 30 32",
			[6] = "2 4 6 8 24 26 28 9 11 13 15 17 19 21 29 31"
		},
		Sequences = {
			["SEQUENCE"] = sequence()
				:Alternate( 1, 2, 13, 3 ):Do( 2 )
				:Add( 4, 4, 4, 4, 0, 4, 4, 4, 0, 4, 4, 4, 4, 0, 0, 0, 3, 3, 3, 3, 0, 3, 3, 3, 0, 3, 3, 3, 3, 0, 0, 0 ):Do( 2 )
				:Alternate( 6, 5, 13, 3 ):Do( 2 )
				:SetTiming( 0.025 )
		}
	},
	SequenceW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 2 4 6 8 10 12 14 16 30 32",
			[2] = "[W] 1 3 5 7 9 11 13 15 29 31",
			[3] = "[W] 1 2 3 4 5 6 7 8",
			[4] = "[W] 9 10 11 12 13 14 15 16 29 30 31 32",
			[5] = "[W] 1 3 5 7 10 12 14 16 30 32",
			[6] = "[W] 2 4 6 8 9 11 13 15 29 31"
		},
		Sequences = {
			["SEQUENCE"] = sequence()
				:Off( 4 )
				:Alternate( 1, 2, 6, 10 ):Do( 2 )
				:Alternate( 3, 4, 5, 11 ):Do( 2 )
				:Alternate( 5, 6, 6, 10 )
				:Steady( 5, 6 ):Off( 10 ):Steady( 6, 6 ):Off( 6 )
				:SetTiming( 0.025 )
		}
	},
	Revolution = {
		Frames = {
			[1] = "5 7 9 20 22 24",
			[2] = "3 5 7 22 24 26",
			[3] = "1 3 5 24 26 28",
			[4] = "1 2 3 26 27 28",
			[5] = "1 2 4 25 27 28",
			[6] = "2 4 6 23 25 27",
			[7] = "4 6 8 21 23 25",
			[8] = "6 8 10 19 21 23",
			[9] = "8 10 12 17 19 21",
			[10] = "10 12 14 15 17 19 30 31",
			[11] = "12 13 14 15 16 17 29 30 31 32",
			[12] = "11 13 14 15 16 18 29 30 31 32",
			[13] = "9 11 13 16 18 20 29 32",
			[14] = "7 9 11 18 20 22"
		},
		Sequences = {
			["REVOLUTION"] = sequence()
				:Sequential( 1, 14 ):Sequential( 1, 10 )
				:Sequential( 9, 1 ):Sequential( 14, 1 ):Add( 14, 13, 13, 14 )
				:SetTiming( 1.8/51 )
		}
	},
	RevolutionW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] FR_EVEN 30 32",
			[2] = "[W] FR_ODD 29 31",
			[3] = "[W] 3 5 7 9 11 13 15 29 31",
			[4] = "[W] 2 4 6 8 10 12 14 30"
		},
		Sequences = {
			["REVOLUTION"] = sequence():Steady( 1, 3 ):Off( 21 ):Steady( 2, 4 ):Add( 3 ):Off( 20 ):Add( 4, 1 ):SetTiming( 1.8/51 )
		}
	},
	Checkered = {
		Frames = {
			[1] = "1 3 6 8 9 11 13 16 18 19 21 24 26 28 30 32",
			[2] = "2 4 5 7 10 12 14 15 17 20 22 23 25 27 29 31"
		},
		Sequences = {
			["CHECKERED"] = sequence()
				:Off( 1 ):Steady( 1, 9 ):Off( 1 ):Steady( 2, 9 )
				:Off( 1 ):Steady( 1, 9 ):Off( 1 ):Steady( 2, 9 )
				:SetTiming( 0.05 )
		}
	},
	CheckeredW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 2 4 5 7 10 12 14 15 29 31",
			[2] = "[W] 1 3 6 8 9 11 13 16 30 32"
		},
		Sequences = {
			["CHECKERED"] = sequence():Off( 1 ):Steady( 1, 9 ):Off( 21 ):Steady( 2, 9 ):SetTiming( 0.05 )
		}
	},
	ColorBurst = {
		Frames = {
			[1] = "ODD 29 31",
			[2] = "EVEN 30 32"
		},
		Sequences = {
			["COLORBURST"] = sequence()
				:TripleFlash( 1 ):Steady( 1, 10 )
				:TripleFlash( 2 ):Steady( 2, 10 )
				:TripleFlash( 1 ):Steady( 1, 10 )
				:TripleFlash( 2 ):Steady( 2, 10 )
				:Alternate( 2, 1, 3, 1 ):Do( 4 )
				:SetTiming( 0.025 )
		}
	},
	ColorBurstW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] FR_ODD 29 31",
			[2] = "[W] FR_EVEN 30 32",
			[3] = "[W] 1 3 9 11 29",
			[4] = "[W] 5 7 13 15 31",
			[5] = "[W] 2 4 10 12 30",
			[6] = "[W] 6 8 14 16 32"
		},
		Sequences = {
			["COLORBURST"] = sequence()
				:Off( 4 ):Steady( 2, 4 ):Off( 8 )
				:Off( 4 ):Steady( 1, 4 ):Off( 8 )
				:Off( 4 ):Steady( 2, 4 ):Off( 8 )
				:Off( 4 ):Steady( 1, 4 ):Off( 8 )
				:Alternate( 3, 6, 3, 1 ):Do( 2 )
				:Alternate( 4, 5, 3, 1 ):Do( 2 )
				:SetTiming( 0.025 )
		}
	},
	Storm = {
		Frames = {
			[1] = "1 3 5 7 9 11 13 15 17 19 21 23 25 27 29 31",
			[2] = "2 4 6 8 10 12 14 16 18 20 22 24 26 28 30 32",

			[3] = "1 3 5 7 23 25 27 2 4 6 8 24 26 28",
			[4] = "9 11 13 15 17 19 21 10 12 14 16 18 20 22 29 30 31 32",

			[5] = "1 3 5 7 23 25 27 10 12 14 16 18 20 22 30 32",
			[6] = "2 4 6 8 24 26 28 9 11 13 15 17 19 21 29 31",
			[7] = "ODD EVEN 29 30 31 32"
		},
		Sequences = {
			["STORM"] = sequence()
				:Add( 1, 1, 0, 0, 7, 7, 0, 0, 2, 2 ):Do( 4 )
				:Add( 3, 3, 3, 3, 3, 3, 3, 3, 3, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0, 0 ):Do( 4 )
				:Add( 7, 0, 7, 0, 7, 7, 0, 0, 0, 0 ):Do( 4 )
				:Add( 6, 0, 0, 6, 0, 0, 6, 0, 0, 6, 5, 0, 0, 5, 0, 0, 5, 0, 0, 5 ):Do( 4 )
				:SetTiming( 1/30 )
		}
	},
	StormW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 1 3 9 11 6 8 14 16 29 32",
			[2] = "[W] 5 7 13 15 2 4 10 12 30 31",
			[3] = "[W] 1 2 3 4 5 6 7 8",
			[4] = "[W] 9 10 11 12 13 14 15 16 29 30 31 32",
			[5] = "[W] FR_ODD FR_EVEN 29 30 31 32",
			[6] = "[W] 1 3 5 7 10 12 14 16 30 32",
			[7] = "[W] 2 4 6 8 9 11 13 15 29 31"
		},
		Sequences = {
			["STORM"] = sequence()
				:Add( 0, 0, 1, 1, 0, 0, 2, 2, 0, 0 ):Do( 4 )
				:Add(
					0, 0, 4, 4, 4, 4, 4, 0, 0, 0, 0, 3, 3, 0, 0, 0, 3, 3, 0, 0,
					4, 4, 0, 0, 4, 4, 4, 0, 0, 0, 0, 3, 3, 3, 3, 3, 0, 0, 0, 0
				):Do( 2 )
				:Add( 0, 0, 0, 0, 0, 0, 0, 5, 5, 0 ):Do( 4 )
				:Add( 0, 0, 0, 6, 6, 6, 6, 0, 0, 0, 0, 0, 0, 7, 7, 7, 7, 0, 0, 0 ):Do( 4 )
				:SetTiming( 1/30 )
		}
	},
	Mixup = {
		Frames = {
			[1] = "ODD 29 31",
			[2] = "EVEN 30 32",
			[3] = "2 4 5 7 9 11 13 15 17 19 21 23 26 28 29 31",
			[4] = "1 3 6 8 10 12 14 16 18 20 22 24 25 27 30 32",
			[5] = "2 3 6 7 10 11 13 15 17 20 21 24 25 28 30 31",
			[6] = "1 4 5 8 9 12 14 16 18 19 22 23 26 27 29 32"
		},
		Sequences = {
			["MIXUP"] = sequence()
				:Alternate( 1, 2, 13, 3 ):Do( 4 )
				:Add(
					3, 0, 3, 0, 3, 0, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3,
					4, 0, 4, 0, 4, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4
				):Do( 4 )
				:Add(
					1, 1, 1, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
					2, 2, 2, 0, 0, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2
				):Do( 4 )
				:Add(
					5, 5, 0, 5, 5, 0, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5,
					6, 6, 0, 6, 6, 0, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6
				):Do( 4 )
				:SetTiming( 0.025 )
		}
	},
	MixupW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] FR_EVEN 30 32",
			[2] = "[W] FR_ODD 29 31",
			[3] = "[W] 1 3 6 8 10 12 14 16 30 32",
			[4] = "[W] 2 4 5 7 9 11 13 15 29 31",
			[5] = "[W] 1 4 5 8 9 12 14 16 29 32",
			[6] = "[W] 2 3 6 7 10 11 13 15 30 31"
		},
		Sequences = {
			["MIXUP"] = sequence()
				:Add(
					1, 1, 1, 1, 0, 0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0,
					2, 2, 2, 2, 0, 0, 0, 0, 0, 2, 2, 2, 2, 0, 0, 0
				):Do( 4 )
				:Add(
					0, 0, 3, 3, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
					0, 0, 4, 4, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
				):Do( 4 )
				:Add(
					1, 1, 1, 0, 0, 1, 1, 1, 0, 0, 1, 1, 1, 0, 0, 0,
					2, 2, 2, 0, 0, 2, 2, 2, 0, 0, 2, 2, 2, 0, 0, 0
				):Do( 4 )
				:Add(
					0, 0, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
					0, 0, 6, 6, 6, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
				):Do( 4 )
				:SetTiming( 0.025 )
		}
	},
	S240 = {
		Frames = {
			[1] = "2 3 6 7 10 11 14 15 18 19 22 23 26 27 30 31",
			[2] = "1 4 5 8 9 12 13 16 17 20 21 24 25 28 29 32",
			[3] = "2 4 5 7 10 12 13 15 18 20 21 23 26 28 29 31",
			[4] = "1 3 6 8 9 11 14 16 17 19 22 24 25 27 30 32"
		},
		Sequences = {
			["S240"] = sequence()
				:Add(
					1, 0, 1, 1, 0, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1,
					2, 0, 2, 2, 0, 2, 2, 0, 2, 2, 2, 2, 2, 2, 2, 2
				):Do( 2 )
				:Off( 4 )
				:Add(
					3, 3, 3, 3, 3, 0, 3, 3, 3, 3, 3, 3, 3, 3,
					4, 4, 4, 4, 4, 0, 4, 4, 4, 4, 4, 4, 4, 4
				):Do( 2 )
				:Off( 4 )
				:SetTiming( 1/48 )
		}
	},
	S240W = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 1 4 5 8 9 12 13 16 29 32",
			[2] = "[W] 2 3 6 7 10 11 14 15 30 31",
			[3] = "[W] 1 3 6 8 9 11 14 16 30 32",
			[4] = "[W] 2 4 5 7 10 12 13 15 29 31"
		},
		Sequences = {
			["S240"] = sequence()
				:Add(
					0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0,
					0, 2, 0, 0, 2, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0
				):Do( 2 )
				:Off( 4 )
				:Add(
					0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0,
					0, 0, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0
				):Do( 2 )
				:Off( 4 )
				:SetTiming( 1/48 )
		}
	},
	-- Each pair of lights flashes on a schedule of its own, so nearly every step is a new frame.
	Rand = {
		Frames = {
			[1] = "2 4 13 15 17 28 31",
			[2] = "1 3 5 7 14 16 18 23 25 27 32",
			[3] = "1 3 5 7 13 14 15 16 17 18 23 25 27 31 32",
			[4] = "1 3 13 14 15 16 17 18 27 31 32",
			[5] = "5 7 10 12 20 22 23 25 30",
			[6] = "1 3 5 7 10 12 20 22 23 25 27 30",
			[7] = "1 3 5 7 10 12 13 14 15 16 17 18 20 22 23 25 27 30 31 32",
			[8] = "1 3 10 12 13 14 15 16 17 18 20 22 27 30 31 32",
			[9] = "5 6 7 8 9 11 13 14 15 16 17 18 19 21 23 24 25 26 29 31 32",
			[10] = "5 6 7 8 9 11 14 16 18 19 21 23 24 25 26 29 32",
			[11] = "1 3 5 6 7 8 9 10 11 12 19 20 21 22 23 24 25 26 27 29 30",
			[12] = "1 3 5 6 7 8 9 10 11 12 13 15 17 19 20 21 22 23 24 25 26 27 29 30 31",
			[13] = "1 3 6 8 9 10 11 12 13 15 17 19 20 21 22 24 26 27 29 30 31",
			[14] = "1 2 3 4 6 8 9 10 11 12 13 15 17 19 20 21 22 24 26 27 28 29 30 31",
			[15] = "2 4 9 10 11 12 13 15 17 19 20 21 22 28 29 30 31",
			[16] = "2 4 9 11 13 15 17 19 21 28 29 31",
			[17] = "1 2 3 4 9 11 13 15 17 19 21 27 28 29 31",
			[18] = "1 2 3 4 6 8 24 26 27 28",
			[19] = "1 2 3 4 6 8 14 16 18 24 26 27 28 32",
			[20] = "6 8 24 26",
			[21] = "5 6 7 8 10 12 20 22 23 24 25 26 30",
			[22] = "5 7 10 12 14 16 18 20 22 23 25 30 32",
			[23] = "5 7 9 10 11 12 19 20 21 22 23 25 29 30",
			[24] = "5 7 9 10 11 12 14 16 18 19 20 21 22 23 25 29 30 32",
			[25] = "2 4 5 7 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 25 28 29 30 31 32",
			[26] = "5 7 9 10 11 12 13 15 17 19 20 21 22 23 25 29 30 31",
			[27] = "2 4 9 11 13 14 15 16 17 18 19 21 28 29 31 32",
			[28] = "2 4 14 16 18 28 32",
			[29] = "1 3 6 8 14 16 18 24 26 27 32",
			[30] = "1 2 3 4 6 8 13 14 15 16 17 18 24 26 27 28 31 32",
			[31] = "1 2 3 4 6 8 13 15 17 24 26 27 28 31",
			[32] = "1 3 6 8 24 26 27",
			[33] = "13 15 17 31",
			[34] = "6 8 13 15 17 24 26 31",
			[35] = "1 3 6 8 9 11 13 15 17 19 21 24 26 27 29 31",
			[36] = "1 3 6 8 9 11 19 21 24 26 27 29",
			[37] = "1 2 3 4 5 6 7 8 9 10 11 12 13 15 17 19 20 21 22 23 24 25 26 27 28 29 30 31",
			[38] = "1 2 3 4 5 7 9 10 11 12 13 15 17 19 20 21 22 23 25 27 28 29 30 31",
			[39] = "1 2 3 4 5 7 10 12 20 22 23 25 27 28 30",
			[40] = "2 4 5 7 10 12 14 16 18 20 22 23 25 28 30 32",
			[41] = "2 4 28",
			[42] = "2 4 6 8 9 11 19 21 24 26 28 29",
			[43] = "2 4 9 11 19 21 28 29",
			[44] = "6 8 9 11 13 15 17 19 21 24 26 29 31",
			[45] = "9 11 13 15 17 19 21 29 31",
			[46] = "1 3 6 8 13 14 15 16 17 18 24 26 27 31 32",
			[47] = "1 3 6 8 9 11 13 14 15 16 17 18 19 21 24 26 27 29 31 32",
			[48] = "1 3 9 11 13 14 15 16 17 18 19 21 27 29 31 32",
			[49] = "1 3 5 6 7 8 9 10 11 12 14 16 18 19 20 21 22 23 24 25 26 27 29 30 32",
			[50] = "1 3 5 6 7 8 10 12 14 16 18 20 22 23 24 25 26 27 30 32",
			[51] = "1 3 6 8 10 12 14 16 18 20 22 24 26 27 30 32",
			[52] = "5 7 23 25",
			[53] = "10 12 20 22 30",
			[54] = "2 4 5 7 10 12 13 15 17 20 22 23 25 28 30 31",
			[55] = "2 4 5 7 13 15 17 23 25 28 31",
			[56] = "1 3 5 6 7 8 9 11 13 14 15 16 17 18 19 21 23 24 25 26 27 29 31 32",
			[57] = "1 2 3 4 5 6 7 8 9 11 13 14 15 16 17 18 19 21 23 24 25 26 27 28 29 31 32",
			[58] = "1 3 6 8 10 12 20 22 24 26 27 30",
			[59] = "1 3 6 8 9 10 11 12 19 20 21 22 24 26 27 29 30",
			[60] = "1 2 3 4 6 8 9 10 11 12 14 16 18 19 20 21 22 24 26 27 28 29 30 32",
			[61] = "2 4 6 8 9 11 14 16 18 19 21 24 26 28 29 32",
			[62] = "2 4 6 8 14 16 18 24 26 28 32",
			[63] = "6 8 14 16 18 24 26 32",
			[64] = "6 8 9 10 11 12 19 20 21 22 24 26 29 30",
			[65] = "2 4 9 10 11 12 19 20 21 22 28 29 30",
			[66] = "2 4 5 7 9 10 11 12 13 15 17 19 20 21 22 23 25 28 29 30 31"
		},
		Sequences = {
			["RAND"] = sequence()
				:Add( 1 ):Off( 1 ):Steady( 2, 2 ):Steady( 3, 2 ):Steady( 4, 2 ):Steady( 5, 2 )
				:Add( 6 ):Add( 7 ):Add( 8 ):Add( 4 ):Steady( 9, 2 ):Add( 10 )
				:Add( 11 ):Add( 12 ):Add( 13 ):Steady( 14, 2 ):Add( 15 ):Add( 16 )
				:Add( 17 ):Add( 18 ):Steady( 19, 5 ):Add( 20 ):Steady( 21, 2 ):Steady( 22, 4 )
				:Steady( 23, 3 ):Steady( 24, 3 ):Steady( 25, 3 ):Add( 26 ):Add( 27 ):Add( 28 )
				:Steady( 29, 2 ):Steady( 30, 3 ):Add( 31 ):Steady( 32, 3 ):Steady( 33, 2 ):Add( 34 )
				:Steady( 35, 2 ):Steady( 36, 2 ):Steady( 35, 2 ):Steady( 37, 3 ):Steady( 38, 2 ):Add( 39 )
				:Steady( 40, 3 ):Steady( 22, 3 ):Steady( 40, 4 ):Add( 28 ):Add( 41 ):Steady( 42, 4 )
				:Add( 43 ):Add( 41 ):Steady( 34, 3 ):Add( 44 ):Steady( 45, 2 ):Steady( 46, 3 )
				:Add( 47 ):Steady( 48, 2 ):Steady( 49, 3 ):Add( 50 ):Add( 51 ):Off( 1 )
				:Steady( 52, 3 ):Add( 5 ):Steady( 53, 2 ):Steady( 54, 3 ):Add( 55 ):Add( 1 )
				:Add( 33 ):Steady( 56, 2 ):Steady( 57, 3 ):Add( 18 ):Steady( 58, 2 ):Add( 59 )
				:Steady( 60, 2 ):Add( 61 ):Steady( 62, 2 ):Add( 63 ):Add( 64 ):Steady( 65, 2 )
				:Steady( 66, 3 ):Add( 55 )
				:SetTiming( 1/48 )
		}
	},
	RandW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 6 8 9 10 11 12 29 30",
			[2] = "[W] 2 4 6 8 9 11 29",
			[3] = "[W] 2 4 9 11 29",
			[4] = "[W] 2 4",
			[5] = "[W] 14 16 32",
			[6] = "[W] 5 7",
			[7] = "[W] 5 7 10 12 30",
			[8] = "[W] 10 12 30",
			[9] = "[W] 9 11 29",
			[10] = "[W] 9 11 13 15 29 31",
			[11] = "[W] 13 15 31",
			[12] = "[W] 2 4 13 15 31",
			[13] = "[W] 2 4 6 8",
			[14] = "[W] 1 2 3 4 6 8",
			[15] = "[W] 1 3 6 8",
			[16] = "[W] 1 3",
			[17] = "[W] 6 8",
			[18] = "[W] 5 7 9 10 11 12 29 30",
			[19] = "[W] 2 4 5 7 10 12 30",
			[20] = "[W] 2 4 5 7 10 12 14 16 30 32",
			[21] = "[W] 2 4 14 16 32",
			[22] = "[W] 1 3 9 11 29",
			[23] = "[W] 6 8 9 11 13 15 29 31",
			[24] = "[W] 6 8 13 15 31",
			[25] = "[W] 1 3 13 15 31",
			[26] = "[W] 1 3 5 7 10 12 30",
			[27] = "[W] 2 4 9 11 13 15 29 31",
			[28] = "[W] 1 3 6 8 14 16 32",
			[29] = "[W] 1 3 6 8 9 11 14 16 29 32",
			[30] = "[W] 5 7 13 15 31",
			[31] = "[W] 1 3 14 16 32",
			[32] = "[W] 6 8 14 16 32"
		},
		Sequences = {
			["RAND"] = sequence()
				:Off( 2 ):Steady( 1, 3 ):Off( 3 ):Steady( 2, 2 ):Add( 3 ):Steady( 4, 2 )
				:Off( 7 ):Steady( 5, 3 ):Off( 1 ):Steady( 6, 2 ):Steady( 7, 2 ):Add( 8 )
				:Off( 1 ):Steady( 9, 2 ):Steady( 10, 2 ):Steady( 11, 2 ):Add( 12 ):Add( 13 )
				:Steady( 14, 2 ):Add( 15 ):Steady( 16, 2 ):Off( 1 ):Steady( 17, 4 ):Off( 4 )
				:Steady( 7, 2 ):Steady( 9, 2 ):Steady( 18, 3 ):Off( 1 ):Add( 4 ):Add( 19 )
				:Steady( 20, 2 ):Add( 21 ):Steady( 5, 3 ):Off( 5 ):Steady( 17, 4 ):Off( 1 )
				:Steady( 22, 2 ):Steady( 23, 3 ):Add( 24 ):Add( 25 ):Add( 16 ):Off( 2 )
				:Steady( 7, 2 ):Steady( 16, 2 ):Steady( 26, 3 ):Off( 1 ):Add( 4 ):Add( 19 )
				:Steady( 7, 2 ):Off( 2 ):Steady( 4, 2 ):Off( 4 ):Steady( 12, 2 ):Steady( 27, 2 )
				:Add( 9 ):Off( 1 ):Steady( 28, 2 ):Steady( 29, 2 ):Add( 9 ):Off( 3 )
				:Steady( 8, 3 ):Off( 7 ):Steady( 30, 4 ):Off( 2 ):Steady( 16, 2 ):Steady( 31, 2 )
				:Add( 32 ):Add( 17 )
				:SetTiming( 1/48 )
		}
	},
	Assault = {
		Frames = {
			[1] = "ODD 29 31",
			[2] = "EVEN 30 32",
			[3] = "1 2 5 6 11 12 15 16 19 20 23 24 27 28 29 30",
			[4] = "3 4 7 8 9 10 13 14 17 18 21 22 25 26 31 32"
		},
		Sequences = {
			["ASSAULT"] = sequence()
				:Add( 1, 0, 1, 0, 1, 1, 0, 0, 2, 0, 2, 0, 2, 2, 0, 0 ):Do( 2 )
				:Add( 3, 0, 3, 0, 3, 3, 0, 0, 4, 0, 4, 0, 4, 4, 0, 0 ):Do( 2 )
				:SetTiming( 0.03625 )
		}
	},
	AssaultW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] FR_EVEN 30 32",
			[2] = "[W] FR_ODD 29 31",
			[3] = "[W] 3 4 7 8 9 10 13 14 31 32",
			[4] = "[W] 1 2 5 6 11 12 15 16 29 30"
		},
		Sequences = {
			["ASSAULT"] = sequence()
				:Add( 0, 1, 1, 1, 0, 0, 0, 0, 0, 2, 2, 2, 0, 0, 0, 0 ):Do( 2 )
				:Add( 0, 3, 3, 3, 0, 0, 0, 0, 0, 4, 4, 4, 0, 0, 0, 0 ):Do( 2 )
				:SetTiming( 0.03625 )
		}
	},
	Simul = {
		Frames = {
			[1] = "ODD EVEN 29 30 31 32"
		},
		Sequences = {
			["SIMUL"] = sequence()
				:Off( 20 ):Steady( 1, 14 )
				:Off( 20 ):TripleFlash( 1 ):Steady( 1, 12 )
				:Off( 17 ):TripleFlash( 1 ):Steady( 1, 12 )
				:Off( 17 ):Steady( 1, 14 )
				:SetTiming( 0.025 )
		}
	},
	SimulW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] FR_ODD FR_EVEN 29 30 31 32"
		},
		Sequences = {
			["SIMUL"] = sequence()
				:Off( 4 ):Steady( 1, 4 ):Off( 4 ):Steady( 1, 4 ):Off( 18 )
				:Off( 4 ):Steady( 1, 4 ):Off( 4 ):Steady( 1, 4 ):Off( 22 )
				:Off( 6 ):Steady( 1, 5 ):Off( 24 )
				:Off( 6 ):Steady( 1, 5 ):Off( 20 )
				:SetTiming( 0.025 )
		}
	},
	Blink = {
		Frames = {
			[1] = "1 3 5 8 10 12 14 15 17 20 22 23 25 27 29 32",
			[2] = "2 4 6 7 9 11 13 16 18 19 21 24 26 28 30 31"
		},
		Sequences = {
			["BLINK"] = sequence()
				:Steady( 1, 2 ):Steady( 2, 6 ):Steady( 1, 6 ):Steady( 2, 6 )
				:Steady( 1, 3 ):Off( 2 ):Steady( 1, 3 ):Off( 2 )
				:Steady( 2, 3 ):Off( 2 ):Steady( 2, 3 ):Steady( 1, 4 )
				:SetTiming( 0.025 )
		}
	},
	BlinkW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 1 3 5 8 10 12 14",
			[2] = "[W] 2 4 6 7 9 11 13",
			[3] = "[W] 1 3 5 8 10 12 14 29 32",
			[4] = "[W] 2 4 6 7 9 11 13 30 31"
		},
		Sequences = {
			["BLINK"] = sequence()
				:Add( 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 2, 2, 0, 0, 0, 0, 1, 1, 0, 0 )
				:Add(
					0, 0, 0, 4, 4, 4, 4, 4, 0, 0, 3, 3, 3, 3, 3, 0, 0, 0, 0, 0, 2, 2
				)
				:SetTiming( 0.025 )
		}
	},
	Firework = {
		Frames = {
			[1] = "3 7 11 15 19 23 27 29 31",
			[2] = "1 5 9 13 17 21 25",
			[3] = "2 6 10 14 18 22 26",
			[4] = "4 8 12 16 20 24 28 30 32"
		},
		Sequences = {
			["FIREWORK"] = sequence()
				:Off( 1 ):Steady( 1, 4 ):Off( 1 ):Steady( 2, 4 ):Off( 1 ):Steady( 1, 4 )
				:Off( 4 ):Steady( 3, 4 ):Off( 1 ):Steady( 4, 4 ):Off( 1 ):Steady( 3, 4 ):Off( 1 ):Steady( 4, 4 )
				:Off( 4 ):Steady( 2, 4 )
				:SetTiming( 0.025 )
		}
	},
	FireworkW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 1 5 9 13",
			[2] = "[W] 3 7 11 15 29 31",
			[3] = "[W] 4 8 12 16 30 32",
			[4] = "[W] 2 6 10 14"
		},
		Sequences = {
			["FIREWORK"] = sequence()
				:Off( 1 ):Steady( 1, 4 ):Off( 1 ):Steady( 2, 4 ):Off( 1 ):Steady( 1, 4 )
				:Off( 4 ):Steady( 3, 4 ):Off( 1 ):Steady( 4, 4 ):Off( 1 ):Steady( 3, 4 ):Off( 1 ):Steady( 4, 4 )
				:Off( 4 ):Steady( 2, 4 )
				:SetTiming( 0.025 )
		}
	},
	Protect = {
		Frames = {
			[1] = "3 4 7 8 9 10 13 14 17 18 21 22 25 26 31 32",
			[2] = "1 2 5 6 11 12 15 16 19 20 23 24 27 28 29 30"
		},
		Sequences = {
			["PROTECT"] = sequence():Off( 1 ):Steady( 1, 7 ):Off( 1 ):Steady( 2, 7 ):SetTiming( 0.05 )
		}
	},
	ProtectW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 1 2 5 6 11 12 15 16 29 30",
			[2] = "[W] 3 4 7 8 9 10 13 14 31 32"
		},
		Sequences = {
			["PROTECT"] = sequence():Off( 1 ):Steady( 1, 7 ):Off( 1 ):Steady( 2, 7 ):SetTiming( 0.05 )
		}
	},
	Stasis = {
		Frames = {
			[1] = "2 3 6 7 10 11 14 15 18 19 22 23 26 27 29 32",
			[2] = "1 4 5 8 9 12 13 16 17 20 21 24 25 28 30 31"
		},
		Sequences = {
			["STASIS"] = sequence()
				:Off( 1 ):Steady( 1, 27 ):Add( 0, 1, 0, 1, 0 ):Steady( 1, 27 )
				:Add( 0, 2, 2, 2, 2, 2, 0, 1, 1, 1, 1, 1 ):Do( 4 )
				:Off( 1 ):Steady( 2, 27 ):Add( 0, 2, 0, 2, 0 ):Steady( 2, 27 )
				:Add( 0, 1, 1, 1, 1, 1, 0, 2, 2, 2, 2, 2 ):Do( 4 )
				:SetTiming( 1/36 )
		}
	},
	StasisW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 1 4 5 8 9 12 13 16 30 31",
			[2] = "[W] 2 3 6 7 10 11 14 15 29 32"
		},
		Sequences = {
			["STASIS"] = sequence()
				:Off( 28 ):Add( 1, 0, 1, 0, 1 ):Off( 27 )
				:Off( 7 ):Steady( 1, 5 ):Off( 25 ):Steady( 2, 5 ):Off( 6 )
				:Off( 28 ):Add( 2, 0, 2, 0, 2 ):Off( 27 )
				:Off( 7 ):Steady( 2, 5 ):Off( 25 ):Steady( 1, 5 ):Off( 6 )
				:SetTiming( 1/36 )
		}
	},
	Tension = {
		Frames = {
			[1] = "ODD 29 31",
			[2] = "EVEN 30 32",
			[3] = "7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 29 30 31 32",
			[4] = "1 2 3 4 5 6 25 26 27 28"
		},
		Sequences = {
			["TENSION"] = sequence()
				:Off( 2 ):Steady( 1, 4 ):Off( 2 ):Steady( 1, 3 ):Off( 3 ):Steady( 1, 3 )
				:Off( 5 ):Steady( 2, 4 ):Off( 3 ):Steady( 2, 3 ):Off( 2 ):Steady( 2, 4 )
				:Off( 3 ):Steady( 2, 3 ):Off( 5 ):Steady( 1, 3 ):Off( 3 ):Steady( 1, 3 )
				:Off( 3 ):Steady( 1, 4 ):Off( 2 ):Steady( 1, 4 ):Off( 4 ):Steady( 2, 4 )
				:Off( 2 ):Steady( 2, 4 ):Off( 2 ):Steady( 2, 4 ):Off( 3 ):Steady( 2, 3 )
				:Off( 4 ):Steady( 1, 5 ):Off( 2 ):Steady( 1, 3 ):Off( 3 ):Steady( 1, 4 )
				:Off( 1 ):Steady( 1, 4 ):Off( 5 ):Steady( 2, 4 ):Off( 2 ):Steady( 2, 4 )
				:Off( 3 ):Steady( 2, 3 ):Off( 2 ):Steady( 2, 4 ):Off( 5 ):Steady( 3, 4 )
				:Off( 1 ):Steady( 4, 4 ):Off( 1 ):Steady( 3, 4 ):Off( 1 ):Steady( 4, 4 )
				:Off( 1 ):Steady( 3, 4 ):Off( 1 ):Steady( 4, 4 ):Off( 1 ):Steady( 3, 4 )
				:Off( 1 ):Steady( 4, 4 ):Off( 1 ):Steady( 1, 4 ):Off( 1 ):Steady( 2, 4 )
				:Off( 1 ):Steady( 1, 5 ):Off( 1 ):Steady( 2, 3 ):Off( 1 ):Steady( 1, 5 )
				:Off( 1 ):Steady( 2, 4 ):Off( 1 ):Steady( 1, 4 ):Off( 1 ):Steady( 2, 5 )
				:Steady( 1, 4 )
				:SetTiming( 0.0226 )
		}
	},
	TensionW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] FR_EVEN 30 32",
			[2] = "[W] FR_ODD 29 31",
			[3] = "[W] 1 3 5",
			[4] = "[W] 8 10 12 14 16 30 32",
			[5] = "[W] 2 4 6",
			[6] = "[W] 7 9 11 13 15 29 31"
		},
		Sequences = {
			["TENSION"] = sequence()
				:Steady( 1, 14 ):Off( 12 ):Steady( 2, 15 ):Off( 11 ):Steady( 1, 15 ):Off( 12 )
				:Steady( 2, 15 ):Off( 12 ):Steady( 1, 13 ):Off( 13 ):Steady( 2, 14 ):Off( 9 )
				:Steady( 3, 4 ):Off( 1 ):Steady( 4, 4 ):Off( 1 ):Steady( 5, 4 ):Off( 1 )
				:Steady( 6, 4 ):Off( 1 ):Steady( 3, 4 ):Off( 1 ):Steady( 4, 4 ):Off( 1 )
				:Steady( 5, 4 ):Off( 1 ):Steady( 6, 4 ):Off( 11 ):Steady( 1, 5 ):Off( 11 )
				:Steady( 2, 4 ):Off( 15 )
				:SetTiming( 0.0226 )
		}
	},
	Blitz = {
		Frames = {
			[1] = "ODD 29 31",
			[2] = "EVEN 30 32"
		},
		Sequences = {
			["BLITZ"] = sequence():Add( 1, 0, 1, 0, 1, 0, 2, 0, 2, 0, 2, 0, 2, 0, 1, 0 ):SetTiming( 0.05 )
		}
	},
	BlitzW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 2 4 8 12 30 32",
			[2] = "[W] 6 10 14",
			[3] = "[W] 4 16",
			[4] = "[W] 1 3 7 11 29 31",
			[5] = "[W] 5 9 13",
			[6] = "[W] 3 15"
		},
		Sequences = {
			["BLITZ"] = sequence():Add( 1, 2, 2, 3, 3, 0, 0, 4, 4, 5, 5, 6, 6, 0, 0, 1 ):SetTiming( 0.05 )
		}
	},
	Newton = {
		Frames = {
			[1] = "1 2 3 4 5 6 7 8 23 24 25 26 27 28",
			[2] = "1 3 5 7 10 12 14 16 18 20 22 23 25 27 30 32",
			[3] = "2 4 6 8 9 11 13 15 17 19 21 24 26 28 29 31"
		},
		Sequences = {
			["NEWTON"] = sequence():Add( 1, 0, 1, 0, 1 ):Steady( 2, 5 ):Add( 1, 0, 1, 0, 1 ):Steady( 3, 5 ):SetTiming( 0.04 )
		}
	},
	NewtonW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 9 10 11 12 13 14 15 16 29 30 31 32"
		},
		Sequences = {
			["NEWTON"] = sequence():Add( 0, 1, 0, 1, 0, 0, 0, 0, 0, 0 ):Do( 2 ):SetTiming( 0.04 )
		}
	},
	Shift = {
		Frames = {
			[1] = "1 3 5 7 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 25 27 29 30 31 32",
			[2] = "1 3 5 7 23 25 27",
			[3] = "2 4 6 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 24 26 28 29 30 31 32",
			[4] = "2 4 6 8 24 26 28",
			[5] = "1 2 3 4 5 6 7 8 9 11 13 15 17 19 21 23 24 25 26 27 28 29 31",
			[6] = "9 11 13 15 17 19 21 29 31",
			[7] = "1 2 3 4 5 6 7 8 10 12 14 16 18 20 22 23 24 25 26 27 28 30 32",
			[8] = "10 12 14 16 18 20 22 30 32"
		},
		Sequences = {
			["SHIFT"] = sequence()
				:Add(
					1, 1, 2, 1, 1, 2, 3, 3, 4, 4, 4, 4, 2, 2, 2, 2,
					1, 1, 4, 3, 3, 4, 3, 3, 2, 2, 2, 2, 2, 2, 4, 4,
					3, 3, 4, 3, 1, 2, 1, 1, 2, 2, 4, 4, 4, 4, 4, 4,
					1, 1, 2, 1, 1, 2, 3, 3, 4, 4, 4, 4, 0, 0, 0, 0,
					5, 5, 6, 5, 5, 6, 7, 7, 8, 8, 8, 8, 6, 6, 6, 6,
					5, 5, 8, 7, 7, 8, 7, 7, 6, 6, 6, 6, 6, 6, 8, 8,
					7, 7, 8, 7, 5, 6, 5, 5, 6, 6, 8, 8, 8, 8, 8, 8,
					5, 5, 6, 5, 5, 6, 7, 7, 8, 8, 8, 8, 0, 0, 0, 0
				)
				:SetTiming( 1/24 )
		}
	},
	ShiftW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 2 4 6 8",
			[2] = "[W] 1 3 5 7",
			[3] = "[W] 10 12 14 16 30 32",
			[4] = "[W] 9 11 13 15 29 31"
		},
		Sequences = {
			["SHIFT"] = sequence()
				:Add(
					1, 1, 0, 1, 1, 0, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0,
					1, 1, 0, 2, 2, 0, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0,
					2, 2, 0, 2, 1, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0,
					1, 1, 0, 1, 1, 0, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0,
					3, 3, 0, 3, 3, 0, 4, 4, 0, 0, 0, 0, 0, 0, 0, 0,
					3, 3, 0, 4, 4, 0, 4, 4, 0, 0, 0, 0, 0, 0, 0, 0,
					4, 4, 0, 4, 3, 0, 3, 3, 0, 0, 0, 0, 0, 0, 0, 0,
					3, 3, 0, 3, 3, 0, 4, 4, 0, 0, 0, 0, 0, 0, 0, 0
				)
				:SetTiming( 1/24 )
		}
	},
	Collapse = {
		Frames = {
			[1] = "1 2 3 4 5 6 7 8 23 24 25 26 27 28",
			[2] = "2 3 4 5 27 28",
			[3] = "1 2 3 4 5 6 7 8 9 10 11 12 19 20 21 22 23 24 25 26 27 28 29 30",
			[4] = "ODD EVEN 29 30 31 32",
			[5] = "1 2 3 4 5 6 7 8 10 12 13 14 15 16 17 18 20 22 23 24 25 26 27 28 30 31 32",
			[6] = "1 2 3 4 5 6 7 8 9 11 13 14 15 16 17 18 19 21 23 24 25 26 27 28 29 31 32",
			[7] = "1 2 4 6 7 8 10 12 13 14 15 16 17 18 20 22 23 24 25 26 28 30 31 32",
			[8] = "1 2 3 4 5 7 13 14 15 16 17 18 23 25 27 28 31 32",
			[9] = "1 6 7 8 13 14 15 16 17 18 23 24 25 26 31 32",
			[10] = "1 2 4 7 13 14 15 16 17 18 23 25 28 31 32",
			[11] = "1 7 14 16 18 23 25 32",
			[12] = "1 7 13 15 17 23 25 31",
			[13] = "14 16 18 32",
			[14] = "1 7 23 25"
		},
		Sequences = {
			["COLLAPSE"] = sequence():Add( 1, 2, 1, 3, 1, 3 ):Steady( 4, 4 ):Sequential( 5, 14 ):Add( 0, 2 ):SetTiming( 0.075 )
		}
	},
	CollapseW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 9 10 11 12 29 30",
			[2] = "[W] 1 6 7 8 13 14 15 16 31 32",
			[3] = "[W] 13 14 15 16 31 32",
			[4] = "[W] 9 11 29",
			[5] = "[W] 10 12 30",
			[6] = "[W] 3 5 10 12 30",
			[7] = "[W] 6 8",
			[8] = "[W] 3 5 9 11 29",
			[9] = "[W] 2 4 10 12 13 15 30 31"
		},
		Sequences = {
			["COLLAPSE"] = sequence():Add( 1, 2, 1, 3, 1, 3 ):Off( 7 ):Add( 4, 5, 4, 6, 7, 8, 9, 0, 3 ):SetTiming( 0.075 )
		}
	},
	Progressive = {
		Frames = {
			[1] = "EVEN 31 32",
			[2] = "ODD 29 30"
		},
		Sequences = {
			["PROGRESSIVE"] = sequence()
				:Steady( 1, 13 ):Steady( 2, 12 ):Steady( 1, 11 ):Steady( 2, 10 )
				:Steady( 1, 9 ):Steady( 2, 8 ):Steady( 1, 8 ):Steady( 2, 7 )
				:Steady( 1, 7 ):Steady( 2, 6 ):Steady( 1, 6 ):Steady( 2, 6 )
				:Steady( 1, 5 ):Steady( 2, 4 ):Steady( 1, 4 ):Steady( 2, 4 )
				:Steady( 1, 4 ):Steady( 2, 4 ):Steady( 1, 3 ):Steady( 2, 2 )
				:Steady( 1, 2 ):Steady( 2, 2 ):Steady( 1, 2 ):Steady( 2, 2 )
				:Steady( 1, 2 ):Steady( 2, 2 ):Steady( 1, 2 ):Steady( 2, 2 )
				:Steady( 1, 2 ):Steady( 2, 2 ):Steady( 1, 3 ):Steady( 2, 3 )
				:Steady( 1, 3 ):Steady( 2, 4 ):Steady( 1, 4 ):Steady( 2, 4 )
				:Steady( 1, 5 ):Steady( 2, 5 ):Steady( 1, 6 ):Steady( 2, 6 )
				:Steady( 1, 7 ):Steady( 2, 7 ):Steady( 1, 7 ):Steady( 2, 7 )
				:Steady( 1, 8 ):Steady( 2, 9 ):Steady( 1, 10 ):Steady( 2, 11 )
				:Steady( 1, 12 ):Steady( 2, 13 ):Steady( 1, 14 ):Steady( 2, 14 )
				:SetTiming( 0.025 )
		}
	},
	ProgressiveW = {
		Off = "PASS",
		Frames = {
			[1] = "[W] 9 11 13 15",
			[2] = "[W] 2 4 6 8",
			[3] = "[W] 1 3 5 7",
			[4] = "[W] 10 12 14 16",
			[5] = "[W] 9 11 13 15 29 30",
			[6] = "[W] 2 4 6 8 31 32",
			[7] = "[W] 1 3 5 7 29 30",
			[8] = "[W] 10 12 14 16 31 32"
		},
		Sequences = {
			["PROGRESSIVE"] = sequence()
				:Steady( 1, 13 ):Steady( 2, 12 ):Steady( 7, 11 ):Steady( 4, 10 )
				:Steady( 1, 9 ):Steady( 6, 8 ):Steady( 3, 8 ):Steady( 4, 7 )
				:Steady( 5, 7 ):Steady( 2, 6 ):Steady( 3, 6 ):Steady( 8, 6 )
				:Steady( 1, 5 ):Steady( 2, 4 ):Steady( 7, 4 ):Steady( 4, 4 )
				:Steady( 1, 4 ):Steady( 6, 4 ):Steady( 3, 3 ):Steady( 4, 2 )
				:Steady( 5, 2 ):Steady( 2, 2 ):Steady( 3, 2 ):Steady( 8, 2 )
				:Steady( 1, 2 ):Steady( 2, 2 ):Steady( 7, 2 ):Steady( 4, 2 )
				:Steady( 1, 2 ):Steady( 6, 2 ):Steady( 3, 3 ):Steady( 4, 3 )
				:Steady( 5, 3 ):Steady( 2, 4 ):Steady( 3, 4 ):Steady( 8, 4 )
				:Steady( 1, 5 ):Steady( 2, 5 ):Steady( 7, 6 ):Steady( 4, 6 )
				:Steady( 1, 7 ):Steady( 6, 7 ):Steady( 3, 7 ):Steady( 4, 7 )
				:Steady( 5, 8 ):Steady( 2, 9 ):Steady( 3, 10 ):Steady( 8, 11 )
				:Steady( 1, 12 ):Steady( 2, 13 ):Steady( 7, 14 ):Steady( 8, 14 )
				:SetTiming( 0.025 )
		}
	},
	-- Amber layers of the prebuilt patterns below. PASS leaves every other light as it is.
	["PursuitA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 21 23 25 27",
			[2] = "[A] 22 24 26 28",
			[3] = "[A] 22 26",
			[4] = "[A] 23 27",
			[5] = "[A] 24 28",
			[6] = "[A] 21 25",
		},
		Sequences = {
			["PURSUIT"] = sequence()
				:Off( 14 ):Steady( 1, 5 ):Add( 0, 0 ):Steady( 2, 5 )
				:Add( 3, 0, 3, 0, 4, 0, 4, 5, 0, 5, 0, 6, 0, 6 )
				:Add( 3, 0, 3, 5, 0, 5, 4, 0, 4, 6, 0, 6 ):Off( 4 ):Add( 1, 1, 2, 2 ):Off( 4 )
				:Add( 1, 1, 2, 2, 3, 3, 5, 5, 4, 4, 6, 6, 3, 3 )
				:Add( 5, 5, 4, 4, 6, 6, 3, 3, 5, 5, 4, 4, 6, 6 ):Add( 3, 3, 5, 5, 4, 4, 6, 6 )
				:SetTiming( 0.05 )
		}
	},
	["SplitFlashA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 22",
			[2] = "[A] 21",
			[3] = "[A] 21 22",
		},
		Sequences = {
			["SPLITFLASH"] = sequence()
				:Add( 1, 0 ):Steady( 2, 5 ):Add( 3 ):Off( 6 ):Add( 2 ):Off( 8 ):Steady( 1, 5 )
				:SetTiming( 0.05 )
		}
	},
	["SweepA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 27 28",
			[2] = "[A] 25 26 27 28",
			[3] = "[A] 23 24 25 26 27 28",
			[4] = "[A] 21 22 23 24 25 26 27 28",
			[5] = "[A] 23 24 25 26",
			[6] = "[A] 21 22 23 24",
			[7] = "[A] 21 22",
		},
		Sequences = {
			["SWEEP"] = sequence()
				:Add( 1, 1, 2, 2, 3, 3, 4, 4, 3, 3, 5, 6, 6, 7 ):Off( 14 )
				:SetTiming( 3/140 )
		}
	},
	["PingPongA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 22 24 26 28",
			[2] = "[A] 21 23 25 27",
		},
		Sequences = {
			["PINGPONG"] = sequence()
				:Steady( 1, 8 ):Off( 16 ):Steady( 2, 8 )
				:SetTiming( 0.05 )
		}
	},
	["BreakoutA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 22 23 26 27",
			[2] = "[A] 21 24 25 28",
			[3] = "[A] 21 23",
			[4] = "[A] 26 28",
			[5] = "[A] 22 24 25 27",
		},
		Sequences = {
			["BREAKOUT"] = sequence()
				:Steady( 1, 3 ):Steady( 2, 3 ):Off( 6 ):Steady( 1, 3 ):Steady( 2, 3 ):Off( 6 )
				:Steady( 1, 3 ):Add( 3, 0, 4, 5, 3, 0, 4, 5, 3, 0, 4, 5, 3, 0 )
				:SetTiming( 0.05 )
		}
	},
	["ZigzagA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 21",
			[2] = "[A] 21 23",
			[3] = "[A] 23 25",
			[4] = "[A] 25 27",
			[5] = "[A] 27 28",
			[6] = "[A] 26 28",
			[7] = "[A] 24 26",
			[8] = "[A] 22 24",
			[9] = "[A] 22",
		},
		Sequences = {
			["ZIGZAG"] = sequence()
				:Off( 9 ):Add( 1, 2, 3, 4, 5, 6, 7, 8, 9 )
				:SetTiming( 1/18 )
		}
	},
	["FragmentedA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 21 24 25 26",
			[2] = "[A] 27 28",
			[3] = "[A] 25 26 27",
			[4] = "[A] 22 23 25 26",
			[5] = "[A] 24 27 28",
			[6] = "[A] 23 28",
			[7] = "[A] 22 24 28",
			[8] = "[A] 21 27",
			[9] = "[A] 22 25 26",
			[10] = "[A] 22 25 26 28",
			[11] = "[A] 28",
			[12] = "[A] 22",
			[13] = "[A] 21 22 25",
			[14] = "[A] 21 27 28",
			[15] = "[A] 27",
			[16] = "[A] 21 25 26",
			[17] = "[A] 22 24",
			[18] = "[A] 21 22 27 28",
		},
		Sequences = {
			["FRAGMENTED"] = sequence()
				:Add( 1, 1, 2, 0, 0, 3 ):Steady( 4, 3 ):Add( 5, 5, 6 ):Steady( 7, 4 ):Steady( 8, 4 )
				:Add( 9, 9, 10, 10, 11, 11, 12, 13, 13, 14, 14 ):Steady( 15, 3 ):Add( 16 )
				:Steady( 17, 5 ):Add( 18, 18 )
				:SetTiming( 0.025 )
		}
	},
	["ScanA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 23 25 27",
			[2] = "[A] 21 23 27",
			[3] = "[A] 27 28",
			[4] = "[A] 24 26 28",
			[5] = "[A] 22 24 28",
			[6] = "[A] 21 22",
			[7] = "[A] 23 24 25 26",
		},
		Sequences = {
			["SCAN"] = sequence()
				:Add( 0, 0, 1, 0, 2, 3, 0, 3, 4, 0, 5 ):Off( 3 ):Add( 6, 7, 6, 0 )
				:SetTiming( 0.05 )
		}
	},
	["TwoStepA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 21 24 25 28",
			[2] = "[A] 22 23 26 27",
		},
		Sequences = {
			["TWOSTEP"] = sequence()
				:Steady( 1, 8 ):Steady( 2, 8 ):Steady( 1, 8 ):Steady( 2, 8 ):Steady( 1, 8 )
				:Steady( 2, 8 ):Off( 24 )
				:SetTiming( 0.025 )
		}
	},
	["SequenceA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 21 23 25 27",
			[2] = "[A] 22 24 26 28",
			[3] = "[A] 24 26 28",
			[4] = "[A] 23 25 27",
			[5] = "[A] 21",
			[6] = "[A] 22",
		},
		Sequences = {
			["SEQUENCE"] = sequence()
				:Steady( 1, 13 ):Off( 3 ):Steady( 2, 13 ):Off( 3 ):Steady( 1, 13 ):Off( 3 )
				:Steady( 2, 13 ):Off( 67 ):Steady( 3, 13 ):Off( 3 ):Steady( 4, 13 ):Off( 3 )
				:Steady( 5, 13 ):Off( 3 ):Steady( 6, 13 ):Off( 3 )
				:SetTiming( 0.025 )
		}
	},
	["ColorBurstA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 27",
			[2] = "[A] 23 25 27",
			[3] = "[A] 21 23 25",
			[4] = "[A] 21",
			[5] = "[A] 28",
			[6] = "[A] 24 26 28",
			[7] = "[A] 22 24 26",
			[8] = "[A] 22",
			[9] = "[A] 21 23 25 27",
			[10] = "[A] 22 24 26 28",
			[11] = "[A] 24 26",
			[12] = "[A] 23 25",
			[13] = "[A] 22 28",
			[14] = "[A] 21 27",
		},
		Sequences = {
			["COLORBURST"] = sequence()
				:Off( 6 ):Add( 1, 1, 2, 2, 3, 3, 4, 4 ):Off( 8 ):Add( 5, 5, 6, 6, 7 ):Steady( 8, 3 )
				:Add( 0, 0, 9, 0, 9, 0, 9, 0, 3, 3, 4, 1, 4, 1 )
				:Add( 2, 2, 9, 9, 10, 0, 10, 0, 10, 0, 7, 7 ):Steady( 8, 3 ):Add( 5 ):Steady( 6, 3 )
				:Add( 10 ):Steady( 5, 3 ):Add( 0 ):Steady( 1, 3 ):Add( 0 ):Steady( 11, 3 ):Add( 0 )
				:Steady( 12, 3 ):Add( 0 ):Steady( 8, 3 ):Add( 0 ):Steady( 4, 3 ):Off( 9 )
				:Add( 9, 0, 9, 0, 9, 0, 3, 3, 4, 4, 1 ):Steady( 2, 3 )
				:Add( 9, 9, 10, 0, 10, 0, 10, 0, 7, 7, 8, 8, 0, 0 ):Steady( 6, 3 ):Add( 10 )
				:Off( 6 ):Add( 1, 1, 2, 12, 3 ):Steady( 4, 3 ):Off( 8 )
				:Add( 5, 5, 6, 6, 7, 8, 8, 0, 8, 0 ):Steady( 7, 3 ):Add( 0 ):Steady( 3, 3 ):Add( 0 )
				:Steady( 13, 3 ):Add( 0 ):Steady( 14, 3 ):Add( 0 ):Steady( 6, 3 ):Add( 0 )
				:Steady( 2, 3 ):Add( 0 ):Steady( 10, 3 ):Add( 0 ):Steady( 9, 3 ):Add( 0 )
				:SetTiming( 0.025 )
		}
	},
	["StormA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 21 23 25 27",
			[2] = "[A] 21 22 23 24 25 26 27 28",
			[3] = "[A] 22 24 26 28",
			[4] = "[A] 23 24 25 26 27 28",
			[5] = "[A] 21 22",
			[6] = "[A] 27 28",
			[7] = "[A] 21 22 23 24 25 26",
			[8] = "[A] 21 24 26 28",
			[9] = "[A] 22 23 25 27",
		},
		Sequences = {
			["STORM"] = sequence()
				:Off( 20 ):Add( 1, 1, 0, 0, 2, 2, 0, 0, 3, 3, 1, 1, 0, 0 ):Add( 2, 2, 0, 0, 3, 3 )
				:Off( 20 ):Steady( 4, 9 ):Steady( 5, 9 ):Off( 22 ):Steady( 4, 9 ):Steady( 5, 9 )
				:Add( 0, 0, 6, 0, 7 ):Off( 7 ):Add( 7, 0, 6, 0, 2, 2 ):Off( 4 ):Add( 6, 0, 7 )
				:Off( 7 ):Add( 7, 0, 6, 0, 2, 2 ):Off( 24 )
				:Add( 8, 0, 0, 8, 0, 0, 8, 0, 0, 8, 9, 0, 0, 9 ):Add( 0, 0, 9, 0, 0, 9 ):Off( 20 )
				:Add( 8, 0, 0, 8, 0, 0, 8, 0, 0, 8, 9, 0, 0, 9 ):Add( 0, 0, 9, 0, 0, 9 )
				:SetTiming( 1/30 )
		}
	},
	["MixupA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 21 23 25 27",
			[2] = "[A] 22 24 26 28",
			[3] = "[A] 21 23 26 28",
			[4] = "[A] 22 24 25 27",
			[5] = "[A] 21 24 25 28",
			[6] = "[A] 22 23 26 27",
		},
		Sequences = {
			["MIXUP"] = sequence()
				:Off( 32 ):Steady( 1, 13 ):Off( 3 ):Steady( 2, 13 ):Off( 35 ):Steady( 1, 13 )
				:Off( 3 ):Steady( 2, 13 ):Off( 35 ):Add( 3, 0, 3, 0, 3, 0 ):Steady( 3, 10 )
				:Add( 4, 0, 4, 0, 4, 0 ):Steady( 4, 10 ):Off( 16 ):Add( 4, 0, 4, 0, 4, 0 )
				:Steady( 4, 10 ):Add( 3, 0, 3, 0, 3, 0 ):Steady( 3, 10 ):Off( 48 ):Steady( 1, 3 )
				:Add( 0, 0 ):Steady( 1, 11 ):Steady( 2, 3 ):Add( 0, 0 ):Steady( 2, 11 ):Off( 32 )
				:Steady( 1, 3 ):Add( 0, 0 ):Steady( 1, 11 ):Steady( 2, 3 ):Add( 0, 0 )
				:Steady( 2, 11 ):Off( 32 ):Add( 5, 5, 0, 5, 5, 0 ):Steady( 5, 10 )
				:Add( 6, 6, 0, 6, 6, 0 ):Steady( 6, 10 ):Off( 16 ):Add( 6, 6, 0, 6, 6, 0 )
				:Steady( 6, 10 ):Add( 5, 5, 0, 5, 5, 0 ):Steady( 5, 10 ):Off( 16 )
				:SetTiming( 0.025 )
		}
	},
	["S240A"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 22 23 26 27",
			[2] = "[A] 21 24 25 28",
			[3] = "[A] 21 23 26 28",
			[4] = "[A] 22 24 25 27",
		},
		Sequences = {
			["S240"] = sequence()
				:Off( 32 ):Add( 1, 0, 1, 1, 0, 1, 1, 0 ):Steady( 1, 8 )
				:Add( 2, 0, 2, 2, 0, 2, 2, 0 ):Steady( 2, 8 ):Off( 32 ):Steady( 3, 5 ):Add( 0 )
				:Steady( 3, 8 ):Steady( 4, 5 ):Add( 0 ):Steady( 4, 8 ):Off( 4 )
				:SetTiming( 1/48 )
		}
	},
	["RandA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 28",
			[2] = "[A] 23 25 27",
			[3] = "[A] 27",
			[4] = "[A] 22 23 25",
			[5] = "[A] 22 23 25 27",
			[6] = "[A] 22 27",
			[7] = "[A] 21 23 25",
			[8] = "[A] 21 22 23 25 27",
			[9] = "[A] 21 22 27",
			[10] = "[A] 21 22 27 28",
			[11] = "[A] 21 22 28",
			[12] = "[A] 21 28",
			[13] = "[A] 21 27 28",
			[14] = "[A] 27 28",
			[15] = "[A] 23 25",
			[16] = "[A] 24 26",
			[17] = "[A] 21 24 26",
			[18] = "[A] 21 22 24 26",
			[19] = "[A] 21 22",
			[20] = "[A] 22",
			[21] = "[A] 22 28",
			[22] = "[A] 21 24 26 28",
			[23] = "[A] 24 26 28",
			[24] = "[A] 21 23 25 28",
			[25] = "[A] 23 25 28",
		},
		Sequences = {
			["RAND"] = sequence()
				:Add( 1, 0 ):Steady( 2, 4 ):Add( 3, 3, 4, 4, 5, 5, 6, 3 ):Steady( 7, 3 )
				:Add( 8, 8, 9, 10, 10, 11, 12, 13 ):Steady( 14, 6 ):Add( 0 ):Steady( 15, 16 )
				:Add( 0, 0 ):Steady( 16, 9 ):Add( 0, 0, 16 ):Steady( 17, 6 ):Steady( 18, 3 )
				:Add( 19, 19 ):Steady( 20, 11 ):Off( 14 ):Steady( 3, 6 ):Steady( 6, 5 ):Off( 4 )
				:Steady( 20, 3 ):Steady( 21, 3 ):Add( 1, 1, 0, 17, 17 ):Steady( 22, 3 )
				:Add( 23, 16, 16, 17 ):Steady( 22, 3 ):Add( 23, 23, 16, 17, 12, 12 ):Steady( 24, 3 )
				:Add( 25 )
				:SetTiming( 1/48 )
		}
	},
	["AssaultA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 23 24 27 28",
			[2] = "[A] 21 22 25 26",
		},
		Sequences = {
			["ASSAULT"] = sequence()
				:Off( 32 ):Add( 1, 0, 1, 0, 1, 1, 0, 0, 2, 0, 2, 0, 2, 2 )
				:Add( 0, 0, 1, 0, 1, 0, 1, 1, 0, 0, 2, 0, 2, 0 ):Add( 2, 2, 0, 0 )
				:SetTiming( 0.03625 )
		}
	},
	["SimulA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 21 22 23 24 25 26 27 28",
		},
		Sequences = {
			["SIMUL"] = sequence()
				:Off( 20 ):Steady( 1, 14 ):Off( 55 ):Add( 1, 0, 1, 0, 1, 0 ):Steady( 1, 12 )
				:Off( 31 )
				:SetTiming( 0.025 )
		}
	},
	["BlinkA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 22 23 25 27",
			[2] = "[A] 21 24 26 28",
		},
		Sequences = {
			["BLINK"] = sequence()
				:Add( 1, 1 ):Steady( 2, 6 ):Off( 12 ):Steady( 1, 3 ):Add( 0, 0 ):Steady( 1, 3 )
				:Add( 0, 0 ):Steady( 2, 3 ):Add( 0, 0 ):Steady( 2, 3 ):Off( 12 ):Steady( 1, 6 )
				:Steady( 2, 6 ):Off( 18 ):Steady( 1, 4 )
				:SetTiming( 0.025 )
		}
	},
	["RevolutionA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 21",
			[2] = "[A] 21 23",
			[3] = "[A] 21 23 25",
			[4] = "[A] 23 25 27",
			[5] = "[A] 25 27 28",
			[6] = "[A] 26 27 28",
			[7] = "[A] 24 26 28",
			[8] = "[A] 22 24 26",
			[9] = "[A] 22 24",
			[10] = "[A] 22",
		},
		Sequences = {
			["REVOLUTION"] = sequence()
				:Off( 24 ):Add( 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 ):Off( 4 )
				:Add( 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 ):Off( 3 )
				:SetTiming( 1.8/51 )
		}
	},
	["FireworkA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 21 25",
			[2] = "[A] 23 27",
			[3] = "[A] 22 26",
			[4] = "[A] 24 28",
		},
		Sequences = {
			["FIREWORK"] = sequence()
				:Off( 6 ):Steady( 1, 4 ):Add( 0 ):Steady( 2, 4 ):Off( 14 ):Steady( 3, 4 ):Add( 0 )
				:Steady( 4, 4 ):Off( 8 )
				:SetTiming( 0.025 )
		}
	},
	["ProtectA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 21 22 25 26",
			[2] = "[A] 23 24 27 28",
		},
		Sequences = {
			["PROTECT"] = sequence()
				:Add( 0 ):Steady( 1, 7 ):Off( 17 ):Steady( 2, 7 )
				:SetTiming( 0.05 )
		}
	},
	["StasisA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 21 24 25 28",
			[2] = "[A] 22 23 26 27",
		},
		Sequences = {
			["STASIS"] = sequence()
				:Off( 61 ):Steady( 1, 5 ):Add( 0 ):Steady( 2, 5 ):Off( 13 ):Steady( 1, 5 ):Add( 0 )
				:Steady( 2, 5 ):Off( 13 ):Steady( 1, 27 ):Add( 0, 1, 0, 1, 0 ):Steady( 1, 27 )
				:Off( 13 ):Steady( 2, 5 ):Add( 0 ):Steady( 1, 5 ):Off( 13 ):Steady( 2, 5 ):Add( 0 )
				:Steady( 1, 5 )
				:SetTiming( 1/36 )
		}
	},
	["TensionA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 21 23 25 27",
			[2] = "[A] 22 24 26 28",
			[3] = "[A] 21 22 23 24",
			[4] = "[A] 25 26 27 28",
		},
		Sequences = {
			["TENSION"] = sequence()
				:Add( 0, 0 ):Steady( 1, 4 ):Add( 0, 0 ):Steady( 1, 3 ):Off( 3 ):Steady( 1, 3 )
				:Off( 5 ):Steady( 2, 4 ):Off( 3 ):Steady( 2, 3 ):Add( 0, 0 ):Steady( 2, 4 ):Off( 3 )
				:Steady( 2, 3 ):Off( 121 ):Steady( 3, 4 ):Add( 0 ):Steady( 4, 4 ):Off( 11 )
				:Steady( 3, 4 ):Add( 0 ):Steady( 4, 4 ):Add( 0 ):Steady( 1, 4 ):Off( 6 )
				:Steady( 1, 5 ):Off( 5 ):Steady( 1, 5 ):Off( 6 ):Steady( 1, 4 ):Off( 6 )
				:Steady( 1, 4 )
				:SetTiming( 0.0226 )
		}
	},
	["CheckeredA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 22 23 25 27",
			[2] = "[A] 21 24 26 28",
		},
		Sequences = {
			["CHECKERED"] = sequence()
				:Off( 11 ):Steady( 1, 9 ):Add( 0 ):Steady( 2, 9 ):Off( 10 )
				:SetTiming( 0.05 )
		}
	},
	["BlitzA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 21 23 25 27",
			[2] = "[A] 22 24 26 28",
		},
		Sequences = {
			["BLITZ"] = sequence()
				:Add( 1, 0, 1, 0, 1 ):Off( 17 ):Add( 2, 0, 2, 0, 2, 0, 2, 0, 1, 0 )
				:SetTiming( 0.05 )
		}
	},
	["NewtonA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 22 23 25 27",
			[2] = "[A] 23 24 25 26 27 28",
		},
		Sequences = {
			["NEWTON"] = sequence()
				:Off( 5 ):Steady( 1, 5 ):Add( 2, 0, 2, 0, 2 ):Off( 5 )
				:SetTiming( 0.04 )
		}
	},
	["ShiftA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 21 23 24 25 26 27 28",
			[2] = "[A] 21",
			[3] = "[A] 22 23 24 25 26 27 28",
			[4] = "[A] 22",
		},
		Sequences = {
			["SHIFT"] = sequence()
				:Off( 64 ):Add( 1, 1, 2, 1, 1, 2, 3, 3 ):Steady( 4, 4 ):Steady( 2, 4 )
				:Add( 1, 1, 4, 3, 3, 4, 3, 3 ):Steady( 2, 6 )
				:Add( 4, 4, 3, 3, 4, 3, 1, 2, 1, 1, 2, 2 ):Steady( 4, 6 )
				:Add( 1, 1, 2, 1, 1, 2, 3, 3 ):Steady( 4, 4 ):Off( 4 )
				:SetTiming( 1/24 )
		}
	},
	["CollapseA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 21 22 23 24 25 26 27 28",
			[2] = "[A] 22 23 24 25 26 27 28",
			[3] = "[A] 21 23 24 25 26 27 28",
			[4] = "[A] 22 23 24 25 26 28",
			[5] = "[A] 23 25 27 28",
			[6] = "[A] 23 24 25 26",
			[7] = "[A] 23 25 28",
			[8] = "[A] 23 25",
		},
		Sequences = {
			["COLLAPSE"] = sequence()
				:Off( 8 ):Add( 1, 1, 2, 3, 4, 5, 6, 7, 8, 8, 0, 8, 0, 0 )
				:SetTiming( 0.075 )
		}
	},
	["ProgressiveA"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 22 24 26 28",
			[2] = "[A] 21 23 25 27",
		},
		Sequences = {
			["PROGRESSIVE"] = sequence()
				:Steady( 1, 13 ):Steady( 2, 12 ):Off( 21 ):Steady( 1, 9 ):Steady( 2, 8 ):Off( 15 )
				:Steady( 1, 7 ):Steady( 2, 6 ):Off( 12 ):Steady( 1, 5 ):Steady( 2, 4 ):Off( 8 )
				:Steady( 1, 4 ):Steady( 2, 4 ):Off( 5 ):Add( 1, 1, 2, 2 ):Off( 4 ):Add( 1, 1, 2, 2 )
				:Off( 4 ):Add( 1, 1, 2, 2 ):Off( 6 ):Steady( 1, 3 ):Steady( 2, 4 ):Off( 8 )
				:Steady( 1, 5 ):Steady( 2, 5 ):Off( 12 ):Steady( 1, 7 ):Steady( 2, 7 ):Off( 14 )
				:Steady( 1, 8 ):Steady( 2, 9 ):Off( 21 ):Steady( 1, 12 ):Steady( 2, 13 ):Off( 28 )
				:SetTiming( 0.025 )
		}
	},
	["SweepT13A"] = {
		Off = "PASS",
		Frames = {
			[1] = "[A] 27 28",
			[2] = "[A] 25 26 27 28",
			[3] = "[A] 23 24 25 26 27 28",
			[4] = "[A] 21 22 23 24 25 26 27 28",
			[5] = "[A] 23 24 25 26",
			[6] = "[A] 21 22 23 24",
			[7] = "[A] 21 22",
		},
		Sequences = {
			["SWEEPT13"] = sequence()
				:Off( 9 ):Add( 1, 2, 3, 4, 4, 5, 6, 7, 0 )
				:SetTiming( 0.056 )
		}
	},
}


--[[
	Prebuilt patterns from Federal Signal's configuration software.

	Each one is a red and blue pattern, with white and amber layers in segments of their own.
	The end of the name says which layers are on: W for white, A for amber, WA for both. White
	only flashes on front lights that are dark at that moment, and amber only recolors rear
	lights (21 to 28) that are lit.

	The layers only stay in step while their sequences have the same SetTiming and the same
	number of steps, or a multiple of it.
--]]
COMPONENT.Patterns = {
	PATTERN26 = {
		{ "P26_EDGE", "P26" },
		{ "P26_FRONT", "P26" },
		{ "P26_REAR", "P26" },
	},
	-- ("Sweep" is the new FS Convergence Network name for Pattern 26)
	SWEEP = {
		{ "P26_EDGE", "P26" },
		{ "P26_FRONT", "P26" },
		{ "P26_REAR", "P26" },
	},
	PATTERN26W = {
		{ "P26_EDGE", "P26" },
		{ "P26_FRONT", "P26" },
		{ "P26_REAR", "P26" },
		{ "P26_WOR", "P26" },
	},
	SWEEPW = {
		{ "P26_EDGE", "P26" },
		{ "P26_FRONT", "P26" },
		{ "P26_REAR", "P26" },
		{ "P26_WOR", "P26" },
	},
	PURSUIT = {
		{ "Pursuit", "PURSUIT" }
	},
	PURSUITW = {
		{ "PursuitWO", "PURSUIT" },
		{ "Pursuit", "PURSUIT" }
	},
	SPLITFLASH = { { "SplitFlash", "SPLITFLASH" } },
	SPLITFLASHW = {
		{ "SplitFlash", "SPLITFLASH" },
		{ "SplitFlashW", "SPLITFLASH" },
	},
	PINGPONG = { { "PingPong", "PINGPONG" } },
	PINGPONGW = {
		{ "PingPong", "PINGPONG" },
		{ "PingPongW", "PINGPONG" },
	},
	BREAKOUT = {
		{ "Breakout", "BREAKOUT" }
	},
	BREAKOUTW = {
		{ "Breakout", "BREAKOUT" },
		{ "BreakoutW", "BREAKOUT" },
	},
	ZIGZAG = {
		{ "Outer", "ZIGZAG" },
		{ "Zigzag", "ZIGZAG" },
	},
	ZIGZAGW = {
		{ "Outer", "ZIGZAG" },
		{ "Zigzag", "ZIGZAG" },
		{ "ZigzagW", "ZIGZAG" },
	},
	FRAGMENTED = { { "Fragmented", "FRAGMENTED" } },
	FRAGMENTEDW = {
		{ "Fragmented", "FRAGMENTED" },
		{ "FragmentedW", "FRAGMENTED" },
	},
	SCAN = { { "Scan", "SCAN" } },
	SCANW = {
		{ "Scan", "SCAN" },
		{ "ScanW", "SCAN" },
	},
	TWOSTEP = { { "TwoStep", "TWOSTEP" } },
	TWOSTEPW = {
		{ "TwoStep", "TWOSTEP" },
		{ "TwoStepW", "TWOSTEP" },
	},
	SEQUENCE = { { "Sequence", "SEQUENCE" } },
	SEQUENCEW = {
		{ "Sequence", "SEQUENCE" },
		{ "SequenceW", "SEQUENCE" },
	},
	COLORBURST = { { "ColorBurst", "COLORBURST" } },
	COLORBURSTW = { 
		{ "ColorBurst", "COLORBURST" },
		{ "ColorBurstW", "COLORBURST" },
	},
	STORM = { { "Storm", "STORM" } },
	STORMW = {
		{ "Storm", "STORM" },
		{ "StormW", "STORM" },
	},
	MIXUP = { { "Mixup", "MIXUP" } },
	MIXUPW = {
		{ "Mixup", "MIXUP" },
		{ "MixupW", "MIXUP" },
	},
	S240 = { { "S240", "S240" } },
	S240W = {
		{ "S240", "S240" },
		{ "S240W", "S240" },
	},
	RAND = { { "Rand", "RAND" } },
	RANDW = {
		{ "Rand", "RAND" },
		{ "RandW", "RAND" },
	},
	ASSAULT = { { "Assault", "ASSAULT" } },
	ASSAULTW = {
		{ "Assault", "ASSAULT" },
		{ "AssaultW", "ASSAULT" },
	},
	SIMUL = { { "Simul", "SIMUL" } },
	SIMULW = {
		{ "Simul", "SIMUL" },
		{ "SimulW", "SIMUL" },
	},
	BLINK = { { "Blink", "BLINK" } },
	BLINKW = {
		{ "Blink", "BLINK" },
		{ "BlinkW", "BLINK" },
	},
	REVOLUTION = { { "Revolution", "REVOLUTION" } },
	REVOLUTIONW = {
		{ "Revolution", "REVOLUTION" },
		{ "RevolutionW", "REVOLUTION" },
	},
	FIREWORK = { { "Firework", "FIREWORK" } },
	FIREWORKW = {
		{ "Firework", "FIREWORK" },
		{ "FireworkW", "FIREWORK" },
	},
	PROTECT = { { "Protect", "PROTECT" } },
	PROTECTW = {
		{ "Protect", "PROTECT" },
		{ "ProtectW", "PROTECT" },
	},
	STASIS = { { "Stasis", "STASIS" } },
	STASISW = {
		{ "Stasis", "STASIS" },
		{ "StasisW", "STASIS" },
	},
	TENSION = { { "Tension", "TENSION" } },
	TENSIONW = {
		{ "Tension", "TENSION" },
		{ "TensionW", "TENSION" },
	},
	CHECKERED = { { "Checkered", "CHECKERED" } },
	CHECKEREDW = {
		{ "Checkered", "CHECKERED" },
		{ "CheckeredW", "CHECKERED" },
	},
	BLITZ = { { "Blitz", "BLITZ" } },
	BLITZW = {
		{ "Blitz", "BLITZ" },
		{ "BlitzW", "BLITZ" },
	},
	NEWTON = { { "Newton", "NEWTON" } },
	NEWTONW = {
		{ "Newton", "NEWTON" },
		{ "NewtonW", "NEWTON" },
	},
	SHIFT = { { "Shift", "SHIFT" } },
	SHIFTW = {
		{ "Shift", "SHIFT" },
		{ "ShiftW", "SHIFT" },
	},
	COLLAPSE = { { "Collapse", "COLLAPSE" } },
	COLLAPSEW = {
		{ "Collapse", "COLLAPSE" },
		{ "CollapseW", "COLLAPSE" },
	},
	PROGRESSIVE = { { "Progressive", "PROGRESSIVE" } },
	PROGRESSIVEW = {
		{ "Progressive", "PROGRESSIVE" },
		{ "ProgressiveW", "PROGRESSIVE" },
	},
	-- (The version of Sweep for California Title 13)
	SWEEPT13 = {
		{ "P26_EDGE", "T13" },
		{ "P26_FRONT", "T13" },
		{ "P26_REAR", "T13" },
	},
	SWEEPT13W = {
		{ "P26_EDGE", "T13" },
		{ "P26_FRONT", "T13" },
		{ "P26_REAR", "T13" },
		{ "P26_WOR", "T13" },
	},
	PURSUITA = {
		{ "Pursuit", "PURSUIT" },
		{ "PursuitA", "PURSUIT" },
	},
	PURSUITWA = {
		{ "PursuitWO", "PURSUIT" },
		{ "Pursuit", "PURSUIT" },
		{ "PursuitA", "PURSUIT" },
	},
	SPLITFLASHA = {
		{ "SplitFlash", "SPLITFLASH" },
		{ "SplitFlashA", "SPLITFLASH" },
	},
	SPLITFLASHWA = {
		{ "SplitFlash", "SPLITFLASH" },
		{ "SplitFlashW", "SPLITFLASH" },
		{ "SplitFlashA", "SPLITFLASH" },
	},
	SWEEPA = {
		{ "P26_EDGE", "P26" },
		{ "P26_FRONT", "P26" },
		{ "P26_REAR", "P26" },
		{ "SweepA", "SWEEP" },
	},
	SWEEPWA = {
		{ "P26_EDGE", "P26" },
		{ "P26_FRONT", "P26" },
		{ "P26_REAR", "P26" },
		{ "P26_WOR", "P26" },
		{ "SweepA", "SWEEP" },
	},
	PINGPONGA = {
		{ "PingPong", "PINGPONG" },
		{ "PingPongA", "PINGPONG" },
	},
	PINGPONGWA = {
		{ "PingPong", "PINGPONG" },
		{ "PingPongW", "PINGPONG" },
		{ "PingPongA", "PINGPONG" },
	},
	BREAKOUTA = {
		{ "Breakout", "BREAKOUT" },
		{ "BreakoutA", "BREAKOUT" },
	},
	BREAKOUTWA = {
		{ "Breakout", "BREAKOUT" },
		{ "BreakoutW", "BREAKOUT" },
		{ "BreakoutA", "BREAKOUT" },
	},
	ZIGZAGA = {
		{ "Outer", "ZIGZAG" },
		{ "Zigzag", "ZIGZAG" },
		{ "ZigzagA", "ZIGZAG" },
	},
	ZIGZAGWA = {
		{ "Outer", "ZIGZAG" },
		{ "Zigzag", "ZIGZAG" },
		{ "ZigzagW", "ZIGZAG" },
		{ "ZigzagA", "ZIGZAG" },
	},
	FRAGMENTEDA = {
		{ "Fragmented", "FRAGMENTED" },
		{ "FragmentedA", "FRAGMENTED" },
	},
	FRAGMENTEDWA = {
		{ "Fragmented", "FRAGMENTED" },
		{ "FragmentedW", "FRAGMENTED" },
		{ "FragmentedA", "FRAGMENTED" },
	},
	SCANA = {
		{ "Scan", "SCAN" },
		{ "ScanA", "SCAN" },
	},
	SCANWA = {
		{ "Scan", "SCAN" },
		{ "ScanW", "SCAN" },
		{ "ScanA", "SCAN" },
	},
	TWOSTEPA = {
		{ "TwoStep", "TWOSTEP" },
		{ "TwoStepA", "TWOSTEP" },
	},
	TWOSTEPWA = {
		{ "TwoStep", "TWOSTEP" },
		{ "TwoStepW", "TWOSTEP" },
		{ "TwoStepA", "TWOSTEP" },
	},
	SEQUENCEA = {
		{ "Sequence", "SEQUENCE" },
		{ "SequenceA", "SEQUENCE" },
	},
	SEQUENCEWA = {
		{ "Sequence", "SEQUENCE" },
		{ "SequenceW", "SEQUENCE" },
		{ "SequenceA", "SEQUENCE" },
	},
	COLORBURSTA = {
		{ "ColorBurst", "COLORBURST" },
		{ "ColorBurstA", "COLORBURST" },
	},
	COLORBURSTWA = {
		{ "ColorBurst", "COLORBURST" },
		{ "ColorBurstW", "COLORBURST" },
		{ "ColorBurstA", "COLORBURST" },
	},
	STORMA = {
		{ "Storm", "STORM" },
		{ "StormA", "STORM" },
	},
	STORMWA = {
		{ "Storm", "STORM" },
		{ "StormW", "STORM" },
		{ "StormA", "STORM" },
	},
	MIXUPA = {
		{ "Mixup", "MIXUP" },
		{ "MixupA", "MIXUP" },
	},
	MIXUPWA = {
		{ "Mixup", "MIXUP" },
		{ "MixupW", "MIXUP" },
		{ "MixupA", "MIXUP" },
	},
	S240A = {
		{ "S240", "S240" },
		{ "S240A", "S240" },
	},
	S240WA = {
		{ "S240", "S240" },
		{ "S240W", "S240" },
		{ "S240A", "S240" },
	},
	RANDA = {
		{ "Rand", "RAND" },
		{ "RandA", "RAND" },
	},
	RANDWA = {
		{ "Rand", "RAND" },
		{ "RandW", "RAND" },
		{ "RandA", "RAND" },
	},
	ASSAULTA = {
		{ "Assault", "ASSAULT" },
		{ "AssaultA", "ASSAULT" },
	},
	ASSAULTWA = {
		{ "Assault", "ASSAULT" },
		{ "AssaultW", "ASSAULT" },
		{ "AssaultA", "ASSAULT" },
	},
	SIMULA = {
		{ "Simul", "SIMUL" },
		{ "SimulA", "SIMUL" },
	},
	SIMULWA = {
		{ "Simul", "SIMUL" },
		{ "SimulW", "SIMUL" },
		{ "SimulA", "SIMUL" },
	},
	BLINKA = {
		{ "Blink", "BLINK" },
		{ "BlinkA", "BLINK" },
	},
	BLINKWA = {
		{ "Blink", "BLINK" },
		{ "BlinkW", "BLINK" },
		{ "BlinkA", "BLINK" },
	},
	REVOLUTIONA = {
		{ "Revolution", "REVOLUTION" },
		{ "RevolutionA", "REVOLUTION" },
	},
	REVOLUTIONWA = {
		{ "Revolution", "REVOLUTION" },
		{ "RevolutionW", "REVOLUTION" },
		{ "RevolutionA", "REVOLUTION" },
	},
	FIREWORKA = {
		{ "Firework", "FIREWORK" },
		{ "FireworkA", "FIREWORK" },
	},
	FIREWORKWA = {
		{ "Firework", "FIREWORK" },
		{ "FireworkW", "FIREWORK" },
		{ "FireworkA", "FIREWORK" },
	},
	PROTECTA = {
		{ "Protect", "PROTECT" },
		{ "ProtectA", "PROTECT" },
	},
	PROTECTWA = {
		{ "Protect", "PROTECT" },
		{ "ProtectW", "PROTECT" },
		{ "ProtectA", "PROTECT" },
	},
	STASISA = {
		{ "Stasis", "STASIS" },
		{ "StasisA", "STASIS" },
	},
	STASISWA = {
		{ "Stasis", "STASIS" },
		{ "StasisW", "STASIS" },
		{ "StasisA", "STASIS" },
	},
	TENSIONA = {
		{ "Tension", "TENSION" },
		{ "TensionA", "TENSION" },
	},
	TENSIONWA = {
		{ "Tension", "TENSION" },
		{ "TensionW", "TENSION" },
		{ "TensionA", "TENSION" },
	},
	CHECKEREDA = {
		{ "Checkered", "CHECKERED" },
		{ "CheckeredA", "CHECKERED" },
	},
	CHECKEREDWA = {
		{ "Checkered", "CHECKERED" },
		{ "CheckeredW", "CHECKERED" },
		{ "CheckeredA", "CHECKERED" },
	},
	BLITZA = {
		{ "Blitz", "BLITZ" },
		{ "BlitzA", "BLITZ" },
	},
	BLITZWA = {
		{ "Blitz", "BLITZ" },
		{ "BlitzW", "BLITZ" },
		{ "BlitzA", "BLITZ" },
	},
	NEWTONA = {
		{ "Newton", "NEWTON" },
		{ "NewtonA", "NEWTON" },
	},
	NEWTONWA = {
		{ "Newton", "NEWTON" },
		{ "NewtonW", "NEWTON" },
		{ "NewtonA", "NEWTON" },
	},
	SHIFTA = {
		{ "Shift", "SHIFT" },
		{ "ShiftA", "SHIFT" },
	},
	SHIFTWA = {
		{ "Shift", "SHIFT" },
		{ "ShiftW", "SHIFT" },
		{ "ShiftA", "SHIFT" },
	},
	COLLAPSEA = {
		{ "Collapse", "COLLAPSE" },
		{ "CollapseA", "COLLAPSE" },
	},
	COLLAPSEWA = {
		{ "Collapse", "COLLAPSE" },
		{ "CollapseW", "COLLAPSE" },
		{ "CollapseA", "COLLAPSE" },
	},
	PROGRESSIVEA = {
		{ "Progressive", "PROGRESSIVE" },
		{ "ProgressiveA", "PROGRESSIVE" },
	},
	PROGRESSIVEWA = {
		{ "Progressive", "PROGRESSIVE" },
		{ "ProgressiveW", "PROGRESSIVE" },
		{ "ProgressiveA", "PROGRESSIVE" },
	},
	SWEEPT13A = {
		{ "P26_EDGE", "T13" },
		{ "P26_FRONT", "T13" },
		{ "P26_REAR", "T13" },
		{ "SweepT13A", "SWEEPT13" },
	},
	SWEEPT13WA = {
		{ "P26_EDGE", "T13" },
		{ "P26_FRONT", "T13" },
		{ "P26_REAR", "T13" },
		{ "P26_WOR", "T13" },
		{ "SweepT13A", "SWEEPT13" },
	},
}

COMPONENT.InputPriorities = {
	["Emergency.Command"] = 41
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE1"] = "PATTERN26",
		["MODE2"] = "PATTERN26",
		["MODE3"] = "PATTERN26W"
	},
	["Emergency.Marker"] = { ["ON"] = { Cruise = "CRUISE" } },
	["Emergency.SceneForward"] = {
		["ON"] = {
			Takedown = "ON"
		},
		["FLOOD"] = {
			Flood = "FLOOD"
		}
	},
	["Emergency.SceneLeft"] = { ["ON"] = { AlleyLeft = "ON" } },
	["Emergency.SceneRight"] = { ["ON"] = { AlleyRight = "ON" } },
	["Emergency.Command"] = {
		["ON"] = {
			Command = "ON"
		}
	}
}