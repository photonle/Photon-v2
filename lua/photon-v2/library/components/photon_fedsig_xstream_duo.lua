if (Photon2.ReloadComponentFile()) then return end
local COMPONENT = Photon2.LibraryComponent()

COMPONENT.Author = "Schmal"

COMPONENT.Credits = {
	Code = "Schmal",
	Model = "Khuutznetsov",
}

COMPONENT.Title = [[Federal Signal x-Stream Duo]]
COMPONENT.Category = "Interior"
COMPONENT.Model = "models/schmal/fedsig_xstream_duo.mdl"

-- Light meshes: models/schmal/light_optics.mdl (source: .src/modelsrc/light_optics)
-- An element's position is the middle of the light's front. It faces +X at Angle( 0, 0, 0 ).

COMPONENT.Preview = {
	Position = Vector(),
	Angles = Angle( 0, 180, 0 ),
	Zoom = 2
}

COMPONENT.States = { "R", "B", "W" }

-- Shared by name between the Valor, Integrity, Legend, XStream, ILS and SignalMaster.
local moduleEmissive = PhotonMaterial.New({
	Name = "photon_fedsig_valor_module_lit",
	Shader = "UnlitGeneric",
	Mipmaps = true,
	Parameters = {
		["$basetexture"] = "photon/lights/fs_valor_mesh.png",
		["$translucent"] = 0,
		["$nocull"] = 1,
		["$additive"] = 0
	}
}).MaterialName

COMPONENT.Templates = {
	["Mesh"] = {
		Light = {
			Model = "models/schmal/light_optics.mdl",
			MeshName = "schmal/photon/light_optics/fedsig_xstream",
			DrawMaterial = moduleEmissive
		}
	}
}

COMPONENT.StateMap = "[1/2/3] 1 [2/1/3] 2"

COMPONENT.Elements = {
	[1] = { "Light", Vector( 0.5, -3.157, -1.245 ), Angle( 0, 0, 0 ) },
	[2] = { "Light", Vector( 0.5, 3.146, -1.245 ), Angle( 0, 0, 0 ) },
}

local sequence = Photon2.SequenceBuilder.New

COMPONENT.Segments = {
	["Light"] = {
		Frames = {
			[1] = "1 2",
			[2] = "1",
			[3] = "2"
		},
		Sequences = {
			["ON"] = { 1 },
			["FLASH"] = sequence():QuadFlash( 1, 0 ),
			["FLASH:A"] = { 1, 1, 1, 1, 0, 0, 0, 0 },
			["FLASH:B"] = { 0, 0, 0, 0, 1, 1, 1, 1 },
			["FLASH1"] = { 1 },
			["FLASH1:A"] = { 1, 0, 1, 0, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
			["FLASH1:B"] = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 1, 1, 1, 1, 1 },
			["CRUISE"] = { 1 },
			["ALT"] = sequence():Alternate( 2, 3, 8 )
		}
	}
}

COMPONENT.Inputs = {
	["Emergency.Warning"] = {
		["MODE1"] = {
			Light = "ON"
		},
		["MODE2"] = {
			Light = "ON"
		},
		["MODE3"] = {
			Light = "ALT"
		},
	},
	["Emergency.Marker"] = {
		["ON"] = {
			Light = "CRUISE"
		}
	}
}