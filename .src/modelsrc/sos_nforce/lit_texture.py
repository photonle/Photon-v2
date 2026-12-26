"""
Makes materials/photon/lights/sos_nforce_mesh.png, the texture the SoundOff Signal
nForce light meshes are drawn with when lit (see derive_lights.py). atlas.py says what
is where in it.

The reflector regions are the 2D lights' detail textures, sos_nforce_main_detail.png and
sos_nforce_corner3_detail.png, cut to their lit shapes. A mesh is drawn opaque, so black
would show as holes in the light: every texel gets a floor of light (FILL) instead. The
LED board regions are drawn here: a lit board with a row of LEDs.

Usage (needs numpy and Pillow):

	python lit_texture.py
"""

import os
import sys

import numpy as np
from PIL import Image

sys.dont_write_bytecode = True  # keep __pycache__ out of the source tree

import atlas

HERE = os.path.dirname( os.path.abspath( __file__ ) )
LIGHTS = os.path.normpath( os.path.join( HERE, "..", "..", "..", "materials", "photon", "lights" ) )

# The share of the light's color that the darkest texel shows.
FILL = 0.38

# The lit shape in each sprite texture (512 square), as ( left, top, right, bottom ) in
# pixels: what sos_nforce_main_shape.png and sos_nforce_corner3_shape.png show.
SOURCES = {
	"main": ( "sos_nforce_main_detail.png", ( 86, 210, 426, 302 ) ),
	"corner": ( "sos_nforce_corner3_detail.png", ( 184, 210, 328, 302 ) ),
}

# The LED board away from its LEDs, and how far an LED's glow reaches as a share of the
# room each LED has along the board.
BOARD_LEVEL = 0.62
LED_REACH = 0.42

# A region's edge colors are carried this far into the gutter round it, so the smaller
# mips of a distant light do not pick up a seam.
BLEED = 8


def board( width, height, leds ):
	"""A lit board with a row of LEDs along its middle, as shares of the light's color."""
	x = ( np.arange( width ) + 0.5 ) / width * leds
	y = ( np.arange( height ) + 0.5 ) / height - 0.5
	# Distance to the nearest LED, in units of an LED's room, the same along and across.
	along = np.abs( x - np.floor( x ) - 0.5 )[None, :]
	across = ( y * height / ( width / leds ) )[:, None]
	distance = np.hypot( along, across )
	glow = np.clip( 1 - distance / LED_REACH, 0, 1 ) ** 1.5
	return BOARD_LEVEL + ( 1 - BOARD_LEVEL ) * glow


def main():
	lit = np.full( ( atlas.SIZE[1], atlas.SIZE[0] ), FILL )

	parts = {}
	for region, ( name, ( left, top, right, bottom ) ) in SOURCES.items():
		detail = np.asarray( Image.open( os.path.join( LIGHTS, name ) ).convert( "L" ), dtype = np.float64 ) / 255
		parts[region] = FILL + ( 1 - FILL ) * detail[top:bottom, left:right]
	for region, leds in atlas.BOARD_LEDS.items():
		left, top, right, bottom = atlas.REGIONS[region]
		parts[region] = board( right - left, bottom - top, leds )
	left, top, right, bottom = atlas.REGIONS["white"]
	parts["white"] = np.ones( ( bottom - top, right - left ) )

	for region, picture in parts.items():
		left, top, right, bottom = atlas.REGIONS[region]
		if picture.shape != ( bottom - top, right - left ):
			sys.exit( "%s is %d x %d, but its region is %d x %d" % ( region, picture.shape[1], picture.shape[0], right - left, bottom - top ) )
		lit[top - BLEED:bottom + BLEED, left - BLEED:right + BLEED] = np.pad( picture, BLEED, mode = "edge" )

	out = np.round( lit * 255 ).astype( np.uint8 )
	Image.fromarray( np.dstack( [ out ] * 3 ), "RGB" ).save( os.path.join( LIGHTS, "sos_nforce_mesh.png" ) )
	print( "wrote sos_nforce_mesh.png  %d x %d, %.2f to %.2f" % ( out.shape[1], out.shape[0], out.min() / 255, out.max() / 255 ) )


if __name__ == "__main__":
	main()
