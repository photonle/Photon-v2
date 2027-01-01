if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "SGM",
	Code = "Schmal"
}

-- photon_s[ound]o[ff]s[ignal]_mp[ower]f[ascia]4[inch]lic[ense plate]_h[orizontal]
COMPONENT.Title = [[Whelen PAR46 LED Spotlight (Left)]]
COMPONENT.Category = "Spotlight"
COMPONENT.Model = "models/sentry/props/spotlightpar46_left_up.mdl"

-- Light meshes: models/schmal/light_optics.mdl (source: .src/modelsrc/light_optics)
-- An element's position is the middle of the light's front. It faces +X at Angle( 0, 0, 0 ).

COMPONENT.Preview = {
	Position = Vector(),
	Angles = Angle( 0, 90, 0 ),
	Zoom = 1
}

COMPONENT.Materials = {
    ["sentry/props/spotlight/par46_ref"] = {
        EmissiveRefract = true,
        EmissiveRefractTint = Vector( 3.5, 3.5, 3.5 )
    },
}

local downSpeed = 100
local upSpeed = 400

local ledsEmissive = PhotonMaterial.New({
	Name = "photon_whe_par46_lit",
	Shader = "UnlitGeneric",
	Mipmaps = true,
	Parameters = {
		["$basetexture"] = "photon/lights/whe_par46_mesh.png",
		["$translucent"] = 0,
		["$nocull"] = 1,
		["$additive"] = 0
	}
}).MaterialName

COMPONENT.Templates = {
	["Mesh"] = {
		Light = {
			Model = "models/schmal/light_optics.mdl",
			MeshName = "schmal/photon/light_optics/whelen_par46",
			DrawMaterial = ledsEmissive,
			Brightness = 4
		}
	},
	["Projected"] = {
		Projected = {
			NearZ = 200,
			FOV = 30
		}
	},
	["Bone"] = {
		Shaft = {
			Bone = "shaft",
			Axis = "p",
			States = {
				["DOWN"] = { Activity = "Fixed", Target = 280, Speed = downSpeed, DeactivateOnTarget = true, Direction = -1 },
				["UP"] = { Activity = "Fixed", Target = 0, Speed = upSpeed, Direction = 1 }
			},
			DeactivationState = "DOWN"
		},
		Lamp = {
			Bone = "lamp",
			Axis = "y",
			States = {
				["DOWN"] = { Activity = "Fixed", Target = 90, Speed = downSpeed * 2, DeactivateOnTarget = true, Direction = 0 },
				["UP"] = { Activity = "Fixed", Target = 0, Speed = upSpeed, Direction = 0 },
				["LEFT"] = { Activity = "Fixed", Target = 271, Speed = upSpeed, Direction = 0 },
				["RIGHT"] = { Activity = "Fixed", Target = 89, Speed = 300, Direction = 0 },
			},
			DeactivationState = "DOWN"
		},
		-- The handle does indeed rotate even though it's impossible to notice.
		Handle = {
			Bone = "grip",
			Axis = "p",
			States = {
				["DOWN"] = { Activity = "Fixed", Target = 90, Speed = downSpeed, DeactivateOnTarget = true, Direction = 0 },
				["UP"] = { Activity = "Fixed", Target = 0, Speed = upSpeed, Direction = 0 },
				["LEFT"] = { Activity = "Fixed", Target = 271, Speed = upSpeed, Direction = 0 },
				["RIGHT"] = { Activity = "Fixed", Target = 89, Speed = upSpeed * 0.75, Direction = 0 },
			},
			DeactivationState = "DOWN"
		}
	}
}

COMPONENT.States = {
	[1] = "W"
}

COMPONENT.StateMap = "[1] 1 2 [UP] 3 4 5"

COMPONENT.Elements = {
	[1] = { "Light", Vector( 0, 1.081, 3.772 ), Angle( 0, 90, 0 ), BoneParent = 4 },
	[2] = { "Projected", Vector( 0, 2, 3.9 ), Angle = Angle( 0, 0, 0 ), BoneParent = 4 },
	[3] = { "Shaft" },
	[4] = { "Lamp" },
	[5] = { "Handle" },
}

local sequence = Photon2.SequenceBuilder.New

COMPONENT.Segments = {
	Light = {
		Frames = {
			[1] = "1",
			[2] = "1 2",
		},
		Sequences = {
			["ON"] = { 1 },
			["DELAY"] = sequence():Add( 1 ):Do( 6 ):Add( 2 ):SetRepeating( false ),
		}
	},
	Lamp = {
		Frames = {
			[1] = "3 4 5",
			[2] = "[UP] 3 [LEFT] 4",
			[3] = "[UP] 3 [RIGHT] 4",
		},
		Sequences = {
			["UP"] = { 1 },
			["LEFT"] = { 2 },
			["RIGHT"] = { 3 },
		}
	},
}

COMPONENT.Inputs = {
	["Emergency.Illuminate"] = {
		["SPOT"] = {
			Light = "DELAY",
			Lamp = "UP"
		},
	},
	["Emergency.SceneForward"] = {
		["ON"] = {
			Light = "DELAY",
			Lamp = "UP"
		},
		["FLOOD"] = {
			Light = "DELAY",
			Lamp = "UP"
		},
	},
	["Emergency.SceneLeft"] = {
		["ON"] = {
			Light = "DELAY",
			Lamp = "LEFT"
		}
	}
}