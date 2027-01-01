if (Photon2.ReloadVehicleFile()) then return end
local VEHICLE = Photon2.LibraryVehicle()

local sequence = Photon2.SequenceBuilder.New

VEHICLE.Title = "UK Ambulance Demonstrator"

VEHICLE.Vehicle = "sm13bmwf11"

VEHICLE.Category = "Photon 2"

VEHICLE.Author = "mighters"

VEHICLE.Properties = {
	Skin = 0,
	Color = Color( 255, 255, 255 ),
}

VEHICLE.BodyGroups = {
	["Window Trim"] = 0,
}

VEHICLE.SubMaterials = {
	[2] = "models/supermighty/2013_f11/f13_pol/ambulance",
	[11] = "models/supermighty/2013_f11/f13_pol/ambulance_glass",
	[12] = "models/supermighty/2013_f11/f13_pol/ambulance_glass",
}

VEHICLE.WorkshopRequirements = {
	[3255257684] = "2013 BMW 5 Series F11",
	[739684120] = "SGM Shared Textures",
}

VEHICLE.Siren = "premier_hazard_7004"

VEHICLE.Components = {
	{
		Component = "photon_standard_bmwf11",
		Position = Vector( 0, 0, 0 ),
		Angles = Angle( 0, 0, 0 ),
		Scale = 1,
		Segments = {
			SignalFlash = {
				Frames = {
					[1] = "[B] 7",
					[2] = "[B] 8",
				},
				Sequences = {
					["Flash"] = sequence():QuadFlash( 1, 2 ),
				}
			},
			FogLight = {
				Frames = {
                [0] = "25 [~OFF2] 24",
                [1] = "24 [~OFF2] 25",
                },
                Sequences = {
                    ["WIGWAG"] = sequence():Alternate( 0, 1, 8 ),
                }
			},
		},
		Inputs = {
			["Emergency.Warning"] = {
				["MODE3"] = {
					["SignalFlash"] = "Flash",
					["FogLight"] = "WIGWAG",
				}
			}
		}
	},
	{
		Component = "siren_prototype",
		Position = Vector( 0, 111, 14 ),
		Angles = Angle( 0, -90, 0 ),
		Scale = 1,
		Siren = 1
	},
	{
		Component = "photon_whe_justice_44",
	    Position = Vector( 0, -17, 72.3),
		Angles = Angle( 1.2, 90, 0 ),
		Scale = 0.82,
				BodyGroups = {
			["Takedowns"] = 1,
			["Tint_l"] = 0,
			["Tint_r"] = 0,
			["Straps"] = 1,
		},
		Segments = {
			BLUES = {
				Frames = {
					[1] = "[B] 1 5 7 9 11 15",
					[2] = "[B] 2 6 8 10 12 16"
				},
				Sequences = {
					["TRIPLE_FLASH"] = sequence():TripleFlash( 1, 2 ):SetDrift(),
				},
			},
			TAKEDOWNS = {
				Frames = {
					[1] = "[W] 3",
					[2] = "[W] 4",
				},
				Sequences = {
					["FLASH"] = sequence():Alternate( 1, 2, 10),
				}
			},
			REDS = {
				Frames = {
					[1] = "[R] 14",
					[2] = "[R] 13",
				},
				Sequences = {
					["FLASH"] = sequence():TripleFlash( 1, 2 ),--:Hold( 5 ),
				},
			}
		},
		Inputs = {
			["Emergency.Warning"] = {
				["MODE3"] = {
					BLUES = "TRIPLE_FLASH",
					TAKEDOWNS = "FLASH",
				},
			},
			["Emergency.Marker"] = {
		        ["ON"] = {
					REDS = "FLASH",
		        },
	        },
		}
	},
	{
		Component = "photon_whe_ion",
		Position = Vector( 9.42, 114.6, 31 ),
		Angles = Angle( 90, 0, 0 ),
		Scale = 0.9,
		Phase = "A",
		States = {"B"},
		Inputs = {
			["Emergency.Warning"] = {
				["MODE3"] = {
					Light = "QUAD_FLASH"
				},
			},
		},
	},
	{
		Component = "photon_whe_ion",
		Position = Vector( -9.42, 114.6, 31 ),
		Angles = Angle( 90, 0, 0 ),
		Scale = 0.9,
		States = {"B"},
		Phase = "B",
		Inputs = {
			["Emergency.Warning"] = {
				["MODE3"] = {
					Light = "QUAD_FLASH"
				},
			},
		},
	},
	{
		Component = "photon_whe_ion",
		Position = Vector( 10.87, 114.6, 31 ),
		Angles = Angle( 90, 0, 0 ),
		Scale = 0.9,
		Phase = "A",
		States = {"W"},
		Inputs = {
			["Emergency.Warning"] = {
				["MODE3"] = {
					Light = "TRI_FLASH_HOLD"
				},
			},
		},
	},
	{
		Component = "photon_whe_ion",
		Position = Vector( -10.87, 114.6, 31 ),
		Angles = Angle( 90, 0, 0 ),
		Scale = 0.9,
		Phase = "B",
		States = {"W"},
		Inputs = {
			["Emergency.Warning"] = {
				["MODE3"] = {
					Light = "TRI_FLASH_HOLD"
				},
			},
		},
	},
	{
		Component = "photon_whe_ion_spitfire",
		Position = Vector( 0, 41.5, 50 ),
		Angles = Angle( 0, 0, 0 ),
		Scale = 1,
		States = {"B"},
		Inputs = {
			["Emergency.Warning"] = {
				["MODE3"] = {
					Light = "DOUBLE_FLASH_HOLD",
				},
			},
		},
	},
}

VEHICLE.Props = {
		{
		Model = "models/supermighty/props/bmw530d_plates.mdl",
		Position = Vector( 0, 0, 0 ),
		Angles = Angle( 0, -90, 0 ),
		Scale = 1,
	}
}

VEHICLE.Schema = {
    ["Emergency.Warning"] = {
        { Label = "PRIMARY" },
        { Mode = "MODE3", Label = "RESPONSE" },
    },
}
