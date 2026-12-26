"""
The Whelen CenCom Sapphire's layout, shared by build_sapphire.py (the models) and
textures/make_textures.py (the textures), so the geometry and the texture sheets
cannot drift apart: where the buttons, LEDs and slide panel are on the face, the
body sheet's projection and regions, and the sticker designs (STICKERS) with the
default sticker of each button (DEFAULT_STICKERS).

Lengths are inches in the design frame: x to the unit's right (toward HORN), y
toward the top row, z out of the face. The origin is the middle of the face in
plan; heights are in build_sapphire.py.
"""

UNITS = 1.3333          # model units per inch (Source's 0.75" unit)

# Materials: the model's are in MATERIALS (its $cdmaterials), in this order, so a
# sub-material's index is 0 for the body and n for button n's sticker
MATERIALS = "schmal/photon/whelen_cencom_sapphire"
BODY_MATERIAL = "body"
LIGHT_LED = "light_led"         # the lights model: the LEDs,
LIGHT_KEY = "light_key"         # the keycaps' backlight
LIGHT_LEGEND = "light_legend"   # and each sticker's design, lit
# The lights' lit textures, in materials/photon/lights: the same layout in each colour
LIT_TEXTURES = { "green": "whe_sapphire_mesh_g.png", "red": "whe_sapphire_mesh_r.png" }


def sticker_material( n ):
	return "sticker_%02d" % n

# ---------------------------------------------------------------------------
# The face, measured from Whelen's product shot (nearly straight down) with the
# upper housing taken as 6.42" wide
# ---------------------------------------------------------------------------

# Buttons: 1 to 8 the top row, 9 to 13 the middle row, 14 to 18 the bottom row. The
# two short rows sit under the top row's columns 4 to 8.
COLUMN_X = ( -2.541, -1.815, -1.089, -0.363, 0.363, 1.089, 1.815, 2.541 )
ROW_Y = ( 0.915, 0.0, -0.915 )
SHORT_ROW_FIRST_COLUMN = 3      # 0-based column of the short rows' first button
BUTTON_COUNT = 18

KEY_SIZE = ( 0.54, 0.44 )       # a keycap's footprint ( x, y )
KEY_RADIUS = 0.013              # its corners, seen from above: all but square
STICKER_SIZE = ( 0.485, 0.38 )  # a sticker, centred on its cap, in a pocket of this size sunk in the cap's top

LED_DIAMETER = 0.125            # every LED: the end of a silicone cylinder, standing a little out of its hole
LED_ABOVE_KEY = 0.42            # a button's LED, above its centre

# The slide panel: level with the face, left of the short rows, a raised border round it
PANEL = ( -3.03, -0.94, -1.49, 0.61 )   # x0, x1, y0, y1: the border's outer edge
PANEL_RADIUS = 0.12
PANEL_BORDER = 0.04             # the border's width
STATUS_LED = ( -2.674, 0.442 )
POSITION_LED_X = ( -2.665, -2.164, -1.672, -1.180 )     # unlabelled, 1, 2, 3
POSITION_LED_Y = -0.096
NUMERAL_Y = 0.114               # the raised 1 2 3, above their LEDs
TRAFFIC_LED_X0 = -2.81          # the traffic advisor LEDs, left to right
TRAFFIC_LED_PITCH = 0.244
TRAFFIC_LED_COUNT = 8
TRAFFIC_LED_Y = -0.998
SLOT_CENTER = ( -1.853, -0.524 )
SLOT_SIZE = ( 0.655, 0.146 )
# A screw beyond each end of the slot, on its centre line, both the same way from it
SCREW_FROM_SLOT = 0.13          # a screw's centre, out from the slot's end
SCREWS = tuple( ( SLOT_CENTER[0] + side * ( SLOT_SIZE[0] / 2 + SCREW_FROM_SLOT ), SLOT_CENTER[1] ) for side in ( 1, -1 ) )
SCREW_DIAMETER = 0.19
LOGO = ( -2.865, -1.098, -1.453, -1.18 )    # the raised WHELEN: x0, x1, y0, y1

LED_COUNT = BUTTON_COUNT + 1 + len( POSITION_LED_X ) + TRAFFIC_LED_COUNT


def buttons():
	"""( x, y ) of each button's centre, buttons 1 to 18 in order."""
	out = [ ( x, ROW_Y[0] ) for x in COLUMN_X ]
	for y in ROW_Y[1:]:
		out += [ ( x, y ) for x in COLUMN_X[SHORT_ROW_FIRST_COLUMN:] ]
	assert len( out ) == BUTTON_COUNT, "%d buttons, not %d" % ( len( out ), BUTTON_COUNT )
	return out


def leds():
	"""Every LED in light order (the lights model's bodyparts and MeshSubIndex, from
	1): ( label, x, y, on_panel ). 1 to 18 the buttons' LEDs, 19 the status LED, 20 to
	23 the position LEDs (unlabelled, 1, 2, 3), 24 to 31 the traffic LEDs, left to
	right. on_panel: it is one of the slide panel's."""
	out = [ ( "button %d" % ( i + 1 ), x, y + LED_ABOVE_KEY, False ) for i, ( x, y ) in enumerate( buttons() ) ]
	out.append( ( "status", STATUS_LED[0], STATUS_LED[1], True ) )
	for label, x in zip( ( "position off", "position 1", "position 2", "position 3" ), POSITION_LED_X ):
		out.append( ( label, x, POSITION_LED_Y, True ) )
	for k in range( TRAFFIC_LED_COUNT ):
		out.append( ( "traffic %d" % ( k + 1 ), TRAFFIC_LED_X0 + k * TRAFFIC_LED_PITCH, TRAFFIC_LED_Y, True ) )
	assert len( out ) == LED_COUNT, "%d LEDs, not %d" % ( len( out ), LED_COUNT )
	return out


# ---------------------------------------------------------------------------
# The body sheet (body.png, body_height.png: 1024 x 1024)
# ---------------------------------------------------------------------------

BODY_SIZE = 1024
# The top half is the face drawn in place, straight down: a point ( x, y ) of the face
# is at pixel FACE_ORIGIN + FACE_PPI * ( x, -y ). The face, the slide panel and its
# border, and every LED's end are all mapped this way.
FACE_PPI = 150
FACE_ORIGIN = ( 512, 256 )
FACE_RECT = ( 0, 0, BODY_SIZE, BODY_SIZE // 2 )
# The bottom half holds regions, ( x0, y0, x1, y1 ) in pixels. Draw inside a region;
# never move one: the model's UVs point at them.
BODY_REGIONS = {
	"plastic": ( 16, 528, 144, 656 ),       # the housing's sides, flange, lower housing, underside
	"dark": ( 160, 528, 224, 592 ),         # anything unseen
	"slot": ( 160, 608, 224, 672 ),         # the slot's inner walls and floor
	"keycap_top": ( 256, 528, 472, 704 ),   # a keycap's top, whole region
	"keycap_side": ( 256, 720, 472, 752 ),  # a keycap wall: u along it, the top row at the cap's top edge
	"knob_end": ( 496, 528, 684, 704 ),     # the knob's ridge, from above, across the line in the region's middle (region x is
	                                        # design y); the knob's two ends take the plain part above the line
	"knob_side": ( 496, 720, 684, 840 ),    # the knob's two curved flanks, smooth: region top at the ridge
	"screw": ( 704, 528, 832, 656 ),        # the screw head from above
	"metal": ( 704, 672, 832, 800 ),        # the lever's tab
}
KEYCAP_PPI = 400        # keycap_top and keycap_side, pixels an inch


def face_px( x, y ):
	"""The body sheet's pixel of the face point ( x, y )."""
	return ( FACE_ORIGIN[0] + FACE_PPI * x, FACE_ORIGIN[1] - FACE_PPI * y )


# ---------------------------------------------------------------------------
# The lit textures (LIT_TEXTURES), drawn by Photon as they are: the colour is in them.
# The left half is a keycap seen from above, the right half an LED's end.
# ---------------------------------------------------------------------------

LIT_SIZE = ( 256, 128 )
LIT_KEY = ( 4, 4, 124, 124 )    # the keycap's rect, pixels: a lit cap's top spans it, its walls take its edge
LIT_LED = ( 192.0, 64.0, 58.0 ) # the LED's end: centre and radius, pixels; its side takes the rim


# ---------------------------------------------------------------------------
# Stickers (stickers.png: 1024 x 1024, CELLS_ACROSS x CELLS_DOWN cells)
# ---------------------------------------------------------------------------

STICKER_SHEET = 1024
CELL = ( 128, 96 )
CELLS_ACROSS = 8
CELLS_DOWN = 10
CELL_MARGIN = 3         # every design keeps at least this many black pixels at its cell's edge

# Every design in the sheet, row-major from its first cell: the one place a name is
# tied to a cell. To add one, draw it in the next free cell, add its name here, and
# run textures/make_textures.py. The names are also file names, so "aux" can't be one:
# Windows reserves it.
STICKERS = [
	"stby", "rad", "hf", "wail", "yelp", "pier", "man", "horn",
	"arrows", "flash", "cruise", "blank", "take_down", "left_alley", "right_alley", "all",
	"unlock", "gun_lock", "trunk", "low", "hi_lo", "td_flash", "pursuit", "low_power",
	"override", "emerg", "pre_empt", "fr_rr_flash", "corner", "front_ltbar", "rear_ltbar", "rear_strobe",
	"auxiliary", "side_led", "grille_led", "rear_led", "patt", "light_bar", "red", "white",
	"white_cut", "front_cut", "rear_cut", "flood", "dim", "left_arrow", "right_arrow", "k9",
]

# "none" is not in the sheet: it stands for a bare keycap, the sticker material
# swapped for an invisible one.
NONE = "none"
NONE_MATERIAL = "photon/common/blank"

# Each button's sticker unless a vehicle sets another, buttons 1 to 18 (after the
# lit reference unit)
DEFAULT_STICKERS = [
	"stby", "rad", "hf", "wail", "yelp", "pier", "man", "horn",
	"arrows", "flash", "cruise", "blank", "blank",
	"take_down", "left_alley", "right_alley", "all", "unlock",
]


def cell( name ):
	"""The top-left pixel of a design's cell."""
	n = STICKERS.index( name )
	return ( CELL[0] * ( n % CELLS_ACROSS ), CELL[1] * ( n // CELLS_ACROSS ) )


def check_stickers():
	assert len( set( STICKERS ) ) == len( STICKERS ), "a sticker name is listed twice"
	assert NONE not in STICKERS, "%s is not a design" % NONE
	assert len( STICKERS ) <= CELLS_ACROSS * CELLS_DOWN, "more designs than cells"
	assert len( DEFAULT_STICKERS ) == BUTTON_COUNT, "%d default stickers for %d buttons" % ( len( DEFAULT_STICKERS ), BUTTON_COUNT )
	for name in DEFAULT_STICKERS:
		assert name in STICKERS or name == NONE, "default sticker %s is not in STICKERS" % name


check_stickers()
