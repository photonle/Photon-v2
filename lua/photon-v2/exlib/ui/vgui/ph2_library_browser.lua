local class = "Photon2UILibraryBrowser"
local base = "Photon2UIWindow"
local description = "Photon 2 Library Asset Browser"
local PANEL = {}

PANEL.AllowAutoRefresh = true
PANEL.IsPhotonWindow = true

local padding = 8
local margin = 8

local printf = Photon2.Debug.PrintF
local print = Photon2.Debug.Print

-- Modes: OPEN, SAVE, SELECT, BROWSE

--[[
	Columns. A library type's UI.BrowserColumnSchema replaces the default below.
	  Label                  Header text.
	  Property               The entry field the column shows.
	  Modified               Instead of Property: when the entry's file was last changed
	                         (PhotonLibraryType:GetModifiedTime), sorted by time.
	  Search                 Whether the search box matches the column.
	  MinWidth, MaxWidth     Column width limits.
	  Visible                false hides the column. Hidden columns must come last.
	  DefaultSortBy          Sorts by the column when the browser opens.
	  DefaultSortDescending  With DefaultSortBy: sorts descending, such as newest first.

	Variants. A library type with UI.Variants has a second list in BROWSE mode, below the first,
	with the variants of the entry selected there. Selecting a variant previews it.
	  Label                  What the variants are called.
	  Get                    function( library, entryName ): the variants, as tables with the
	                         Name of the variant's own entry and what the columns show.
	  ColumnSchema           The list's columns: Label, Property, MinWidth and MaxWidth.
--]]

-- Sorts the same as text and as a date.
local modifiedFormat = "%Y-%m-%d %H:%M"

local columnSchema = {
	{
		Label = "Name",
		Property = "Name",
		Search = true
	},
	{
		Label = "Title",
		Property = "Title",
		Search = true
	},
	{
		Label = "Author",
		Property = "Author",
		Search = true,
		MaxWidth = 96
	},
	{
		Label = "Source",
		Property = "SourceType",
		MaxWidth = 56
	}
}

function PANEL:SetSizing( width, height, previewPanelWidth )
	self:SetWidth( math.Clamp( width, 0, ScrW() - 16 ) )
	self:SetHeight( math.Clamp( height, 0, ScrH() - 16 ) )
	-- The divider would otherwise use a new panel's width (64) and shrink the preview.
	self:InvalidateLayout( true )
	self.MainPanel:InvalidateLayout( true )
	self.DividerPanel:SetAnchorWidth( previewPanelWidth )
	self:Center()
end

function PANEL:SetSearchFilter( value )
	if ( value == "" ) then
		self.SearchFilter = false
	else
		self.SearchFilter = string.lower( value )
	end
	self:PopulateEntries()
end

function PANEL:SetSourceFilter( source )
	if ( not source ) then
		self.SourceFilter = false
		self.BottomPanel.FileType:SetValue( "All Sources" )
	else
		self.SourceFilter = source
		self.BottomPanel.FileType:SetValue( source )
	end
	self:PopulateEntries()
end

function PANEL:SetupTopControls()
	local this = self
	local panel = vgui.Create( "DPanel", self )
	panel:DockMargin( -4, -4, -4, 0 )
	panel:Dock( TOP )
	panel:SetHeight( 72 )
	panel:SetPaintBackground( false )
	this.TopControls = panel

	local divider = vgui.Create( "EXDHorizontalDivider", panel )
	divider:Dock( FILL )
	divider:SetAnchor("R")
	divider:SetRightMin( 234 )

	local searchPanel = vgui.Create( "DPanel", panel )
	searchPanel:DockPadding( 0, padding, padding, padding )
	searchPanel:SetPaintBackground( false )
	divider:SetRight( searchPanel )

	
	local searchTextBox = vgui.Create( "EXDTextEntry", searchPanel )
	searchTextBox:Dock( FILL )
	searchTextBox:SetPlaceholderText( " Search" )
	searchTextBox:SetUpdateOnType( true )
	function searchTextBox:OnValueChange( value )
		this:SetSearchFilter( value )	
	end

	local pathPanel = vgui.Create( "DPanel", panel )
	pathPanel:DockPadding( padding, padding, 0, padding )
	pathPanel:SetPaintBackground( false )
	divider:SetLeft( pathPanel )

	local pathTextBox = vgui.Create( "EXDTextEntry", pathPanel )
	pathTextBox:Dock( FILL )
	pathTextBox:SetText( "photon-v2/library/" .. tostring( self.CurrentLibrary.Folder ) )
	pathTextBox:SetEnabled( false )
	searchTextBox:SetTextInset( 16, 16 )

	-- Photon2.Util.PrintTableProperties( pathTextBox )

	local actions = vgui.Create( "EXDActionBar", panel )
	actions.Placement = "Span"
	actions:Dock( BOTTOM )
	this.ActionBar = actions
end

---@param list EXDListView
local function addColumn( list, schema )
	local column = list:AddColumn( schema.Label )
	if ( schema.MaxWidth ) then column:SetMaxWidth( schema.MaxWidth ) end
	if ( schema.MinWidth ) then column:SetMinWidth( schema.MinWidth ) end
	return column
end

function PANEL:SetupMain()
	local this = self

	local main = vgui.Create( "DPanel", this )
	main:SetPaintBackground( false )
	main:Dock( FILL )
	main:DockMargin( margin-4, margin, margin-4, margin )

	local divider = vgui.Create( "EXDHorizontalDivider", main )
	divider:Dock( FILL )
	divider:SetAnchor("R")
	divider:SetRightMin( 224 )

	local browserPanel = vgui.Create( "DPanel", main )
	browserPanel:SetPaintBackground( false )
	divider:SetLeft( browserPanel )

	local files = vgui.Create( "EXDListView", browserPanel )
	files:Dock( FILL )
	files:SetDataHeight( 22 )

	for i, schema in ipairs( self.ColumnSchema ) do
		if ( schema.Visible ~= nil and ( schema.Visible == false ) ) then continue end
		local column = addColumn( files, schema )
		if ( schema.DefaultSortBy ) then
			if ( not this.CurrentSortColumn ) then
				this.CurrentSortColumn = i
				this.CurrentSortDescending = schema.DefaultSortDescending or false
			end
		end
		if ( i == this.CurrentSortColumn ) then
			-- A header click sorts by Descending and then flips it.
			column:SetDescending( not this.CurrentSortDescending )
		end
	end

	files:SetMultiSelect( false )

	function files:OnRowSelected( lineId, line )
		this:SetSelected( line.EntryName )
	end

	function files:DoDoubleClick( lineId, line )
		this:OnItemDoubleClick( line.EntryName )
	end

	files.ActualSortByColumn = files.SortByColumn

	function files:SortByColumn( columnId, descending )
		this.CurrentSortColumn = columnId
		this.CurrentSortDescending = descending
		self:ActualSortByColumn( columnId, descending )
	end

	this.EntriesPanel = files

	self.VariantsPanel = nil
	if ( self.UI.Variants and ( self.FileMode == "BROWSE" ) ) then self:SetupVariants( browserPanel ) end

	local previewPanelParent = vgui.Create( "DPanel", main )
	divider:SetRight( previewPanelParent )
	previewPanelParent:SetWidth( 200 )
	if ( self.UI.PreviewPanel ) then
		self.PreviewPanel = vgui.Create( self.UI.PreviewPanel, previewPanelParent )
		self.PreviewPanel:Dock( FILL )
		previewPanelParent:SetPaintBackground( false )
	else
		divider:SetAnchorWidth( 0 )
	end
	
	
	self.PreviewPanelParent = previewPanelParent
	self.DividerPanel = divider
	self.MainPanel = main

	-- divider:SetAnchorWidth( 600 )

end

---@param parent Panel
function PANEL:SetupVariants( parent )
	local this = self

	local panel = vgui.Create( "DPanel", parent )
	panel:SetPaintBackground( false )
	panel:Dock( BOTTOM )
	panel:DockMargin( 0, 4, 0, 0 )
	panel:SetVisible( false )
	self.VariantsPanel = panel

	function parent:OnSizeChanged( w, h )
		panel:SetHeight( math.min( 200, math.floor( h * 0.4 ) ) )
	end

	local label = vgui.Create( "DLabel", panel )
	label:Dock( TOP )
	label:SetTextInset( 4, 0 )
	panel.Label = label

	local list = vgui.Create( "EXDListView", panel )
	list:Dock( FILL )
	list:SetDataHeight( 22 )
	list:SetMultiSelect( false )
	for _, schema in ipairs( self.UI.Variants.ColumnSchema ) do addColumn( list, schema ) end
	panel.List = list

	function list:OnRowSelected( lineId, line )
		this:SetSelected( line.EntryName, true )
	end

	local sortByColumn = list.SortByColumn
	function list:SortByColumn( columnId, descending )
		self.SortColumn, self.SortDescending = columnId, descending
		sortByColumn( self, columnId, descending )
	end
end

function PANEL:PopulateVariants()
	local panel = self.VariantsPanel
	if ( ( not IsValid( panel ) ) or ( not self.ListedEntryName ) ) then return end
	local list, variantsUI = panel.List, self.UI.Variants

	local variants = variantsUI.Get( self.CurrentLibrary, self.ListedEntryName )
	list:Clear()
	for _, variant in ipairs( variants ) do
		local columns = {}
		for i, schema in ipairs( variantsUI.ColumnSchema ) do
			columns[i] = self:GetColumnValue( schema, variant.Name, variant ) or ""
		end
		local line = list:AddLine( unpack( columns ) )
		line.EntryName = variant.Name
		if ( variant.Name == self.SelectedEntryName ) then list:SelectItem( line ) end
	end
	if ( list.SortColumn ) then list:SortByColumn( list.SortColumn, list.SortDescending ) end

	local entry = self.CurrentLibrary:TryGetInherited( self.ListedEntryName )
	panel.Label:SetText( string.format( "%s of %s: %s", variantsUI.Label, entry.Title or self.ListedEntryName, ( #variants > 0 ) and #variants or "none" ) )
	panel:SetVisible( true )
	panel:GetParent():InvalidateLayout()
end

function PANEL:OnItemDoubleClick( value )
	if ( self.FileMode == "BROWSE" ) then return end
	self:OnFileConfirmed( value )
end

function PANEL:PopulateEntries( isUpdate )
	local files = self.EntriesPanel
	if ( not IsValid( files ) ) then return end
	files:Clear()

	for name, entry in pairs( self.CurrentLibrary.Repository ) do
		local inheritanceSucceeded

		entry, inheritanceSucceeded = self.CurrentLibrary:TryGetInherited( name )
		
		if ( not inheritanceSucceeded ) then continue end

		if ( self.SearchFilter ) then
			local column, propertyValue
			local pass = false
			for i=1, #self.ColumnSchema do
				column = self.ColumnSchema[i]
				if ( not column.Search ) then continue end
				propertyValue = string.lower( self:GetColumnValue( column, name, entry ) or "" )
				local startPos, endPos, match = string.find(propertyValue, self.SearchFilter, nil, true )
				-- printf("[%s] ~ [%s] => [%s]", propertyValue, self.SearchFilter, tostring( startPos ~= nil ) )
				if ( startPos ~= nil ) then
					pass = true
					break
				end
			end
			if ( not pass ) then continue end
		end

		if ( self.SourceFilter ) then
			if ( entry.SourceType ~= self.SourceFilter ) then
				continue
			end
		end

		local columns, sortValues = {}, {}
		for i=1, #self.ColumnSchema do
			columns[i], sortValues[i] = self:GetColumnValue( self.ColumnSchema[i], name, entry )
		end

		-- A column without a value leaves a hole in the table, so the count is needed.
		local line = files:AddLine( unpack( columns, 1, #self.ColumnSchema ) )
		for i, sortValue in pairs( sortValues ) do
			line:SetSortValue( i, sortValue )
		end
		line.EntryName = name
		if ( name == self.ListedEntryName ) then
			if ( name == self.SelectedEntryName ) then
				if ( isUpdate ) then self.IsComponentReload = true end
				files:SelectItem( line )
				self.IsComponentReload = nil
			else
				line:SetSelected( true )
			end
		end
		if ( self.FileMode =="SAVE" and entry.ReadOnly ) then
			line.LineDisabled = true
			line:SetMouseInputEnabled( false )
			line:SetEnabled( false )
		end
	end

	if ( self.CurrentSortColumn ) then
		files:SortByColumn( self.CurrentSortColumn, self.CurrentSortDescending )
	end

	self:PopulateVariants()
end

-- Returns the value a column shows for an entry, and the value it sorts by if that's different.
---@return any value
---@return any? sortValue
function PANEL:GetColumnValue( column, name, entry )
	if ( column.Modified ) then
		local time = self.CurrentLibrary:GetModifiedTime( name )
		if ( not time ) then return "", 0 end
		return os.date( modifiedFormat, time ), time
	end
	local value = entry[column.Property]
	-- Such as several authors
	if ( istable( value ) ) then value = table.concat( value, ", " ) end
	return value
end

-- Checks if an "open" operation on an entry should succeed.
function PANEL:VerifyOpenEntry( value )
	if ( value == nil or value == "" ) then return false end
	if ( not self.CurrentLibrary.Repository[value] ) then
		Photon2.UI.DialogBox.UserError( tostring( value ) .. "\nEntry could not be found.\nPlease check the name and try again." )
		return false
	end
	return true
end

function PANEL:AttemptSave( value )
	local this = self
	if ( value == nil or value == "" ) then return false end
	-- The name the file will have, to also catch an existing entry that only differs in case.
	local name, reason = self.CurrentLibrary:CheckDataEntryName( value )
	if ( not name ) then
		Photon2.UI.DialogBox.UserError( reason )
		return false
	end
	value = name
	if ( self.CurrentLibrary.Repository[value] ) then
		local entry = self.CurrentLibrary.Repository[value]
		if ( entry.ReadOnly ) then
			Photon2.UI.DialogBox.UserError( value .. " is read-only and cannot be overwritten." )
		else
			Photon2.UI.DialogBox.Confirm(
				-- title
				"Confirm Save As",
				-- message
				string.format("%s already exists.\nDo you want to replace it?", value),
				-- onYes
				function() this:OnFileConfirmed( value, false ) end,
				-- onNo
				nil
			)
		end
		
	else
		self:OnFileConfirmed( value, false )
	end
end

function PANEL:AttemptSelect( value )
	if ( not self:VerifyOpenEntry( value ) ) then return end
	self:OnFileConfirmed( value, false )
end

function PANEL:AttemptOpen( value )
	local this = self
	if ( not self:VerifyOpenEntry( value ) ) then return end
	local entry = self.CurrentLibrary.Repository[value]
	if ( entry.ReadOnly ) then
		Photon2.UI.DialogBox.OpenReadOnly( 
			value,
			function() self:OnFileConfirmed( value, false ) end,
			function() self:AttemptOpenAsCopy( value) end,
			nil
		)
	else
		self:OnFileConfirmed( value, false )
	end
end

function PANEL:AttemptOpenAsCopy( value )
	if ( not self:VerifyOpenEntry( value ) ) then return end
	self:OnFileConfirmed( value, true )
end

function PANEL:SetupBottom()
	local this = self
	
	local bottom = vgui.Create( "DPanel", this )
	bottom:SetPaintBackground( false )
	bottom:Dock( BOTTOM )
	bottom:SetHeight( 62 )
	bottom:DockPadding( 4, 0, 4, 4)

	local top = vgui.Create( "DPanel", bottom )
	top:SetPaintBackground( false )
	top:Dock( TOP )
	top:SetHeight( 26 )

	local typeLabel = vgui.Create( "DLabel", top )
	typeLabel:SetText( "Name:" )
	typeLabel:Dock( LEFT )
	typeLabel:SetTextInset( 8, 0 )

	local fileName = vgui.Create( "EXDTextEntry", top )
	fileName:Dock( FILL )
	fileName:DockMargin( 8, 0, 8, 0 )
	this.FileNameTextBox = fileName
	this.FileNameTextBox:RequestFocus()


	local usedTypes = self.CurrentLibrary:GetUsedSourceTypes()

	local fileType = vgui.Create( "DComboBox", top )
	fileType:SetWidth( 128 )
	fileType:Dock( RIGHT )
	local fileTypeAll = fileType:AddChoice( "All Sources" )
	fileType:ChooseOptionID( 1 )
	for key, value in pairs( usedTypes ) do
		fileType:AddChoice( key, key )
	end

	function fileType:OnSelect( index, value, data )
		this:SetSourceFilter( data )
	end
	bottom.FileType = fileType
	
	local buttons = vgui.Create( "DPanel", bottom )
	buttons:Dock( BOTTOM )
	buttons:SetHeight( 24 )
	buttons:SetPaintBackground( false )

	local cancelButton = vgui.Create( "EXDButton", buttons )
	cancelButton:SetText( "Cancel" )
	cancelButton:SetWidth( 92 )
	cancelButton:Dock( RIGHT )
	cancelButton:DockMargin( 8, 0, 0, 0 )
	
	local confirmButton = vgui.Create( "EXDButton", buttons )
	confirmButton:SetText( "Select" )
	confirmButton:SetWidth( 92 )
	confirmButton:Dock( RIGHT )
	confirmButton:DockMargin( 8, 0, 0, 0 )

	

	function cancelButton:DoClick()
		this:OnCanceled()
	end

	if ( self.FileMode == "OPEN" ) then
		confirmButton:SetText( "Open" )
		local openCopy = vgui.Create( "EXDButton", buttons )
		openCopy:SetText( "Open as Copy" )
		openCopy:SetWidth( 92 )
		openCopy:Dock( RIGHT )
		function confirmButton:DoClick()
			this:AttemptOpen( this.FileNameTextBox:GetText() )
		end
		function openCopy:DoClick()
			this:AttemptOpenAsCopy( this.FileNameTextBox:GetText() )
		end
	elseif ( self.FileMode == "SAVE" ) then		
		confirmButton:SetText( "Save" )
		function confirmButton:DoClick()
			this:AttemptSave( this.FileNameTextBox:GetText() )
		end
		this.OnItemDoubleClick = this.AttemptSave
	elseif ( self.FileMode == "BROWSE" ) then
		confirmButton:SetVisible( false )
		cancelButton:SetText( "Close" )
	else
		confirmButton:SetText( "Select" )
		function confirmButton:DoClick()
			this:AttemptSelect( this.FileNameTextBox:GetText() )
		end
		cancelButton:SetText( "Close" )
	end

	if ( self.Options.ConfirmText ) then confirmButton:SetText( self.Options.ConfirmText ) end
	if ( self.Options.CancelText ) then cancelButton:SetText( self.Options.CancelText ) end

	self.BottomPanel = bottom
end

---@param entryName string
---@param isVariant? boolean It was selected in the variants list, which then stays as it is.
function PANEL:SetSelected( entryName, isVariant )
	self.SelectedEntryName = entryName
	if ( not isVariant ) then
		if ( self.ListedEntryName ~= entryName ) then
			self.ListedEntryName = entryName
			self:PopulateVariants()
		elseif ( IsValid( self.VariantsPanel ) ) then
			self.VariantsPanel.List:ClearSelection()
		end
	end
	local entry = self.CurrentLibrary:GetInherited( entryName )
	self.SelectedEntry = entry
	self.FileNameTextBox:SetText( entryName )
	if ( self.PreviewPanel ) then
		-- The entry is selected again with every letter typed in the search box, which shouldn't
		-- restart the preview.
		if ( ( self.PreviewPanel.BrowserEntryName == entryName ) and ( not self.IsComponentReload ) ) then return end
		self.PreviewPanel.BrowserEntryName = entryName
		self.PreviewPanel:SetEntry( entryName, self.IsComponentReload )
	end
end

-- Override
function PANEL:OnFileConfirmed( entryName, copy )
	print( "File confirmed: " .. tostring( entryName ) )
	self:Close()
end

function PANEL:OnCanceled()
	self:Close()
end

function PANEL:Init()
	self.BaseClass.Init( self )
	local this = self
	self:SetWidth( 540 )
	self:SetHeight( 400 )
	self:Center()
end

---@param library string Library type.
---@param mode "OPEN" | "SAVE" | "SELECT" | "BROWSE" Mode type.
---@param options? { Title?: string, ConfirmText?: string, CancelText?: string } Text in place of the mode's window title and button labels.
function PANEL:Setup( library, mode, options )
	local this = self
	self.Options = options or {}
	---@type PhotonLibraryType
	self.CurrentLibrary = Photon2.Library[library]
	self.CurrentLibraryName = library

	self.UI = self.CurrentLibrary.UI or {}
	self.ColumnSchema = self.UI.BrowserColumnSchema or columnSchema

	if ( not self.CurrentLibrary ) then
		ErrorNoHaltWithStack( "Invalid library type [" .. tostring( library ) .. "]." )
		this:Remove()
	end

	local title = "Browse"
	local suffix = self.CurrentLibrary.Singular .. "..."

	if ( mode == "OPEN" ) then
		title = "Open "
	elseif ( mode == "SAVE" ) then
		title = "Save "
	elseif ( mode == "SELECT") then
		title = "Select "
	elseif ( mode == "BROWSE" ) then
		title = "Browse "
		suffix = library
	end

	self.FileMode = mode

	title = self.Options.Title or ( title .. suffix )

	self:SetTitle( title )
	
	self:SetupTopControls()
	self:SetupMain()
	self:SetupBottom()

	self:PopulateEntries()

	self:MakePopup()
	self:SetKeyboardInputEnabled( false )

	if ( self.UI.DefaultFilter ) then
		self:SetSourceFilter( self.UI.DefaultFilter )
	end

	hook.Add( "Photon2:" .. library .. "Changed", self, function()
		self:PopulateEntries( true )
	end)
end

-- Sets the file selection text box to the given value and selects the text.
-- Used for standardized save-as behavior.
function PANEL:PreFillSelection( name )
	self.FileNameTextBox:SetText( name )
	self.FileNameTextBox:RequestFocus()
	self.FileNameTextBox:SelectAll(true)
	self.FileNameTextBox:SetCaretPos( string.len(name) )
end

function PANEL:PostAutoRefresh()
	if ( self.TopControls ) then self.TopControls:Remove() end
	if ( self.MainPanel ) then self.MainPanel:Remove() end
	if ( self.BottomPanel ) then self.BottomPanel:Remove() end
	self:Setup( self.CurrentLibraryName or "Components", self.FileMode or "OPEN", self.Options )
end

derma.DefineControl( class, description, PANEL, base )

---@class Photon2UILibraryMetaPanel : Panel
local PANEL = {}

PANEL.AllowAutoRefresh = true

function PANEL:Init()
	self.BaseClass.Init( self )
	local this = self
	self:Setup()
end

function PANEL:PostAutoRefresh()
	self:Setup()
end

function PANEL:SetValue( header, subHeader )
	self.HeaderText = header
	self.Header:SetText( header )
	self.SubHeaderText = subHeader
	self.SubHeader:SetText( subHeader )
end

function PANEL:Setup()
	self:Clear()
	self:DockPadding( 8, 4, 8, 4 )
	self:SetCursor( "hand" )
	self:SetHeight( 48 )
	local header = vgui.Create( "DLabel", self )
	header:Dock( TOP )
	header:SetFont( "PhotonUI.Mono" )
	header:SetText( self.HeaderText or "" )
	self.Header = header

	local subHeader = vgui.Create( "DLabel", self )
	subHeader:Dock( TOP )
	subHeader:SetText( self.SubHeaderText or "" )
	self.SubHeader = subHeader
end

function PANEL:OnCursorEntered()
	self.SubHeader:SetText( "Click to copy..." )
end

function PANEL:OnCursorExited()
	self.SubHeader:SetText( self.SubHeaderText or "" )
end

function PANEL:OnMousePressed( key )
	if ( key == MOUSE_LEFT ) then
		SetClipboardText( self.Header:GetText() )
		self.SubHeader:SetText( "" )
	end
end

function PANEL:OnMouseReleased( key )
	if ( key == MOUSE_LEFT ) then
		self.SubHeader:SetText( "Copied." )
	end
end

derma.DefineControl( "Photon2UILibraryMetaPanel", "Author and name display with easy copy functionality.", PANEL, "DPanel" )