--[[
	Shader bloom tone mapping window

	Every bloom setting in one place, with undo and redo, a log of the changes, and copying,
	pasting and saving of a whole setup.

	Every control is a convar, so the window follows changes made from the console or the
	Photon menu. The ones that hold several numbers are test convars, which aren't saved (see
	cl_render_bloom_shader.lua).

	While the window is open, every change to a setting in SETTINGS is recorded, wherever it
	was made. Changes become one step once they stop for COMMIT_DELAY seconds, and a step has
	the value of every setting. The history is kept for the session.

	Configurations are entries of the BloomConfigurations library type (sh_library.lua), saved
	in data/photon_v2/library/bloom_configurations/.

	Opened with ph2_bloom_tonemap, or Photon 2 > Render Options > Shader Bloom Tone Mapping.
--]]

local class = "Photon2UIBloomToneMap"
local pasteClass = "Photon2UIBloomToneMapPaste"
local base = "Photon2UIWindow"

-- Seconds without a change, with the left mouse button up, before changes become a step.
local COMMIT_DELAY = 0.4
-- Seconds after a step is applied in which changes are still part of it, as a slider writes back a
-- value that it had to limit or round.
local SETTLE_TIME = 0.25
-- Steps kept. Past this the oldest are dropped.
local MAX_HISTORY = 200
-- Seconds between status line updates.
local STATUS_INTERVAL = 0.25

local HISTORY_HEIGHT_DEFAULT = 150
local HISTORY_HEIGHT_MIN = 60
-- The settings keep this height when the log is made taller.
local SETTINGS_HEIGHT_MIN = 200

-- ph2_lens_tint_scale as cl_render_bloom_refract.lua reads it: missing numbers repeat the first.
local function readTintScale( setting )
	local convar = GetConVar( setting.Name )
	if ( not convar ) then return nil end
	local parts = {}
	for number in string.gmatch( convar:GetString(), "[%d%.]+" ) do
		parts[#parts + 1] = tonumber( number )
	end
	local red = parts[1] or 1
	return { red, parts[2] or red, parts[3] or red }
end

--[[
	Every setting the history records, Copy Settings copies and Paste Settings accepts, in the
	order they are copied. Bloom is the path that reads it: Copy copies the path in use.
	Label names it in the history and the paste preview. FormLabel, if set, is the shorter
	label beside its control.

	Kind (Number if not set):
	  Number   One number. Min, Max and Decimals are its slider's. A pasted value is limited
	           to them, as the slider would do.
	  Bool     0 or 1.
	  Numbers  Count numbers in one string (CountMin to Count, if CountMin is set), one slider
	           each, labelled by Labels. Min, Max and Decimals are the sliders'. A pasted value
	           is kept as it is, as the sliders keep values past their range.
	Read, for Numbers, returns the numbers in use. Without it they come from
	cl_render_bloom_shader.lua, which reads them the way the shaders get them.
--]]
local SETTINGS = {
	-- Shader bloom (cl_render_bloom_shader.lua)
	{ Name = "ph2_bloom_shader_intensity", Label = "Intensity", Bloom = "Shader", Min = 0, Max = 32, Decimals = 2 },
	{ Name = "ph2_bloom_shader_source", Label = "Source Intensity", Bloom = "Shader", Min = 0, Max = 8, Decimals = 2 },
	{ Name = "ph2_bloom_shader_shoulder", Label = "Soft Clip", Bloom = "Shader", Min = 0, Max = 1, Decimals = 2 },
	{ Name = "ph2_bloom_shader_spread", Label = "Spread", Bloom = "Shader", Min = 0, Max = 2, Decimals = 2 },
	{ Name = "ph2_bloom_shader_radius", Label = "Radius", Bloom = "Shader", Min = 0, Max = 4, Decimals = 2 },
	-- Max is set when the window is built.
	{ Name = "ph2_bloom_shader_levels", Label = "Levels", Bloom = "Shader", Min = 1, Max = 8, Decimals = 0 },
	{ Name = "ph2_bloom_shader_float", Label = "Float Targets", Bloom = "Shader", Kind = "Bool" },
	{ Name = "ph2_bloom_shader_spill", Label = "Color Bleed", Bloom = "Shader", Min = 0, Max = 4, Decimals = 2 },
	{ Name = "ph2_bloom_shader_spill_r", Label = "Bleed from Red", Bloom = "Shader", Kind = "Numbers", Count = 2, Labels = { "Red to Green", "Red to Blue" }, Min = 0, Max = 1, Decimals = 3 },
	{ Name = "ph2_bloom_shader_spill_g", Label = "Bleed from Green", Bloom = "Shader", Kind = "Numbers", Count = 2, Labels = { "Green to Red", "Green to Blue" }, Min = 0, Max = 1, Decimals = 3 },
	{ Name = "ph2_bloom_shader_spill_b", Label = "Bleed from Blue", Bloom = "Shader", Kind = "Numbers", Count = 2, Labels = { "Blue to Red", "Blue to Green" }, Min = 0, Max = 1, Decimals = 3 },
	{ Name = "ph2_bloom_shader_burn", Label = "Highlight Burn", Bloom = "Shader", Min = 0, Max = 16, Decimals = 2 },
	{ Name = "ph2_bloom_shader_burn_threshold", Label = "Burn Threshold", FormLabel = "Threshold", Bloom = "Shader", Min = 0, Max = 1, Decimals = 2 },
	-- How much each color lifts the others. All at 1 burns to white.
	{ Name = "ph2_bloom_shader_burn_r", Label = "Burn from Red", Bloom = "Shader", Kind = "Numbers", Count = 2, Labels = { "Red to Green", "Red to Blue" }, Min = 0, Max = 1, Decimals = 2 },
	{ Name = "ph2_bloom_shader_burn_g", Label = "Burn from Green", Bloom = "Shader", Kind = "Numbers", Count = 2, Labels = { "Green to Red", "Green to Blue" }, Min = 0, Max = 1, Decimals = 2 },
	{ Name = "ph2_bloom_shader_burn_b", Label = "Burn from Blue", Bloom = "Shader", Kind = "Numbers", Count = 2, Labels = { "Blue to Red", "Blue to Green" }, Min = 0, Max = 1, Decimals = 2 },
	{ Name = "ph2_bloom_shader_fringe", Label = "Fringe", Bloom = "Shader", Min = 0, Max = 2, Decimals = 2 },
	{ Name = "ph2_bloom_shader_fringe_tint", Label = "Fringe Tint", Bloom = "Shader", Kind = "Numbers", Count = 3, Labels = { "Red Tint", "Green Tint", "Blue Tint" }, Min = 0, Max = 2, Decimals = 2 },
	-- Lens refraction (cl_render_bloom_refract.lua)
	{ Name = "ph2_bloom_shader_refract", Label = "Lens Refraction", Bloom = "Shader", Kind = "Bool" },
	{ Name = "ph2_lens_tint_scale", Label = "Lens Tint Scale", Bloom = "Shader", Kind = "Numbers", Count = 3, CountMin = 1, Labels = { "Red Tint Scale", "Green Tint Scale", "Blue Tint Scale" }, Min = 0, Max = 8, Decimals = 2, Read = readTintScale },

	-- Legacy bloom (cl_render_bloom.lua)
	{ Name = "ph2_bloom_add_src_passes", Label = "Legacy Source Intensity", FormLabel = "Source Intensity", Bloom = "Legacy", Min = 0, Max = 32, Decimals = 0 },
	{ Name = "ph2_bloom_add_inner_passes", Label = "Legacy Inner Intensity", FormLabel = "Inner Intensity", Bloom = "Legacy", Min = 0, Max = 32, Decimals = 0 },
	{ Name = "ph2_bloom_add_outer_passes", Label = "Legacy Outer Intensity", FormLabel = "Outer Intensity", Bloom = "Legacy", Min = 0, Max = 32, Decimals = 0 },
	{ Name = "ph2_bloom_outer_blur_passes", Label = "Legacy Outer Blur Passes", FormLabel = "Outer Blur Passes", Bloom = "Legacy", Min = 0, Max = 16, Decimals = 0 },
	{ Name = "ph2_bloom_outer_blur_x", Label = "Legacy Outer Blur Width", FormLabel = "Outer Blur Width", Bloom = "Legacy", Min = 0, Max = 16, Decimals = 2 },
	{ Name = "ph2_bloom_outer_blur_y", Label = "Legacy Outer Blur Height", FormLabel = "Outer Blur Height", Bloom = "Legacy", Min = 0, Max = 16, Decimals = 2 },
	{ Name = "ph2_bloom_inner_blur_passes", Label = "Legacy Inner Blur Passes", FormLabel = "Inner Blur Passes", Bloom = "Legacy", Min = 0, Max = 16, Decimals = 0 },
	{ Name = "ph2_bloom_inner_blur_x", Label = "Legacy Inner Blur Width", FormLabel = "Inner Blur Width", Bloom = "Legacy", Min = 0, Max = 16, Decimals = 2 },
	{ Name = "ph2_bloom_inner_blur_y", Label = "Legacy Inner Blur Height", FormLabel = "Inner Blur Height", Bloom = "Legacy", Min = 0, Max = 16, Decimals = 2 },
}

local SETTINGS_BY_NAME = {}
for _, setting in ipairs( SETTINGS ) do
	setting.Kind = setting.Kind or "Number"
	SETTINGS_BY_NAME[setting.Name] = setting
end

-- What each Default button resets.
local GLOW_SETTINGS = { "ph2_bloom_shader_intensity", "ph2_bloom_shader_source", "ph2_bloom_shader_shoulder", "ph2_bloom_shader_spread", "ph2_bloom_shader_radius", "ph2_bloom_shader_levels", "ph2_bloom_shader_float" }
local SPILL_WEIGHTS = { "ph2_bloom_shader_spill_r", "ph2_bloom_shader_spill_g", "ph2_bloom_shader_spill_b" }
local BURN_SHAPE = { "ph2_bloom_shader_burn_threshold", "ph2_bloom_shader_burn_r", "ph2_bloom_shader_burn_g", "ph2_bloom_shader_burn_b" }

---@param bloom "Shader" | "Legacy"
---@return string[]
local function settingsOfBloom( bloom )
	local names = {}
	for _, setting in ipairs( SETTINGS ) do
		if ( setting.Bloom == bloom ) then
			names[#names + 1] = setting.Name
		end
	end
	return names
end

local function isShaderBloom()
	local convar = GetConVar( "ph2_bloom_shader" )
	return ( convar ~= nil ) and convar:GetBool()
end

---@return "Shader" | "Legacy"
local function bloomInUse()
	return isShaderBloom() and "Shader" or "Legacy"
end

local function getMaxLevels()
	return ( Photon2.RenderBloomShader and Photon2.RenderBloomShader.MaxLevels ) or 8
end

---@return { [1]: string, [2]: string }[]
local function getViewOptions( maxLevels )
	local options = {
		{ "Normal", "0" },
		{ "Light Only (on black)", "4" },
		{ "Bloom Before Tone Mapping", "2" },
		{ "Capture (emitters on black)", "1" },
		{ "Mesh Source (sharp mesh lights)", "3" },
	}
	for level = 1, maxLevels do
		options[#options + 1] = { "Down Level " .. level, tostring( 10 + level ) }
	end
	for level = 1, maxLevels do
		options[#options + 1] = { "Up Level " .. level, tostring( 20 + level ) }
	end
	return options
end

--
-- Values. Convars hold strings: a float convar a slider has set reads back as "6.250000".
--

local function isFinite( number )
	return ( number == number ) and ( number ~= math.huge ) and ( number ~= -math.huge )
end

-- Returns the numbers in a value, or nil if any part of it isn't a number.
---@param text string
---@return number[]?
local function parseNumbers( text )
	local numbers = {}
	for token in string.gmatch( text, "[^%s,]+" ) do
		local number = tonumber( token )
		if ( ( not number ) or ( not isFinite( number ) ) ) then return nil end
		numbers[#numbers + 1] = number
	end
	return numbers
end

local function formatNumber( number )
	local text = string.format( "%g", number )
	if ( text == "-0" ) then return "0" end
	return text
end

local function joinNumbers( numbers )
	local parts = {}
	for index, number in ipairs( numbers ) do
		parts[index] = formatNumber( number )
	end
	return table.concat( parts, " " )
end

-- Formats a value to show or copy.
---@param text string
local function tidyValue( text )
	local numbers = parseNumbers( text )
	if ( ( not numbers ) or ( #numbers == 0 ) ) then return string.Trim( text ) end
	return joinNumbers( numbers )
end

-- Whether two values are the same setting, such as "6" and "6.000000".
---@param a string
---@param b string
local function sameValue( a, b )
	if ( a == b ) then return true end
	local x, y = parseNumbers( a ), parseNumbers( b )
	if ( ( not x ) or ( not y ) or ( #x ~= #y ) ) then
		return string.Trim( a ) == string.Trim( b )
	end
	for index = 1, #x do
		if ( math.abs( x[index] - y[index] ) > 1e-6 ) then return false end
	end
	return true
end

local function displayValue( setting, value )
	if ( setting.Kind == "Bool" ) then
		return ( ( tonumber( value ) or 0 ) ~= 0 ) and "On" or "Off"
	end
	return tidyValue( value )
end

local function describeChange( setting, old, new )
	return string.format( "%s: %s to %s", setting.Label, displayValue( setting, old ), displayValue( setting, new ) )
end

-- Returns every setting's current value, by name.
---@return table<string, string>
local function readValues()
	local values = {}
	for _, setting in ipairs( SETTINGS ) do
		local convar = GetConVar( setting.Name )
		if ( convar ) then
			values[setting.Name] = convar:GetString()
		end
	end
	return values
end

-- Sets the settings in the table. Others aren't changed.
---@param values table<string, string>
local function applyValues( values )
	for _, setting in ipairs( SETTINGS ) do
		local value = values[setting.Name]
		local convar = GetConVar( setting.Name )
		if ( value and convar and ( not sameValue( convar:GetString(), value ) ) ) then
			convar:SetString( value )
		end
	end
end

---@param names string[]
local function resetToDefaults( names )
	for _, name in ipairs( names ) do
		local convar = GetConVar( name )
		if ( convar ) then
			convar:SetString( convar:GetDefault() )
		end
	end
end

-- Returns the settings of the bloom in use as console commands, one per line.
---@param values table<string, string>
local function settingsText( values )
	local bloom = bloomInUse()
	local lines = {}
	for _, setting in ipairs( SETTINGS ) do
		local value = values[setting.Name]
		if ( value and ( setting.Bloom == bloom ) ) then
			lines[#lines + 1] = string.format( "%s \"%s\"", setting.Name, tidyValue( value ) )
		end
	end
	return table.concat( lines, "\n" )
end

-- The history, kept for the session. Photon2.UI doesn't exist yet when this file first loads.
---@return { Entries: { Label: string, Details: string, Time: number, Values: table<string, string> }[], Position: integer, Version: integer }
local function getHistory()
	local history = Photon2.UI.BloomToneMapHistory
	if ( not history ) then
		history = { Entries = {}, Position = 0 }
		Photon2.UI.BloomToneMapHistory = history
	end
	history.Version = history.Version or 0
	return history
end

--
-- Pasted text
--

-- Returns a pasted value as it would be applied and a note, or nil and the reason it isn't valid.
---@return string? value
---@return string? note
local function parsePastedValue( setting, text )
	local numbers = parseNumbers( text )
	if ( setting.Kind == "Bool" ) then
		if ( ( not numbers ) or ( #numbers ~= 1 ) ) then return nil, "needs 0 or 1" end
		return ( numbers[1] ~= 0 ) and "1" or "0"
	end

	if ( setting.Kind == "Numbers" ) then
		local countMin = setting.CountMin or setting.Count
		local valid = ( numbers ~= nil ) and ( #numbers >= countMin ) and ( #numbers <= setting.Count )
		if ( valid ) then
			for _, number in ipairs( numbers ) do
				if ( number < 0 ) then valid = false end
			end
		end
		if ( not valid ) then
			if ( countMin == setting.Count ) then
				return nil, string.format( "needs %d numbers of 0 or more", setting.Count )
			end
			return nil, string.format( "needs %d to %d numbers of 0 or more", countMin, setting.Count )
		end
		return joinNumbers( numbers )
	end

	if ( ( not numbers ) or ( #numbers ~= 1 ) ) then return nil, "needs a number" end
	local number = numbers[1]
	local limited = math.Clamp( math.Round( number, setting.Decimals ), setting.Min, setting.Max )
	local note
	if ( ( number < setting.Min ) or ( number > setting.Max ) ) then
		note = "limited from " .. formatNumber( number )
	end
	return formatNumber( limited ), note
end

-- Reads console commands: a name and a value per line (or separated by ";"), with or without quotes.
-- Only the settings in SETTINGS are used.
---@param text string
local function parsePastedText( text )
	local result = {
		-- Every valid setting, by name
		Values = {},
		-- One row per setting, for the preview
		Rows = {},
		Changes = 0,
		Unchanged = 0,
		Skipped = 0,
		-- Lines without a Photon setting
		Ignored = 0,
	}
	local rowsByName = {}

	text = string.gsub( text, "\r", "" )
	for line in string.gmatch( text .. "\n", "([^\n]*)\n" ) do
		for statement in string.gmatch( line .. ";", "([^;]*);" ) do
			-- Removes comments, and the "] " that the console shows before a command.
			statement = string.gsub( statement, "//.*$", "" )
			statement = string.gsub( statement, "^[%s%]>]+", "" )
			statement = string.Trim( statement )
			if ( statement ~= "" ) then
				local name, rest = string.match( statement, "^([%w_]+)%s*(.-)$" )
				name = name and string.lower( name )
				if ( name and ( string.sub( name, 1, 4 ) == "ph2_" ) ) then
					local row = rowsByName[name]
					if ( not row ) then
						local setting = SETTINGS_BY_NAME[name]
						row = { Name = name, Label = setting and setting.Label or name }
						rowsByName[name] = row
						result.Rows[#result.Rows + 1] = row
					end
					local setting = SETTINGS_BY_NAME[name]
					if ( setting ) then
						local quoted = string.match( rest, "^\"([^\"]*)\"" )
						row.Value, row.Note = parsePastedValue( setting, quoted or rest )
						result.Values[name] = row.Value
					end
				else
					result.Ignored = result.Ignored + 1
				end
			end
		end
	end

	for _, row in ipairs( result.Rows ) do
		local setting = SETTINGS_BY_NAME[row.Name]
		local convar = GetConVar( row.Name )
		if ( not setting ) then
			row.Text = "skipped: not a setting Copy Settings copies"
			result.Skipped = result.Skipped + 1
		elseif ( not row.Value ) then
			row.Text = "skipped: " .. tostring( row.Note )
			result.Skipped = result.Skipped + 1
		elseif ( not convar ) then
			row.Text = "skipped: the setting does not exist"
			result.Values[row.Name] = nil
			result.Skipped = result.Skipped + 1
		elseif ( sameValue( convar:GetString(), row.Value ) ) then
			row.Text = "already " .. displayValue( setting, row.Value )
			result.Unchanged = result.Unchanged + 1
		else
			row.Text = displayValue( setting, convar:GetString() ) .. " to " .. displayValue( setting, row.Value )
			if ( row.Note ) then
				row.Text = row.Text .. " (" .. row.Note .. ")"
			end
			row.Change = true
			result.Changes = result.Changes + 1
		end
	end

	return result
end

local function pasteSummary( result )
	if ( #result.Rows == 0 ) then
		if ( result.Ignored > 0 ) then return "No Photon settings found in the text." end
		return "Nothing pasted yet."
	end
	local parts = { string.format( "%d to change", result.Changes ) }
	if ( result.Unchanged > 0 ) then
		parts[#parts + 1] = string.format( "%d already set", result.Unchanged )
	end
	if ( result.Skipped > 0 ) then
		parts[#parts + 1] = string.format( "%d skipped", result.Skipped )
	end
	local text = table.concat( parts, ", " ) .. "."
	if ( result.Ignored > 0 ) then
		text = text .. string.format( " %d %s without a setting ignored.", result.Ignored, ( result.Ignored == 1 ) and "line" or "lines" )
	end
	return text
end

--
-- Saved configurations
--

-- Loaded here if it was added by an auto-refresh.
---@return PhotonLibraryType?
local function getConfigurations()
	local library = Photon2.Library.BloomConfigurations
	if ( library and ( not library.Loaded ) ) then
		library:LoadLibrary()
	end
	return library
end

-- The configuration that was last loaded or saved this session.
---@return string?
local function getConfigurationName()
	return Photon2.UI.BloomToneMapConfiguration
end

---@param name? string
local function setConfigurationName( name )
	Photon2.UI.BloomToneMapConfiguration = name
end

local function formatTime( time )
	return os.date( "%Y-%m-%d %H:%M", time )
end

-- Returns the settings of the bloom in use, as a configuration to save.
---@param name string
---@return PhotonLibraryBloomConfiguration
local function newConfiguration( name )
	local bloom = bloomInUse()
	local values = {}
	for _, setting in ipairs( SETTINGS ) do
		local convar = GetConVar( setting.Name )
		if ( convar and ( setting.Bloom == bloom ) ) then
			values[setting.Name] = tidyValue( convar:GetString() )
		end
	end
	return { Name = name, Bloom = bloom, Values = values }
end

---@param entry PhotonLibraryBloomConfiguration
---@return "Shader" | "Legacy" | nil
local function configurationBloom( entry )
	if ( ( entry.Bloom == "Shader" ) or ( entry.Bloom == "Legacy" ) ) then return entry.Bloom end
	return nil
end

-- Returns the settings of a configuration, in the order of SETTINGS. Values are checked like pasted
-- ones: one that isn't valid is nil, with the reason in Note.
---@param entry PhotonLibraryBloomConfiguration
---@return { Setting: table, Value: string?, Note: string? }[]
local function configurationRows( entry )
	local rows = {}
	local values = istable( entry.Values ) and entry.Values or {}
	for _, setting in ipairs( SETTINGS ) do
		local saved = values[setting.Name]
		if ( saved ~= nil ) then
			local value, note = parsePastedValue( setting, tostring( saved ) )
			rows[#rows + 1] = { Setting = setting, Value = value, Note = note }
		end
	end
	return rows
end

-- Returns the values that loading a configuration sets, by name.
---@param entry PhotonLibraryBloomConfiguration
---@return table<string, string>
local function configurationValues( entry )
	local values = {}
	for _, row in ipairs( configurationRows( entry ) ) do
		if ( row.Value ) then
			values[row.Setting.Name] = row.Value
		end
	end
	return values
end

-- Whether loading a configuration would change anything: a value, or the bloom in use.
---@param entry PhotonLibraryBloomConfiguration
local function differsFromConfiguration( entry )
	local bloom = configurationBloom( entry )
	if ( bloom and ( bloom ~= bloomInUse() ) ) then return true end
	for name, value in pairs( configurationValues( entry ) ) do
		local convar = GetConVar( name )
		if ( convar and ( not sameValue( convar:GetString(), value ) ) ) then return true end
	end
	return false
end

--
-- Keyboard shortcuts
--

local function isControlDown()
	return input.IsKeyDown( KEY_LCONTROL ) or input.IsKeyDown( KEY_RCONTROL )
end

local function isShiftDown()
	return input.IsKeyDown( KEY_LSHIFT ) or input.IsKeyDown( KEY_RSHIFT )
end

--
-- Window
--

local function getStatusText()
	if ( not isShaderBloom() ) then
		return "The Legacy bloom is in use, so its settings are shown. Choose Experimental to tune the shader bloom."
	end
	local shader = Photon2.RenderBloomShader
	if ( shader and ( shader.Ready == false ) ) then
		return "Shader bloom could not load, so the standard bloom is drawn: " .. tostring( shader.FailReason )
	end
	local view = GetConVar( "ph2_bloom_shader_debug" ):GetString()
	if ( ( tonumber( view ) or 0 ) ~= 0 ) then
		local label = view
		for _, option in ipairs( getViewOptions( getMaxLevels() ) ) do
			if ( option[2] == view ) then label = option[1] end
		end
		return "View: showing " .. label .. ", not the normal image."
	end
	local softClip = GetConVar( "ph2_bloom_shader_shoulder" ):GetFloat()
	if ( ( GetConVar( "ph2_bloom_shader_spill" ):GetFloat() > 0 ) and ( softClip <= 0 ) ) then
		return "Color Bleed has no effect while Soft Clip is 0."
	end
	if ( ( GetConVar( "ph2_bloom_shader_burn" ):GetFloat() > 0 ) and ( softClip <= 0 ) ) then
		return "Highlight Burn has no effect while Soft Clip is 0."
	end
	return "Shader bloom is on."
end

---@class Photon2UIBloomToneMap : Photon2UIWindow
---@field Form Photon2UIFormPanel
local PANEL = {}
PANEL.AllowAutoRefresh = true

PANEL.TitleMain = "Shader Bloom Tone Mapping"
PANEL.TitleSuffix = " - Photon 2"

function PANEL:Init()
	self.BaseClass.Init( self )
	self:SetTitleMain( self.TitleMain )
	self:SetSize( 400, math.min( 860, ScrH() - 80 ) )
	self:SetMinWidth( 320 )
	self:SetMinHeight( 360 )
	self:SetCookieName( "Photon2.UI:BloomToneMap" )
	if ( self:GetCookie( "window.x", "" ) ~= "" ) then
		self:RestoreSavedPosition()
	else
		-- On the right side of the screen, so the lights stay in view.
		self:SetPos( math.max( ScrW() - self:GetWide() - 32, 0 ), math.max( ( ScrH() - self:GetTall() ) / 2, 0 ) )
	end
	self:Setup()
end

function PANEL:OnClose()
	-- Keeps a change that is still waiting to become a step.
	self:CommitChanges()
	if ( IsValid( self.PasteDialog ) ) then
		self.PasteDialog:Close()
	end
	if ( IsValid( self.ConfigurationBrowser ) ) then
		self.ConfigurationBrowser:Close()
	end
	if ( ( self.WindowState == "NORMAL" ) and ( not self.IsMinimized ) ) then
		self:SavePosition()
	end
end

function PANEL:Setup()
	local this = self

	-- In the order they dock.
	self:BuildMenuBar()
	self:BuildToolbar()

	local status = vgui.Create( "DPanel", self )
	status:Dock( TOP )
	status:SetTall( 40 )
	status:DockPadding( 8, 4, 8, 4 )
	status:SetPaintBackground( false )

	local statusLabel = vgui.Create( "DLabel", status )
	statusLabel:Dock( FILL )
	statusLabel:SetWrap( true )
	statusLabel:SetContentAlignment( 4 )
	statusLabel:SetText( getStatusText() )

	local nextStatus = 0
	function status:Think()
		local now = RealTime()
		if ( now < nextStatus ) then return end
		nextStatus = now + STATUS_INTERVAL
		local text = getStatusText()
		if ( text ~= statusLabel:GetText() ) then
			statusLabel:SetText( text )
		end
		this:RefreshConfiguration()
	end

	self:BuildHistoryPanel()
	self:BuildForm()

	-- A change to any setting schedules a step, wherever it was made.
	for _, setting in ipairs( SETTINGS ) do
		if ( GetConVar( setting.Name ) ) then
			self.Form:WatchCVar( setting.Name, function()
				if ( IsValid( this ) ) then this:QueueCommit() end
			end )
		end
	end

	self:SetHistoryVisible( self:GetCookie( "history.visible", "1" ) ~= "0" )
	self:StartHistory()
	self:RefreshConfiguration()
end

function PANEL:BuildMenuBar()
	local this = self
	local menubar = self:GetOrBuildMenuBar()

	local fileMenu = menubar:AddMenu( "File" )
	fileMenu:AddOption( "Load Configuration...", function() this:OpenLoadBrowser() end, "folder-open" )
	fileMenu:AddSpacer()
	-- The text is set by RefreshConfiguration.
	self.SaveOption = fileMenu:AddOption( "Save Configuration", function() this:SaveConfiguration() end, "content-save" )
	fileMenu:AddOption( "Save Configuration As...", function() this:OpenSaveBrowser() end, "content-save-edit" )

	local editMenu = menubar:AddMenu( "Edit" )
	self.UndoOption = editMenu:AddOption( "Undo", function() this:Undo() end, "undo", "Ctrl+Z" )
	self.RedoOption = editMenu:AddOption( "Redo", function() this:Redo() end, "redo", "Ctrl+Y" )
	editMenu:AddSpacer()
	editMenu:AddOption( "Copy Settings", function() this:CopySettings() end, "content-copy" )
	editMenu:AddOption( "Paste Settings...", function() this:OpenPasteDialog() end, "content-paste" )
	editMenu:AddSpacer()
	editMenu:AddOption( "Reset All to Default", function() this:ResetAll() end, "restore" )
	editMenu:AddOption( "Clear History", function() this:ClearHistory() end, "delete-sweep" )

	local viewMenu = menubar:AddMenu( "View" )
	self.HistoryOption = viewMenu:AddOption( "Hide History", function()
		this:SetHistoryVisible( not this.HistoryVisible )
	end, "history" )
end

function PANEL:BuildToolbar()
	local this = self
	local toolbar = vgui.Create( "DPanel", self )
	toolbar:Dock( TOP )
	toolbar:SetTall( 30 )
	toolbar:DockPadding( 4, 4, 4, 2 )
	toolbar:SetPaintBackground( false )

	local function addButton( text, icon, dock, onClick )
		local button = vgui.Create( "EXDButton", toolbar )
		button:Dock( dock )
		button:SetWide( 72 )
		if ( dock == LEFT ) then
			button:DockMargin( 0, 0, 4, 0 )
		else
			button:DockMargin( 4, 0, 0, 0 )
		end
		button:SetIcon( icon )
		button:SetContentAlignment( 4 )
		button:SetTextInset( 26, 0 )
		button:SetText( text )
		button.DoClick = onClick
		return button
	end

	self.UndoButton = addButton( "Undo", "undo", LEFT, function() this:Undo() end )
	self.RedoButton = addButton( "Redo", "redo", LEFT, function() this:Redo() end )
	-- Docked right, so the first is rightmost.
	addButton( "Paste", "content-paste", RIGHT, function() this:OpenPasteDialog() end ):SetTooltip( "Paste settings copied earlier, as one step" )
	self.CopyButton = addButton( "Copy", "content-copy", RIGHT, function() this:CopySettings() end )
	self.CopyButton:SetTooltip( "Copy the settings of the bloom in use, as console commands" )

	-- The window's own Think drags and sizes it, so the history runs from here.
	function toolbar:Think()
		this:HistoryThink()
	end
end

function PANEL:BuildHistoryPanel()
	local this = self

	local historyPanel = vgui.Create( "DPanel", self )
	historyPanel:Dock( BOTTOM )
	historyPanel:SetTall( math.max( self:GetCookieNumber( "history.height", HISTORY_HEIGHT_DEFAULT ), HISTORY_HEIGHT_MIN ) )
	historyPanel:DockPadding( 4, 0, 4, 4 )
	historyPanel:SetPaintBackground( false )
	self.HistoryPanel = historyPanel

	local header = vgui.Create( "DPanel", historyPanel )
	header:Dock( TOP )
	header:SetTall( 20 )
	header:DockPadding( 4, 0, 4, 0 )
	header:SetPaintBackground( false )

	local title = vgui.Create( "DLabel", header )
	title:Dock( LEFT )
	title:SetText( "History" )
	title:SizeToContentsX( 8 )

	local position = vgui.Create( "DLabel", header )
	position:Dock( FILL )
	position:SetContentAlignment( 6 )
	position:SetText( "" )
	self.HistoryPositionLabel = position

	local list = vgui.Create( "EXDListView", historyPanel ) --[[@as EXDListView]]
	list:SetSortable( false )
	list:SetMultiSelect( false )
	list:Dock( FILL )
	local timeColumn = list:AddColumn( "Time" )
	timeColumn:SetMinWidth( 60 )
	timeColumn:SetMaxWidth( 60 )
	list:AddColumn( "Change" )
	self.HistoryList = list

	-- Drag handle between the settings and the log.
	local splitter = vgui.Create( "DPanel", self )
	splitter:Dock( BOTTOM )
	splitter:SetTall( 6 )
	splitter:SetCursor( "sizens" )
	self.HistorySplitter = splitter

	function splitter:Paint( w, h )
		surface.SetDrawColor( 0, 0, 0, 96 )
		surface.DrawRect( math.floor( w / 2 ) - 16, math.floor( h / 2 ) - 1, 32, 2 )
	end

	function splitter:OnMousePressed( code )
		if ( code ~= MOUSE_LEFT ) then return end
		self.DragStart = { gui.MouseY(), historyPanel:GetTall() }
		self:MouseCapture( true )
	end

	function splitter:OnMouseReleased()
		if ( not self.DragStart ) then return end
		self.DragStart = nil
		self:MouseCapture( false )
		this:SetCookie( "history.height", historyPanel:GetTall() )
	end

	function splitter:Think()
		if ( not self.DragStart ) then return end
		if ( not input.IsMouseDown( MOUSE_LEFT ) ) then
			self:OnMouseReleased()
			return
		end
		local maxHeight = math.max( this:GetTall() - SETTINGS_HEIGHT_MIN, HISTORY_HEIGHT_MIN )
		local height = math.Clamp( self.DragStart[2] + self.DragStart[1] - gui.MouseY(), HISTORY_HEIGHT_MIN, maxHeight )
		if ( height ~= historyPanel:GetTall() ) then
			historyPanel:SetTall( height )
			this:InvalidateLayout()
		end
	end
end

function PANEL:BuildForm()
	local this = self

	-- Created last, to fill what is left.
	local form = vgui.Create( "Photon2UIFormPanel", self ) --[[@as Photon2UIFormPanel]]
	form:Dock( FILL )
	form.LabelWidth = 110
	-- A dragged slider changes its convar on every step, which would fill the log.
	function form:OnPropertyChanged( name, value ) end
	self.Form = form

	local maxLevels = getMaxLevels()
	SETTINGS_BY_NAME["ph2_bloom_shader_levels"].Max = maxLevels

	form:CreateComboBoxProperty( { "ph2_bloom_shader", "String" }, "Bloom Shader", "Legacy", {
		{ "Legacy", "0" },
		{ "Experimental", "1" },
	} )

	-- Only the settings of the bloom in use are shown.
	local shaderSection = form:BeginSection()
	form:CreateComboBoxProperty( { "ph2_bloom_shader_debug", "String" }, "View", "Normal", getViewOptions( maxLevels ) )

	form:AddDivider()
	form:AddParagraph( "Glow: Intensity sets the strength of the glow, and Source Intensity the brightness of the mesh lights themselves. Soft Clip keeps bright light from washing out. Spread balances a tight glow (lower) against a wide halo (higher). Radius widens each blur step, and Levels sets how far the glow can reach.\n\nFloat Targets keeps the blur in 16-bit float targets; off uses 8-bit ones. Changing Levels or Float Targets rebuilds the bloom." )
	self:AddSlider( "ph2_bloom_shader_intensity" )
	self:AddSlider( "ph2_bloom_shader_source" )
	self:AddSlider( "ph2_bloom_shader_shoulder" )
	self:AddSlider( "ph2_bloom_shader_spread" )
	self:AddSlider( "ph2_bloom_shader_radius" )
	self:AddSlider( "ph2_bloom_shader_levels" )
	self:AddCheckBox( "ph2_bloom_shader_float", "Use 16-bit float blur targets" )
	form:AddButton( "Default Glow", function()
		this:ResetSettings( "Default Glow", GLOW_SETTINGS )
	end )

	form:AddDivider()
	form:AddParagraph( "Color Bleed: where a color channel overexposes, part of the excess moves into the other channels, so the center of a bright light shifts hue and the edge of its glow keeps its color. Each weight is the share of one channel's excess that goes to another." )
	self:AddSlider( "ph2_bloom_shader_spill" )
	for _, name in ipairs( SPILL_WEIGHTS ) do
		self:AddNumberGroup( SETTINGS_BY_NAME[name] )
	end
	form:AddButton( "Default Weights", function()
		this:ResetSettings( "Default Color Bleed Weights", SPILL_WEIGHTS )
	end )

	form:AddDivider()
	form:AddParagraph( "Highlight Burn: where the glow overexposes, the bright detail of a mesh light turns white, so it still shows through the glow. Threshold is how bright the light's own texture must be before it starts. Highlight Burn is how quickly it reaches white above that: low values fade in, high values jump.\n\nThe weights set the color a light burns to: each is how far one color lifts another. All at 1 burns every color to white. Red to Blue at 0 burns red to yellow." )
	self:AddSlider( "ph2_bloom_shader_burn" )
	self:AddSlider( "ph2_bloom_shader_burn_threshold" )
	for _, name in ipairs( BURN_SHAPE ) do
		local setting = SETTINGS_BY_NAME[name]
		if ( setting.Kind == "Numbers" ) then
			self:AddNumberGroup( setting )
		end
	end
	form:AddButton( "Default Threshold and Weights", function()
		this:ResetSettings( "Default Burn Threshold and Weights", BURN_SHAPE )
	end )

	form:AddDivider()
	form:AddParagraph( "Fringe: each color channel spreads by its own amount, so one reaches further than the others and tints the outer glow. Each tint is that channel's spread multiplier at Fringe 1." )
	self:AddSlider( "ph2_bloom_shader_fringe" )
	self:AddNumberGroup( SETTINGS_BY_NAME["ph2_bloom_shader_fringe_tint"] )
	form:AddButton( "Default Tint", function()
		this:ResetSettings( "Default Fringe Tint", { "ph2_bloom_shader_fringe_tint" } )
	end )

	form:AddDivider()
	form:AddParagraph( "Lens Refraction: lights behind a refractive lens that a component declares are drawn through it, so the lens bends and tints their glow. The tint scales multiply every lens's tint, for trying values before writing them into a component." )
	self:AddCheckBox( "ph2_bloom_shader_refract", "Draw lights through refractive lenses" )
	self:AddNumberGroup( SETTINGS_BY_NAME["ph2_lens_tint_scale"] )
	form:AddButton( "Default Tint Scale", function()
		this:ResetSettings( "Default Lens Tint Scale", { "ph2_lens_tint_scale" } )
	end )

	form:AddDivider()
	form:AddParagraph( "Diagnostics: test switches for checking the lens pass. Like View and Bloom Shader, they are not part of the look, so the history, Copy and Paste leave them out. Print Lens State writes the state of the lens pass to the console and the log." )
	if ( GetConVar( "ph2_lens_test" ) ) then
		form:CreateComboBoxProperty( { "ph2_lens_test", "String" }, "Lens Test", "Off", {
			{ "Off", "0" },
			{ "Lens Surfaces (magenta)", "1" },
			{ "Lens Surfaces (Refract material)", "2" },
		} )
	end
	if ( GetConVar( "ph2_lens_transform" ) ) then
		form:CreateComboBoxProperty( { "ph2_lens_transform", "String" }, "Lens Transform", "Bone x Bind", {
			{ "Bone x Bind", "0" },
			{ "Bone x Inverse Bind", "1" },
			{ "Entity Only", "2" },
		} )
	end
	if ( GetConVar( "ph2_lens_format" ) ) then
		form:CreateComboBoxProperty( { "ph2_lens_format", "String" }, "Lens Format", "From Refract Material", {
			{ "From Refract Material", "0" },
			{ "Default", "1" },
		} )
	end
	if ( GetConVar( "ph2_lens_auto" ) ) then
		form:CreateCheckBoxProperty( { "ph2_lens_auto", "Bool" }, "Undeclared Lenses", false, { Descriptor = "Also redraw undeclared Refract materials" } )
	end
	form:AddButton( "Print Lens State", function()
		RunConsoleCommand( "ph2_lens_dump" )
	end )
	form:EndSection()

	local legacySection = form:BeginSection()
	form:AddDivider()
	form:AddParagraph( "Legacy bloom: each Intensity is how many times that layer is drawn, so higher values are brighter and cost more to draw. More blur passes make a smoother glow but cost more and lose apparent intensity. Width and height spread the glow at no extra cost." )
	for _, name in ipairs( settingsOfBloom( "Legacy" ) ) do
		self:AddSlider( name )
	end
	form:AddButton( "Default Legacy Bloom", function()
		this:ResetSettings( "Default Legacy Bloom", settingsOfBloom( "Legacy" ) )
	end )
	form:EndSection()

	-- Follows the convar, as it can also be changed from the menu bar or the console.
	local function showSections( value )
		local experimental = ( tonumber( value ) or 0 ) ~= 0
		form:SetSectionVisible( shaderSection, experimental )
		form:SetSectionVisible( legacySection, not experimental )
	end
	form:WatchCVar( "ph2_bloom_shader", showSections )
	showSections( GetConVar( "ph2_bloom_shader" ):GetString() )
end

-- Adds a slider for a Number setting, with its range from SETTINGS.
function PANEL:AddSlider( name )
	local setting = SETTINGS_BY_NAME[name]
	local convarType = ( setting.Decimals == 0 ) and "Int" or "Float"
	self.Form:CreateNumericSlider( { name, convarType }, setting.FormLabel or setting.Label, 0, setting.Min, setting.Max, setting.Decimals )
end

function PANEL:AddCheckBox( name, descriptor )
	local setting = SETTINGS_BY_NAME[name]
	self.Form:CreateCheckBoxProperty( { name, "Bool" }, setting.FormLabel or setting.Label, true, { Descriptor = descriptor } )
end

-- Returns the numbers in use. The table may be reused.
local function readSettingNumbers( setting )
	if ( setting.Read ) then return setting.Read( setting ) end
	local shader = Photon2.RenderBloomShader
	return shader and shader.ReadNumbersConVar and shader.ReadNumbersConVar( setting.Name )
end

-- Adds a slider for each number of a setting that holds several. Each writes the whole string.
function PANEL:AddNumberGroup( setting )
	local form = self.Form
	local properties = {}
	-- The numbers in use. A slider limits its own value, so these are kept to write the others
	-- unchanged.
	local values = {}
	local syncing = false

	local function sync()
		local read = readSettingNumbers( setting )
		if ( not read ) then return end
		syncing = true
		for index, property in ipairs( properties ) do
			values[index] = read[index]
			form:SetPropertyValue( property, read[index] )
		end
		syncing = false
	end

	local function write()
		local parts = {}
		for index = 1, #properties do
			-- Not read yet, so there is nothing to write the other numbers from.
			if ( not values[index] ) then return end
			parts[index] = string.format( "%g", values[index] )
		end
		local convar = GetConVar( setting.Name )
		if ( convar ) then
			convar:SetString( table.concat( parts, " " ) )
		end
	end

	for index, label in ipairs( setting.Labels ) do
		-- Not a convar name: the form only reports the change, write() sets the convar.
		local property = setting.Name .. ":" .. index
		properties[index] = property
		form:CreateNumericSlider( property, label, 0, setting.Min, setting.Max, setting.Decimals )
		form:AddCallback( property, form, function( value )
			value = tonumber( value )
			if ( syncing or ( not value ) ) then return end
			values[index] = value
			write()
		end )
	end

	form:WatchCVar( setting.Name, sync )
	sync()
end

--
-- History
--

-- Starts the history, or carries on with the one from earlier in the session.
function PANEL:StartHistory()
	local history = getHistory()
	if ( #history.Entries == 0 ) then
		history.Entries[1] = { Label = "Opened", Details = "The settings when the window was first opened.", Time = os.time(), Values = readValues() }
		history.Position = 1
		history.Version = history.Version + 1
	else
		self:CommitChanges( "Changed while closed" )
	end
	-- The sliders read their convars on the next frame.
	self:BeginSettle()
	self:RefreshHistory()
end

function PANEL:QueueCommit()
	if ( RealTime() < ( self.SettleUntil or 0 ) ) then
		self.SettleAt = self.SettleUntil
		return
	end
	self.CommitAt = RealTime() + COMMIT_DELAY
end

-- Makes changes within SETTLE_TIME part of the current step.
function PANEL:BeginSettle()
	self.SettleUntil = RealTime() + SETTLE_TIME
	self:SettleCurrentStep()
end

function PANEL:SettleCurrentStep()
	local history = getHistory()
	local entry = history.Entries[history.Position]
	if ( entry ) then
		entry.Values = readValues()
	end
end

function PANEL:HistoryThink()
	local now = RealTime()
	if ( self.SettleAt and ( now >= self.SettleAt ) ) then
		self.SettleAt = nil
		self:SettleCurrentStep()
	end
	if ( self.CommitAt and ( now >= self.CommitAt ) and ( not input.IsMouseDown( MOUSE_LEFT ) ) ) then
		self:CommitChanges()
	end

	local zDown, yDown = input.IsKeyDown( KEY_Z ), input.IsKeyDown( KEY_Y )
	local zPressed = zDown and ( not self.ZWasDown )
	local yPressed = yDown and ( not self.YWasDown )
	self.ZWasDown, self.YWasDown = zDown, yDown
	if ( ( zPressed or yPressed ) and isControlDown() and self:ShortcutsActive() ) then
		if ( yPressed or isShiftDown() ) then
			self:Redo()
		else
			self:Undo()
		end
	end
end

-- Whether the shortcuts work: the cursor is over the window, and no text box has the keyboard.
function PANEL:ShortcutsActive()
	if ( ( not self:IsVisible() ) or self.IsMinimized ) then return false end
	if ( ( not vgui.CursorVisible() ) or gui.IsGameUIVisible() or gui.IsConsoleVisible() ) then return false end
	local focus = vgui.GetKeyboardFocus()
	if ( IsValid( focus ) and ( focus:GetClassName() == "TextEntry" ) ) then return false end
	local hovered = vgui.GetHoveredPanel()
	return IsValid( hovered ) and ( ( hovered == self ) or hovered:HasParent( self ) )
end

-- Adds a step for the settings that changed. Without a label, it is named by its changes.
---@param label? string
---@return boolean added
function PANEL:CommitChanges( label )
	self.CommitAt = nil
	local history = getHistory()
	local previous = history.Entries[history.Position]
	if ( not previous ) then return false end

	local current = readValues()
	local changed, details = {}, {}
	for _, setting in ipairs( SETTINGS ) do
		local old, new = previous.Values[setting.Name], current[setting.Name]
		-- A setting that the step doesn't have (added since) can't be undone.
		if ( old and new and ( not sameValue( old, new ) ) ) then
			changed[#changed + 1] = setting
			details[#details + 1] = describeChange( setting, old, new )
		end
	end
	if ( #changed == 0 ) then return false end

	local text
	if ( label ) then
		if ( #changed == 1 ) then
			text = string.format( "%s (%s)", label, details[1] )
		else
			text = string.format( "%s (%d settings)", label, #changed )
		end
	elseif ( #changed == 1 ) then
		text = details[1]
	elseif ( #changed <= 3 ) then
		local names = {}
		for index, setting in ipairs( changed ) do
			names[index] = setting.Label
		end
		text = table.concat( names, ", " )
	else
		text = string.format( "%d settings", #changed )
	end

	-- A new step drops the steps that were undone.
	for index = #history.Entries, history.Position + 1, -1 do
		history.Entries[index] = nil
	end
	history.Entries[#history.Entries + 1] = { Label = text, Details = table.concat( details, "\n" ), Time = os.time(), Values = current }
	while ( #history.Entries > MAX_HISTORY ) do
		table.remove( history.Entries, 1 )
	end
	history.Position = #history.Entries
	history.Version = history.Version + 1
	self:RefreshHistory()
	return true
end

-- Sets every setting to its value at a step.
function PANEL:GoTo( index )
	-- A change that is still waiting becomes a step first, so it can be redone.
	self:CommitChanges()
	local history = getHistory()
	local entry = history.Entries[index]
	if ( entry and ( index ~= history.Position ) ) then
		applyValues( entry.Values )
		history.Position = index
		self:BeginSettle()
	end
	self:RefreshHistory()
end

function PANEL:Undo()
	self:CommitChanges()
	local history = getHistory()
	if ( history.Position > 1 ) then
		self:GoTo( history.Position - 1 )
	end
end

function PANEL:Redo()
	-- A change that is still waiting drops the steps there were to redo.
	self:CommitChanges()
	local history = getHistory()
	if ( history.Position < #history.Entries ) then
		self:GoTo( history.Position + 1 )
	end
end

-- Runs something that changes settings, as one step with its own label.
---@param label string
---@param action fun()
function PANEL:RunAction( label, action )
	self:CommitChanges()
	action()
	if ( self:CommitChanges( label ) ) then
		self:BeginSettle()
	end
end

---@param label string
---@param names string[]
function PANEL:ResetSettings( label, names )
	self:RunAction( label, function()
		resetToDefaults( names )
	end )
end

function PANEL:ResetAll()
	local bloom = bloomInUse()
	self:ResetSettings( ( bloom == "Shader" ) and "Reset Shader Bloom" or "Reset Legacy Bloom", settingsOfBloom( bloom ) )
end

-- Starts again from the current settings.
function PANEL:ClearHistory()
	self:CommitChanges()
	local history = getHistory()
	history.Entries = { { Label = "History cleared", Details = "The settings when the history was cleared.", Time = os.time(), Values = readValues() } }
	history.Position = 1
	history.Version = history.Version + 1
	self:RefreshHistory()
end

function PANEL:SetHistoryVisible( visible )
	self.HistoryVisible = visible
	if ( IsValid( self.HistoryPanel ) ) then self.HistoryPanel:SetVisible( visible ) end
	if ( IsValid( self.HistorySplitter ) ) then self.HistorySplitter:SetVisible( visible ) end
	if ( IsValid( self.HistoryOption ) ) then
		self.HistoryOption:SetText( visible and "Hide History" or "Show History" )
	end
	self:SetCookie( "history.visible", visible and "1" or "0" )
	self:InvalidateLayout()
end

-- Rebuilds the log and updates the undo and redo controls.
function PANEL:RefreshHistory()
	local this = self
	local history = getHistory()
	local list = self.HistoryList

	if ( IsValid( list ) ) then
		-- Only rebuilt when the steps change, as undo and redo just move the current one.
		if ( list.HistoryVersion ~= history.Version ) then
			list.HistoryVersion = history.Version
			list:Clear()
			for index, entry in ipairs( history.Entries ) do
				local line = list:AddLine( os.date( "%H:%M:%S", entry.Time ), entry.Label )
				line.HistoryIndex = index
				line:SetTooltip( entry.Details or entry.Label )
				-- Left click goes to the step. Right click only opens its menu.
				function line:OnMousePressed( code )
					if ( code == MOUSE_RIGHT ) then
						this:OpenHistoryMenu( self.HistoryIndex )
					elseif ( code == MOUSE_LEFT ) then
						this:GoTo( self.HistoryIndex )
					end
				end
				-- No drag selection, as the selected line is always the current step.
				function line:OnCursorMoved() end
			end
		end
		for _, line in ipairs( list:GetLines() ) do
			-- Undone steps are greyed out.
			line.LineDisabled = ( line.HistoryIndex > history.Position )
			-- Also updates the line's text colors.
			line:SetSelected( line.HistoryIndex == history.Position )
		end
		self:ScrollHistoryTo( history.Position )
	end

	local canUndo = history.Position > 1
	local canRedo = history.Position < #history.Entries
	for _, control in ipairs( { self.UndoButton, self.UndoOption } ) do
		if ( IsValid( control ) ) then control:SetEnabled( canUndo ) end
	end
	for _, control in ipairs( { self.RedoButton, self.RedoOption } ) do
		if ( IsValid( control ) ) then control:SetEnabled( canRedo ) end
	end
	if ( IsValid( self.UndoButton ) ) then
		self.UndoButton:SetTooltip( canUndo and ( "Undo " .. history.Entries[history.Position].Label .. " (Ctrl+Z)" ) or "Nothing to undo" )
	end
	if ( IsValid( self.RedoButton ) ) then
		self.RedoButton:SetTooltip( canRedo and ( "Redo " .. history.Entries[history.Position + 1].Label .. " (Ctrl+Y)" ) or "Nothing to redo" )
	end
	if ( IsValid( self.HistoryPositionLabel ) ) then
		self.HistoryPositionLabel:SetText( string.format( "Step %d of %d", history.Position, #history.Entries ) )
	end
end

-- Scrolls to a step, once the list has its new size.
function PANEL:ScrollHistoryTo( index )
	local list = self.HistoryList
	timer.Simple( 0, function()
		if ( ( not IsValid( list ) ) or ( not IsValid( list.VBar ) ) ) then return end
		list:InvalidateLayout( true )
		local rowHeight = list:GetDataHeight()
		local visible = list:GetTall() - list:GetHeaderHeight()
		local top = ( index - 1 ) * rowHeight
		local scroll = list.VBar:GetScroll()
		if ( top < scroll ) then
			list.VBar:SetScroll( top )
		elseif ( top + rowHeight > scroll + visible ) then
			list.VBar:SetScroll( top + rowHeight - visible )
		end
	end )
end

function PANEL:OpenHistoryMenu( index )
	local this = self
	local entry = getHistory().Entries[index]
	if ( not entry ) then return end
	local menu = EXDermaMenu()
	menu:AddOption( "Go to This Step", function() this:GoTo( index ) end, "history" )
	menu:AddOption( "Copy Settings at This Step", function() this:CopySettings( entry.Values ) end, "content-copy" )
	menu:AddSpacer()
	menu:AddOption( "Clear History", function() this:ClearHistory() end, "delete-sweep" )
	menu:Open()
	menu:SetSkin( self:GetSkin().ID )
end

--
-- Copy and paste
--

-- Copies the settings, now or at a step, as console commands. Also prints them to the console.
---@param values? table<string, string>
function PANEL:CopySettings( values )
	local text = settingsText( values or readValues() )
	SetClipboardText( text )
	MsgN( string.format( "Photon 2 %s bloom settings:\n%s", isShaderBloom() and "shader" or "legacy", text ) )

	local button = self.CopyButton
	if ( IsValid( button ) ) then
		button:SetText( "Copied" )
		timer.Simple( 1.5, function()
			if ( IsValid( button ) ) then button:SetText( "Copy" ) end
		end )
	end
end

function PANEL:OpenPasteDialog()
	local dialog = self.PasteDialog
	if ( IsValid( dialog ) ) then
		dialog:MoveToFront()
		return
	end
	dialog = vgui.Create( pasteClass ) --[[@as Photon2UIBloomToneMapPaste]]
	dialog:SetOwnerWindow( self )
	-- Beside this window if there is room.
	local x = self:GetX() - dialog:GetWide() - 8
	if ( x < 0 ) then
		x = math.max( ( ScrW() - dialog:GetWide() ) / 2, 0 )
	end
	dialog:SetPos( x, math.Clamp( self:GetY() + 40, 0, math.max( ScrH() - dialog:GetTall(), 0 ) ) )
	self.PasteDialog = dialog
end

-- Applies pasted settings as one step.
---@param values table<string, string>
function PANEL:ApplyPasted( values )
	self:RunAction( "Paste", function()
		applyValues( values )
	end )
end

--
-- Saved configurations
--

-- Opens the library browser on the saved configurations.
---@param mode "SELECT" | "SAVE"
---@param options table See Photon2UILibraryBrowser:Setup.
---@return Panel?
function PANEL:OpenConfigurationBrowser( mode, options )
	if ( IsValid( self.ConfigurationBrowser ) ) then
		self.ConfigurationBrowser:Close()
	end
	if ( not getConfigurations() ) then
		Photon2.UI.DialogBox.UserError( "Saved configurations are not available. Reload the map to load them." )
		return nil
	end
	local browser = vgui.Create( "Photon2UILibraryBrowser" )
	browser:Setup( "BloomConfigurations", mode, options )
	browser:SetSizing( 720, 440, 320 )
	self.ConfigurationBrowser = browser
	return browser
end

function PANEL:OpenLoadBrowser()
	local this = self
	local browser = self:OpenConfigurationBrowser( "SELECT", { Title = "Load Bloom Configuration", ConfirmText = "Load", CancelText = "Cancel" } )
	if ( not browser ) then return end
	function browser:OnFileConfirmed( name )
		self:Close()
		if ( IsValid( this ) ) then this:LoadConfiguration( name ) end
	end
end

function PANEL:OpenSaveBrowser()
	local this = self
	local browser = self:OpenConfigurationBrowser( "SAVE", { Title = "Save Bloom Configuration" } )
	if ( not browser ) then return end
	-- The browser has checked the name, and confirmed replacing an existing one.
	function browser:OnFileConfirmed( name )
		self:Close()
		if ( IsValid( this ) ) then this:WriteConfiguration( name ) end
	end
	local current = getConfigurationName()
	if ( current ) then
		browser:PreFillSelection( current )
	end
end

-- Saves to the current configuration, or asks for a name if there is none or it is read-only.
function PANEL:SaveConfiguration()
	local name = getConfigurationName()
	local library = getConfigurations()
	local entry = name and library and library:Get( name )
	if ( ( not name ) or ( not entry ) or entry.ReadOnly ) then
		self:OpenSaveBrowser()
		return
	end
	self:WriteConfiguration( name )
end

-- Saves the settings of the bloom in use as a configuration.
---@param name string
function PANEL:WriteConfiguration( name )
	local library = getConfigurations()
	if ( not library ) then return end
	library:SaveToDataAndRegister( newConfiguration( name ) )
	setConfigurationName( name )
	self:RefreshConfiguration()
end

-- Applies the settings of a configuration, as one step.
---@param name string
function PANEL:LoadConfiguration( name )
	local library = getConfigurations()
	local entry = library and library:Get( name )
	if ( not entry ) then
		Photon2.UI.DialogBox.UserError( tostring( name ) .. " could not be found." )
		return
	end
	local values = configurationValues( entry )
	local bloom = configurationBloom( entry )
	self:RunAction( string.format( "Load \"%s\"", name ), function()
		-- Switches to the bloom the configuration is for. The history doesn't record this.
		local convar = GetConVar( "ph2_bloom_shader" )
		if ( convar and bloom and ( bloom ~= bloomInUse() ) ) then
			convar:SetBool( bloom == "Shader" )
		end
		applyValues( values )
	end )
	setConfigurationName( name )
	self:RefreshConfiguration()
end

-- Shows the current configuration in the title and in File > Save, with a * while the settings are
-- different.
function PANEL:RefreshConfiguration()
	local name = getConfigurationName()
	local library = Photon2.Library.BloomConfigurations
	local entry = name and library and library:Get( name )
	local prefix, saveText = "", "Save Configuration"
	if ( entry ) then
		prefix = string.format( "%s%s - ", name, differsFromConfiguration( entry ) and "*" or "" )
		if ( not entry.ReadOnly ) then
			saveText = string.format( "Save \"%s\"", name )
		end
	end
	if ( prefix ~= self.TitlePrefix ) then
		self:SetTitlePrefix( prefix )
	end
	if ( IsValid( self.SaveOption ) and ( saveText ~= self.SaveOptionText ) ) then
		self.SaveOptionText = saveText
		self.SaveOption:SetText( saveText )
	end
end

derma.DefineControl( class, "Photon 2 shader bloom tone mapping", PANEL, base )

--
-- Paste dialog
--

---@class Photon2UIBloomToneMapPaste : Photon2UIWindow
local PASTE = {}
PASTE.AllowAutoRefresh = true

PASTE.TitleMain = "Paste Bloom Settings"
PASTE.TitleSuffix = " - Photon 2"

function PASTE:Init()
	self:SetTitleMain( self.TitleMain )
	self:SetSize( 460, math.min( 460, ScrH() - 80 ) )
	self:SetMinWidth( 320 )
	self:SetMinHeight( 300 )
	self:Center()
	-- Takes the keyboard, so that text can be pasted.
	self:MakePopup()
	self:Setup()
end

function PASTE:SetOwnerWindow( window )
	self.OwnerWindow = window
end

function PASTE:Setup()
	local this = self

	local intro = vgui.Create( "DLabel", self )
	intro:Dock( TOP )
	intro:DockMargin( 8, 4, 8, 4 )
	intro:SetWrap( true )
	intro:SetAutoStretchVertical( true )
	intro:SetText( "Paste settings copied from the tone mapping window into the box (Ctrl+V), or console commands such as ph2_bloom_shader_intensity 8. Apply sets them together, as one step you can undo." )

	local buttons = vgui.Create( "DPanel", self )
	buttons:Dock( BOTTOM )
	buttons:SetTall( 32 )
	buttons:DockPadding( 4, 4, 4, 4 )
	buttons:SetPaintBackground( false )

	local cancel = vgui.Create( "EXDButton", buttons )
	cancel:Dock( RIGHT )
	cancel:SetWide( 80 )
	cancel:SetText( "Cancel" )
	function cancel:DoClick()
		this:Close()
	end

	local apply = vgui.Create( "EXDButton", buttons )
	apply:Dock( RIGHT )
	apply:SetWide( 80 )
	apply:DockMargin( 0, 0, 4, 0 )
	apply:SetText( "Apply" )
	apply:SetEnabled( false )
	function apply:DoClick()
		this:Apply()
	end
	self.ApplyButton = apply

	local entry = vgui.Create( "DTextEntry", self )
	entry:Dock( TOP )
	entry:DockMargin( 8, 4, 8, 4 )
	entry:SetTall( 140 )
	entry:SetMultiline( true )
	entry:SetFont( "PhotonUI.Mono" )
	entry:SetPlaceholderText( "ph2_bloom_shader_intensity \"6\"" )
	function entry:OnChange()
		this:UpdatePreview()
	end
	self.TextEntry = entry

	local summary = vgui.Create( "DLabel", self )
	summary:Dock( TOP )
	summary:DockMargin( 8, 2, 8, 2 )
	summary:SetWrap( true )
	summary:SetAutoStretchVertical( true )
	summary:SetText( pasteSummary( parsePastedText( "" ) ) )
	self.SummaryLabel = summary

	local list = vgui.Create( "EXDListView", self ) --[[@as EXDListView]]
	list:SetSortable( false )
	list:SetMultiSelect( false )
	list:Dock( FILL )
	list:DockMargin( 8, 2, 8, 4 )
	local nameColumn = list:AddColumn( "Setting" )
	nameColumn:SetMinWidth( 150 )
	nameColumn:SetMaxWidth( 150 )
	list:AddColumn( "Result" )
	self.PreviewList = list

	timer.Simple( 0, function()
		if ( IsValid( entry ) ) then entry:RequestFocus() end
	end )
end

-- Parses the text again and shows what Apply would do.
function PASTE:UpdatePreview()
	local result = parsePastedText( self.TextEntry:GetValue() )
	self.Result = result

	local list = self.PreviewList
	list:Clear()
	for _, row in ipairs( result.Rows ) do
		local line = list:AddLine( row.Label, row.Text )
		-- Greyed out if nothing would change
		line.LineDisabled = not row.Change
		line:SetTooltip( row.Name .. ": " .. row.Text )
	end

	self.SummaryLabel:SetText( pasteSummary( result ) )
	self.ApplyButton:SetEnabled( result.Changes > 0 )
end

function PASTE:Apply()
	local result = self.Result
	if ( ( not result ) or ( result.Changes == 0 ) ) then return end
	local owner = self.OwnerWindow
	if ( IsValid( owner ) ) then
		owner:ApplyPasted( result.Values )
	else
		applyValues( result.Values )
	end
	self:Close()
end

derma.DefineControl( pasteClass, "Photon 2 bloom settings paste dialog", PASTE, base )

--
-- Configuration preview, beside the library browser's list
--

---@class Photon2UIBloomConfigurationPreview : Panel
local PREVIEW = {}
PREVIEW.AllowAutoRefresh = true

function PREVIEW:Init()
	self:SetPaintBackground( false )

	local summary = vgui.Create( "DLabel", self )
	summary:Dock( TOP )
	summary:DockMargin( 4, 0, 4, 6 )
	summary:SetWrap( true )
	summary:SetAutoStretchVertical( true )
	summary:SetText( "Select a configuration to see its settings." )
	self.SummaryLabel = summary

	local list = vgui.Create( "EXDListView", self ) --[[@as EXDListView]]
	list:SetSortable( false )
	list:SetMultiSelect( false )
	list:Dock( FILL )
	list:AddColumn( "Setting" )
	for _, label in ipairs( { "Saved", "Now" } ) do
		local column = list:AddColumn( label )
		column:SetMinWidth( 72 )
		column:SetMaxWidth( 72 )
	end
	self.List = list
end

-- Lists a configuration's settings beside the current values. Equal ones are greyed out.
---@param name string
function PREVIEW:SetEntry( name )
	self.EntryName = name
	local list = self.List
	list:Clear()

	local library = Photon2.Library.BloomConfigurations
	local entry = library and library:Get( name )
	if ( not entry ) then
		self.SummaryLabel:SetText( "" )
		return
	end

	local rows = configurationRows( entry )
	local changes, invalid = 0, 0
	for _, row in ipairs( rows ) do
		local setting = row.Setting
		local convar = GetConVar( setting.Name )
		local now = convar and convar:GetString()
		local change = ( row.Value ~= nil ) and ( now ~= nil ) and ( not sameValue( now, row.Value ) )
		if ( change ) then changes = changes + 1 end
		if ( not row.Value ) then invalid = invalid + 1 end

		local saved = row.Value and displayValue( setting, row.Value ) or "Not valid"
		local line = list:AddLine( setting.Label, saved, now and displayValue( setting, now ) or "" )
		line.LineDisabled = not change
		local tooltip = setting.Name
		if ( row.Note ) then
			tooltip = tooltip .. ": " .. ( row.Value and row.Note or ( "skipped, " .. row.Note ) )
		end
		line:SetTooltip( tooltip )
	end

	local bloom = configurationBloom( entry )
	local text = string.format( "%s bloom, %d %s.", bloom or "Unknown", #rows, ( #rows == 1 ) and "setting" or "settings" )
	local time = library:GetModifiedTime( name )
	if ( time ) then
		text = text .. " Saved " .. formatTime( time ) .. "."
	end
	if ( entry.ReadOnly ) then
		text = text .. " Read-only."
	end
	if ( changes == 0 ) then
		text = text .. "\nThe settings now are the same."
	else
		text = text .. string.format( "\nLoading it changes %d of them.", changes )
	end
	if ( bloom and ( bloom ~= bloomInUse() ) ) then
		text = text .. string.format( " It also switches to the %s bloom.", bloom )
	end
	if ( invalid > 0 ) then
		text = text .. string.format( " %d %s not valid and %s skipped.", invalid, ( invalid == 1 ) and "is" or "are", ( invalid == 1 ) and "is" or "are" )
	end
	self.SummaryLabel:SetText( text )
end

derma.DefineControl( "Photon2UIBloomConfigurationPreview", "Photon 2 bloom configuration preview", PREVIEW, "DPanel" )

-- Only one window at a time.
concommand.Add( "ph2_bloom_tonemap", function()
	local window = Photon2.UI.BloomToneMapWindow
	if ( IsValid( window ) ) then
		if ( window.IsMinimized ) then window:Restore() end
		window:MoveToFront()
		return
	end
	Photon2.UI.BloomToneMapWindow = vgui.Create( class )
end, nil, "Opens the shader bloom tone mapping window: every bloom setting, with undo, history, saved configurations, and copy and paste." )

-- Blocks the game binds of the window's shortcuts, as Z (gmod_undo) would also remove the last prop
-- that was spawned.
hook.Add( "PlayerBindPress", "Photon2.UI:BloomToneMapShortcuts", function( ply, bind, pressed, code )
	if ( ( code ~= KEY_Z ) and ( code ~= KEY_Y ) ) then return end
	local window = Photon2.UI and Photon2.UI.BloomToneMapWindow
	if ( ( not IsValid( window ) ) or ( not window.ShortcutsActive ) ) then return end
	if ( isControlDown() and window:ShortcutsActive() ) then return true end
end )
