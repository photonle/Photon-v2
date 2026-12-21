"""
The light mesh of one Federal Signal Valor / Integrity module, and where each part of
it is in the lit texture (materials/photon/lights/fs_valor_mesh.png).

Every module of both bars is modeled the same way: a chrome box open at the front, and
inside it a reflector, a sheet that curves from the top of the box's back down to the
front of its floor (the LEDs of the real light sit on the box's ceiling and shine down
onto it). Lit, the light is drawn as a liner of that box:

  * the reflector, moved forward along the way it faces by LIFT and reaching a little
    way into the box's walls, so nothing unlit shows around it from in front;
  * the ceiling, the floor and both side walls in front of the reflector, each moved
    into the box by INSET.

A smaller gap than these z-fights with the bar at a distance. The reflector's is the
larger because it is seen face on; the walls only ever at a slant.

A module is described in its own space: x to the viewer's right as they look into it,
y out of the box towards the viewer, z up. Texture coordinates are given per part
("reflector", "ceiling", "floor", "wall") as ( s, t ) from 0 to 1, and atlas_uv() turns
them into the texture's. Each part fills its area of the texture whatever the module's
size or shape, so one texture, made from the module in CANONICAL, fits them all. Both
side walls use the "wall" area.

derive_lights.py builds the bars' light meshes with this; render_texture.py makes the
texture with it.
"""

import numpy as np

# How far the lit reflector sits in front of the bar's, along its normal, in model units.
LIFT = 0.1
# How far the lit ceiling, floor and side walls sit inside the box's.
INSET = 0.06
# How far the lit reflector reaches into the box's walls, ceiling and floor.
OVERLAP = 0.02
# The reflector is cut into this many columns, and (as the side walls are) at least this
# many rows, so a module that is not square on still maps its texture evenly.
COLUMNS = 6
ROWS = 8

# The lit texture's size, and each part's area in it as ( left, top, right, bottom ) in
# pixels. Reflector: s runs left to right, t bottom to top. Ceiling and floor: s left to
# right, t from the reflector (the area's top) to the box's front. Wall: s from the
# reflector (the area's left) to the box's front, t bottom to top.
ATLAS_SIZE = ( 512, 512 )
ATLAS = {
	"reflector": ( 16, 12, 496, 172 ),
	"ceiling": ( 16, 188, 496, 308 ),
	"floor": ( 16, 324, 496, 372 ),
	"wall": ( 16, 388, 144, 500 ),
}

# The module the texture is made from: a rear module of the 44" Valor, which is square
# on. corners are the inside of the box's footprint (back left, back right, front right,
# front left), floor and ceiling its heights, and left and right the reflector's edges
# from bottom to top.
CANONICAL = dict(
	corners = [ ( -2.4185, 0.0 ), ( 2.4185, 0.0 ), ( 2.4185, 1.607 ), ( -2.4185, 1.607 ) ],
	floor = 0.344,
	ceiling = 2.021,
	left = [ ( -2.45, 1.131, 0.33 ), ( -2.45, 0.67, 0.793 ), ( -2.45, 0.372, 1.373 ), ( -2.45, 0.211, 2.035 ) ],
	right = [ ( 2.45, 1.131, 0.33 ), ( 2.45, 0.67, 0.793 ), ( 2.45, 0.372, 1.373 ), ( 2.45, 0.211, 2.035 ) ],
)


def atlas_uv( part, s, t ):
	"""The texture coordinate (u right, v up, as an SMD has it) of ( s, t ) in a part."""
	left, top, right, bottom = ATLAS[part]
	if part == "reflector" or part == "wall":
		col, row = left + s * ( right - left ), bottom - t * ( bottom - top )
	else:
		col, row = left + s * ( right - left ), top + t * ( bottom - top )
	return np.array( [ col / ATLAS_SIZE[0], 1 - row / ATLAS_SIZE[1] ] )


def _unit( v ):
	return v / np.linalg.norm( v )


def _wall( a, b ):
	"""The vertical plane through footprint corners a and b as ( point, normal ), the
	normal to the left of the way from a to b."""
	a, b = np.array( [ *a, 0.0 ] ), np.array( [ *b, 0.0 ] )
	d = b - a
	return a, _unit( np.array( [ -d[1], d[0], 0.0 ] ) )


def _edge_at( points, z ):
	"""The point at height z on an edge of the reflector, a line through points that
	rise from first to last. Its end segments are carried on past its ends."""
	for i in range( len( points ) - 1 ):
		if z <= points[i + 1][2] or i == len( points ) - 2:
			a, b = points[i], points[i + 1]
			return a + ( b - a ) * ( z - a[2] ) / ( b[2] - a[2] )


def _along( a, b, plane, offset = 0.0 ):
	"""How far along the line from a to b (0 at a, 1 at b) it meets a wall plane moved
	along its normal by offset."""
	point, normal = plane
	return ( ( point + normal * offset - a ) @ normal ) / ( ( b - a ) @ normal )


def liner( corners, floor, ceiling, left, right ):
	"""The light mesh of a module (see CANONICAL for the arguments), as a list of
	( part, [ ( position, normal, ( s, t ) ) x3 ] )."""
	back_left, back_right, front_right, front_left = corners
	left = [ np.array( p, float ) for p in left ]
	right = [ np.array( p, float ) for p in right ]

	# The box's side walls, with normals into the box, and its front.
	wall_left = _wall( back_left, front_left )
	wall_left = ( wall_left[0], -wall_left[1] )
	wall_right = _wall( back_right, front_right )
	front = _wall( front_left, front_right )

	# The reflector's normal at each of its rows, and its edges moved forward along them.
	faces = [ _unit( np.cross( left[k + 1] - left[k], right[k] - left[k] ) ) for k in range( len( left ) - 1 ) ]
	normals = [ _unit( faces[max( k - 1, 0 )] + faces[min( k, len( faces ) - 1 )] ) for k in range( len( left ) ) ]
	lifted_left = [ p + LIFT * n for p, n in zip( left, normals ) ]
	lifted_right = [ p + LIFT * n for p, n in zip( right, normals ) ]

	def row( z ):
		"""The lifted reflector's row at height z: its ends on the box's side walls."""
		a, b = _edge_at( lifted_left, z ), _edge_at( lifted_right, z )
		at_left, at_right = _along( a, b, wall_left ), _along( a, b, wall_right )
		return a + ( b - a ) * at_left, a + ( b - a ) * at_right

	def normal_at( z ):
		for k in range( len( lifted_left ) - 1 ):
			if z <= lifted_left[k + 1][2] or k == len( lifted_left ) - 2:
				return faces[k]

	def heights( low, high ):
		"""Row heights from low to high: evenly spaced, plus the reflector's own."""
		zs = set( np.linspace( low, high, ROWS + 1 ) )
		zs |= { p[2] for p in lifted_left if low < p[2] < high }
		return sorted( zs )

	def quad( part, a, b, c, d, normal ):
		"""Two triangles for a quad whose corners are ( position, ( s, t ) ), in order
		around it."""
		return [ ( part, [ ( p, normal, st ) for p, st in tri ] ) for tri in ( ( a, b, c ), ( a, c, d ) ) ]

	mesh = []
	height = ceiling - floor

	# The reflector, from wall to wall and floor to ceiling and a little way into each.
	zs = heights( floor - OVERLAP, ceiling + OVERLAP )
	rows = []
	for z in zs:
		a, b = row( z )
		reach = OVERLAP / np.linalg.norm( b - a )
		ss = np.linspace( -reach, 1 + reach, COLUMNS + 1 )
		rows.append( [ ( a + ( b - a ) * s, ( s, ( z - floor ) / height ) ) for s in ss ] )
	for k in range( len( rows ) - 1 ):
		n = normal_at( ( zs[k] + zs[k + 1] ) / 2 )
		for i in range( COLUMNS ):
			mesh += quad( "reflector", rows[k][i], rows[k][i + 1], rows[k + 1][i + 1], rows[k + 1][i], n )

	# Where the lit walls meet the lit reflector and the box's front, at a height.
	def junction( z, side ):
		a, b = row( z )
		plane = wall_left if side == "left" else wall_right
		return a + ( b - a ) * _along( a, b, plane, INSET )

	def at_front( z, side ):
		point, normal = wall_left if side == "left" else wall_right
		point = point + normal * INSET
		# The line the inset wall and the front share
		along = np.array( [ -normal[1], normal[0], 0.0 ] )
		reach = ( ( front[0] - point ) @ front[1] ) / ( along @ front[1] )
		p = point + along * reach
		return np.array( [ p[0], p[1], z ] )

	low, high = floor + INSET, ceiling - INSET

	# The ceiling and the floor, between the reflector and the front.
	for part, z, normal in ( ( "ceiling", high, np.array( [ 0.0, 0.0, -1.0 ] ) ), ( "floor", low, np.array( [ 0.0, 0.0, 1.0 ] ) ) ):
		back = ( junction( z, "left" ), junction( z, "right" ) )
		ahead = ( at_front( z, "left" ), at_front( z, "right" ) )
		grid = []
		for t in ( 0.0, 0.5, 1.0 ):
			a = back[0] + ( ahead[0] - back[0] ) * t
			b = back[1] + ( ahead[1] - back[1] ) * t
			grid.append( [ ( a + ( b - a ) * s, ( s, t ) ) for s in np.linspace( 0, 1, COLUMNS + 1 ) ] )
		for k in range( 2 ):
			for i in range( COLUMNS ):
				mesh += quad( part, grid[k][i], grid[k][i + 1], grid[k + 1][i + 1], grid[k + 1][i], normal )

	# The side walls, between the reflector and the front.
	zs = heights( low, high )
	for side, normal in ( ( "left", wall_left[1] ), ( "right", wall_right[1] ) ):
		strip = [ ( ( junction( z, side ), ( 0.0, ( z - low ) / ( high - low ) ) ),
			( at_front( z, side ), ( 1.0, ( z - low ) / ( high - low ) ) ) ) for z in zs ]
		for k in range( len( strip ) - 1 ):
			mesh += quad( "wall", strip[k][0], strip[k][1], strip[k + 1][1], strip[k + 1][0], normal )

	return mesh
