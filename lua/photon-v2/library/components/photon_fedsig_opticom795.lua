if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Author = "Schmal"

COMPONENT.Credits = {
	Code = "anemolis72, Schmal",
	Model = "Schmal",
}

COMPONENT.Title = [[Federal Signal Opticom 795]]
COMPONENT.Category = "Special"
COMPONENT.Model = "models/schmal/fedsig_opticom795.mdl"

-- Light meshes: models/schmal/light_optics.mdl (source: .src/modelsrc/light_optics)
-- An element's position is the middle of the light's front. It faces +X at Angle( 0, 0, 0 ).

COMPONENT.Preview = {
	Position = Vector(),
	Angles = Angle( 0, 0, 0 ),
	Zoom = 0.3
}

COMPONENT.States = {
	[1] = "W",
}

local ledsEmissive = PhotonMaterial.New({
	Name = "photon_fedsig_opticom_lit",
	Shader = "UnlitGeneric",
	Mipmaps = true,
	Parameters = {
		["$basetexture"] = "photon/lights/fs_opticom_mesh.png",
		["$translucent"] = 0,
		["$nocull"] = 1,
		["$additive"] = 0
	}
}).MaterialName

COMPONENT.Templates = {
	["Mesh"] = {
		main = {
			Model = "models/schmal/light_optics.mdl",
			MeshName = "schmal/photon/light_optics/fedsig_opticom795",
			DrawMaterial = ledsEmissive
		}
	}
}

COMPONENT.StateMap = "[R*0.2] 1"

COMPONENT.Elements = {
	[1] = { "main", Vector( -35.768, 0, 0 ), Angle( 0, 180, 0 ) },
}

COMPONENT.Segments = {
	Opticom = {
		FrameDuration = 1/30,
		Frames = {
			[1] = "[1] 1"
		},
		Sequences = {
			["FLASH"] = { 1, 0, 0 }
		}
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE2"] = { Opticom = "FLASH" },
		["MODE3"] = { Opticom = "FLASH" }
	},
}