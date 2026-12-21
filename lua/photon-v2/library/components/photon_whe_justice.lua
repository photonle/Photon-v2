--[[
	Whelen Justice lightbars: photon_whe_justice_44, photon_whe_justice_50 and
	photon_whe_justice_56.

	A Justice is two 22" end sections with none, one or two 6" center sections
	between them, so the three sizes are built below from one definition and their
	number of center sections.

	Model body groups (source: .src/modelsrc/whelen_justice/build_justice.py)
		front_outer, front_middle, front_inner,
		rear_outer, rear_middle, rear_inner
							0 linear, 1 Con-3, 2 blank (both ends' modules switch together)
		front_center,
		rear_center			(50" and 56") the center sections' modules, as above
		corners, takedowns,
		alleys, feet,
		straps				0 shown, 1 blank
		tint_l, tint_r,
		tint_c (50"),
		tint_cl, tint_cr (56")
							0 blank, 1 shown: a section's tint, shown while its dome is
							colored (the Domes option sets these)

		The feet follow the foot_l / foot_r bones. The straps are the feet's strap
		mounts: each strap's hook follows strap_l / strap_r, a child of its foot's
		bone, and the strap stretches to it, so a vehicle fits the hooks to its
		roof's edges by moving those bones (as with the Liberty's).

	Options
		Domes	The domes' colors, from the bar's left end section (the _L groups' end)
				to its right: "clear", "red", "blue" or "amber". A single color is used
				for every section.
					Domes = "blue"
					Domes = { "red", "blue" }						44"
					Domes = { "red", "clear", "blue" }				50"
					Domes = { "red", "amber", "amber", "blue" }		56"
				As on the Vision SLR, a colored dome is its clear dome's mesh twice: a
				tint that multiplies what is seen through it (a DecalModulate material),
				then the dome. The option shows the section's tint body group and swaps
				its three materials, tint_<s>, lens_wall_<s> and lens_<s> (<s> being l,
				c, cl, cr or r), for tint_<color>, lens_wall_<color> and lens_<color>.
				The window in front of each alley light (lens_window) stays clear.

	Lights (models/schmal/whelen_justice_<size>_lights.mdl, generated with the bar)
		Every light but the projected takedown and alley illumination is a mesh from
		the lights model, as on the Liberty (photon_whe_liberty_48): the reflector or
		LED cups behind it, lifted a little off them and mapped with a 2D light's
		texture, drawn opaque in the light's color. A linear or corner module's mesh
		also has a core round the LED strip inside its rod: the strip stands in front
		of the reflector, and would stay dark against it. The meshes are modeled in
		place, so their elements take no position or angle. An element finds its mesh
		by its template's MeshName and its MeshSubIndex, its place among the lights of
		its type (the lights model's QC lists them).

		Each module position has a linear and a Con-3 element, and the bar's body
		groups pick the one that shows. The position's element group holds both:
		FO_L is the front outer module on the left, RI_R the rear inner on the right,
		FC (or FC_L and FC_R on the 56") the front center, and so on. CF_L, CF_R,
		CR_L and CR_R are the corner modules. Element ids differ between the sizes,
		so refer to these groups rather than to ids.

	State slots
		1 front left, 2 front right, 3 rear left, 4 rear right: each side's modules
		and its corner module. 5 the front center modules, 6 the rear center modules.
--]]

local sequence = Photon2.SequenceBuilder.New
local _, warn = Photon2.Debug.Declare( "Component" )

local UNITS = 1.4725 -- model units per inch

-- The domes (see Options above): the model's materials' folder, the sections' names
-- from the bar's left end to its right by its number of center sections, the
-- materials each section's dome is made of, and the colors there are besides clear
local MATERIALS = "schmal/photon/whelen_justice/"
local DOME_SECTIONS = {
	[0] = { { "l", "left" }, { "r", "right" } },
	[1] = { { "l", "left" }, { "c", "center" }, { "r", "right" } },
	[2] = { { "l", "left" }, { "cl", "center_left" }, { "cr", "center_right" }, { "r", "right" } },
}
local DOME_MATERIALS = { "tint_", "lens_wall_", "lens_" }
local DOME_COLORS = { ["red"] = true, ["blue"] = true, ["amber"] = true }

-- What the light meshes are drawn with (see photon_whe_liberty_48)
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

local linearEmissive = emissive( "photon_whe_justice_linear_lit", "photon/lights/whe_lib_detail.png" )
local cornerEmissive = emissive( "photon_whe_justice_corner_lit", "photon/lights/whe_lib_corner_detail.png" )
-- Each LED of a Con-3 or an LR11 maps onto one disc of this texture.
local ledEmissive = emissive( "photon_whe_justice_led_lit", "photon/lights/whe_lib_tkdn_shape.png" )

-- Joins element ids and group names (strings, or tables of them) into a frame's
-- list, each once.
local function list( ... )
	local result, seen = {}, {}
	local function add( part )
		if ( istable( part ) ) then
			for _, value in ipairs( part ) do add( value ) end
			return
		end
		for token in string.gmatch( tostring( part ), "%S+" ) do
			if ( not seen[token] ) then
				seen[token] = true
				result[#result + 1] = token
			end
		end
	end
	for i = 1, select( "#", ... ) do
		add( ( select( i, ... ) ) )
	end
	return table.concat( result, " " )
end

-- The module positions in their meshes' order (light_order in build_justice.py):
-- { group, body group }, the first's meshes being MeshSubIndex 1.
local function modulePositions( centers )
	local positions = {
		{ "FO_L", "front_outer" }, { "FO_R", "front_outer" },
		{ "FM_L", "front_middle" }, { "FM_R", "front_middle" },
		{ "FI_L", "front_inner" }, { "FI_R", "front_inner" },
		{ "RO_L", "rear_outer" }, { "RO_R", "rear_outer" },
		{ "RM_L", "rear_middle" }, { "RM_R", "rear_middle" },
		{ "RI_L", "rear_inner" }, { "RI_R", "rear_inner" },
	}
	if ( centers == 1 ) then
		positions[#positions + 1] = { "FC", "front_center" }
		positions[#positions + 1] = { "RC", "rear_center" }
	elseif ( centers == 2 ) then
		positions[#positions + 1] = { "FC_L", "front_center" }
		positions[#positions + 1] = { "FC_R", "front_center" }
		positions[#positions + 1] = { "RC_L", "rear_center" }
		positions[#positions + 1] = { "RC_R", "rear_center" }
	end
	return positions
end

-- The center modules on each face, and those on each half of the bar (a single
-- center module is on both halves)
local CENTER_MODULES = {
	[0] = { Front = {}, Rear = {}, FrontLeft = {}, FrontRight = {}, RearLeft = {}, RearRight = {} },
	[1] = { Front = { "FC" }, Rear = { "RC" }, FrontLeft = { "FC" }, FrontRight = { "FC" }, RearLeft = { "RC" }, RearRight = { "RC" } },
	[2] = {
		Front = { "FC_L", "FC_R" }, Rear = { "RC_L", "RC_R" },
		FrontLeft = { "FC_L" }, FrontRight = { "FC_R" }, RearLeft = { "RC_L" }, RearRight = { "RC_R" }
	},
}

local function registerJustice( size, centers )
	local COMPONENT = Photon2.LibraryComponent()

	COMPONENT.Name = "photon_whe_justice_" .. size
	COMPONENT.Author = "Photon"

	COMPONENT.Credits = {
		Model = "Schmal",
		Code = "Schmal"
	}

	COMPONENT.Title = "Whelen Justice (" .. size .. "\")"
	COMPONENT.Category = "Lightbar"
	COMPONENT.Model = "models/schmal/whelen_justice_" .. size .. ".mdl"

	local domeSections = DOME_SECTIONS[centers]
	local domeArguments = {}
	for index, section in ipairs( domeSections ) do
		domeArguments[index] = { section[2], "string" }
	end

	COMPONENT.DefineOptions = {
		["Domes"] = {
			Arguments = domeArguments,
			Description = "Colors the domes, from the bar's left end to its right. (clear, red, blue, amber)",
			Action = function( self, ... )
				local colors = { ... }
				self.SubMaterials = self.SubMaterials or {}
				self.BodyGroups = self.BodyGroups or {}
				for index, section in ipairs( domeSections ) do
					-- A single color is every section's
					local color = colors[index] or ( #colors == 1 and colors[1] ) or "clear"
					if ( color ~= "clear" and not DOME_COLORS[color] ) then
						warn( "Dome color [%s] is not clear, red, blue or amber.", tostring( color ) )
						color = "clear"
					end
					local colored = ( color ~= "clear" )
					self.BodyGroups["tint_" .. section[1]] = colored and 1 or 0
					-- A clear section's materials are set to themselves: that puts them back
					-- when a vehicle that had the section colored is reloaded
					for _, material in ipairs( DOME_MATERIALS ) do
						self.SubMaterials[MATERIALS .. material .. section[1]] = MATERIALS .. material .. ( colored and color or section[1] )
					end
				end
			end
		}
	}

	COMPONENT.States = {
		[1] = "R",
		[2] = "B",
		[3] = "R",
		[4] = "B",
		[5] = "W",
		[6] = "A"
	}

	local lightsModel = "models/schmal/whelen_justice_" .. size .. "_lights.mdl"

	COMPONENT.Templates = {
		["Mesh"] = {
			["Linear"] = {
				Model = lightsModel,
				MeshName = "schmal/photon/whelen_justice/light_linear",
				DrawMaterial = linearEmissive
			},
			["Con3"] = {
				Model = lightsModel,
				MeshName = "schmal/photon/whelen_justice/light_con3",
				DrawMaterial = ledEmissive
			},
			["Corner"] = {
				Model = lightsModel,
				MeshName = "schmal/photon/whelen_justice/light_corner",
				DrawMaterial = cornerEmissive
			},
			-- Alleys and takedowns: three small LEDs
			["LR11"] = {
				Model = lightsModel,
				MeshName = "schmal/photon/whelen_justice/light_lr11",
				DrawMaterial = ledEmissive,
				Brightness = 4
			}
		},
		["Projected"] = {
			["Illumination"] = {
				Material = "photon/flashlight/led_linear.png",
				Brightness = 2
			}
		}
	}

	-- Elements are numbered from 1 without gaps: every linear module, every Con-3, the
	-- corners, the LR11s, then the projected lights.
	local elements, groups = {}, {}
	local function add( group, element )
		elements[#elements + 1] = element
		groups[group] = groups[group] or {}
		table.insert( groups[group], #elements )
	end

	local positions = modulePositions( centers )
	for index, position in ipairs( positions ) do
		add( position[1], { "Linear", MeshSubIndex = index, RequiredBodyGroups = { [position[2]] = 0 } } )
	end
	for index, position in ipairs( positions ) do
		add( position[1], { "Con3", MeshSubIndex = index, RequiredBodyGroups = { [position[2]] = 1 } } )
	end
	for index, group in ipairs( { "CF_L", "CF_R", "CR_L", "CR_R" } ) do
		add( group, { "Corner", MeshSubIndex = index, RequiredBodyGroups = { ["corners"] = 0 } } )
	end
	add( "AlleyLeft", { "LR11", MeshSubIndex = 1, RequiredBodyGroups = { ["alleys"] = 0 } } )
	add( "AlleyRight", { "LR11", MeshSubIndex = 2, RequiredBodyGroups = { ["alleys"] = 0 } } )
	add( "TakedownLeft", { "LR11", MeshSubIndex = 3, RequiredBodyGroups = { ["takedowns"] = 0 } } )
	add( "TakedownRight", { "LR11", MeshSubIndex = 4, RequiredBodyGroups = { ["takedowns"] = 0 } } )

	-- The projected lights, 0.05" in front of the LR11s' lenses at the modules' height
	-- (MODULE_Z in build_justice.py): inches from the bar's middle, its end barEnd
	-- inches out
	local function at( x, y, z ) return Vector( x, y, z ) * UNITS end
	local barEnd = 22 + centers * 6.125 / 2
	local height = 1.38
	add( "TakedownLeftIllum", { "Illumination", at( 5.7, barEnd - 6.55, height ), Angle( 0, -90, 0 ), RequiredBodyGroups = { ["takedowns"] = 0 } } )
	add( "TakedownRightIllum", { "Illumination", at( 5.7, -( barEnd - 6.55 ), height ), Angle( 0, -90, 0 ), RequiredBodyGroups = { ["takedowns"] = 0 } } )
	add( "AlleyLeftIllum", { "Illumination", at( 0, barEnd - 0.33, height ), Angle( 0, 0, 0 ), RequiredBodyGroups = { ["alleys"] = 0 } } )
	add( "AlleyRightIllum", { "Illumination", at( 0, -( barEnd - 0.33 ), height ), Angle( 0, 180, 0 ), RequiredBodyGroups = { ["alleys"] = 0 } } )

	COMPONENT.Elements = elements
	COMPONENT.ElementGroups = groups

	local center = CENTER_MODULES[centers]
	local frontLeft, frontRight = { "FO_L", "FM_L", "FI_L" }, { "FO_R", "FM_R", "FI_R" }
	local rearLeft, rearRight = { "RO_L", "RM_L", "RI_L" }, { "RO_R", "RM_R", "RI_R" }

	COMPONENT.StateMap = "[1] " .. list( frontLeft, "CF_L" ) .. " [2] " .. list( frontRight, "CF_R" )
		.. " [3] " .. list( rearLeft, "CR_L" ) .. " [4] " .. list( rearRight, "CR_R" )
	if ( centers > 0 ) then
		COMPONENT.StateMap = COMPONENT.StateMap .. " [5] " .. list( center.Front ) .. " [6] " .. list( center.Rear )
	end

	-- Each half of the bar's warning lights
	local left = list( frontLeft, rearLeft, "CF_L CR_L", center.FrontLeft, center.RearLeft )
	local right = list( frontRight, rearRight, "CF_R CR_R", center.FrontRight, center.RearRight )
	local lr11 = "AlleyLeft AlleyRight TakedownLeft TakedownRight"

	-- The rear modules for the traffic advisor: six steps from the right end to the
	-- left, and the inner, middle and outer pairs
	local sweep = { "RO_R", "RM_R", list( "RI_R", center.RearRight ), list( "RI_L", center.RearLeft ), "RM_L", "RO_L" }
	local inner, middle, outer = list( "RI_L RI_R", center.Rear ), "RM_L RM_R", "RO_L RO_R"

	local traffic = { sweep[1], sweep[2], sweep[3], sweep[4], sweep[5], sweep[6], inner, middle, outer }
	local fill = {}
	for i = 1, 6 do
		fill[i] = "[A] " .. list( unpack( sweep, 1, i ) )
		fill[6 + i] = "[A] " .. list( unpack( sweep, 7 - i, 6 ) )
	end
	fill[13] = "[A] " .. inner
	fill[14] = "[A] " .. list( inner, middle )
	fill[15] = "[A] " .. list( inner, middle, outer )

	COMPONENT.Segments = {
		All = {
			Frames = {
				[1] = list( left, right ) .. " [W] " .. lr11,
				[2] = left,
				[3] = right,
			},
			Sequences = {
				["ON"] = { 1 },
				["SINGLE_FLASH"] = sequence():Alternate( 2, 3, 8 ),
				["DOUBLE_FLASH"] = sequence():DoubleFlash( 2, 3 ),
				["TRIPLE_FLASH"] = sequence():TripleFlash( 2, 3 ),
			}
		},
		Takedown = {
			Frames = {
				[1] = "[W] TakedownLeft",
				[2] = "[W] TakedownRight",
				[3] = "[W] TakedownLeft TakedownRight TakedownLeftIllum TakedownRightIllum"
			},
			Sequences = {
				["ALT"] = sequence():Alternate( 1, 2, 7 ),
				["ALT2"] = sequence():Alternate( 1, 2, 7 ):Do( 4 ):Alternate( 1, 2, 3 ):Do( 8 ),
				["TRIPLE_FLASH"] = sequence():TripleFlash( 1, 2 ),
				["ILLUM"] = { 3 }
			}
		},
		Alley = {
			Frames = {
				[1] = "[W] AlleyLeft",
				[2] = "[W] AlleyRight",
			},
			Sequences = {
				["ALT"] = sequence():Alternate( 1, 2, 7 ),
				["TRIPLE_FLASH"] = sequence():TripleFlash( 1, 2 ),
				["DOUBLE_FLASH"] = sequence():DoubleFlash( 1, 2 ),
			}
		},
		AlleyLeft = {
			Frames = {
				[1] = "[W] AlleyLeft",
				[2] = "[W] AlleyLeft AlleyLeftIllum"
			},
			Sequences = {
				["ON"] = { 1 },
				["ILLUM"] = { 2 }
			}
		},
		AlleyRight = {
			Frames = {
				[1] = "[W] AlleyRight",
				[2] = "[W] AlleyRight AlleyRightIllum"
			},
			Sequences = {
				["ON"] = { 1 },
				["ILLUM"] = { 2 }
			}
		},
		Marker = {
			Frames = {
				[1] = "CF_L CF_R CR_L CR_R",
			},
			Sequences = {
				["CORNER"] = { 1 },
			}
		},
		Traffic = {
			Frames = traffic,
			Sequences = {
				["LEFT"] = sequence():Sequential( 1, 6 ):Stretch( 2 ):Hold( 1 ):Alternate( 0, 6, 4 ):Do( 2 ):Off( 1 ),
				["RIGHT"] = sequence():Sequential( 6, 1 ):Stretch( 2 ):Hold( 1 ):Alternate( 0, 1, 4 ):Do( 2 ):Off( 1 ),
				["CENOUT"] = sequence():Sequential( 7, 9 ):Stretch( 3 ):Hold( 1 ):Alternate( 0, 9, 4 ):Do( 2 ):Off( 1 ),
			}
		},
		AmberTrafficFill = {
			Frames = fill,
			Sequences = {
				["LEFT"] = sequence():Sequential( 1, 6 ):Add( 5, 6, 5, 6, 5, 6 ):Off( 1 ):StretchAll( 3 ),
				["RIGHT"] = sequence():Sequential( 7, 12 ):Add( 11, 12, 11, 12, 11, 12 ):Off( 1 ):StretchAll( 3 ),
				["CENOUT"] = sequence():Sequential( 13, 15 ):Add( 14, 15, 14, 15 ):Off( 1 ):StretchAll( 4 ),
			}
		},
		FrontCut = {
			Frames = {
				[1] = "[OFF] " .. list( frontLeft, frontRight, center.Front, "CF_L CF_R TakedownLeft TakedownRight TakedownLeftIllum TakedownRightIllum" ),
			},
			Sequences = {
				["CUT"] = { 1 },
			}
		},
		RearCut = {
			Frames = {
				[1] = "[OFF] " .. list( rearLeft, rearRight, center.Rear, "CR_L CR_R" ),
			},
			Sequences = {
				["CUT"] = { 1 },
			}
		},
		Rear = {
			Frames = {
				[1] = list( rearLeft, "CR_L", center.RearLeft ),
				[2] = list( rearRight, "CR_R", center.RearRight ),
				[3] = list( rearLeft, rearRight, "CR_L CR_R", center.Rear ),
			},
			Sequences = {
				["ON"] = { 3 },
				["TRIPLE_FLASH"] = sequence():TripleFlash( 1, 2 ),
			}
		},
	}

	COMPONENT.Patterns = {
		["ALT_W"] = {
			{ "All", "TRIPLE_FLASH" },
			{ "Takedown", "TRIPLE_FLASH" },
			{ "Alley", "TRIPLE_FLASH:180" }
		},
		["ALT"] = {
			{ "All", "TRIPLE_FLASH" },
		},
	}

	COMPONENT.Inputs = {
		["Emergency.Warning"] = {
			["MODE1"] = {
				Rear = "TRIPLE_FLASH"
			},
			["MODE2"] = {
				"ALT"
			},
			["MODE3"] = {
				"ALT_W"
			}
		},
		["Emergency.SceneForward"] = {
			["ON"] = {
				Takedown = "ILLUM"
			},
			["FLOOD"] = {
				Takedown = "ILLUM"
			}
		},
		["Emergency.SceneLeft"] = {
			["ON"] = {
				AlleyLeft = "ILLUM"
			},
		},
		["Emergency.SceneRight"] = {
			["ON"] = {
				AlleyRight = "ILLUM"
			}
		},
		["Emergency.Marker"] = {
			["ON"] = {
				Marker = "CORNER"
			}
		},
		["Emergency.Directional"] = {
			["LEFT"] = {
				Traffic = "LEFT"
			},
			["RIGHT"] = {
				Traffic = "RIGHT"
			},
			["CENOUT"] = {
				Traffic = "CENOUT"
			}
		},
		["Emergency.Cut"] = {
			["FRONT"] = { FrontCut = "CUT" },
			["REAR"] = { RearCut = "CUT" },
		}
	}

	Photon2.RegisterComponent( COMPONENT )
end

registerJustice( 44, 0 )
registerJustice( 50, 1 )
registerJustice( 56, 2 )
