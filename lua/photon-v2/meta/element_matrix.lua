if (exmeta.ReloadFile()) then return end

NAME = "PhotonElementMatrix"
BASE = "PhotonElementMesh"

local info, warn, warnOnce = Photon2.Debug.Declare( "ElementMatrix" )

--[[
	A mesh light that shows text, such as a message board.

	Each lit element draws its messages (see sh_matrix.lua) into a render target of its own, one pixel
	of the target for each of the board's, and its mesh is drawn with that. All of an LED's corners
	have the same texture coordinate, the middle of its pixel, so the text always moves by whole LEDs.

	An element's state picks a message by name. Its colors come from another state, such as "B".
--]]

---@class PhotonElementMatrix : PhotonElementMesh
---@field Columns integer The board's width in pixels.
---@field Rows integer The board's height in pixels.
---@field Color string The state to take the colors from.
---@field Messages table<string, string | string[] | PhotonMatrixMessage>
---@field MessageGroup? string An LCD shows the messages of the board on the same vehicle that has the same group.
---@field DefaultMessages table<string, string> What an LCD shows if there is no such board, or its message is only arrows.
---@field Mirrored table<string, boolean> The messages that are mirrored, by name, unless they set Mirror themselves.
---@field Uppercase boolean If the board only has capital letters.
---@field Display "LED" | "LCD" An LCD has a lit background with dark text, and two lines.
---@field Margin integer An LCD's empty pixels around its text.
---@field TextColor table An LCD's text color.
---@field BackColor table An LCD's background color.
---@field FarMeshName? string A mesh to draw from afar instead, with the pixels joined into solid squares.
---@field PixelSize number How far apart the board's pixels are, in units.
---@field Surface? PhotonMatrixSurface (Internal)
local Light = exmeta.New()

Light.Class = "Matrix"
Light.Columns = 96
Light.Rows = 7
Light.Color = "R"
Light.Uppercase = true
Light.Display = "LED"
Light.Margin = 0
Light.PixelSize = 0.4
Light.DefaultMessages = {}
Light.Mirrored = {}
Light.TextColor = { r = 40, g = 60, b = 150 }
Light.BackColor = { r = 165, g = 195, b = 235 }

-- Dark LEDs are black in the render target. This keeps them out of the glow as well.
Light.BloomKnockout = true

-- What an element is drawn with until it has a surface.
Light.DrawMaterial = "photon/common/blank"
Light.BloomMaterial = "photon/common/blank"

local LCD_LINE = 8
-- A board draws again at least this often, in case the game lost its render target.
local REFRESH = 0.25
-- The far mesh is drawn once the board's pixels are closer together than this on the screen.
local FAR_PIXELS = 1.75

---@param light table
---@param template? PhotonElementMatrix
---@return PhotonElementMatrix
function Light.New( light, template )
	light = PhotonElementMesh.New( light, template or PhotonElementMatrix ) --[[@as PhotonElementMatrix]]
	-- A copy, so that a vehicle's options only change its own.
	local messages = {}
	for name, message in pairs( light.Messages or {} ) do messages[name] = message end
	light.Messages = messages
	return light
end

function Light.NewTemplate( data )
	return setmetatable( data, { __index = PhotonElementMatrix } )
end

---@param id number
---@param component PhotonLightingComponent
---@return PhotonElementMatrix
function Light:Initialize( id, component )
	self = PhotonElementMesh.Initialize( self, id, component ) --[[@as PhotonElementMatrix]]
	-- Messages this one board was given while the game runs (see SetMessage).
	self.OwnMessages = {}
	if ( CLIENT and self.FarMeshName ) then
		self.NearMesh = self.Mesh
		self.FarMesh = Photon2.MeshCache.GetMesh( self.Model, self.FarMeshName, 1 )
	end
	return self
end

-- Changes a message on this board only, until it is removed. Other copies of the vehicle keep theirs.
---@param name string
---@param message? string | string[] | PhotonMatrixMessage Nil goes back to the component's.
function Light:SetMessage( name, message )
	self.OwnMessages[name] = message
	if ( self.MessageName == name ) then self:StartMessage( name, self.MessageNumber ) end
end

---@param name string
---@return string | string[] | PhotonMatrixMessage | nil
function Light:GetMessage( name )
	return self.OwnMessages[name] or self.Messages[name]
end

-- Compiled messages, by the message itself. A vehicle's copies all share its messages, and vehicles share
-- the component's, so mirrored ones are apart.
local compiled = {
	[true] = setmetatable( {}, { __mode = "k" } ),
	[false] = setmetatable( {}, { __mode = "k" } ),
}

---@param name string
---@return PhotonMatrixProgram?
function Light:GetProgram( name )
	local message = self:GetMessage( name )
	if ( message == nil ) then
		warnOnce( "Message [%s] is not defined in component [%s].", name, tostring( self.Component and self.Component.Name ) )
		return nil
	end
	local mirror = self.Mirrored[name] or false
	if ( not istable( message ) ) then return Photon2.Matrix.Compile( message, self.Columns, self.Uppercase, mirror ) end
	local program = compiled[mirror][message]
	if ( ( not program ) or ( program.Columns ~= self.Columns ) ) then
		program = Photon2.Matrix.Compile( message, self.Columns, self.Uppercase, mirror )
		compiled[mirror][message] = program
	end
	return program
end

---@param name string
---@param number? integer
function Light:StartMessage( name, number )
	self.MessageName, self.MessageNumber = name, number
	self.MessageStart = RealTime()
	self.DrawnKey = nil
	if ( self.Display == "LCD" ) then
		self:UpdateLines()
	else
		self.Program = self:GetProgram( name )
	end
end

-- Returns the board on the same vehicle that an LCD belongs to.
---@return PhotonElementMatrix?
function Light:FindBoard()
	local controller = self.Component and self.Component.PhotonController
	if ( ( not self.MessageGroup ) or ( not IsValid( controller ) ) ) then return nil end
	for _, component in pairs( controller.Components ) do
		for _, element in ipairs( component.ElementList or {} ) do
			if ( ( element.MessageGroup == self.MessageGroup ) and ( element.Display ~= "LCD" ) ) then return element end
		end
	end
end

-- Returns the message an LCD takes its text from: its own if it has one, otherwise the board's.
---@param name string
---@return string | string[] | PhotonMatrixMessage | nil
function Light:GetLCDMessage( name )
	local message = self:GetMessage( name )
	if ( message == nil ) then
		local board = self:FindBoard()
		message = board and board:GetMessage( name )
	end
	return message
end

-- An LCD shows a message's text on its first line, and its number on the second.
function Light:UpdateLines()
	local name, columns = self.MessageName, self.Columns - self.Margin * 2
	local message = self:GetLCDMessage( name )
	self.LinesMessage = message

	local text = ""
	if ( message ~= nil ) then
		-- Without the arrows, and with single spaces.
		text = string.gsub( table.concat( Photon2.Matrix.Normalize( message ).Text, " " ), "[<>][<>]", " " )
		text = string.Trim( ( string.gsub( text, "%s+", " " ) ) )
	end
	if ( text == "" ) then text = self.DefaultMessages[name] or name end

	-- Only whole words, as long as there are several.
	local line = Photon2.Matrix.RenderText( text )
	while ( ( line.Width > columns ) and string.find( text, " ", 1, true ) ) do
		text = string.match( text, "^(.*) " )
		line = Photon2.Matrix.RenderText( text )
	end

	local lines = { line, Photon2.Matrix.RenderText( string.format( "Message #%03d", self.MessageNumber or 1 ) ) }
	for i = 1, #lines do lines[i] = { Pages = { lines[i] }, Columns = columns } end
	self.Lines = lines
end

-- Internal
---@param state PhotonElementMatrixState
function Light:OnStateChange( state )
	local name = state.Message
	if ( not name ) then return PhotonElementMesh.OnStateChange( self, state ) end

	if ( name ~= self.MessageName ) then self:StartMessage( name, state.Number ) end

	local material = self.Surface and self.Surface.Material
	local colors = self.States[state.Color or self.Color] or state
	PhotonElementMesh.OnStateChange( self, setmetatable( {
		DrawColor = rawget( state, "DrawColor" ) or colors.DrawColor,
		BloomColor = rawget( state, "BloomColor" ) or colors.BloomColor,
		DrawMaterial = material,
		BloomMaterial = material,
	}, { __index = state } ) )
end

-- Internal
function Light:DeactivateNow()
	PhotonElementMesh.DeactivateNow( self )
	-- The next message starts from its beginning, also if it is the same one.
	self.MessageName = nil
	if ( self.Surface ) then
		Photon2.Matrix.ReleaseSurface( self.Surface )
		self.Surface = nil
		self.DrawMaterial, self.BloomMaterial = nil, nil
	end
end

-- Internal
function Light:DoPreRender()
	local result = PhotonElementMesh.DoPreRender( self )
	if ( result and self.MessageName and ( self.Intensity > 0 ) ) then
		self:UpdateSurface()
		if ( self.FarMesh ) then self.Mesh = self:IsFar() and self.FarMesh or self.NearMesh end
	end
	return result
end

-- LEDs smaller than a pixel of the screen would only be drawn here and there, and the letters break up.
---@return boolean
function Light:IsFar()
	if ( self.UIMode or ( not self.Position ) ) then return false end
	local spacing = self.PixelSize * self.FinalScale[1]
	local across = 2 * math.tan( math.rad( LocalPlayer():GetFOV() ) * 0.5 ) * EyePos():Distance( self.Position )
	return ( spacing * ScrW() ) < ( across * FAR_PIXELS )
end

-- Internal. Draws the board into its render target if it looks different from the last time.
function Light:UpdateSurface()
	local target = self.Surface
	if ( not target ) then
		target = Photon2.Matrix.AcquireSurface( self.Columns, self.Rows, self.Display ~= "LCD" )
		self.Surface = target
		self.DrawnKey = nil
	end
	self.DrawMaterial, self.BloomMaterial = target.Material, target.Material

	local now = RealTime()
	local page, offset, first, last = 0, 0, 0, 0
	if ( self.Program and self.Display ~= "LCD" ) then
		page, offset, first, last = Photon2.Matrix.Sample( self.Program, now - self.MessageStart )
	end
	-- Unique for boards up to 1024 pixels wide.
	local key = ( ( page * 65536 + offset + 32768 ) * 1024 + first ) * 1024 + last
	if ( ( key == self.DrawnKey ) and ( self.DrawnGeneration == Photon2.Matrix.Generation ) and ( now < self.DrawnTime + REFRESH ) ) then return end
	self.DrawnKey, self.DrawnGeneration, self.DrawnTime = key, Photon2.Matrix.Generation, now

	-- The board can come after the LCD, and its message can change.
	if ( ( self.Display == "LCD" ) and ( self:GetLCDMessage( self.MessageName ) ~= self.LinesMessage ) ) then self:UpdateLines() end

	render.PushRenderTarget( target.Texture )
	cam.Start2D()
	if ( self.Display == "LCD" ) then
		self:DrawLCD()
	else
		render.Clear( 0, 0, 0, 255 )
		surface.SetDrawColor( 255, 255, 255, 255 )
		if ( page > 0 ) then Photon2.Matrix.Draw( self.Program, page, offset, first, last, surface.DrawRect ) end
	end
	cam.End2D()
	render.PopRenderTarget()
end

-- Internal
function Light:DrawLCD()
	local back, text, margin = self.BackColor, self.TextColor, self.Margin
	render.Clear( back.r, back.g, back.b, 255 )
	surface.SetDrawColor( text.r, text.g, text.b, 255 )
	for i, line in ipairs( self.Lines or {} ) do
		local top = margin + ( i - 1 ) * LCD_LINE
		Photon2.Matrix.Draw( line, 1, 0, 0, line.Columns - 1, function( x, y, width, height )
			surface.DrawRect( margin + x, top + y, width, height )
		end )
	end
end
