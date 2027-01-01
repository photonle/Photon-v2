--[[
	Vehicle thumbnails window

	Adjusts the look of the generated spawn icons with a live preview, and generates them. The
	settings are Photon2.Thumbnail.Settings (cl_thumbnail.lua), and the form is built from
	their Schema.

	Save writes data/photon_v2/user/thumbnail_settings.json, which is loaded over the defaults
	at startup. Unsaved settings are backed up to data/photon_v2/user/thumbnail_backups/.

	Generate writes data/photon_v2/thumbnails/<profile>.png. It becomes the spawn icon once it
	is copied to materials/entities/ (.src/thumbnails/install.py).

	Opened with ph2_thumbnail_studio, or Photon 2 > Developer > Vehicle Thumbnails, in
	singleplayer.
--]]

local class = "Photon2UIThumbnailStudio"
local base = "Photon2UIWindow"

-- Seconds between status line updates.
local STATUS_INTERVAL = 0.25
-- Seconds after typing stops before a text setting is applied.
local TEXT_DELAY = 0.6
local SETTINGS_WIDTH = 360
local LABEL_HEIGHT = 18
local GAP = 8
-- Undo steps kept.
local HISTORY_LIMIT = 200
-- Changes to a slider within this many seconds of each other are one undo step.
local MERGE_SECONDS = 1
-- Seconds after the last change before unsaved settings are backed up.
local BACKUP_DELAY = 5
-- Backups listed in the menu.
local BACKUP_MENU_LIMIT = 15

local RESTART_NOTE = "It becomes the spawn icon once copied to materials/entities/, and a replaced icon shows only after a restart."

local function colorText( color )
	if ( not IsColor( color ) ) then return "255,255,255,255" end
	return string.format( "%d,%d,%d,%d", color.r, color.g, color.b, color.a )
end

-- Returns a profile's current spawn icon, or nil. The game keeps it for the whole session.
local spawnIcons = {}
local function spawnIconMaterial( name )
	local material = spawnIcons[name]
	if ( not material ) then
		material = Material( "entities/" .. name .. ".png" )
		spawnIcons[name] = material
	end
	if ( material:IsError() ) then return nil end
	return material
end

-- surface moves texture coordinates half a texel inward, which blurs a texture drawn at its own size.
-- These coordinates undo that.
local function drawTexture( material, w, h, textureWidth, textureHeight, x, y )
	local du, dv = 0.5 / textureWidth, 0.5 / textureHeight
	surface.SetDrawColor( 255, 255, 255, 255 )
	surface.SetMaterial( material )
	surface.DrawTexturedRectUV( x or 0, y or 0, w, h,
		-du / ( 1 - 2 * du ), -dv / ( 1 - 2 * dv ),
		( 1 - du ) / ( 1 - 2 * du ), ( 1 - dv ) / ( 1 - 2 * dv ) )
end

-- Shows text on a button for a moment.
local function flashButton( button, text )
	if ( not IsValid( button ) ) then return end
	local original = button.FlashOriginal or button:GetText()
	button.FlashOriginal = original
	button:SetText( text )
	timer.Create( "Photon2.UI:ThumbnailFlash" .. tostring( button ), 1.5, 1, function()
		if ( not IsValid( button ) ) then return end
		button:SetText( original )
		button.FlashOriginal = nil
	end )
end

local function isControlDown()
	return input.IsKeyDown( KEY_LCONTROL ) or input.IsKeyDown( KEY_RCONTROL )
end

local function isShiftDown()
	return input.IsKeyDown( KEY_LSHIFT ) or input.IsKeyDown( KEY_RSHIFT )
end

-- Undo and redo steps, kept for the session. A step has the settings before (Undo) or after (Redo) a
-- change, and a label for it.
local function getHistory()
	local history = Photon2.UI.ThumbnailStudioHistory
	if ( not history ) then
		history = { Undo = {}, Redo = {}, ChangedAt = 0 }
		Photon2.UI.ThumbnailStudioHistory = history
	end
	return history
end

-- Returns the settings as text, to compare them.
local function settingsText( settings )
	return Photon2.Thumbnail.SettingsAsLua( settings )
end

-- Returns how many settings differ between two results of settingsText.
local function countDifferences( a, b )
	local linesA, linesB = string.Explode( "\n", a ), string.Explode( "\n", b )
	local count = 0
	for index = 1, math.max( #linesA, #linesB ) do
		if ( linesA[index] ~= linesB[index] ) then count = count + 1 end
	end
	return count
end

-- Draws text in a dark box over an image.
local function drawImageNote( text, w, h )
	surface.SetFont( "DermaDefault" )
	local textWidth, textHeight = surface.GetTextSize( text )
	local boxWidth, boxHeight = math.min( textWidth + 16, w ), textHeight + 10
	local x, y = math.floor( ( w - boxWidth ) / 2 ), math.floor( ( h - boxHeight ) / 2 )
	surface.SetDrawColor( 0, 0, 0, 200 )
	surface.DrawRect( x, y, boxWidth, boxHeight )
	draw.SimpleText( text, "DermaDefault", w / 2, h / 2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER )
end

---@class Photon2UIThumbnailStudio : Photon2UIWindow
---@field Form Photon2UIFormPanel
---@field Profile string?
local PANEL = {}
PANEL.AllowAutoRefresh = true

PANEL.TitleMain = "Vehicle Thumbnails"
PANEL.TitleSuffix = " - Photon 2"
-- The title without the unsaved mark.
PANEL.TitleMain_ = PANEL.TitleMain

function PANEL:Init()
	self.BaseClass.Init( self )
	self:SetTitleMain( self.TitleMain_ )
	self:SetSize( math.min( 1000, ScrW() - 40 ), math.min( 900, ScrH() - 60 ) )
	self:SetMinWidth( 720 )
	self:SetMinHeight( 560 )
	self:SetCookieName( "Photon2.UI:ThumbnailStudio" )
	if ( self:GetCookie( "window.x", "" ) ~= "" ) then
		self:RestoreSavedPosition()
	else
		self:Center()
	end
	self:Setup()
end

function PANEL:OnClose()
	if ( ( self.WindowState == "NORMAL" ) and ( not self.IsMinimized ) ) then
		self:SavePosition()
	end
end

-- Backs up unsaved settings, however the window was closed.
function PANEL:OnRemove()
	local ok, err = pcall( self.BackUpNow, self )
	if ( not ok ) then ErrorNoHalt( "Thumbnail window: " .. tostring( err ) .. "\n" ) end
	local thumbnail = Photon2.Thumbnail
	if ( thumbnail and thumbnail.StopPreview ) then thumbnail.StopPreview() end
end

function PANEL:Setup()
	self.PendingText = {}

	-- In the order they dock.
	self:BuildMenuBar()
	self:BuildToolbar()
	self:BuildStatus()
	self:BuildSettingsColumn()
	self:BuildPreview()

	self:Reload()

	local names = self.ProfileNames or {}
	local saved = self:GetCookie( "profile", "" )
	local initial = names[1]
	for _, name in ipairs( names ) do
		if ( name == saved ) then initial = name end
	end
	self:SelectProfile( initial )

	self:OfferBackup()
end

-- Reads the schema, settings and profiles from the renderer again.
function PANEL:Reload()
	local thumbnail = Photon2.Thumbnail
	if ( not thumbnail ) then return end
	self.LargeMaterial = thumbnail.GetPreviewMaterial( "Large" )
	self.IconMaterials = {}
	self:BuildForm()
	self:PopulateProfiles()
	self:RememberSaved()
end

-- Called by cl_thumbnail.lua when it is reloaded with this window open.
function PANEL:OnThumbnailReloaded()
	self:Reload()
	if ( self.Profile ) then
		self:SelectProfile( self.Profile )
	end
end

function PANEL:BuildMenuBar()
	local this = self
	local menubar = self:GetOrBuildMenuBar()

	local settingsMenu = menubar:AddMenu( "Settings" )
	settingsMenu:AddOption( "Save", function() this:SaveSettings() end, "content-save", "Ctrl+S" )
	settingsMenu:AddOption( "Revert to Saved", function() this:RevertToSaved() end, "file-restore" )
	settingsMenu:AddOption( "Reset to Defaults", function() this:ResetToDefaults() end, "restore" )
	settingsMenu:AddOption( "Restore Backup...", function() this:OpenBackupMenu() end, "backup-restore" )
	settingsMenu:AddSpacer()
	settingsMenu:AddOption( "Copy as Lua", function() this:CopyAsLua() end, "content-copy" )

	local editMenu = menubar:AddMenu( "Edit" )
	editMenu:AddOption( "Undo", function() this:Undo() end, "undo", "Ctrl+Z" )
	editMenu:AddOption( "Redo", function() this:Redo() end, "redo", "Ctrl+Y" )

	local generateMenu = menubar:AddMenu( "Generate" )
	generateMenu:AddOption( "Generate This Vehicle", function() this:Generate() end, "image" )
	generateMenu:AddOption( "Generate All", function() this:GenerateAll() end, "image-multiple" )
end

local function createButton( parent, text, icon, dock, width, onClick )
	local button = vgui.Create( "EXDButton", parent )
	button:Dock( dock )
	button:SetWide( width )
	if ( dock == RIGHT ) then
		button:DockMargin( 4, 0, 0, 0 )
	else
		button:DockMargin( 0, 0, 4, 0 )
	end
	if ( text ) then
		button:SetIcon( icon )
		button:SetContentAlignment( 4 )
		button:SetTextInset( 26, 0 )
		button:SetText( text )
	else
		button:SetIcon( icon, true )
	end
	button.DoClick = onClick
	return button
end

function PANEL:BuildToolbar()
	local this = self
	local toolbar = vgui.Create( "DPanel", self )
	toolbar:Dock( TOP )
	toolbar:SetTall( 30 )
	toolbar:DockPadding( 4, 4, 4, 2 )
	toolbar:SetPaintBackground( false )

	local label = vgui.Create( "DLabel", toolbar )
	label:Dock( LEFT )
	label:SetText( "Vehicle" )
	label:SetContentAlignment( 4 )
	label:SetTextInset( 4, 0 )
	label:SetWide( 52 )

	local box = vgui.Create( "DComboBox", toolbar )
	box:Dock( LEFT )
	box:SetWide( 300 )
	box:DockMargin( 0, 0, 4, 0 )
	box:SetSortItems( false )
	function box:OnSelect( index, text, data )
		this:SelectProfile( data )
	end
	self.ProfileBox = box

	createButton( toolbar, nil, "chevron-left", LEFT, 24, function() this:StepProfile( -1 ) end ):SetTooltip( "Previous vehicle" )
	createButton( toolbar, nil, "chevron-right", LEFT, 24, function() this:StepProfile( 1 ) end ):SetTooltip( "Next vehicle" )

	-- Docked right, so the first is rightmost.
	self.GenerateAllButton = createButton( toolbar, "Generate All", "image-multiple", RIGHT, 110, function() this:GenerateAll() end )
	self.GenerateAllButton:SetTooltip( "Write the icon of every vehicle profile into data/photon_v2/thumbnails/" )
	self.GenerateButton = createButton( toolbar, "Generate", "image", RIGHT, 90, function() this:Generate() end )
	self.GenerateButton:SetTooltip( "Write this vehicle's icon into data/photon_v2/thumbnails/" )
end

function PANEL:BuildStatus()
	local this = self
	local status = vgui.Create( "DPanel", self )
	status:Dock( BOTTOM )
	status:SetTall( 50 )
	status:DockPadding( 8, 2, 8, 4 )
	status:SetPaintBackground( false )

	local statusLabel = vgui.Create( "DLabel", status )
	statusLabel:Dock( FILL )
	statusLabel:SetWrap( true )
	statusLabel:SetContentAlignment( 7 )
	statusLabel:SetText( "" )

	-- The window's own Think drags and sizes it, so the updates run from here.
	local nextStatus = 0
	function status:Think()
		this:ApplyPendingText()
		this:ShortcutThink()
		this:BackupThink()
		local now = RealTime()
		if ( now < nextStatus ) then return end
		nextStatus = now + STATUS_INTERVAL
		local text = this:GetStatusText()
		if ( text ~= statusLabel:GetText() ) then
			statusLabel:SetText( text )
		end
		this:UpdateButtons()
		this:UpdateTitleMark()
	end
end

function PANEL:BuildSettingsColumn()
	local this = self
	local column = vgui.Create( "DPanel", self )
	column:Dock( RIGHT )
	column:SetWide( SETTINGS_WIDTH )
	column:SetPaintBackground( false )
	self.SettingsColumn = column

	local buttons = vgui.Create( "DPanel", column )
	buttons:Dock( TOP )
	buttons:SetTall( 28 )
	buttons:DockPadding( 4, 2, 4, 2 )
	buttons:SetPaintBackground( false )

	self.SaveButton = createButton( buttons, "Save", "content-save", LEFT, 76, function() this:SaveSettings() end )
	self.SaveButton:SetTooltip( "Keep these settings on this computer: data/photon_v2/user/thumbnail_settings.json (Ctrl+S)" )
	self.UndoButton = createButton( buttons, nil, "undo", LEFT, 26, function() this:Undo() end )
	self.RedoButton = createButton( buttons, nil, "redo", LEFT, 26, function() this:Redo() end )
	self.CopyButton = createButton( buttons, "Copy as Lua", "content-copy", LEFT, 104, function() this:CopyAsLua() end )
	self.CopyButton:SetTooltip( "Copy the settings as the DEFAULTS table of lua/photon-v2/cl_thumbnail.lua" )
	createButton( buttons, "Defaults", "restore", LEFT, 84, function() this:ResetToDefaults() end ):SetTooltip( "Reset every setting to the DEFAULTS of cl_thumbnail.lua" )
end

function PANEL:BuildForm()
	local this = self
	local thumbnail = Photon2.Thumbnail
	if ( IsValid( self.Form ) ) then self.Form:Remove() end

	local form = vgui.Create( "Photon2UIFormPanel", self.SettingsColumn ) --[[@as Photon2UIFormPanel]]
	form:Dock( FILL )
	form.LabelWidth = 110
	function form:OnPropertyChanged( name, value )
		if ( this.Syncing ) then return end
		this:OnFormChanged( name, value )
	end
	self.Form = form
	self.SettingsByKey = {}
	self.PendingText = {}

	form:AddParagraph( "Every change shows in the preview at once and applies to Generate. Save keeps the settings on this computer. Copy as Lua copies them as the DEFAULTS table of lua/photon-v2/cl_thumbnail.lua, which is what ships.\n\nIcons are written to data/photon_v2/thumbnails/. " .. RESTART_NOTE )

	for _, group in ipairs( thumbnail.Schema ) do
		form:AddDivider()
		form:AddParagraph( group.Help and ( group.Group .. ": " .. group.Help ) or group.Group )
		for _, setting in ipairs( group.Settings ) do
			self.SettingsByKey[setting.Key] = setting
			self:AddSettingControl( setting )
		end
	end

	self:SyncForm()
end

function PANEL:AddSettingControl( setting )
	local form = self.Form
	local key, kind = setting.Key, setting.Kind
	if ( kind == "Number" ) then
		form:CreateNumericSlider( key, setting.Label, 0, setting.Min, setting.Max, setting.Decimals )
	elseif ( kind == "Bool" ) then
		form:CreateCheckBoxProperty( key, setting.Label, false )
	elseif ( kind == "Color" ) then
		form:CreateColorProperty( key, setting.Label )
	elseif ( kind == "Choice" ) then
		form:CreateComboBoxProperty( key, setting.Label, "", setting.Choices )
	else
		form:CreateTextEntryProperty( key, setting.Label, "" )
	end
end

-- Sets every control to its setting's value. Syncing ignores the changes they report back.
function PANEL:SyncForm()
	local thumbnail = Photon2.Thumbnail
	local form = self.Form
	if ( ( not thumbnail ) or ( not IsValid( form ) ) ) then return end
	self.Syncing = true
	local ok, err = pcall( function()
		for key, setting in pairs( self.SettingsByKey ) do
			local value = thumbnail.Settings[key]
			if ( setting.Kind == "Color" ) then
				value = colorText( value )
			elseif ( setting.Kind == "String" ) then
				value = tostring( value or "" )
			end
			if ( IsValid( form.Items[key] ) ) then
				form:SetPropertyValue( key, value )
			end
		end
	end )
	self.Syncing = false
	if ( not ok ) then ErrorNoHalt( "Thumbnail window: " .. tostring( err ) .. "\n" ) end
end

function PANEL:OnFormChanged( key, value )
	local thumbnail = Photon2.Thumbnail
	local setting = self.SettingsByKey and self.SettingsByKey[key]
	if ( ( not thumbnail ) or ( not setting ) ) then return end
	if ( setting.Kind == "String" ) then
		self.PendingText[key] = { Value = value, At = RealTime() + TEXT_DELAY }
		return
	end
	self:ApplySetting( setting, value )
end

-- Sets one setting from the form, as an undo step.
function PANEL:ApplySetting( setting, value )
	local thumbnail = Photon2.Thumbnail
	local label = string.format( "%s %s", setting.Group or "", setting.Label or setting.Key )
	local mergeKey = ( setting.Kind == "Number" ) and setting.Key or nil
	self:ChangeSettings( label, mergeKey, function()
		thumbnail.SetSetting( setting.Key, value )
	end )
end

function PANEL:ApplyPendingText()
	local thumbnail = Photon2.Thumbnail
	if ( ( not thumbnail ) or ( not self.PendingText ) or ( next( self.PendingText ) == nil ) ) then return end
	local now = RealTime()
	for key, pending in pairs( self.PendingText ) do
		if ( now >= pending.At ) then
			self.PendingText[key] = nil
			local setting = self.SettingsByKey and self.SettingsByKey[key]
			if ( setting ) then self:ApplySetting( setting, pending.Value ) end
		end
	end
end

--
-- Preview
--

function PANEL:BuildPreview()
	local this = self
	local area = vgui.Create( "DPanel", self )
	area:Dock( FILL )
	area:SetPaintBackground( false )

	local largeLabel = vgui.Create( "DLabel", area )
	largeLabel:SetText( "Preview" )
	self.LargeLabel = largeLabel

	local large = vgui.Create( "DPanel", area )
	function large:Paint( w, h )
		local thumbnail = Photon2.Thumbnail
		this:PaintPreview( this.LargeMaterial, w, h, thumbnail and thumbnail.PreviewSize or 512, true )
	end

	local iconLabel = vgui.Create( "DLabel", area )
	iconLabel:SetText( "Icon (as Generate writes it)" )
	self.IconLabel = iconLabel

	-- Drawn at the size it is written, in the middle of the box.
	local icon = vgui.Create( "DPanel", area )
	function icon:Paint( w, h )
		local size = this:GetPreviewIconSize()
		local material = this:GetIconMaterial( size )
		if ( ( size < w ) and ( this:GetPreviewState() == "Ready" ) ) then
			surface.SetDrawColor( 0, 0, 0, 96 )
			surface.DrawRect( 0, 0, w, h )
			drawTexture( material, size, size, size, size, math.floor( ( w - size ) / 2 ), math.floor( ( h - size ) / 2 ) )
			return
		end
		this:PaintPreview( material, w, h, size, false )
	end
	function icon:Think()
		local size = this:GetPreviewIconSize()
		if ( size ~= self.ShownSize ) then
			self.ShownSize = size
			iconLabel:SetText( ( size == 256 ) and "Icon (as Generate writes it)" or string.format( "Icon, %d x %d (as Generate writes it)", size, size ) )
		end
	end

	local currentLabel = vgui.Create( "DLabel", area )
	currentLabel:SetText( "Spawn icon in use" )

	local current = vgui.Create( "DPanel", area )
	function current:Paint( w, h )
		local material = this.Profile and spawnIconMaterial( this.Profile )
		surface.SetDrawColor( 0, 0, 0, 96 )
		surface.DrawRect( 0, 0, w, h )
		if ( not material ) then
			drawImageNote( "No spawn icon in materials/entities/", w, h )
			return
		end
		drawTexture( material, w, h, math.max( material:Width(), 1 ), math.max( material:Height(), 1 ) )
	end

	-- The large preview, with the icon and the current spawn icon side by side below it.
	function area:PerformLayout( w, h )
		local thumbnail = Photon2.Thumbnail
		local outputSize = thumbnail and thumbnail.OutputSize or 256
		local previewSize = thumbnail and thumbnail.PreviewSize or 512

		local small = math.max( math.min( outputSize, math.floor( ( w - 3 * GAP ) / 2 ) ), 32 )
		local big = math.max( math.min( previewSize, w - 2 * GAP, h - small - 2 * LABEL_HEIGHT - 3 * GAP ), 32 )

		local x, y = math.floor( ( w - big ) / 2 ), GAP
		largeLabel:SetPos( x, y )
		largeLabel:SetSize( big, LABEL_HEIGHT )
		large:SetPos( x, y + LABEL_HEIGHT )
		large:SetSize( big, big )

		y = y + LABEL_HEIGHT + big + GAP
		x = math.floor( ( w - ( 2 * small + GAP ) ) / 2 )
		iconLabel:SetPos( x, y )
		iconLabel:SetSize( small, LABEL_HEIGHT )
		icon:SetPos( x, y + LABEL_HEIGHT )
		icon:SetSize( small, small )

		x = x + small + GAP
		currentLabel:SetPos( x, y )
		currentLabel:SetSize( small, LABEL_HEIGHT )
		current:SetPos( x, y + LABEL_HEIGHT )
		current:SetSize( small, small )
	end
end

-- Returns the size of the icon when the preview was rendered.
function PANEL:GetPreviewIconSize()
	local thumbnail = Photon2.Thumbnail
	local result = thumbnail and thumbnail.PreviewResult
	return ( result and result.IconSize ) or ( thumbnail and thumbnail.OutputSize ) or 256
end

function PANEL:GetIconMaterial( size )
	local thumbnail = Photon2.Thumbnail
	if ( not thumbnail ) then return nil end
	self.IconMaterials = self.IconMaterials or {}
	local material = self.IconMaterials[size]
	if ( not material ) then
		material = thumbnail.GetPreviewMaterial( "Icon", size )
		self.IconMaterials[size] = material
	end
	return material
end

-- Returns "Ready", "Rendering" or "Error", with the reason.
function PANEL:GetPreviewState()
	local thumbnail = Photon2.Thumbnail
	local result = thumbnail and thumbnail.PreviewResult
	if ( ( not self.Profile ) or ( not result ) or ( result.Name ~= self.Profile ) ) then
		return "Rendering"
	end
	if ( result.Error ) then return "Error", result.Error end
	return "Ready"
end

-- Draws a preview's render target, or a note in its place.
function PANEL:PaintPreview( material, w, h, size, large )
	local state = self:GetPreviewState()
	surface.SetDrawColor( 0, 0, 0, 96 )
	surface.DrawRect( 0, 0, w, h )
	if ( ( state == "Ready" ) and material ) then
		drawTexture( material, w, h, size, size )
	elseif ( state == "Error" ) then
		drawImageNote( large and "This vehicle cannot be rendered: see below." or "Cannot be rendered", w, h )
	elseif ( self.Profile ) then
		drawImageNote( "Rendering...", w, h )
	end
end

--
-- Profiles
--

function PANEL:PopulateProfiles()
	local thumbnail = Photon2.Thumbnail
	local box = self.ProfileBox
	if ( ( not thumbnail ) or ( not IsValid( box ) ) ) then return end
	box:Clear()
	self.ProfileNames = thumbnail.GetProfileNames()
	self.ProfileLabels = {}
	for _, name in ipairs( self.ProfileNames ) do
		local label = name
		if ( thumbnail.CheckProfile( name ) ) then
			label = name .. "  (cannot render)"
		end
		self.ProfileLabels[name] = label
		box:AddChoice( label, name )
	end
	if ( self.Profile ) then
		box:SetValue( self.ProfileLabels[self.Profile] or self.Profile )
	end
end

---@param name? string
function PANEL:SelectProfile( name )
	local thumbnail = Photon2.Thumbnail
	if ( ( not name ) or ( not thumbnail ) ) then return end
	self.Profile = name
	self:SetCookie( "profile", name )
	if ( IsValid( self.ProfileBox ) ) then
		self.ProfileBox:SetValue( self.ProfileLabels and self.ProfileLabels[name] or name )
	end

	local profile = Photon2.GetVehicle and Photon2.GetVehicle( name )
	local title = profile and isstring( profile.Title ) and profile.Title
	if ( IsValid( self.LargeLabel ) ) then
		self.LargeLabel:SetText( title and ( "Preview: " .. title ) or "Preview" )
	end

	thumbnail.RequestPreview( name )
end

function PANEL:StepProfile( step )
	local names = self.ProfileNames
	if ( ( not names ) or ( #names == 0 ) ) then return end
	local index = 0
	for i, name in ipairs( names ) do
		if ( name == self.Profile ) then index = i end
	end
	index = ( ( index - 1 + step ) % #names ) + 1
	self:SelectProfile( names[index] )
end

--
-- Settings
--

-- Keeps the saved settings, to tell whether there are unsaved changes.
function PANEL:RememberSaved()
	local thumbnail = Photon2.Thumbnail
	if ( not thumbnail ) then return end
	self.SavedText = settingsText( thumbnail.LoadSettings() )
	self.DefaultsText = settingsText( thumbnail.GetDefaults() )
end

function PANEL:SaveSettings()
	local thumbnail = Photon2.Thumbnail
	if ( not thumbnail ) then return end
	-- Includes text that is still waiting to be applied.
	for key, pending in pairs( self.PendingText or {} ) do
		local setting = self.SettingsByKey and self.SettingsByKey[key]
		if ( setting ) then self:ApplySetting( setting, pending.Value ) end
	end
	self.PendingText = {}
	thumbnail.SaveSettings()
	self:RememberSaved()
	self.BackupAt = nil
	flashButton( self.SaveButton, "Saved" )
	self.Message = "Saved the settings to data/photon_v2/user/thumbnail_settings.json."
end

-- Replaces every setting as one undo step, after backing up unsaved ones.
function PANEL:ReplaceSettings( label, settings )
	local thumbnail = Photon2.Thumbnail
	self:BackUpNow()
	self.PendingText = {}
	local changed = self:ChangeSettings( label, nil, function() thumbnail.SetSettings( settings ) end )
	self:SyncForm()
	return changed
end

function PANEL:RevertToSaved()
	local thumbnail = Photon2.Thumbnail
	if ( not thumbnail ) then return end
	self:ReplaceSettings( "Revert to Saved", thumbnail.LoadSettings() )
end

function PANEL:ResetToDefaults()
	local thumbnail = Photon2.Thumbnail
	if ( not thumbnail ) then return end
	self:ReplaceSettings( "Reset to Defaults", nil )
end

--
-- Undo and redo
--

-- Applies a change to the settings as one undo step. Changes with the same mergeKey (a slider) are one
-- step while the mouse is held, or within MERGE_SECONDS. Returns whether anything changed.
---@param label string
---@param mergeKey? string
---@param apply fun()
---@return boolean
function PANEL:ChangeSettings( label, mergeKey, apply )
	local thumbnail = Photon2.Thumbnail
	local before = thumbnail.Normalize( thumbnail.Settings )
	local beforeText = settingsText( before )
	apply()
	local afterText = settingsText( thumbnail.Settings )
	if ( afterText == beforeText ) then return false end

	local history = getHistory()
	local now = RealTime()
	local last = history.Undo[#history.Undo]
	local merge = mergeKey and last and ( last.MergeKey == mergeKey )
		and ( ( now - history.ChangedAt < MERGE_SECONDS ) or input.IsMouseDown( MOUSE_LEFT ) )
	if ( merge ) then
		-- Dragged back to where it started, so nothing changed.
		if ( settingsText( last.Settings ) == afterText ) then table.remove( history.Undo ) end
	else
		history.Undo[#history.Undo + 1] = { Settings = before, Label = label, MergeKey = mergeKey }
		while ( #history.Undo > HISTORY_LIMIT ) do table.remove( history.Undo, 1 ) end
	end
	history.Redo = {}
	history.ChangedAt = now
	self:ScheduleBackup()
	return true
end

-- Moves one step through the history: from the Undo stack to the Redo stack, or back.
function PANEL:StepHistory( from, to, verb )
	local thumbnail = Photon2.Thumbnail
	if ( not thumbnail ) then return end
	local history = getHistory()
	local source, target = history[from] --[[@as table[] ]], history[to] --[[@as table[] ]]
	local entry = table.remove( source )
	if ( not entry ) then return end
	self.PendingText = {}
	target[#target + 1] = { Settings = thumbnail.Normalize( thumbnail.Settings ), Label = entry.Label }
	-- The next slider change is a step of its own.
	history.ChangedAt = 0
	thumbnail.SetSettings( entry.Settings )
	self:SyncForm()
	self:ScheduleBackup()
	self.Message = string.format( "%s: %s.", verb, entry.Label or "a change" )
end

function PANEL:Undo()
	self:StepHistory( "Undo", "Redo", "Undone" )
end

function PANEL:Redo()
	self:StepHistory( "Redo", "Undo", "Redone" )
end

-- Whether the shortcuts work: the cursor is over the window, and no text box has the keyboard (unless
-- allowTyping is set).
---@param allowTyping? boolean
function PANEL:ShortcutsActive( allowTyping )
	if ( ( not self:IsVisible() ) or self.IsMinimized ) then return false end
	if ( ( not vgui.CursorVisible() ) or gui.IsGameUIVisible() or gui.IsConsoleVisible() ) then return false end
	if ( not allowTyping ) then
		local focus = vgui.GetKeyboardFocus()
		if ( IsValid( focus ) and ( focus:GetClassName() == "TextEntry" ) ) then return false end
	end
	local hovered = vgui.GetHoveredPanel()
	return IsValid( hovered ) and ( ( hovered == self ) or hovered:HasParent( self ) )
end

-- Ctrl+Z undoes, Ctrl+Y and Ctrl+Shift+Z redo, and Ctrl+S saves.
function PANEL:ShortcutThink()
	local zDown, yDown, sDown = input.IsKeyDown( KEY_Z ), input.IsKeyDown( KEY_Y ), input.IsKeyDown( KEY_S )
	local zPressed = zDown and ( not self.ZWasDown )
	local yPressed = yDown and ( not self.YWasDown )
	local sPressed = sDown and ( not self.SWasDown )
	self.ZWasDown, self.YWasDown, self.SWasDown = zDown, yDown, sDown
	if ( ( not ( zPressed or yPressed or sPressed ) ) or ( not isControlDown() ) ) then return end
	if ( sPressed ) then
		if ( self:ShortcutsActive( true ) ) then self:SaveSettings() end
	elseif ( self:ShortcutsActive() ) then
		if ( yPressed or isShiftDown() ) then
			self:Redo()
		else
			self:Undo()
		end
	end
end

--
-- Backups
--

function PANEL:ScheduleBackup()
	self.BackupAt = RealTime() + BACKUP_DELAY
end

-- Backs up once the settings haven't changed for BACKUP_DELAY.
function PANEL:BackupThink()
	if ( self.BackupAt and ( RealTime() >= self.BackupAt ) and ( not input.IsMouseDown( MOUSE_LEFT ) ) ) then
		self:BackUpNow()
	end
end

-- Writes a backup, unless the settings are saved or already backed up.
function PANEL:BackUpNow()
	self.BackupAt = nil
	local thumbnail = Photon2.Thumbnail
	if ( ( not thumbnail ) or ( not thumbnail.WriteBackup ) ) then return end
	local text = settingsText( thumbnail.Settings )
	local history = getHistory()
	if ( ( text == self.SavedText ) or ( text == history.BackupText ) ) then return end
	thumbnail.WriteBackup( thumbnail.Settings )
	history.BackupText = text
end

---@param backup { Path: string, Name: string, Time: number }
function PANEL:RestoreBackup( backup )
	local thumbnail = Photon2.Thumbnail
	if ( not thumbnail ) then return end
	local settings = thumbnail.ReadBackup( backup.Path )
	if ( not settings ) then
		self.Message = string.format( "Could not read the backup data/%s.", backup.Path )
		return
	end
	local when = os.date( "%Y-%m-%d %H:%M:%S", backup.Time )
	if ( self:ReplaceSettings( "Restore Backup of " .. when, settings ) ) then
		self.Message = string.format( "Restored the settings backed up at %s. Save keeps them; Undo goes back.", when )
	else
		self.Message = string.format( "The backup of %s has the settings in use now.", when )
	end
end

-- Lists the newest backups, with how many settings each one changes.
function PANEL:OpenBackupMenu()
	local thumbnail = Photon2.Thumbnail
	if ( not thumbnail ) then return end
	local this = self
	local menu = DermaMenu()
	local backups = thumbnail.GetBackups()
	local current = settingsText( thumbnail.Settings )
	if ( #backups == 0 ) then
		menu:AddOption( "No backups yet: unsaved settings are backed up as you change them." ):SetEnabled( false )
	end
	for index, backup in ipairs( backups ) do
		if ( index > BACKUP_MENU_LIMIT ) then break end
		local settings = thumbnail.ReadBackup( backup.Path )
		local differences = settings and countDifferences( settingsText( settings ), current ) or 0
		local text = os.date( "%Y-%m-%d %H:%M:%S", backup.Time )
		if ( not settings ) then
			text = text .. "  (cannot be read)"
		elseif ( differences == 0 ) then
			text = text .. "  (the settings in use)"
		else
			text = string.format( "%s  (%d setting%s differ%s)", text, differences, ( differences == 1 ) and "" or "s", ( differences == 1 ) and "s" or "" )
		end
		local option = menu:AddOption( text, function() this:RestoreBackup( backup ) end )
		if ( not settings ) then option:SetEnabled( false ) end
	end
	menu:Open()
end

-- Offers the newest backup once per session, if it is newer than the saved settings.
function PANEL:OfferBackup()
	local thumbnail = Photon2.Thumbnail
	if ( ( not thumbnail ) or ( not thumbnail.GetBackups ) ) then return end
	local history = getHistory()
	if ( history.Offered or ( #history.Undo > 0 ) or ( #history.Redo > 0 ) ) then return end
	history.Offered = true
	local newest = thumbnail.GetBackups()[1]
	if ( not newest ) then return end
	local current = settingsText( thumbnail.Settings )
	if ( current ~= self.SavedText ) then return end
	local savedTime = thumbnail.GetSavedTime()
	if ( savedTime and ( newest.Time <= savedTime ) ) then return end
	local settings = thumbnail.ReadBackup( newest.Path )
	if ( ( not settings ) or ( settingsText( settings ) == current ) ) then return end
	local this = self
	local when = os.date( "%Y-%m-%d %H:%M", newest.Time )
	Derma_Query(
		string.format( "Thumbnail settings were changed and not saved (backed up %s). Restore them?\n\nSettings > Restore Backup lists every backup.", when ),
		"Vehicle Thumbnails",
		"Restore", function() if ( IsValid( this ) ) then this:RestoreBackup( newest ) end end,
		"Not Now", function() end
	)
end

function PANEL:CopyAsLua()
	local thumbnail = Photon2.Thumbnail
	if ( not thumbnail ) then return end
	local text = thumbnail.SettingsAsLua()
	SetClipboardText( text )
	MsgN( "Photon 2 thumbnail settings, to paste over DEFAULTS in lua/photon-v2/cl_thumbnail.lua:\n" .. text )
	flashButton( self.CopyButton, "Copied" )
end

--
-- Generating
--

function PANEL:Generate()
	local thumbnail = Photon2.Thumbnail
	local name = self.Profile
	if ( ( not thumbnail ) or ( not name ) ) then return end
	local this = self
	self.Message = nil
	thumbnail.Generate( name, function( ok, result )
		if ( not IsValid( this ) ) then return end
		if ( ok ) then
			this.Message = string.format( "Wrote data/%s. %s", result, RESTART_NOTE )
		else
			this.Message = string.format( "Skipped %s: %s", name, result )
		end
	end )
end

function PANEL:GenerateAll()
	local thumbnail = Photon2.Thumbnail
	if ( not thumbnail ) then return end
	local this = self
	self.Message = nil
	thumbnail.GenerateAll( function( written, skipped )
		if ( not IsValid( this ) ) then return end
		local text = string.format( "Generate All wrote %d icons into data/%s/ and skipped %d.", #written, thumbnail.OutputFolder, #skipped )
		if ( #skipped > 0 ) then
			local names = {}
			for index, entry in ipairs( skipped ) do
				if ( index > 4 ) then
					names[#names + 1] = string.format( "and %d more", #skipped - 4 )
					break
				end
				names[#names + 1] = entry.Name
			end
			text = text .. " Skipped: " .. table.concat( names, ", " ) .. " (reasons in the console)."
		end
		this.Message = text
	end )
end

function PANEL:UpdateButtons()
	local thumbnail = Photon2.Thumbnail
	local busy = thumbnail and thumbnail.IsBusy() or false
	for _, button in ipairs( { self.GenerateButton, self.GenerateAllButton } ) do
		if ( IsValid( button ) ) then button:SetEnabled( not busy ) end
	end

	local history = getHistory()
	local undo, redo = history.Undo[#history.Undo], history.Redo[#history.Redo]
	if ( IsValid( self.UndoButton ) ) then
		self.UndoButton:SetEnabled( undo ~= nil )
		self.UndoButton:SetTooltip( undo and string.format( "Undo %s (Ctrl+Z)", undo.Label or "" ) or "Nothing to undo" )
	end
	if ( IsValid( self.RedoButton ) ) then
		self.RedoButton:SetEnabled( redo ~= nil )
		self.RedoButton:SetTooltip( redo and string.format( "Redo %s (Ctrl+Y)", redo.Label or "" ) or "Nothing to redo" )
	end
end

-- Adds a star to the title while there are unsaved changes.
function PANEL:UpdateTitleMark()
	local thumbnail = Photon2.Thumbnail
	if ( not thumbnail ) then return end
	local unsaved = ( settingsText( thumbnail.Settings ) ~= self.SavedText )
	if ( unsaved ~= self.ShowsUnsaved ) then
		self.ShowsUnsaved = unsaved
		self:SetTitleMain( unsaved and ( self.TitleMain_ .. " *" ) or self.TitleMain_ )
	end
end

function PANEL:GetStatusText()
	local thumbnail = Photon2.Thumbnail
	if ( not thumbnail ) then return "The thumbnail renderer (cl_thumbnail.lua) is not loaded." end
	local lines = {}

	local busy, status = thumbnail.IsBusy()
	if ( busy ) then
		lines[#lines + 1] = ( status or "Generating" ) .. "..."
	elseif ( self.Message ) then
		lines[#lines + 1] = self.Message
	end

	local state, reason = self:GetPreviewState()
	if ( state == "Error" ) then
		lines[#lines + 1] = string.format( "%s cannot be rendered: %s", tostring( self.Profile ), tostring( reason ) )
	elseif ( state == "Ready" ) then
		local note = thumbnail.PreviewResult and thumbnail.PreviewResult.Note
		if ( note ) then lines[#lines + 1] = note end
	end

	local current = settingsText( thumbnail.Settings )
	if ( current ~= self.SavedText ) then
		local backedUp = ( getHistory().BackupText == current )
		lines[#lines + 1] = backedUp and "Settings: unsaved changes, backed up (Settings > Restore Backup)." or "Settings: unsaved changes."
	elseif ( current == self.DefaultsText ) then
		lines[#lines + 1] = "Settings: the defaults in cl_thumbnail.lua."
	else
		lines[#lines + 1] = "Settings: saved. They differ from the defaults in cl_thumbnail.lua; Copy as Lua to ship them."
	end

	return table.concat( lines, "\n" )
end

derma.DefineControl( class, "Photon 2 vehicle thumbnails", PANEL, base )

-- Only one window at a time.
concommand.Add( "ph2_thumbnail_studio", function()
	if ( not PHOTON2_STUDIO_ENABLED ) then
		MsgN( "The vehicle thumbnail window is only available in singleplayer." )
		return
	end
	if ( not Photon2.Thumbnail ) then
		MsgN( "The vehicle thumbnail renderer (cl_thumbnail.lua) is not loaded." )
		return
	end
	local window = Photon2.UI.ThumbnailStudioWindow
	if ( IsValid( window ) ) then
		if ( window.IsMinimized ) then window:Restore() end
		window:MoveToFront()
		return
	end
	Photon2.UI.ThumbnailStudioWindow = vgui.Create( class )
end, nil, "Opens the vehicle thumbnail window: tunes and generates the spawn icons of vehicle profiles." )

-- Blocks the game binds of the window's shortcuts, as Z (gmod_undo) would also remove the last prop
-- that was spawned.
hook.Add( "PlayerBindPress", "Photon2.UI:ThumbnailStudioShortcuts", function( ply, bind, pressed, code )
	if ( ( code ~= KEY_Z ) and ( code ~= KEY_Y ) and ( code ~= KEY_S ) ) then return end
	local window = Photon2.UI and Photon2.UI.ThumbnailStudioWindow
	if ( ( not IsValid( window ) ) or ( not window.ShortcutsActive ) ) then return end
	if ( isControlDown() and window:ShortcutsActive( code == KEY_S ) ) then return true end
end )
