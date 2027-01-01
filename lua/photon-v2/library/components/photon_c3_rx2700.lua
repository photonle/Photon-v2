local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Name = "photon_c3_rx2700_47"
COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "Cj24, Schmal",
	Code = "Schmal"
}

COMPONENT.Title = [[Code 3 RX2700 (47")]]
COMPONENT.Category = "Lightbar"
COMPONENT.Model = "models/schmal/code3_rx2700_47.mdl"

-- Light meshes: models/schmal/code3_rx2700_47_lights.mdl (source: .src/modelsrc/light_optics)
-- They are modeled in place on the bar, so elements take no position or angle. A Torus light's
-- MeshSubIndex is its element's number. Takedowns and alleys count from 1.

COMPONENT.Preview = {
	Position = Vector( 0, 0, -0.5 ),
	Angles = Angle( 0, 180, 0 ),
	Zoom = 1.2
}

local torusEmissive = PhotonMaterial.New({
	Name = "photon_code3_torus_lit",
	Shader = "UnlitGeneric",
	Mipmaps = true,
	Parameters = {
		["$basetexture"] = "photon/lights/code3_torus_mesh.png",
		["$translucent"] = 0,
		["$nocull"] = 1,
		["$additive"] = 0
	}
}).MaterialName
local boardEmissive = PhotonMaterial.New({
	Name = "photon_code3_rx2700_board_lit",
	Shader = "UnlitGeneric",
	Mipmaps = true,
	Parameters = {
		["$basetexture"] = "photon/lights/code3_board_mesh.png",
		["$translucent"] = 0,
		["$nocull"] = 1,
		["$additive"] = 0
	}
}).MaterialName

COMPONENT.Templates = {
	["Mesh"] = {
		["Linear"] = {
			Model = "models/schmal/code3_rx2700_47_lights.mdl",
			MeshName = "schmal/photon/light_optics/code3_torus",
			DrawMaterial = torusEmissive
		},
		["Takedown"] = {
			Model = "models/schmal/code3_rx2700_47_lights.mdl",
			MeshName = "schmal/photon/light_optics/code3_board",
			DrawMaterial = boardEmissive,
			Brightness = 3
		}
	},
	["Projected"] = {
		TakedownIllumination = {
			Material = "photon/flashlight/led_linear.png",
			Brightness = 2
		},
		AlleyIllumination = {
			Material = "photon/flashlight/led_linear.png",
			Brightness = 4
		},
	}
}

local domeColors = {
	["black"] = "schmal/photon/code3_rx2700/dome_color_black",
	["red"] = "schmal/photon/code3_rx2700/dome_color_red",
	["blue"] = "schmal/photon/code3_rx2700/dome_color_blue",
	["clear"] = "schmal/photon/code3_rx2700/dome_color_clear",
	["amber"] = "schmal/photon/code3_rx2700/dome_color_amber",
}

COMPONENT.DefineOptions = {
	["Feet"] = {
		Arguments = { { "width", "number" } },
		Description = "Sets the width of the feet placement.",
		Action = function( self, width )
			-- TODO: verify this if this is necessary and/or works
			local scale = self.Scale or 1
			-- width = width * scale
			self.Bones = self.Bones or {}
			self.Bones["right_foot"] = { Vector( width, 0, 0 ), Angle( 0, 0, 0 ), scale }
			self.Bones["left_foot"] = { Vector( -width, 0, 0 ), Angle( 0, 0, 0 ), scale }
			self.Bones["left_original_foot"] = { Vector( width, 0, 0 ), Angle( 0, 0, 0 ), scale }
			self.Bones["right_original_foot"] = { Vector( -width, 0, 0 ), Angle( 0, 0, 0 ), scale }
		end
	},
	["Mount"] = {
		Arguments = { { "mount", "string" } },
		Description = "Sets mounting feet type. (normal, no-hook, classic, none)",
		Action = function( self, mount )
			self.BodyGroups = self.BodyGroups or {}
			if ( mount == "no-hook" ) then
				self.BodyGroups["Feet"] = 1
			elseif ( mount == "classic" ) then
				self.BodyGroups["Feet"] = 2
			elseif ( mount == "none" ) then
				self.BodyGroups["Feet"] = 3
			else
				self.BodyGroups["Feet"] = 0
			end
		end
	},
	["Domes"] = {
		Arguments = { 
			{ "left", "string" },
			{ "center", "string" },
			{ "right", "string" },
		},
		Description = "Changes the dome material. (black, red, blue, clear, amber)",
		Action = function( self, left, center, right )
			self.SubMaterials = self.SubMaterials or {}
			self.SubMaterials[7] = domeColors[left]
			self.SubMaterials[8] = domeColors[center or left]
			self.SubMaterials[9] = domeColors[right or left]
		end
	
	}
}

COMPONENT.States = {
	[1] = "R",
	[2] = "B"
}

COMPONENT.StateMap = "[1] 1 3 5 7 9 11 13 15 [2] 2 4 6 8 10 12 14 16 [W] 17 18 19 20 21 22 23"

COMPONENT.Elements = {
	[1] = { "Linear", MeshSubIndex = 1 },
	[2] = { "Linear", MeshSubIndex = 2 },

	[3] = { "Linear", MeshSubIndex = 3 },
	[4] = { "Linear", MeshSubIndex = 4 },

	[5] = { "Linear", MeshSubIndex = 5 },
	[6] = { "Linear", MeshSubIndex = 6 },

	[7] = { "Linear", MeshSubIndex = 7 },
	[8] = { "Linear", MeshSubIndex = 8 },

	[9] = { "Linear", MeshSubIndex = 9 },
	[10] = { "Linear", MeshSubIndex = 10 },

	[11] = { "Linear", MeshSubIndex = 11 },
	[12] = { "Linear", MeshSubIndex = 12 },

	[13] = { "Linear", MeshSubIndex = 13 },
	[14] = { "Linear", MeshSubIndex = 14 },

	[15] = { "Linear", MeshSubIndex = 15 },
	[16] = { "Linear", MeshSubIndex = 16 },

	[17] = { "Takedown", MeshSubIndex = 1 },
	[18] = { "Takedown", MeshSubIndex = 2 },

	[19] = { "Takedown", MeshSubIndex = 3 },
	[20] = { "Takedown", MeshSubIndex = 4 },

	[21] = { "AlleyIllumination", Vector( 0, 25, -1.35 ), Angle( 0, 0, 0 ) },
	[22] = { "AlleyIllumination", Vector( 0, -25, -1.35 ), Angle( 0, 180, 0 ) },

	[23] = { "TakedownIllumination", Vector( 7, 0, -1.35 ), Angle( 0, -90, 0 ) },
}

local sequence = Photon2.SequenceBuilder.New

COMPONENT.Segments = {
	All = {
		Frames = {
			[1] = "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16",
			[2] = "[#DEBUG] 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20"
		},
		Sequences = {
			["ON"] = { 1 },
			["DEBUG"] = { 2 }
		}
	},
	FrontCorner = {
		Frames = {
			[1] = "7",
			[2] = "8",
		},
		Sequences = {
			["ALT"] = sequence():Alternate( 1, 2, 5 ),
			["DOUBLE_FLASH_HOLD"] = sequence():FlashHold( { 1, 2 }, 2, 3 ),
		}
	},
	FrontOuter = {
		Frames = {
			[1] = "5",
			[2] = "6",
		},
		Sequences = {
			["ALT"] = sequence():Alternate( 1, 2, 2 ),
			["DOUBLE_FLASH_HOLD"] = sequence():FlashHold( { 1, 2 }, 2, 0 ),
		}
	},
	FrontMid = {
		Frames = {
			[1] = "3",
			[2] = "4",
		},
		Sequences = {
			["ALT"] = sequence():Alternate( 1, 2, 3 ),
			["DOUBLE_FLASH_HOLD"] = sequence():FlashHold( { 1, 2 }, 2, 1 ),
		}
	},
	FrontInner = {
		Frames = {
			[1] = "1",
			[2] = "2"
		},
		Sequences = {
			["ALT"] = sequence():Alternate( 1, 2, 4 ),
			["DOUBLE_FLASH_HOLD"] = sequence():FlashHold( { 1, 2 }, 2, 2 ),
		}
	},
	RearCorner = {
		Frames = {
			[1] = "9",
			[2] = "10",
		},
		Sequences = {
			["ALT"] = sequence():Alternate( 1, 2, 4 ),
			["DOUBLE_FLASH_HOLD"] = sequence():FlashHold( { 1, 2 }, 2, 2 ),
		}
	},
	RearOuter = {
		Frames = {
			[1] = "11",
			[2] = "12",
		},
		Sequences = {
			["ALT"] = sequence():Alternate( 1, 2, 5 ),
			["DOUBLE_FLASH_HOLD"] = sequence():FlashHold( { 1, 2 }, 2, 3 ),

		}
	},
	RearMid = {
		Frames = {
			[1] = "13",
			[2] = "14",
		},
		Sequences = {
			["ALT"] = sequence():Alternate( 1, 2, 3 ),
			["DOUBLE_FLASH_HOLD"] = sequence():FlashHold( { 1, 2 }, 2, 1 ),
		}
	},
	RearInner = {
		Frames = {
			[1] = "15",
			[2] = "16",
			[3] = "15 16"
		},
		Sequences = {
			["ALT"] = sequence():Alternate( 1, 2, 3 ),
			["FLASH"] = sequence():Alternate( 3, 0, 4 ),
			["DOUBLE_FLASH_HOLD"] = sequence():FlashHold( { 3, 0 }, 2, 2 ),
		}
	},
	Marker = {
		Frames = {
			[1] = "7 8 9 10",
		},
		Sequences = {
			["ON"] = { 1 },
		}
	},
	AlleyLeft = {
		Frames = {
			[1] = "",
			[2] = "19 21",
		},
		Sequences = {
			["ON"] = { 1 },
			["ILLUM"] = { 2 },
		}
	},
	AlleyRight = {
		Frames = {
			[1] = "",
			[2] = "20 22",
		},
		Sequences = {
			["ON"] = { 1 },
			["ILLUM"] = { 2 },
		}
	},
	Alley = {
		Frames = {
			[1] = "19",
			[2] = "20",
		},
		Sequences = {
			["ON"] = { 1 },
			["ALT"] = sequence():Alternate( 1, 2, 7 )
		}
	},
	Takedown = {
		Frames = {
			[1] = "17 18 23",
			[2] = "17",
			[3] = "18"
		},
		Sequences = {
			["ON"] = { 1 },
			["ALT"] = sequence():Alternate( 2, 3, 7 )
		}
	},
	ArrowStik = {
		Frames = {
			[1] = "12",
			[2] = "14 12",
			[3] = "16 14 12",
			[4] = "15 16 14 12",
			[5] = "13 15 16 14 12",
			[6] = "11 13 15 16 14 12",
			[7] = "11",
			[8] = "11 13",
			[9] = "11 13 15",
			[10] = "11 13 15 16",
			[11] = "11 13 15 16 14",
			[12] = "11 13 15 16 14 12",
			[13] = "15 16",
			[14] = "13 15 16 14",
			[15] = "11 13 15 16 14 12",
		},
		Sequences = {
			["LEFT"] = sequence():Sequential( 1, 6 ):Hold( 2 ):StretchAll( 3 ):Off( 4 ),
			["RIGHT"] = sequence():Sequential( 7, 12 ):Hold( 2 ):StretchAll( 3 ):Off( 4 ),
			["CENOUT"] = sequence():Sequential( 13, 15 ):Hold( 2 ):StretchAll( 4 ):Off( 4 ),
		}
	},
	FrontCut = {
		Frames = {
			[1] = "1 2 3 4 5 6 7 8 17 18 19 20 21 22 23",
		},
		Sequences = {
			["CUT"] = { 0 }
		}
	},
	RearCut = {
		Frames = {
			[1] = "9 10 11 12 13 14 15 16",
		},
		Sequences = {
			["CUT"] = { 0 }
		}
	}
}

COMPONENT.Patterns = {
	["Default"] = {
		{ "FrontCorner", "ALT" },
		{ "FrontOuter", "ALT" },
		{ "FrontMid", "ALT" },
		{ "FrontInner", "ALT" },
		{ "RearCorner", "ALT" },
		{ "RearOuter", "ALT" },
		{ "RearMid", "ALT" },
		{ "RearInner", "ALT" },
	},
	["DefaultR"] = {
		{ "RearCorner", "ALT" },
		{ "RearOuter", "ALT" },
		{ "RearMid", "ALT" },
		{ "RearInner", "FLASH" },
	},
	["DefaultW"] = {
		{ "FrontCorner", "DOUBLE_FLASH_HOLD" },
		{ "FrontOuter", "DOUBLE_FLASH_HOLD" },
		{ "FrontMid", "DOUBLE_FLASH_HOLD" },
		{ "FrontInner", "DOUBLE_FLASH_HOLD" },
		{ "RearCorner", "DOUBLE_FLASH_HOLD" },
		{ "RearOuter", "DOUBLE_FLASH_HOLD" },
		{ "RearMid", "DOUBLE_FLASH_HOLD" },
		{ "RearInner", "DOUBLE_FLASH_HOLD" },
		{ "Takedown", "ALT" },
		{ "Alley", "ALT" },
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE1"] = "DefaultR",
		["MODE2"] = "Default",
		["MODE3"] = "DefaultW",
	},
	["Emergency.SceneLeft"] = {
		["ON"] = { AlleyLeft = "ILLUM" }
	},
	["Emergency.SceneRight"] = {
		["ON"] = { AlleyRight = "ILLUM" }
	},
	["Emergency.SceneForward"] = {
		["ON"] = { Takedown = "ON" },
		["FLOOD"] = { Takedown = "ON" },
	},
	["Emergency.Marker"] = {
		["ON"] = { Marker = "ON" }
	},
	["Emergency.Directional"] = {
		["LEFT"] = { ArrowStik = "LEFT" },
		["RIGHT"] = { ArrowStik = "RIGHT" },
		["CENOUT"] = { ArrowStik = "CENOUT" },
	},
	["Emergency.Cut"] = {
		["FRONT"] = { FrontCut = "CUT" },
		["REAR"] = { RearCut = "CUT" },
	}
}

Photon2.RegisterComponent( COMPONENT )


COMPONENT = Photon2.LibraryComponent()
COMPONENT.Base = "photon_c3_rx2700_47"
COMPONENT.Name = "photon_c3_rx2700_52"
COMPONENT.Title = "Code 3 RX2700 (52\")"
COMPONENT.Model = "models/schmal/code3_rx2700_52.mdl"

COMPONENT.Templates = {
	["Mesh"] = {
		["Linear"] = { Model = "models/schmal/code3_rx2700_52_lights.mdl" },
		["Takedown"] = { Model = "models/schmal/code3_rx2700_52_lights.mdl" }
	}
}

COMPONENT.Elements = {
	[1] = { "Linear", MeshSubIndex = 1, RequiredBodyGroups = { ["Middle"] = 1 } },
	[2] = { "Linear", MeshSubIndex = 2, RequiredBodyGroups = { ["Middle"] = 1 } },

	[3] = { "Linear", MeshSubIndex = 3 },
	[4] = { "Linear", MeshSubIndex = 4 },

	[5] = { "Linear", MeshSubIndex = 5 },
	[6] = { "Linear", MeshSubIndex = 6 },

	[7] = { "Linear", MeshSubIndex = 7 },
	[8] = { "Linear", MeshSubIndex = 8 },

	[9] = { "Linear", MeshSubIndex = 9 },
	[10] = { "Linear", MeshSubIndex = 10 },

	[11] = { "Linear", MeshSubIndex = 11 },
	[12] = { "Linear", MeshSubIndex = 12 },

	[13] = { "Linear", MeshSubIndex = 13 },
	[14] = { "Linear", MeshSubIndex = 14 },

	[15] = { "Linear", MeshSubIndex = 15 },
	[16] = { "Linear", MeshSubIndex = 16 },

	[17] = { "Takedown", MeshSubIndex = 1, RequiredBodyGroups = { ["Middle"] = 0 } },
	[18] = { "Takedown", MeshSubIndex = 2, RequiredBodyGroups = { ["Middle"] = 0 } },

	[19] = { "Takedown", MeshSubIndex = 3 },
	[20] = { "Takedown", MeshSubIndex = 4 },

	[21] = { "AlleyIllumination", Vector( 0, 25, -1.35 ), Angle( 0, 0, 0 ) },
	[22] = { "AlleyIllumination", Vector( 0, -25, -1.35 ), Angle( 0, 180, 0 ) },

	[23] = { "TakedownIllumination", Vector( 7, 0, -1.35 ), Angle( 0, -90, 0 ) },
}

Photon2.RegisterComponent( COMPONENT )