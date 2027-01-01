-- Helper functions for compiling components
Photon2.ComponentBuilder = {}

local string = string

-- Reads a name from a frame or a StateMap. Group names come first, so a group can be called "1"
-- or "1.2". Any other whole number is an element's ID.
---@param name string
---@param elementGroups? table<string, integer[]>
---@return string | integer
function Photon2.ComponentBuilder.ParseElementName( name, elementGroups )
	if ( elementGroups and elementGroups[name] ) then return name end
	local id = tonumber( name )
	if ( id and id % 1 == 0 ) then return id end
	return name
end

---@param colorMap string
---@param lightGroups table<string, integer[]>
function Photon2.ComponentBuilder.StateMap( colorMap, lightGroups, stateSlots )
	colorMap = string.Replace( colorMap, "\n", " " )
	colorMap = string.Replace( colorMap, "\t", " " )
	colorMap = string.Trim( colorMap )
	while string.find( colorMap, "  " ) do
		colorMap = string.Replace( colorMap, "  ", " " )
	end

	local blocks = string.Split( colorMap, " " )
	
	-- micro optimization
	local validatedStateSlot = false

	local result = {}

	local current
	for i=1, #blocks do
		local block = blocks[i]
		if ( block == "" ) then continue end
		if ( string.StartsWith( block, "[" ) ) then
			block = string.sub( block, 2, string.len(block) - 1 )
			block = string.Replace( block, " ", "" )
			current = string.Split( block, "/" )
			
			for i=1, #current do
				-- If the provided state is a number, it is assumed that it's a slot.
				-- (numeric state names aren't supported)
				local asNumber = tonumber( current[i] )
				if ( asNumber ) then
					if ( not validatedStateSlot ) then
						if ( not istable( stateSlots ) ) then
							error( "Failed to setup StateMap because StateSlots is invalid. Ensure you have COMPONENT.States = {} configured.")
						end
						if ( not stateSlots[asNumber] ) then
							error( "Failed to setup StateMap because slot [" .. tostring(current[i]) .. "] is not defined in COMPONENT.States.")
						end
						validatedStateSlot = true
					end
					current[i] = stateSlots[asNumber]
				end
			end
		else
			local element = Photon2.ComponentBuilder.ParseElementName( block, lightGroups )
			if ( isnumber( element ) ) then
				result[element] = current
			else
				local group = lightGroups and lightGroups[element]
				if ( not group ) then
					error( string.format( "Invalid light group [%s]", block ) )
				end
				for _i=1, #group do
					result[group[_i]] = current
				end
			end
		end
	end

	return result
end

-- Discards inherited sequences for each channel:mode the child explicitly declares. This is a
-- special case where normal deep inheritance is rarely desired (for easier pattern overrding).
---@param childInputs table Original input table from child.
---@param mergedInputs table The merged input table created from inheritance.
function Photon2.ComponentBuilder.InheritInputs( childInputs, mergedInputs )
	if ( childInputs ) then
		for channel, modes in pairs( childInputs ) do
			if ( not istable( modes ) ) then continue end
			for mode, sequences in pairs( modes ) do
				mergedInputs[channel][mode] = sequences
			end
		end
	end
end

function Photon2.ComponentBuilder.SetupAutomaticVehicleLighting( component )
	local mixin = {
		VirtualOutputs = {
			-- The first entry that matches wins, so PARKING has to come before HEADLIGHTS. HEADLIGHTS has no
			-- transmission condition, so the headlights stay on after the engine is turned off, until
			-- PlayerExitedLinkedVehicle turns them off.
			["Vehicle.AutomaticLighting"] = {
				{
					Mode = "PARKING",
					Conditions = {
						["Vehicle.Ambient"] = { "DARK" },
						["Vehicle.Lights"] = { "AUTO" },
						["Vehicle.Engine"] = { "ON" },
						["Vehicle.Transmission"] = { "PARK" }
					}
				},
				{
					Mode = "HEADLIGHTS",
					Conditions = {
						["Vehicle.Ambient"] = { "DARK" },
						["Vehicle.Lights"] = { "AUTO" }
					}
				},
				{
					Mode = "DRL",
					Conditions = {
						["Vehicle.Transmission"] = { "DRIVE", "REVERSE" },
						["Vehicle.Lights"] = { "AUTO" },
					}
				}
			}
		},
		InputPriorities = {
			["Vehicle.AutomaticLighting"] = 21
		},
		Inputs = {
			["Vehicle.AutomaticLighting"] = {
				["HEADLIGHTS"] = table.Copy( component.Inputs["Vehicle.Lights"]["HEADLIGHTS"] or {} ),
				["PARKING"] = table.Copy( component.Inputs["Vehicle.Lights"]["PARKING"] or {} ),
				["DRL"] = table.Copy( component.Inputs["Vehicle.Lights"]["DRL"] or {} )
			}
		}
	}

	table.Merge( component, mixin )
end

function Photon2.ComponentBuilder.SetupParkMode( component, params )
	if ( not istable( params ) ) then params = { "Emergency.Warning", "MODE2" } end
	local sequences = component.Inputs[params[1]][params[2]]

	-- Ignore automatic copying if the input is manually defined
	if ( component.Inputs and component.Inputs["Emergency.ParkedWarning"] and component.Inputs["Emergency.ParkedWarning"]["MODE3"] ) then
		sequences = component.Inputs["Emergency.ParkedWarning"]["MODE3"]
	end

	if ( istable( sequences ) ) then sequences = table.Copy( sequences ) end

	local mixin = {
		VirtualOutputs = {
			["Emergency.ParkedWarning"] = {
				{
					Mode = "MODE3",
					Conditions = {
						["Vehicle.Transmission"] = { "PARK" },
						["Emergency.Warning"] = { "MODE3" }
					}
				}
			},
		},
		InputPriorities = {
			["Emergency.ParkedWarning"] = 45
		},
		Inputs = {
			["Emergency.ParkedWarning"] = {
				["MODE3"] = sequences
			}
		}
	}
	table.Merge( component, mixin )
end

function Photon2.ComponentBuilder.SetupNightParkMode( component, params )
	if ( not istable( params ) ) then params = { "Emergency.Warning", "MODE3" } end
	local sequences = component.Inputs[params[1]][params[2]]
	
	-- Ignore automatic copying if the input is manually defined
	if ( component.Inputs and component.Inputs["Emergency.NightParkedWarning"] and component.Inputs["Emergency.NightParkedWarning"]["MODE3"] ) then
		sequences = component.Inputs["Emergency.NightParkedWarning"]["MODE3"]
	end
	
	local mixin = {
		VirtualOutputs = {
			["Emergency.NightParkedWarning"] = {
				{
					Mode = "MODE3",
					Conditions = {
						["Vehicle.Transmission"] = { "PARK" },
						["Emergency.Warning"] = { "MODE3" },
						["Vehicle.Ambient"] = { "DARK" }
					}
				}
			},
		},
		InputPriorities = {
			["Emergency.NightParkedWarning"] = 46
		},
		Inputs = {
			["Emergency.NightParkedWarning"] = {
				["MODE3"] = table.Copy( sequences )
			}
		}
	}
	table.Merge( component, mixin )
end

function Photon2.ComponentBuilder.SetupFrontCut( component )
	if ( not ( component.Segments or {} ).FrontCut ) then
		component.Segments = component.Segments or {}
		component.Segments.FrontCut = {
			Frames = {
				[0] = { }
			},
			Sequences = {
				CUT = { 0 }
			}
		}
		local frame = component.Segments.FrontCut.Frames[0]
		for id in pairs( component.Elements ) do
			frame[#frame+1] = { id, "OFF" }
		end
	end
	component.Inputs = component.Inputs or {}
	component.Inputs["Emergency.Cut"] = component.Inputs["Emergency.Cut"] or {}
	component.Inputs["Emergency.Cut"]["FRONT"] = component.Inputs["Emergency.Cut"]["FRONT"] or {}
	component.Inputs["Emergency.Cut"]["FRONT"]["FrontCut"] = "CUT"
end

-- Disables Emergency.Warning:MODE1 for the component and sets up forward cut.
function Photon2.ComponentBuilder.SetupFrontNoM1( component, params )
	component.Inputs = component.Inputs or {}
	component.Inputs["Emergency.Warning"] = component.Inputs["Emergency.Warning"] or {}
	component.Inputs["Emergency.Warning"]["MODE1"] = {}
	Photon2.ComponentBuilder.SetupFrontCut( component)
end

-- Compiles a component with changes, for a preview. It isn't registered, so the library entry and
-- spawned vehicles aren't affected.
---@param entryName string
---@param inputs? table Added to the component's Inputs, by channel.
---@param segments? table Added to its Segments, by name.
---@param options? table<string, any> Replaces its Options.
---@return PhotonLightingComponent
function Photon2.ComponentBuilder.CompilePreview( entryName, inputs, segments, options )
	-- Inherited here, so that the given options also replace the base's.
	local component = Photon2.Library.Components:GetInherited( entryName )
	component.Base = nil
	component.Inputs = component.Inputs or {}
	component.Segments = component.Segments or {}
	for channel, modes in pairs( inputs or {} ) do component.Inputs[channel] = modes end
	for name, segment in pairs( segments or {} ) do component.Segments[name] = segment end
	if ( options ) then component.Options = options end
	return PhotonLightingComponent.New( entryName, component )
end

Photon2.SegmentBuilder = {}

-- state: the state of every lit element. A number is a StateMap index, so the component's color
-- slots apply. Defaults to "A".
function Photon2.SegmentBuilder.SignalMaster( _1, _2, _3, _4, _5, _6, _7, _8, state )
	state = state or "A"
	local sequence = Photon2.SequenceBuilder.New
	return {
		Frames = {
			-- L
			[1] = { { _8, state } },
			[2] = { { _8, state }, { _7, state } },
			[3] = { { _8, state }, { _7, state }, { _6, state } },
			[4] = { { _8, state }, { _7, state }, { _6, state }, { _5, state } },
			[5] = { { _8, state }, { _7, state }, { _6, state }, { _5, state }, { _4, state } },
			[6] = { { _8, state }, { _7, state }, { _6, state }, { _5, state }, { _4, state }, { _3, state } },
			[7] = { { _8, state }, { _7, state }, { _6, state }, { _5, state }, { _4, state }, { _3, state }, { _2, state } },
			[8] = { { _8, state }, { _7, state }, { _6, state }, { _5, state }, { _4, state }, { _3, state }, { _2, state }, { _1, state } },
			-- R
			[9] = { { _1, state } },
			[10] = { { _1, state }, { _2, state } },
			[11] = { { _1, state }, { _2, state }, { _3, state } },
			[12] = { { _1, state }, { _2, state }, { _3, state }, { _4, state } },
			[13] = { { _1, state }, { _2, state }, { _3, state }, { _4, state }, { _5, state } },
			[14] = { { _1, state }, { _2, state }, { _3, state }, { _4, state }, { _5, state }, { _6, state } },
			[15] = { { _1, state }, { _2, state }, { _3, state }, { _4, state }, { _5, state }, { _6, state }, { _7, state } },
			[16] = { { _1, state }, { _2, state }, { _3, state }, { _4, state }, { _5, state }, { _6, state }, { _7, state }, { _8, state } },
			-- CO
			[17] = { { _4, state }, { _5, state } },
			[18] = { { _3, state }, { _4, state }, { _5, state }, { _6, state } },
			[19] = { { _2, state }, { _3, state }, { _4, state }, { _5, state }, { _6, state }, { _7, state } },
			[20] = { { _1, state }, { _2, state }, { _3, state }, { _4, state }, { _5, state }, { _6, state }, { _7, state }, { _8, state } }
		},
		Sequences = {
			["LEFT"] = sequence():Add( 1, 2, 3, 4, 5, 6, 7, 8 ):Stretch( 4 ):Hold( 8 ):Add( 0 ):Hold( 4 ),
			["RIGHT"] = sequence():Add( 9, 10, 11, 12, 13, 14, 15, 16 ):Stretch( 4 ):Hold( 8 ):Add( 0 ):Hold( 4 ),
			["CENOUT"] = sequence():Add( 17, 18, 19, 20 ):Stretch( 8 ):Hold( 8 ):Add( 0 ):Hold( 4 )
		}
	}
end