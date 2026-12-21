"""
Builds the Whelen CenCom Sapphire's textures and materials:

	materials/schmal/photon/whelen_cencom_sapphire/
		body.vtf, body_nm.vtf       from body.png and body_height.png
		grain.vtf                   drawn here: the body's fine matte $detail
		stickers.vtf                from stickers.png
		stickers_lit.vtf            stickers.png in the backlight's colour (LEGEND_GLOW)
		body.vmt                    everything but the stickers
		stickers/<name>.vmt         one per design in layout.STICKERS: stickers.vtf with a
		                            $basetexturetransform that picks the design's cell
		stickers_lit/<name>.vmt     the same cell of stickers_lit.vtf, added over the
		                            sticker by the component while the unit is on
		sticker_01.vmt ...          a patch of each button's default design
		sticker_18.vmt              (layout.DEFAULT_STICKERS)
		light_led.vmt, light_key.vmt, light_legend.vmt
		                            placeholders naming the light meshes
	materials/photon/lights/whe_sapphire_mesh_g.png, whe_sapphire_mesh_r.png
	                                drawn here: the lights' lit textures, green and red

body.png, body_height.png and stickers.png are the sapphire_body,
sapphire_body_height and sapphire_stickers frames of the CenCom Sapphire page in
Figma, exported at 1x into this folder. The model's UVs point at their layout
(layout.py): the face in place in body.png's top half at layout.FACE_PPI, regions in
its bottom half, and stickers.png's cells. In body_height.png mid-gray (128) is the
face and white is raised; its slopes give body_nm, whose alpha is the phong mask, set
per region (PHONG_MASK). A source that is missing is replaced by a stand-in drawn
here, marked PLACEHOLDER, with every region and face feature labelled where the model
expects it: rendered on the model, it shows whether the UVs land. Stand-ins are never
written over the sources.

To add a sticker design: draw it in the next free cell of the sapphire_stickers frame
(white on black, at least layout.CELL_MARGIN black pixels at its edge), add its name
to layout.STICKERS, export stickers.png and run this. The model does not change.

Needs numpy, Pillow and VTFCmd (from VTFEdit): set VTFCMD to it, or have it on PATH
or in one of VTFCMD_DIRS.

Usage:

	python make_textures.py                  build from the sources here
	python make_textures.py --placeholder    build from stand-ins, whatever is here
	python make_textures.py --out DIR        write the materials under DIR instead of
	                                         the addon's materials folder
	python make_textures.py --preview DIR    also save every image made as a PNG in DIR
"""

import argparse
import os
import shutil
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.dont_write_bytecode = True
HERE = os.path.dirname( os.path.abspath( __file__ ) )
sys.path.insert( 0, os.path.dirname( HERE ) )
import layout as L  # noqa: E402

ADDON = os.path.normpath( os.path.join( HERE, "..", "..", "..", ".." ) )
VTFCMD_DIRS = ( r"C:\Program Files\VMT Editor", r"C:\Program Files\VTFEdit", r"C:\Program Files (x86)\Nem's Tools\VTFEdit\x64" )
SOURCES = ( "body.png", "body_height.png", "stickers.png" )

# body_nm: slope per step of body_height.png (0 to 1), after a blur of HEIGHT_BLUR pixels
HEIGHT_SLOPE = 4.0
HEIGHT_BLUR = 0.8
# The phong mask (body_nm's alpha), per region; the face and anything outside a region
# take "plastic"
PHONG_MASK = {
	"plastic": 0.55,
	"dark": 0.15,
	"slot": 0.7,
	"keycap_top": 0.3,      # frosted silicone: a soft sheen
	"keycap_side": 0.3,
	"knob_end": 0.6,
	"knob_side": 0.5,
	"screw": 0.7,
	"metal": 1.0,
}

# grain.vtf: a fine, even grain the body's $detail multiplies in (mod2x: mid-gray
# leaves the sheet's colour as drawn). $detailscale is how many times it repeats across
# the sheet, so about 0.4" of the face a repeat.
GRAIN_SIZE = 128
GRAIN_BLUR = 0.9
GRAIN_DEPTH = 0.05      # how far it strays from mid-gray, either way
GRAIN_SCALE = 16
GRAIN_SEED = 5

# The lit textures (layout.LIT_*), one in each colour: a keycap and an LED as Photon
# draws them, so their colours are exactly these, whatever its states' own are.
# A keycap is lit by one LED under it, a little off its middle, so it is not even:
# brightest over the LED (a small hot spot in a wider glow), falling away to a deep, dim
# green at its edges, most at the corners furthest from the LED. A sticker hides the
# middle, so on most buttons this shows as a rim brighter on one side than the other.
LIT_KEY_LED = ( 0.3, -0.1 )     # the LED, from the cap's middle: half widths right, half heights down
LIT_KEY_CORE = 0.45     # the hot spot's reach, in half widths
LIT_KEY_SPREAD = 0.8    # the wider glow's: the smaller, the darker the far side of the rim
LIT_KEY_MIX = ( 0.6, 0.4 )      # the level (0 to 1): this much of the wider glow, this much of the hot spot
# A lit keycap's colour by level, ( level, colour ) rising, and an LED's at its rim and
# at its core. The rim round a sticker runs from level 0.02 (the far corner) to about
# 0.37 (beside the LED), so the stops below 0.4 set its contrast. A red LED is far
# brighter than the backlight.
LIT_KEY_RAMP = {
	"green": ( ( 0.0, ( 5, 45, 16 ) ), ( 0.2, ( 13, 110, 38 ) ), ( 0.36, ( 30, 185, 65 ) ), ( 0.7, ( 95, 232, 105 ) ), ( 1.0, ( 190, 250, 165 ) ) ),
	"red": ( ( 0.0, ( 50, 4, 3 ) ), ( 0.2, ( 125, 10, 6 ) ), ( 0.36, ( 205, 24, 14 ) ), ( 0.7, ( 245, 80, 58 ) ), ( 1.0, ( 255, 180, 150 ) ) ),
}
LIT_LED_COLORS = {
	"green": ( ( 6, 115, 38 ), ( 60, 225, 105 ) ),
	"red": ( ( 225, 0, 0 ), ( 255, 105, 80 ) ),
}
LIT_LED_CORE = 0.4      # the LED's bright core, as a fraction of its radius

# Materials
BODY_PHONG = { "$phongexponent": "12", "$phongboost": "2", "$phongfresnelranges": "[0.3 0.6 1]" }
# A sticker is opaque. While the unit is on, the component adds its design over it in
# this colour (stickers_lit.vtf: stickers.png times this), as if lit from behind.
LEGEND_GLOW = ( 0.22, 0.85, 0.36 )
STICKER_PHONG = { "$phongexponent": "16", "$phongboost": "0.6", "$phongfresnelranges": "[0.3 0.6 1]" }
GENERATED = "Generated by .src/modelsrc/whelen_cencom_sapphire/textures/make_textures.py."

# Stand-ins
STANDIN_PLASTIC = ( 40, 40, 44 )
STANDIN_REGION_COLORS = {
	"plastic": ( 60, 60, 70 ), "dark": ( 20, 20, 20 ), "slot": ( 150, 120, 50 ), "keycap_top": ( 200, 205, 200 ),
	"keycap_side": ( 170, 175, 170 ), "knob_end": ( 70, 30, 30 ), "knob_side": ( 30, 30, 70 ), "screw": ( 50, 70, 50 ), "metal": ( 160, 165, 180 ),
}


# ---------------------------------------------------------------------------
# Image helpers
# ---------------------------------------------------------------------------

def blur( a, sigma, wrap = False ):
	"""Gaussian blur, the edges extended (or wrapped)."""
	r = max( 1, int( 3 * sigma + 0.5 ) )
	k = np.exp( -0.5 * ( np.arange( -r, r + 1 ) / sigma ) ** 2 )
	k /= k.sum()
	for axis in ( 0, 1 ):
		pad = [ ( r, r ) if i == axis else ( 0, 0 ) for i in range( 2 ) ]
		p = np.pad( a, pad, mode = "wrap" if wrap else "edge" )
		n = a.shape[axis]
		a = sum( k[i] * np.take( p, np.arange( i, i + n ), axis = axis ) for i in range( len( k ) ) )
	return a


def encode_normals( nx, ny ):
	"""RGB of tangent-space normals from their slopes: x to the right, y down the image
	(Source's green), z out of the surface."""
	n = np.stack( ( nx, ny, np.ones_like( nx ) ), axis = -1 )
	n /= np.linalg.norm( n, axis = -1, keepdims = True )
	return np.clip( np.round( ( n + 1 ) * 127.5 ), 0, 255 ).astype( np.uint8 )


def height_normals( h, slope ):
	"""Normals of a height map (rising toward 1): slope scales its change per pixel."""
	dx = ( np.roll( h, -1, 1 ) - np.roll( h, 1, 1 ) ) / 2
	dy = ( np.roll( h, -1, 0 ) - np.roll( h, 1, 0 ) ) / 2
	return encode_normals( -dx * slope, -dy * slope )


def gray8( a ):
	return np.clip( np.round( a * 255 ), 0, 255 ).astype( np.uint8 )


def font( size ):
	for name in ( "arialbd.ttf", "arial.ttf", "DejaVuSans-Bold.ttf" ):
		try:
			return ImageFont.truetype( name, size )
		except OSError:
			continue
	return ImageFont.load_default( size = size )


def label( draw, box, text, size, fill = ( 255, 255, 255 ) ):
	"""Text centred in box, shrunk until it fits."""
	x0, y0, x1, y1 = box
	while size > 6:
		f = font( size )
		l, t, r, b = draw.multiline_textbbox( ( 0, 0 ), text, font = f, align = "center" )
		if r - l <= x1 - x0 - 4 and b - t <= y1 - y0 - 4:
			break
		size -= 1
	draw.multiline_text( ( ( x0 + x1 ) / 2, ( y0 + y1 ) / 2 ), text, font = f, fill = fill, anchor = "mm", align = "center" )


# ---------------------------------------------------------------------------
# Stand-ins for missing sources
# ---------------------------------------------------------------------------

def face_box( cx, cy, w, h ):
	( x0, y0 ), ( x1, y1 ) = L.face_px( cx - w / 2, cy + h / 2 ), L.face_px( cx + w / 2, cy - h / 2 )
	return ( x0, y0, x1, y1 )


def standin_body():
	"""The face's features as flat labelled shapes where the model puts them, and each
	region filled and named, its top edge marked."""
	img = Image.new( "RGB", ( L.BODY_SIZE, L.BODY_SIZE ), STANDIN_PLASTIC )
	d = ImageDraw.Draw( img )
	x0, x1, y0, y1 = L.PANEL
	( px0, py0 ), ( px1, py1 ) = L.face_px( x0, y1 ), L.face_px( x1, y0 )
	d.rounded_rectangle( ( px0, py0, px1, py1 ), radius = L.PANEL_RADIUS * L.FACE_PPI, fill = ( 34, 34, 60 ), outline = ( 120, 120, 200 ), width = 4 )
	for n, ( x, y ) in enumerate( L.buttons(), 1 ):
		d.rounded_rectangle( face_box( x, y, *L.KEY_SIZE ), radius = L.KEY_RADIUS * L.FACE_PPI, fill = ( 90, 90, 90 ), outline = ( 220, 220, 220 ), width = 2 )
		label( d, face_box( x, y, *L.KEY_SIZE ), "KEY\n%d" % n, 22 )
	for n, ( text, x, y, _ ) in enumerate( L.leds(), 1 ):
		r = L.LED_DIAMETER / 2 * L.FACE_PPI
		cx, cy = L.face_px( x, y )
		d.ellipse( ( cx - r, cy - r, cx + r, cy + r ), fill = ( 150, 175, 210 ) )
		d.text( ( cx, cy ), str( n ), font = font( 11 ), fill = ( 0, 0, 0 ), anchor = "mm" )
	for numeral, x in zip( "123", L.POSITION_LED_X[1:] ):
		d.text( L.face_px( x, L.NUMERAL_Y ), numeral, font = font( 20 ), fill = ( 230, 230, 230 ), anchor = "mm" )
	d.rectangle( face_box( *L.SLOT_CENTER, *L.SLOT_SIZE ), fill = ( 150, 120, 50 ) )
	r = L.SCREW_DIAMETER / 2 * L.FACE_PPI
	for screw in L.SCREWS:
		sx, sy = L.face_px( *screw )
		d.ellipse( ( sx - r, sy - r, sx + r, sy + r ), fill = ( 50, 70, 50 ) )
	lx0, lx1, ly0, ly1 = L.LOGO
	( qx0, qy0 ), ( qx1, qy1 ) = L.face_px( lx0, ly1 ), L.face_px( lx1, ly0 )
	label( d, ( qx0, qy0, qx1, qy1 ), "WHELEN", 40, ( 160, 160, 160 ) )
	label( d, ( 420, 420, 1000, 500 ), "PLACEHOLDER: body.png missing", 30, ( 255, 80, 80 ) )
	for name, ( rx0, ry0, rx1, ry1 ) in L.BODY_REGIONS.items():
		d.rectangle( ( rx0, ry0, rx1 - 1, ry1 - 1 ), fill = STANDIN_REGION_COLORS[name], outline = ( 255, 255, 255 ) )
		d.rectangle( ( rx0, ry0, rx1 - 1, ry0 + 3 ), fill = ( 255, 60, 60 ) )     # the region's top edge
		dark = sum( STANDIN_REGION_COLORS[name] ) > 400
		label( d, ( rx0, ry0 + 4, rx1, ry1 ), name.replace( "_", "\n" ), 20, ( 0, 0, 0 ) if dark else ( 255, 255, 255 ) )
	label( d, ( 16, 900, 1008, 1000 ), "PLACEHOLDER", 60, ( 255, 80, 80 ) )
	return np.asarray( img )


def standin_height():
	"""Flat but for the slot (sunk) and the LED windows (raised)."""
	h = np.full( ( L.BODY_SIZE, L.BODY_SIZE ), 128, np.uint8 )
	img = Image.fromarray( h )
	d = ImageDraw.Draw( img )
	d.rectangle( face_box( *L.SLOT_CENTER, *L.SLOT_SIZE ), fill = 90 )
	for _, x, y, _ in L.leds():
		r = L.LED_DIAMETER / 2 * L.FACE_PPI
		cx, cy = L.face_px( x, y )
		d.ellipse( ( cx - r, cy - r, cx + r, cy + r ), fill = 150 )
	return np.asarray( img.convert( "RGB" ) )


def standin_stickers():
	"""Each design's name in its cell, inside a frame at the cell's margin."""
	img = Image.new( "RGB", ( L.STICKER_SHEET, L.STICKER_SHEET ), ( 0, 0, 0 ) )
	d = ImageDraw.Draw( img )
	m = L.CELL_MARGIN
	for n, name in enumerate( L.STICKERS ):
		x0, y0 = L.cell( name )
		box = ( x0 + m, y0 + m, x0 + L.CELL[0] - m - 1, y0 + L.CELL[1] - m - 1 )
		d.rectangle( box, outline = ( 120, 120, 120 ) )
		d.text( ( box[0] + 3, box[1] + 2 ), str( n ), font = font( 12 ), fill = ( 255, 80, 80 ) )
		label( d, ( box[0], box[1] + 10, box[2], box[3] ), name.upper().replace( "_", "\n" ), 24 )
	label( d, ( 0, 960, 1024, 1024 ), "PLACEHOLDER: stickers.png missing", 36, ( 255, 80, 80 ) )
	return np.asarray( img )


STANDINS = { "body.png": standin_body, "body_height.png": standin_height, "stickers.png": standin_stickers }


def source( name, folder, placeholder ):
	"""A source image as RGB, or its stand-in if it is missing (or placeholder is set)."""
	path = os.path.join( folder, name )
	if not placeholder and os.path.isfile( path ):
		img = Image.open( path )
		want = ( L.BODY_SIZE, L.BODY_SIZE ) if name.startswith( "body" ) else ( L.STICKER_SHEET, L.STICKER_SHEET )
		if img.size != want:
			sys.exit( "%s is %d x %d, not %d x %d" % ( name, *img.size, *want ) )
		return np.asarray( img.convert( "RGB" ) ), False
	if not placeholder:
		print( "WARNING: %s is missing; using a stand-in marked PLACEHOLDER" % name )
	return STANDINS[name](), True


# ---------------------------------------------------------------------------
# Generated images
# ---------------------------------------------------------------------------

def lit_stickers( stickers ):
	"""stickers.png in the backlight's colour: what a lit sticker adds to itself."""
	return np.clip( np.round( stickers.astype( float ) * np.array( LEGEND_GLOW ) ), 0, 255 ).astype( np.uint8 )


def body_normals( height ):
	"""body_nm: the height map's slopes, its alpha the phong mask of each region."""
	h = height.astype( float ).mean( axis = 2 ) / 255.0
	nm = height_normals( blur( h, HEIGHT_BLUR ), HEIGHT_SLOPE )
	mask = np.full( h.shape, PHONG_MASK["plastic"] )
	for name, ( x0, y0, x1, y1 ) in L.BODY_REGIONS.items():
		mask[y0:y1, x0:x1] = PHONG_MASK[name]
	return np.dstack( ( nm, gray8( mask ) ) )


def grain():
	rng = np.random.default_rng( GRAIN_SEED )
	g = blur( rng.standard_normal( ( GRAIN_SIZE, GRAIN_SIZE ) ), GRAIN_BLUR, wrap = True )
	g = 0.5 + GRAIN_DEPTH * g / np.abs( g ).max()
	return np.dstack( [ gray8( g ) ] * 3 )


def smoothstep( e0, e1, x ):
	t = np.clip( ( x - e0 ) / ( e1 - e0 ), 0.0, 1.0 )
	return t * t * ( 3 - 2 * t )


def lit_texture( color ):
	"""A lit texture in one colour. The keycap in the left half: a hot spot over its LED
	in a wider glow, coloured by LIT_KEY_RAMP. The LED in the right half: its core's
	colour falling off to its rim's, which fills the rest of the half (an LED's side is
	mapped near the rim)."""
	w, h = L.LIT_SIZE
	y, x = np.mgrid[0:h, 0:w] + 0.5
	kx0, ky0, kx1, ky1 = L.LIT_KEY
	# Across the keycap, -1 to 1 each way (its rect is stretched over the cap)
	u = ( x - ( kx0 + kx1 ) / 2 ) / ( ( kx1 - kx0 ) / 2 )
	v = ( y - ( ky0 + ky1 ) / 2 ) / ( ( ky1 - ky0 ) / 2 )
	# From the LED, in half widths (the cap is wider than it is tall)
	d = np.hypot( u - LIT_KEY_LED[0], ( v - LIT_KEY_LED[1] ) * L.KEY_SIZE[1] / L.KEY_SIZE[0] )
	level = LIT_KEY_MIX[0] * np.exp( -( d / LIT_KEY_SPREAD ) ** 2 ) + LIT_KEY_MIX[1] * np.exp( -( d / LIT_KEY_CORE ) ** 2 )
	stops = [ s for s, _ in LIT_KEY_RAMP[color] ]
	out = np.dstack( [ np.interp( level, stops, [ c[k] for _, c in LIT_KEY_RAMP[color] ] ) for k in range( 3 ) ] )
	cx, cy, r = L.LIT_LED
	d = np.hypot( x - cx, y - cy ) / r
	core = ( 1.0 - smoothstep( LIT_LED_CORE, 1.0, d ) )[..., None]
	rim_color, core_color = ( np.array( c, dtype = float ) for c in LIT_LED_COLORS[color] )
	led = rim_color + ( core_color - rim_color ) * core
	right = x >= w / 2
	out[right] = led[right]
	return np.clip( np.round( out ), 0, 255 ).astype( np.uint8 )


# ---------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------

def vmt( path, shader, comment, params ):
	lines = [ '"%s"' % shader, "{" ]
	lines += [ "\t// " + c for c in comment ]
	for key, value in params:
		lines.append( '\t"%s"\t"%s"' % ( key, value ) )
	lines.append( "}" )
	os.makedirs( os.path.dirname( path ), exist_ok = True )
	with open( path, "w", newline = "\r\n" ) as f:
		f.write( "\n".join( lines ) + "\n" )


def patch( path, comment, include ):
	lines = [ '"patch"', "{" ] + [ "\t// " + c for c in comment ] + [ '\t"include"\t"materials/%s.vmt"' % include, "}" ]
	with open( path, "w", newline = "\r\n" ) as f:
		f.write( "\n".join( lines ) + "\n" )


def write_materials( folder ):
	tex = L.MATERIALS
	vmt( os.path.join( folder, L.BODY_MATERIAL + ".vmt" ), "VertexLitGeneric", [
		"The control head's body: everything but its stickers. body.vtf holds the face drawn",
		"in place in its top half and the other parts' regions below it.",
		GENERATED,
	], [
		( "$basetexture", tex + "/body" ),
		( "$bumpmap", tex + "/body_nm" ),
		( "$detail", tex + "/grain" ),
		( "$detailblendmode", "0" ),
		( "$detailscale", str( GRAIN_SCALE ) ),
		( "$phong", "1" ),
		*BODY_PHONG.items(),
		( "$nodecal", "1" ),
	] )
	sx, sy = L.CELL[0] / L.STICKER_SHEET, L.CELL[1] / L.STICKER_SHEET
	for name in L.STICKERS:
		x0, y0 = L.cell( name )
		transform = "center 0 0 scale %g %g rotate 0 translate %g %g" % ( sx, sy, x0 / L.STICKER_SHEET, y0 / L.STICKER_SHEET )
		vmt( os.path.join( folder, "stickers", name + ".vmt" ), "VertexLitGeneric", [
			"The %s sticker: cell %d of stickers.vtf. Opaque." % ( name, L.STICKERS.index( name ) ),
			GENERATED,
		], [
			( "$basetexture", tex + "/stickers" ),
			( "$basetexturetransform", transform ),
			( "$bumpmap", "photon/common/flat" ),
			( "$phong", "1" ),
			*STICKER_PHONG.items(),
			( "$nodecal", "1" ),
		] )
		vmt( os.path.join( folder, "stickers_lit", name + ".vmt" ), "UnlitGeneric", [
			"The %s sticker's design, lit: cell %d of stickers_lit.vtf. The" % ( name, L.STICKERS.index( name ) ),
			"photon_whe_cencom_sapphire component adds it over the sticker while the unit is on.",
			GENERATED,
		], [
			( "$basetexture", tex + "/stickers_lit" ),
			( "$basetexturetransform", transform ),
			( "$additive", "1" ),
			( "$nocull", "1" ),
		] )
	for sub in ( "stickers", "stickers_lit" ):
		stale = sorted( f for f in os.listdir( os.path.join( folder, sub ) ) if f.endswith( ".vmt" ) and f[:-4] not in L.STICKERS )
		if stale:
			print( "WARNING: %s/ holds designs no longer in STICKERS (left in place): %s" % ( sub, ", ".join( stale ) ) )
	for n, name in enumerate( L.DEFAULT_STICKERS, 1 ):
		include = L.NONE_MATERIAL if name == L.NONE else "%s/stickers/%s" % ( tex, name )
		patch( os.path.join( folder, L.sticker_material( n ) + ".vmt" ), [
			"Button %d's sticker, %s unless a vehicle sets another: any material in" % ( n, name ),
			"stickers/, or %s for a bare cap." % L.NONE_MATERIAL,
			GENERATED,
		], include )
	for name, what in ( ( L.LIGHT_LED, "LEDs" ), ( L.LIGHT_KEY, "keycaps' backlight" ), ( L.LIGHT_LEGEND, "stickers' lit designs" ) ):
		vmt( os.path.join( folder, name + ".vmt" ), "UnlitGeneric", [
			"Names the %s in models/schmal/whelen_cencom_sapphire_lights.mdl so the" % what,
			"photon_whe_cencom_sapphire component can find their meshes. Photon draws them with",
			"other materials; this one is only seen if the model is spawned by itself.",
		], [ ( "$basetexture", "color/white" ), ( "$translucent", "1" ), ( "$nocull", "1" ) ] )


# ---------------------------------------------------------------------------
# Output
# ---------------------------------------------------------------------------

def find_vtfcmd():
	exe = os.environ.get( "VTFCMD" ) or shutil.which( "VTFCmd" )
	for folder in VTFCMD_DIRS:
		if not exe and os.path.isfile( os.path.join( folder, "VTFCmd.exe" ) ):
			exe = os.path.join( folder, "VTFCmd.exe" )
	if not exe:
		sys.exit( "VTFCmd not found: set VTFCMD to it or put it on PATH" )
	return exe


def write_vtfs( exe, folder, textures ):
	with tempfile.TemporaryDirectory() as tmp:
		for name, pixels, fmt, flags in textures:
			src = os.path.join( tmp, name + ".tga" )
			Image.fromarray( pixels ).save( src )
			args = [ exe, "-file", src, "-output", folder, "-version", "7.2", "-format", fmt, "-alphaformat", "DXT5", "-silent" ]
			for flag in flags:
				args += [ "-flag", flag ]
			subprocess.run( args, check = True, stdout = subprocess.DEVNULL )
			if not os.path.isfile( os.path.join( folder, name + ".vtf" ) ):
				sys.exit( "VTFCmd wrote no %s.vtf" % name )
			print( "%-16s %4d x %-4d %s %s" % ( name + ".vtf", pixels.shape[1], pixels.shape[0], "DXT5" if pixels.shape[2] == 4 else fmt, " ".join( flags ) ) )


def main():
	parser = argparse.ArgumentParser( description = __doc__, formatter_class = argparse.RawDescriptionHelpFormatter )
	parser.add_argument( "--placeholder", action = "store_true", help = "build from stand-ins even where a source exists" )
	parser.add_argument( "--out", help = "materials root to write under (default: the addon's materials folder)" )
	parser.add_argument( "--preview", help = "also save every image made as a PNG here" )
	args = parser.parse_args()
	root = os.path.abspath( args.out ) if args.out else os.path.join( ADDON, "materials" )
	folder = os.path.join( root, *L.MATERIALS.split( "/" ) )
	lights = os.path.join( root, "photon", "lights" )
	exe = find_vtfcmd()
	for sub in ( "stickers", "stickers_lit" ):
		os.makedirs( os.path.join( folder, sub ), exist_ok = True )
	os.makedirs( lights, exist_ok = True )

	body, body_standin = source( "body.png", HERE, args.placeholder )
	height, height_standin = source( "body_height.png", HERE, args.placeholder )
	stickers, stickers_standin = source( "stickers.png", HERE, args.placeholder )
	nm = body_normals( height )
	textures = [
		( "body", body, "DXT1", () ),
		( "body_nm", nm, "DXT1", ( "NORMAL", ) ),
		( "grain", grain(), "RGB888", () ),
		( "stickers", stickers, "DXT1", () ),
		( "stickers_lit", lit_stickers( stickers ), "DXT1", () ),
	]
	write_vtfs( exe, folder, textures )
	write_materials( folder )
	lit = { name: lit_texture( color ) for color, name in L.LIT_TEXTURES.items() }
	for name, pixels in lit.items():
		Image.fromarray( pixels ).save( os.path.join( lights, name ) )
		print( "%s %d x %d" % ( name, pixels.shape[1], pixels.shape[0] ) )
	print( "materials: body, sticker_01 to sticker_%02d, %d designs in stickers/ and stickers_lit/, %s, %s, %s" % (
		L.BUTTON_COUNT, len( L.STICKERS ), L.LIGHT_LED, L.LIGHT_KEY, L.LIGHT_LEGEND ) )
	standins = [ n for n, s in zip( SOURCES, ( body_standin, height_standin, stickers_standin ) ) if s ]
	if standins:
		print( "built from stand-ins: %s" % ", ".join( standins ) )
	if args.preview:
		os.makedirs( args.preview, exist_ok = True )
		for name, pixels, _, _ in textures:
			Image.fromarray( pixels ).save( os.path.join( args.preview, name + ".png" ) )
		Image.fromarray( nm[..., :3] ).save( os.path.join( args.preview, "body_nm_rgb.png" ) )
		Image.fromarray( nm[..., 3] ).save( os.path.join( args.preview, "body_nm_alpha.png" ) )
		for name, pixels in lit.items():
			Image.fromarray( pixels ).save( os.path.join( args.preview, name ) )


if __name__ == "__main__":
	main()
