"""
Builds the sources of the SoundOff Signal nForce light meshes:

	models/schmal/sos_nforce_48_lights.mdl
	models/schmal/sos_nforce_54_lights.mdl

The photon_sos_nforce_* components draw each of a bar's lights as a mesh light
(PhotonElementMesh). A light's mesh is its own optic, drawn lit:

	reflector   the light's stretch of reflector, set a little inside the bar's own and
	            closed down to it round its edges. Mapped with the picture the light used
	            to draw as a sprite, seen from in front.
	board       the underside of the LED board above it, a little below the bar's own.
	takedowns   a cover over each of the optics that stand out of the reflector of a
	            takedown module.

The bars have no source here, so the lights are read from the compiled models. Both are
modeled the same way, and everything is found by its shape:

	straight modules   a tub: a reflector that curves from the LED board down and
	                   forward to the lens, with rounded ends. One light each.
	ends               one piece that runs round the end of the bar. A reflector of the
	                   same section sweeps round each of its corners, with a wall across
	                   its end toward the middle of the bar; its ribs come in three
	                   groups, one per corner light, and it is cut between them. Between
	                   the two corners is a recess of three cells: the light that faces
	                   sideways.

A reflector's ribs are low ridges on it, pieces of their own. They are left out: the lit
reflector is set in front of them, and the picture on it shows them.

Every mesh is then tied to an element of the bar's component by where that element's 2D
light was and which way it faced.

The meshes stay where their lights are on the bar, so their elements need no position
or angle, and they scale with the bar. Photon reads them with util.GetModelMeshes, which
gives vertices as stored, before the 90 degree turn about Z that studiomdl gives a
model's root bone. So they are written already turned, into the space the bar's lights
are placed in (+Y forward on these bars), and a lights model on its own would show turned
90 degrees from its bar.

Meshes of the same material in one bodypart merge into one. So each light has a bodypart
of its own, numbered as its element, and all share one material: an element's
MeshSubIndex is its own id.

It writes each model's QC, idle.smd and one lights_NN.smd per light into
../sos_nforce_<size>_lights/. Usage (from this folder; needs numpy):

	python lit_texture.py
	python derive_lights.py
	..\\build_models.bat sos_nforce_48_lights sos_nforce_54_lights
"""

import os
import sys

import numpy as np

sys.dont_write_bytecode = True  # keep __pycache__ out of the source tree

HERE = os.path.dirname( os.path.abspath( __file__ ) )
SOURCES = os.path.normpath( os.path.join( HERE, ".." ) )
MODELS = os.path.normpath( os.path.join( HERE, "..", "..", "..", "models" ) )

sys.path.insert( 0, SOURCES )

import decompile_mdl

import atlas

# The material the light meshes are given.
MATERIALS = "schmal/photon/sos_nforce/"
MATERIAL = "light"

# The lights of each bar: ( element id in the bar's component, kind, where the element's
# 2D light was as ( x, y ) in the bar's model space, the yaw of its Angle ). A 2D light
# with no yaw faced +Y, the front of these bars; yaw turns it toward -X. The 2D lights sat
# at the lens, in front of their reflectors, so each is matched to the light nearest to it
# that faces the same way.
BARS = {
	"48": ( "photon/sentry/nforce", [
		( 1, "main", -3.56, 6.6, 0 ), ( 2, "main", 3.56, 6.6, 0 ), ( 3, "main", -11.17, 6.6, 0 ), ( 4, "main", 11.17, 6.6, 0 ),
		( 5, "main", -18.4, 6.6, 0 ), ( 6, "main", 18.4, 6.6, 0 ),
		( 7, "corner", -23.6, 6.1, 16 ), ( 8, "corner", 23.6, 6.1, -16 ), ( 9, "corner", -25.98, 4.75, 43 ), ( 10, "corner", 25.98, 4.75, -43 ),
		( 11, "corner", -27.34, 2.43, 77 ), ( 12, "corner", 27.34, 2.43, -77 ), ( 13, "corner", -27.34, -2.43, 103 ), ( 14, "corner", 27.34, -2.43, -103 ),
		( 15, "corner", -25.98, -4.75, 137 ), ( 16, "corner", 25.98, -4.75, -137 ), ( 17, "corner", -23.6, -6.1, 164 ), ( 18, "corner", 23.6, -6.1, -164 ),
		( 19, "main", -18.4, -6.6, 180 ), ( 20, "main", 18.4, -6.6, 180 ), ( 21, "main", -11.17, -6.6, 180 ), ( 22, "main", 11.17, -6.6, 180 ),
		( 23, "main", -3.56, -6.6, 180 ), ( 24, "main", 3.56, -6.6, 180 ),
		( 25, "corner", -27.65, 0, 90 ), ( 26, "corner", 27.65, 0, -90 ),
	] ),
	"54": ( "sentry/props/nforce_suv", [
		( 1, "main", 0, 6.6, 0 ), ( 2, "main", -7.7, 6.6, 0 ), ( 3, "main", 7.7, 6.6, 0 ), ( 4, "main", -15.4, 6.6, 0 ),
		( 5, "main", 15.4, 6.6, 0 ), ( 6, "main", -22.5, 6.6, 0 ), ( 7, "main", 22.5, 6.6, 0 ),
		( 8, "corner", -27.75, 6.1, 16 ), ( 9, "corner", 27.75, 6.1, -16 ), ( 10, "corner", -30.13, 4.75, 43 ), ( 11, "corner", 30.13, 4.75, -43 ),
		( 12, "corner", -31.49, 2.43, 77 ), ( 13, "corner", 31.49, 2.43, -77 ), ( 14, "corner", -31.49, -2.43, 103 ), ( 15, "corner", 31.49, -2.43, -103 ),
		( 16, "corner", -30.13, -4.75, 137 ), ( 17, "corner", 30.13, -4.75, -137 ), ( 18, "corner", -27.75, -6.1, 164 ), ( 19, "corner", 27.75, -6.1, -164 ),
		( 20, "main", -22.5, -6.6, 180 ), ( 21, "main", 22.5, -6.6, 180 ), ( 22, "main", -15.4, -6.6, 180 ), ( 23, "main", 15.4, -6.6, 180 ),
		( 24, "main", -7.7, -6.6, 180 ), ( 25, "main", 7.7, -6.6, 180 ), ( 26, "main", 0, -6.6, 180 ),
		( 27, "corner", 31.8, 0, -90 ), ( 28, "corner", -31.8, 0, 90 ),
	] ),
}

# The bar's materials that the optics are made of. Everything else is what a light must
# stay clear of.
OPTICS = ( "modules", "leds" )
LENSES = ( "glass", "glass_outer", "glass_side" )

# What each piece of the modules material measures ( across, front to back, height ), by
# which it is told apart. A piece that is none of these is not one this script understands.
TUB_SIZE = ( 6.86, 2.88, 1.83 )
END_SIZE = ( 5.56, 13.0, 1.84 )
PRISM_SIZE = ( 0.41, 0.91, 0.52 )
RIB_HEIGHT = ( 1.8, 1.95 )    # a rib is as high as its reflector
RIB_TRIANGLES = 60            # and has fewer triangles than this
# What a tub's reflector measures across, between the rounded ends.
REFLECTOR_WIDTH = ( 6.5, 6.8 )

# A reflector is smooth: its triangles are gathered across edges that bend less than this
# (degrees). Its rim and the housing behind it meet it at about a right angle. The cells
# of an end's recess have ridges of 42 degrees in them, so an end takes a wider angle.
CREASE = 40
END_CREASE = 50
# What an end's smooth surfaces must measure to be part of its optics: this much area, and
# this much area for their length, which the lip round the housing's mouth does not have.
PATCH_AREA = 0.5
PATCH_BREADTH = 0.15

# How far inside the bar's own surfaces the lit ones are. Less z-fights at a distance;
# more shows as a sheet floating in the reflector. The ribs stand up to 0.06 off the
# reflector, and the lit one has to clear them.
REFLECTOR_LIFT = 0.10
BOARD_DROP = 0.05
PRISM_LIFT = 0.04

# The least room a light mesh must have in front of it, and to the lens anywhere.
FRONT_MARGIN = 0.05
LENS_MARGIN = 0.03

UP = np.array( [ 0.0, 0.0, 1.0 ] )


# --------------------------------------------------------------------------
# Reading a bar
# --------------------------------------------------------------------------

def to_model( v ):
	# The turn studiomdl gives the bar on compile: stored ( x, y ) is model ( -y, x ).
	return np.array( [ -v[1], v[0], v[2] ] )


def read_bar( path ):
	"""The bar's triangles, from the first model of each bodypart, as ( material,
	positions x3 ), already turned into model space."""
	stem = os.path.join( MODELS, *path.split( "/" ) )
	mdl = decompile_mdl.Mdl( stem + ".mdl" )
	vvd = decompile_mdl.Vvd( stem + ".vvd", mdl.checksum )
	vtx = decompile_mdl.Vtx( stem + ".dx90.vtx", mdl.checksum, mdl )
	tris = []
	for bp, part in enumerate( mdl.bodyparts ):
		if not part["models"]:
			continue
		model = part["models"][0]
		base = model["vertexindex"] // 48
		for index, mesh in enumerate( model["meshes"] ):
			material = mdl.textures[mdl.skins[0][mesh["material"]]]
			for tri in vtx.triangles[bp][0][index]:
				vs = [ vvd.vertices[base + mesh["vertexoffset"] + i] for i in tri ]
				points = np.array( [ to_model( v["pos"] ) for v in vs ] )
				# A compiled triangle's corners run clockwise seen from its front.
				normal = np.cross( points[2] - points[0], points[1] - points[0] )
				stored = sum( to_model( v["normal"] ) for v in vs )
				if normal @ stored < 0 and np.linalg.norm( normal ) > 1e-9 and abs( normal @ stored ) > 0.5 * np.linalg.norm( normal ) * np.linalg.norm( stored ):
					sys.exit( "%s: a triangle's corners do not run the way its normals say" % path )
				tris.append( ( material, points ) )
	return tris


def key( p ):
	return tuple( np.round( p, 3 ) )


def islands( tris ):
	"""Groups of triangles joined by shared corners."""
	parent = list( range( len( tris ) ) )

	def find( a ):
		while parent[a] != a:
			parent[a] = parent[parent[a]]
			a = parent[a]
		return a

	seen = {}
	for i, points in enumerate( tris ):
		for p in points:
			k = key( p )
			if k in seen:
				parent[find( i )] = find( seen[k] )
			else:
				seen[k] = i
	groups = {}
	for i in range( len( tris ) ):
		groups.setdefault( find( i ), [] ).append( i )
	return [ np.array( [ tris[i] for i in g ] ) for g in groups.values() ]


def box( piece ):
	points = piece.reshape( -1, 3 )
	return points.min( 0 ), points.max( 0 )


def measures( piece, size, slack = 0.06 ):
	low, high = box( piece )
	return bool( np.all( np.abs( ( high - low ) - np.array( size ) ) < slack ) )


def face_normals( piece ):
	"""Each triangle's normal (out of its front) and its area."""
	normal = np.cross( piece[:, 2] - piece[:, 0], piece[:, 1] - piece[:, 0] )
	length = np.linalg.norm( normal, axis = 1 )
	return normal / np.where( length > 0, length, 1 )[:, None], length / 2


def sort_pieces( bar, where ):
	"""The modules material's pieces by what they are: tubs, ends, ribs and prisms."""
	found = { "tub": [], "end": [], "rib": [], "prism": [] }
	for piece in islands( [ points for material, points in bar if material == "modules" ] ):
		low, high = box( piece )
		size = high - low
		if measures( piece, TUB_SIZE ):
			found["tub"].append( piece )
		elif measures( piece, END_SIZE ):
			found["end"].append( piece )
		elif measures( piece, PRISM_SIZE ):
			found["prism"].append( piece )
		elif len( piece ) < RIB_TRIANGLES and RIB_HEIGHT[0] < size[2] < RIB_HEIGHT[1]:
			found["rib"].append( piece )
		else:
			sys.exit( "%s: a piece of the modules at %s measures %s (%d triangles), which is no tub, end, rib or takedown optic"
				% ( where, np.round( ( low + high ) / 2, 2 ), np.round( size, 2 ), len( piece ) ) )
	return found


def within( piece, other, slack = 0.1 ):
	"""Whether a piece's middle is inside another's box."""
	low, high = box( piece )
	middle = ( low + high ) / 2
	low, high = box( other )
	return bool( np.all( middle >= low - slack ) and np.all( middle <= high + slack ) )


# --------------------------------------------------------------------------
# Reflectors
# --------------------------------------------------------------------------

def patches( piece, crease ):
	"""A piece's smooth surfaces: its triangles (as indices) gathered across every edge
	that bends less than crease degrees."""
	normals, _ = face_normals( piece )
	edges = {}
	for i, points in enumerate( piece ):
		ks = [ key( p ) for p in points ]
		for a, b in ( ( 0, 1 ), ( 1, 2 ), ( 2, 0 ) ):
			edges.setdefault( frozenset( ( ks[a], ks[b] ) ), [] ).append( i )

	limit = np.cos( np.radians( crease ) )
	left = set( range( len( piece ) ) )
	out = []
	while left:
		seed = left.pop()
		chosen, queue = [ seed ], [ seed ]
		while queue:
			i = queue.pop()
			ks = [ key( p ) for p in piece[i] ]
			for a, b in ( ( 0, 1 ), ( 1, 2 ), ( 2, 0 ) ):
				for j in edges[frozenset( ( ks[a], ks[b] ) )]:
					if j in left and normals[i] @ normals[j] > limit:
						left.discard( j )
						chosen.append( j )
						queue.append( j )
		out.append( sorted( chosen ) )
	return out


def corner_normals( surface ):
	"""A normal for each corner of a surface's triangles, shared by the triangles that
	meet there (each counted by its angle at the corner), so the surface holds together
	when it is lifted."""
	normals, _ = face_normals( surface )
	sums = {}
	for points, normal in zip( surface, normals ):
		for c in range( 3 ):
			a, b = points[( c + 1 ) % 3] - points[c], points[( c + 2 ) % 3] - points[c]
			la, lb = np.linalg.norm( a ), np.linalg.norm( b )
			if la < 1e-9 or lb < 1e-9:
				continue
			angle = np.arccos( np.clip( a @ b / ( la * lb ), -1, 1 ) )
			sums[key( points[c] )] = sums.get( key( points[c] ), 0 ) + normal * angle
	return np.array( [ [ sums[key( p )] / np.linalg.norm( sums[key( p )] ) for p in points ] for points in surface ] )


def reflector_of( piece, origin, direction, where ):
	"""The smooth surface of a piece that a ray first meets."""
	distance = cast_each( piece, origin, direction )
	if not np.isfinite( distance.min() ):
		sys.exit( "%s: nothing to be seen of its reflector from in front" % where )
	seed = int( np.argmin( distance ) )
	surface = piece[next( patch for patch in patches( piece, CREASE ) if seed in patch )]
	return surface, corner_normals( surface )


def clip( surface, normals, point, direction ):
	"""A surface cut by a plane: what is behind it and what is in front, each as
	( triangles, corner normals )."""
	sides = ( [], [] ), ( [], [] )
	for points, ns in zip( surface, normals ):
		d = ( points - point ) @ direction
		for side, sign in enumerate( ( -1, 1 ) ):
			polygon = []
			for c in range( 3 ):
				n = ( c + 1 ) % 3
				if d[c] * sign >= 0:
					polygon.append( ( points[c], ns[c] ) )
				if ( d[c] * sign >= 0 ) != ( d[n] * sign >= 0 ):
					# From the same end whichever triangle the edge is met in, so both get the same corner.
					a, b = ( c, n ) if key( points[c] ) < key( points[n] ) else ( n, c )
					t = d[a] / ( d[a] - d[b] )
					normal = ns[a] + ( ns[b] - ns[a] ) * t
					polygon.append( ( points[a] + ( points[b] - points[a] ) * t, normal / np.linalg.norm( normal ) ) )
			for k in range( 1, len( polygon ) - 1 ):
				corners = ( polygon[0], polygon[k], polygon[k + 1] )
				sides[side][0].append( [ p for p, _ in corners ] )
				sides[side][1].append( [ n for _, n in corners ] )
	return tuple( ( np.array( tris ).reshape( -1, 3, 3 ), np.array( ns ).reshape( -1, 3, 3 ) ) for tris, ns in sides )


def light_mesh( surface, normals, facing, kind, prisms = () ):
	"""A light's triangles, each three ( position, normal, uv ), from its stretch of
	reflector: see the notes at the top."""
	right = np.cross( -facing, UP )  # for someone looking at the light
	lifted = surface + normals * REFLECTOR_LIFT
	top, bottom = surface[..., 2].max(), surface[..., 2].min()
	across = lifted @ right
	depth = lifted @ facing
	left, width = across.min(), np.ptp( across )
	back, room = depth.min(), np.ptp( depth )

	def on_reflector( p ):
		return atlas.uv( kind, ( p @ right - left ) / width, ( top - p[2] ) / ( top - bottom ) )

	def on_board( p ):
		return atlas.uv( "board_" + kind, ( p @ right - left ) / width, ( p @ facing - back ) / room )

	tris = []
	for points, ns in zip( lifted, normals ):
		tris.append( [ ( p, n, on_reflector( p ) ) for p, n in zip( points, ns ) ] )

	# Closed down to the bar's reflector along every open edge, so nothing unlit shows
	# under the lifted one's edge.
	edges = {}
	for i, points in enumerate( surface ):
		for a, b in ( ( 0, 1 ), ( 1, 2 ), ( 2, 0 ) ):
			edges.setdefault( frozenset( ( key( points[a] ), key( points[b] ) ) ), [] ).append( ( i, a, b ) )
	for uses in edges.values():
		if len( uses ) != 1:
			continue
		i, a, b = uses[0]
		quad = [ ( lifted[i, a], facing, on_reflector( lifted[i, a] ) ), ( lifted[i, b], facing, on_reflector( lifted[i, b] ) ),
			( surface[i, b], facing, on_reflector( lifted[i, b] ) ), ( surface[i, a], facing, on_reflector( lifted[i, a] ) ) ]
		tris += [ [ quad[0], quad[1], quad[2] ], [ quad[0], quad[2], quad[3] ] ]

	# The board's underside: all of it that is over the reflector, which is the reflector
	# seen from above.
	for points in lifted:
		flat = points.copy()
		flat[:, 2] = top - BOARD_DROP
		if np.linalg.norm( np.cross( flat[1] - flat[0], flat[2] - flat[0] ) ) > 1e-6:
			tris.append( [ ( p, -UP, on_board( p ) ) for p in flat ] )

	# A cover over each takedown optic, a little outside it all round.
	for prism in prisms:
		prism_normals, _ = face_normals( prism )
		sums = {}
		for points, normal in zip( prism, prism_normals ):
			for p in points:
				sums[key( p )] = sums.get( key( p ), 0 ) + normal
		for points in prism:
			corners = []
			for p in points:
				normal = sums[key( p )] / np.linalg.norm( sums[key( p )] )
				corners.append( ( p + normal * PRISM_LIFT, normal, atlas.uv( "white", 0.5, 0.5 ) ) )
			tris.append( corners )
	return tris


def find_tubs( found, where ):
	"""The straight modules, each as a dict: center, facing (unit vector out of it),
	width and mesh(), which builds its triangles."""
	lights = []
	for tub in found["tub"]:
		low, high = box( tub )
		middle = ( low + high ) / 2
		here = "%s: the module at %s" % ( where, np.round( middle, 2 ) )
		facing = np.array( [ 0.0, np.sign( middle[1] ), 0.0 ] )
		right = np.cross( -facing, UP )
		# Low on the reflector and off the middle: clear of a takedown module's optics.
		origin = middle + facing * 4 + right * 0.36 + UP * ( low[2] + 0.25 * ( high[2] - low[2] ) - middle[2] )
		surface, normals = reflector_of( tub, origin, -facing, here )
		s_low, s_high = box( surface )
		width = s_high[0] - s_low[0]
		if not REFLECTOR_WIDTH[0] < width < REFLECTOR_WIDTH[1]:
			sys.exit( "%s has a reflector %.2f across (%d triangles), not between %.2f and %.2f" % ( here, width, len( surface ), *REFLECTOR_WIDTH ) )
		if high[2] - s_high[2] > 0.02 or s_low[2] - low[2] > 0.08:
			sys.exit( "%s has a reflector from %.2f to %.2f high, short of its housing's %.2f to %.2f" % ( here, s_low[2], s_high[2], low[2], high[2] ) )

		ribs = [ r for r in found["rib"] if within( r, tub ) ]
		prisms = [ p for p in found["prism"] if within( p, tub ) ]
		if bool( ribs ) == bool( prisms ):
			sys.exit( "%s has %d ribs and %d takedown optics; it should have one or the other" % ( here, len( ribs ), len( prisms ) ) )
		lights.append( dict( center = ( s_low + s_high ) / 2, facing = facing, width = width, optics = len( prisms ),
			mesh = lambda surface = surface, normals = normals, facing = facing, prisms = prisms: light_mesh( surface, normals, facing, "main", prisms ) ) )
	return lights


def find_ends( found, where ):
	"""The lights of the bar's ends, as dicts like find_tubs': seven to an end."""
	lights = []
	for end in found["end"]:
		low, high = box( end )
		middle = ( low + high ) / 2
		side = np.sign( middle[0] )
		here = "%s: the end at %s" % ( where, np.round( middle, 2 ) )
		outward = np.array( [ side, 0.0, 0.0 ] )

		# Its optics: the smooth surfaces that are not the housing (which faces the middle
		# of the bar) or the lip round its mouth.
		normals, areas = face_normals( end )
		sweeps, walls, cells = { 1: [], -1: [] }, { 1: [], -1: [] }, []
		for patch in patches( end, END_CREASE ):
			surface = end[patch]
			area = areas[patch].sum()
			p_low, p_high = box( surface )
			facing = ( normals[patch] * areas[patch, None] ).sum( 0 ) / area
			if area < PATCH_AREA or area / np.linalg.norm( p_high - p_low ) < PATCH_BREADTH or facing @ outward < -0.5:
				continue
			if p_low[1] < 0 < p_high[1] or min( abs( p_low[1] ), abs( p_high[1] ) ) < 0.5 * ( high[1] - low[1] ) / 2 and area < 5:
				cells.append( surface )
			elif area > 10:
				sweeps[np.sign( p_low[1] + p_high[1] )].append( surface )
			else:
				walls[np.sign( p_low[1] + p_high[1] )].append( surface )
		if any( len( sweeps[half] ) != 1 or len( walls[half] ) != 1 for half in ( 1, -1 ) ) or len( cells ) != 3:
			sys.exit( "%s has %d and %d corner reflectors, %d and %d walls at their ends and %d cells between them, not one of each and three cells"
				% ( here, len( sweeps[1] ), len( sweeps[-1] ), len( walls[1] ), len( walls[-1] ), len( cells ) ) )

		# The ribs in order round the end, front to rear, and the groups they come in.
		inner = low[0] if side > 0 else high[0]
		ribs = [ sum( box( r ) ) / 2 for r in found["rib"] if within( r, end ) ]
		ribs.sort( key = lambda c: -np.arctan2( c[1], ( c[0] - inner ) * side ) )
		ribs = np.array( ribs ) * [ 1, 1, 0 ]
		gaps = np.linalg.norm( np.diff( ribs, axis = 0 ), axis = 1 )
		groups = np.split( ribs, np.where( gaps > 2.2 * np.median( gaps ) )[0] + 1 )
		if len( groups ) != 6 or min( len( g ) for g in groups ) < 8:
			sys.exit( "%s has its ribs in groups of %s, not six groups" % ( here, [ len( g ) for g in groups ] ) )

		def between( a, b ):
			step = b[0] - a[-1]
			return ( a[-1] + b[0] ) / 2, step / np.linalg.norm( step )

		def square_to( group ):
			# The way a group's ribs face: square to the line they stand in, out of the bar.
			along = group[-1] - group[0]
			facing = np.cross( along, UP )
			return facing / np.linalg.norm( facing ) * np.sign( facing @ ( group.mean( 0 ) - middle * [ 0, 1, 0 ] - outward * inner ) )

		# Front to rear: a corner's three lights (the first with the wall at its end), the
		# one that faces sideways, and the other corner's three. Each as ( triangles,
		# corner normals, facing ).
		stretches = []
		for half, ( first, second, third ) in ( ( 1, groups[:3] ), ( -1, groups[3:] ) ):
			surface = np.concatenate( [ sweeps[half][0], walls[half][0] ] )
			rest = ( surface, corner_normals( surface ) )
			for group, ( point, direction ) in ( ( first, between( first, second ) ), ( second, between( second, third ) ) ):
				behind, rest = clip( *rest, point, direction )
				stretches.append( ( *behind, square_to( group ) ) )
			stretches.append( ( *rest, square_to( third ) ) )
			if half == 1:
				surface = np.concatenate( cells )
				stretches.append( ( surface, corner_normals( surface ), outward ) )

		for index, ( stretch, stretch_normals, facing ) in enumerate( stretches ):
			if len( stretch ) < 4:
				sys.exit( "%s: stretch %d of its reflector is empty" % ( here, index + 1 ) )
			if len( islands( list( stretch ) ) ) != 1:
				sys.exit( "%s: stretch %d of its reflector is in pieces" % ( here, index + 1 ) )
			s_low, s_high = box( stretch )
			right = np.cross( -facing, UP )
			lights.append( dict( center = ( s_low + s_high ) / 2, facing = facing, width = np.ptp( stretch.reshape( -1, 3 ) @ right ), optics = 0,
				mesh = lambda stretch = stretch, stretch_normals = stretch_normals, facing = facing: light_mesh( stretch, stretch_normals, facing, "corner" ) ) )
	return lights


# --------------------------------------------------------------------------
# Rays and distances against the bar
# --------------------------------------------------------------------------

def cast_each( tris, origin, direction ):
	"""Distance along one ray to each triangle (inf where it misses)."""
	t = np.asarray( tris )
	v0, e1, e2 = t[:, 0], t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
	h = np.cross( direction, e2 )
	a = np.einsum( "tk,tk->t", h, e1 )
	ok = np.abs( a ) > 1e-12
	f = np.where( ok, 1 / np.where( ok, a, 1 ), 0 )
	s = origin - v0
	u = f * np.einsum( "tk,tk->t", s, h )
	q = np.cross( s, e1 )
	v = f * ( q @ direction )
	dist = f * np.einsum( "tk,tk->t", e2, q )
	hit = ok & ( u >= 0 ) & ( v >= 0 ) & ( u + v <= 1 ) & ( dist > 1e-6 )
	return np.where( hit, dist, np.inf )


def cast( tris, origins, direction ):
	"""Distance along each ray to the first triangle hit (inf for none)."""
	return np.array( [ cast_each( tris, origin, direction ).min() for origin in origins ] )


def distance_to( tris, points ):
	"""The least distance from any of the points to any of the triangles."""
	t = np.asarray( tris )
	a, b, c = t[:, 0][None], t[:, 1][None], t[:, 2][None]
	p = np.asarray( points )[:, None, :]

	def segment( p, a, b ):
		ab = b - a
		s = np.clip( np.einsum( "ptk,ptk->pt", p - a, np.broadcast_to( ab, ( p.shape[0], *ab.shape[1:] ) ) ) / np.maximum( np.einsum( "ptk,ptk->pt", ab, ab ), 1e-12 ), 0, 1 )
		return np.linalg.norm( p - ( a + ab * s[..., None] ), axis = 2 )

	normal = np.cross( b - a, c - a )
	length = np.linalg.norm( normal, axis = 2 )
	normal = normal / np.maximum( length, 1e-12 )[..., None]
	off = np.einsum( "ptk,ptk->pt", p - a, np.broadcast_to( normal, ( p.shape[0], *normal.shape[1:] ) ) )
	foot = p - normal * off[..., None]
	# Inside the triangle if the foot is on the inner side of all three edges.
	inside = np.ones( off.shape, bool )
	for u, v in ( ( a, b ), ( b, c ), ( c, a ) ):
		inside &= np.einsum( "ptk,ptk->pt", np.cross( v - u, foot - u ), np.broadcast_to( normal, ( p.shape[0], *normal.shape[1:] ) ) ) >= 0
	edge = np.minimum( np.minimum( segment( p, a, b ), segment( p, b, c ) ), segment( p, c, a ) )
	return float( np.where( inside & ( length > 1e-12 ), np.abs( off ), edge ).min() )


# --------------------------------------------------------------------------
# Writing
# --------------------------------------------------------------------------

def write_smd( path, tris ):
	"""tris: [ ( position, normal, uv ) x3 ], in the bar's model space: see the notes at
	the top. All weighted to the one bone."""
	out = [ "version 1", "nodes", '  0 "lights" -1', "end", "skeleton", "time 0",
		"  0 0.000000 0.000000 0.000000 0.000000 0.000000 0.000000", "end", "triangles" ]
	for corners in tris:
		out.append( MATERIAL )
		for p, n, uv in corners:
			out.append( "  0 %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f 1 0 1.000000" % ( *p, *n, *uv ) )
	out.append( "end" )
	with open( path, "w", newline = "\r\n" ) as f:
		f.write( "\n".join( out ) + "\n" )


def write_idle( path ):
	with open( path, "w", newline = "\r\n" ) as f:
		f.write( "version 1\nnodes\n  0 \"lights\" -1\nend\nskeleton\ntime 0\n"
			"  0 0.000000 0.000000 0.000000 0.000000 0.000000 0.000000\nend\n" )


def write_qc( path, size, count ):
	lines = [
		'// SoundOff Signal nForce (%s") light meshes: the meshes the photon_sos_nforce_%s' % ( size, size ),
		'// component draws its lights with. Never shown as a model.',
		'//',
		'// Generated by ../sos_nforce/derive_lights.py from the bar\'s compiled model; run it',
		'// again rather than editing this, then build with ../build_models.bat. The meshes',
		'// are in the bar\'s model space, turned 90 degrees from the space its vertices are',
		'// stored in.',
		'//',
		'// One bodypart per light, all of one material: lights_NN is the mesh of element NN',
		'// of the component, which finds it by that number (MeshSubIndex).',
		"",
		'$modelname "schmal/sos_nforce_%s_lights.mdl"' % size,
		"",
	]
	for number in range( 1, count + 1 ):
		lines += [ '$bodygroup "lights_%02d"' % number, "{", '\tstudio "lights_%02d.smd"' % number, "}", "" ]
	lines += [
		'$surfaceprop "default"',
		'$cdmaterials "%s"' % MATERIALS,
		"",
		'$sequence "idle" "idle.smd" activity ACT_IDLE -1 fps 30 loop',
	]
	with open( path, "w", newline = "\n" ) as f:
		f.write( "\n".join( lines ) + "\n" )


# --------------------------------------------------------------------------

def derive( size ):
	where = 'the %s" bar' % size
	path, elements = BARS[size]
	bar = read_bar( path )
	found = sort_pieces( bar, where )
	lights = { "main": find_tubs( found, where ), "corner": find_ends( found, where ) }
	for kind in lights:
		wanted = sum( 1 for e in elements if e[1] == kind )
		if len( lights[kind] ) != wanted:
			sys.exit( "%s: found %d %s lights for %d elements" % ( where, len( lights[kind] ), kind, wanted ) )
	if [ e[0] for e in elements ] != list( range( 1, len( elements ) + 1 ) ):
		sys.exit( "%s: its elements are not numbered 1 to %d" % ( where, len( elements ) ) )
	if len( elements ) > 32:
		sys.exit( "%s: %d lights, and Source allows 32 bodyparts" % ( where, len( elements ) ) )

	obstacles = np.array( [ points for material, points in bar if material not in OPTICS ] )
	lenses = np.array( [ points for material, points in bar if material in LENSES ] )
	if not len( lenses ):
		sys.exit( "%s has no lens" % where )

	out = os.path.join( SOURCES, "sos_nforce_%s_lights" % size )
	os.makedirs( out, exist_ok = True )

	print( '%s\nelement  kind    light at (model space)  facing  width  optics  triangles  room in front  to the lens' % where )
	taken = set()
	for element, kind, x, y, yaw in elements:
		at = np.array( [ x, y ] )
		nearest = min( range( len( lights[kind] ) ), key = lambda i: np.linalg.norm( lights[kind][i]["center"][:2] - at ) )
		light = lights[kind][nearest]
		if ( kind, nearest ) in taken or np.linalg.norm( light["center"][:2] - at ) > 1.6:
			sys.exit( "%s: no light of its own near element %d" % ( where, element ) )
		taken.add( ( kind, nearest ) )
		# A 2D light with no yaw faced +Y; yaw turns it toward -X.
		faces = np.degrees( np.arctan2( -light["facing"][0], light["facing"][1] ) )
		if abs( ( faces - yaw + 180 ) % 360 - 180 ) > 10:
			sys.exit( "%s: the light nearest element %d faces %.1f, not %.1f" % ( where, element, faces, yaw ) )

		mesh = light["mesh"]()
		points = np.unique( np.round( [ p for corners in mesh for p, _, _ in corners ], 4 ), axis = 0 )
		# Nothing of the bar may be close in front of the mesh, where it could cut through,
		# and the lens is drawn over it: it must not reach that anywhere.
		room = cast( obstacles, points, light["facing"] ).min()
		if room < FRONT_MARGIN:
			sys.exit( "%s: element %d's mesh has only %.3f in front of it" % ( where, element, room ) )
		lens = distance_to( lenses, points )
		if lens < LENS_MARGIN:
			sys.exit( "%s: element %d's mesh comes within %.3f of the lens" % ( where, element, lens ) )

		write_smd( os.path.join( out, "lights_%02d.smd" % element ), mesh )
		print( "%7d  %-6s  ( %6.2f, %6.2f, %5.2f )  %6.1f  %5.2f  %6d  %9d  %13.2f  %11.2f"
			% ( element, kind, *light["center"], faces, light["width"], light["optics"], len( mesh ), room, lens ) )

	write_idle( os.path.join( out, "idle.smd" ) )
	write_qc( os.path.join( out, "sos_nforce_%s_lights.qc" % size ), size, len( elements ) )
	print( "wrote sos_nforce_%s_lights.qc, idle.smd and lights_01..%02d.smd\n" % ( size, len( elements ) ) )


if __name__ == "__main__":
	for bar in sys.argv[1:] or BARS:
		derive( bar )
