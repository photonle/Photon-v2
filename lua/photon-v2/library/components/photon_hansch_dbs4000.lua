if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "SGM",
	Code = "SGM"
}

COMPONENT.PrintName = [[Hänsch DBS 4000]]

COMPONENT.Model = "models/sentry/props/dbs4000.mdl"

COMPONENT.SubMaterials = {

}

COMPONENT.ElementStates = {
	
}

COMPONENT.Templates = {
	["2D"] = {
		Light_left = {
			Shape = "sentry/props/dbs4000/lights/arrows",
			Detail = "sentry/props/dbs4000/lights/arrows",
			Width = 31.85,
			Height = 5.2,
			Scale = 0.0,
		},
		Light_right = {
			Shape = "sentry/props/dbs4000/lights/arrows",
			Detail = "sentry/props/dbs4000/lights/arrows",
			Width = -31.85,
			Height = 5.2,
			Scale = 0.0,
		},
		Light_cenout = {
			Shape = "sentry/props/dbs4000/lights/stop",
			Detail = "sentry/props/dbs4000/lights/stop",
			Width = -31.85,
			Height = 5.2,
			Scale = 0.0,
		},
	},
	["Mesh"] = {
		Mesh = {
			Model = "models/sentry/props/dbs4000_emis.mdl",
			Scale = 1.0,
			IntensityGainFactor = 10,
			IntensityLossFactor = 4,
		},
	},
	["Projected"] = {
		Projected = {
			FOV = 80,
			Texture = "effects/flashlight/soft",
			NearZ = 2,
			FarZ = 1000,
			Brightness = 1.0,
			IntensityGainFactor = 10,
			IntensityLossFactor = 4,
			DeactivationState = "~OFF",
		}
	},
}

COMPONENT.StateMap = "[B] 1 2 3 4 5 6 [W] 7 8 9 10 [A] 11 12 [R] 13 14 15 16 17 18"

local fov = 180

COMPONENT.Elements = {
	[1] = { "Mesh", Vector( 0, 0, 0 ), Angle( 0, -90, 0 ), "sentry/props/dbs4000/lights/l1", DrawMaterial = "sentry/props/dbs4000/lights/glow_gradient_a",},
	[2] = { "Mesh", Vector( 0, 0, 0 ), Angle( 0, -90, 0 ), "sentry/props/dbs4000/lights/r1", DrawMaterial = "sentry/props/dbs4000/lights/glow_gradient_a",},
	[3] = { "Mesh", Vector( 0, 0, 0 ), Angle( 0, -90, 0 ), "sentry/props/dbs4000/lights/l2", DrawMaterial = "sentry/props/dbs4000/lights/glow_gradient_a",},
	[4] = { "Mesh", Vector( 0, 0, 0 ), Angle( 0, -90, 0 ), "sentry/props/dbs4000/lights/r2", DrawMaterial = "sentry/props/dbs4000/lights/glow_gradient_a",},
	[5] = { "Mesh", Vector( 0, 0, 0 ), Angle( 0, -90, 0 ), "sentry/props/dbs4000/lights/l3", DrawMaterial = "sentry/props/dbs4000/lights/glow_gradient_a",},
	[6] = { "Mesh", Vector( 0, 0, 0 ), Angle( 0, -90, 0 ), "sentry/props/dbs4000/lights/r3", DrawMaterial = "sentry/props/dbs4000/lights/glow_gradient_a",},
	[7] = { "Mesh", Vector( 0, 0, 0 ), Angle( 0, -90, 0 ), "sentry/props/dbs4000/lights/td_l", DrawMaterial = "sentry/props/dbs4000/lights/glow_gradient_a",},
	[8] = { "Mesh", Vector( 0, 0, 0 ), Angle( 0, -90, 0 ), "sentry/props/dbs4000/lights/td_r", DrawMaterial = "sentry/props/dbs4000/lights/glow_gradient_a",},
	[9] = { "Mesh", Vector( 0, 0, 0 ), Angle( 0, -90, 0 ), "sentry/props/dbs4000/lights/alley_l", DrawMaterial = "sentry/props/dbs4000/lights/glow_gradient_a",},
	[10] = { "Mesh", Vector( 0, 0, 0 ), Angle( 0, -90, 0 ), "sentry/props/dbs4000/lights/alley_r", DrawMaterial = "sentry/props/dbs4000/lights/glow_gradient_a",},
	[11] = { "Mesh", Vector( 0, 0, 0 ), Angle( 0, -90, 0 ), "sentry/props/dbs4000/lights/rear_l", DrawMaterial = "sentry/props/dbs4000/lights/glow_gradient_a",},
	[12] = { "Mesh", Vector( 0, 0, 0 ), Angle( 0, -90, 0 ), "sentry/props/dbs4000/lights/rear_r", DrawMaterial = "sentry/props/dbs4000/lights/glow_gradient_a",},

	[13] = { "Light_left", Vector( 4.5, 0, 5.8 ), Angle( 0, -90, 0 ),},
	[14] = { "Light_right", Vector( 4.5, 0, 5.8 ), Angle( 0, -90, 0 ),},
	[15] = { "Light_cenout", Vector( 4.5, 0, 5.8 ), Angle( 0, -90, 0 ),},

	[16] = { "Light_left", Vector( -4.5, 0, 5.8 ), Angle( 0, 90, 0 ), Width = -31.85,},
	[17] = { "Light_right", Vector( -4.5, 0, 5.8 ), Angle( 0, 90, 0 ), Width = 31.85,},
	[18] = { "Light_cenout", Vector( -4.5, 0, 5.8 ), Angle( 0, 90, 0 ), Width = 31.85,},

}

local sequence = Photon2.SequenceBuilder.New

COMPONENT.Segments = {
	Outer = {
		Frames = {
			[1] = "1",
			[2] = "2",
		},
		Sequences = {
			ON = sequence():QuadFlash(1,2)
		}
	},
	Middle = {
		Frames = {
			[1] = "3",
			[2] = "4",
		},
		Sequences = {
			ON = sequence():QuadFlash(1,2)
		}
	},
	Inner = {
		Frames = {
			[1] = "5",
			[2] = "6",
		},
		Sequences = {
			ON = sequence():QuadFlash(1,2)
		}
	},
	Takedowns = {
		Frames = {
			[1] = "7 8",
		},
		Sequences = {
			ON = sequence():Steady(1,1)
		}
	},
	Alley_L = {
		Frames = {
			[1] = "9",
		},
		Sequences = {
			ON = sequence():Steady(1,1)
		}
	},
	Alley_R = {
		Frames = {
			[1] = "10",
		},
		Sequences = {
			ON = sequence():Steady(1,1)
		}
	},
	Rear = {
		Frames = {
			[1] = "11 12",
		},
		Sequences = {
			ON = sequence():QuadFlash(1,0)
		}
	},
	Sign = {
		Frames = {
			[1] = "13 16",
			[2] = "14 17",
			[3] = "15 18",
		},
		Sequences = {
			LEFT = sequence():Steady(1,1),
			RIGHT = sequence():Steady(2,1),
			CENOUT = sequence():Steady(3,1)
		}
	},
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE1"] = {
			Outer = "ON",
		},
		["MODE2"] = {
			Outer = "ON",
			Middle = "ON",
		},
		["MODE3"] = {
			Outer = "ON",
			Middle = "ON",
			Inner = "ON",
		},
	},
	["Emergency.Directional"] = {
		["CENOUT"] = {
			Rear = "ON",
			Sign = "CENOUT",
		},
		["LEFT"] = {
			Rear = "ON",
			Sign = "LEFT",
		},
		["RIGHT"] = {
			Rear = "ON",
			Sign = "RIGHT",
		},
	},
	["Emergency.SceneForward"] = {
		["ON"] = {
			Takedowns = "ON",
		},
	},
	["Emergency.SceneLeft"] = {
		["ON"] = {
			Alley_L = "ON",
		},
	},
	["Emergency.SceneRight"] = {
		["ON"] = {
			Alley_R = "ON",
		},
	},
}