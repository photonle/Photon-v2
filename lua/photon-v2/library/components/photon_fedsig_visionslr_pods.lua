if (Photon2.ReloadComponentFile()) then return end

--[[
	Federal Signal Vision SLR lightbars that are built from separate pods:

		photon_fedsig_visionslr_3			Three-Pod (VSLR3)
		photon_fedsig_visionslr_split_6		Split, three pods in each half (VSLR6)
		photon_fedsig_visionslr_split_8		Split, four pods in each half (VSLR8)

	The full-size bar is photon_fedsig_visionslr.

	Pod numbers from above:

		      3-pod                  6-pod                          8-pod

		    1       3        1                   6        1                         8
		        2               2             5              2                   7
		      FRONT                3       4                    3             6
		                             FRONT                         4       5
		                                                             FRONT

	In a frame, "1" is pod 1's light and "Rotor1" the motor that turns its reflector. Pod 2 of
	the 3-pod, 2 and 5 of the 6-pod, and 2, 4, 5 and 7 of the 8-pod are multicolor pods: white
	while they face forward and red while they face the rear.

	The two sides mirror each other: every pod turns from the front outward, and the Three-Pod's
	middle one as the passenger's side. States that end in Left are for the driver's side.

	Options, set on a vehicle's equipment entry:

		Domes		one color for every dome, or one for each pod
		Patterns	which of the maker's 15 patterns each warning mode plays
		Spread		how far to move the halves of a split bar apart
		Angle		how many degrees to turn the halves' outer ends forward, seen from above
		Tilt		how many degrees to lean the halves forward, front down and rear up

	Body groups:

		mount		0 brackets, 1 blank

	Bones: half_left and half_right move the halves of a split bar (+X is the driver's side for
	both), and deck_left and deck_right lean them on their feet. A vehicle that sets Bones itself
	replaces what Spread, Angle and Tilt did. The brackets are mount_left and mount_right on the
	3-pod, and mount_left_inner, mount_left_outer, mount_right_inner and mount_right_outer on the
	split bars. Those have a second bone for the upper end, with _top after the name: move both.

--]]

local _, warn = Photon2.Debug.Declare( "Component" )

--[[
		Used by the options
--]]

local MATERIALS = "schmal/photon/fedsig_visionslr/"
local DOME_COLORS = { ["clear"] = true, ["red"] = true, ["blue"] = true, ["amber"] = true }

-- Moves, turns and tilts the halves of a split bar. change has what is new, and the rest stays as it
-- is, so that Spread, Angle and Tilt can be used together.
local function moveHalves( self, change )
	local placed = table.Merge( { Spread = 0, Angle = 0, Tilt = 0 }, table.Merge( table.Copy( self.Halves or {} ), change ) )
	self.Halves = placed
	local bones = table.Copy( self.Bones or {} )
	for name, side in pairs( { ["left"] = 1, ["right"] = -1 } ) do
		local turn = -side * placed.Angle
		bones["half_" .. name] = { Vector( side * placed.Spread, 0, 0 ), Angle( 0, turn, 0 ) }
		-- around the line across the vehicle, however far the half is turned
		local lean = Angle()
		lean:RotateAroundAxis( Angle( 0, 90 - turn, 0 ):Forward(), placed.Tilt )
		bones["deck_" .. name] = { Vector(), lean }
	end
	self.Bones = bones
end

-- For the Domes option. colors has one color, or one for each pod.
local function setDomes( component, colors )
	for i=1, 8 do
		if ( not component.SubMaterials[MATERIALS .. "lens_pod_" .. i] ) then return end
		local color = colors[i]
		if ( colors[2] == nil ) then color = colors[1] end
		color = color or "clear"
		if ( not DOME_COLORS[color] ) then
			warn( "Dome color [%s] is not clear, red, blue or amber.", tostring( color ) )
			color = "clear"
		end
		component.SubMaterials[MATERIALS .. "lens_pod_" .. i] = MATERIALS .. "lens_color_" .. color
		component.SubMaterials[MATERIALS .. "lens_pod_" .. i .. "_glass"] = MATERIALS .. "glass_color_" .. color
	end
end

-- For the Patterns option. A mode without a number keeps its pattern.
local function setPatterns( component, patterns )
	for i=1, 3 do
		local pattern = patterns[i]
		if ( pattern ~= nil ) then
			if ( component.Segments.Rotators.Sequences["PATTERN_" .. tostring( pattern )] ) then
				component.Inputs["Emergency.Warning"]["MODE" .. i].Rotators = "PATTERN_" .. pattern
			else
				warn( "Pattern [%s] is not a number from 1 to 15.", tostring( pattern ) )
			end
		end
	end
end

-- The color a multicolor pod has at each angle, by color slot. 0 is forward and 90 the passenger's side.
local FRONT_AND_REAR = { { 0, "3" }, { 90, "4" }, { 270, "3" } }
-- For a pod that sweeps past the side: the forward color all the way. It takes two entries to work.
local ALL_FRONT = { { 0, "3" }, { 180, "3" } }


-- A light in state "Angle3" has the color that pod 3's rotator gives for the way it faces. Every pod
-- has five elements, the rotator first.
local ANGLES = {}
for pod=1, 8 do
	ANGLES["Angle" .. pod] = { Proxy = { Type = "FROM_LIGHT", Key = pod * 5 - 4, Value = "AngleOutput" } }
end

--[[
		Three-Pod. The split bars are based on it.
--]]

local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Name = "photon_fedsig_visionslr_3"
COMPONENT.Author = "Noble"

COMPONENT.Credits = {
	Code = "Noble",
	Model = "Noble",
}

COMPONENT.Title = [[Federal Signal Three-Pod Vision SLR]]
COMPONENT.Category = "Lightbar"
COMPONENT.Model = "models/schmal/fedsig_visionslr_3.mdl"

COMPONENT.Preview = {
	Position = Vector(),
	Angles = Angle( 0, 180, 0 ),
	Zoom = 1.4
}

-- The factory's domes. The Domes option changes them.
COMPONENT.SubMaterials = {
	[MATERIALS .. "lens_pod_1"] = MATERIALS .. "lens_color_red",
	[MATERIALS .. "lens_pod_1_glass"] = MATERIALS .. "glass_color_red",
	[MATERIALS .. "lens_pod_2"] = MATERIALS .. "lens_color_clear",
	[MATERIALS .. "lens_pod_2_glass"] = MATERIALS .. "glass_color_clear",
	[MATERIALS .. "lens_pod_3"] = MATERIALS .. "lens_color_red",
	[MATERIALS .. "lens_pod_3_glass"] = MATERIALS .. "glass_color_red",
}

-- Set on a vehicle's equipment entry, such as Options = { Domes = "clear", Patterns = { 7, 2, 4 } }
COMPONENT.DefineOptions = {
	["Domes"] = {
		Arguments = { { "pod_1", "string" }, { "pod_2", "string" }, { "pod_3", "string" } },
		Description = "Colors the domes: one color for all of them, or one for each pod. (clear, red, blue, amber)",
		Action = function( self, ... )
			setDomes( self, { ... } )
		end
	},
	["Patterns"] = {
		Arguments = { { "mode_1", "number" }, { "mode_2", "number" }, { "mode_3", "number" } },
		Description = "The factory pattern, 1 to 15, that each warning mode plays.",
		Action = function( self, ... )
			setPatterns( self, { ... } )
		end
	},
}

-- The color slots. A vehicle can change them on its equipment entry: States = { "R", "B" } makes
-- the passenger's side blue.
COMPONENT.States = {
	[1] = "R",		-- driver's side
	[2] = "R",		-- passenger's side
	[3] = "W",		-- multicolor pods, facing forward
	[4] = "R"		-- multicolor pods, facing the rear or with their white cut off
}

COMPONENT.StateMap = [[
	[1] 1
	[2] 3
	[3] 2 Flood2
	[ROT] Rotor1 Rotor2 Rotor3
]]

COMPONENT.Templates = {
	["Bone"] = {
		["Rotator"] = {
			Axis = "y",
			Speed = 450,
			DeactivationState = "Park"
		},
		["RotatorLeft"] = {
			Axis = "y",
			Speed = 450,
			DeactivationState = "ParkLeft"
		}
	},
	["Mesh"] = {
		["LEDs"] = {
			Model = "models/schmal/fedsig_visionslr_pod_emis.mdl",
			MeshName = "schmal/photon/fedsig_visionslr/leds_emis",
			DrawMaterial = "schmal/photon/fedsig_visionslr/pod_emis",
			Brightness = 3
		},
		["Reflector"] = {
			Model = "models/schmal/fedsig_visionslr_pod_emis.mdl",
			MeshName = "schmal/photon/fedsig_visionslr/pod_emis",
			DrawMaterial = "schmal/photon/fedsig_visionslr/pod_emis",
			Brightness = 3
		}
	},
	["Projected"] = {
		["Beam"] = {
			HorizontalFOV = 50,
			VerticalFOV = 40,
			Brightness = 0.22,
			FarZ = 500,
			NearZ = 1,
			Material = "photon/flashlight/led_linear.png"
		},
		["Flood"] = {
			Material = "photon/flashlight/led_linear.png",
			Brightness = 2
		}
	}
}

COMPONENT.ElementStates = {
	["Bone"] = {
		["Park"] = { Activity = "Fixed", Target = 0, Speed = 200, Direction = 1, DeactivateOnTarget = true },
		["ParkLeft"] = { Activity = "Fixed", Target = 0, Speed = 200, Direction = -1, DeactivateOnTarget = true },

		-- 75, 90 and 120 flashes a minute, at one flash a turn
		["Rotate75"] = { Activity = "Rotate", Speed = 450, AngleOutputMap = FRONT_AND_REAR },
		["Rotate75Left"] = { Activity = "Rotate", Speed = 450, Direction = -1, AngleOutputMap = FRONT_AND_REAR },
		["Rotate90"] = { Activity = "Rotate", Speed = 540, AngleOutputMap = FRONT_AND_REAR },
		["Rotate90Left"] = { Activity = "Rotate", Speed = 540, Direction = -1, AngleOutputMap = FRONT_AND_REAR },
		["Rotate120"] = { Activity = "Rotate", Speed = 720, AngleOutputMap = FRONT_AND_REAR },
		["Rotate120Left"] = { Activity = "Rotate", Speed = 720, Direction = -1, AngleOutputMap = FRONT_AND_REAR },

		-- Back and forth over a quarter turn, once a second: forward, left, right, and between them
		["SweepF"] = { Activity = "Sweep", SweepStart = 315, SweepEnd = 45, Speed = 225, SweepPause = 0.1, Direction = -1, AngleOutputMap = FRONT_AND_REAR },
		["SweepFLeft"] = { Activity = "Sweep", SweepStart = 315, SweepEnd = 45, Speed = 225, SweepPause = 0.1, Direction = 1, AngleOutputMap = FRONT_AND_REAR },
		["SweepL"] = { Activity = "Sweep", SweepStart = 225, SweepEnd = 315, Speed = 225, SweepPause = 0.1, Direction = 1, AngleOutputMap = ALL_FRONT },
		["SweepR"] = { Activity = "Sweep", SweepStart = 45, SweepEnd = 135, Speed = 225, SweepPause = 0.1, Direction = -1, AngleOutputMap = ALL_FRONT },
		["SweepFL"] = { Activity = "Sweep", SweepStart = 285, SweepEnd = 15, Speed = 225, SweepPause = 0.1, Direction = 1, AngleOutputMap = FRONT_AND_REAR },
		["SweepFR"] = { Activity = "Sweep", SweepStart = 345, SweepEnd = 75, Speed = 225, SweepPause = 0.1, Direction = -1, AngleOutputMap = FRONT_AND_REAR },
		["SweepLF"] = { Activity = "Sweep", SweepStart = 255, SweepEnd = 345, Speed = 225, SweepPause = 0.1, Direction = 1, AngleOutputMap = ALL_FRONT },
		["SweepRF"] = { Activity = "Sweep", SweepStart = 15, SweepEnd = 105, Speed = 225, SweepPause = 0.1, Direction = -1, AngleOutputMap = ALL_FRONT },

		-- Dark while facing the side that is cut off
		["RearCutLeft"] = { Activity = "Rotate", Speed = 540, Direction = -1, AngleOutputMap = { { 0, "1" }, { 90, "OFF" }, { 270, "1" } } },
		["RearCutRight"] = { Activity = "Rotate", Speed = 540, AngleOutputMap = { { 0, "2" }, { 90, "OFF" }, { 270, "2" } } },
		["RearCutWhite"] = { Activity = "Rotate", Speed = 540, AngleOutputMap = { { 0, "3" }, { 90, "OFF" }, { 270, "3" } } },
		["RearCutWhiteLeft"] = { Activity = "Rotate", Speed = 540, Direction = -1, AngleOutputMap = { { 0, "3" }, { 90, "OFF" }, { 270, "3" } } },
		["RearCutMulticolor"] = { Activity = "Rotate", Speed = 540, AngleOutputMap = { { 0, "4" }, { 90, "OFF" }, { 270, "4" } } },
		["RearCutMulticolorLeft"] = { Activity = "Rotate", Speed = 540, Direction = -1, AngleOutputMap = { { 0, "4" }, { 90, "OFF" }, { 270, "4" } } },
		["FrontCutLeft"] = { Activity = "Rotate", Speed = 540, Direction = -1, AngleOutputMap = { { 0, "OFF" }, { 90, "1" }, { 270, "OFF" } } },
		["FrontCutRight"] = { Activity = "Rotate", Speed = 540, AngleOutputMap = { { 0, "OFF" }, { 90, "2" }, { 270, "OFF" } } },
		["FrontCutMulticolor"] = { Activity = "Rotate", Speed = 540, AngleOutputMap = { { 0, "OFF" }, { 90, "4" }, { 270, "OFF" } } },
		["FrontCutMulticolorLeft"] = { Activity = "Rotate", Speed = 540, Direction = -1, AngleOutputMap = { { 0, "OFF" }, { 90, "4" }, { 270, "OFF" } } },

		-- Held still, turned there the shorter way
		["PointForward"] = { Activity = "Fixed", Target = 0, Speed = 350, Direction = 0 },
		["PointLeft"] = { Activity = "Fixed", Target = 270, Speed = 350, Direction = 0 },
		["PointRight"] = { Activity = "Fixed", Target = 90, Speed = 350, Direction = 0 },
		["PointFrontLeft"] = { Activity = "Fixed", Target = 315, Speed = 350, Direction = 0 },
		["PointFrontRight"] = { Activity = "Fixed", Target = 45, Speed = 350, Direction = 0 },
	},
	["Mesh"] = ANGLES,
	["Projected"] = table.Copy( ANGLES )
}

-- A pod can only point one way, so the alley lights come before the forward ones
COMPONENT.InputPriorities = {
	["Virtual.RearCut"] = 46,
	["Virtual.FrontCut"] = 45,
	["Emergency.SceneLeft"] = 140,
	["Emergency.SceneRight"] = 130,
	["Emergency.SceneForward"] = 120
}

-- The cuts only work while the bar is flashing
COMPONENT.VirtualOutputs = {
	["Virtual.RearCut"] = {
		{
			Mode = "ON",
			Conditions = {
				["Emergency.Cut"] = { "REAR" },
				["Emergency.Warning"] = { "MODE1", "MODE2" }
			}
		},
		{
			Mode = "WHITE",
			Conditions = {
				["Emergency.Cut"] = { "REAR" },
				["Emergency.Warning"] = { "MODE3" }
			}
		}
	},
	["Virtual.FrontCut"] = {
		{
			Mode = "ON",
			Conditions = {
				["Emergency.Cut"] = { "FRONT" },
				["Emergency.Warning"] = { "MODE1", "MODE2", "MODE3" }
			}
		}
	}
}

COMPONENT.Elements = {
	[1] = { "RotatorLeft", Bone = "pod_1" },
	[2] = { "LEDs", Vector( -3.824, 7.164, 1.196 ), Angle( 0, 0, 0 ) },
	[3] = { "Reflector", Vector( 0.88, 0, 1.732 ), Angle( 0, 0, 0 ), BoneParent = "pod_1" },
	[4] = { "Beam", Vector( 0.741, 0, 1.667 ), Angle( 0, -90, 0 ), BoneParent = "pod_1" },
	[5] = { "Flood", Vector( 0.741, 0, 1.667 ), Angle( 0, -90, 0 ), BoneParent = "pod_1" },
	[6] = { "Rotator", Bone = "pod_2" },
	[7] = { "LEDs", Vector( 2.167, 0.000, 1.196 ), Angle( 0, 0, 0 ) },
	[8] = { "Reflector", Vector( 0.88, 0, 1.732 ), Angle( 0, 0, 0 ), BoneParent = "pod_2" },
	[9] = { "Beam", Vector( 0.741, 0, 1.667 ), Angle( 0, -90, 0 ), BoneParent = "pod_2" },
	[10] = { "Flood", Vector( 0.741, 0, 1.667 ), Angle( 0, -90, 0 ), BoneParent = "pod_2" },
	[11] = { "Rotator", Bone = "pod_3" },
	[12] = { "LEDs", Vector( -3.824, -7.164, 1.196 ), Angle( 0, 0, 0 ) },
	[13] = { "Reflector", Vector( 0.88, 0, 1.732 ), Angle( 0, 0, 0 ), BoneParent = "pod_3" },
	[14] = { "Beam", Vector( 0.741, 0, 1.667 ), Angle( 0, -90, 0 ), BoneParent = "pod_3" },
	[15] = { "Flood", Vector( 0.741, 0, 1.667 ), Angle( 0, -90, 0 ), BoneParent = "pod_3" },
}

COMPONENT.ElementGroups = {
	["1"] = { 2, 3, 4 }, ["Rotor1"] = { 1 }, ["Flood1"] = { 5 },
	["2"] = { 7, 8, 9 }, ["Rotor2"] = { 6 }, ["Flood2"] = { 10 },
	["3"] = { 12, 13, 14 }, ["Rotor3"] = { 11 }, ["Flood3"] = { 15 },
}

COMPONENT.Segments = {
	-- What each rotator does in the maker's 15 patterns
	Rotators = {
		Frames = {
			[1] = "[Rotate120Left] Rotor1 [Rotate75] Rotor2 [Rotate120] Rotor3",
			[2] = "[Rotate90Left] Rotor1 [Rotate75] Rotor2 [Rotate90] Rotor3",
			[3] = "[Rotate75Left] Rotor1 [SweepF] Rotor2 [Rotate75] Rotor3",
			[4] = "[Rotate90Left] Rotor1 [Rotate90] Rotor2 Rotor3",
			[5] = "[Rotate90Left] Rotor1 [SweepF] Rotor2 [Rotate90] Rotor3",
			[6] = "[SweepFL] Rotor1 [SweepF] Rotor2 [SweepFR] Rotor3",
			[7] = "[Rotate75Left] Rotor1 [Rotate75] Rotor2 Rotor3",
			[8] = "[SweepFL] Rotor1 [Rotate75] Rotor2 [SweepFR] Rotor3",
			[9] = "[SweepFLeft] Rotor1 [Rotate75] Rotor2 [SweepF] Rotor3",
			[10] = "[Rotate75Left] Rotor1 [Rotate90] Rotor2 [Rotate75] Rotor3",
			[11] = "[SweepFL] Rotor1 [Rotate90] Rotor2 [SweepFR] Rotor3",
			[12] = "[SweepFLeft] Rotor1 [Rotate90] Rotor2 [SweepF] Rotor3",
			[13] = "[Rotate90Left] Rotor1 [Rotate120] Rotor2 [Rotate90] Rotor3",
			[14] = "[SweepFLeft] Rotor1 [SweepF] Rotor2 Rotor3",
			[15] = "[Rotate75Left] Rotor1 [Rotate120] Rotor2 [Rotate75] Rotor3",
		},
		Sequences = {
			["PATTERN_1"] = { 1 },
			["PATTERN_2"] = { 2 },
			["PATTERN_3"] = { 3 },
			["PATTERN_4"] = { 4 },
			["PATTERN_5"] = { 5 },
			["PATTERN_6"] = { 6 },
			["PATTERN_7"] = { 7 },
			["PATTERN_8"] = { 8 },
			["PATTERN_9"] = { 9 },
			["PATTERN_10"] = { 10 },
			["PATTERN_11"] = { 11 },
			["PATTERN_12"] = { 12 },
			["PATTERN_13"] = { 13 },
			["PATTERN_14"] = { 14 },
			["PATTERN_15"] = { 15 },
		}
	},
	Lights = {
		Frames = {
			-- The multicolor pods take their color from the way they face
			[1] = "1 3 [Angle2] 2",
			-- White cut off
			[2] = "1 3 [4] 2",
		},
		Sequences = {
			["WHITE"] = { 1 },
			["NO_WHITE"] = { 2 },
		}
	},
	-- The cuts keep every pod turning, and its light on only while it faces the other way
	Cut = {
		Frames = {
			-- Rear, with white
			[1] = [[
				[RearCutLeft] Rotor1
				[RearCutRight] Rotor3
				[RearCutWhite] Rotor2
				[Angle1] 1 [Angle2] 2 [Angle3] 3
			]],
			-- Rear
			[2] = [[
				[RearCutLeft] Rotor1
				[RearCutRight] Rotor3
				[RearCutMulticolor] Rotor2
				[Angle1] 1 [Angle2] 2 [Angle3] 3
			]],
			-- Front
			[3] = [[
				[FrontCutLeft] Rotor1
				[FrontCutRight] Rotor3
				[FrontCutMulticolor] Rotor2
				[Angle1] 1 [Angle2] 2 [Angle3] 3
			]],
		},
		Sequences = {
			["REAR_WHITE"] = { 1 },
			["REAR"] = { 2 },
			["FRONT"] = { 3 },
		}
	},
	SceneForward = {
		Frames = {
			[1] = "[PointForward] Rotor2 [W] 2 Flood2"
		},
		Sequences = {
			["ON"] = { 1 }
		}
	},
	SceneLeft = {
		Frames = {
			[1] = "[PointLeft] Rotor2 [W] 2 Flood2"
		},
		Sequences = {
			["ON"] = { 1 }
		}
	},
	SceneRight = {
		Frames = {
			[1] = "[PointRight] Rotor2 [W] 2 Flood2"
		},
		Sequences = {
			["ON"] = { 1 }
		}
	},
	-- The outermost pods, turned out to the corners
	Marker = {
		Frames = {
			[1] = "[PointFrontLeft] Rotor1 [PointFrontRight] Rotor3 [1] 1 3"
		},
		Sequences = {
			["ON"] = { 1 }
		}
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		-- The white is cut off until the third mode
		["MODE1"] = { Rotators = "PATTERN_3", Lights = "NO_WHITE" },
		["MODE2"] = { Rotators = "PATTERN_5", Lights = "NO_WHITE" },
		["MODE3"] = { Rotators = "PATTERN_5", Lights = "WHITE" }
	},
	["Virtual.RearCut"] = {
		["ON"] = { Cut = "REAR" },
		["WHITE"] = { Cut = "REAR_WHITE" }
	},
	["Virtual.FrontCut"] = {
		["ON"] = { Cut = "FRONT" }
	},
	["Emergency.SceneForward"] = {
		["ON"] = { SceneForward = "ON" },
		["FLOOD"] = { SceneForward = "ON" }
	},
	["Emergency.SceneLeft"] = {
		["ON"] = { SceneLeft = "ON" }
	},
	["Emergency.SceneRight"] = {
		["ON"] = { SceneRight = "ON" }
	},
	["Emergency.Marker"] = {
		["ON"] = { Marker = "ON" }
	}
}

Photon2.RegisterComponent( COMPONENT )

--[[
		Split, three pods in each half
--]]

COMPONENT = Photon2.LibraryComponent()

COMPONENT.Name = "photon_fedsig_visionslr_split_6"
COMPONENT.Base = "photon_fedsig_visionslr_3"
COMPONENT.Author = "Noble"
COMPONENT.Title = [[Federal Signal Split Vision SLR (6-Pod)]]
COMPONENT.Model = "models/schmal/fedsig_visionslr_split_6.mdl"
COMPONENT.Preview = { Zoom = 1 }

COMPONENT.SubMaterials = {
	[MATERIALS .. "lens_pod_1"] = MATERIALS .. "lens_color_red",
	[MATERIALS .. "lens_pod_1_glass"] = MATERIALS .. "glass_color_red",
	[MATERIALS .. "lens_pod_2"] = MATERIALS .. "lens_color_clear",
	[MATERIALS .. "lens_pod_2_glass"] = MATERIALS .. "glass_color_clear",
	[MATERIALS .. "lens_pod_3"] = MATERIALS .. "lens_color_red",
	[MATERIALS .. "lens_pod_3_glass"] = MATERIALS .. "glass_color_red",
	[MATERIALS .. "lens_pod_4"] = MATERIALS .. "lens_color_red",
	[MATERIALS .. "lens_pod_4_glass"] = MATERIALS .. "glass_color_red",
	[MATERIALS .. "lens_pod_5"] = MATERIALS .. "lens_color_clear",
	[MATERIALS .. "lens_pod_5_glass"] = MATERIALS .. "glass_color_clear",
	[MATERIALS .. "lens_pod_6"] = MATERIALS .. "lens_color_red",
	[MATERIALS .. "lens_pod_6_glass"] = MATERIALS .. "glass_color_red",
}

COMPONENT.DefineOptions = {
	["Domes"] = { Arguments = { { "pod_1", "string" }, { "pod_2", "string" }, { "pod_3", "string" }, { "pod_4", "string" }, { "pod_5", "string" }, { "pod_6", "string" } } },
	["Spread"] = {
		Arguments = { { "distance", "number" } },
		Description = "Moves each half outward by this many units, to leave room between them. A negative number moves them together.",
		Action = function( self, distance )
			moveHalves( self, { Spread = distance } )
		end
	},
	["Angle"] = {
		Arguments = { { "degrees", "number" } },
		Description = "Turns each half around its inner pod, so that its outer end comes forward by this many degrees. A negative number turns it back.",
		Action = function( self, degrees )
			moveHalves( self, { Angle = degrees } )
		end
	},
	["Tilt"] = {
		Arguments = { { "degrees", "number" } },
		Description = "Leans each half forward by this many degrees: its front goes down and its rear end up, while its feet stay flat. A negative number leans it back.",
		Action = function( self, degrees )
			moveHalves( self, { Tilt = degrees } )
		end
	}
}

COMPONENT.StateMap = [[
	[1] 1 3
	[2] 4 6
	[3] 2 5 Flood2 Flood5
	[ROT] Rotor1 Rotor2 Rotor3 Rotor4 Rotor5 Rotor6
]]

COMPONENT.Elements = {
	[2] = { "LEDs", Vector( -11.981, 14.327, 1.196 ), Angle( 0, 0, 0 ), BoneParent = "deck_left" },
	[6] = { "RotatorLeft", Bone = "pod_2" },
	[7] = { "LEDs", Vector( -5.990, 7.164, 1.196 ), Angle( 0, 0, 0 ), BoneParent = "deck_left" },
	[11] = { "RotatorLeft", Bone = "pod_3" },
	[12] = { "LEDs", Vector( 0.000, 0.000, 1.196 ), Angle( 0, 0, 0 ), BoneParent = "deck_left" },
	[16] = { "Rotator", Bone = "pod_4" },
	[17] = { "LEDs", Vector( 0.000, 0.000, 1.196 ), Angle( 0, 0, 0 ), BoneParent = "deck_right" },
	[18] = { "Reflector", Vector( 0.88, 0, 1.732 ), Angle( 0, 0, 0 ), BoneParent = "pod_4" },
	[19] = { "Beam", Vector( 0.741, 0, 1.667 ), Angle( 0, -90, 0 ), BoneParent = "pod_4" },
	[20] = { "Flood", Vector( 0.741, 0, 1.667 ), Angle( 0, -90, 0 ), BoneParent = "pod_4" },
	[21] = { "Rotator", Bone = "pod_5" },
	[22] = { "LEDs", Vector( -5.990, -7.164, 1.196 ), Angle( 0, 0, 0 ), BoneParent = "deck_right" },
	[23] = { "Reflector", Vector( 0.88, 0, 1.732 ), Angle( 0, 0, 0 ), BoneParent = "pod_5" },
	[24] = { "Beam", Vector( 0.741, 0, 1.667 ), Angle( 0, -90, 0 ), BoneParent = "pod_5" },
	[25] = { "Flood", Vector( 0.741, 0, 1.667 ), Angle( 0, -90, 0 ), BoneParent = "pod_5" },
	[26] = { "Rotator", Bone = "pod_6" },
	[27] = { "LEDs", Vector( -11.981, -14.327, 1.196 ), Angle( 0, 0, 0 ), BoneParent = "deck_right" },
	[28] = { "Reflector", Vector( 0.88, 0, 1.732 ), Angle( 0, 0, 0 ), BoneParent = "pod_6" },
	[29] = { "Beam", Vector( 0.741, 0, 1.667 ), Angle( 0, -90, 0 ), BoneParent = "pod_6" },
	[30] = { "Flood", Vector( 0.741, 0, 1.667 ), Angle( 0, -90, 0 ), BoneParent = "pod_6" },
}

COMPONENT.ElementGroups = {
	["4"] = { 17, 18, 19 }, ["Rotor4"] = { 16 }, ["Flood4"] = { 20 },
	["5"] = { 22, 23, 24 }, ["Rotor5"] = { 21 }, ["Flood5"] = { 25 },
	["6"] = { 27, 28, 29 }, ["Rotor6"] = { 26 }, ["Flood6"] = { 30 },
}

COMPONENT.Segments = {
	-- What each rotator does in the maker's 15 patterns
	Rotators = {
		Frames = {
			[1] = "[Rotate120Left] Rotor1 [Rotate75Left] Rotor2 [Rotate90Left] Rotor3 [Rotate90] Rotor4 [Rotate75] Rotor5 [Rotate120] Rotor6",
			[2] = "[Rotate75Left] Rotor1 [Rotate90Left] Rotor2 [Rotate75Left] Rotor3 [Rotate75] Rotor4 [Rotate90] Rotor5 [Rotate75] Rotor6",
			[3] = "[SweepL] Rotor1 [Rotate75Left] Rotor2 [SweepFLeft] Rotor3 [SweepF] Rotor4 [Rotate75] Rotor5 [SweepR] Rotor6",
			[4] = "[Rotate90Left] Rotor1 Rotor2 Rotor3 [Rotate90] Rotor4 Rotor5 Rotor6",
			[5] = "[SweepL] Rotor1 [Rotate90Left] Rotor2 [SweepFLeft] Rotor3 [SweepF] Rotor4 [Rotate90] Rotor5 [SweepR] Rotor6",
			[6] = "[SweepLF] Rotor1 [SweepFL] Rotor2 [SweepFLeft] Rotor3 [SweepF] Rotor4 [SweepFR] Rotor5 [SweepRF] Rotor6",
			[7] = "[Rotate75Left] Rotor1 Rotor2 Rotor3 [Rotate75] Rotor4 Rotor5 Rotor6",
			[8] = "[Rotate75Left] Rotor1 [SweepL] Rotor2 [Rotate75Left] Rotor3 [Rotate75] Rotor4 [SweepR] Rotor5 [Rotate75] Rotor6",
			[9] = "[Rotate75Left] Rotor1 [SweepFLeft] Rotor2 [Rotate75Left] Rotor3 [Rotate75] Rotor4 [SweepF] Rotor5 [Rotate75] Rotor6",
			[10] = "[Rotate90Left] Rotor1 [Rotate75Left] Rotor2 [Rotate90Left] Rotor3 [Rotate90] Rotor4 [Rotate75] Rotor5 [Rotate90] Rotor6",
			[11] = "[Rotate90Left] Rotor1 [SweepL] Rotor2 [Rotate90Left] Rotor3 [Rotate90] Rotor4 [SweepR] Rotor5 [Rotate90] Rotor6",
			[12] = "[Rotate90Left] Rotor1 [SweepFLeft] Rotor2 [Rotate90Left] Rotor3 [Rotate90] Rotor4 [SweepF] Rotor5 [Rotate90] Rotor6",
			[13] = "[Rotate90Left] Rotor1 [Rotate120Left] Rotor2 [Rotate75Left] Rotor3 [Rotate75] Rotor4 [Rotate120] Rotor5 [Rotate90] Rotor6",
			[14] = "[SweepL] Rotor1 Rotor2 Rotor3 [SweepR] Rotor4 Rotor5 Rotor6",
			[15] = "[Rotate75Left] Rotor1 [SweepFLeft] Rotor2 [Rotate90Left] Rotor3 [Rotate90] Rotor4 [SweepF] Rotor5 [Rotate75] Rotor6",
		}
	},
	Lights = {
		Frames = {
			-- The multicolor pods take their color from the way they face
			[1] = "1 3 4 6 [Angle2] 2 [Angle5] 5",
			-- White cut off
			[2] = "1 3 4 6 [4] 2 5",
		}
	},
	-- The cuts keep every pod turning, and its light on only while it faces the other way
	Cut = {
		Frames = {
			-- Rear, with white
			[1] = [[
				[RearCutLeft] Rotor1 Rotor3
				[RearCutRight] Rotor4 Rotor6
				[RearCutWhiteLeft] Rotor2
				[RearCutWhite] Rotor5
				[Angle1] 1 [Angle2] 2 [Angle3] 3 [Angle4] 4 [Angle5] 5 [Angle6] 6
			]],
			-- Rear
			[2] = [[
				[RearCutLeft] Rotor1 Rotor3
				[RearCutRight] Rotor4 Rotor6
				[RearCutMulticolorLeft] Rotor2
				[RearCutMulticolor] Rotor5
				[Angle1] 1 [Angle2] 2 [Angle3] 3 [Angle4] 4 [Angle5] 5 [Angle6] 6
			]],
			-- Front
			[3] = [[
				[FrontCutLeft] Rotor1 Rotor3
				[FrontCutRight] Rotor4 Rotor6
				[FrontCutMulticolorLeft] Rotor2
				[FrontCutMulticolor] Rotor5
				[Angle1] 1 [Angle2] 2 [Angle3] 3 [Angle4] 4 [Angle5] 5 [Angle6] 6
			]],
		}
	},
	SceneForward = {
		Frames = {
			[1] = "[PointForward] Rotor2 Rotor5 [W] 2 5 Flood2 Flood5"
		}
	},
	SceneLeft = {
		Frames = {
			[1] = "[PointLeft] Rotor2 [W] 2 Flood2"
		}
	},
	SceneRight = {
		Frames = {
			[1] = "[PointRight] Rotor5 [W] 5 Flood5"
		}
	},
	-- The outermost pods, turned out to the corners
	Marker = {
		Frames = {
			[1] = "[PointFrontLeft] Rotor1 [PointFrontRight] Rotor6 [1] 1 6"
		}
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		-- Its multicolor pods sweep in these, and the others spin
		["MODE1"] = { Rotators = "PATTERN_8", Lights = "NO_WHITE" },
		["MODE2"] = { Rotators = "PATTERN_11", Lights = "NO_WHITE" },
		["MODE3"] = { Rotators = "PATTERN_11", Lights = "WHITE" }
	}
}

Photon2.RegisterComponent( COMPONENT )

--[[
		Split, four pods in each half
--]]

COMPONENT = Photon2.LibraryComponent()

COMPONENT.Name = "photon_fedsig_visionslr_split_8"
COMPONENT.Base = "photon_fedsig_visionslr_split_6"
COMPONENT.Author = "Noble"
COMPONENT.Title = [[Federal Signal Split Vision SLR (8-Pod)]]
COMPONENT.Model = "models/schmal/fedsig_visionslr_split_8.mdl"
COMPONENT.Preview = { Zoom = 0.8 }

COMPONENT.SubMaterials = {
	[MATERIALS .. "lens_pod_1"] = MATERIALS .. "lens_color_red",
	[MATERIALS .. "lens_pod_1_glass"] = MATERIALS .. "glass_color_red",
	[MATERIALS .. "lens_pod_2"] = MATERIALS .. "lens_color_clear",
	[MATERIALS .. "lens_pod_2_glass"] = MATERIALS .. "glass_color_clear",
	[MATERIALS .. "lens_pod_3"] = MATERIALS .. "lens_color_red",
	[MATERIALS .. "lens_pod_3_glass"] = MATERIALS .. "glass_color_red",
	[MATERIALS .. "lens_pod_4"] = MATERIALS .. "lens_color_clear",
	[MATERIALS .. "lens_pod_4_glass"] = MATERIALS .. "glass_color_clear",
	[MATERIALS .. "lens_pod_5"] = MATERIALS .. "lens_color_clear",
	[MATERIALS .. "lens_pod_5_glass"] = MATERIALS .. "glass_color_clear",
	[MATERIALS .. "lens_pod_6"] = MATERIALS .. "lens_color_red",
	[MATERIALS .. "lens_pod_6_glass"] = MATERIALS .. "glass_color_red",
	[MATERIALS .. "lens_pod_7"] = MATERIALS .. "lens_color_clear",
	[MATERIALS .. "lens_pod_7_glass"] = MATERIALS .. "glass_color_clear",
	[MATERIALS .. "lens_pod_8"] = MATERIALS .. "lens_color_red",
	[MATERIALS .. "lens_pod_8_glass"] = MATERIALS .. "glass_color_red",
}

COMPONENT.DefineOptions = {
	["Domes"] = { Arguments = { { "pod_1", "string" }, { "pod_2", "string" }, { "pod_3", "string" }, { "pod_4", "string" }, { "pod_5", "string" }, { "pod_6", "string" }, { "pod_7", "string" }, { "pod_8", "string" } } }
}

COMPONENT.StateMap = [[
	[1] 1 3
	[2] 6 8
	[3] 2 4 5 7 Flood2 Flood4 Flood5 Flood7
	[ROT] Rotor1 Rotor2 Rotor3 Rotor4 Rotor5 Rotor6 Rotor7 Rotor8
]]

COMPONENT.Elements = {
	[2] = { "LEDs", Vector( -17.971, 21.491, 1.196 ), Angle( 0, 0, 0 ), BoneParent = "deck_left" },
	[7] = { "LEDs", Vector( -11.981, 14.327, 1.196 ), Angle( 0, 0, 0 ), BoneParent = "deck_left" },
	[12] = { "LEDs", Vector( -5.990, 7.164, 1.196 ), Angle( 0, 0, 0 ), BoneParent = "deck_left" },
	[16] = { "RotatorLeft", Bone = "pod_4" },
	[17] = { "LEDs", Vector( 0.000, 0.000, 1.196 ), Angle( 0, 0, 0 ), BoneParent = "deck_left" },
	[22] = { "LEDs", Vector( 0.000, 0.000, 1.196 ), Angle( 0, 0, 0 ), BoneParent = "deck_right" },
	[27] = { "LEDs", Vector( -5.990, -7.164, 1.196 ), Angle( 0, 0, 0 ), BoneParent = "deck_right" },
	[31] = { "Rotator", Bone = "pod_7" },
	[32] = { "LEDs", Vector( -11.981, -14.327, 1.196 ), Angle( 0, 0, 0 ), BoneParent = "deck_right" },
	[33] = { "Reflector", Vector( 0.88, 0, 1.732 ), Angle( 0, 0, 0 ), BoneParent = "pod_7" },
	[34] = { "Beam", Vector( 0.741, 0, 1.667 ), Angle( 0, -90, 0 ), BoneParent = "pod_7" },
	[35] = { "Flood", Vector( 0.741, 0, 1.667 ), Angle( 0, -90, 0 ), BoneParent = "pod_7" },
	[36] = { "Rotator", Bone = "pod_8" },
	[37] = { "LEDs", Vector( -17.971, -21.491, 1.196 ), Angle( 0, 0, 0 ), BoneParent = "deck_right" },
	[38] = { "Reflector", Vector( 0.88, 0, 1.732 ), Angle( 0, 0, 0 ), BoneParent = "pod_8" },
	[39] = { "Beam", Vector( 0.741, 0, 1.667 ), Angle( 0, -90, 0 ), BoneParent = "pod_8" },
	[40] = { "Flood", Vector( 0.741, 0, 1.667 ), Angle( 0, -90, 0 ), BoneParent = "pod_8" },
}

COMPONENT.ElementGroups = {
	["7"] = { 32, 33, 34 }, ["Rotor7"] = { 31 }, ["Flood7"] = { 35 },
	["8"] = { 37, 38, 39 }, ["Rotor8"] = { 36 }, ["Flood8"] = { 40 },
}

COMPONENT.Segments = {
	-- What each rotator does in the maker's 15 patterns
	Rotators = {
		Frames = {
			[1] = "[Rotate90Left] Rotor1 [Rotate120Left] Rotor2 [Rotate75Left] Rotor3 [Rotate90Left] Rotor4 [Rotate90] Rotor5 [Rotate75] Rotor6 [Rotate120] Rotor7 [Rotate90] Rotor8",
			[2] = "[Rotate90Left] Rotor1 [Rotate75Left] Rotor2 [Rotate90Left] Rotor3 [Rotate75Left] Rotor4 [Rotate75] Rotor5 [Rotate90] Rotor6 [Rotate75] Rotor7 [Rotate90] Rotor8",
			[3] = "[Rotate75Left] Rotor1 [SweepL] Rotor2 [Rotate75Left] Rotor3 [SweepFLeft] Rotor4 [SweepF] Rotor5 [Rotate75] Rotor6 [SweepR] Rotor7 [Rotate75] Rotor8",
			[4] = "[Rotate90Left] Rotor1 Rotor2 Rotor3 Rotor4 [Rotate90] Rotor5 Rotor6 Rotor7 Rotor8",
			[5] = "[Rotate90Left] Rotor1 [SweepL] Rotor2 [Rotate90Left] Rotor3 [SweepFLeft] Rotor4 [SweepF] Rotor5 [Rotate90] Rotor6 [SweepR] Rotor7 [Rotate90] Rotor8",
			[6] = "[SweepL] Rotor1 [SweepLF] Rotor2 [SweepFL] Rotor3 [SweepFLeft] Rotor4 [SweepF] Rotor5 [SweepFR] Rotor6 [SweepRF] Rotor7 [SweepR] Rotor8",
			[7] = "[Rotate75Left] Rotor1 Rotor2 Rotor3 Rotor4 [Rotate75] Rotor5 Rotor6 Rotor7 Rotor8",
			[8] = "[Rotate75Left] Rotor1 Rotor2 [SweepL] Rotor3 [Rotate75Left] Rotor4 [Rotate75] Rotor5 [SweepR] Rotor6 [Rotate75] Rotor7 Rotor8",
			[9] = "[Rotate75Left] Rotor1 Rotor2 [SweepFLeft] Rotor3 [Rotate75Left] Rotor4 [Rotate75] Rotor5 [SweepF] Rotor6 [Rotate75] Rotor7 Rotor8",
			[10] = "[Rotate75Left] Rotor1 [Rotate90Left] Rotor2 [Rotate75Left] Rotor3 [Rotate90Left] Rotor4 [Rotate90] Rotor5 [Rotate75] Rotor6 [Rotate90] Rotor7 [Rotate75] Rotor8",
			[11] = "[Rotate90Left] Rotor1 Rotor2 [SweepL] Rotor3 [Rotate90Left] Rotor4 [Rotate90] Rotor5 [SweepR] Rotor6 [Rotate90] Rotor7 Rotor8",
			[12] = "[Rotate90Left] Rotor1 Rotor2 [SweepFLeft] Rotor3 [Rotate90Left] Rotor4 [Rotate90] Rotor5 [SweepF] Rotor6 [Rotate90] Rotor7 Rotor8",
			[13] = "[Rotate75Left] Rotor1 [Rotate90Left] Rotor2 [Rotate120Left] Rotor3 [Rotate75Left] Rotor4 [Rotate75] Rotor5 [Rotate120] Rotor6 [Rotate90] Rotor7 [Rotate75] Rotor8",
			[14] = "[Rotate90Left] Rotor1 [SweepL] Rotor2 Rotor3 Rotor4 [SweepR] Rotor5 Rotor6 Rotor7 [Rotate90] Rotor8",
			[15] = "[Rotate90Left] Rotor1 [Rotate75Left] Rotor2 [SweepFLeft] Rotor3 [Rotate90Left] Rotor4 [Rotate90] Rotor5 [SweepF] Rotor6 [Rotate75] Rotor7 [Rotate90] Rotor8",
		}
	},
	Lights = {
		Frames = {
			-- The multicolor pods take their color from the way they face
			[1] = "1 3 6 8 [Angle2] 2 [Angle4] 4 [Angle5] 5 [Angle7] 7",
			-- White cut off
			[2] = "1 3 6 8 [4] 2 4 5 7",
		}
	},
	-- The cuts keep every pod turning, and its light on only while it faces the other way
	Cut = {
		Frames = {
			-- Rear, with white
			[1] = [[
				[RearCutLeft] Rotor1 Rotor3
				[RearCutRight] Rotor6 Rotor8
				[RearCutWhiteLeft] Rotor2 Rotor4
				[RearCutWhite] Rotor5 Rotor7
				[Angle1] 1 [Angle2] 2 [Angle3] 3 [Angle4] 4 [Angle5] 5 [Angle6] 6 [Angle7] 7 [Angle8] 8
			]],
			-- Rear
			[2] = [[
				[RearCutLeft] Rotor1 Rotor3
				[RearCutRight] Rotor6 Rotor8
				[RearCutMulticolorLeft] Rotor2 Rotor4
				[RearCutMulticolor] Rotor5 Rotor7
				[Angle1] 1 [Angle2] 2 [Angle3] 3 [Angle4] 4 [Angle5] 5 [Angle6] 6 [Angle7] 7 [Angle8] 8
			]],
			-- Front
			[3] = [[
				[FrontCutLeft] Rotor1 Rotor3
				[FrontCutRight] Rotor6 Rotor8
				[FrontCutMulticolorLeft] Rotor2 Rotor4
				[FrontCutMulticolor] Rotor5 Rotor7
				[Angle1] 1 [Angle2] 2 [Angle3] 3 [Angle4] 4 [Angle5] 5 [Angle6] 6 [Angle7] 7 [Angle8] 8
			]],
		}
	},
	SceneForward = {
		Frames = {
			[1] = "[PointForward] Rotor2 Rotor4 Rotor5 Rotor7 [W] 2 4 5 7 Flood2 Flood4 Flood5 Flood7"
		}
	},
	SceneLeft = {
		Frames = {
			[1] = "[PointLeft] Rotor2 [W] 2 Flood2"
		}
	},
	SceneRight = {
		Frames = {
			[1] = "[PointRight] Rotor7 [W] 7 Flood7"
		}
	},
	-- The outermost pods, turned out to the corners
	Marker = {
		Frames = {
			[1] = "[PointFrontLeft] Rotor1 [PointFrontRight] Rotor8 [1] 1 8"
		}
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		-- As on the Three-Pod: its multicolor pods sweep in these
		["MODE1"] = { Rotators = "PATTERN_3", Lights = "NO_WHITE" },
		["MODE2"] = { Rotators = "PATTERN_5", Lights = "NO_WHITE" },
		["MODE3"] = { Rotators = "PATTERN_5", Lights = "WHITE" }
	}
}

Photon2.RegisterComponent( COMPONENT )
