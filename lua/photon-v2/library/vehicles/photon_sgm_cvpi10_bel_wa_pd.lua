if (Photon2.ReloadVehicleFile()) then return end
local VEHICLE = Photon2.LibraryVehicle()

local sequence = Photon2.SequenceBuilder.New

VEHICLE.Title 		= "Bellingham Police Department - Ford Crown Victoria (2010)"
VEHICLE.Vehicle		= "cvpi_hd_sgm"
-- NOTE: "Photon 2" is a protected category!
VEHICLE.Category 	= "Photon 2"
VEHICLE.Author		= "Schmal"

VEHICLE.WorkshopRequirements = {
	[2624099772] = "2010 Ford Crown Victoria P7B",
	[3827118269] = "Crown Victoria Dependencies",
	[218869210] = "SGM Shared Textures",
}

VEHICLE.Siren = { "whelen_295hfsa6" }

local livery = PhotonMaterial.New({
	Name = "schmal_cvpi10_bel_wa_pd",
	Shader = "VertexLitGeneric",
	Parameters = {
		["$basetexture"] = "schmal/liveries/sgm_cvpi10/bel_wa_pd.png",
		["$bumpmap"] = "photon/common/flat",

		["$envmap"] = "env_cubemap",
		["$envmaptint"] = Vector( 0.3, 0.3, 0.3 ),
		["$envmapfresnel"] = 1,

		["$phong"] = 1,
		["$phongboost"] = 15,
		["$phongexponent"] = 3,
		["$phongfresnelranges"] = Vector( 0.22, 0.2, 2 ),

		["$rimlight"] = 1,
		["$rimlightexponent"] = 2,
		["$rimlightboost"] = 1,
		["$rimmask"] = 1,

		["$phongexponenttexture"] = "photon/common/flat_exp",
		["$basemapluminancephongmask"] = 1,
		["$phongalbedotint"] = 1,

		["$nodecal"] = 1
	}
})

-- Window glass carrying the unit number on the windshield and rear window.
-- The shader values are those of the car's own "windows" material.
local glass = PhotonMaterial.New({
	Name = "schmal_cvpi10_bel_wa_pd_glass",
	Shader = "VertexLitGeneric",
	Parameters = {
		["$basetexture"] = "schmal/liveries/sgm_cvpi10/bel_wa_pd_glass.png",
		["$bumpmap"] = "sentry/shared/glass_nm",

		["$translucent"] = 1,
		["$halflambert"] = 1,

		["$envmap"] = "env_cubemap",
		["$envmaptint"] = Vector( 0.5, 0.5, 0.5 ),
		["$envmapfresnel"] = 1,

		["$phong"] = 1,
		["$phongboost"] = 5,
		["$phongexponent"] = 55,
		["$phongfresnelranges"] = Vector( 1, 3, 1 ),

		["$nodecal"] = 1
	}
})

-- Applied to the model's "SKIN" (paint) material.
VEHICLE.Livery = livery.MaterialName

-- Sub-material 11 is the outside face of the glass ("windows").
VEHICLE.SubMaterials = {
	["11"] = glass.MaterialName,
}

VEHICLE.Equipment = {
	{
		Category = "HUD",
		Options = {
			{
				Option = "HUD",
				Components = {
					{
						Component = "photon_hud_default"
					}
				}
			}
		}
	},
	{
		Category = "Standard Lighting",
		Options = {
			{
				Option = "Default",
				VirtualComponents = {
					{
						Component = "photon_standard_cvpi10",
						Segments = {
							Headlight_flashers = {
								Sequences = {
									-- Left, then right, for 6 frames (0.25 seconds) each
									["WIGWAG"] = sequence():Alternate( 1, 2, 6 )
								}
							}
						},
						Inputs = {
							["Emergency.Warning"] = {
								-- FLASH3 is the component's own alternation of the tail lights and the
								-- reverse lights, 5 frames (about 0.2 seconds) each.
								["MODE1"] = {
									Taillight_flashers = "FLASH3",
								},
								["MODE2"] = {
									Taillight_flashers = "FLASH3",
								},
								["MODE3"] = {
									Headlight_flashers = "WIGWAG",
									Taillight_flashers = "FLASH3",
								}
							}
						}
					}
				}
			}
		}
	},
	{
		Category = "Lightbar",
		Options = {
			{
				Option = "Whelen Liberty (48\")",
				Components = {
					{
						Component = "photon_whe_liberty_48",
						Position = Vector( 0, -19.2, 68.7 ),
						Angles = Angle( 0.5, 90, 0 ),
						Scale = 0.8,
						-- Bellingham's layout: the frame is split into three 16" sections, and
						-- the center section front and rear is [takedown] [module] [takedown].
						BodyGroups = {
							["front_inner"] = 5,	-- center_f3: takedown pods either side of a center module
							["rear_inner"] = 2,		-- center_r3: the same, rear-facing
							["front_frame"] = 1,	-- frame_thirds_f
							["rear_frame"] = 1,		-- frame_thirds_r
							["straps"] = 0,
							["alpr"] = 1,			-- license plate reader cameras on plates under the feet
						},
						StateMap = "[R] 3 5 7 9 13 14 [B] 4 6 8 10 11 12 47 44",
						Segments = {
							BPD_Front = {
								Frames = {
									[1] = "3 5 7",
									[2] = "4 6 8",
									[3] = "3 6 7",
									[4] = "4 5 8",
									[5] = "3 4 5 6 7 8"
								},
								Sequences = {
									["ON"] = { 1 },
									["CYCLE"] = sequence()
										:InterFlash( 3, 4, 3, 4 ):Do( 8 ):Gap( 2 )
										:Alternate( 1, 2, 5, 1 ):Do( 6 )
										:Alternate( 0, 5, 10 ):Do( 2 ):Off( 10 ),
								}
							},
							BPD_Rear = {
								Frames = {
									[1] = "9 11 13 47",
									[2] = "10 12 14 47",
									[3] = "9 13 14 10",
									[4] = "11 12 47",
									[5] = "9 10 11 12 13 14 47"
								},
								Sequences = {
									["ON"] = { 4 },
									["CYCLE"] = sequence()
										:InterFlash( 3, 4, 3, 4 ):Do( 8 ):Gap( 2 )
										:Alternate( 1, 2, 5, 1 ):Do( 6 )
										:Alternate( 0, 5, 10 ):Do( 2 ):Off( 10 ),
								}
							},
						},
						Inputs = {
							["Emergency.SceneForward"] = {
								["ON"] = {
									Takedown = "ILLUM",
								},
								["FLOOD"] = {
									Takedown = "ILLUM",
								}
							},
							["Emergency.Warning"] = {
								["MODE1"] = {
									BPD_Rear = "CYCLE",
								},
								["MODE2"] = {
									BPD_Rear = "CYCLE",
									BPD_Front = "CYCLE"
								},
								["MODE3"] = {
									BPD_Rear = "CYCLE",
									BPD_Front = "CYCLE",
									Takedown = "ALT2",
									Alley = "DOUBLE_FLASH"
								}
							},
							["Emergency.Marker"] = {
								["ON"] = {
									All = "ON"
								}
							}
						}
					}
				}
			}
		}
	},
	{
		Category = "Hide-Aways",
		Options = {
			{
				Option = "SOS Undercover",
				Components = {
					-- One in each corner lamp, on the bucket's inboard wall just ahead of the marker bulb.
					{
						Name = "@undercover",
						Component = "photon_sos_undercover",
						Position = Vector( -33.55, 104.1, 28.4 ),
						Angles = Angle( 0, 82, -90 ),
						Scale = 0.4,
						Phase = "A",
						States = { "R", "B" },
						Elements = {
							-- The wall faces straight out to the side, so the 2D light is turned
							-- 45 degrees toward the front to be seen from ahead of the car as well.
							[3] = { "Mid", Vector( 0, 0, 1.2 ), Angle( -52, 0, 0 ) },
						},
						Segments = {
							Light = {
								Sequences = {
									-- Two flashes and a 3-frame hold on one side, then the same on the other
									["FLASH_HOLD:A"] = sequence():FlashHold( 1, 2, 3 ):Add( 0 ):Do( 8 ),
									["FLASH_HOLD:B"] = sequence():Add( 0 ):Do( 8 ):FlashHold( 1, 2, 3 ),
								}
							}
						},
						Inputs = {
							["Emergency.Warning"] = {
								["MODE1"] = {},
								["MODE2"] = { Light = "FLASH_HOLD" },
								["MODE3"] = { Light = "FLASH_HOLD" },
							}
						}
					},
					{
						Inherit = "@undercover",
						Position = Vector( 33.55, 104.1, 28.4 ),
						Angles = Angle( 0, 98, 90 ),
						Phase = "B",
						States = { "B", "R" },
					}
				}
			}
		}
	},
	{
		Category = "Police Equipment",
		Options = {
			{
				Option = "Default",
				Components = {
					{
						Component = "siren_prototype",
						Position = Vector( 0, 100, 20 ),
						Angles = Angle( 0, -90, 0 ),
						Scale = 0.8,
						Siren = 1
					}
				},
				BodyGroups = {
					{ BodyGroup = "pushbar", Value = 0 },		-- the car's own push bumper is hidden: see Push Bar
					{ BodyGroup = "hubcaps", Value = 1 },		-- center caps
					{ BodyGroup = "spotlight_l", Value = 1 },	-- the car's spotlights are hidden: see Spotlights
					{ BodyGroup = "spotlight_r", Value = 1 },
					{ BodyGroup = "windowbars", Value = 1 },	-- bars over the rear door windows
				}
			}
		}
	},
	{
		Category = "Push Bar",
		Options = {
			{
				Option = "Setina",
				Props = {
					-- 12" pads, no fender wraps. The pads' faces are 9 ahead of the bumper cover.
					{
						Model = "models/schmal/pushbar_cvpi10.mdl",
						Position = Vector( 0, 117.66, 12.47 ),
						Angles = Angle( 0, 0, 0 ),
						Scale = 1
					}
				}
			}
		}
	},
	{
		Category = "Spotlights",
		Options = {
			{
				Option = "PAR46",
				Components = {
					{
						Component = "photon_par46_left",
						Position = Vector( -35.06, 26.46, 49.28 ),
						Angles = Angle( 0, 0, 0 ),
						Scale = 1
					},
					{
						Component = "photon_par46_right",
						Position = Vector( 35.06, 26.46, 49.28 ),
						Angles = Angle( 0, 0, 0 ),
						Scale = 1
					}
				}
			}
		}
	},
	{
		Category = "Antennas",
		Options = {
			{
				Option = "Default",
				Props = {
					{
						Name = "@lojack",
						Model = "models/sentry/antenna1.mdl",
						Position = Vector( -6.5, -43.2, 67.43 ),
						Angles = Angle( -1.6, 0, 3.1 ),
						Scale = Vector( 1, 1, 1.8 )
					},
					{
						Inherit = "@lojack",
						Position = Vector( 6.5, -43.2, 67.43 ),
						Angles = Angle( 1.6, 0, 3.1 )
					},
					{
						Inherit = "@lojack",
						Position = Vector( -6.5, -53.8, 66.52 ),
						Angles = Angle( -1.9, 0, 7 )
					},
					{
						Inherit = "@lojack",
						Position = Vector( 6.5, -53.8, 66.52 ),
						Angles = Angle( 1.9, 0, 7 )
					},
					{
						Model = "models/schmal/antennas/antenna_1.mdl",
						Position = Vector( 0, 0, 67.01 ),
						Angles = Angle( 0, 0, -8 ),
						Scale = 1
					},
					{
						Model = "models/sentry/antenna3.mdl",
						Position = Vector( 0, -93, 48.64 ),
						Angles = Angle( 0, 0, -1.6 ),
						Scale = 1
					},
					{
						Model = "models/schmal/antenna_pod_trimode.mdl",
						Position = Vector( 0, -117, 47.38 ),
						Angles = Angle( 0, 0, 3.6 ),
						Scale = Vector( 1.2, 1.2, 2.2 )
					}
				}
			}
		}
	},
	{
		Category = "License Plates",
		Options = {
			{
				Option = "Washington",
				Props = {
					{
						Name = "@plate",
						Model = "models/license/na_license_plate.mdl",
						Position = Vector( 0, 118.82, 18.1 ),
						Angles = Angle( 0, 180, 96.5 ),
						Scale = 1.18,
						SubMaterials = {
							[1] = "photon/license/plates/ph2_wa"
						},
						BodyGroups = {
							["screws_top"] = 1,
							["screws_bottom"] = 1,
							["face"] = "face_circular"
						}
					},
					{
						Inherit = "@plate",
						Position = Vector( 0, -124.51, 36.4 ),
						Angles = Angle( 0, 0, 78.4 )
					}
				}
			}
		}
	},
	{
		Category = "Interior Equipment",
		Options = {
			{
				Option = "Default",
				Components = {
					{
						Component = "photon_pan_toughbookcf30",
						Position = Vector( 6.72, 12.5, 35.7 ),
						Angles = Angle( 0, 30, 0 ),
						Scale = 1,
						Options = {
							Pole = -7,
							Base = -60,
						}
					},
					{
						Component = "photon_whe_cencom_sapphire",
						Position = Vector( -0.1, 4.1, 24.7 ),
						Angles = Angle( 20.3, -90, 0 ),
						Scale = 1
					}
				}
			}
		}
	},
	{
		Category = "Controller Sound",
		Options = {
			{
				Option = "Whelen",
				InteractionSounds = {
					{ Class = "Controller", Profile = "whelen_cencom" }
				}
			}
		}
	},
}
