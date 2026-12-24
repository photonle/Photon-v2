if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()
local sequence = Photon2.SequenceBuilder.New

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "OfficerFive0",
	Code = "Schmal"
}

COMPONENT.Title = [[Whelen Legacy (54")]]
COMPONENT.Category = "Lightbar"
COMPONENT.Model = "models/schmal/whelen_legacy_54.mdl"

--[[
	Lights (source: .src/modelsrc/whelen_legacy)
		The linear modules and the TIR3 takedowns and alleys are meshes from
		models/schmal/whelen_legacy_54_lights.mdl: each module's stretch of the reflector
		trough behind it (each TIR3's three cones), taken from the bar's model, set a
		little inside it and mapped with the texture the light used to draw as a sprite.
		Lit, a mesh is drawn opaque with that texture in the light's color. The meshes are
		modeled in place, so their elements take no position or angle, and they scale with
		the bar. An element finds its mesh by its template's MeshName and its
		MeshSubIndex: front modules count 1 to 18 from the center out on each face and
		round the corner, rear modules go on from 19 round the corner and in to the center
		(MeshSubIndex = id - 18), TIR3s in id order (the lights model's QC lists them).
		The TIR3 meshes belong to the takedown and alley body groups' TIR options (0).
		That model is generated from the bar's; when the bar's lights change, generate it
		again.
--]]

COMPONENT.Preview = {
	Position = Vector( 0, 0, -0.5 ),
	Angles = Angle( 0, 180, 0 ),
	Zoom = 0.9
}

COMPONENT.States = {
	[1] = "R",
	[2] = "B"
}

local lightsModel = "models/schmal/whelen_legacy_54_lights.mdl"

-- What the light meshes are drawn with: the textures of the 2D lights they replaced,
-- opaque over the reflector they cover, in the light's color. The modules' is the 2D
-- light's detail lifted off black (.src/modelsrc/whelen_legacy/lit_texture.py makes it),
-- so the dark of the sprite does not paint the trough black. The 44", 48" and 54"
-- share these materials by name.
local function emissive( name, texture )
	return PhotonMaterial.New({
		Name = name,
		Shader = "UnlitGeneric",
		Mipmaps = true,
		Parameters = {
			["$basetexture"] = texture,
			["$translucent"] = 0,
			["$nocull"] = 1,
			["$additive"] = 0
		}
	}).MaterialName
end

local moduleEmissive = emissive( "photon_whe_legacy_module_lit", "photon/lights/legacy_module_mesh.png" )
local tirEmissive = emissive( "photon_whe_legacy_tir3_lit", "photon/lights/legacy_tir3_shape.png" )

COMPONENT.Templates = {
	["Mesh"] = {
		-- Front face and front corners: MeshSubIndex = id
		Primary = {
			Model = lightsModel,
			MeshName = "schmal/photon/whelen_legacy/light_front",
			DrawMaterial = moduleEmissive
		},
		-- Rear face and rear corners: MeshSubIndex = id - 18
		PrimaryRear = {
			Model = lightsModel,
			MeshName = "schmal/photon/whelen_legacy/light_rear",
			DrawMaterial = moduleEmissive
		},
		-- Takedowns and alleys
		TIR3 = {
			Model = lightsModel,
			MeshName = "schmal/photon/whelen_legacy/light_tir3",
			DrawMaterial = tirEmissive,
			Brightness = 4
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

	[19] = { "PrimaryRear", MeshSubIndex = 1 },
	[20] = { "PrimaryRear", MeshSubIndex = 2 },

	[21] = { "PrimaryRear", MeshSubIndex = 3 },
	[22] = { "PrimaryRear", MeshSubIndex = 4 },

	[23] = { "PrimaryRear", MeshSubIndex = 5 },
	[24] = { "PrimaryRear", MeshSubIndex = 6 },

	[25] = { "PrimaryRear", MeshSubIndex = 7 },
	[26] = { "PrimaryRear", MeshSubIndex = 8 },

	[27] = { "PrimaryRear", MeshSubIndex = 9 },
	[28] = { "PrimaryRear", MeshSubIndex = 10 },

	[29] = { "PrimaryRear", MeshSubIndex = 11 },
	[30] = { "PrimaryRear", MeshSubIndex = 12 },

	[31] = { "PrimaryRear", MeshSubIndex = 13 },
	[32] = { "PrimaryRear", MeshSubIndex = 14 },

	[33] = { "PrimaryRear", MeshSubIndex = 15 },
	[34] = { "PrimaryRear", MeshSubIndex = 16 },

	[35] = { "PrimaryRear", MeshSubIndex = 17 },
	[36] = { "PrimaryRear", MeshSubIndex = 18 },

	[37] = { "PrimaryRear", MeshSubIndex = 19 },
	[38] = { "PrimaryRear", MeshSubIndex = 20 },
	
	[39] = { "PrimaryRear", MeshSubIndex = 21 },
	[40] = { "PrimaryRear", MeshSubIndex = 22 },

	[41] = { "TIR3", MeshSubIndex = 1, RequiredBodyGroups = { ["takedown"] = 0 } },
	[42] = { "TIR3", MeshSubIndex = 2, RequiredBodyGroups = { ["takedown"] = 0 } },

	[43] = { "TIR3", MeshSubIndex = 3, RequiredBodyGroups = { ["takedown"] = 0 } },
	[44] = { "TIR3", MeshSubIndex = 4, RequiredBodyGroups = { ["takedown"] = 0 } },

	[45] = { "TIR3", MeshSubIndex = 5, RequiredBodyGroups = { ["alley"] = 0 } },
	[46] = { "TIR3", MeshSubIndex = 6, RequiredBodyGroups = { ["alley"] = 0 } },
}
COMPONENT.ElementGroups = {
	["@01"] = { 1,3 },
	["@02"] = { 4,2 },
	["@03"] = { 5,7 },
	["@04"] = { 8,6 },
	["@05"] = { 9,11 },
	["@06"] = { 12,10 },
	["@07"] = { 18,16,14 }, -- FL Corner
	["@08"] = { 13,15,17 }, -- FR Corner
	["@09"] = { 20,22,24 }, -- RL Corner
	["@10"] = { 19,21,23 }, -- RR Corner
	["@11"] = { 26,28 },
	["@12"] = { 25,27 },
	["@13"] = { 30,32 },
	["@14"] = { 29,31 },
	["@15"] = { 34,36 },
	["@16"] = { 33,35 },
	["@17"] = { 38,40 },
	["@18"] = { 37,39 },

	["Left"] = { 2,4,6,8,10,12,14,16,18,20,22,24,26,28,30,32,34,36,38,40 },
	["Right"] = { 1,3,5,7,9,11,13,15,17,19,21,23,25,27,29,31,33,35,37,39 },

	["FrontLeft"] = { 2,4,6,8,10,12,14,16,18 },
	["FrontRight"] = { 1,3,5,7,9,11,13,15,17 },
	["RearLeft"] = { 20,22,24,26,28,30,32,34,36,38,40 },
	["RearRight"] = { 19,21,23,25,27,29,31,33,35,37,39 },
	
	["Takedown"] = { 42,44,43,41 },
	["AlleyLeft"] = { 46 },
	["AlleyRight"] = { 45 },
}

COMPONENT.StateMap = "[1] 1 3 5 7 9 11 13 15 17 19 21 23 25 27 29 31 33 35 37 39 [2] 2 4 6 8 10 12 14 16 18 20 22 24 26 28 30 32 34 36 38 40 [W] 41 42 43 44 45 46"

COMPONENT.Segments = {
	All = {
		Frames = {
			[1] = "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40 41 42 43 44 45 46",
		},
		Sequences = {
			["ON"] = { 1 },
		}
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE1"] = { All = "ON" },
		["MODE2"] = { All = "ON" },
		["MODE3"] = { All = "ON" },
	}
}