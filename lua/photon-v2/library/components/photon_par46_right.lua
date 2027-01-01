if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "SGM",
	Code = "Schmal"
}

COMPONENT.Title = [[PAR46 Spotlight (Right)]]
COMPONENT.Category = "Spotlight"
COMPONENT.Model = "models/sentry/props/spotlight_right_up.mdl"

COMPONENT.Base = "photon_whe_par46_right"

COMPONENT.States = {
	[1] = "~SW"
}

COMPONENT.Templates = {
	["2D"] = {
		Light = {
			Shape = PhotonMaterial.GenerateLightQuad("photon/lights/bulb_shape.png").MaterialName,
			Detail = PhotonMaterial.GenerateLightQuad("photon/lights/bulb_detail.png").MaterialName,
			Width = 7.6,
			Height = 7.6,
			Scale = 2,
			IntensityGainFactor = 8,
			IntensityLossFactor = 2,
			DeactivationState = "~OFF",
			Intensity = 0,
			States = {
				["~SW"] = {
					Inherit = "SW",
					IntensityTransitions = true,
				},
				["~HR"] = {
					Inherit = "HR",
					IntensityTransitions = true,
				}
			}
		}
	},
	["Mesh"] = {
		-- The LED lamp's light. This lamp has a bulb (the 2D light above).
		Light = UNSET,
		Mesh = {
			Model = "models/sentry/props/spotlight_dyn.mdl",
			Scale = 1.0,
			IntensityGainFactor = 5,
			IntensityLossFactor = 5,
			DeactivationState = "~OFF",
			States = {
				["~HR"] = {
					Inherit = "R",
					IntensityTransitions = true,
				}
			},
		},
	},
	["Projected"] = {
		Projected = {
			States = {
				["~SW"] = {
					Inherit = "SW",
					IntensityTransitions = true,
				},
				["~HR"] = {
					Inherit = "R",
					IntensityTransitions = true,
				}
			}
		}
	}
}

local sequence = Photon2.SequenceBuilder.New

COMPONENT.Elements = {
	[1] = { "Light", Vector( 0, 1.2, 3.8 ), Angle( 0, 0, 0 ), BoneParent = 4 },
	[6] = { "Mesh", Vector( -1.954, 0, 0 ), Angle( 0, 90, 0 ), "sentry/props/spotlight/light_dyn", DrawMaterial = "sentry/props/spotlight/dyn/glow_gradient_a", BloomMaterial = "sentry/props/spotlight/dyn/glow", DLight = true, BoneParent = 5,  },
}

COMPONENT.Segments = Photon2.Util.UniqueCopy({
	Light = {
		Frames = {
			[1] = "6:1",
			[2] = "2 6:1",
		},
		Sequences = {
			["ON"] = { 1 },
			["DELAY"] = sequence():Add( 1 ):Do( 6 ):Add( 2 ):SetRepeating( false ),
		}
	},
	Flasher = {
		Frames = {
			[0] = "[~OFF] 6",
			[1] = "6:1",
		},
		Sequences = {
			["FLASH"] = sequence():Alternate( 1, 0, 12 ),
		}
	}
})