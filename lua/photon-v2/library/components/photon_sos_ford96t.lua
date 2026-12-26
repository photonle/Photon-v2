if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "Schmal",
	Code = "Schmal"
}

COMPONENT.Title = [[Ford 96T Rear Spoiler Light]]
COMPONENT.Category = "Special"
COMPONENT.Model = "models/schmal/ford_96t.mdl"

-- Light meshes: models/schmal/light_optics.mdl (source: .src/modelsrc/light_optics)
-- An element's position is the middle of the light's front. It faces +X at Angle( 0, 0, 0 ).

local ledsEmissive = PhotonMaterial.New({
	Name = "photon_sos_ford96t_lit",
	Shader = "UnlitGeneric",
	Mipmaps = true,
	Parameters = {
		["$basetexture"] = "photon/lights/sos_ford96t_mesh.png",
		["$translucent"] = 0,
		["$nocull"] = 1,
		["$additive"] = 0
	}
}).MaterialName

COMPONENT.Templates = {
	["Mesh"] = {
		Light = {
			Model = "models/schmal/light_optics.mdl",
			MeshName = "schmal/photon/light_optics/sos_ford96t",
			DrawMaterial = ledsEmissive
		}
	}
}

COMPONENT.States = {
	[1] = "R",
	[2] = "B",
	[3] = "A"
}

COMPONENT.Elements = {
	[1] = { "Light", Vector( 5.94, -1.235, -0.025 ), Angle( 0, -90, 0 ), BoneParent = 0 },
	[2] = { "Light", Vector( -5.94, -1.235, -0.025 ), Angle( 0, -90, 0 ), BoneParent = 1 },

	[3] = { "Light", Vector( 2.97, -1.235, -0.025 ), Angle( 0, -90, 0 ), BoneParent = 0 },
	[4] = { "Light", Vector( -2.97, -1.235, -0.025 ), Angle( 0, -90, 0 ), BoneParent = 1 },
	
	[5] = { "Light", Vector( 0, -1.235, -0.025 ), Angle( 0, -90, 0 ), BoneParent = 0 },
	[6] = { "Light", Vector( 0, -1.235, -0.025 ), Angle( 0, -90, 0 ), BoneParent = 1 },
	
	[7] = { "Light", Vector( -2.97, -1.235, -0.025 ), Angle( 0, -90, 0 ), BoneParent = 0 },
	[8] = { "Light", Vector( 2.97, -1.235, -0.025 ), Angle( 0, -90, 0 ), BoneParent = 1 },
	
	[9] = { "Light", Vector( -5.94, -1.235, -0.025 ), Angle( 0, -90, 0 ), BoneParent = 0 },
	[10] = { "Light", Vector( 5.94, -1.235, -0.025 ), Angle( 0, -90, 0 ), BoneParent = 1 },
}

COMPONENT.StateMap = "[1/2/3] 1 3 5 7 9 [2/1/3] 2 4 6 8 10"

COMPONENT.SubMaterials = {
	-- [1] = "photon/common/blank"
}

local sequence = Photon2.SequenceBuilder.New

COMPONENT.Segments = {
	["All"] = {
		Frames = {
			[1] = "1 2 3 4 5 6 7 8 9 10",
			[2] = "1 3 5 7 9",
			[3] = "2 4 6 8 10"
		},
		Sequences = {
			["ON"] = { 1 },
			["BLINK"] = { 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0 },
			["ALT_SLOW"] = sequence():Alternate( 2, 3, 7 ),
			["QUAD_SOLO"] = sequence():FlashHold( { 2, 3 }, 4, 3 ),
			["ROAD_RUNNER"] = sequence():RoadRunner( 2, 3, 1 )
		}
	},
	["Traffic"] = {
		Frames = {
			-- Left fill
			[1] = "[3] 10",
			[2] = "[3] 10 8",
			[3] = "[3] 10 8 6",
			[4] = "[3] 10 8 6 4",
			[5] = "[3] 10 8 6 4 2",
			[6] = "[3] 10 8 6 4 2 1",
			[7] = "[3] 10 8 6 4 2 1 3",
			[8] = "[3] 10 8 6 4 2 1 3 5",
			[9] = "[3] 10 8 6 4 2 1 3 5 7",
			[10] = "[3] 10 8 6 4 2 1 3 5 7 9",
			-- Right fill
			[11] = "[3] 9",
			[12] = "[3] 9 7",
			[13] = "[3] 9 7 5",
			[14] = "[3] 9 7 5 3",
			[15] = "[3] 9 7 5 3 1",
			[16] = "[3] 9 7 5 3 1 2",
			[17] = "[3] 9 7 5 3 1 2 4",
			[18] = "[3] 9 7 5 3 1 2 4 6",
			[19] = "[3] 9 7 5 3 1 2 4 6 8",
			[20] = "[3] 9 7 5 3 1 2 4 6 8 10",
			-- Center out fill
			[21] = "[3] 1 2",
			[22] = "[3] 1 2 3 4",
			[23] = "[3] 1 2 3 4 5 6",
			[24] = "[3] 1 2 3 4 5 6 7 8",
			[25] = "[3] 1 2 3 4 5 6 7 8 9 10",
			-- Left move out
			[26] = "[3] 10 8 6 4 2 1 3 5 7",
			[27] = "[3] 10 8 6 4 2 1 3 5",
			[28] = "[3] 10 8 6 4 2 1 3",
			[29] = "[3] 10 8 6 4 2 1",
			[30] = "[3] 10 8 6 4 2",
			[31] = "[3] 10 8 6 4",
			[32] = "[3] 10 8 6",
			[33] = "[3] 10 8",
			[34] = "[3] 10",
			-- Right move out
			[35] = "[3] 9 7 5 3 1 2 4 6 8",
			[36] = "[3] 9 7 5 3 1 2 4 6",
			[37] = "[3] 9 7 5 3 1 2 4",
			[38] = "[3] 9 7 5 3 1 2",
			[39] = "[3] 9 7 5 3 1",
			[40] = "[3] 9 7 5 3",
			[41] = "[3] 9 7 5",
			[42] = "[3] 9 7",
			[43] = "[3] 9",
			-- Center move out
			[44] = "[3] 3 4 5 6 7 8 9 10",
			[45] = "[3] 5 6 7 8 9 10",
			[46] = "[3] 7 8 9 10",
			[47] = "[3] 9 10",
			-- Two-Module Directional
			[48] = "[3] 10",
			[49] = "[3] 10 8",
			[50] = "[3] 8 6",
			[51] = "[3] 6 4",
			[52] = "[3] 4 2",
			[53] = "[3] 2 1",
			[54] = "[3] 1 3",
			[55] = "[3] 3 5",
			[56] = "[3] 5 7",
			[57] = "[3] 7 9",
			[58] = "[3] 9",
			-- Center two-module
			[59] = "[3] 1 2",
			[60] = "[3] 1 2 3 4",
			[61] = "[3] 3 4 5 6",
			[62] = "[3] 5 6 7 8",
			[63] = "[3] 7 8 9 10",
			[64] = "[3] 9 10",
		},
		Sequences = {
			["LEFT_FILL"] = sequence():Sequential( 1, 10 ):Stretch( 2 ):Hold( 6 ):Off( 6 ),
			["RIGHT_FILL"] = sequence():Sequential( 11, 20 ):Stretch( 2 ):Hold( 6 ):Off( 6 ),
			["CENTER_FILL"] = sequence():Sequential( 21, 25 ):Stretch( 3 ):Hold( 6 ):Off( 6 ),

			["LEFT_SWEEP"] = sequence():Sequential( 1, 10 ):Sequential( 35, 43 ):StretchAll( 2 ):Off( 6 ),
			["RIGHT_SWEEP"] = sequence():Sequential( 11, 20 ):Sequential( 26, 34 ):StretchAll( 2 ):Off( 6 ),
			["CENTER_SWEEP"] = sequence():Sequential( 21, 25 ):Sequential( 44, 47 ):StretchAll( 3 ):Off( 6 ),
			
			["LEFT_SINGLE"] = sequence():Sequential( 48, 58 ):Stretch( 2 ):Alternate( 58, 0, 4 ):Do( 3 ),
			["RIGHT_SINGLE"] = sequence():Sequential( 58, 48 ):Stretch( 2 ):Alternate( 48, 0, 4 ):Do( 3 ),
			["CENOUT_SINGLE"] = sequence():Sequential( 59, 64 ):Stretch( 3 ):Alternate( 64, 0, 4 ):Do( 3 ),
			

			["BLINK"] = { 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0 },
		}
	
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE1"] = {
			All = "ALT_SLOW"
		},
		["MODE2"] = {
			All = "QUAD_SOLO"
		},
		["MODE3"] = {
			All = "ROAD_RUNNER"
		}
	},
	["Emergency.Directional"] = {
		["LEFT"] = {
			Traffic = "LEFT_SINGLE"
		},
		["RIGHT"] = {
			Traffic = "RIGHT_SINGLE"
		},
		["CENOUT"] = {
			Traffic = "CENOUT_SINGLE"
		}
	}
}