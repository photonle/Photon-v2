"""
Makes materials/photon/lights/legacy_module_mesh.png, the texture a Whelen Legacy linear
module's light mesh is drawn with when lit (see derive_lights.py).

It is the 2D light's detail texture, legacy_module_detail.png, lifted off black. The
sprite was added over the bar, so its black was simply no light. A mesh is drawn opaque,
texture times the light's color: black there would paint the trough's slopes and the
gaps between the flutes darker lit than they are unlit, and they would read as holes in
the light. So every texel gets a floor of light and the picture keeps its shape above it.

Usage (needs numpy and Pillow):

	python lit_texture.py
"""

import os

import numpy as np
from PIL import Image

HERE = os.path.dirname( os.path.abspath( __file__ ) )
LIGHTS = os.path.normpath( os.path.join( HERE, "..", "..", "..", "materials", "photon", "lights" ) )

# The share of the light's color that the darkest texel shows. The Valor's lit texture
# uses the same.
FILL = 0.38


def main():
	detail = np.asarray( Image.open( os.path.join( LIGHTS, "legacy_module_detail.png" ) ).convert( "L" ), dtype = np.float64 ) / 255
	lit = np.round( ( FILL + ( 1 - FILL ) * detail ) * 255 ).astype( np.uint8 )
	Image.fromarray( np.dstack( [ lit ] * 3 ), "RGB" ).save( os.path.join( LIGHTS, "legacy_module_mesh.png" ) )
	print( "wrote legacy_module_mesh.png  %d x %d, %.2f to %.2f" % ( lit.shape[1], lit.shape[0], lit.min() / 255, lit.max() / 255 ) )


if __name__ == "__main__":
	main()
