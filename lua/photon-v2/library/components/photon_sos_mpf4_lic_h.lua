if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Author = "Photon"

COMPONENT.Credits = {
	Model = "SGM",
	Code = "Schmal"
}

-- photon_s[ound]o[ff]s[ignal]_mp[ower]f[ascia]4[inch]lic[ense plate]_h[orizontal]
COMPONENT.Title = [[SoundOff Signal mpower Fascia 4" - Horizontal License Mount]]
COMPONENT.Category = "Perimeter"
COMPONENT.Model = "models/sentry/props/soundofffascia_plate_horizontal.mdl"

-- Light meshes: models/schmal/light_optics.mdl (source: .src/modelsrc/light_optics)
-- An element's position is the middle of the light's front. It faces +X at Angle( 0, 0, 0 ).

COMPONENT.Preview = {
	Position = Vector(),
	Angles = Angle( 0, 180, 0 ),
	Zoom = 1
}

COMPONENT.States = {
	[1] = "R",
	[2] = "B"
}

-- Shared by name between the mPower components.
local opticsEmissive = PhotonMaterial.New({
	Name = "photon_sos_mpower_lit",
	Shader = "UnlitGeneric",
	Mipmaps = true,
	Parameters = {
		["$basetexture"] = "photon/lights/sos_mpower_mesh.png",
		["$translucent"] = 0,
		["$nocull"] = 1,
		["$additive"] = 0
	}
}).MaterialName

COMPONENT.Templates = {
	["Mesh"] = {
		Full = {
			Model = "models/schmal/light_optics.mdl",
			MeshName = "schmal/photon/light_optics/sos_mpf4",
			DrawMaterial = opticsEmissive
		}
	}
}

COMPONENT.StateMap = "[1/2] 1 [2/1] 2"

COMPONENT.Elements = {
	[1] = { "Full", Vector( 0.411, 0, 0 ), Angle( 0, 0, 0 ), BoneParent = 1 },
	[2] = { "Full", Vector( 0.411, 0, 0 ), Angle( 0, 0, 0 ), BoneParent = 0 }
}

local sequence = Photon2.SequenceBuilder.New

COMPONENT.Segments = {
	Full = {
		Frames = {
			[1] = "[1] 1 2",
			[2] = "[1] 1 2",
			[3] = "[2] 1 2"
		},
		Sequences = {
			["STEADY"] = { 1 },
			["COLOR_ALT"] = sequence():Alternate( 2, 3, 5 ),
			["DUO_ALT_MED"] = sequence():Alternate( 2, 3, 8 ),
			["SOS_FLASH_DUO"] = sequence():FlashHold( { 2, 3 }, 3, 2 ):Do( 8 ):Alternate( 2, 3, 2 ):Do( 4 ),
		}
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE1"] = { Full = "STEADY" },
		["MODE2"] = { Full = "DUO_ALT_MED" },
		["MODE3"] = { Full = "SOS_FLASH_DUO" },
	}
}