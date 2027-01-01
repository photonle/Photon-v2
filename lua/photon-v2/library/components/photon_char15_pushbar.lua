if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Author = "Schmal"

COMPONENT.Credits = {
	Code = "Schmal",
	Model = "SGM/Mighty/???, Schmal, et. al",
}

COMPONENT.States = {
	[1] = "R",
	[2] = "B"
}

COMPONENT.Title = [[Push Bumper - 2015 Dodge Charger Pursuit]]
COMPONENT.Category = "Bumper"
COMPONENT.Model = "models/schmal/char15_pushbar_pit.mdl"

-- Light meshes: models/schmal/light_optics.mdl (source: .src/modelsrc/light_optics)
-- An element's position is the middle of the light's front. It faces +X at Angle( 0, 0, 0 ).

COMPONENT.BodyGroups = {
	["upper_lights"] = "upper_impaxx",
	["side_lights"] = "side_impaxx",
}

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
		Impaxx = {
			Model = "models/schmal/light_optics.mdl",
			MeshName = "schmal/photon/light_optics/fedsig_impaxx",
			DrawMaterial = impaxxEmissive
		}
	}
}

COMPONENT.Elements = {
	[1] = { "Impaxx", Vector( -12.774, -9.449, 12.162 ), Angle( 0, 180, 0 ), RequiredBodyGroups = { ["upper_lights"] = 1 } },
	[2] = { "Impaxx", Vector( -12.774, 9.449, 12.162 ), Angle( 0, 180, 0 ), RequiredBodyGroups = { ["upper_lights"] = 1 } },
	
	[3] = { "Impaxx", Vector( -11.713, -21.646, 6.985 ), Angle( 0, -128.1, 0 ), RequiredBodyGroups = { ["side_lights"] = 1 } },
	[4] = { "Impaxx", Vector( -11.713, 21.646, 6.985 ), Angle( 0, 128.1, 0 ), RequiredBodyGroups = { ["side_lights"] = 1 } },
}

COMPONENT.StateMap = "[1/2] 1 3 [2/1] 2 4"

COMPONENT.Features = {
	ParkMode = true
}

local sequence = Photon2.SequenceBuilder.New

COMPONENT.Segments = {
	Impaxx = {
		Frames = {
			[1] = "1 2 3 4"
		},
		Sequences = {
			ALL = { 1 }
		}
	},
	ImpaxxUpper = {
		Frames = {
			[1] = "1",
			[2] = "2",
			[3] = "[2] 1",
			[4] = "[2] 2",
			[5] = "[W] 1",
			[6] = "[W] 2",
			[7] = "[W] 1 2"
		},
		Sequences = {
			ALL = { 1 },
			FLASH = sequence():FlashHold( { 1, 2, 3, 4 }, 3, 2 ),
			FLASHW = sequence():FlashHold( { 1, 2, 3, 4, 5, 6 }, 3, 2 ),
			ILLUM = { 7 },
		}
	},
	ImpaxxSide = {
		Frames = {
			[1] = "4",
			[2] = "3",
			[3] = "[2] 4",
			[4] = "[2] 3",
			[5] = "[W] 4",
			[6] = "[W] 3",
			[7] = "[W] 3 4",
		},
		Sequences = {
			ALL = { 1 },
			FLASH = sequence():FlashHold( { 1, 2, 3, 4 }, 3, 2 ),
			FLASHW = sequence():FlashHold( { 1, 2, 5, 6, 3, 4 }, 3, 2 ),
			ILLUM = { 7 },
		}
	},
	Cut = {
		Frames = {
			[1] = "[OFF] 1 2 3 4"
		},
		Sequences = {
			["ENABLED"] = { 1 }
		}
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE2"] = {
			ImpaxxUpper = "FLASH",
			ImpaxxSide = "FLASH"
		},
		["MODE3"] = {
			ImpaxxUpper = "FLASHW",
			ImpaxxSide = "FLASHW"
		}
	},
	["Emergency.ParkedWarning"] = {
		["MODE3"] = {
			ImpaxxUpper = "FLASH",
			ImpaxxSide = "FLASH"
		}
	},
	["Emergency.SceneForward"] = {
		["ON"] = {
			ImpaxxUpper = "ILLUM",
		},
		["FLOOD"] = {
			ImpaxxUpper = "ILLUM",
			ImpaxxSide = "ILLUM"
		}
	},
	["Emergency.Cut"] = {
		["FRONT"] = {
			Cut = "ENABLED"
		}
	}
}