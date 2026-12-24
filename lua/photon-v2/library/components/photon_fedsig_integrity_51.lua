if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()
local sequence = Photon2.SequenceBuilder.New

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "Twurtleee, Schmal",
	Code = "Schmal"
}

COMPONENT.Title = [[Federal Signal Integrity (51")]]
COMPONENT.Category = "Lightbar"
COMPONENT.Model = "models/schmal/fedsig_integrity_51.mdl"

--[[
	Lights (source: .src/modelsrc/fedsig_valor)
		The warning lights are meshes from models/schmal/fedsig_integrity_51_lights.mdl,
		one per module: a liner of the module's reflector and of the ceiling, floor
		and side walls of the box in front of it, taken from the bar's model and set
		just inside it. Lit, a liner is drawn opaque in the light's color with a
		texture rendered from a simulation of the module (LEDs in the ceiling shining
		down on the fluted reflector), so the module looks right from any side. The
		meshes are modeled in place, so their elements take no position or angle, and
		they scale with the bar. An element's MeshSubIndex is its own number. That
		model is generated from the bar's; when the bar's modules change, generate it
		again.
--]]

COMPONENT.Preview = {
	Position = Vector( 0, 0, -0.5 ),
	Angles = Angle( 0, 180, 0 ),
	Zoom = 1.2
}

COMPONENT.Poses = {
	Height = {
		[""] = {}
	}
}

-- What the light meshes are drawn with: opaque over the chrome they cover, in the
-- light's color. The Valor and Integrity bars share the material.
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

COMPONENT.Templates = {
	["Mesh"] = {
		Primary = {
			Model = "models/schmal/fedsig_integrity_51_lights.mdl",
			MeshName = "schmal/photon/fedsig_integrity/light_module",
			DrawMaterial = moduleEmissive
		}
	},
	["2D"] = {
		HotFoot = {
			-- Detail = PhotonMaterial.GenerateLightQuad("photon/lights/visionslr_sm_shape.png").MaterialName,
			Detail = PhotonMaterial.GenerateLightQuad("photon/lights/visionslr_sm_detail.png").MaterialName,
			Shape = PhotonMaterial.GenerateLightQuad("photon/lights/visionslr_sm_shape.png").MaterialName,
			Width = 5.3,
			Height = 5.3/2,
			Scale = 1,
			States = {
				DW = { Inherit = "W", Intensity = 0.4 }
			},
			RequiredBodyGroups = {
				-- Requires HotFeet body-group
				[2] = 0
			}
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

	[19] = { "Primary", MeshSubIndex = 19 },
	[20] = { "Primary", MeshSubIndex = 20 },

	[21] = { "Primary", MeshSubIndex = 21 },
	[22] = { "Primary", MeshSubIndex = 22 },

	[23] = { "Primary", MeshSubIndex = 23 },
	[24] = { "Primary", MeshSubIndex = 24 },

	[25] = { "Primary", MeshSubIndex = 25 },
	[26] = { "Primary", MeshSubIndex = 26 },

	[27] = { "HotFoot", Vector( 29.66, -6.5, -0.67 ), Angle( 0, 180, 0 ), BoneParent = "51_hotfoot_left" },
	[28] = { "HotFoot", Vector( -29.66, -6.5, -0.67 ), Angle( 0, 180, 0 ), BoneParent = "51_hotfoot_right" },
	
	[29] = { "HotFoot", Vector( 32.3, 4, -0.67 ), Angle( 0, -100, 0 ), BoneParent = "51_hotfoot_left" },
	[30] = { "HotFoot", Vector( -32.3, 4, -0.67 ), Angle( 0, 100, 0 ), BoneParent = "51_hotfoot_right" },
}

COMPONENT.States = {
	[1] = "R",
	[2] = "B",
	[3] = "A",
	[4] = "A"
}

COMPONENT.StateMap = "[1] 1 3 5 7 9 11 13 27 29 [2] 2 4 6 8 10 12 14 28 30 [1/3] 15 17 19 21 23 25 [2/4] 16 18 20 22 24 26"

COMPONENT.Segments = {
	All = {
		Frames = {
			[1] = "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30",
		},
		Sequences = {
			["ON"] = { 1 },
		}
	},
	Front = {
		FrameDuration = 1/30,
		Frames = {
			[1] = "14 12 10 8 6 4 2",
			[2] = "1 3 5 7 9 11 13",
			[3] = "6 4 2 7 9 11 13",
			[4] = "14 12 10 8 3 5 7",
		},
		Sequences = {
			["Flash_Pattern_1"] = {
				2,2,2,2,2,2,2,2,2,2,
				1,1,1,1,1,1,1,1,1,1,
				2,2,2,2,2,2,2,2,2,2,
				1,1,1,1,1,1,1,1,1,1,

				3,3,0,0,3,3,0,0,3,3,3,3,3,0,0,0,0,4,4,0,0,4,4,0,0,4,4,4,0,0,0,0,
				3,3,0,0,3,3,0,0,3,3,3,3,3,0,0,0,0,4,4,0,0,4,4,0,0,4,4,4,0,0,0,0,
			},
		}
	},
	Rear = {
		FrameDuration = 1/30,
		Frames = {
			[1] = "16 18 20 22 24 26",
			[2] = "25 23 21 19 17 15",
			[3] = "22 24 26 19 17 15",
			[4] = "16 18 20 23 21 19",
		},
		Sequences = {
			["Flash_Pattern_1"] = {
				2,2,2,2,2,2,2,
				1,1,1,1,1,1,1,
				2,2,2,2,2,2,2,
				1,1,1,1,1,1,1,
				2,2,2,2,2,2,2,
				1,1,1,1,1,1,1,
				-- Zig Zag
				3,3,0,0,3,3,0,0,3,3,3,3,3,0,0,4,4,0,0,4,4,0,0,4,4,0,0,
				3,3,0,0,3,3,0,0,3,3,3,3,3,0,0,4,4,0,0,4,4,0,0,4,4,0,0,
			},
		}
	},
	Front_ALT = {
		FrameDuration = 1/30,
		Frames = {
			[1] = "14 12 10 8 6 4 2",
			[2] = "1 3 5 7 9 11 13",
		},
		Sequences = {
			["Flash_Pattern_2"] = sequence():Alternate(1, 2, 5)
		}
	},
	Rear_ALT = {
		FrameDuration = 1/30,
		Frames = {
			[1] = "16 18 20 22 24 26",
			[2] = "25 23 21 19 17 15",
		},
		Sequences = {
			["Flash_Pattern_2"] = sequence():Alternate(1, 2, 5)
		}
	},
	HotfootF = {
		FrameDuration = 1/30,
		Frames = {
			[1] = "28",
			[2] = "27",
		},
		Sequences = {
			["Flash_Pattern"] = sequence():Alternate(1, 2, 13)
		}
	},
	HotfootS = {
		FrameDuration = 1/30,
		Frames = {
			[1] = "30",
			[2] = "29",
		},
		Sequences = {
			["Flash_Pattern"] = sequence():Alternate(1, 2, 13)
		}
	},
	Traffic = Photon2.SegmentBuilder.SignalMaster(19,21,23,25,26,24,22,20,2)
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE1"] = {
			Rear_ALT = "Flash_Pattern_2",
		},
		["MODE2"] = {
			Front_ALT = "Flash_Pattern_2",
			Rear_ALT = "Flash_Pattern_2",
			HotfootF = "Flash_Pattern",
			HotfootS = "Flash_Pattern",
		},
		["MODE3"] = {
			Front = "Flash_Pattern_1",
			Rear = "Flash_Pattern_1",
			HotfootF = "Flash_Pattern",
			HotfootS = "Flash_Pattern",
		},
	},
	["Emergency.Directional"] = {
		["LEFT"] = { Traffic = "LEFT" },
		["RIGHT"] = { Traffic = "RIGHT" },
		["CENOUT"] = { Traffic = "CENOUT" },
	},
}