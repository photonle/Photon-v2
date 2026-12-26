"""
The layout of materials/photon/lights/sos_nforce_mesh.png, the texture the SoundOff
Signal nForce light meshes are drawn with when lit. lit_texture.py paints it and
derive_lights.py maps the meshes onto it.

Every part of a light is mapped by its own normalized coordinates across a region, so
every size of module and stretch of corner reflector shares the one picture.
"""

SIZE = ( 512, 256 )

# Each region as ( left, top, right, bottom ) in pixels.
REGIONS = {
	# A straight module's reflector seen from in front: the 2D light's detail picture.
	"main": ( 16, 16, 356, 108 ),
	# A stretch of an end's reflector seen from in front: the 2D corner light's picture.
	"corner": ( 16, 124, 160, 216 ),
	# The underside of the LED board above a straight module: its back edge along the
	# top of the region, the lens side along the bottom.
	"board_main": ( 176, 124, 432, 156 ),
	# The same above a stretch of an end's reflector.
	"board_corner": ( 176, 172, 272, 204 ),
	# Flat full color, for the takedown optics.
	"white": ( 448, 124, 480, 156 ),
}

# Meshes are mapped this far inside a region's edges.
INSET = 1.0

# How many LEDs the board regions show.
BOARD_LEDS = { "board_main": 12, "board_corner": 3 }


def uv( region, s, t ):
	"""Where the point ( s, t ) of a region is, as an SMD's ( u, v ). s runs 0 to 1 from the
	region's left to its right and t from its top to its bottom; an SMD's v runs up."""
	left, top, right, bottom = REGIONS[region]
	s = min( max( s, 0.0 ), 1.0 )
	t = min( max( t, 0.0 ), 1.0 )
	column = left + INSET + s * ( right - left - 2 * INSET )
	row = top + INSET + t * ( bottom - top - 2 * INSET )
	return ( column / SIZE[0], 1 - row / SIZE[1] )
