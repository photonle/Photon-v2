"""
Builds the Whelen Justice's textures into materials/schmal/photon/whelen_justice/:

	detail.vtf, detail_nm.vtf          from detail.png (the normal map from its shading), with the
	                                   metals drawn into its free space (FINISHES)
	detail_exp.vtf                     how each of its parts shines (FINISHES)
	lens.vtf, lens_nm.vtf              from lens_pattern.png: the dome tops and their ribs
	lens_wall.vtf, lens_wall_nm.vtf    drawn here: the dome walls (see WALL_V in ../build_justice.py)
	lens_cap.vtf, lens_cap_nm.vtf      drawn here: the frosted caps under the dome tops (CAP_V)
	optic.vtf, optic_nm.vtf            drawn here: the linear modules' fluted rods
	con3_lens.vtf, con3_lens_nm.vtf    drawn here: the Con-3s' fluted lenses
	clear.vtf                          drawn here: the look of the plain clear moldings (the LR11s' optics)

The model's UVs point at regions of detail.png and lens_pattern.png (DETAIL and LENS_* in
../build_justice.py), so redraw inside a region rather than moving it.

Source blends the shine of the clear parts by their alpha too, so more alpha also brightens
the reflections: change the shine in lens.vmt and lens_wall.vmt along with it. The normal
maps' green points down the image, as Source reads it.

One material, detail, draws every opaque part but the black base, so what makes a
part metal or plastic is in its textures, by region: detail.vtf's alpha is how much
it reflects (the env map), detail_nm.vtf's how much it shines (the phong), and
detail_exp.vtf holds the shine's exponent (red), how much the part's own color tints
it (green) and its rim light (alpha). The numbers are in FINISHES.

Needs numpy, Pillow and VTFCmd (from VTFEdit): set VTFCMD to it, or have it on
PATH or in one of VTFCMD_DIRS.

Usage (from this folder):

	python make_textures.py
"""

import math
import os
import shutil
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

sys.dont_write_bytecode = True
HERE = os.path.dirname( os.path.abspath( __file__ ) )
sys.path.insert( 0, os.path.dirname( HERE ) )
import build_justice as bj  # noqa: E402

ADDON = os.path.normpath( os.path.join( HERE, "..", "..", "..", ".." ) )
OUT = os.path.join( ADDON, "materials", "schmal", "photon", "whelen_justice" )
VTFCMD_DIRS = ( r"C:\Program Files\VMT Editor", r"C:\Program Files\VTFEdit", r"C:\Program Files (x86)\Nem's Tools\VTFEdit\x64" )

# Clear plastic: ( gray, alpha )
CLEAR = ( 20.0, 109.0 )

# Dome tops (lens): a thin pale skin over the frost of the caps under them.
TOP = ( 60.0, 44.0 )
RIB = ( 150.0, 72.0 )
RIB_SLOPE = 1.0             # steepness of a rib's sides in the normal map

# Dome caps (lens_cap): a sheet of frosted glass under each dome's top (see CAP_V in
# ../build_justice.py), with a bevel round it. What is inside shows as soft shapes.
CAP_SIZE = 256
CAP_FROST = ( 122.0, 206.0 )    # the fill's gray and alpha
CAP_CLOUD = ( 6.0, 7.0 )        # how much they wander, as soft clouds
CAP_BEVEL_LIGHT = ( 176.0, 222.0 )  # the bevel's outer edge, catching the light
CAP_BEVEL_FACE = ( 150.0, 214.0 )   # its face, at the top of its slope
CAP_BEVEL_DARK = ( 98.0, 212.0 )    # the shadow line along its inner edge
CAP_BEVEL_TILT = 38.0           # degrees its face leans outward

# Dome walls (lens_wall): WALL_SIZE[0] across a tile, the two walls one over the other
WALL_SIZE = ( 1024, 1024 )
END_FLUTES = 8              # flutes across a tile of the ends' wall (bj.WALL_TILE)
FLUTE_TILT = 62.0           # degrees a flute's face turns at its edges, so a valley is nearly a fold
FLUTE_CREST = ( 40.0, 76.0 )    # gray and alpha added along a flute's crest: a light stripe down each flute
FLUTE_STRIPE = ( 0.3, 0.85 )    # where the stripe fades in and is full, from a valley (0) to the crest (1)
SIDE_TEETH = 29             # the comb's teeth across a tile of a side's wall (bj.SIDE_TILE)
COMB_DROP = 0.24            # how far a tooth hangs down the wall from the roll, inches
TOOTH_W = 0.115             # a tooth's width, inches
SIDE_RIB_W = 0.09           # the side's upright rib's width, inches
RAISE = 0.6                 # a tooth's or rib's height, as a fraction of its half width
COMB_LOOK = ( 74.0, 192.0 ) # a tooth's or rib's gray and alpha

# The linear and corner modules' rods (optic): a tile wraps once round a rod
OPTIC_SIZE = 128
OPTIC_FLUTES = 4
OPTIC = ( 66.0, 92.0 )
OPTIC_EDGE = ( 26.0, 40.0 )
OPTIC_SLOPE = 0.8

# A Con-3's lens-optic (con3_lens): the texture spans its face once (bj.CON3_LENS). It
# is all but opaque, so what shows through it is painted on: the reflector's cups as
# its flutes smear them. A flute's crest is lighter and more opaque than its valleys.
CON3_LENS_SIZE = ( 512, 128 )
CON3_FLUTES = 30
CON3_TILT = 68.0            # degrees a flute's face turns at its edges
CON3_VALLEY = ( 62.0, 232.0 )   # gray and alpha down a valley
CON3_CREST = ( 176.0, 252.0 )   # and along a crest
CON3_CREST_W = 1.6          # how narrow a crest's light stripe is (the power of its falloff)
CON3_CUP = ( 0.62, 1.0, 0.74 )  # how bright a cup shows at its middle and its rim, and the body between the cups
CON3_SMEAR = 0.09           # inches the flutes smear what is behind them, sideways

# Clear moldings inside the bar (clear): a ramp up the texture, from the light,
# nearly opaque look of an edge catching the light at the bottom (v = 0) to the plain
# clear of a face at the top. A part picks its look by its v (bj.CLEAR_EDGE and on).
CLEAR_RAMP = ( ( 0.0, 168.0, 228.0 ), ( 0.12, 168.0, 228.0 ), ( 0.3, 112.0, 186.0 ), ( 0.7, 62.0, 128.0 ), ( 1.0, 34.0, 150.0 ) )  # v, gray, alpha

# Reflectors: around one across, mouth (bottom) to back (top) up
REFLECTOR_SIZE = 256
REFLECTOR_RINGS = 7         # faint rings from the mold, mouth to back
REFLECTOR_WAVE = 0.05       # slope of the surface's slight waviness
REFLECTOR_THROAT = 0.3      # how much darker the back is than the mouth

# detail_nm: slope per step of detail.png's shading, after a blur of DETAIL_BLUR pixels
DETAIL_SLOPE = 1.6
DETAIL_BLUR = 0.8

# How the parts on the detail sheet look: their gray (the reflectors' is what their own
# drawing is multiplied by), and, times detail.vmt's settings, their reflections, their
# shine, its exponent, how much their color tints it, and their rim light. "" is
# everything detail.png draws.
FINISHES = {
	"": ( None, 0.0, 0.556, 12.0, 0.0, 0.0 ),
	"chrome": ( 84.0, 1.0, 0.778, 1.0, 1.0, 0.6 ),
	"aluminum": ( 182.0, 0.0, 0.0, 1.0, 1.0, 1.0 ),
	"reflector": ( 92.0, 0.875, 1.0, 1.0, 1.0, 0.6 ),
}
EXP_SIZE = 256              # detail_exp.vtf
GUTTER = 8                  # pixels a finish is carried past its region, for the mipmaps


def smoothstep( e0, e1, x ):
	t = np.clip( ( x - e0 ) / ( e1 - e0 ), 0.0, 1.0 )
	return t * t * ( 3 - 2 * t )


def blur( a, sigma ):
	"""Gaussian blur, the edges extended."""
	r = max( 1, int( 3 * sigma + 0.5 ) )
	k = np.exp( -0.5 * ( np.arange( -r, r + 1 ) / sigma ) ** 2 )
	k /= k.sum()
	for axis in ( 0, 1 ):
		pad = [ ( r, r ) if i == axis else ( 0, 0 ) for i in range( 2 ) ]
		p = np.pad( a, pad, mode = "edge" )
		n = a.shape[axis]
		a = sum( k[i] * np.take( p, np.arange( i, i + n ), axis = axis ) for i in range( len( k ) ) )
	return a


def encode_normals( nx, ny ):
	"""RGB of tangent-space normals from their slopes: x to the right, y down the
	image (Source's green), z out of the surface."""
	n = np.stack( ( nx, ny, np.ones_like( nx ) ), axis = -1 )
	n /= np.linalg.norm( n, axis = -1, keepdims = True )
	return np.clip( np.round( ( n + 1 ) * 127.5 ), 0, 255 ).astype( np.uint8 )


def height_normals( h, slope ):
	"""Normals of a height map (rising toward 1): slope scales its change per pixel."""
	dx = ( np.roll( h, -1, 1 ) - np.roll( h, 1, 1 ) ) / 2
	dy = ( np.roll( h, -1, 0 ) - np.roll( h, 1, 0 ) ) / 2
	return encode_normals( -dx * slope, -dy * slope )


def rgba( gray, alpha ):
	g = np.clip( np.round( gray ), 0, 255 ).astype( np.uint8 )
	a = np.clip( np.round( alpha ), 0, 255 ).astype( np.uint8 )
	return np.dstack( ( g, g, g, a ) )


def load_gray( name ):
	img = Image.open( os.path.join( HERE, name ) ).convert( "RGB" )
	return np.asarray( img, dtype = float ).mean( axis = 2 ) / 255.0


def lens():
	"""The dome tops: the ribs drawn white in lens_pattern.png."""
	pattern = load_gray( "lens_pattern.png" )
	rib = blur( pattern, 0.6 )
	color = rgba( TOP[0] + ( RIB[0] - TOP[0] ) * rib, TOP[1] + ( RIB[1] - TOP[1] ) * rib )
	return color, height_normals( blur( pattern, 1.2 ), RIB_SLOPE )


def wall_marks():
	"""Where the wall's parts start up it, as fractions of its length from the dome's
	foot: the wall above the ledge ("wall"), the roll ("roll") and the roll's second
	arc ("roll2"); and its length."""
	prof, marks = bj.dome_profile()
	wall, length = bj.wall_profile()
	return { k: bj.profile_length( prof[:marks[k] + 1] ) / length for k in ( "wall", "roll", "roll2" ) }, length


def capsules( x, f, centers, half_w, f0, f1, length ):
	"""Heights (inches) of upright ribs with round ends, half_w each side of the
	columns at centers (inches across), from f0 to f1 up the wall, over a grid of x
	(inches across) and f (fraction up the wall). A rib's section is a flattened
	half circle, RAISE of its half width high."""
	h = np.zeros_like( x )
	z = f * length
	r = half_w
	for c in centers:
		dz = z - np.clip( z, f0 * length + r, f1 * length )
		d = np.hypot( x - c, dz )
		h = np.maximum( h, RAISE * np.sqrt( np.clip( r * r - d * d, 0.0, None ) ) )
	return h


def lens_wall():
	"""The dome walls, one over the other as bj.WALL_V places them: image row 0 is the
	top of the ends' wall, the middle row the top of the sides'."""
	width, height = WALL_SIZE
	marks, length = wall_marks()
	halves = {}
	for part in ( "end", "side" ):
		v0, v1 = bj.WALL_V[part]
		rows = int( round( height * ( v1 - v0 ) ) )
		tile = bj.WALL_TILE if part == "end" else bj.SIDE_TILE
		px = tile / width                                # inches a pixel across
		py = length / rows                               # inches a pixel up
		x = ( np.arange( width ) + 0.5 ) * px
		f = 1.0 - ( np.arange( rows ) + 0.5 ) / rows     # up the wall, row 0 at its top
		X, F = np.meshgrid( x, f )
		if part == "end":
			# Wide flutes from the ledge up into the roll: each a shallow round face
			# turning FLUTE_TILT at its edges, so neighbours meet in a sharp valley
			on = smoothstep( marks["wall"], marks["wall"] + 0.015, F ) * smoothstep( marks["roll2"], marks["roll"], F )
			across = ( X / tile * END_FLUTES ) % 1.0
			nx = np.tan( np.radians( FLUTE_TILT * ( 2 * across - 1 ) ) ) * on
			ny = np.zeros_like( nx )
			look = smoothstep( *FLUTE_STRIPE, 1 - np.abs( 2 * across - 1 ) ) * on
			gray = CLEAR[0] + FLUTE_CREST[0] * look
			alpha = CLEAR[1] + FLUTE_CREST[1] * look
		else:
			# The comb under the roll, and the upright rib in the tile's middle
			pitch = tile / SIDE_TEETH
			teeth = capsules( X, F, [ ( k + 0.5 ) * pitch for k in range( SIDE_TEETH ) ] + [ -0.5 * pitch, tile + 0.5 * pitch ],
				TOOTH_W / 2, marks["roll"] - COMB_DROP / length, marks["roll"] + 0.01, length )
			rib = capsules( X, F, [ tile / 2 ], SIDE_RIB_W / 2, marks["wall"], marks["roll"] + 0.01, length )
			h = np.maximum( teeth, rib )
			nx = -( np.roll( h, -1, 1 ) - np.roll( h, 1, 1 ) ) / ( 2 * px )
			ny = ( np.roll( h, -1, 0 ) - np.roll( h, 1, 0 ) ) / ( 2 * py ) * -1
			look = np.clip( h / ( RAISE * TOOTH_W / 2 ), 0.0, 1.0 ) ** 0.5
			gray = CLEAR[0] + ( COMB_LOOK[0] - CLEAR[0] ) * look
			alpha = CLEAR[1] + ( COMB_LOOK[1] - CLEAR[1] ) * look
		halves[part] = ( rgba( gray, alpha ), encode_normals( nx, ny ) )
	# The end's wall is the upper half (v 0.5 to 1), so it comes first, from row 0
	color = np.concatenate( ( halves["end"][0], halves["side"][0] ), axis = 0 )
	nm = np.concatenate( ( halves["end"][1], halves["side"][1] ), axis = 0 )
	return color, nm


def lens_cap():
	"""The domes' caps: the bevel's strip along the bottom, its outer edge lowest, and
	the frosted fill above it."""
	n = CAP_SIZE
	( b0, b1 ), ( f0, f1 ) = bj.CAP_V["bevel"], bj.CAP_V["fill"]
	v = 1.0 - ( np.arange( n ) + 0.5 ) / n
	V = np.tile( v[:, None], ( 1, n ) )
	rng = np.random.default_rng( 11 )
	noise = rng.standard_normal( ( n, n ) )
	cloud = blur( np.concatenate( ( noise, noise, noise ), axis = 1 ), 10.0 )[:, n:2 * n]
	cloud /= np.abs( cloud ).max()
	gray = CAP_FROST[0] + CAP_CLOUD[0] * cloud
	alpha = CAP_FROST[1] + CAP_CLOUD[1] * cloud
	# Across the bevel, 0 at its outer edge to 1 at its inner: a light edge, its face
	# darkening down the slope, and a shadow line before the fill
	t = ( V - b0 ) / ( b1 - b0 )
	parts = (
		( 0.0, ( CAP_BEVEL_LIGHT[0], 0.0 ) ), ( 0.05, CAP_BEVEL_LIGHT ), ( 0.16, CAP_BEVEL_LIGHT ), ( 0.24, CAP_BEVEL_FACE ),
		( 0.78, ( CAP_FROST[0] * 0.8, CAP_FROST[1] ) ), ( 0.84, CAP_BEVEL_DARK ), ( 0.93, CAP_BEVEL_DARK ), ( 1.0, CAP_FROST ),
	)
	ts = [ p[0] for p in parts ]
	bevel = V < ( b1 + f0 ) / 2
	gray = np.where( bevel, np.interp( t, ts, [ p[1][0] for p in parts ] ), gray )
	alpha = np.where( bevel, np.interp( t, ts, [ p[1][1] for p in parts ] ), alpha )
	face = smoothstep( 0.16, 0.24, t ) * ( 1 - smoothstep( 0.78, 0.86, t ) ) * bevel
	# The face leans toward its outer edge, which is down the image; the fill's clouds
	# give it a slight unevenness
	ny = np.tan( np.radians( CAP_BEVEL_TILT ) ) * face
	dx = ( np.roll( cloud, -1, 1 ) - np.roll( cloud, 1, 1 ) ) * 1.5 * ~bevel
	dy = ( np.roll( cloud, -1, 0 ) - np.roll( cloud, 1, 0 ) ) * 1.5 * ~bevel
	return rgba( gray, alpha ), encode_normals( -dx, ny - dy )


def flutes( size, count ):
	"""Where each pixel is across its flute (0 to 1), per column."""
	return ( ( np.arange( size ) + 0.5 ) / size * count ) % 1.0


def optic():
	"""The modules' rods: flutes along them."""
	n = OPTIC_SIZE
	U = np.tile( flutes( n, OPTIC_FLUTES ), ( n, 1 ) )
	edge = np.abs( 2 * U - 1 ) ** 6
	color = rgba( OPTIC[0] + OPTIC_EDGE[0] * edge, OPTIC[1] + OPTIC_EDGE[1] * edge )
	return color, encode_normals( np.sin( np.pi * ( U - 0.5 ) ) * OPTIC_SLOPE, np.zeros_like( U ) )


def con3_lens():
	"""A Con-3's lens-optic: upright flutes over the three cups."""
	w, h = CON3_LENS_SIZE
	L, H, depth = bj.CON3_LENS
	y = ( ( np.arange( w ) + 0.5 ) / w * 2 - 1 ) * L
	z = ( 1 - ( np.arange( h ) + 0.5 ) / h * 2 ) * H
	Y, Z = np.meshgrid( y, z )
	# What is behind: each cup darker toward its middle with its LED a light spot,
	# its rim bright, the body between the cups a plain gray
	mid, rim, body = CON3_CUP
	behind = np.full_like( Y, body )
	for yc in bj.CON3_CUPS:
		d = np.hypot( Y - yc, Z ) / bj.CUP_R
		cup = mid + ( rim - mid ) * d ** 2 + 0.5 * np.exp( -( d / 0.2 ) ** 2 )
		behind = np.where( d < 1.0, cup, behind )
	sigma = CON3_SMEAR / ( 2 * L / w )
	r = int( 3 * sigma + 0.5 )
	k = np.exp( -0.5 * ( np.arange( -r, r + 1 ) / sigma ) ** 2 )
	behind = sum( k[i] / k.sum() * np.take( np.pad( behind, ( ( 0, 0 ), ( r, r ) ), mode = "edge" ), np.arange( i, i + w ), axis = 1 ) for i in range( len( k ) ) )
	across = np.tile( flutes( w, CON3_FLUTES ), ( h, 1 ) )
	crest = ( 1 - np.abs( 2 * across - 1 ) ) ** CON3_CREST_W
	gray = ( CON3_VALLEY[0] + ( CON3_CREST[0] - CON3_VALLEY[0] ) * crest ) * behind
	alpha = CON3_VALLEY[1] + ( CON3_CREST[1] - CON3_VALLEY[1] ) * crest
	nx = np.tan( np.radians( CON3_TILT * ( 2 * across - 1 ) ) )
	return rgba( gray, alpha ), encode_normals( nx, np.zeros_like( nx ) )


def clear():
	"""The ramp the clear moldings take their look from. No normal map: the material
	uses a flat one."""
	h = 64
	v = 1.0 - ( np.arange( h ) + 0.5 ) / h
	vs = [ p[0] for p in CLEAR_RAMP ]
	gray = np.interp( v, vs, [ p[1] for p in CLEAR_RAMP ] )
	alpha = np.interp( v, vs, [ p[2] for p in CLEAR_RAMP ] )
	return rgba( np.tile( gray[:, None], ( 1, 8 ) ), np.tile( alpha[:, None], ( 1, 8 ) ) ), None


def reflector():
	"""The chrome reflectors: polished, a little wavy, with faint rings from the mold,
	darker toward the back. Its brightness masks the material's phong."""
	n = REFLECTOR_SIZE
	rng = np.random.default_rng( 7 )
	back = 1.0 - ( np.arange( n ) + 0.5 ) / n            # row 0 is the back (v = 1)
	V = np.tile( back[:, None], ( 1, n ) )
	# Waviness: smooth noise that wraps around the reflector
	noise = rng.standard_normal( ( n, n ) )
	wave = blur( np.concatenate( ( noise, noise, noise ), axis = 1 ), 9.0 )[:, n:2 * n]
	wave /= np.abs( wave ).max()
	rings = 0.5 + 0.5 * np.cos( 2 * np.pi * V * REFLECTOR_RINGS )
	h = wave * 0.6 + rings * 0.4
	dx = ( np.roll( h, -1, 1 ) - np.roll( h, 1, 1 ) ) / 2
	dy = ( np.roll( h, -1, 0 ) - np.roll( h, 1, 0 ) ) / 2
	k = REFLECTOR_WAVE / max( np.abs( dx ).max(), np.abs( dy ).max() )
	nm = encode_normals( -dx * k, -dy * k )
	shine = 0.93 - REFLECTOR_THROAT * V ** 2 + 0.04 * wave - 0.03 * rings
	g = np.clip( np.round( shine * 255 ), 0, 255 ).astype( np.uint8 )
	return np.dstack( ( g, g, g ) ), nm


def detail_normals( pixels ):
	"""detail.png's normal map: its shading as heights, light parts up (the badge's
	letters, a plate's face round its holes, an LED's dome)."""
	gray = pixels[..., :3].astype( float ).mean( axis = 2 ) / 255.0
	return height_normals( blur( gray, DETAIL_BLUR ), DETAIL_SLOPE )


def detail():
	"""The detail sheet: its color with its reflections, its normals with its shine, and
	how that shine looks (see FINISHES)."""
	color = np.asarray( Image.open( os.path.join( HERE, "detail.png" ) ).convert( "RGB" ) )
	normals = detail_normals( color ).copy()
	color = color.copy()
	n = bj.DETAIL_SIZE
	# Reflections, shine, exponent, tint and rim light
	values = np.empty( ( n, n, 5 ) )
	values[:] = FINISHES[""][1:]
	for name, ( gray, *look ) in FINISHES.items():
		if not name:
			continue
		x0, y0, x1, y1 = bj.DETAIL[name]
		area = ( slice( y0 - GUTTER, y1 + GUTTER ), slice( x0 - GUTTER, x1 + GUTTER ) )
		values[area] = look
		if name == "reflector":
			# It closes on itself round the reflector, so its sides carry on into each other
			drawn, bumps = reflector()
			pad = lambda a: np.pad( np.pad( a, ( ( 0, 0 ), ( GUTTER, GUTTER ), ( 0, 0 ) ), mode = "wrap" ), ( ( GUTTER, GUTTER ), ( 0, 0 ), ( 0, 0 ) ), mode = "edge" )
			color[area] = np.round( pad( drawn ) * ( gray / 255.0 ) )
			normals[area] = pad( bumps )
		else:
			color[area] = round( gray )
			normals[area] = ( 128, 128, 255 )
	byte = lambda a: np.clip( np.round( a * 255 ), 0, 255 ).astype( np.uint8 )
	reflects, shines, exponent, tint, rim = np.moveaxis( values, -1, 0 )
	k = n // EXP_SIZE
	small = lambda a: byte( a.reshape( EXP_SIZE, k, EXP_SIZE, k ).mean( axis = ( 1, 3 ) ) )
	# Source reads an exponent of 1 to 150 from the red channel
	look = np.dstack( ( small( ( exponent - 1 ) / 149 ), small( tint ), small( np.zeros_like( tint ) ), small( rim ) ) )
	return np.dstack( ( color, byte( reflects ) ) ), np.dstack( ( normals, byte( shines ) ) ), look


def find_vtfcmd():
	exe = os.environ.get( "VTFCMD" ) or shutil.which( "VTFCmd" )
	for folder in VTFCMD_DIRS:
		if not exe and os.path.isfile( os.path.join( folder, "VTFCmd.exe" ) ):
			exe = os.path.join( folder, "VTFCmd.exe" )
	if not exe:
		sys.exit( "VTFCmd not found: set VTFCMD to it or put it on PATH" )
	return exe


def main():
	exe = find_vtfcmd()
	os.makedirs( OUT, exist_ok = True )
	color, normals, look = detail()
	textures = [ ( "detail", color, () ), ( "detail_nm", normals, ( "NORMAL", ) ), ( "detail_exp", look, () ) ]
	for name, ( color, nm ), flags in (
		( "lens", lens(), () ),
		( "lens_cap", lens_cap(), ( "CLAMPT", ) ),
		( "lens_wall", lens_wall(), ( "CLAMPT", ) ),
		( "optic", optic(), () ),
		( "con3_lens", con3_lens(), ( "CLAMPS", "CLAMPT" ) ),
		( "clear", clear(), ( "CLAMPT", ) ),
	):
		textures.append( ( name, color, flags ) )
		if nm is not None:
			textures.append( ( name + "_nm", nm, flags + ( "NORMAL", ) ) )
	with tempfile.TemporaryDirectory() as tmp:
		for name, pixels, flags in textures:
			src = os.path.join( tmp, name + ".tga" )
			Image.fromarray( pixels ).save( src )
			args = [ exe, "-file", src, "-output", OUT, "-version", "7.2", "-format", "DXT1", "-alphaformat", "DXT5", "-silent" ]
			for flag in flags:
				args += [ "-flag", flag ]
			subprocess.run( args, check = True, stdout = subprocess.DEVNULL )
			if not os.path.isfile( os.path.join( OUT, name + ".vtf" ) ):
				sys.exit( "VTFCmd wrote no %s.vtf" % name )
			print( "%-16s %4d x %-4d %s" % ( name + ".vtf", pixels.shape[1], pixels.shape[0], " ".join( flags ) ) )


if __name__ == "__main__":
	main()
