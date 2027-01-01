local COMPONENT = Photon2.LibraryComponent()
local sequence = Photon2.SequenceBuilder.New

COMPONENT.Name = "photon_whe_ion_split"
COMPONENT.Title = "Whelen Ion Split"
COMPONENT.Credits = {
	Model = "Sentry",
	Code = "Schmal"
}
COMPONENT.Preview = {
	Position = Vector(),
	Angles = Angle( 0, 90, 0 ),
	Zoom = 3
}
COMPONENT.Model = "models/sentry/props/ion_photon.mdl"

-- Light meshes: models/schmal/light_optics.mdl (source: .src/modelsrc/light_optics)
-- A light is the right half of the head, seen from the front. The left half is the same mesh with 180
-- degrees of roll. An element's position is the middle of the whole head's front, and it faces +X at
-- Angle( 0, 0, 0 ).

local headEmissive = PhotonMaterial.New({
	Name = "photon_whe_ion_lit",
	Shader = "UnlitGeneric",
	Mipmaps = true,
	Parameters = {
		["$basetexture"] = "photon/lights/whe_ion_mesh.png",
		["$translucent"] = 0,
		["$nocull"] = 1,
		["$additive"] = 0
	}
}).MaterialName

COMPONENT.Templates = {
	["Mesh"] = {
		Light = {
			Model = "models/schmal/light_optics.mdl",
			MeshName = "schmal/photon/light_optics/whelen_ion_half",
			DrawMaterial = headEmissive
		}
	}
}

COMPONENT.States = {
	[1] = "R",
	[2] = "B",
}

COMPONENT.StateMap = "[1] 1 [2] 2"

COMPONENT.Elements = {
	[1] = { "Light", Vector( 0, 0.534, 0 ), Angle( 0, 90, 0 ) },
	[2] = { "Light", Vector( 0, 0.534, 0 ), Angle( 0, 90, 180 ) }
}


COMPONENT.Segments = {
	Light = {
		Frames = {
			[1] = "1",
			[2] = "2",
			[3] = "1 2",
		},
		Sequences = {
			ON = { 3 },
			-- meaning, the hold duration is very short
			["DOUBLE_FLASH_MED"] = sequence():FlashHold( { 1, 2 }, 2, 3 ),
			["QUINT_FLASH"] = sequence():QuintFlash( 1, 2 )
		}
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE1"] = {
			Light = "DOUBLE_FLASH_MED"
		},
		["MODE2"] = {
			Light = "DOUBLE_FLASH_MED"
		},
		["MODE3"] = {
			Light = "DOUBLE_FLASH_MED"
		}
	}
}

COMPONENT.Patterns = {
	["ON"] = { { "Light", "ON" } },
	["DOUBLE_FLASH_MED"] = { { "Light", "DOUBLE_FLASH_MED" } },
	["QUINT_FLASH"] = { { "Light", "QUINT_FLASH" } },
}

Photon2.RegisterComponent( COMPONENT )

--[[
		SURFACE MOUNT VARIANT
--]]

COMPONENT = Photon2.LibraryComponent()

COMPONENT.Name = "photon_whe_ion_split_surface"

COMPONENT.WorkshopRequirements = {
	[2932505261] = "Anemolis Prop Pack"
}

COMPONENT.Author = "Photon"
COMPONENT.Title = "Whelen Ion Split (Surface)"
COMPONENT.Base = "photon_whe_ion_split"
COMPONENT.Credits = {
	Model = "Mighty/SGM/Anemolis",
	Code = "Schmal"
}
COMPONENT.Category = "Perimeter"
COMPONENT.Model = "models/anemolis/props/anemolis_surfaceion.mdl"

COMPONENT.Preview = {
	Position = Vector(),
	Angles = Angle( 0, 90, 0 ),
	Zoom = 3
}


COMPONENT.Elements = {
	[1] = { "Light", Vector( 0, 1.698, 0 ), Angle( 0, 90, 0 ) },
	[2] = { "Light", Vector( 0, 1.698, 0 ), Angle( 0, 90, 180 ) }
}






Photon2.RegisterComponent( COMPONENT )

COMPONENT = Photon2.LibraryComponent()
COMPONENT.Title = "Whelen Ion Split (Surface Bracket)"
COMPONENT.Name = "photon_whe_ion_split_surface_bracket"
COMPONENT.Base = "photon_whe_ion_split_surface"
COMPONENT.Model = "models/anemolis/props/anemolis_lsurfaceion.mdl"

COMPONENT.Elements = {
	[1] = { "Light", Vector( 0, 1.698, 0 ), Angle( 0, 90, 0 ) },
	[2] = { "Light", Vector( 0, 1.698, 0 ), Angle( 0, 90, 180 ) }
}

Photon2.RegisterComponent( COMPONENT )