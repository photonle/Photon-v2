--[[
	Text for message boards and other LED matrices

	Turns a message, as written in a component or vehicle file, into columns of pixels, and works out
	what a board shows at any moment. PhotonElementMatrix (meta/element_matrix.lua) draws the result.

	A message is any of:

		"POLICE"								One line of text.
		{ "POLICE", "KEEP", "BACK" }			Pages, shown one after the other.
		{ Text = "ROAD CLOSED", Font = "Standard", Effect = "Scroll", Speed = 30 }
		{ "SPLIT", { Text = "<<  >>", Effect = "Slide", Direction = "Out" } }
												Pages that each move in their own way.

	Text is centered in the heaviest weight it fits in, and scrolls if it doesn't fit at all.
--]]

Photon2.Matrix = Photon2.Matrix or {}

local Matrix = Photon2.Matrix
local info, warn, warnOnce = Photon2.Debug.Declare( "Matrix" )

---@alias PhotonMatrixFont
---| "Auto" Bold if the text fits, otherwise Standard.
---| "Standard" 5 x 7 pixel letters.
---| "Bold" The same letters with every column doubled, as on the Federal Signal MB1.

---@alias PhotonMatrixEffect
---| "Auto" Scroll if the text doesn't fit, otherwise Flash with several pages and Steady with one.
---| "Steady" Shown without a break. Several pages follow each other directly.
---| "Flash" Each page is on for On seconds and then off for Off seconds.
---| "Scroll" Runs across the board, in from one side and out at the other.
---| "Loop" Repeats across the whole board without a gap and keeps moving, such as for arrows.
---| "Wipe" Uncovered from one side, held for On seconds, then covered again.
---| "Slide" Moves in, stops in its place for On seconds, then moves on and out, as the MB1's arrows do.

---@class PhotonMatrixPageMessage A page that isn't shown like the rest. What it doesn't set is the message's.
---@field Text string
---@field Effect? PhotonMatrixEffect
---@field Direction? "Left" | "Right" | "Out"
---@field Speed? number
---@field On? number
---@field Off? number

---@class PhotonMatrixMessage
---@field Text? string | (string | PhotonMatrixPageMessage)[] The text, or one for each page. `<<` and `>>` are solid arrows.
---@field [integer]? string | PhotonMatrixPageMessage Pages, instead of Text.
---@field Font? PhotonMatrixFont (Default = `"Auto"`)
---@field Effect? PhotonMatrixEffect (Default = `"Auto"`)
---@field Direction? "Left" | "Right" | "Out" (Default = `"Left"`) Which way the text moves. Slide can also open from the middle to both sides, with `"Out"`.
---@field Speed? number (Default = `58`, or `32` for Slide) Pixels a second, for effects that move.
---@field On? number (Default = `1`) Seconds each page is shown.
---@field Off? number (Default = `0.17`, or `0.5` for Slide) Seconds the board is dark after a page, for Flash, Wipe and Slide.
---@field Align? "Center" | "Left" | "Right" (Default = `"Center"`)
---@field Mirror? boolean Draws everything reversed, to be read in a mirror. The rest of the message is written as for a normal one.

---@class PhotonMatrixPage
---@field Text string
---@field Width integer In pixels, without the gap after the last letter.
---@field Columns integer[] A bit for each lit pixel, the top row lowest.
---@field Offset? integer Where the page starts while it isn't moving.
---@field Effect? PhotonMatrixEffect
---@field Direction? "Left" | "Right" | "Out"
---@field Speed? number
---@field On? number
---@field Duration? number Seconds until the next page.
---@field Travel? number Seconds the page takes to come in.
---@field Middle? integer The board's first column right of the middle, if the page moves out from there.

---@class PhotonMatrixProgram A message, ready to draw.
---@field Pages PhotonMatrixPage[]
---@field Columns integer The board's width.
---@field Mirror boolean
---@field Duration number Seconds until the message starts over.

--[[
		Font
--]]

-- The 5 x 7 letters of the character displays the MB1's lettering matches. Each is seven rows from
-- the top, the leftmost pixel being 16.
local glyphs = {
	[" "] = { 0, 0, 0, 0, 0, 0, 0 },
	["!"] = { 4, 4, 4, 4, 0, 0, 4 },
	["\""] = { 10, 10, 10, 0, 0, 0, 0 },
	["#"] = { 10, 10, 31, 10, 31, 10, 10 },
	["$"] = { 4, 15, 20, 14, 5, 30, 4 },
	["%"] = { 24, 25, 2, 4, 8, 19, 3 },
	["&"] = { 12, 18, 20, 8, 21, 18, 13 },
	["'"] = { 12, 4, 8, 0, 0, 0, 0 },
	["("] = { 2, 4, 8, 8, 8, 4, 2 },
	[")"] = { 8, 4, 2, 2, 2, 4, 8 },
	["*"] = { 0, 4, 21, 14, 21, 4, 0 },
	["+"] = { 0, 4, 4, 31, 4, 4, 0 },
	[","] = { 0, 0, 0, 0, 12, 4, 8 },
	["-"] = { 0, 0, 0, 31, 0, 0, 0 },
	["."] = { 0, 0, 0, 0, 0, 12, 12 },
	["/"] = { 0, 1, 2, 4, 8, 16, 0 },
	["0"] = { 14, 17, 19, 21, 25, 17, 14 },
	["1"] = { 4, 12, 4, 4, 4, 4, 14 },
	["2"] = { 14, 17, 1, 2, 4, 8, 31 },
	["3"] = { 31, 2, 4, 2, 1, 17, 14 },
	["4"] = { 2, 6, 10, 18, 31, 2, 2 },
	["5"] = { 31, 16, 30, 1, 1, 17, 14 },
	["6"] = { 6, 8, 16, 30, 17, 17, 14 },
	["7"] = { 31, 1, 2, 4, 8, 8, 8 },
	["8"] = { 14, 17, 17, 14, 17, 17, 14 },
	["9"] = { 14, 17, 17, 15, 1, 2, 12 },
	[":"] = { 0, 12, 12, 0, 12, 12, 0 },
	[";"] = { 0, 12, 12, 0, 12, 4, 8 },
	["<"] = { 2, 4, 8, 16, 8, 4, 2 },
	["="] = { 0, 0, 31, 0, 31, 0, 0 },
	[">"] = { 8, 4, 2, 1, 2, 4, 8 },
	["?"] = { 14, 17, 1, 2, 4, 0, 4 },
	["@"] = { 14, 17, 1, 13, 21, 21, 14 },
	["A"] = { 14, 17, 17, 17, 31, 17, 17 },
	["B"] = { 30, 17, 17, 30, 17, 17, 30 },
	["C"] = { 14, 17, 16, 16, 16, 17, 14 },
	["D"] = { 28, 18, 17, 17, 17, 18, 28 },
	["E"] = { 31, 16, 16, 30, 16, 16, 31 },
	["F"] = { 31, 16, 16, 30, 16, 16, 16 },
	["G"] = { 14, 17, 16, 23, 17, 17, 15 },
	["H"] = { 17, 17, 17, 31, 17, 17, 17 },
	["I"] = { 14, 4, 4, 4, 4, 4, 14 },
	["J"] = { 7, 2, 2, 2, 2, 18, 12 },
	["K"] = { 17, 18, 20, 24, 20, 18, 17 },
	["L"] = { 16, 16, 16, 16, 16, 16, 31 },
	["M"] = { 17, 27, 21, 21, 17, 17, 17 },
	["N"] = { 17, 17, 25, 21, 19, 17, 17 },
	["O"] = { 14, 17, 17, 17, 17, 17, 14 },
	["P"] = { 30, 17, 17, 30, 16, 16, 16 },
	["Q"] = { 14, 17, 17, 17, 21, 18, 13 },
	["R"] = { 30, 17, 17, 30, 20, 18, 17 },
	["S"] = { 15, 16, 16, 14, 1, 1, 30 },
	["T"] = { 31, 4, 4, 4, 4, 4, 4 },
	["U"] = { 17, 17, 17, 17, 17, 17, 14 },
	["V"] = { 17, 17, 17, 17, 17, 10, 4 },
	["W"] = { 17, 17, 17, 21, 21, 21, 10 },
	["X"] = { 17, 17, 10, 4, 10, 17, 17 },
	["Y"] = { 17, 17, 17, 10, 4, 4, 4 },
	["Z"] = { 31, 1, 2, 4, 8, 16, 31 },
	["["] = { 14, 8, 8, 8, 8, 8, 14 },
	["\\"] = { 0, 16, 8, 4, 2, 1, 0 },
	["]"] = { 14, 2, 2, 2, 2, 2, 14 },
	["^"] = { 4, 10, 17, 0, 0, 0, 0 },
	["_"] = { 0, 0, 0, 0, 0, 0, 31 },
	["`"] = { 8, 4, 2, 0, 0, 0, 0 },
	["a"] = { 0, 0, 14, 1, 15, 17, 15 },
	["b"] = { 16, 16, 22, 25, 17, 17, 30 },
	["c"] = { 0, 0, 14, 16, 16, 17, 14 },
	["d"] = { 1, 1, 13, 19, 17, 17, 15 },
	["e"] = { 0, 0, 14, 17, 31, 16, 14 },
	["f"] = { 6, 9, 8, 28, 8, 8, 8 },
	["g"] = { 0, 15, 17, 17, 15, 1, 14 },
	["h"] = { 16, 16, 22, 25, 17, 17, 17 },
	["i"] = { 4, 0, 12, 4, 4, 4, 14 },
	["j"] = { 2, 0, 6, 2, 2, 18, 12 },
	["k"] = { 16, 16, 18, 20, 24, 20, 18 },
	["l"] = { 12, 4, 4, 4, 4, 4, 14 },
	["m"] = { 0, 0, 26, 21, 21, 17, 17 },
	["n"] = { 0, 0, 22, 25, 17, 17, 17 },
	["o"] = { 0, 0, 14, 17, 17, 17, 14 },
	["p"] = { 0, 0, 30, 17, 30, 16, 16 },
	["q"] = { 0, 0, 13, 19, 15, 1, 1 },
	["r"] = { 0, 0, 22, 25, 16, 16, 16 },
	["s"] = { 0, 0, 14, 16, 14, 1, 30 },
	["t"] = { 8, 8, 28, 8, 8, 9, 6 },
	["u"] = { 0, 0, 17, 17, 17, 19, 13 },
	["v"] = { 0, 0, 17, 17, 17, 10, 4 },
	["w"] = { 0, 0, 17, 17, 21, 21, 10 },
	["x"] = { 0, 0, 17, 10, 4, 10, 17 },
	["y"] = { 0, 0, 17, 17, 15, 1, 14 },
	["z"] = { 0, 0, 31, 2, 4, 8, 31 },
	["{"] = { 2, 4, 4, 8, 4, 4, 2 },
	["|"] = { 4, 4, 4, 4, 4, 4, 4 },
	["}"] = { 8, 4, 4, 2, 4, 4, 8 },
	["~"] = { 0, 0, 8, 21, 2, 0, 0 },

	-- The MB1's 62 "special" characters, in the order of its data sheet.
	["€"] = { 7, 8, 30, 8, 30, 8, 7 },
	["ƒ"] = { 2, 5, 4, 14, 4, 20, 8 },
	["†"] = { 4, 4, 31, 4, 4, 4, 4 },
	["‡"] = { 4, 4, 31, 4, 31, 4, 4 },
	["Š"] = { 10, 4, 15, 16, 14, 1, 30 },
	["‹"] = { 0, 2, 4, 8, 4, 2, 0 },
	["Œ"] = { 15, 20, 20, 23, 20, 20, 15 },
	["›"] = { 0, 8, 4, 2, 4, 8, 0 },
	["Ÿ"] = { 10, 0, 17, 10, 4, 4, 4 },
	["¡"] = { 4, 0, 0, 4, 4, 4, 4 },
	["¢"] = { 4, 14, 21, 20, 21, 14, 4 },
	["£"] = { 6, 9, 8, 30, 8, 8, 31 },
	["¥"] = { 17, 10, 31, 4, 31, 4, 4 },
	["¦"] = { 4, 4, 4, 0, 4, 4, 4 },
	["§"] = { 15, 16, 14, 17, 14, 1, 30 },
	["«"] = { 0, 5, 10, 20, 10, 5, 0 },
	["¯"] = { 31, 0, 0, 0, 0, 0, 0 },
	["º"] = { 14, 10, 14, 0, 0, 0, 0 },
	["±"] = { 4, 4, 31, 4, 4, 0, 31 },
	["µ"] = { 0, 17, 17, 19, 29, 16, 16 },
	["¶"] = { 15, 21, 21, 13, 5, 5, 5 },
	["»"] = { 0, 20, 10, 5, 10, 20, 0 },
	["¼"] = { 17, 18, 20, 8, 21, 7, 1 },
	["½"] = { 17, 18, 20, 11, 17, 2, 3 },
	["¿"] = { 4, 0, 4, 8, 16, 17, 14 },
	["À"] = { 8, 4, 14, 17, 31, 17, 17 },
	["Á"] = { 2, 4, 14, 17, 31, 17, 17 },
	["Â"] = { 4, 10, 14, 17, 31, 17, 17 },
	["Ã"] = { 14, 0, 14, 17, 31, 17, 17 },
	["Ä"] = { 10, 0, 14, 17, 31, 17, 17 },
	["Å"] = { 4, 10, 4, 14, 17, 31, 17 },
	["Æ"] = { 15, 20, 20, 31, 20, 20, 23 },
	["Ç"] = { 14, 17, 16, 17, 14, 4, 12 },
	["È"] = { 8, 4, 31, 16, 30, 16, 31 },
	["É"] = { 2, 4, 31, 16, 30, 16, 31 },
	["Ê"] = { 4, 10, 31, 16, 30, 16, 31 },
	["Ë"] = { 10, 0, 31, 16, 30, 16, 31 },
	["Ì"] = { 8, 4, 14, 4, 4, 4, 14 },
	["Í"] = { 2, 4, 14, 4, 4, 4, 14 },
	["Î"] = { 4, 10, 14, 4, 4, 4, 14 },
	["Ï"] = { 10, 0, 14, 4, 4, 4, 14 },
	["Ð"] = { 14, 9, 9, 29, 9, 9, 14 },
	["Ñ"] = { 14, 0, 17, 25, 21, 19, 17 },
	["Ò"] = { 8, 4, 14, 17, 17, 17, 14 },
	["Ó"] = { 2, 4, 14, 17, 17, 17, 14 },
	["Ô"] = { 4, 10, 14, 17, 17, 17, 14 },
	["Õ"] = { 14, 0, 14, 17, 17, 17, 14 },
	["Ö"] = { 10, 0, 14, 17, 17, 17, 14 },
	["×"] = { 0, 17, 10, 4, 10, 17, 0 },
	["Ø"] = { 1, 14, 19, 21, 25, 14, 16 },
	["Ù"] = { 8, 4, 17, 17, 17, 17, 14 },
	["Ú"] = { 2, 4, 17, 17, 17, 17, 14 },
	["Û"] = { 4, 10, 17, 17, 17, 17, 14 },
	["Ü"] = { 10, 0, 17, 17, 17, 17, 14 },
	["Ý"] = { 2, 4, 17, 10, 4, 4, 4 },
	["Þ"] = { 16, 30, 17, 17, 30, 16, 16 },
	["÷"] = { 0, 4, 0, 31, 0, 4, 0 },
	["Σ"] = { 31, 16, 8, 4, 8, 16, 31 },
	["Ω"] = { 14, 17, 17, 17, 10, 10, 27 },
	["Ψ"] = { 21, 21, 21, 14, 4, 4, 4 },
	["π"] = { 0, 0, 31, 10, 10, 10, 10 },
	["™"] = { 31, 4, 4, 17, 27, 21, 17 },
}

-- Characters that look like one of the above, such as the quotes and dashes of text from a document
local alike = {
	["‘"] = "'", ["’"] = "'", ["“"] = "\"", ["”"] = "\"", ["–"] = "-", ["—"] = "-", ["°"] = "º", ["μ"] = "µ",
}

-- string.upper only knows A to Z.
local capitals = {
	["à"] = "À", ["á"] = "Á", ["â"] = "Â", ["ã"] = "Ã", ["ä"] = "Ä", ["å"] = "Å", ["æ"] = "Æ", ["ç"] = "Ç",
	["è"] = "È", ["é"] = "É", ["ê"] = "Ê", ["ë"] = "Ë", ["ì"] = "Ì", ["í"] = "Í", ["î"] = "Î", ["ï"] = "Ï",
	["ð"] = "Ð", ["ñ"] = "Ñ", ["ò"] = "Ò", ["ó"] = "Ó", ["ô"] = "Ô", ["õ"] = "Õ", ["ö"] = "Ö", ["ø"] = "Ø",
	["ù"] = "Ù", ["ú"] = "Ú", ["û"] = "Û", ["ü"] = "Ü", ["ý"] = "Ý", ["ÿ"] = "Ÿ", ["þ"] = "Þ", ["œ"] = "Œ",
	["š"] = "Š", ["σ"] = "Σ", ["ω"] = "Ω", ["ψ"] = "Ψ",
}

-- A character that isn't ASCII is a byte from 194 up, followed by one to three from 128 to 191 (UTF-8).
---@param text string
---@return string
local function upper( text )
	return ( string.gsub( string.upper( text ), "[\194-\244][\128-\191]+", capitals ) )
end

local GLYPH_WIDTH, GLYPH_HEIGHT = 5, 7

-- A solid arrow is the width of two Standard letters in either weight, and has no gap after it. Each
-- row is where the arrow pointing left starts and how long it is.
local ARROW_WIDTH = 12
local arrowRows = { { 3, 9 }, { 2, 9 }, { 1, 9 }, { 0, 9 }, { 1, 9 }, { 2, 9 }, { 3, 9 } }

local pow = {}
for i = 0, 31 do pow[i] = 2 ^ i end

-- Glyphs as columns, and the arrows.
local glyphColumns = {}
for character, rows in pairs( glyphs ) do
	local columns = {}
	for x = 1, GLYPH_WIDTH do
		local bits = 0
		for y = 1, GLYPH_HEIGHT do
			if ( math.floor( rows[y] / pow[GLYPH_WIDTH - x] ) % 2 == 1 ) then bits = bits + pow[y - 1] end
		end
		columns[x] = bits
	end
	glyphColumns[character] = columns
end

local arrowColumns = { Left = {}, Right = {} }
for x = 1, ARROW_WIDTH do
	local bits = 0
	for y = 1, GLYPH_HEIGHT do
		local first, length = arrowRows[y][1], arrowRows[y][2]
		if ( x > first and x <= first + length ) then bits = bits + pow[y - 1] end
	end
	arrowColumns.Left[x] = bits
	arrowColumns.Right[ARROW_WIDTH + 1 - x] = bits
end

-- Turns text into columns of pixels.
---@param text string
---@param bold? boolean
---@return PhotonMatrixPage
function Matrix.RenderText( text, bold )
	local columns = {}
	local weight = bold and 2 or 1
	-- Arrows are as far apart in either weight.
	if ( not string.find( text, "[^<> ]" ) ) then weight = 1 end
	-- The gap after the last letter isn't part of the text's width.
	local gap = 0
	local i = 1
	while ( i <= #text ) do
		local pair = string.sub( text, i, i + 1 )
		if ( pair == "<<" or pair == ">>" ) then
			local arrow = ( pair == "<<" ) and arrowColumns.Left or arrowColumns.Right
			for x = 1, ARROW_WIDTH do columns[#columns + 1] = arrow[x] end
			gap = 0
			i = i + 2
		else
			local character = string.match( text, "^.[\128-\191]*", i )
			i = i + #character
			character = alike[character] or character
			-- An LCD has lowercase letters, but none with accents.
			local glyph = glyphColumns[character] or glyphColumns[capitals[character]]
			if ( not glyph ) then
				warnOnce( "There is no letter for [%s] (in [%s]).", character, text )
				glyph = glyphColumns["?"]
			end
			for x = 1, GLYPH_WIDTH do
				for _ = 1, weight do columns[#columns + 1] = glyph[x] end
			end
			for _ = 1, weight do columns[#columns + 1] = 0 end
			gap = weight
		end
	end
	return { Text = text, Columns = columns, Width = #columns - gap, Gap = gap }
end

--[[
		Messages
--]]

local DEFAULTS = { Font = "Auto", Effect = "Auto", Direction = "Left", Speed = 58, On = 1, Off = 0.17, Align = "Center" }
-- Measured from Federal Signal's film of the MB1's split arrow.
local EFFECT_DEFAULTS = { Slide = { Speed = 32, Off = 0.5 } }
-- What each page can set for itself.
local PAGE_KEYS = { "Effect", "Direction", "Speed", "On", "Off" }

local allowed = {
	Font = { Auto = true, Standard = true, Bold = true },
	Effect = { Auto = true, Steady = true, Flash = true, Scroll = true, Loop = true, Wipe = true, Slide = true },
	Direction = { Left = true, Right = true, Out = true },
	Align = { Center = true, Left = true, Right = true },
}

-- The first valid value that was set.
local function setting( key, default, ... )
	for i = 1, select( "#", ... ) do
		local value = select( i, ... )
		if ( value ~= nil ) then
			if ( isnumber( default ) ) then value = tonumber( value ) end
			if ( ( value ~= nil ) and not ( allowed[key] and not allowed[key][value] ) ) then
				return isnumber( default ) and math.max( value, 0 ) or value
			end
			warn( "[%s] is not a valid %s for a message.", tostring( ( select( i, ... ) ) ), key )
		end
	end
	return default
end

-- Returns a message with a list of texts in Text, and how each is shown in Pages, whatever way it was
-- written.
---@param message string | string[] | PhotonMatrixMessage
---@return table
function Matrix.Normalize( message )
	if ( not istable( message ) ) then message = { tostring( message ) } end
	local text = message.Text
	if ( text == nil ) then text = message end
	if ( not istable( text ) ) then text = { text } end

	local result = {
		Font = setting( "Font", DEFAULTS.Font, message.Font ),
		Align = setting( "Align", DEFAULTS.Align, message.Align ),
		Text = {}, Pages = {},
		-- If a page has settings of its own, the pages stay apart.
		Mixed = false
	}
	for i = 1, math.max( #text, 1 ) do
		local own = text[i]
		if ( istable( own ) ) then
			result.Mixed = true
		else
			own = { Text = own }
		end
		result.Text[i] = tostring( own.Text or "" )
		local page = {}
		for _, key in ipairs( PAGE_KEYS ) do
			local effectDefaults = EFFECT_DEFAULTS[page.Effect]
			page[key] = setting( key, effectDefaults and effectDefaults[key] or DEFAULTS[key], own[key], message[key] )
		end
		if ( ( page.Direction == "Out" ) and ( page.Effect ~= "Slide" ) ) then
			warn( "Only Slide can move [Out] (in [%s]).", result.Text[i] )
			page.Direction = DEFAULTS.Direction
		end
		result.Pages[i] = page
	end
	return result
end

-- Works out how long a page is shown.
---@param page PhotonMatrixPage
---@param off number
---@param columns integer The board's width in pixels.
---@param alone boolean If it's the message's only page.
local function timePage( page, off, columns, alone )
	local effect, speed = page.Effect, page.Speed
	if ( effect == "Scroll" ) then
		page.Duration = ( page.Width + columns ) / speed
	elseif ( effect == "Loop" ) then
		page.Duration = alone and ( math.max( #page.Columns, 1 ) / speed ) or page.On
	elseif ( effect == "Steady" ) then
		page.Duration = page.On
	elseif ( effect == "Wipe" ) then
		page.Travel = columns / speed
		page.Duration = page.Travel * 2 + page.On + off
	elseif ( effect == "Slide" ) then
		local inward, outward = columns - page.Offset, page.Offset + page.Width
		if ( page.Direction == "Right" ) then
			inward, outward = outward, inward
		elseif ( page.Direction == "Out" ) then
			page.Middle = math.floor( columns / 2 )
			inward, outward = page.Middle - page.Offset, columns - page.Middle
		end
		page.Travel = inward / speed
		page.Duration = page.Travel + page.On + outward / speed + off
	else
		page.Duration = page.On + off
	end
	page.Duration = math.max( page.Duration, 0.05 )
end

-- Lays a message out for a board.
---@param message string | string[] | PhotonMatrixMessage
---@param columns integer The board's width in pixels.
---@param uppercase? boolean If the board only has capital letters.
---@param mirror? boolean If a message that doesn't set Mirror is mirrored.
---@return PhotonMatrixProgram
function Matrix.Compile( message, columns, uppercase, mirror )
	local source = Matrix.Normalize( message )
	local program = { Columns = columns, Pages = {}, Duration = 0, Mirror = mirror or false }
	if ( istable( message ) and ( message.Mirror ~= nil ) ) then program.Mirror = message.Mirror end

	local texts = {}
	for i = 1, #source.Text do texts[i] = uppercase and upper( source.Text[i] ) or source.Text[i] end

	-- Every page has the same weight, or a message would change size as it flashes. Text that runs
	-- across the board doesn't have to fit.
	local bold = source.Font ~= "Standard"
	local fits = {}
	local allFit
	repeat
		allFit = true
		for i = 1, #texts do
			local effect = source.Pages[i].Effect
			program.Pages[i] = Matrix.RenderText( texts[i], bold )
			fits[i] = program.Pages[i].Width <= columns
			if ( ( not fits[i] ) and ( effect ~= "Scroll" ) and ( effect ~= "Loop" ) ) then allFit = false end
		end
		local again = bold and ( not allFit ) and ( source.Font == "Auto" )
		if ( again ) then bold = false end
	until ( not again )

	-- Pages that scroll do so as one text. What has to scroll in either weight does so in Bold.
	local first = source.Pages[1].Effect
	if ( ( not source.Mixed ) and ( ( first == "Scroll" ) or ( ( first == "Auto" ) and ( not allFit ) ) ) ) then
		program.Pages = { Matrix.RenderText( table.concat( texts, "  " ), source.Font ~= "Standard" ) }
		fits[1] = false
	end

	local count = #program.Pages
	for i = 1, count do
		local page, settings = program.Pages[i], source.Pages[i]
		page.Effect, page.Direction = settings.Effect, settings.Direction
		page.Speed, page.On = math.max( settings.Speed, 1 ), settings.On
		if ( page.Effect == "Auto" ) then
			if ( not fits[i] ) then page.Effect = "Scroll" else page.Effect = ( count > 1 ) and "Flash" or "Steady" end
		end

		if ( source.Align == "Left" ) then
			page.Offset = 0
		elseif ( source.Align == "Right" ) then
			page.Offset = columns - page.Width
		else
			-- The MB1 counts the gap after the last letter when it centers.
			page.Offset = math.floor( ( columns - #page.Columns ) / 2 )
			if ( page.Width <= columns ) then page.Offset = math.max( page.Offset, 0 ) end
		end

		timePage( page, settings.Off, columns, count == 1 )
		program.Duration = program.Duration + page.Duration
	end
	return program
end

-- Works out what a board shows. The result only changes when a pixel does, so it also tells if the
-- board has to be drawn again.
---@param program PhotonMatrixProgram
---@param time number Seconds since the message came on.
---@return integer number The page, or 0 for a dark board.
---@return integer offset Where the page starts, in pixels from the board's left.
---@return integer first The first column that shows.
---@return integer last The last column that shows.
function Matrix.Sample( program, time )
	local columns, pages = program.Columns, program.Pages
	local right = columns - 1

	local phase, number = time % program.Duration, 1
	while ( ( number < #pages ) and ( phase >= pages[number].Duration ) ) do
		phase = phase - pages[number].Duration
		number = number + 1
	end

	local page = pages[number]
	local effect, direction, speed, offset = page.Effect, page.Direction, page.Speed, page.Offset

	if ( effect == "Steady" ) then return number, offset, 0, right end

	if ( effect == "Scroll" ) then
		local step = math.floor( phase * speed ) % ( page.Width + columns )
		if ( direction == "Right" ) then return number, step - page.Width, 0, right end
		return number, columns - step, 0, right
	end

	if ( effect == "Loop" ) then
		-- Drawn repeated from here (see Matrix.Draw).
		local length = math.max( #page.Columns, 1 )
		local step = math.floor( phase * speed ) % length
		if ( direction == "Right" ) then return number, step - length, 0, right end
		return number, -step, 0, right
	end

	if ( effect == "Slide" ) then
		-- How far the page is from its place, against the way it moves until it gets there.
		local distance = 0
		if ( phase < page.Travel ) then
			distance = math.floor( phase * speed ) - math.floor( page.Travel * speed + 0.5 )
		elseif ( phase >= page.Travel + page.On ) then
			distance = math.floor( ( phase - page.Travel - page.On ) * speed ) + 1
		end
		if ( direction == "Right" ) then
			offset = offset + distance
			if ( offset > right ) then return 0, 0, 0, right end
		else
			-- With Out, this is where the left half is (see Matrix.Draw).
			offset = offset - distance
			if ( page.Middle and ( distance >= columns - page.Middle ) ) then return 0, 0, 0, right end
			if ( offset + page.Width <= 0 ) then return 0, 0, 0, right end
		end
		return number, offset, 0, right
	end

	if ( effect ~= "Wipe" ) then
		if ( phase < page.On ) then return number, offset, 0, right end
		return 0, 0, 0, right
	end

	local first, last = 0, right
	if ( phase < page.Travel ) then
		last = math.floor( phase * speed )
	elseif ( phase >= page.Travel + page.On ) then
		first = math.floor( ( phase - page.Travel - page.On ) * speed ) + 1
	end
	if ( first > right ) then return 0, 0, 0, right end
	if ( direction == "Left" ) then first, last = right - last, right - first end
	return number, offset, first, last
end

-- Calls drawRect( x, y, width, height ) for the lit pixels, joined into runs.
---@param program PhotonMatrixProgram
---@param number integer The page.
---@param offset integer
---@param first integer
---@param last integer
---@param drawRect fun( x: integer, y: integer, width: integer, height: integer )
function Matrix.Draw( program, number, offset, first, last, drawRect )
	local page = program.Pages[number]
	if ( not page ) then return end
	local columns, count = page.Columns, #page.Columns
	if ( count == 0 ) then return end
	local loop, middle = page.Effect == "Loop", page.Middle
	local mirror = program.Mirror and program.Columns
	-- Each half of a page that moves out from the middle stays on its own side. The right one is as far
	-- from its place as the left one.
	local half = middle and ( middle - page.Offset )
	local rightOffset = middle and ( page.Offset * 2 - offset )

	for y = 0, GLYPH_HEIGHT - 1 do
		local bit = pow[y]
		local start
		for x = first, last + 1 do
			local lit = false
			if ( x <= last ) then
				local index = x - offset
				if ( loop ) then
					index = index % count
				elseif ( middle ) then
					if ( x >= middle ) then
						index = x - rightOffset
						if ( index < half ) then index = -1 end
					elseif ( index >= half ) then
						index = -1
					end
				end
				local bits = columns[index + 1]
				lit = ( bits ~= nil ) and ( math.floor( bits / bit ) % 2 == 1 )
			end
			if ( lit ) then
				start = start or x
			elseif ( start ) then
				drawRect( mirror and ( mirror - x ) or start, y, x - start, 1 )
				start = nil
			end
		end
	end
end

--[[
		Component options
--]]

-- Returns what a component option was given as one message: several texts are pages, and one table is
-- a message of its own.
---@return string | string[] | PhotonMatrixMessage | nil
function Matrix.FromArguments( ... )
	local arguments = { ... }
	if ( #arguments == 0 ) then return nil end
	if ( #arguments == 1 ) then return arguments[1] end
	return arguments
end

if SERVER then return end

--[[
		Render targets
--]]

-- Render targets can't be deleted, so a board that goes dark gives its own back for another one.
local free = {}
Matrix.SurfaceCount = Matrix.SurfaceCount or 0

-- A pixel of the target is a pixel of the board, so it mustn't be blended with its neighbors.
local TEXTURE_FLAGS = bit.bor( 1, 4, 8, 256, 512 )		-- point sampled, clamped, no mipmaps or lower detail

local function powerOfTwo( value )
	local result = 1
	while ( result < value ) do result = result * 2 end
	return result
end

---@class PhotonMatrixSurface
---@field Texture ITexture
---@field Material IMaterial

-- Returns a render target of a board's own, and a material that draws it.
---@param columns integer
---@param rows integer
---@param additive boolean
---@return PhotonMatrixSurface
function Matrix.AcquireSurface( columns, rows, additive )
	local width, height = powerOfTwo( columns ), powerOfTwo( rows )
	local kind = width .. "x" .. height .. ( additive and "a" or "" )
	local pool = free[kind]
	if ( pool and #pool > 0 ) then return table.remove( pool ) end

	Matrix.SurfaceCount = Matrix.SurfaceCount + 1
	local name = "photon2_matrix_" .. Matrix.SurfaceCount .. "_" .. kind
	local texture = GetRenderTargetEx( name, width, height, RT_SIZE_NO_CHANGE, MATERIAL_RT_DEPTH_NONE, TEXTURE_FLAGS, 0, IMAGE_FORMAT_BGRA8888 )
	local material = CreateMaterial( name, "UnlitGeneric", {
		["$basetexture"] = texture:GetName(),
		["$additive"] = additive and 1 or 0,
		-- Drawn a little nearer than it is, as decals are. From a distance, the depth buffer can't tell the
		-- pixels from the board right behind them. There is no $nocull, as they would show through the
		-- housing from the back.
		["$decal"] = 1,
	} )
	material:SetTexture( "$basetexture", texture )
	info( "Created render target %s.", name )
	return { Texture = texture, Material = material, Kind = kind, Width = width, Height = height }
end

---@param surface PhotonMatrixSurface
function Matrix.ReleaseSurface( surface )
	local pool = free[surface.Kind]
	if ( not pool ) then
		pool = {}
		free[surface.Kind] = pool
	end
	pool[#pool + 1] = surface
end

-- Boards draw again after this changes, as resizing the game's window empties render targets.
Matrix.Generation = Matrix.Generation or 0
hook.Add( "OnScreenSizeChanged", "Photon2.Matrix:Redraw", function()
	Matrix.Generation = Matrix.Generation + 1
end )
