if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()
local sequence = Photon2.SequenceBuilder.New

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "Twurtleee, Schmal",
	Code = "Schmal"
}

COMPONENT.Title = [[Federal Signal Valor (44")]]
COMPONENT.Category = "Lightbar"
COMPONENT.Model = "models/schmal/fedsig_valor_44.mdl"

--[[
	Lights (source: .src/modelsrc/fedsig_valor)
		The warning lights are meshes from models/schmal/fedsig_valor_44_lights.mdl,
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

-- Prototype of component options
COMPONENT.DefineOptions = {
	-- Unique option name
	Feet = {
		-- Annotations of the function arguments (for possible validation and UI integration later)
		Arguments = { [1] = { "amount", "number" } },
		-- What the option does
		Description = "Adjusts the feet extension height.",
		-- The action performed, which will probably be a function but macros may come later
		Action = function( self, height )
			local scale = self.Scale or 1
			self.Bones = self.Bones or {}
			self.Bones["valor_44_feet_left"] = { Vector( height/-4.2857, 0, height ) * scale, Angle( 0, 0, 0 ), 1 }
			self.Bones["valor_44_feet_right"] = { Vector( height/4.2857, 0, height ) * scale, Angle( 0, 0, 0 ), 1 }
		end
	},
	ForwardHotFeet = {
		Arguments = { [1] = { "enabled", "boolean" } },
		Description = "Enable or disable the forward hotfeet.",
		Action = function( self, enabled )
			self.BodyGroups = self.BodyGroups or {}
			self.BodyGroups["forward_hotfeet"] = enabled and 0 or 1
		end
	},
	AlleyHotFeet = {
		Arguments = { [1] = { "enabled", "boolean" } },
		Description = "Enable or disable the alley hotfeet.",
		Action = function( self, enabled )
			self.BodyGroups = self.BodyGroups or {}
			self.BodyGroups["alley_hotfeet"] = enabled and 0 or 1
		end
	},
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
			Model = "models/schmal/fedsig_valor_44_lights.mdl",
			MeshName = "schmal/photon/fedsig_integrity/light_module",
			DrawMaterial = moduleEmissive
		}
	},
	["2D"] = {
		HotFoot = {
			-- Detail = PhotonMaterial.GenerateLightQuad("photon/lights/visionslr_sm_shape.png").MaterialName,
			Detail = PhotonMaterial.GenerateLightQuad("photon/lights/visionslr_sm_detail.png").MaterialName,
			Shape = PhotonMaterial.GenerateLightQuad("photon/lights/visionslr_sm_shape.png").MaterialName,
			Width = 5,
			Height = 5/2,
			Scale = 1,
			States = {
				DW = { Inherit = "W", Intensity = 0.4 }
			},
			-- RequiredBodyGroups = {
				-- Requires HotFeet body-group
				-- [2] = 0
			-- }
		}
	},
	["Projected"] = {
		TakedownIllumination = {
			Material = "photon/flashlight/led_linear.png",
			Brightness = 1.5,
			FOV = 45
		},
		FloodIllumination = {
			Material = "photon/flashlight/led_linear.png",
			Brightness = 4
		},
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

	[25] = { "HotFoot", Vector( 0, -1.6, 0 ), Angle( 0, 180, 0 ), BoneParent = "valor_44_hootfoot_fwd_left", RequiredBodyGroups = { ["forward_hotfeet"] = 0 } },
	[26] = { "HotFoot", Vector( 0, -1.6, 0 ), Angle( 0, 180, 0 ), BoneParent = "valor_44_hootfoot_fwd_right", RequiredBodyGroups = { ["forward_hotfeet"] = 0 } },

	[27] = { "HotFoot", Vector( 1.62, -0.1, -.35 ), Angle( 0, -95.4, 0 ), BoneParent = "valor_44_hootfoot_alley_left", Width = 4.7, RequiredBodyGroups = { ["alley_hotfeet"] = 0 } },
	[28] = { "HotFoot", Vector( 1.62, -0.1, -.35 ), Angle( 0, -95.4, 0 ), BoneParent = "valor_44_hootfoot_alley_right", Width = 4.7, RequiredBodyGroups = { ["alley_hotfeet"] = 0 } },

	[29] = { "TakedownIllumination",  Vector( -0.64, 19.5, 1.2 ), Angle( 0, -90, 0 ) },
	[30] = { "TakedownIllumination",  Vector( -0.64, -19.5, 1.2 ), Angle( 0, -90, 0 ) },

	[31] = { "TakedownIllumination", Vector( -7.06, 26.7, 1.2 ), Angle( 0, -11, 0 ) },
	[32] = { "TakedownIllumination", Vector( -7.06, -26.7, 1.2 ), Angle( 0, 180 + 11, 0 ) },

	[33] = { "FloodIllumination", Vector( 10, 0, 1.2 ), Angle( 0, -90, 0 ), FOV = 90, Brightness = 1.5, Material = "photon/flashlight/wide.png" }
	
}

COMPONENT.States = {
	[1] = "R",
	[2] = "B",
	[3] = "W",
	[4] = "A",
	[5] = "A"
}

COMPONENT.StateMap = "[1/2/3] 1 3 5 7 9 11 13 25 27 [2/1/3] 2 4 6 8 10 12 14 26 28 [1/2/4] 15 17 19 21 23 [2/1/5] 16 18 20 22 24 [W] 29 30 31 32 33"

local sequence = Photon2.SequenceBuilder.New

COMPONENT.Segments = {
	All = {
		Frames = {
			[1] = "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28",
			[2] = "1 3 5 7 9 11 13 15 17 19 21 23 25 27",
			[3] = "2 4 6 8 10 12 14 16 18 20 22 24 26 28",
			[4] = "1 5 9 13 17 21 24 20 16 12 8 4",
			[5] = "2 6 10 14 18 22 23 19 15 11 7 3"
			
		},
		Sequences = {
			["ON"] = { 1 },
			["TRI_FLASH"] = sequence():TripleFlash( 2, 3 ),
			["QUAD_FLASH"] = sequence():QuadFlash( 2, 3 ),
			["ALT"] = sequence():Alternate( 2, 3 ):SetTiming( 1 ),
			["MIX"] = sequence():FlashHold( { 4, 5 }, 2, 3 )
		}
	},
	Rear = {
		Frames = {
			[1] = "15 17 19 24 22 20",
			[2] = "20 18 16 21 23 19",
		},
		Sequences = {
			["ON"] = { 1 },
			["FLASH"] = sequence():FlashHold( { 1, 2 }, 3, 3 )
		}
	},
	["Pursuit"] = {
		Frames = {
			[0] = "[PASS] 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24",
			[1] = "1 5 9 13 17 21 25 4 8 12 16 20 24",
			[2] = "3 7 11 15 19 23 2 6 10 14 18 22",
			[3] = "1 3 5 7 9 11 13 15 17 19 21 23",
			[4] = "2 4 6 8 10 12 14 16 18 20 22 24"
		},
		Sequences = {
			["PURSUIT"] = sequence()
							:Alternate( 3, 4, 6 )
							:Alternate( 3, 4, 3 ):Do( 5 )
							:Alternate( 1, 2, 3 ):Do( 3 )
							:Alternate( 3, 4, 3 ):Do( 5 )
							:FlashHold( 1, 3, 2 )
							:FlashHold( 2, 3, 2 )
						}
	},
	["White"] = {
		Frames = {
			[1] = "[W] 1 5 9 13 4 8 12",
			[2] = "[W] 3 7 11 2 6 10 14",
			[3] = "[W] 1 3 5 7 9 11 13",
			[4] = "[W] 2 4 6 8 10 12 14"
		},
		Sequences = {
			["PURSUIT"] = sequence()
							:Alternate( 4, 3, 6 ):Add( 0 )
							:Alternate( 4, 3, 3 ):Add( 0 ):Do( 5 )
							:Alternate( 2, 1, 3 ):Add( 0 ):Do( 3 )
							:Alternate( 4, 3, 3 ):Add( 0 ):Do( 5 )
							:FlashHold( 2, 3, 1 ):Add( 0 )
							:FlashHold( 1, 3, 1 ):Add( 0 ),
			["OFF"] = {}
		}
	},
	["Takedown"] = {
		Frames = {
			[1] = "[W] 10 9 25 26 29 30"
		},
		Sequences = {
			["TAKEDOWN"] = { 1 }
		}
	},
	["Flood"] = {
		Frames = {
			[1] = "[W] 1 2 3 4 5 6 7 8 9 10 11 12 25 26 33"
		},
		Sequences = {
			["FLOOD"] = { 1 }
		}
	},
	["LeftAlley"] = {
		Frames = {
			[1] = "[W] 11 13 31"
		},
		Sequences = {
			["ON"] = { 1 }
		}
	},
	["RightAlley"] = {
		Frames = {
			[1] = "[W] 12 14 32"
		},
		Sequences = {
			["ON"] = { 1 }
		}
	},
	["Marker"] = {
		Frames = {
			[1] = "9 10 11 12 13 14 15 16",
		},
		Sequences = {
			["ON"] = { 1 },
		}
	},
	["FrontCut"] = {
		Frames = {
			[1] = "[OFF] 1 2 3 4 5 6 7 8 9 10 11 12 13 14 25 26 27 28 29 30 31 32 33",
		},
		Sequences = {
			["ENABLED"] = { 1 },
		}
	},
	["RearCut"] = {
		Frames = {
			[1] = "[OFF] 15 16 17 18 19 20 21 22 23 24",
		},
		Sequences = {
			["ENABLED"] = { 1 },
		}
	},
	["SignalMaster"] = Photon2.SegmentBuilder.SignalMaster( 17, 19, 21, 23, 24, 22, 20, 18, 3 )
}

COMPONENT.Patterns = {
	["PURSUIT"] = {
		{ "Pursuit", "PURSUIT" },
	},
	["PURSUIT_W"] = {
		{ "White", "PURSUIT" },
		{ "Pursuit", "PURSUIT" },
	},
}

COMPONENT.Features = {
	ParkMode = true
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE1"] = { 
			Rear = "FLASH" 
		},
		["MODE2"] = { 
			All = "QUAD_FLASH" 
		},
		["MODE3"] = "PURSUIT_W"
	},
	["Emergency.ParkedWarning"] = {
		["MODE3"] = {
			White = "OFF"
		}
	},
	["Emergency.SceneForward"] = {
		["ON"] = {
			["Takedown"] = "TAKEDOWN",
		},
		["FLOOD"] = {
			["Flood"] = "FLOOD"
		}
	},
	["Emergency.SceneLeft"] = {
		["ON"] = { LeftAlley = "ON" }
	},
	["Emergency.SceneRight"] = {
		["ON"] = { RightAlley = "ON" }
	},
	["Emergency.Directional"] = {
		["LEFT"] = { SignalMaster = "LEFT" },
		["RIGHT"] = { SignalMaster = "RIGHT" },
		["CENOUT"] = { SignalMaster = "CENOUT" },
	},
	["Emergency.Marker"] = {
		["ON"] = { Marker = "ON" }
	},
	["Emergency.Cut"] = {
		["FRONT"] = { FrontCut = "ENABLED" },
		["REAR"] = { RearCut = "ENABLED" }
	},
}

COMPONENT.Options = {
	-- Test = "ON"
}