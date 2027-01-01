if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "Noble",
	Code = "Noble"
}

COMPONENT.Title = [[Golight Stryker ST]]
COMPONENT.Category = "Spotlight"
COMPONENT.Model = "models/noble/golight_stryker_st.mdl"

COMPONENT.Preview = {
	Position = Vector( 0, 0, -14 ),
	Angles = Angle( 0, 180, 0 ),
	Zoom = 3
}

-- The lenses, and the frosted glass between them, bend the glow of the LEDs behind them (Shader Bloom).
COMPONENT.Materials = {
	["noble/photon/golight_stryker_st/lens"] = {
		EmissiveRefract = true,
		EmissiveRefractTint = Vector( 1, 1, 1 )
	},
	["noble/photon/golight_stryker_st/frost"] = {
		EmissiveRefract = true,
		EmissiveRefractTint = Vector( 1, 1, 1 )
	},
}

-- Degrees per second, measured from videos of the real light in fast mode.
local panSpeed = 50
local tiltSpeed = 27

local opticEmissive = PhotonMaterial.New({
	Name = "photon_golight_stryker_st_lit",
	Shader = "UnlitGeneric",
	Mipmaps = true,
	Parameters = {
		["$basetexture"] = "photon/lights/golight_stryker_st.png",
		["$translucent"] = 0,
		["$additive"] = 0
	}
}).MaterialName

local opticGlow = PhotonMaterial.New({
	Name = "photon_golight_stryker_st_glow",
	Shader = "UnlitGeneric",
	Mipmaps = true,
	Parameters = {
		["$basetexture"] = "photon/lights/golight_stryker_st_glow.png",
		["$translucent"] = 0,
		["$additive"] = 0
	}
}).MaterialName

COMPONENT.Templates = {
	["Mesh"] = {
		Optics = {
			Model = "models/noble/golight_stryker_st_lights.mdl",
			MeshName = "noble/photon/golight_stryker_st/light",
			DrawMaterial = opticEmissive,
			BloomMaterial = opticGlow,
			Brightness = 1.6
		},
		-- Fills the window in white from far away, where the lenses are too small to look bright. It fades
		-- in with distance by itself. Brightness would add a glow round it.
		Flare = {
			Model = "models/noble/golight_stryker_st_lights.mdl",
			MeshName = "noble/photon/golight_stryker_st/flare",
			DrawMaterial = "noble/photon/golight_stryker_st/flare",
			BloomMaterial = "noble/photon/golight_stryker_st/flare",
			Brightness = 0
		}
	},
	["Sub"] = {
		-- Lights the lenses up when they are seen from the side. Its strength is in side_lit.vmt.
		SideGlow = {
			States = {
				["LIT"] = { Material = "noble/photon/golight_stryker_st/side_lit" }
			}
		}
	},
	["Projected"] = {
		Beam = {
			NearZ = 60,
			FarZ = 2000,
			FOV = 24
		}
	},
	["Bone"] = {
		Pan = {
			Bone = "pan",
			Axis = "y",
			States = {
				["HOME"] = { Activity = "Fixed", Target = 0, Speed = panSpeed, DeactivateOnTarget = true, Direction = 0 },
				["LEFT"] = { Activity = "Fixed", Target = 270, Speed = panSpeed, Direction = 0 },
				-- A little under 90, so that it turns from side to side past the front
				["RIGHT"] = { Activity = "Fixed", Target = 89.9, Speed = panSpeed, Direction = 0 }
			},
			DeactivationState = "HOME"
		},
		Tilt = {
			Bone = "tilt",
			Axis = "r",
			States = {
				["LEVEL"] = { Activity = "Fixed", Target = 0, Speed = tiltSpeed, DeactivateOnTarget = true, Direction = 0 },
				["DOWN"] = { Activity = "Fixed", Target = 340, Speed = tiltSpeed, Direction = 0 }
			},
			DeactivationState = "LEVEL"
		}
	}
}

COMPONENT.States = {
	[1] = "W"
}

COMPONENT.StateMap = "[1] 1 2 5 [HOME] 3 [LEVEL] 4 [LIT] 6"

COMPONENT.Elements = {
	[1] = { "Optics", Vector( 0, 0, 0 ), Angle( 0, -90, 0 ), BoneParent = 2 },
	[2] = { "Beam", Vector( 0, -1.2, 0 ), Angle( 0, 180, 0 ), BoneParent = 2 },
	[3] = { "Pan" },
	[4] = { "Tilt" },
	[5] = { "Flare", Vector( 0, 0, 0 ), Angle( 0, -90, 0 ), BoneParent = 2 },
	[6] = { "SideGlow", Indexes = { 9 } },
}

COMPONENT.Segments = {
	Light = {
		Frames = {
			[1] = "1 2 5 [LIT] 6",
		},
		Sequences = {
			["ON"] = { 1 },
		}
	},
	Pan = {
		Frames = {
			[1] = "[HOME] 3",
			[2] = "[LEFT] 3",
			[3] = "[RIGHT] 3",
		},
		Sequences = {
			["HOME"] = { 1 },
			["LEFT"] = { 2 },
			["RIGHT"] = { 3 },
		}
	},
	Tilt = {
		Frames = {
			[1] = "[LEVEL] 4",
			[2] = "[DOWN] 4",
		},
		Sequences = {
			["LEVEL"] = { 1 },
			["DOWN"] = { 2 },
		}
	}
}

COMPONENT.Inputs = {
	["Emergency.Illuminate"] = {
		["SPOT"] = {
			Light = "ON",
			Pan = "HOME",
			Tilt = "LEVEL"
		},
	},
	["Emergency.SceneForward"] = {
		["ON"] = {
			Light = "ON",
			Pan = "HOME",
			Tilt = "DOWN"
		},
		["FLOOD"] = {
			Light = "ON",
			Pan = "HOME",
			Tilt = "LEVEL"
		},
	},
	["Emergency.SceneLeft"] = {
		["ON"] = {
			Light = "ON",
			Pan = "LEFT",
			Tilt = "LEVEL"
		}
	},
	["Emergency.SceneRight"] = {
		["ON"] = {
			Light = "ON",
			Pan = "RIGHT",
			Tilt = "LEVEL"
		}
	}
}
