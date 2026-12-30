if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "SGM",
	Code = "SGM"
}

COMPONENT.PrintName = [[Sherwin Industries TRAFCON Arrow Board]]

COMPONENT.Model = "models/sentry/props/trafcon.mdl"

COMPONENT.SubMaterials = {

}

COMPONENT.ElementStates = {
	
}

COMPONENT.Materials = {
    ["sentry/props/trafcon/glass_ridges"] = {
        EmissiveRefract = true,
        EmissiveRefractTint = Vector( 1, 1, 1 ) * 1.0
    },
}

COMPONENT.Templates = {
	["Mesh"] = {
		Mesh = {
			Model = "models/sentry/props/trafcon_photon.mdl",
			Scale = 0.98,
			-- IntensityTransitions = false,
			-- IntensityGainFactor = 10,
			-- IntensityLossFactor = 4,
		},
	},
	["Pose"] = {
		Pose = {
			Parameter = "fold",
			GainSpeed = 0.22,
			LossSpeed = 0.2,
		},
	},
}

local fov = 180

local horizGap = 10.7144



COMPONENT.Elements = {
	[1] = { "Pose", },

	--middle row, left to right

	[2] = { "Mesh", Vector( 0 - horizGap*3, 12.588, 2.6 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/bulb", BoneParent = 1, },
	[3] = { "Mesh", Vector( 0 - horizGap*3, 12.588, 2.36 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/dyn", DrawMaterial = "sentry/props/trafcon/dyn/glow_gradient_a", BloomMaterial = "sentry/props/trafcon/dyn/glow", BoneParent = 1, DLight = true, },

	[4] = { "Mesh", Vector( 0 - horizGap*2, 12.588, 2.6 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/bulb", BoneParent = 1, },
	[5] = { "Mesh", Vector( 0 - horizGap*2, 12.588, 2.36 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/dyn", DrawMaterial = "sentry/props/trafcon/dyn/glow_gradient_a", BloomMaterial = "sentry/props/trafcon/dyn/glow", BoneParent = 1, DLight = true, },


	[6] = { "Mesh", Vector( 0 - horizGap, 12.588, 2.6 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/bulb", BoneParent = 1, },
	[7] = { "Mesh", Vector( 0 - horizGap, 12.588, 2.36 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/dyn", DrawMaterial = "sentry/props/trafcon/dyn/glow_gradient_a", BloomMaterial = "sentry/props/trafcon/dyn/glow", BoneParent = 1, DLight = true, },
	
	[8] = { "Mesh", Vector( 0, 12.588, 2.6 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/bulb", BoneParent = 1, },
	[9] = { "Mesh", Vector( 0, 12.588, 2.36 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/dyn", DrawMaterial = "sentry/props/trafcon/dyn/glow_gradient_a", BloomMaterial = "sentry/props/trafcon/dyn/glow", BoneParent = 1, DLight = true, },

	[10] = { "Mesh", Vector( 0 + horizGap, 12.588, 2.6 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/bulb", BoneParent = 1, },
	[11] = { "Mesh", Vector( 0 + horizGap, 12.588, 2.36 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/dyn", DrawMaterial = "sentry/props/trafcon/dyn/glow_gradient_a", BloomMaterial = "sentry/props/trafcon/dyn/glow", BoneParent = 1, DLight = true, },

	[12] = { "Mesh", Vector( 0 + horizGap*2, 12.588, 2.6 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/bulb", BoneParent = 1, },
	[13] = { "Mesh", Vector( 0 + horizGap*2, 12.588, 2.36 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/dyn", DrawMaterial = "sentry/props/trafcon/dyn/glow_gradient_a", BloomMaterial = "sentry/props/trafcon/dyn/glow", BoneParent = 1, DLight = true, },

	[14] = { "Mesh", Vector( 0 + horizGap*3, 12.588, 2.6 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/bulb", BoneParent = 1, },
	[15] = { "Mesh", Vector( 0 + horizGap*3, 12.588, 2.36 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/dyn", DrawMaterial = "sentry/props/trafcon/dyn/glow_gradient_a", BloomMaterial = "sentry/props/trafcon/dyn/glow", BoneParent = 1, DLight = true, },

	--left arrow, top to bottom

	[16] = { "Mesh", Vector( -21.367, 26.398, 2.6 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/bulb", BoneParent = 1, },
	[17] = { "Mesh", Vector( -21.367, 26.398, 2.36 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/dyn", DrawMaterial = "sentry/props/trafcon/dyn/glow_gradient_a", BloomMaterial = "sentry/props/trafcon/dyn/glow", BoneParent = 1, DLight = true, },

	[18] = { "Mesh", Vector( -27.1, 19.66, 2.6 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/bulb", BoneParent = 1, },
	[19] = { "Mesh", Vector( -27.1, 19.66, 2.36 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/dyn", DrawMaterial = "sentry/props/trafcon/dyn/glow_gradient_a", BloomMaterial = "sentry/props/trafcon/dyn/glow", BoneParent = 1, DLight = true, },

	[20] = { "Mesh", Vector( -27.1, 5.34, 2.6 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/bulb", BoneParent = 1, },
	[21] = { "Mesh", Vector( -27.1, 5.34, 2.36 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/dyn", DrawMaterial = "sentry/props/trafcon/dyn/glow_gradient_a", BloomMaterial = "sentry/props/trafcon/dyn/glow", BoneParent = 1, DLight = true, },

	[22] = { "Mesh", Vector( -21.367, -1.9, 2.6 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/bulb", BoneParent = 1, },
	[23] = { "Mesh", Vector( -21.367, -1.9, 2.36 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/dyn", DrawMaterial = "sentry/props/trafcon/dyn/glow_gradient_a", BloomMaterial = "sentry/props/trafcon/dyn/glow", BoneParent = 1, DLight = true, },

	--right arrow, top to bottom

	[24] = { "Mesh", Vector( 21.367, 26.398, 2.6 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/bulb", BoneParent = 1, },
	[25] = { "Mesh", Vector( 21.367, 26.398, 2.36 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/dyn", DrawMaterial = "sentry/props/trafcon/dyn/glow_gradient_a", BloomMaterial = "sentry/props/trafcon/dyn/glow", BoneParent = 1, DLight = true, },

	[26] = { "Mesh", Vector( 27.1, 19.66, 2.6 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/bulb", BoneParent = 1, },
	[27] = { "Mesh", Vector( 27.1, 19.66, 2.36 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/dyn", DrawMaterial = "sentry/props/trafcon/dyn/glow_gradient_a", BloomMaterial = "sentry/props/trafcon/dyn/glow", BoneParent = 1, DLight = true, },

	[28] = { "Mesh", Vector( 27.1, 5.34, 2.6 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/bulb", BoneParent = 1, },
	[29] = { "Mesh", Vector( 27.1, 5.34, 2.36 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/dyn", DrawMaterial = "sentry/props/trafcon/dyn/glow_gradient_a", BloomMaterial = "sentry/props/trafcon/dyn/glow", BoneParent = 1, DLight = true, },

	[30] = { "Mesh", Vector( 21.367, -1.9, 2.6 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/bulb", BoneParent = 1, },
	[31] = { "Mesh", Vector( 21.367, -1.9, 2.36 ), Angle( 0, 0, -90 ), "sentry/props/trafcon/dyn", DrawMaterial = "sentry/props/trafcon/dyn/glow_gradient_a", BloomMaterial = "sentry/props/trafcon/dyn/glow", BoneParent = 1, DLight = true, },

}

COMPONENT.ElementGroups = {
	["ALL"] = { 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, },
	["CENOUT"] = { 2, 3, 6, 7, 8, 9, 10, 11, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, },
	["LEFT"] = { 2, 3, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, },
	["RIGHT"] = { 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 14, 15, 24, 25, 26, 27, 28, 29, 30, 31, },

}

COMPONENT.StateMap = "[ON] 1 [A] ALL"


local sequence = Photon2.SequenceBuilder.New

COMPONENT.Segments = {
	Fold = {
		Frames = {
			[1] = "1",
		},
		Sequences = {
			ON = sequence():Add(1)
		}
	},
	Arrow = {
		Frames = {
			[1] = "CENOUT",
			[2] = "LEFT",
			[3] = "RIGHT",

			[4] = "15 14 13 12",
			[5] = "15 14 13 12 11 10 9 8 7 6",
			[6] = "23 22 21 20 19 18 17 16 15 14 13 12 11 10 9 8 7 6 3 2",

			[7] = "2 3 4 5",
			[8] = "2 3 4 5 6 7 8 9 10 11",
			[9] = "2 3 4 5 6 7 8 9 10 11 24 25 26 27 28 29 30 31 14 15",
		},
		Sequences = {
			CENOUT = sequence():Alternate(1,0,20),
			LEFT = sequence():Alternate(2,0,20),
			RIGHT = sequence():Alternate(3,0,20),
			LEFT_ANIM = sequence():Steady(4,10):Steady(5,10):Steady(6,10):Steady(0,10),
			RIGHT_ANIM = sequence():Steady(7,10):Steady(8,10):Steady(9,10):Steady(0,10),
		}
	},
}

COMPONENT.Inputs = {
	["Emergency.Directional"] = {
		["CENOUT"] = {
			Fold = "ON",
			Arrow = "CENOUT",
		},
		["LEFT"] = {
			Fold = "ON",
			Arrow = "LEFT_ANIM",
		},
		["RIGHT"] = {
			Fold = "ON",
			Arrow = "RIGHT_ANIM",
		},
	},
}