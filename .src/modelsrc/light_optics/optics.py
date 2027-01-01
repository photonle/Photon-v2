"""
The lit mesh of every kind of light head in light_optics, and where it is on its texture.
derive_lights.py builds the models with it, and render_optics.py lights the same geometry to
make the textures.

A mesh is made from the head's own geometry in a compiled model (source.py), in the light's
frame: x out of the light, y to the viewer's right, z up. Its origin is the middle of the
front of the head's ANCHOR, a piece of the head that is the same on every model that has it,
so a component places the mesh by where that piece is on its model.

A mesh is a list of ( corners, normal ) while it is worked on: convex polygons, cut and
moved freely. finish() turns it into triangles and maps it, with a function from a point to
its texture coordinate ( u right, v up, as an SMD has it ).
"""

import os
import sys

import numpy as np

sys.dont_write_bytecode = True  # keep __pycache__ out of the source tree

HERE = os.path.dirname( os.path.abspath( __file__ ) )
sys.path.insert( 0, HERE )
sys.path.append( os.path.join( HERE, "..", "sos_nforce" ) )

import source

X = np.array( [ 1.0, 0.0, 0.0 ] )

# The areas of the textures made here, as half the width and half the height, in model units,
# of what is shown around the middle, seen from straight ahead.
WINDOWS = {
	"code3_xt_mesh": ( 0.5, 0.5 ),
	"code3_torus_mesh": ( 4.0, 1.0 ),
	"code3_board_mesh": ( 0.22, 0.22 ),
	"fs_impaxx_mesh": ( 2.8, 0.7 ),
	"fs_opticom_mesh": ( 24.0, 6.0 ),
	"sos_ford96t_mesh": ( 1.5, 0.75 ),
	"sos_undercover_mesh": ( 1.55, 1.55 ),
	"whe_dominator_mesh": ( 1.7, 0.85 ),
	"whe_inneredge_mesh": ( 1.6, 0.8 ),
	"whe_ion_mesh": ( 3.0, 0.75 ),
	"whe_par46_mesh": ( 3.0, 3.0 ),
}

# The oval optic of the SoundOff mPower family. sos_mpower_mesh.png has four pictures of one,
# two by two: all of its LEDs lit, the first color's, the second color's and the middle one.
CELLS = { "all": ( 0, 0 ), "first": ( 1, 0 ), "second": ( 0, 1 ), "center": ( 1, 1 ) }
# Half the width and height of what one picture shows, on the mPower lightbar's scale.
CELL_WINDOW = ( 0.60, 0.42 )


# --------------------------------------------------------------------------
# Shapes
# --------------------------------------------------------------------------

def hull( points ):
	"""The outline of ( y, z ) points, counter clockwise."""
	points = sorted( set( map( tuple, np.round( points, 4 ) ) ) )

	def half( points ):
		line = []
		for p in points:
			while len( line ) > 1:
				( ay, az ), ( by, bz ) = line[-2], line[-1]
				if ( by - ay ) * ( p[1] - az ) - ( bz - az ) * ( p[0] - ay ) > 1e-9:
					break
				line.pop()
			line.append( p )
		return line[:-1]

	return np.array( half( points ) + half( points[::-1] ) )


def inset( outline, amount ):
	"""An outline moved in from each side by amount."""
	middle = ( outline.min( 0 ) + outline.max( 0 ) ) / 2
	size = ( outline.max( 0 ) - outline.min( 0 ) ) / 2
	return middle + ( outline - middle ) * ( 1 - amount / size )


def plate( outline, x ):
	"""A flat sheet facing out at x."""
	return [ ( np.array( [ ( x, y, z ) for y, z in outline ] ), X ) ]


def lifted( frame, index, amount ):
	"""A copy of a surface of the model, moved amount off it along its normals. Corners at one
	place move together, so the copy has no gaps where the model has a hard edge."""
	position, normal = frame.position[index], frame.normal[index]
	faces = np.cross( position[:, 1] - position[:, 0], position[:, 2] - position[:, 0] )
	size = np.linalg.norm( faces, axis = 1 )
	total = {}
	for corners, normals, area in zip( position, normal, size ):
		for p, n in zip( corners, normals ):
			key = tuple( np.round( p, 3 ) + 0.0 )
			total[key] = total.get( key, 0 ) + n * max( area, 1e-6 )
	out = []
	for corners, normals in zip( position, normal ):
		moved = []
		for p in corners:
			n = total[tuple( np.round( p, 3 ) + 0.0 )]
			if n @ normals.mean( 0 ) <= 0:
				sys.exit( "%s: a surface that is lifted has a back of its own there: leave that out" % frame.model.name )
			moved.append( p + amount * n / np.linalg.norm( n ) )
		mean = normals.mean( 0 )
		out.append( ( np.array( moved ), mean / np.linalg.norm( mean ) ) )
	return out


def cut( polygons, axis, at, side ):
	"""What of the polygons is on one side (1 above, -1 below) of a plane across an axis."""
	out = []
	for corners, normal in polygons:
		kept = []
		for a, b in zip( corners, np.roll( corners, -1, axis = 0 ) ):
			da, db = ( a[axis] - at ) * side, ( b[axis] - at ) * side
			if da >= 0:
				kept.append( a )
			if ( da > 0 and db < 0 ) or ( da < 0 and db > 0 ):
				kept.append( a + ( b - a ) * da / ( da - db ) )
		if len( kept ) > 2:
			out.append( ( np.array( kept ), normal ) )
	return out


def facing_out( frame, index ):
	"""The triangles that face out of the light: the inside of a shell that has both sides."""
	return np.array( [ i for i in index if frame.normal[i][:, 0].mean() > 0 ] )


def no_deeper( polygons, x ):
	"""The polygons with what is further in than x brought out to it."""
	return [ ( np.maximum( corners, ( x, -1e6, -1e6 ) ), normal ) for corners, normal in polygons ]


def between( polygons, axis, low, high ):
	return cut( cut( polygons, axis, low, 1 ), axis, high, -1 )


def finish( polygons, uv ):
	"""Triangles, as ( position, normal, ( u, v ) ) x3."""
	out = []
	for corners, normal in polygons:
		for i in range( 1, len( corners ) - 1 ):
			tri = corners[0], corners[i], corners[i + 1]
			if np.linalg.norm( np.cross( tri[1] - tri[0], tri[2] - tri[0] ) ) > 1e-7:
				out.append( [ ( p, normal, uv( p ) ) for p in tri ] )
	return out


def straight( texture, y = 0.0, z = 0.0 ):
	"""Maps points onto one of WINDOWS as seen from straight ahead, its middle at ( y, z )."""
	width, height = WINDOWS[texture]
	return lambda p: ( 0.5 + ( p[1] - y ) / ( 2 * width ), 0.5 + ( p[2] - z ) / ( 2 * height ) )


def cell( picture, y, z, scale = ( 1.0, 1.0 ), mirrored = False ):
	"""Maps points onto one picture of sos_mpower_mesh.png, its middle at ( y, z )."""
	column, row = CELLS[picture]
	width, height = CELL_WINDOW[0] * scale[0], CELL_WINDOW[1] * scale[1]

	def uv( p ):
		s = 0.5 + ( p[1] - y ) / ( 2 * width ) * ( -1 if mirrored else 1 )
		t = 0.5 - ( p[2] - z ) / ( 2 * height )
		return ( ( column + min( max( s, 0.01 ), 0.99 ) ) / 2, 1 - ( row + min( max( t, 0.01 ), 0.99 ) ) / 2 )

	return uv


# --------------------------------------------------------------------------
# Heads
# --------------------------------------------------------------------------

class Head:
	"""A kind of light head.

	model, bone, position, angles: a light of a component that has one, to take the head from.
	choices: the bodygroup choices that show it ( bodypart number to choice ).
	anchor: ( material, how many triangles, box ) of the piece its origin is on.
	texture: the picture in materials/photon/lights/ it is lit with.
	build( frame, anchor's triangles, extra ): its lit triangles, in the light's frame.
	near: material names the mesh may touch, being made of them or lying on them."""

	def __init__( self, model, position, angles, anchor, texture, build, bone = None, choices = {}, near = () ):
		self.model, self.position, self.angles, self.bone = model, position, angles, bone
		self.anchor, self.texture, self.build, self.choices, self.near = anchor, texture, build, choices, near

	def find( self, frame, choices = None ):
		"""The anchor in a frame: its triangles, and the middle of its front."""
		return find_anchor( frame, self.anchor, self.choices if choices is None else choices )

	def make( self ):
		"""The mesh about its own origin, and the model's frame moved to match."""
		frame = source.Model( self.model, self.bone ).frame( self.position, self.angles )
		index, middle = self.find( frame )
		frame = source.Frame( frame.model, frame.outward( middle ), frame.axes )
		return self.build( frame, index ), frame


def find_anchor( frame, anchor, choices, name = "" ):
	material, count, box = anchor
	width, height, near, far = box
	if count:
		pieces = [ p for p in frame.islands( material, width, height, near, far, choices ) if len( p ) in count ]
	else:
		pieces = [ frame.select( material, width, height, near, far, choices ) ]
	if not pieces or not len( pieces[0] ):
		sys.exit( "%s: no %s with %s triangles near %s" % ( frame.model.name, material, count, np.round( frame.origin, 2 ) ) )
	if len( pieces ) > 1:
		pieces.sort( key = lambda p: np.abs( np.add( *frame.bounds( p ) )[1:] ).sum() )
	low, high = frame.bounds( pieces[0] )
	return pieces[0], np.array( [ high[0], ( low[1] + high[1] ) / 2, ( low[2] + high[2] ) / 2 ] )


def shown_with( frame, index ):
	"""The bodygroup choice a piece of the model belongs to, for finding what is next to it."""
	return { frame.model.part[index[0]]: frame.model.choice[index[0]] }


def outline_of( frame, index ):
	return hull( frame.position[index].reshape( -1, 3 )[:, 1:] )


def xt( cups ):
	"""Code 3 XT: a chrome cup around each LED, with the LED's dome at the bottom of it."""
	def build( frame, index ):
		out = []
		for y in cups:
			near = [ i for i in facing_out( frame, index ) if abs( frame.position[i][:, 1].mean() - y ) < 0.44 ]
			# The board the LED is on shows at the bottom of the cup.
			out += finish( no_deeper( lifted( frame, near, 0.03 ), -0.54 ), straight( "code3_xt_mesh", y ) )
		return out
	return build


# The height at which fs_impaxx_mesh.png is brightest under an LED.
IMPAXX_BRIGHTEST = 0.3


def impaxx( frame, index ):
	"""Federal Signal Impaxx: a row of six chrome bowls lit from a board above them, and a lit
	cap over each LED on that board, which can be seen from below."""
	whole = [ p for p in frame.islands( "impaxx_chrome", 0.3, 0.3, -1.5, 1, shown_with( frame, index ) ) if len( p ) in ( 220, 48 ) ]
	if len( whole ) != 2:
		sys.exit( "impaxx: %d pieces of its bowls, not two" % len( whole ) )
	# Its top edge and ends are tucked behind the housing, where the mesh has no business.
	mesh = between( between( lifted( frame, np.concatenate( whole ), 0.035 ), 1, -2.65, 2.65 ), 2, -1, 0.56 )
	out = finish( mesh, straight( "fs_impaxx_mesh" ) )
	leds = [ frame.bounds( p ) for p in frame.islands( "impaxx_leds", 3, 1, -1.5, 1, shown_with( frame, index ) ) if len( p ) == 60 ]
	if len( leds ) != 6:
		sys.exit( "impaxx: %d LEDs, not six" % len( leds ) )
	for low, high in leds:
		( x1, y1, z1 ), ( x2, y2, z2 ) = low - 0.025, high + 0.025
		cap = [
			( [ ( x1, y1, z1 ), ( x1, y2, z1 ), ( x2, y2, z1 ), ( x2, y1, z1 ) ], ( 0, 0, -1 ) ),
			( [ ( x2, y1, z1 ), ( x2, y2, z1 ), ( x2, y2, high[2] ), ( x2, y1, high[2] ) ], ( 1, 0, 0 ) ),
			( [ ( x1, y1, z1 ), ( x2, y1, z1 ), ( x2, y1, high[2] ), ( x1, y1, high[2] ) ], ( 0, -1, 0 ) ),
			( [ ( x1, y2, z1 ), ( x2, y2, z1 ), ( x2, y2, high[2] ), ( x1, y2, high[2] ) ], ( 0, 1, 0 ) ),
		]
		# All of it full color, as the picture is right under an LED.
		bright = straight( "fs_impaxx_mesh" )( ( 0, ( y1 + y2 ) / 2, IMPAXX_BRIGHTEST ) )
		out += finish( [ ( np.array( corners ), np.array( normal, float ) ) for corners, normal in cap ], lambda p: bright )
	return out


def painted_impaxx( frame, index ):
	"""An Impaxx in the back or the ends of a Vision SLR: a shallow tray with the bowls painted
	on it, lit with the picture of the real ones."""
	mesh = cut( lifted( frame, index, 0.03 ), 0, -0.04, -1 )
	points = np.concatenate( [ corners for corners, _ in mesh ] )
	low, high = points.min( 0 ), points.max( 0 )
	picture = straight( "fs_impaxx_mesh" )

	def uv( p ):
		across, up = ( p - low )[1:] / ( high - low )[1:]
		return picture( ( 0, ( across - 0.5 ) * 2 * 2.65, -0.578 + up * ( 0.56 + 0.578 ) ) )

	return finish( mesh, uv )


def ion( side = 0 ):
	"""Whelen Ion: what shows through its ribbed lens, as a sheet between that lens and the
	clear cover in front of it. side 1: only the right half, for one lit in two colors."""
	def build( frame, index ):
		sheet = plate( outline_of( frame, index ), 0.08 )
		if side:
			sheet = cut( sheet, 1, 0.012, side )
		return finish( sheet, straight( "whe_ion_mesh" ) )
	return build


def dominator( frame, index ):
	"""Whelen TIR3, as in the Dominator: the same behind a deeper lens. The game draws its frosted
	optics nearly opaque, so the sheet is in front of them."""
	return finish( plate( inset( outline_of( frame, index ), 0.01 ), 0.03 ), straight( "whe_dominator_mesh" ) )


# The Inner Edge's reflector from its top edge to its bottom one, 0.05 off the model's, with
# the strip its LEDs are on in the middle: ( z, x ).
INNEREDGE = [ ( 0.53, -0.01 ), ( 0.4, -0.335 ), ( 0.3, -0.53 ), ( 0.2, -0.67 ), ( -0.2, -0.67 ), ( -0.3, -0.53 ), ( -0.4, -0.335 ), ( -0.53, -0.01 ) ]
INNEREDGE_PITCH = 0.45


def inneredge( columns ):
	"""Whelen Inner Edge XLP: a trough with six LEDs in it, each with its own stretch."""
	def build( frame, index ):
		out = []
		for c in columns:
			middle = ( c - 3.5 ) * INNEREDGE_PITCH
			left, right = middle - INNEREDGE_PITCH / 2, middle + INNEREDGE_PITCH / 2
			for ( z1, x1 ), ( z2, x2 ) in zip( INNEREDGE, INNEREDGE[1:] ):
				normal = np.array( [ z1 - z2, 0, x2 - x1 ] )
				corners = np.array( [ ( x1, left, z1 ), ( x2, left, z2 ), ( x2, right, z2 ), ( x1, right, z1 ) ] )
				out.append( ( corners, normal / np.linalg.norm( normal ) ) )
		return finish( out, straight( "whe_inneredge_mesh" ) )
	return build


def ford96t( frame, index ):
	"""Three bare LEDs."""
	return finish( lifted( frame, index, 0.02 ), straight( "sos_ford96t_mesh" ) )


def disc( texture, lift ):
	"""A round board of LEDs."""
	def build( frame, index ):
		return finish( plate( inset( outline_of( frame, index ), 0.02 ), lift ), straight( texture ) )
	return build


def opticom( frame, index ):
	return finish( plate( outline_of( frame, index ), 0.05 ), straight( "fs_opticom_mesh" ) )


# How much larger the optic of an mPower Fascia is than an mPower lightbar's.
FASCIA = ( 1.18, 1.18 )


def fascia( middles, rows = ( 0.0, ) ):
	"""SoundOff mPower Fascia: rows of oval optics that run into each other."""
	def build( frame, index ):
		board = plate( inset( outline_of( frame, index ), 0.01 ), 0.045 )
		out = []
		ys = [ -1e3, *( ( np.array( middles[1:] ) + middles[:-1] ) / 2 ), 1e3 ]
		zs = [ -1e3, *( ( np.array( rows[1:] ) + rows[:-1] ) / 2 ), 1e3 ]
		for z, bottom, top in zip( rows, zs, zs[1:] ):
			for y, left, right in zip( middles, ys, ys[1:] ):
				piece = between( between( board, 1, left, right ), 2, bottom, top )
				out += finish( piece, cell( "all", y, z, FASCIA, y > 0 ) )
		return out
	return build


def evenly( count, end ):
	return tuple( np.linspace( -end, end, count ) )


def nforce( frame, index ):
	"""SoundOff nForce, 18 LEDs: the lightbar's module upside down, its board at the bottom.
	Lit with the lightbar's own picture, so as far off the reflector as that is."""
	import atlas
	low, high = frame.bounds( index )

	def on( region ):
		return lambda p: atlas.uv( region, ( p[1] - low[1] ) / ( high[1] - low[1] ), ( p[2] - low[2] ) / ( high[2] - low[2] ) )

	# Never behind the front of the black housing, which shows between the reflector's ribs.
	mesh = no_deeper( lifted( frame, index, 0.1 ), -1.08 )
	for axis in ( 1, 2 ):
		mesh = between( mesh, axis, low[axis] + 0.02, high[axis] - 0.02 )
	out = finish( mesh, on( "main" ) )
	board = np.where( frame.material == "leds" )[0]
	back, front = frame.bounds( board )
	z, x1, x2 = front[2] + 0.05, back[0] + 0.12, front[0]
	sheet = np.array( [ ( x1, low[1] + 0.15, z ), ( x2, low[1] + 0.15, z ), ( x2, high[1] - 0.15, z ), ( x1, high[1] - 0.15, z ) ] )
	return out + finish( [ ( sheet, np.array( [ 0.0, 0.0, 1.0 ] ) ) ],
		lambda p: atlas.uv( "board_main", ( p[1] - low[1] ) / ( high[1] - low[1] ), ( p[0] - x1 ) / ( x2 - x1 ) ) )


def torus( side = 0 ):
	"""Code 3 Torus: a trough with a long slot down its middle, the LEDs at the bottom of the
	slot. side: only the half to that side of its middle."""
	def build( frame, index ):
		slot = frame.islands( "modules", 0.3, 0.3, -2, 1, shown_with( frame, index ) )
		pieces = [ p for p in slot if len( p ) in ( 122, 76 ) ]
		if sorted( len( p ) for p in pieces ) != [ 76, 122 ]:
			sys.exit( "torus: its trough and slot are not the shapes they were" )
		# Not the front rims, which are up against the bar's lens.
		deep = np.array( [ i for i in np.concatenate( pieces ) if frame.position[i][:, 0].min() < -0.06 ] )
		mesh = cut( lifted( frame, deep, 0.04 ), 0, -0.06, -1 )
		if side:
			mesh = cut( mesh, 1, 0.01 * side, side )
		return finish( mesh, straight( "code3_torus_mesh" ) )
	return build


# The seven LEDs of the RX2700's takedown and alley boards, from the board's middle.
BOARD = [ ( -0.29, 0.21 ), ( 0.285, 0.21 ), ( -0.575, -0.285 ), ( 0.0, -0.285 ), ( 0.575, -0.285 ), ( -0.29, -0.785 ), ( 0.285, -0.785 ) ]


def board( frame, index ):
	out = []
	for y, z in BOARD:
		corners = np.array( [ ( 0.03, y + a, z + b ) for a, b in ( ( -0.205, -0.205 ), ( 0.205, -0.205 ), ( 0.205, 0.205 ), ( -0.205, 0.205 ) ) ] )
		out += finish( [ ( corners, X ) ], straight( "code3_board_mesh", y, z ) )
	return out


# --------------------------------------------------------------------------
# Federal Signal's boxes
# --------------------------------------------------------------------------

def short_of( polygon, front ):
	"""What of a polygon with ( position, normal, uv ) corners is no further out than front."""
	kept = []
	for a, b in zip( polygon, polygon[1:] + polygon[:1] ):
		da, db = front - a[0][0], front - b[0][0]
		if da >= 0:
			kept.append( a )
		if da * db < 0:
			t = da / ( da - db )
			kept.append( ( a[0] + ( b[0] - a[0] ) * t, a[1], a[2] + ( b[2] - a[2] ) * t ) )
	return kept if len( kept ) > 2 else []


def box( low, high, profile, front, left, right, scale, flipped = False, shown = 1.0 ):
	"""A Federal Signal module: a box open at the front with a reflector curving from its back
	to its front, LEDs on the wall the reflector is deepest at. It is the Valor's module at
	another size, so it is lit with the Valor's picture and lined by the Valor's code, at a
	scale that brings its clearances down with its size.

	profile: the reflector as ( x, z ) from the front of the floor to the back of the ceiling,
	between left and right at the front and back ( y at the front, y at the back ).
	flipped: its LEDs are on the floor. shown: how much of the picture's width it shows."""
	valor = os.path.join( HERE, "..", "fedsig_valor" )
	if valor not in sys.path:
		sys.path.append( valor )
	import module

	sign = -1 if flipped else 1
	floor, ceiling = ( -high, -low ) if flipped else ( low, high )
	points = [ ( x, z * sign ) for x, z in profile ]
	back = points[-1][0]

	def edge( side ):
		at_front, at_back = side
		return [ ( ( at_front + ( at_back - at_front ) * ( x - front ) / ( back - front ) ) / scale, x / scale, z / scale ) for x, z in points ]

	mesh = module.liner(
		corners = [ ( left[1] / scale, back / scale ), ( right[1] / scale, back / scale ), ( right[0] / scale, front / scale ), ( left[0] / scale, front / scale ) ],
		floor = floor / scale, ceiling = ceiling / scale, left = edge( left ), right = edge( right ) )

	out = []
	for part, corners in mesh:
		polygon = []
		for p, n, ( s, t ) in corners:
			across = s if part == "wall" else s * shown
			polygon.append( ( np.array( [ p[1], p[0], p[2] * sign ] ) * scale, np.array( [ n[1], n[0], n[2] * sign ] ), module.atlas_uv( part, across, t ) ) )
		# A reflector that ends in a shallow lip meets the floor in front of the box. Not past it.
		polygon = short_of( polygon, front )
		for i in range( 1, len( polygon ) - 1 ):
			out.append( [ ( p, n, tuple( uv ) ) for p, n, uv in ( polygon[0], polygon[i], polygon[i + 1] ) ] )
	return out


def signalmaster( frame, index ):
	"""Federal Signal CN SignalMaster. Heights and depths are from the middle of its box."""
	return box( -0.57, 0.50, [ ( -0.24, -0.571 ), ( -0.65, -0.481 ), ( -0.95, -0.27 ), ( -1.214, 0.21 ), ( -1.246, 0.51 ) ],
		-0.05, ( -1.95, -1.95 ), ( 1.95, 1.95 ), 0.62 )


def ils( frame, index ):
	"""Federal Signal SpectraLux ILS: the SignalMaster's module upside down."""
	return box( -0.63, 0.62, [ ( -0.08, 0.61 ), ( -0.37, 0.56 ), ( -0.553, 0.50 ), ( -0.78, 0.32 ), ( -1.045, -0.16 ), ( -1.088, -0.64 ) ],
		-0.05, ( -1.95, -1.95 ), ( 1.95, 1.95 ), 0.62, True )


def xstream( frame, index ):
	"""Federal Signal XStream."""
	return box( -0.58, 0.59, [ ( -0.10, -0.585 ), ( -0.37, -0.52 ), ( -0.72, -0.31 ), ( -1.04, 0.16 ), ( -1.075, 0.60 ) ],
		-0.03, ( -2.90, -2.90 ), ( 2.90, 2.90 ), 0.68 )


def legend( frame, index ):
	"""Federal Signal Legend: a module of the lightbar, straight or wedge shaped. The narrow
	ones have three LEDs."""
	points = frame.position[index].reshape( -1, 3 )
	middle = ( points[:, 1].min() + points[:, 1].max() ) / 2

	def corner( z, side ):
		"""The inside of the box at a height: the outside's corners are at other heights."""
		found = [ p for p in points if abs( p[2] - z ) < 0.012 and ( p[1] - middle ) * side > 0 ]
		if not found:
			sys.exit( "legend: no corner at height %g" % z )
		return found

	low, high = points[:, 2].min() + 0.084, points[:, 2].max() - 0.084

	def depth( side, z ):
		return min( corner( z, side ), key = lambda p: p[0] )

	front = max( p[0] for p in corner( high, -1 ) )
	rows = [ low + 0.114, low + 0.673, low + 1.413, high ]
	left, right = [ depth( -1, z ) for z in rows ], [ depth( 1, z ) for z in rows ]
	at_front = lambda side: max( corner( high, side ), key = lambda p: p[0] )[1]
	profile = [ ( ( a[0] + b[0] ) / 2, ( a[2] + b[2] ) / 2 ) for a, b in zip( left, right ) ]
	sides = ( at_front( -1 ), left[-1][1] ), ( at_front( 1 ), right[-1][1] )
	return box( low, high, profile, front - 0.02, *sides, 1.0, shown = 0.5 if points[:, 1].max() - points[:, 1].min() < 4 else 1.0 )


# --------------------------------------------------------------------------

# Heads that are placed by a component's elements: light_optics.mdl has one mesh of each.
HEADS = {
	"code3_xt3": Head( "schmal/code3_xt3", ( 0.5, 0, 0 ), ( 0, 0, 0 ), ( "chrome", None, ( 1.32, 0.5, -1, 1 ) ),
		"code3_xt_mesh", xt( ( -0.88, 0, 0.88 ) ), near = ( "chrome", ) ),
	"code3_xt2": Head( "schmal/code3_xt4", ( 0.5, -0.88, 0 ), ( 0, 0, 0 ), ( "chrome", None, ( 0.88, 0.5, -1, 1 ) ),
		"code3_xt_mesh", xt( ( -0.44, 0.44 ) ), near = ( "chrome", ) ),
	"fedsig_impaxx": Head( "schmal/char15_pushbar_pit", ( -12.9, 9.45, 12.25 ), ( 0, 180, 0 ), ( "impaxx_chrome", ( 220, ), ( 0.5, 0.5, -2, 1 ) ),
		"fs_impaxx_mesh", impaxx, choices = { 1: 1, 2: 1, 3: 1 }, near = ( "impaxx_chrome", "impaxx_leds" ) ),
	"fedsig_visionslr_rear": Head( "schmal/fedsig_visionslr", ( -11.9, 2.54, 0.05 ), ( 0, 180, 0 ), ( "reflector", ( 42, ), ( 0.5, 0.5, -1, 1 ) ),
		"fs_impaxx_mesh", painted_impaxx, near = ( "reflector", ) ),
	"fedsig_visionslr_alley": Head( "schmal/fedsig_visionslr", ( -7.3, 27.8, 0 ), ( 0, 84, 0 ), ( "reflector", ( 42, ), ( 0.5, 0.5, -1, 1 ) ),
		"fs_impaxx_mesh", painted_impaxx, near = ( "reflector", ) ),
	"fedsig_ils": Head( "schmal/fedsig_spectralux_ils", ( 5.7, -1.45, -0.63 ), ( 0, 254, 0 ), ( "reflector", ( 176, ), ( 0.5, 0.5, -2, 1 ) ),
		"fs_valor_mesh", ils, bone = "right", near = ( "reflector", ) ),
	"fedsig_signalmaster": Head( "schmal/fedsig_cn_signalmaster", ( 1.7, 2.28, 0 ), ( 0, 0, 0 ), ( "reflector", ( 190, ), ( 0.5, 0.5, -2, 1 ) ),
		"fs_valor_mesh", signalmaster, near = ( "reflector", ) ),
	"fedsig_opticom795": Head( "schmal/fedsig_opticom795", ( -38, 0, 0.3 ), ( 0, 180, 0 ), ( "opticom", None, ( 30, 8, -9, 9 ) ),
		"fs_opticom_mesh", opticom, near = ( "opticom", ) ),
	"sos_ford96t": Head( "schmal/ford_96t", ( 2.95, -1.25, -0.02 ), ( 0, 270, 0 ), ( "led", None, ( 1.5, 1, -1, 1 ) ),
		"sos_ford96t_mesh", ford96t, bone = "ford_96t_left", near = ( "led", ) ),
	"sos_mpf3": Head( "sentry/props/soundofffascia_small", ( 0.5, 0, 0 ), ( 0, 0, 0 ), ( "led", ( 30, ), ( 1, 1, -2, 1 ) ),
		"sos_mpower_mesh", fascia( evenly( 4, 1.29 ) ), near = ( "led", ) ),
	"sos_mpf4": Head( "sentry/props/soundofffascia", ( 0.5, 0, 0 ), ( 0, 0, 0 ), ( "led", ( 28, ), ( 1, 1, -2, 1 ) ),
		"sos_mpower_mesh", fascia( evenly( 6, 2.156 ) ), near = ( "led", ) ),
	"sos_mpf4x2": Head( "sentry/props/soundofffascia_thicc", ( 0.5, 0, 0.42 ), ( 0, 0, 0 ), ( "led", ( 82, ), ( 1, 1, -2, 1 ) ),
		"sos_mpower_mesh", fascia( evenly( 6, 2.156 ), ( -0.431, 0.431 ) ), near = ( "led", ) ),
	"sos_nforce18": Head( "sentry/props/nforce_18", ( 0, 1.3, 0.02 ), ( 0, 90, 0 ), ( "env_cubemap_model", ( 304, ), ( 0.5, 0.5, -3, 1 ) ),
		"sos_nforce_mesh", nforce, near = ( "env_cubemap_model", "leds" ) ),
	"sos_undercover": Head( "schmal/sos_undercover", ( 0, 0, 1.2 ), ( -90, 90, 0 ), ( "pcb", ( 18, ), ( 0.5, 0.5, -1, 1 ) ),
		"sos_undercover_mesh", disc( "sos_undercover_mesh", 0.04 ), near = ( "pcb", ) ),
	"whelen_dominator": Head( "sentry/props/dominator2", ( -2.04, 0.2, 0 ), ( 0, 270, 0 ), ( "glass_frost", ( 716, ), ( 0.5, 0.5, -2, 1 ) ),
		"whe_dominator_mesh", dominator ),
	"whelen_inneredge": Head( "sentry/props/inneredgexlp", ( 3.615, -0.544, -1.836 ), ( 90, 90, 0 ), ( "chrome_dull", None, ( 1.4, 0.6, -1.5, 1 ) ),
		"whe_inneredge_mesh", inneredge( ( 1, 2, 3, 4, 5, 6 ) ), bone = "left", near = ( "chrome", "chrome_dull", "pcb" ) ),
	"whelen_inneredge_1": Head( "sentry/props/inneredgexlp", ( 3.615, -0.544, -1.836 ), ( 90, 90, 0 ), ( "chrome_dull", None, ( 1.4, 0.6, -1.5, 1 ) ),
		"whe_inneredge_mesh", inneredge( ( 1, 3, 5 ) ), bone = "left", near = ( "chrome", "chrome_dull", "pcb" ) ),
	"whelen_inneredge_2": Head( "sentry/props/inneredgexlp", ( 3.615, -0.544, -1.836 ), ( 90, 90, 0 ), ( "chrome_dull", None, ( 1.4, 0.6, -1.5, 1 ) ),
		"whe_inneredge_mesh", inneredge( ( 2, 4, 6 ) ), bone = "left", near = ( "chrome", "chrome_dull", "pcb" ) ),
	"whelen_ion": Head( "sentry/props/ion_photon", ( 0, 0.6, 0 ), ( 0, 90, 0 ), ( "glass_frost", ( 668, ), ( 0.5, 0.5, -1, 1 ) ),
		"whe_ion_mesh", ion() ),
	"whelen_ion_half": Head( "sentry/props/ion_photon", ( 0, 0.6, 0 ), ( 0, 90, 0 ), ( "glass_frost", ( 668, ), ( 0.5, 0.5, -1, 1 ) ),
		"whe_ion_mesh", ion( 1 ) ),
	"whelen_par46": Head( "sentry/props/spotlightpar46_left_up", ( 0, 1.2, 3.8 ), ( 0, 90, 0 ), ( "par46_pcb", ( 36, ), ( 0.5, 0.5, -1, 1 ) ),
		"whe_par46_mesh", disc( "whe_par46_mesh", 0.04 ), bone = "lamp", near = ( "par46_pcb", ) ),
	"fedsig_xstream": Head( "schmal/fedsig_xstream_single", ( 0.55, 0, -0.05 ), ( 0, 0, 0 ), ( "xstream", ( 22, 18 ), ( 0.5, 0.5, -1, 0 ) ),
		"fs_valor_mesh", xstream, near = ( "xstream", ) ),
}

# --------------------------------------------------------------------------
# Lightbars, whose lights are modeled where they are
# --------------------------------------------------------------------------

def mpower( color ):
	"""A module of the SoundOff mPower lightbar: four or six oval optics, each over an LED of
	either color and a white or amber one between them. The two colors each have their half of
	every optic, so both can be lit at once, and the middle LED has all of it. The sheet lies on
	the front of the clear optics, under the bar's lens: the pictures show the optics lit as
	seen from in front."""
	def build( frame, index ):
		optics = sorted( ( index[p] for p in source.connected( frame.position[index] ) ), key = lambda p: frame.position[p][..., 1].mean() )
		if len( optics ) == 1:
			# At the ends the four of them are one piece.
			outlines = [ outline_of( frame, optics[0] ) ] * 4
			middles = [ ( y, 0.0 ) for y in evenly( 4, 1.195 ) ]
		elif len( optics ) == 6:
			outlines = [ outline_of( frame, p ) for p in optics ]
			middles = [ ( o.min( 0 ) + o.max( 0 ) ) / 2 for o in outlines ]
		else:
			sys.exit( "mpower: a module with %d optics" % len( optics ) )
		out = []
		for i, ( outline, ( y, z ) ) in enumerate( zip( outlines, middles ) ):
			mirrored = i >= len( outlines ) / 2
			sheet = plate( outline, 0.06 if color == "center" else 0.05 )
			if i:
				sheet = cut( sheet, 1, ( middles[i - 1][0] + y ) / 2, 1 )
			if i < len( outlines ) - 1:
				sheet = cut( sheet, 1, ( middles[i + 1][0] + y ) / 2, -1 )
			if color != "center":
				sheet = cut( sheet, 1, y, 1 if mirrored == ( color == "first" ) else -1 )
			out += finish( sheet, cell( color, y, z, mirrored = mirrored ) )
		return out
	return build


# The kinds of module the lightbars have: ( anchor, what the lit mesh is built with, texture,
# material names the mesh may touch ).
TORUS = ( "modules", ( 122, ), ( 3.0, 0.5, -3, 2 ) )
OPTICS = ( "lens", None, ( 3.9, 0.6, -0.7, 0.4 ) )
OPTICS_END = ( "lens", ( 1756, ), ( 0.5, 0.5, -1, 0.5 ) )
MODULES = {
	"code3_torus": ( TORUS, torus(), "code3_torus_mesh", ( "modules", ) ),
	"code3_torus_left": ( TORUS, torus( -1 ), "code3_torus_mesh", ( "modules", ) ),
	"code3_torus_right": ( TORUS, torus( 1 ), "code3_torus_mesh", ( "modules", ) ),
	"code3_board": ( ( "lightbar", ( 12, ), ( 0.5, 0.5, -1.5, 1.5 ) ), board, "code3_board_mesh", ( "lightbar", ) ),
	"fedsig_legend": ( ( "chrome", ( 37, 38 ), ( 0.8, 0.5, -3.5, 1.5 ) ), legend, "fs_valor_mesh", ( "chrome", "leds" ) ),
	"sos_mpower_1": ( OPTICS, mpower( "first" ), "sos_mpower_mesh", ( "lens", "lens2", "lens3" ) ),
	"sos_mpower_end_1": ( OPTICS_END, mpower( "first" ), "sos_mpower_mesh", ( "lens", "lens2", "lens3" ) ),
	"sos_mpower_2": ( OPTICS, mpower( "second" ), "sos_mpower_mesh", ( "lens", "lens2", "lens3" ) ),
	"sos_mpower_end_2": ( OPTICS_END, mpower( "second" ), "sos_mpower_mesh", ( "lens", "lens2", "lens3" ) ),
	"sos_mpower_c": ( OPTICS, mpower( "center" ), "sos_mpower_mesh", ( "lens", "lens2", "lens3" ) ),
	"sos_mpower_end_c": ( OPTICS_END, mpower( "center" ), "sos_mpower_mesh", ( "lens", "lens2", "lens3" ) ),
}
