--[[

	Component Preview Panel

--]]

local info, warn = Photon2.Debug.Declare( "Library" )

---@class Photon2UIComponentPreviewer : Panel
---@field CurrentEntryName? string
---@field CurrentEntry? PhotonLibraryComponent The entry, with its base's values.
---@field ActiveComponent? PhotonLightingComponent The entity shown. The panel's own.
---@field Modes table<string, string> The channel modes the component is shown with.
---@field DebugInput? { Inputs: table, Segments: table? } What is selected to play, when it is not one of the component's own modes.
---@field EditedOptions table<string, any[] | false> The option values entered in the panel. False: not set.
---@field BodyGroups table<integer, integer> The body groups picked in the Model tab.
---@field EntryStale? boolean The entry was saved since it was last shown.
local PANEL = {
	AllowAutoRefresh = true
}

local displayElementDebugConVar = CreateClientConVar( "ph2_preview_debug_overlay", "0", true, false, "Display debug elements in the component preview." )
local displayBloomConVar = CreateClientConVar( "ph2_preview_bloom", "1", true, false, "Draw the bloom of the lights in the component preview." )

local SortedPairs = Photon2.Util.SortedPairsToString

-- Lights are drawn between a model's opaque and translucent meshes, so that a lens is in front of
-- the light behind it.
local DRAW_OPAQUE = bit.bor( STUDIO_RENDER, STUDIO_TWOPASS )
local DRAW_TRANSLUCENT = bit.bor( DRAW_OPAQUE, STUDIO_TRANSPARENCY )

local DEFAULT_MODES = { ["Emergency.Warning"] = "MODE3" }

-- Seconds to wait after the last change to an option before compiling.
local OPTION_DELAY = 0.2

-- Numbers above 10 have no icon.
---@param number integer
---@param style? string
local function numberIcon( number, style )
	if ( number > 10 ) then return number end
	return "numeric-" .. tostring( number ) .. "-circle" .. ( style or "" )
end

-- Removes the file and line from an error.
local function errorText( problem )
	return ( string.gsub( tostring( problem ), "^[^\n]-%.lua:%d+: ", "" ) )
end

function PANEL:Init()
	self.BaseClass.Init( self )
	self:ResetState()
	hook.Add( "Photon2:ComponentReloaded", self, function( _, name )
		-- Shown on the next Think, once the whole reload is done.
		if ( name == self.CurrentEntryName ) then self.EntryStale = true end
	end )
	self:Setup()
end

function PANEL:PostAutoRefresh()
	self:Setup()
end

function PANEL:Setup()
	self:DockPadding( 8, 8, 8, 8 )
	if ( self.CurrentEntryName ) then
		self.EntryStale = true
		self:SetEntry( self.CurrentEntryName, true )
	end
end

-- State that is kept while the panel shows the same component, including after a reload.
function PANEL:ResetState()
	self.CurrentPath = nil
	self.PlayedPath = nil
	self.ActiveTab = nil
	self.Camera = nil
	self.FrameDuration = nil
	self.IsPaused = nil
	self.EditedOptions = {}
	self.BodyGroups = {}
end

function PANEL:OnRemove()
	self:RemoveComponent()
end

function PANEL:Think()
	if ( self.EntryStale ) then
		self:SetEntry( self.CurrentEntryName, true )
		return
	end
	if ( self.OptionsApplyTime and ( RealTime() >= self.OptionsApplyTime ) ) then
		self:RefreshComponent()
	end

	local ent = self.ActiveComponent
	if ( not ent ) then return end
	if ( not IsValid( ent ) ) then
		-- Removed by something else, such as a map cleanup.
		self:RefreshComponent()
		return
	end
	local index = ent:ManualThink()
	if ( index and ( not ent.IsPaused ) ) then self.PlayerControls:SetFrameIndex( index ) end
end

--[[
		The component's entity
--]]

local function removeEntity( ent )
	if ( not IsValid( ent ) ) then return end
	-- Remove() takes effect a tick later, and the lights would be drawn until then.
	for _, element in pairs( ent.Elements or {} ) do element:DeactivateNow() end
	ent:Remove()
end

function PANEL:RemoveComponent()
	removeEntity( self.ActiveComponent )
	self.ActiveComponent = nil
	if ( IsValid( self.ModelPanel ) ) then self.ModelPanel.Entity = nil end
end

-- Returns the entry's options with the values entered in the panel, or nil if there are none.
---@return table<string, any>?
function PANEL:GetOptions()
	if ( next( self.EditedOptions ) == nil ) then return nil end
	local options = table.Copy( self.CurrentEntry.Options or {} )
	for name, values in pairs( self.EditedOptions ) do
		options[name] = values or nil
	end
	return options
end

-- Returns a message if the component's model isn't installed.
---@param entry PhotonLibraryComponent
---@return string?
local function missingModelText( entry )
	if ( file.Exists( entry.Model, "GAME" ) ) then return nil end
	local text = "The model is not installed: " .. entry.Model
	for _, name in pairs( entry.WorkshopRequirements or {} ) do
		text = text .. "\nIt needs " .. tostring( name ) .. "."
	end
	return text
end

---@return PhotonLightingComponent
function PANEL:CreateComponent()
	local component
	local options = self:GetOptions()
	local debugInput = self.DebugInput
	if ( options or debugInput ) then
		debugInput = debugInput or {}
		component = Photon2.ComponentBuilder.CompilePreview( self.CurrentEntryName, debugInput.Inputs, debugInput.Segments, options )
	else
		component = Photon2.GetComponent( self.CurrentEntryName )
	end
	return component:CreateForUI( true ) --[[@as PhotonLightingComponent]]
end

-- Makes the component's entity again. If that fails, the last one stays, with the reason over it.
function PANEL:RefreshComponent()
	self.OptionsApplyTime = nil
	if ( not IsValid( self.ModelPanel ) ) then return end

	local old = self.ActiveComponent
	local success, ent = pcall( self.CreateComponent, self )
	if ( not success ) then
		self:SetProblem( errorText( ent ) )
		if ( not IsValid( old ) ) then self:RemoveComponent() end
		return
	end
	self:RemoveComponent()

	ent.UseStrictFrameTiming = false
	ent.ManualFrameDuration = self.PlayerControls.CurrentFrameDuration
	ent.Preview = Photon2.ComponentView.GetPreview( ent )
	ent:SetScale( ent.Preview.Zoom )
	ent:SetPos( ent.Preview.Position )
	ent:SetAngles( ent.Preview.Angles )
	self.ActiveComponent = ent
	self.ModelPanel.Entity = ent
	self:SetProblem( missingModelText( self.CurrentEntry ) )

	if ( not self.ModelPanel.IsPlaced ) then self:ResetCamera() end
	if ( self.ModelTree.ModelName ~= ent:GetModel() ) then
		self.ModelTree.ModelName = ent:GetModel()
		self.ModelTree:SetModel( ent )
	end

	self:ApplyBodyGroups()
	self:ApplyModes()
	ent:SetPaused( self.PlayerControls.IsPaused )
	self:ApplyMaterialIsolation()
end

-- Sets the component's channels to the panel's modes, and all others to OFF. In the Model tab,
-- every channel is OFF, as lights would hide the materials.
function PANEL:ApplyModes()
	local ent = self.ActiveComponent
	if ( not IsValid( ent ) ) then return end
	for channel in pairs( ent.CurrentModes ) do ent.CurrentModes[channel] = "OFF" end
	if ( self.ActiveTab ~= "Model" ) then
		for channel, mode in pairs( self.Modes ) do ent.CurrentModes[channel] = mode end
	end
	ent:ApplyModeUpdate()
end

---@param modes table<string, string>
---@param debugInput? { Inputs: table, Segments: table? } Compiled into the component first.
function PANEL:Play( modes, debugInput )
	self.PlayedPath = self.CurrentPath
	self.Modes = modes
	local hadDebugInput = self.DebugInput
	self.DebugInput = debugInput
	if ( debugInput or hadDebugInput or ( not IsValid( self.ActiveComponent ) ) ) then
		self:RefreshComponent()
	else
		self:ApplyModes()
	end
end

---@param input any What the debug channel plays: a table of segments with their sequences, or a pattern's name.
---@param segments? table
function PANEL:PlayDebugInput( input, segments )
	self:Play( { ["#DEBUG"] = "ON" }, { Inputs = { ["#DEBUG"] = { ["ON"] = input } }, Segments = segments } )
end

function PANEL:ApplyBodyGroups()
	local ent = self.ActiveComponent
	if ( not IsValid( ent ) ) then return end
	for bodyGroup, option in pairs( self.BodyGroups ) do ent:SetBodygroup( bodyGroup, option ) end
	-- Lights only check their body group requirements when they are switched on.
	for _, element in pairs( ent.Elements ) do
		if ( element.IsActivated and ( not element:CheckBodyGroupRequirements() ) ) then element:DeactivateNow() end
	end
	self.ModelTree:MarkBodyGroups( ent )
end

function PANEL:ApplyMaterialIsolation()
	local ent = self.ActiveComponent
	if ( not IsValid( ent ) ) then return end
	if ( self.IsolatedMaterial ) then
		ent:IsolateSubMaterial( self.IsolatedMaterial )
	else
		ent:ClearMaterialHighlight()
	end
end

---@param problem? string
function PANEL:SetProblem( problem )
	if ( problem ) then warn( "Component preview [%s]: %s", self.CurrentEntryName, problem ) end
	if ( not IsValid( self.ProblemLabel ) ) then return end
	self.ProblemLabel:SetText( problem or "" )
	self.ProblemLabel:SetVisible( problem ~= nil )
end

--[[
		The panel's content
--]]

---@param entryName string
---@param isComponentReload? boolean If this was triggered by a component reload.
function PANEL:SetEntry( entryName, isComponentReload )
	local isReload = isComponentReload and ( entryName == self.CurrentEntryName )
	-- The browser selects its entry again after every change to the library.
	if ( isReload and ( not self.EntryStale ) ) then return end
	self.EntryStale = false

	if ( not isReload ) then
		self:ResetState()
	elseif ( IsValid( self.ModelPanel ) and self.ModelPanel.IsPlaced ) then
		self.Camera = { Position = self.ModelPanel:GetCamPos(), Angles = self.ModelPanel:GetLookAng(), FOV = self.ModelPanel:GetFOV() }
	end

	-- Read first, as restoring what was playing changes them.
	local path, playedPath, tab, isPaused = self.CurrentPath, self.PlayedPath, self.ActiveTab, self.IsPaused

	self:RemoveComponent()
	self:Clear()
	self.ModelPanel, self.ModelTree, self.ProblemLabel, self.Tree, self.PlayerControls = nil, nil, nil, nil, nil
	self.OptionsApplyTime = nil
	self.IsolatedMaterial = nil
	self.Modes = DEFAULT_MODES
	self.DebugInput = nil
	self.CurrentEntryName = entryName

	local success, entry = pcall( Photon2.Library.Components.GetInherited, Photon2.Library.Components, entryName )
	if ( not success ) then
		self.CurrentEntry = nil
		self:SetupProblem( errorText( entry ) )
		return
	end
	self.CurrentEntry = entry

	local titleLabel = vgui.Create( "DLabel", self )
	titleLabel:Dock( TOP )
	titleLabel:SetFont( "PhotonUI.Header")
	titleLabel:SetText( entry.Title or "(Untitled)" )

	local propertySheet = self:SetupTabs( entry )

	if ( entry.Model ) then
		self:SetupDivider( self:SetupModelPanel( entry ), propertySheet )
	else
		propertySheet:DockMargin( 0, 8, 0, 0 )
		propertySheet:Dock( FILL )
	end

	if ( isReload ) then
		self.IsRestoring = true
		if ( tab ) then propertySheet:SwitchToName( tab ) end
		if ( playedPath and ( not table.IsEmpty( playedPath ) ) ) then self.Tree:NavigateToPath( playedPath ) end
		if ( path and ( table.concat( path, "\n" ) ~= table.concat( playedPath or {}, "\n" ) ) ) then self.Tree:NavigateToPath( path ) end
		if ( isPaused ) then self.PlayerControls:DoPause() end
		self.IsRestoring = false
	end

	if ( not IsValid( self.ActiveComponent ) ) then self:RefreshComponent() end
end

-- Shown in place of an entry that can't be loaded.
function PANEL:SetupProblem( problem )
	local label = vgui.Create( "DLabel", self )
	label:Dock( FILL )
	label:SetWrap( true )
	label:SetContentAlignment( 7 )
	label:SetText( string.format( "%s could not be loaded.\n\n%s", tostring( self.CurrentEntryName ), problem ) )
end

-- Puts the model above the tabs, with a divider between them.
function PANEL:SetupDivider( modelPanel, propertySheet )
	local divider = vgui.Create( "DVerticalDivider", self )
	divider:Dock( FILL )
	divider:SetTopMin( 60 )
	divider:SetBottomMin( 120 )
	divider:SetTopHeight( 100 )
	divider:SetTop( modelPanel )
	divider:SetBottom( propertySheet )

	local constrain = divider.DoConstraints
	function divider:DoConstraints()
		-- The window doesn't have its size yet, and the saved height would be lost.
		if ( self:GetTall() < self:GetTopMin() + self:GetBottomMin() + self:GetDividerHeight() ) then return end
		constrain( self )
	end

	function divider.m_DragBar:Paint( w, h )
		local shade = ( self:IsHovered() or divider:GetDragging() ) and 200 or 120
		draw.RoundedBox( 2, w * 0.5 - 16, h * 0.5 - 1, 32, 3, Color( shade, shade, shade ) )
	end

	divider:SetCookieName( "photon2_component_preview" )
	self.Divider = divider
end

---@param entry PhotonLibraryComponent
---@return Panel
function PANEL:SetupModelPanel( entry )
	local this = self

	local modelPanel = vgui.Create( "Photon2UIComponentViewport", self )
	self.ModelPanel = modelPanel

	local problemLabel = vgui.Create( "DLabel", modelPanel )
	problemLabel:Dock( FILL )
	problemLabel:DockMargin( 8, 30, 32, 8 )
	problemLabel:SetWrap( true )
	problemLabel:SetContentAlignment( 7 )
	problemLabel:SetTextColor( Color( 255, 140, 120 ) )
	problemLabel:SetVisible( false )
	self.ProblemLabel = problemLabel

	local resetButton = vgui.Create( "EXDButton", modelPanel )
	resetButton:SetIcon( "camera-retake", true )
	resetButton:SetSize( 24, 22 )
	resetButton:SetTooltip( "Reset camera" )
	function resetButton:DoClick() this:ResetCamera() end

	local viewBar = vgui.Create( "DPanel", modelPanel )
	viewBar:SetPaintBackground( false )
	viewBar:SetPos( 4, 4 )
	for _, view in ipairs( Photon2.ComponentView.Views ) do
		local button = vgui.Create( "EXDButton", viewBar )
		button:Dock( LEFT )
		button:DockMargin( 0, 0, 2, 0 )
		button:SetText( view.Name )
		button:SizeToContentsX( 10 )
		button:SetTooltip( "Look at the " .. string.lower( view.Name ) )
		function button:DoClick() this:LookFrom( view ) end
	end

	function modelPanel:OnSizeChanged( w, h )
		resetButton:SetPos( w - 28, 4 )
		viewBar:SetSize( w - 36, 20 )
	end

	if ( self.Camera ) then
		modelPanel:SetView( self.Camera.Position, self.Camera.Angles, self.Camera.FOV )
	end

	return modelPanel
end

function PANEL:ResetCamera()
	local ent = self.ActiveComponent
	-- An automatic preview already has the middle of the component at the origin.
	local offset = IsValid( ent ) and ( not ent.Preview.IsAutomatic ) and ent.Preview.Position.z or 0
	local height = 20 + offset
	self.ModelPanel:SetView( Vector( -60, 0, height ), Angle( height, 0, 0 ), 60 )
end

---@param view { Name: string, Angles: Angle } One of Photon2.ComponentView.Views.
function PANEL:LookFrom( view )
	local ent = self.ActiveComponent
	if ( not IsValid( ent ) ) then return end
	local width, height = self.ModelPanel:GetSize()
	local position, angles = Photon2.ComponentView.GetCamera( ent, ent.Preview, view.Angles, 60, width / math.max( height, 1 ) )
	self.ModelPanel:SetView( position, angles, 60 )
end

---@param entry PhotonLibraryComponent
---@return Panel
function PANEL:SetupTabs( entry )
	local this = self

	local propertySheet = vgui.Create( "DPropertySheet", self )
	propertySheet:DockPadding( 0, 0, 0, 0 )

	local overviewTab = vgui.Create( "DPanel", propertySheet )
	overviewTab:SetPaintBackground( false )
	propertySheet:AddSheet( "Component", overviewTab )
	self:SetupComponentTab( overviewTab, entry )

	local modelTab = vgui.Create( "DPanel", propertySheet )
	modelTab:DockMargin( -4, -4, 0, 0 )
	modelTab:SetPaintBackground( false )
	propertySheet:AddSheet( "Model", modelTab )
	self:SetupModelTab( modelTab, entry )

	local viewTab = vgui.Create( "DScrollPanel", propertySheet )
	propertySheet:AddSheet( "View", viewTab )
	self:SetupViewTab( viewTab )

	function propertySheet:OnActiveTabChanged( oldTab, newTab )
		this.ActiveTab = newTab:GetText()
		if ( newTab:GetPanel() ~= modelTab ) then
			this.IsolatedMaterial = nil
			this:ApplyMaterialIsolation()
		end
		this:ApplyModes()
	end

	return propertySheet
end

function PANEL:SetupViewTab( viewTab )
	local function addOption( label, conVar )
		local option = vgui.Create( "DCheckBoxLabel", viewTab )
		option:SetText( label )
		option:Dock( TOP )
		option:DockMargin( 0, 0, 0, 6 )
		option:SetConVar( conVar )
	end
	addOption( "Display Element Overlay", "ph2_preview_debug_overlay" )
	addOption( "Display Bloom", "ph2_preview_bloom" )
end

---@param entry PhotonLibraryComponent
function PANEL:SetupModelTab( modelTab, entry )
	local this = self

	local title = vgui.Create( "Photon2UICopyInfoTitle", modelTab )
	title:Dock( TOP )
	title:DockMargin( 0, 0, 0, 4)
	if ( entry.Model ) then
		title:SetEntry( entry.Model, ( entry.Credits or {} ).Model or "Unknown", "model name", true )
	else
		title:SetEntry( "(No model)", "", "model name", false )
	end

	local tree = vgui.Create( "Photon2UIModelPreviewTree", modelTab )
	tree:Dock( FILL )
	self.ModelTree = tree

	function tree:OnHighlightMaterial( index )
		if ( IsValid( this.ActiveComponent ) ) then this.ActiveComponent:SoftHighlightSubMaterial( index ) end
	end

	function tree:OnHighlightMaterialClear()
		this:ApplyMaterialIsolation()
	end

	-- Selecting the isolated material again shows the whole model.
	function tree:OnIsolateMaterial( index )
		this.IsolatedMaterial = ( this.IsolatedMaterial ~= index ) and index or nil
		this:ApplyMaterialIsolation()
	end

	function tree:OnBodyGroupSelected( bodyGroup, option )
		this.BodyGroups[bodyGroup] = option
		this:ApplyBodyGroups()
	end
end

---@param entry PhotonLibraryComponent
function PANEL:SetupComponentTab( overviewTab, entry )
	local this = self
	local entryName = self.CurrentEntryName --[[@as string]]

	local sequencePlayer = vgui.Create( "Photon2UISequencePlayerControls", overviewTab )
	sequencePlayer:Dock( BOTTOM )
	sequencePlayer:DockMargin( 0, 4, 0, 0 )
	sequencePlayer:DockPadding( 4, 0, 4, 0 )
	if ( self.FrameDuration ) then sequencePlayer:SetFrameDuration( self.FrameDuration ) end
	self.PlayerControls = sequencePlayer

	local function setPaused( pause )
		this.IsPaused = pause
		if ( IsValid( this.ActiveComponent ) ) then this.ActiveComponent:SetPaused( pause ) end
	end

	function sequencePlayer:OnPause() setPaused( true ) end
	function sequencePlayer:OnPlay() setPaused( false ) end

	function sequencePlayer:OnForwardOne()
		if ( IsValid( this.ActiveComponent ) ) then this.ActiveComponent:IndependentFrameTick( true ) end
	end

	function sequencePlayer:OnBackOne()
		if ( IsValid( this.ActiveComponent ) ) then this.ActiveComponent:IndependentFrameTick( true, -1 ) end
	end

	function sequencePlayer:OnFrameSliderChange( value )
		if ( IsValid( this.ActiveComponent ) ) then this.ActiveComponent:SetFrameIndex( value - 1 ) end
	end

	function sequencePlayer:OnFrameDurationChange( value )
		this.FrameDuration = value
		if ( IsValid( this.ActiveComponent ) ) then this.ActiveComponent.ManualFrameDuration = value end
	end

	local optionEditor = vgui.Create( "Photon2UIComponentOptionEditor", overviewTab )
	optionEditor:Dock( BOTTOM )
	optionEditor:DockMargin( 0, 4, 0, 0 )
	optionEditor:SetVisible( false )
	self.OptionEditor = optionEditor

	function optionEditor:OnValuesChanged( name, values )
		this.EditedOptions[name] = values
		-- An option may set a body group that was changed by hand.
		this.BodyGroups = {}
		this.OptionsApplyTime = RealTime() + OPTION_DELAY
	end

	function optionEditor:OnReset( name )
		self:OnValuesChanged( name, nil )
		self:SetValues( ( entry.Options or {} )[name] )
	end

	local tree = vgui.Create( "Photon2UIComponentPreviewTree", overviewTab )
	self.Tree = tree
	tree:Dock( FILL )

	function tree:OnNodeSelected( node )
		this.CurrentPath = self:GetPath( node )
		if ( optionEditor:IsVisible() ) then
			optionEditor:SetVisible( false )
			overviewTab:InvalidateLayout()
		end
	end

	local componentInfoPanel = vgui.Create( "DPanel", overviewTab )
	componentInfoPanel:Dock( TOP )
	componentInfoPanel:SetHeight( 48 )
	componentInfoPanel:DockMargin( 0, 0, 0, 4 )
	componentInfoPanel:DockPadding( 8, 4, 8, 4 )
	componentInfoPanel:SetCursor( "hand" )

	local nameLabel = vgui.Create( "DLabel", componentInfoPanel )
	nameLabel:Dock( TOP )
	nameLabel:SetFont( "PhotonUI.Mono" )
	nameLabel:SetText( entryName )

	local authorLabel = vgui.Create( "DLabel", componentInfoPanel )
	authorLabel:Dock( TOP )
	local function setAuthorLabelText()
		local author = entry.Author or "Unknown"
		if ( istable( author ) ) then author = table.concat( author, ", " ) end
		local authorText = "Author: " .. tostring( author )
		for credit, name in SortedPairs( entry.Credits or {} ) do
			authorText = authorText .. " | " .. tostring( credit ) .. ": " .. tostring( name )
		end
		authorLabel:SetText( authorText )
	end
	setAuthorLabelText()

	function componentInfoPanel:OnCursorEntered()
		authorLabel:SetText( "Click to copy component name..." )
	end
	
	function componentInfoPanel:OnCursorExited()
		setAuthorLabelText()
	end
	
	function componentInfoPanel:OnMousePressed( keyCode )
		if ( keyCode == MOUSE_LEFT ) then
			authorLabel:SetText( "" )
			SetClipboardText( entryName )
		end
	end

	function componentInfoPanel:OnMouseReleased( keyCode )
		if ( keyCode == MOUSE_LEFT ) then
			authorLabel:SetText( "Copied." )
		end
	end

	function tree:OnSequenceSelected( segmentName, sequenceName )
		local sequences = ( ( entry.Segments or {} )[segmentName] or {} ).Sequences or {}
		-- An input may add a phase to the name, such as "FLASH:180".
		local sequence = sequences[sequenceName] or sequences[Photon2.Util.ParseSequenceName( tostring( sequenceName ) )]
		if ( istable( sequence ) ) then
			this.PlayerControls:SetSequence( sequence )
		else
			this.PlayerControls:SetSliderVisible( false )
		end
		this.PlayerControls:DoPlay()
		-- In a table, as the name may also be a number.
		this:PlayDebugInput( { [segmentName] = { sequenceName } } )
	end

	function tree:OnPatternSelected( patternName )
		this.PlayerControls:SetSliderVisible( false )
		this.PlayerControls:DoPlay()
		this:PlayDebugInput( patternName )
	end

	function tree:OnModeSelected( channel, mode )
		this.PlayerControls:SetSliderVisible( false )
		this:Play( { [channel] = mode } )
	end

	function tree:OnElementGroupSelected( groupName )
		this.PlayerControls:SetSliderVisible( false )
		this:PlayDebugInput( { ["#DEBUG"] = "ON" }, {
			["#DEBUG"] = {
				Frames = { [1] = groupName },
				Sequences = { ["ON"] = { 1 } }
			}
		} )
	end

	function tree:OnOptionSelected( optionName, argumentIndex )
		local values = ( entry.Options or {} )[optionName]
		local edited = this.EditedOptions[optionName]
		if ( edited ~= nil ) then values = edited or nil end
		optionEditor:SetOption( optionName, entry.DefineOptions[optionName], values )
		optionEditor:SetVisible( true )
		overviewTab:InvalidateLayout()
		-- Not after a reload, as the cursor may be in another window.
		if ( not this.IsRestoring ) then optionEditor:FocusArgument( argumentIndex or 1 ) end
	end

	tree:SetComponent( entry )
end

--[[

	Component Viewport: the model, with its lights

--]]

---@class Photon2UIComponentViewport : DAdjustableModelPanel
---@field Entity PhotonLightingComponent
---@field IsPlaced? boolean The camera has been placed.
local VIEWPORT = {}

local function IsKeyBindDown( cmd )
	for keyCode = 1, BUTTON_CODE_LAST do
		if ( input.LookupKeyBinding( keyCode ) == cmd and input.IsKeyDown( keyCode ) ) then
			return true
		end
	end

	return false
end

function VIEWPORT:SetView( position, angles, fov )
	self:SetCamPos( position )
	self:SetLookAng( angles )
	self:SetFOV( fov )
	self.IsPlaced = true
end

function VIEWPORT:OnMousePressed( mouseCode )
	self.BaseClass.OnMousePressed( self, mouseCode )
	local ent = self.Entity
	-- Orbit the point ahead of the camera that is closest to the component's middle.
	if ( ( not self.OrbitPoint ) or ( not IsValid( ent ) ) or ( not ent.ViewMins ) ) then return end
	local forward = self.aLookAngle:Forward()
	local distance = ( Photon2.ComponentView.GetCenter( ent, ent.Preview ) - self.vCamPos ):Dot( forward )
	if ( distance <= 0 ) then return end
	self.OrbitPoint = self.vCamPos + forward * distance
	self.OrbitDistance = distance
end

function VIEWPORT:FirstPersonControls()

	local x, y = self:CaptureMouse()
	
	local scale = self:GetFOV() / 180
	x = x * -0.5 * scale
	y = y * 0.5 * scale

	if ( self.MouseKey == MOUSE_LEFT ) then

		if ( input.IsShiftDown() ) then y = 0 end

		self.aLookAngle = self.aLookAngle + Angle( y * 1, x * 1, 0 )

		self.vCamPos = self.OrbitPoint - self.aLookAngle:Forward() * self.OrbitDistance

		return
	end
	-- Look around
	self.aLookAngle = self.aLookAngle + Angle( y, x, 0 )
	self.aLookAngle.p = math.Clamp( self.aLookAngle.p, -90, 90 )

	local Movement = vector_origin

	if ( IsKeyBindDown( "+forward" ) or input.IsKeyDown( KEY_UP ) ) then
		Movement = Movement + self.aLookAngle:Forward()
	end

	if ( IsKeyBindDown( "+back" ) or input.IsKeyDown( KEY_DOWN ) ) then
		Movement = Movement - self.aLookAngle:Forward()
	end

	if ( IsKeyBindDown( "+moveleft" ) or input.IsKeyDown( KEY_LEFT ) ) then
		Movement = Movement - self.aLookAngle:Right()
	end

	if ( IsKeyBindDown( "+moveright" ) or input.IsKeyDown( KEY_RIGHT ) ) then
		Movement = Movement + self.aLookAngle:Right()
	end

	if ( IsKeyBindDown( "+jump" ) or input.IsKeyDown( KEY_SPACE ) ) then
		Movement = Movement + vector_up
	end

	if ( IsKeyBindDown( "+duck" ) or input.IsKeyDown( KEY_LCONTROL ) ) then
		Movement = Movement - vector_up
	end

	local speed = 0.5
	if ( input.IsShiftDown() ) then speed = 4.0 end

	self.vCamPos = self.vCamPos + Movement * speed
end

-- Finds where to draw each element's number. Call inside the panel's camera.
---@param elements PhotonElement[]
---@param scaleX number The panel's size over the screen's.
---@param scaleY number
---@return PhotonElement[] visible
local function placeIndicators( elements, scaleX, scaleY )
	local visible = {}
	for i = 1, #elements do
		local element = elements[i]
		local position = element:CheckBodyGroupRequirements() and element:GetIndicatorPosition()
		local screen = position and position:ToScreen()
		if ( screen and screen.visible ) then
			-- ToScreen() returns a position on the whole screen, whatever part the camera draws to.
			local x, y = screen.x * scaleX, screen.y * scaleY
			-- Numbers that overlap are moved down, by two lines at most.
			local lowest = y + 26
			for _, other in ipairs( visible ) do
				local taken = other.ScreenPosition
				if ( ( math.abs( taken.x - x ) < 15 ) and ( math.abs( taken.y - y ) < 13 ) ) then y = math.min( taken.y + 13, lowest ) end
			end
			element.ScreenPosition = { x = x, y = y }
			visible[#visible + 1] = element
		end
	end
	return visible
end

function VIEWPORT:Paint( w, h )
	local ent = self.Entity
	local drawBloom = displayBloomConVar:GetBool()

	if ( drawBloom ) then
		-- Bloom hardly shows over a light background.
		surface.SetDrawColor( 24, 25, 28 )
		surface.DrawRect( 0, 0, w, h )
	end
	if ( not IsValid( ent ) ) then return end

	local x, y = self:LocalToScreen( 0, 0 )
	local screenWidth, screenHeight = ScrW(), ScrH()
	local isClipped, left, top, right, bottom = surface.GetScissorRect()
	if ( not isClipped ) then left, top, right, bottom = x, y, x + w, y + h end

	---@type PhotonPreviewView
	local view = {
		Entity = ent,
		Origin = self.vCamPos, Angles = self.aLookAngle, FOV = self.fFOV,
		X = x, Y = y, W = w, H = h,
		ZNear = 5, ZFar = self.FarZ,
		ScreenWidth = screenWidth, ScreenHeight = screenHeight,
		Clip = { left, top, right, bottom },
	}
	ent.PreviewEyePosition = self.vCamPos
	ent:SetPos( ent.Preview.Position )
	ent:SetAngles( ent.Preview.Angles )

	local indicators

	Photon2.Render.StartCamera( view )
		render.ClearDepth( false )
		render.SetScissorRect( left, top, right, bottom, true )

		render.SuppressEngineLighting( true )
		render.SetLightingOrigin( ent:GetPos() )
		render.ResetModelLighting( self.colAmbientLight.r / 255, self.colAmbientLight.g / 255, self.colAmbientLight.b / 255 )
		render.SetColorModulation( self.colColor.r / 255, self.colColor.g / 255, self.colColor.b / 255 )
		render.SetBlend( ( self:GetAlpha() / 255 ) * ( self.colColor.a / 255 ) )
		for i = 0, 5 do
			local color = self.DirectionalLight[i]
			if ( color ) then render.SetModelLighting( i, color.r / 255, color.g / 255, color.b / 255 ) end
		end

		ent:SetupBones()
		ent:DrawModel( DRAW_OPAQUE )
		Photon2.RenderLightMesh.DrawLights( view )
		-- The panel's scissor rectangle would also cut the copy.
		render.SetScissorRect( 0, 0, 0, 0, false )
		Photon2.Render.UpdateRefractTexture( view )
		render.SetScissorRect( left, top, right, bottom, true )
		ent:DrawModel( DRAW_TRANSLUCENT )
		Photon2.RenderLight2D.Render( view )

		render.SetScissorRect( 0, 0, 0, 0, false )
		render.SuppressEngineLighting( false )

		if ( displayElementDebugConVar:GetBool() ) then
			indicators = placeIndicators( ent.Elements, w / screenWidth, h / screenHeight )
		end
	cam.End3D()

	if ( drawBloom ) then Photon2.RenderBloom.Draw( view ) end

	-- Vector:ToScreen() uses the last 3D camera, so the player's is set again.
	cam.Start3D()
	cam.End3D()

	self.LastPaint = RealTime()

	for _, element in ipairs( indicators or {} ) do element:DrawDebug() end
end

--[[

	Component Option Editor

--]]

---@class Photon2UIComponentOptionEditor : Panel
---@field OptionName string
---@field Fields { Read: (fun(): any), Write: fun( value: any ), Control: Panel }[]
local OPTIONS = {}

local OPTION_ROW_HEIGHT = 24
local OPTION_MAX_LIST_HEIGHT = 120

-- Called when an argument changes, with all of their values, or false if none is set.
---@param name string
---@param values any[] | false
function OPTIONS:OnValuesChanged( name, values ) end

---@param name string
function OPTIONS:OnReset( name ) end

function OPTIONS:Init()
	self:DockPadding( 8, 4, 8, 6 )
	self.Fields = {}
end

-- The controls for each type of argument. Each returns the control, a function that reads its value
-- and one that sets it, and calls onChange when the user changes it.
local argumentControls = {}

function argumentControls.number( parent, onChange )
	local control = vgui.Create( "EXDNumberWang", parent )
	control:SetMinMax( nil, nil )
	control:SetText( "" )
	function control:OnValueChanged() onChange() end
	return control, function() return tonumber( control:GetText() ) end, function( value ) control:SetText( tostring( value or "" ) ) end
end

function argumentControls.string( parent, onChange )
	local control = vgui.Create( "EXDTextEntry", parent )
	control.OnChange = onChange
	return control, function()
		local text = control:GetText()
		return ( text ~= "" ) and text or nil
	end, function( value ) control:SetText( tostring( value or "" ) ) end
end

function argumentControls.boolean( parent, onChange )
	local control = vgui.Create( "DComboBox", parent )
	control:SetSortItems( false )
	local choices = { { "Not set", nil }, { "true", true }, { "false", false } }
	for _, choice in ipairs( choices ) do control:AddChoice( choice[1] ) end
	local current
	function control:OnSelect( index )
		current = choices[index][2]
		onChange()
	end
	return control, function() return current end, function( value )
		current = value
		control:SetText( ( value == nil ) and "Not set" or tostring( value ) )
	end
end

---@param name string
---@param option PhotonLibraryComponentOptionDefinition
---@param values any The option's value as in a component's Options. Nil if it is not set.
function OPTIONS:SetOption( name, option, values )
	self:Clear()
	self.OptionName = name
	self.Fields = {}
	local arguments = istable( option ) and option.Arguments or {}

	local header = vgui.Create( "DPanel", self )
	header:SetPaintBackground( false )
	header:Dock( TOP )
	header:SetTall( 22 )

	local resetButton = vgui.Create( "EXDButton", header )
	resetButton:Dock( RIGHT )
	resetButton:SetWide( 48 )
	resetButton:SetText( "Reset" )
	resetButton:SetTooltip( "Go back to the component's own value" )
	resetButton.DoClick = function() self:OnReset( name ) end

	local title = vgui.Create( "DLabel", header )
	title:Dock( FILL )
	title:SetFont( "PhotonUI.Mono" )
	title:SetText( name )

	local description = istable( option ) and option.Description
	if ( #arguments == 0 ) then description = ( description and ( description .. "\n" ) or "" ) .. "This option has no arguments." end
	if ( description ) then
		local label = vgui.Create( "DLabel", self )
		label:Dock( TOP )
		label:DockMargin( 0, 0, 0, 4 )
		label:SetWrap( true )
		label:SetAutoStretchVertical( true )
		label:SetText( description )
	end

	local list = vgui.Create( "DScrollPanel", self )
	list:Dock( TOP )
	list:SetTall( math.min( #arguments * OPTION_ROW_HEIGHT, OPTION_MAX_LIST_HEIGHT ) )
	self.List = list

	for index, argument in ipairs( arguments ) do
		local row = vgui.Create( "DPanel", list )
		row:SetPaintBackground( false )
		row:Dock( TOP )
		row:DockPadding( 0, 1, 4, 1 )
		row:SetTall( OPTION_ROW_HEIGHT )

		local label = vgui.Create( "DLabel", row )
		label:Dock( LEFT )
		label:SetWide( 88 )
		label:SetText( tostring( argument[1] ) )
		label:SetTooltip( string.format( "%s (%s)", tostring( argument[1] ), tostring( argument[2] ) ) )

		local create = argumentControls[argument[2]] or argumentControls.string
		local field = {}
		field.Control, field.Read, field.Write = create( row, function() self:OnFieldChanged( field ) end )
		field.Control:Dock( FILL )
		-- A field that is removed while in use doesn't report that it lost focus.
		function field.Control:OnRemove() hook.Run( "OnTextEntryLoseFocus", self ) end
		self.Fields[index] = field
	end

	self:SetValues( values )
end

---@param values any As in SetOption.
function OPTIONS:SetValues( values )
	if ( not istable( values ) ) then values = { values } end
	self.IsFilling = true
	for index, field in ipairs( self.Fields ) do
		local value = values[index]
		-- An option may also take a table, which has no control. It is kept until a value is entered.
		field.Kept = nil
		if ( istable( value ) ) then field.Kept, value = value, nil end
		field.Write( value )
		if ( field.Control.SetPlaceholderText ) then
			field.Control:SetPlaceholderText( field.Kept and "(table)" or "Not set" )
		end
	end
	self.IsFilling = false
end

function OPTIONS:OnFieldChanged( field )
	if ( self.IsFilling ) then return end
	field.Kept = nil
	local values = {}
	for index, other in ipairs( self.Fields ) do
		if ( other.Kept ) then values[index] = other.Kept else values[index] = other.Read() end
	end
	self:OnValuesChanged( self.OptionName, ( next( values ) ~= nil ) and values or false )
end

---@param index integer
function OPTIONS:FocusArgument( index )
	local field = self.Fields[index]
	if ( not field ) then return end
	self.List:ScrollToChild( field.Control:GetParent() )
	if ( not field.Control.OnGetFocus ) then return end
	field.Control:OnGetFocus()
	field.Control:RequestFocus()
	field.Control:SelectAllText()
end

function OPTIONS:PerformLayout()
	local _, height = self:ChildrenSize()
	self:SetTall( height + 6 )
end


--[[

	Sequence Player Controls

--]]

local PLAYER = {
	AllowAutoRefresh = true
}

local timingOptions = {
	{ Label = "1/60s",	Value = 1/60 },
	{ Label = "1/48s",	Value = 1/48 },
	{ Label = "1/40s",	Value = 1/40 },
	{ Label = "1/32s",	Value = 1/32 },
	{ Label = "1/24s",	Value = 1/24 },
	{ Label = "1/10s",	Value = 1/10 },
	{ Label = "1/2s",	Value = 1/2  },
	{ Label = "1s",  	Value = 1    },
}

function PLAYER:OnFrameDurationChange( new ) end

function PLAYER:SetSequence( sequence )
	self.CurrentSequence = sequence
	self:SetSequenceLength( #sequence )
	self:SetSliderVisible( true )
end

---@param duration number One of timingOptions.
function PLAYER:SetFrameDuration( duration )
	self.CurrentFrameDuration = duration
	for _, option in ipairs( timingOptions ) do
		if ( option.Value == duration ) then self.FrameRateOption:SetText( option.Label ) end
	end
end

function PLAYER:Show()
	self:SetVisible( true )
	self:InvalidateParent()
end

function PLAYER:Hide()
	self:SetVisible( false )
	self:InvalidateParent()
end

function PLAYER:SetFrameIndex( index )
	self.Slider.Suppress = true
	self.Slider:SetValue( ( index % self.Slider:GetMax() ) + 1 )
	self.Slider.Suppress = false
end

function PLAYER:OnPause() end

function PLAYER:OnPlay() end

function PLAYER:OnFrameSliderChange( value ) end

function PLAYER:OnForwardOne() end
function PLAYER:OnBackOne() end

function PLAYER:DoPause()
	self.IsPaused = true
	self.PlayButton:SetIcon( "play" )
	self:OnPause()
end

function PLAYER:DoPlay()
	self.IsPaused = false
	self.PlayButton:SetIcon( "pause" )
	self:OnPlay()
end

function PLAYER:DoForwardOne()
	self:DoPause()
	self:SetFrameIndex( self.Slider:GetValue() )
	self:OnForwardOne()
end

function PLAYER:DoBackOne()
	self:DoPause()
	-- This needs to be -2 to work properly because
	-- it's not worth figuring out what's actually happening
	self:SetFrameIndex( self.Slider:GetValue() - 2 )
	self:OnBackOne()
end

-- Sets label of the current *actual* frame.
function PLAYER:SetRealFrame( frame )
	self.RealFrameLabel:SetText( "=[" .. tostring( frame ) .. "]" )
end

-- Sets the current frame index of the sequence.
function PLAYER:SetSequenceFrame( frame )
	self.Slider.Suppress = true
	self.Slider:SetValue( frame )
	self.Slider.Suppress = false
end

function PLAYER:SetSequenceLength( length )
	self.Slider:SetMax( length )
	self.Slider:SetValue( 1 )
end

function PLAYER:SetSliderVisible( visible )
	if ( visible ) then
		self.Slider:SetVisible( true )
		self.RealFrameLabel:SetVisible( true )
		self:SetHeight( 64 )
	else
		self.RealFrameLabel:SetVisible( false )
		self.Slider:SetVisible( false )
		self:SetHeight( 40 )
	end
end



function PLAYER:Init()
	self:Clear()
	
	self:SetHeight( 40 )
	
	local this = self
	self.IsPaused = false

	local sequencePlayer = self

	local slider = vgui.Create( "DNumSlider", sequencePlayer )
	slider:Dock( TOP )
	slider:SetHeight( 24 )
	slider:SetDecimals( 0 )
	slider:SetMax( 1 )
	slider:SetMin( 1 )
	slider:SetDefaultValue( 1 )
	slider.Label:SetVisible( false )
	slider:DockPadding( 0, 0, 0, 0 )
	slider.TextArea:SetWide( 26 )
	slider:SetVisible( false )
	self.Slider = slider

	function slider:OnValueChanged( value )
		value = math.floor( value ) 
		if ( this.LastValue == value ) then return end
		if ( this.CurrentSequence ) then this:SetRealFrame( this.CurrentSequence[value] ) end
		if ( slider.Suppress ) then return end
		this:OnFrameSliderChange( value )
		this.LastValue = value
	end

	local playerControls = vgui.Create( "DPanel", sequencePlayer )
	playerControls:Dock( FILL )
	playerControls:SetPaintBackground( false ) 

	local playButton = vgui.Create( "EXDButton", playerControls )
	playButton:SetIcon( "pause", true )
	playButton:SetSize( 48, 28 )
	playButton:AlignLeft( 2 )
	playButton:AlignTop( 6 )

	self.PlayButton = playButton

	function playButton:OnReleased()
		if ( self.Wait ) then 
			self.Wait = false
			self:SetIcon( "play" )
			return
		end
		if ( not this.IsPaused ) then return end
		this:DoPlay()
		self.Wait = false
	end

	function playButton:OnDepressed()
		if ( this.IsPaused ) then return end
		this.IsPaused = true
		this:OnPause()
		self.Wait = true
	end

	local stepBackButton = vgui.Create( "EXDButton", playerControls )
	stepBackButton:SetIcon( "skip-previous", true )
	stepBackButton:SetSize( 32, 28 )
	stepBackButton:MoveRightOf( playButton, 4 )
	stepBackButton:AlignTop( 6 )

	function stepBackButton:OnDepressed() this:DoBackOne() end

	local stepForwardButton = vgui.Create( "EXDButton", playerControls )
	stepForwardButton:SetIcon( "skip-next", true )
	stepForwardButton:SetSize( 32, 28 )
	stepForwardButton:MoveRightOf( stepBackButton, 4 )
	stepForwardButton:AlignTop( 6 )
	
	function stepForwardButton:OnDepressed() this:DoForwardOne() end

	local frameRateOption = vgui.Create( "DComboBox", playerControls )
	frameRateOption:SetSize( 56, 28 )
	frameRateOption:MoveRightOf( stepForwardButton, 4 )
	frameRateOption:AlignTop( 6 )
	frameRateOption:SetSortItems( false )
	frameRateOption:SetValue( "1/24s" )
	self.CurrentFrameDuration = 1/24
	self.FrameRateOption = frameRateOption
	for i, value in ipairs( timingOptions ) do
		frameRateOption:AddChoice( value.Label, value )
	end

	function frameRateOption:OnSelect( index, value, data )
		this.CurrentFrameDuration = data.Value
		this:OnFrameDurationChange( data.Value )
	end

	local currentFrame = vgui.Create( "DLabel", playerControls )
	currentFrame:Dock( RIGHT )
	currentFrame:SetWide( 48 )
	currentFrame:SetText( "= [99]" )
	currentFrame:SetContentAlignment( 5 )
	currentFrame:SetFont( "PhotonUI.Mono" )
	currentFrame:SetVisible( false )
	self.RealFrameLabel = currentFrame
end

function PLAYER:PostAutoRefresh()
	-- print("post auto")
	-- self:Init()
end


--[[

	Component Preview Tree

--]]

local TREE = {}

function TREE:OnPatternSelected( patternName ) end

function TREE:OnSequenceSelected( segmentName, sequenceName ) end

function TREE:OnModeSegmentSelected( segmentName ) end

function TREE:OnModeSelected( channelName, modeName ) end

function TREE:OnModeDeselected() end

function TREE:OnElementGroupSelected( groupName ) end

---@param optionName string
---@param argumentIndex? integer The argument selected, if one was.
function TREE:OnOptionSelected( optionName, argumentIndex ) end

function TREE:BuildStateSlotsSignature( states )
	local signature = "[STATES]"
	for i, state in ipairs( states ) do
		signature = signature .. "(" .. tostring( i ) .. "=" .. tostring( state ) .. ")"
	end
	signature = signature .. "[/STATES]"
end

function TREE:UpdateStateSlots( states )
	local slotsNode = self.SlotsNode or self:AddNode( "State Slots", "numeric", true )
	for i, state in ipairs( states ) do
		local stateNode = slotsNode:AddNode( state, numberIcon( i, "-outline" ) )
	end
	self.SlotsNode = slotsNode
end

function TREE:UpdateInputs( inputs )
	local this = self
	local signature = ""
	local inputsNode = self.InputsNode or self:AddNode( "Inputs", "power-plug", true )
	for channelName, modes in SortedPairs( inputs ) do
		signature = signature .. "[" .. tostring( signature ) .. "]"
		local channelNode = inputsNode:AddNode( channelName, "ray-vertex", true )
		for modeName, sequences in SortedPairs( modes ) do
			signature = signature .. "(" .. tostring( modeName ) .. ")"
			local modeNode = channelNode:AddNode( modeName, "chevron-right-circle-outline" )
			function modeNode:OnNodeSelected()
				this:OnNodeSelected( self )
				this:OnModeSelected( channelName, modeName )
			end

			local function addPattern( patternName )
				local patternNode = modeNode:AddNode( patternName, "play-box" )
				function patternNode:OnNodeSelected()
					this:OnNodeSelected( self )
					this:OnPatternSelected( patternName )
				end
			end

			if ( istable( sequences ) ) then
				for segmentName, sequence in SortedPairs( sequences ) do
					-- Either is a name, or a table with the name and an order.
					if ( isnumber( segmentName ) ) then
						addPattern( istable( sequence ) and ( sequence.Pattern or sequence[1] ) or sequence )
						continue
					end
					local sequenceName = istable( sequence ) and ( sequence[1] or sequence.Name ) or sequence
					local sequenceNode = modeNode:AddNode( string.format("%s/%s", segmentName, sequenceName), "filmstrip" )
					function sequenceNode:OnNodeSelected()
						this:OnNodeSelected( self )
						this:OnSequenceSelected( segmentName, sequenceName)
					end
				end
			elseif( isstring( sequences ) ) then
				addPattern( sequences )
			end
		end
	end
	this.InputsNode = inputsNode
end

function TREE:UpdateElementGroups( elementGroups )
	local this = self
	local groupsNode = self.GroupsNode or self:AddNode( "Element Groups", "folder", true )
	for groupName, elements in SortedPairs( elementGroups ) do
		local groupNode = groupsNode:AddNode( groupName, "folder" )
		function groupNode:OnNodeSelected()
			this:OnNodeSelected( self )
			this:OnElementGroupSelected( groupName )
		end
		for i, element in ipairs( elements ) do
			local elementNode = groupNode:AddNode( element, "cube-outline" )
		end
	end
	self.GroupsNode = groupsNode
end

function TREE:UpdatePatterns( patterns )
	local this = self
	local patternsNode = self.PatternsNode or self:AddNode( "Patterns", "animation-play", true )
	for patternName, sequences in SortedPairs( patterns ) do
		local patternNode = patternsNode:AddNode( patternName, "play-box" )
		for i, sequence in ipairs( sequences or {} ) do
			local sequenceNode = patternNode:AddNode( string.format("%s/%s", sequence[1], sequence[2] ), "filmstrip" )
			function sequenceNode:OnNodeSelected()
				this:OnNodeSelected( self )
				this:OnSequenceSelected( sequence[1], sequence[2] )
			end
		end
		function patternNode:OnNodeSelected()
			this:OnNodeSelected( self )
			this:OnPatternSelected( patternName )
		end
	end
	self.PatternsNode = patternsNode
end

function TREE:UpdateSegments( segments )
	local this = self
	local segmentsNode = self.SegmentsNode or self:AddNode( "Sequences", "movie-roll", true )
	for segmentName, segment in SortedPairs( segments ) do
		local segmentNode = segmentsNode:AddNode( segmentName, "film", true )
		for sequenceName, sequence in SortedPairs( segment.Sequences or {} ) do
			local sequenceNode = segmentNode:AddNode( sequenceName, "filmstrip")
			function sequenceNode:OnNodeSelected()
				this:OnNodeSelected( self )
				this:OnSequenceSelected( segmentName, sequenceName )
			end
		end
	end
	self.SegmentsNode = segmentsNode
end

function TREE:UpdateDefinedOptions( options )
	local this = self
	local optionsNode = self.OptionsNode or self:AddNode( "Options", "xml", true )
	for optionName, option in SortedPairs( options ) do
		if ( not istable( option ) ) then option = { option } end
		local optionNode = optionsNode:AddNode( optionName, "wrench" )
		function optionNode:OnNodeSelected()
			this:OnNodeSelected( self )
			this:OnOptionSelected( optionName )
		end
		for argIndex, argData in ipairs( option.Arguments or {} ) do
			local argNode = optionNode:AddNode( string.format( "%s (%s)", argData[1], argData[2] ), numberIcon( argIndex ) )
			function argNode:OnNodeSelected()
				this:OnNodeSelected( self )
				this:OnOptionSelected( optionName, argIndex )
			end
		end
	end
	self.OptionsNode = optionsNode
end

function TREE:SetComponent( component )
	self:Clear()
	self.SlotsNode, self.InputsNode, self.PatternsNode, self.SegmentsNode, self.GroupsNode, self.OptionsNode = nil, nil, nil, nil, nil, nil
	if ( component.States ) then self:UpdateStateSlots( component.States ) end
	if ( component.Inputs ) then self:UpdateInputs( component.Inputs ) end
	if ( component.Patterns ) then self:UpdatePatterns( component.Patterns ) end
	if ( component.Segments ) then self:UpdateSegments( component.Segments ) end
	if ( component.ElementGroups ) then self:UpdateElementGroups( component.ElementGroups ) end
	-- use .DefineOptions (not DEFINED) because the component is not compiled at this stage
	if ( component.DefineOptions ) then self:UpdateDefinedOptions( component.DefineOptions ) end
end

function TREE:Init()
	self:SetLineHeight( 22 )
end

function TREE:GetPath( node )
	local path = {}
	local current = node
	while ( IsValid( current ) ) do
		if ( current:IsRootNode() ) then break end
		path[#path+1] = current:GetText()
		current = current:GetParentNode()
	end
	return path
end

function TREE:OnNodeSelected( node )
	self.CurrentPath = self:GetPath( node )
end

local function findChildNodeByName( node, name )
	for i, child in ipairs( node:GetChildNodes() ) do
		if ( child:GetText() == name ) then
			return child
		end
	end
end

function TREE:NavigateToPath( path )
	local current = self:Root()
	for i = #path, 1, -1 do
		local next = findChildNodeByName( current, path[i] )
		if ( not IsValid( next ) ) then break end
		current = next
	end
	if ( current == self:Root() ) then return current end
	current:ExpandTo( true )
	self:SetSelectedItem( current )
	self:ScrollToChild( current )
	return current
end

---@class Photon2UICopyInfoTitle : Panel
local TITLE = {}

function TITLE:SetEntry( title, subTitle, descriptor, enabled )
	self.TitleText = title
	self.SubTitleText = subTitle
	self.SubTitleLabel:SetText( subTitle )
	self.Enabled = enabled
	self.Descriptor = descriptor
	self.TitleLabel:SetText( title )
	if ( enabled ) then
		self:SetCursor( "hand" )
	else
		self:SetCursor( "no" )
	end
end

function TITLE:Init()
	self:SetCursor( "hand" )
	self:SetHeight( 48 )
	self:DockPadding( 8, 4, 8, 4 )

	local titleLabel = vgui.Create( "DLabel", self )
	titleLabel:Dock( TOP )
	titleLabel:SetFont( "PhotonUI.Mono" )

	local subTitle = vgui.Create( "DLabel", self )
	subTitle:Dock( TOP )

	self.TitleLabel = titleLabel
	self.SubTitleLabel = subTitle
end

function TITLE:OnCursorEntered()
	if ( self.Enabled ) then
		self.SubTitleLabel:SetText( "Click to copy " .. self.Descriptor .. "..." )
	end
end

function TITLE:OnCursorExited()
	self.SubTitleLabel:SetText( self.SubTitleText )
end

function TITLE:OnMousePressed( keyCode )
	if ( keyCode == MOUSE_LEFT ) then
		self.SubTitleLabel:SetText( "" )
		SetClipboardText( self.TitleText )
	end
end

function TITLE:OnMouseReleased( keyCode )
	if ( keyCode == MOUSE_LEFT ) then
		self.SubTitleLabel:SetText( "Copied." )
	end
end

---@class Photon2UIModelPreviewTree : Panel
local MODELTREE = {}

function MODELTREE:Init()
	self:SetLineHeight( 22 )
end

function MODELTREE:OnHighlightMaterial( index ) end

function MODELTREE:OnHighlightMaterialClear() end

function MODELTREE:OnIsolateMaterial( index ) end

---@param bodyGroup integer
---@param option integer
function MODELTREE:OnBodyGroupSelected( bodyGroup, option ) end

-- Marks the current option of each body group.
---@param ent Entity
function MODELTREE:MarkBodyGroups( ent )
	for _, node in ipairs( self.BodyGroupOptionNodes or {} ) do
		local isCurrent = ent:GetBodygroup( node.BodyGroup ) == node.Option
		node:SetIcon( numberIcon( node.Option, ( not isCurrent ) and "-outline" or nil ) )
	end
end

function MODELTREE:SetModel( ent )
	self:Clear()
	
	local this = self

	local bgData = ent:GetBodyGroups()
	local bodyGroupsNode = self:AddNode( "Body Groups", "group", true )
	self.BodyGroupOptionNodes = {}

	for i, bodyGroup in ipairs( bgData or {} ) do
		local bodyGroupNode = bodyGroupsNode:AddNode( bodyGroup.name, numberIcon( bodyGroup.id, "-outline" ), true )
		for index=0, bodyGroup.num - 1 do
			local modelName = bodyGroup.submodels[index]
			if ( modelName == "" ) then modelName = "(Blank)" end
			local subModelNode = bodyGroupNode:AddNode( modelName, numberIcon( index ) )
			subModelNode.BodyGroup, subModelNode.Option = bodyGroup.id, index
			self.BodyGroupOptionNodes[#self.BodyGroupOptionNodes + 1] = subModelNode
			function subModelNode:OnNodeSelected()
				this:OnBodyGroupSelected( self.BodyGroup, self.Option )
			end
		end
	end

	ent:SetupBones()
	
	-- model's bone hierarchy needs to be constructed manually
	local hierarchy = {}
	for i=0, ent:GetBoneCount() - 1 do
		local thisHierarchy = {}
		local currentStep = i
		local building = true
		while ( building ) do
			thisHierarchy[#thisHierarchy+1] = currentStep

			if ( ent:GetBoneParent( currentStep ) > -1 ) then
				currentStep = ent:GetBoneParent( currentStep )
			else
				building = false
			end
			
			-- prevent game crash
			if ( #thisHierarchy > 1000 ) then
				Error( "Bone child depth has exceeded 1000 levels! This should NEVER happen. Model: " .. tostring( ent:GetModel() ) )
			end
		end
		
		local currentTableStep = hierarchy
		
		for _i = #thisHierarchy, 1, -1 do
			currentTableStep[thisHierarchy[_i]] = currentTableStep[thisHierarchy[_i]] or {}
			currentTableStep = currentTableStep[thisHierarchy[_i]]
		end

	end

	-- PrintTable( hierarchy )

	local function addBones( tbl, node )
		for boneId, children in _G.SortedPairs( tbl ) do
			local boneNode = node:AddNode( ent:GetBoneName( boneId ), boneId )
			addBones( children, boneNode )
		end
	end

	local bonesNode = self:AddNode( "Bones", "bone", true )
	addBones( hierarchy, bonesNode )

	local materialsNode = self:AddNode( "Materials", "texture", true )
	for i, material in pairs( ent:GetMaterials() ) do
		local node = materialsNode:AddNode( material, i - 1 )
		local p = node:GetChildren()[1]
		function p:OnCursorEntered()
			this:OnHighlightMaterial( i - 1 )
		end
		function p:OnCursorExited()
			this:OnHighlightMaterialClear()
		end
		function node:OnNodeSelected()
			
			this:OnIsolateMaterial( i - 1 )
		end
	end

	local numPoseParameters = ent:GetNumPoseParameters()

	if ( numPoseParameters and ( numPoseParameters >= 1 ) ) then
		local poseParametersNode = self:AddNode( "Pose Parameters", "ruler-square", true )
		for i = 0, numPoseParameters - 1 do
			local poseParamName = ent:GetPoseParameterName( i )
			poseParametersNode:AddNode( poseParamName, "ruler" )
		end
	end

	local sequences = ent:GetSequenceList()

	if ( sequences and #sequences > 0 ) then
		local sequencesNode = self:AddNode( "Sequences", "run", true )
		for i = 0, #sequences do
			sequencesNode:AddNode( sequences[i], "play" )
		end
	end
end


derma.DefineControl( "Photon2UIModelPreviewTree", "Photon 2 Model Preview Tree", MODELTREE, "EXDTree" )
derma.DefineControl( "Photon2UIComponentPreviewTree", "Photon 2 Component Preview Tree", TREE, "EXDTree" )
derma.DefineControl( "Photon2UISequencePlayerControls", "Photon 2 component previewer", PLAYER, "DPanel" )
derma.DefineControl( "Photon2UIComponentViewport", "Photon 2 component viewport", VIEWPORT, "DAdjustableModelPanel" )
derma.DefineControl( "Photon2UIComponentOptionEditor", "Photon 2 component option editor", OPTIONS, "DPanel" )
derma.DefineControl( "Photon2UICopyInfoTitle", "Photon 2 Copyable Info Title", TITLE, "DPanel" )
derma.DefineControl( "Photon2UIComponentPreviewer", "Photon 2 component previewer", PANEL, "DPanel" )