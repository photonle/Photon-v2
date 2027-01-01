"""
Builds the sources of the Whelen Legacy light meshes:

	models/schmal/whelen_legacy_44_lights.mdl
	models/schmal/whelen_legacy_48_lights.mdl
	models/schmal/whelen_legacy_54_lights.mdl

The photon_whe_legacy_* components draw each of a bar's lights as a mesh light
(PhotonElementMesh), mapped with the texture the light used to draw as a sprite:

	linear module   its stretch of the reflector trough it sits in (the back, the
	                slopes above and below it and the LED ridge along the middle), set a
	                little inside the bar's own. materials/photon/lights/legacy_module_mesh.png,
	                which lit_texture.py makes from the sprite's legacy_module_detail.png
	TIR3            a dish over each of its three cones. legacy_tir3_shape.png, as the sprite

The bars have no source here, so the lights are read from the compiled models in
models/schmal/. All three are modeled the same way, and everything is found by its shape:

	troughs   the triangles of the bar that show the reflector strip of its texture. A
	          trough is one or two modules long, and at each end of the bar one runs
	          round the corner: a module on the face, then two on the angled part. Nothing
	          in the model marks where one module ends and the next begins, so a stretch
	          is divided evenly.
	TIR3s     the housings in the takedown and alley bodyparts' first models (their TIR
	          options), each with three cones around a post.

Every mesh is then tied to an element of the bar's component by where that element's 2D
light was and which way it faced.

The meshes stay where their lights are on the bar, so their elements need no position
or angle, and they scale with the bar. Photon reads them with util.GetModelMeshes, which
gives vertices as stored, before the 90 degree turn about Z that studiomdl gives a
model's root bone. So they are written already turned, into the space the bar's lights
are placed in (+X forward), and a lights model on its own would show turned 90 degrees
from its bar.

Meshes of the same material in one bodypart merge into one, and Source allows 32
bodyparts, fewer than a bar has modules. So the lights are of three kinds, each with its
own material, and a bodypart holds at most one of each:

	light_front   the linear modules of the front half, elements 1 to 18
	light_rear    the linear modules of the rear half, elements 19 and up
	light_tir3    the TIR3s

An element finds its mesh by the material (MeshName) and its MeshSubIndex: its place among
the elements of its kind, which is its bodypart's number. The QC lists them.

It writes each model's QC, idle.smd and one lights_NN.smd per bodypart into
../whelen_legacy_<size>_lights/. Usage (from this folder; needs numpy):

	python lit_texture.py
	python derive_lights.py
	..\\build_models.bat whelen_legacy_44_lights whelen_legacy_48_lights whelen_legacy_54_lights
"""

import os
import sys

import numpy as np

sys.dont_write_bytecode = True  # keep __pycache__ out of the source tree

HERE = os.path.dirname( os.path.abspath( __file__ ) )
SOURCES = os.path.normpath( os.path.join( HERE, ".." ) )
MODELS = os.path.normpath( os.path.join( HERE, "..", "..", "..", "models", "schmal" ) )

sys.path.insert( 0, SOURCES )

import decompile_mdl

# The materials the light meshes are given, in the bars' own materials folder.
MATERIALS = "schmal/photon/whelen_legacy/"
KINDS = ( "front", "rear", "tir3" )

# The lights of each bar: ( element id in the bar's component, kind, where the element's
# 2D light was as ( x, y ) in the bar's model space, the way it faced in degrees from +X ).
# The 2D lights sat at the lens, in front of their modules, so each is matched to the
# light nearest to it that faces the same way.
BARS = {
	"44": [
		( 1, "front", 6.96, 2.3, 0 ), ( 2, "front", 6.96, -2.3, 0 ), ( 3, "front", 6.96, 5.38, 0 ), ( 4, "front", 6.96, -5.38, 0 ),
		( 5, "front", 6.96, 8.66, 0 ), ( 6, "front", 6.96, -8.66, 0 ), ( 7, "front", 6.96, 11.74, 0 ), ( 8, "front", 6.96, -11.74, 0 ),
		( 9, "front", 6.96, 15.02, 0 ), ( 10, "front", 6.96, -15.02, 0 ), ( 11, "front", 6.96, 18.1, 0 ), ( 12, "front", 6.96, -18.1, 0 ),
		( 13, "front", 6.96, 21.37, 0 ), ( 14, "front", 6.96, -21.37, 0 ), ( 15, "front", 5.87, 24, 45 ), ( 16, "front", 5.87, -24, -45 ),
		( 17, "front", 3.395, 26.475, 45 ), ( 18, "front", 3.395, -26.475, -45 ), ( 19, "rear", -3.395, 26.475, 135 ), ( 20, "rear", -3.395, -26.475, -135 ),
		( 21, "rear", -5.87, 24, 135 ), ( 22, "rear", -5.87, -24, -135 ), ( 23, "rear", -6.96, 21.37, 180 ), ( 24, "rear", -6.96, -21.37, 180 ),
		( 25, "rear", -6.96, 18.1, 180 ), ( 26, "rear", -6.96, -18.1, 180 ), ( 27, "rear", -6.96, 15.02, 180 ), ( 28, "rear", -6.96, -15.02, 180 ),
		( 29, "rear", -6.96, 11.74, 180 ), ( 30, "rear", -6.96, -11.74, 180 ), ( 31, "rear", -6.96, 8.66, 180 ), ( 32, "rear", -6.96, -8.66, 180 ),
		( 33, "rear", -6.96, 5.38, 180 ), ( 34, "rear", -6.96, -5.38, 180 ), ( 35, "rear", -6.96, 2.3, 180 ), ( 36, "rear", -6.96, -2.3, 180 ),
		( 37, "tir3", 0, 28, 90 ), ( 38, "tir3", 0, -28, -90 ),
	],
	"48": [
		( 1, "front", 6.85, 5.67, 0 ), ( 2, "front", 6.85, -5.67, 0 ), ( 3, "front", 6.85, 8.74, 0 ), ( 4, "front", 6.85, -8.74, 0 ),
		( 5, "front", 6.85, 11.95, 0 ), ( 6, "front", 6.85, -11.95, 0 ), ( 7, "front", 6.85, 15.02, 0 ), ( 8, "front", 6.85, -15.02, 0 ),
		( 9, "front", 6.85, 18.25, 0 ), ( 10, "front", 6.85, -18.25, 0 ), ( 11, "front", 6.85, 21.32, 0 ), ( 12, "front", 6.85, -21.32, 0 ),
		( 13, "front", 6.85, 24.6, 0 ), ( 14, "front", 6.85, -24.6, 0 ), ( 15, "front", 5.72, 27.18, 47.5 ), ( 16, "front", 5.72, -27.18, -47.5 ),
		( 17, "front", 3.3, 29.4, 47.5 ), ( 18, "front", 3.3, -29.4, -47.5 ), ( 19, "rear", -3.3, 29.4, 132.5 ), ( 20, "rear", -3.3, -29.4, -132.5 ),
		( 21, "rear", -5.72, 27.18, 132.5 ), ( 22, "rear", -5.72, -27.18, -132.5 ), ( 23, "rear", -6.85, 24.6, 180 ), ( 24, "rear", -6.85, -24.6, 180 ),
		( 25, "rear", -6.85, 21.32, 180 ), ( 26, "rear", -6.85, -21.32, 180 ), ( 27, "rear", -6.85, 18.25, 180 ), ( 28, "rear", -6.85, -18.25, 180 ),
		( 29, "rear", -6.85, 15.02, 180 ), ( 30, "rear", -6.85, -15.02, 180 ), ( 31, "rear", -6.85, 11.95, 180 ), ( 32, "rear", -6.85, -11.95, 180 ),
		( 33, "rear", -6.85, 8.74, 180 ), ( 34, "rear", -6.85, -8.74, 180 ), ( 35, "rear", -6.85, 5.67, 180 ), ( 36, "rear", -6.85, -5.67, 180 ),
		( 37, "rear", -6.85, 2.31, 180 ), ( 38, "rear", -6.85, -2.31, 180 ), ( 39, "tir3", 6.85, 2.31, 0 ), ( 40, "tir3", 6.85, -2.34, 0 ),
		( 41, "tir3", 0, 30.75, 90 ), ( 42, "tir3", 0, -30.75, -90 ),
	],
	"54": [
		( 1, "front", 6.9, 9.25, 0 ), ( 2, "front", 6.9, -9.25, 0 ), ( 3, "front", 6.9, 12.33, 0 ), ( 4, "front", 6.9, -12.33, 0 ),
		( 5, "front", 6.9, 15.6, 0 ), ( 6, "front", 6.9, -15.6, 0 ), ( 7, "front", 6.9, 18.68, 0 ), ( 8, "front", 6.9, -18.68, 0 ),
		( 9, "front", 6.9, 21.9, 0 ), ( 10, "front", 6.9, -21.9, 0 ), ( 11, "front", 6.9, 24.98, 0 ), ( 12, "front", 6.9, -24.98, 0 ),
		( 13, "front", 6.9, 28.25, 0 ), ( 14, "front", 6.9, -28.25, 0 ), ( 15, "front", 5.8, 30.88, 45 ), ( 16, "front", 5.8, -30.88, -45 ),
		( 17, "front", 3.36, 33.32, 45 ), ( 18, "front", 3.36, -33.32, -45 ), ( 19, "rear", -3.36, 33.32, 135 ), ( 20, "rear", -3.36, -33.32, -135 ),
		( 21, "rear", -5.8, 30.88, 135 ), ( 22, "rear", -5.8, -30.88, -135 ), ( 23, "rear", -6.9, 28.25, 180 ), ( 24, "rear", -6.9, -28.25, 180 ),
		( 25, "rear", -6.9, 24.98, 180 ), ( 26, "rear", -6.9, -24.98, 180 ), ( 27, "rear", -6.9, 21.9, 180 ), ( 28, "rear", -6.9, -21.9, 180 ),
		( 29, "rear", -6.9, 18.68, 180 ), ( 30, "rear", -6.9, -18.68, 180 ), ( 31, "rear", -6.9, 15.6, 180 ), ( 32, "rear", -6.9, -15.6, 180 ),
		( 33, "rear", -6.9, 12.33, 180 ), ( 34, "rear", -6.9, -12.33, 180 ), ( 35, "rear", -6.9, 9.25, 180 ), ( 36, "rear", -6.9, -9.25, 180 ),
		( 37, "rear", -6.9, 4.7, 180 ), ( 38, "rear", -6.9, -4.7, 180 ), ( 39, "rear", -6.9, 1.62, 180 ), ( 40, "rear", -6.9, -1.62, 180 ),
		( 41, "tir3", 6.94, 4.78, 0 ), ( 42, "tir3", 6.94, -4.78, 0 ), ( 43, "tir3", 6.94, 1.65, 0 ), ( 44, "tir3", 6.94, -1.65, 0 ),
		( 45, "tir3", 0, 34.78, 90 ), ( 46, "tir3", 0, -34.78, -90 ),
	],
}

# Where the bar's texture (1024 square) shows the clear reflector strip that every trough
# is mapped with, in pixels: ( left, top, right, bottom ).
BAR_TEXTURE = 1024
REFLECTOR_STRIP = ( 14, 812, 527, 912 )

# A trough's cross-section, bottom to top, as each corner's depth in front of the back:
# the lower slope's two corners, the back's lower edge, the five corners of the LED ridge
# (its feet taken as on the back), and the same mirrored above. A trough that does not
# measure like this is not one this script understands.
TROUGH_DEPTHS = ( 0.40, 0.19, 0.0, 0.0, 0.09, 0.12, 0.09, 0.0, 0.0, 0.19, 0.40 )
TROUGH_HEIGHT = 1.39   # between its outer corners
MODULE_LENGTH = 3.15   # the bar's modules are between 3.1 and 3.25 long

# How far inside the bar's own surfaces the lit ones are. Less z-fights at a distance;
# more shows as a sheet floating in the trough. The slopes run toward the viewer, so
# they take less than the back.
BACK_LIFT = 0.10
SLOPE_LIFT = 0.06
# Short of a trough's end wall by this much.
END_INSET = 0.03

# Where legacy_module_mesh.png (256 x 128) is put on a module, in pixels: its width
# across the module's length, and these rows at the trough's upper and lower outer
# corners. That is the whole picture over the trough's mouth, seen from in front, as the
# sprite showed it.
MODULE_TEXTURE = ( 256, 128 )
MODULE_COLUMNS = ( 1, 255 )
MODULE_ROWS = ( 0, 128 )   # top, bottom

# A TIR3's cones, measured back from its face: the post in the middle of each, the ring
# halfway up the cone and the opening. The lit dish is set this far in front of the post
# and the cone, and ends this far inside the opening and behind the face.
TIR_LIFT = 0.06
TIR_EDGE_INSET = 0.03
TIR_EDGE_DEPTH = 0.02
TIR_SEGMENTS = 16
# The three discs of legacy_tir3_shape.png (256 x 128): centers and radius in pixels. A
# dish is mapped inside its disc, short of the disc's soft edge.
TIR_TEXTURE = ( 256, 128 )
TIR_DISCS = ( ( 42.5, 63 ), ( 127.5, 63 ), ( 212.5, 63 ) )
TIR_DISC_RADIUS = 33

# The least room a light mesh must have in front of it (to the lens).
FRONT_MARGIN = 0.05

UP = np.array( [ 0.0, 0.0, 1.0 ] )


# --------------------------------------------------------------------------
# Reading a bar
# --------------------------------------------------------------------------

def to_model( v ):
	# The turn studiomdl gives the bar on compile: stored ( x, y ) is model ( -y, x ).
	return np.array( [ -v[1], v[0], v[2] ] )


def read_bar( size ):
	"""The bar's triangles by bodypart name, from the first model of each bodypart: the
	bar itself (under "bar") and the default option of each bodygroup. Each triangle is
	( material, positions x3, uvs x3 in pixels of the bar's texture ), already turned into
	model space."""
	stem = os.path.join( MODELS, "whelen_legacy_%s" % size )
	mdl = decompile_mdl.Mdl( stem + ".mdl" )
	vvd = decompile_mdl.Vvd( stem + ".vvd", mdl.checksum )
	vtx = decompile_mdl.Vtx( stem + ".dx90.vtx", mdl.checksum, mdl )
	parts = {}
	for bp, part in enumerate( mdl.bodyparts ):
		if not part["models"]:
			continue
		model = part["models"][0]
		base = model["vertexindex"] // 48
		tris = []
		for index, mesh in enumerate( model["meshes"] ):
			material = mdl.textures[mdl.skins[0][mesh["material"]]]
			for tri in vtx.triangles[bp][0][index]:
				vs = [ vvd.vertices[base + mesh["vertexoffset"] + i] for i in tri ]
				tris.append( ( material, np.array( [ to_model( v["pos"] ) for v in vs ] ),
					np.array( [ v["uv"] for v in vs ] ) * BAR_TEXTURE ) )
		parts["bar" if bp == 0 else part["name"]] = tris
	return parts


def islands( tris ):
	"""Groups of triangles joined by shared corners."""
	parent = list( range( len( tris ) ) )

	def find( a ):
		while parent[a] != a:
			parent[a] = parent[parent[a]]
			a = parent[a]
		return a

	seen = {}
	for i, ( _, points, _ ) in enumerate( tris ):
		for p in points:
			key = tuple( np.round( p, 3 ) )
			if key in seen:
				parent[find( i )] = find( seen[key] )
			else:
				seen[key] = i
	groups = {}
	for i in range( len( tris ) ):
		groups.setdefault( find( i ), [] ).append( i )
	return [ [ tris[i] for i in g ] for g in groups.values() ]


def corners_of( tris ):
	"""The distinct corner positions of some triangles."""
	return np.array( sorted( { tuple( np.round( p, 3 ) ) for _, points, _ in tris for p in points } ) )


# --------------------------------------------------------------------------
# Troughs
# --------------------------------------------------------------------------

def by_height( points ):
	"""Points grouped by height, lowest group first. Heights within 0.02 are one height."""
	groups = []
	for p in sorted( points, key = lambda p: p[2] ):
		if groups and p[2] - groups[-1][-1][2] < 0.02:
			groups[-1].append( p )
		else:
			groups.append( [ p ] )
	return groups


def rails( tris, where ):
	"""A swept surface's corners as rails: for each height, its corners in order along
	the sweep. Two corners for a straight stretch, three where it turns once."""
	out = []
	for row in by_height( corners_of( tris ) ):
		if len( row ) == 3:
			# The corner at the turn is the one that is not an end of the longest span.
			spans = { ( a, b ): np.linalg.norm( row[a] - row[b] ) for a in range( 3 ) for b in range( a + 1, 3 ) }
			a, b = max( spans, key = spans.get )
			row = [ row[a], row[3 - a - b], row[b] ]
		elif len( row ) != 2:
			sys.exit( "%s: %d corners at one height of a trough, not 2 or 3" % ( where, len( row ) ) )
		out.append( row )
	if len( { len( row ) for row in out } ) != 1:
		sys.exit( "%s: a trough's edges do not all turn alike" % where )
	return out


def toward( row, start ):
	"""A rail with the end nearer to start first."""
	return row if np.linalg.norm( row[0] - start ) <= np.linalg.norm( row[-1] - start ) else row[::-1]


def find_modules( bar, where ):
	"""The bar's linear modules. Each is a dict: center (on the trough's back), facing
	(unit vector out of the trough) and mesh(), which builds its triangles."""
	strip = []
	for material, points, uv in bar:
		inside = ( np.all( uv[:, 0] > REFLECTOR_STRIP[0] ) and np.all( uv[:, 0] < REFLECTOR_STRIP[2] )
			and np.all( uv[:, 1] > REFLECTOR_STRIP[1] ) and np.all( uv[:, 1] < REFLECTOR_STRIP[3] ) )
		normal = np.cross( points[1] - points[0], points[2] - points[0] )
		# Not the level lips at a trough's mouth: they are edge on from in front.
		if inside and abs( normal[2] ) < 0.99 * np.linalg.norm( normal ):
			strip.append( ( material, points, uv ) )

	# A trough's back and slopes hang together as six edges; its ridge is a piece of its own
	# with five.
	troughs, ridges = [], []
	for group in islands( strip ):
		heights = len( by_height( corners_of( group ) ) )
		if heights == 6:
			troughs.append( group )
		elif heights == 5:
			ridges.append( group )
		else:
			sys.exit( "%s: a piece of reflector at %s has %d edges, not a trough's 6 or a ridge's 5"
				% ( where, np.round( corners_of( group ).mean( 0 ), 2 ), heights ) )
	if len( troughs ) != len( ridges ):
		sys.exit( "%s: %d troughs but %d LED ridges" % ( where, len( troughs ), len( ridges ) ) )

	modules = []
	for trough in troughs:
		at = corners_of( trough )
		own = [ r for r in ridges if np.all( at.min( 0 ) - 0.1 <= corners_of( r ).mean( 0 ) )
			and np.all( corners_of( r ).mean( 0 ) <= at.max( 0 ) + 0.1 ) ]
		if len( own ) != 1:
			sys.exit( "%s: the trough at %s has %d ridges in it, not one" % ( where, np.round( at.mean( 0 ), 2 ), len( own ) ) )

		outer = rails( trough, where )
		# Start every rail from the same end: the one nearer the middle of the bar.
		first = outer[2] if abs( outer[2][0][1] ) <= abs( outer[2][-1][1] ) else outer[2][::-1]
		outer = [ toward( row, first[0] ) for row in outer ]
		inner = [ toward( row, first[0] ) for row in rails( own[0], where ) ]
		if len( inner[0] ) != len( outer[0] ):
			sys.exit( "%s: the ridge of the trough at %s does not turn with it" % ( where, np.round( at.mean( 0 ), 2 ) ) )
		ordered = outer[:3] + inner + outer[3:]

		stretches = len( first ) - 1
		for s in range( stretches ):
			modules += stretch_modules( ordered, s, s == 0, s == stretches - 1, where )
	return modules


def stretch_modules( ordered, s, open_start, open_end, where ):
	"""The modules of one straight stretch of a trough. ordered: its eleven rails bottom to
	top; the stretch runs from corner s to corner s + 1 of each."""
	origin = np.array( [ *ordered[2][s][:2], 0.0 ] )
	along = ordered[2][s + 1] - ordered[2][s]
	along = np.array( [ along[0], along[1], 0.0 ] ) / np.linalg.norm( along[:2] )
	out = np.cross( along, UP )
	if ( ordered[0][s] - origin ) @ out < 0:
		out = -out
	here = "%s: the trough stretch at %s" % ( where, np.round( ( ordered[2][s] + ordered[2][s + 1] ) / 2, 2 ) )

	# Each rail as where it starts and ends: ( along the stretch, depth in front of the
	# back ), and its height. On the bar's faces a trough keeps its section from end to end.
	# Round a corner it does not: the angled stretch is cut square to the face where it
	# leaves it, which shears its section there, so a rail's depth changes along it.
	spans, heights = [], []
	for index, row in enumerate( ordered ):
		a, b = row[s] - origin, row[s + 1] - origin
		if abs( a[2] - b[2] ) > 0.01:
			sys.exit( "%s has an edge that is not level" % here )
		on_ridge = 3 <= index <= 7
		ends = []
		for p in ( a, b ):
			depth = p @ out
			if abs( depth - TROUGH_DEPTHS[index] ) > ( 0.03 if TROUGH_DEPTHS[index] < 0.15 else 0.15 ):
				sys.exit( "%s: corner %d of its section is %.3f deep, not about %.2f" % ( here, index, depth, TROUGH_DEPTHS[index] ) )
			ends.append( ( p @ along, max( depth, 0.0 ) if on_ridge else depth ) )
		spans.append( ends )
		heights.append( a[2] )
	spans, heights = np.array( spans ), np.array( heights )
	bottom, top = heights[0], heights[-1]
	if abs( top - bottom - TROUGH_HEIGHT ) > 0.03:
		sys.exit( "%s is %.3f high, not %.2f" % ( here, top - bottom, TROUGH_HEIGHT ) )

	# An end is a plane, square to the stretch or not: where a rail ends goes with its
	# depth there. The ridge is left out; it stops a hair short of the trough's ends.
	def plane( end ):
		at, depths = spans[[ 0, 1, 2, 8, 9, 10 ], end].T
		if np.ptp( depths ) < 1e-6:
			sys.exit( "%s has no depth" % here )
		slope, base = np.polyfit( depths, at, 1 )
		if np.abs( base + slope * depths - at ).max() > 0.02:
			sys.exit( "%s has an end that is not flat" % here )
		return lambda depth: base + slope * depth

	start, end = plane( 0 ), plane( 1 )
	length = end( 0 ) - start( 0 )
	count = max( 1, round( length / MODULE_LENGTH ) )
	if not 2.9 < length / count < 3.4:
		sys.exit( "%s is %.2f long, which is not a whole number of modules" % ( here, length ) )

	lifts = [ SLOPE_LIFT ] * 2 + [ BACK_LIFT ] * 6 + [ SLOPE_LIFT ] * 2

	def section( at ):
		"""The lit section where the stretch is cut: at one of its ends, or square across it
		at a distance along it. As ( along, depth, height ) per corner."""
		if at == "start" or at == "end":
			lit = offset_profile( np.column_stack( [ spans[:, 0 if at == "start" else 1, 1], heights ] ), lifts )
			inset = END_INSET if ( open_start if at == "start" else open_end ) else 0
			where_ = [ start( d ) + inset if at == "start" else end( d ) - inset for d in lit[:, 0] ]
		else:
			share = ( at - spans[:, 0, 0] ) / ( spans[:, 1, 0] - spans[:, 0, 0] )
			lit = offset_profile( np.column_stack( [ spans[:, 0, 1] + share * ( spans[:, 1, 1] - spans[:, 0, 1] ), heights ] ), lifts )
			where_ = [ at ] * len( lit )
		return np.column_stack( [ where_, lit ] )

	cuts = [ section( "start" ) ] + [ section( start( 0 ) + length * m / count ) for m in range( 1, count ) ] + [ section( "end" ) ]
	# The texture reads left to right for someone looking into the trough.
	flip = ( np.cross( -out, UP ) @ along ) < 0

	modules = []
	for low, high in zip( cuts[:-1], cuts[1:] ):
		modules.append( dict(
			center = origin + along * ( low[2, 0] + high[2, 0] ) / 2 + UP * ( bottom + top ) / 2,
			facing = out, length = high[2, 0] - low[2, 0],
			mesh = lambda low = low, high = high: trough_mesh( origin, along, out, low, high, bottom, top, flip ) ) )
	return modules


def offset_profile( profile, lifts ):
	"""A section ( depth, height ) moved into the trough: each side by its lift, the
	corners where the moved sides meet."""
	points = np.array( profile )
	lines = []
	for ( a, b ), lift in zip( zip( points[:-1], points[1:] ), lifts ):
		t = ( b - a ) / np.linalg.norm( b - a )
		inward = np.array( [ t[1], -t[0] ] )  # going up the section, the trough's inside is toward its mouth
		lines.append( ( a + inward * lift, t ) )
	out = [ lines[0][0] ]
	for ( p, t ), ( q, u ) in zip( lines[:-1], lines[1:] ):
		cross = t[0] * u[1] - t[1] * u[0]
		if abs( cross ) < 1e-6:
			out.append( q )
		else:
			k = ( ( q[0] - p[0] ) * u[1] - ( q[1] - p[1] ) * u[0] ) / cross
			out.append( p + t * k )
	last, t = lines[-1]
	out.append( last + t * np.linalg.norm( points[-1] - points[-2] ) )
	out = np.array( out )
	if np.any( np.diff( out[:, 1] ) <= 0 ):
		sys.exit( "the lit section folds over itself; the lifts are too large for it" )
	return out


def trough_mesh( origin, along, out, low, high, bottom, top, flip ):
	"""One module's stretch of the lit section, between two cuts (see section() above), as
	triangles of ( position, normal, uv )."""
	span = ( low[2, 0], high[2, 0] )  # along the back

	def corner( point ):
		at, depth, z = point
		u = np.clip( ( at - span[0] ) / ( span[1] - span[0] ), 0, 1 )
		u = 1 - u if flip else u
		column = MODULE_COLUMNS[0] + u * ( MODULE_COLUMNS[1] - MODULE_COLUMNS[0] )
		row = MODULE_ROWS[1] + ( z - bottom ) / ( top - bottom ) * ( MODULE_ROWS[0] - MODULE_ROWS[1] )
		return ( origin + along * at + out * depth + UP * z, out, ( column / MODULE_TEXTURE[0], 1 - row / MODULE_TEXTURE[1] ) )

	tris = []
	for k in range( len( low ) - 1 ):
		quad = [ corner( low[k] ), corner( high[k] ), corner( high[k + 1] ), corner( low[k + 1] ) ]
		tris += [ [ quad[0], quad[1], quad[2] ], [ quad[0], quad[2], quad[3] ] ]
	return tris


# --------------------------------------------------------------------------
# TIR3s
# --------------------------------------------------------------------------

def find_tir3s( part, where ):
	"""The TIR3s of a takedown or alley bodypart, as dicts like find_modules'."""
	lights = []
	for housing in islands( part ):
		if len( housing ) < 400:
			continue
		box = corners_of( housing )
		size = np.ptp( box, axis = 0 )
		axis = int( np.argmin( size[:2] ) )
		if size[axis] > 0.8 or not 3.0 < size[1 - axis] < 3.4:
			sys.exit( "%s: a housing at %s measures %s, not a TIR3's" % ( where, np.round( box.mean( 0 ), 2 ), np.round( size, 2 ) ) )
		out = np.zeros( 3 )
		out[axis] = np.sign( box[:, axis].mean() )
		right = np.cross( -out, UP )  # for someone looking at its face
		face = ( box @ out ).max()

		# Everything in the bodypart that is in this housing, its posts and cones included.
		inside = np.array( [ p for p in corners_of( part ) if np.all( p >= box.min( 0 ) - 0.05 ) and np.all( p <= box.max( 0 ) + 0.05 ) ] )
		back = face - inside @ out
		across, height = inside @ right, inside[:, 2]

		# The post caps: a ring and its center, a little behind the face, one per cone.
		caps = np.argsort( across )[ ( back[np.argsort( across )] > 0.11 ) & ( back[np.argsort( across )] < 0.18 ) ]
		cones = np.split( caps, np.where( np.diff( across[caps] ) > 0.3 )[0] + 1 )
		if len( cones ) != 3 or any( len( c ) < 12 for c in cones ):
			sys.exit( "%s: the TIR3 at %s does not have three posts" % ( where, np.round( box.mean( 0 ), 2 ) ) )

		dishes = []
		for cone in cones:
			cx = ( across[cone].min() + across[cone].max() ) / 2
			cz = ( height[cone].min() + height[cone].max() ) / 2
			radius = np.hypot( across - cx, height - cz )

			def ring( near, far, inner, outer, name ):
				chosen = ( back >= near ) & ( back <= far ) & ( radius >= inner ) & ( radius <= outer )
				if chosen.sum() < 8:
					sys.exit( "%s: a cone of the TIR3 at %s has no %s" % ( where, np.round( box.mean( 0 ), 2 ), name ) )
				return radius[chosen], back[chosen]

			middle_r, middle_back = ring( 0.18, 0.27, 0.33, 0.43, "ring halfway up it" )
			opening_r, _ = ring( -0.001, 0.10, 0.47, 0.60, "opening" )
			# Whatever stands in the middle: the post, or on an alley the cap over it, which reaches the face.
			post = radius < 0.26
			post_back = back[post].min()
			post_r = radius[post & ( back < post_back + 0.01 )].max()
			if not 0.14 < post_r < 0.24:
				sys.exit( "%s: a post of the TIR3 at %s is %.2f across" % ( where, np.round( box.mean( 0 ), 2 ), post_r * 2 ) )

			# The opening has twelve sides; stay inside the circle that fits in it.
			edge = opening_r.min() * np.cos( np.pi / 12 ) - TIR_EDGE_INSET
			dishes.append( ( cx, cz, [ ( 0.0, post_back - TIR_LIFT ), ( post_r + 0.02, post_back - TIR_LIFT ),
				( middle_r.mean(), middle_back.mean() - TIR_LIFT ), ( edge, TIR_EDGE_DEPTH ) ] ) )

		center = out * face + right * np.mean( [ d[0] for d in dishes ] ) + UP * np.mean( [ d[1] for d in dishes ] )
		lights.append( dict( center = center, facing = out, length = size[1 - axis],
			mesh = lambda out = out, right = right, face = face, dishes = dishes: tir3_mesh( out, right, face, dishes ) ) )
	return lights


def tir3_mesh( out, right, face, dishes ):
	"""A TIR3's three dishes. Each is rings of ( radius, depth behind the face ) about its
	cone's axis, from the middle out, mapped flat onto its disc of the texture."""
	tris = []
	angles = np.linspace( 0, 2 * np.pi, TIR_SEGMENTS + 1 )
	for ( cx, cz, rings ), disc in zip( dishes, TIR_DISCS ):
		scale = TIR_DISC_RADIUS / rings[-1][0]

		def corner( radius, back, angle ):
			x, z = radius * np.cos( angle ), radius * np.sin( angle )
			return ( out * ( face - back ) + right * ( cx + x ) + UP * ( cz + z ), out,
				( ( disc[0] + x * scale ) / TIR_TEXTURE[0], 1 - ( disc[1] - z * scale ) / TIR_TEXTURE[1] ) )

		for ( r0, b0 ), ( r1, b1 ) in zip( rings[:-1], rings[1:] ):
			for a0, a1 in zip( angles[:-1], angles[1:] ):
				if r0 > 0:
					tris.append( [ corner( r0, b0, a0 ), corner( r1, b1, a0 ), corner( r1, b1, a1 ) ] )
					tris.append( [ corner( r0, b0, a0 ), corner( r1, b1, a1 ), corner( r0, b0, a1 ) ] )
				else:
					tris.append( [ corner( 0, b0, 0 ), corner( r1, b1, a0 ), corner( r1, b1, a1 ) ] )
	return tris


# --------------------------------------------------------------------------
# Ray casting against the bar
# --------------------------------------------------------------------------

def cast( tris, origins, direction ):
	"""Distance along each ray to the first triangle hit (inf for none)."""
	t = np.array( [ points for _, points, _ in tris ] )
	v0, e1, e2 = t[:, 0], t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
	o = np.asarray( origins )[:, None, :]
	d = np.broadcast_to( direction, np.shape( origins ) )[:, None, :]
	h = np.cross( d, e2[None] )
	a = np.einsum( "rtk,tk->rt", h, e1 )
	ok = np.abs( a ) > 1e-12
	f = np.where( ok, 1 / np.where( ok, a, 1 ), 0 )
	s = o - v0[None]
	u = f * np.einsum( "rtk,rtk->rt", s, h )
	q = np.cross( s, e1[None] )
	v = f * np.einsum( "rtk,rtk->rt", q, d )
	dist = f * np.einsum( "tk,rtk->rt", e2, q )
	hit = ok & ( u >= 0 ) & ( v >= 0 ) & ( u + v <= 1 ) & ( dist > 1e-6 )
	return np.where( hit, dist, np.inf ).min( axis = 1 )


# --------------------------------------------------------------------------
# Writing
# --------------------------------------------------------------------------

def write_smd( path, meshes ):
	"""meshes: { kind: [ ( position, normal, uv ) x3 ] }, in the bar's model space: see the
	notes at the top. All weighted to the one bone."""
	out = [ "version 1", "nodes", '  0 "lights" -1', "end", "skeleton", "time 0",
		"  0 0.000000 0.000000 0.000000 0.000000 0.000000 0.000000", "end", "triangles" ]
	for kind, tris in meshes.items():
		for corners in tris:
			out.append( "light_" + kind )
			for p, n, uv in corners:
				out.append( "  0 %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f 1 0 1.000000" % ( *p, *n, *uv ) )
	out.append( "end" )
	with open( path, "w", newline = "\r\n" ) as f:
		f.write( "\n".join( out ) + "\n" )


def write_idle( path ):
	with open( path, "w", newline = "\r\n" ) as f:
		f.write( "version 1\nnodes\n  0 \"lights\" -1\nend\nskeleton\ntime 0\n"
			"  0 0.000000 0.000000 0.000000 0.000000 0.000000 0.000000\nend\n" )


def write_qc( path, size, bodyparts ):
	lines = [
		'// Whelen Legacy (%s") light meshes: the meshes the photon_whe_legacy_%s component' % ( size, size ),
		'// draws its lights with. Never shown as a model.',
		'//',
		'// Generated by ../whelen_legacy/derive_lights.py from the bar\'s compiled model; run',
		'// it again rather than editing this, then build with ../build_models.bat. The',
		'// meshes are in the bar\'s model space (+X forward), turned 90 degrees from the',
		'// space its vertices are stored in.',
		'//',
		'// Each bodypart holds at most one light of each kind, each kind with its own',
		'// material. A light is found by its material and its place among the lights of',
		'// its kind (MeshSubIndex), which is its bodypart\'s number:',
		'//',
	]
	for number, held in enumerate( bodyparts, 1 ):
		lines.append( "//   lights_%02d  %s" % ( number, ", ".join( "light_%s %d" % ( kind, element ) for kind, element in held ) ) )
	lines += [ "//   (light_<kind> <element id>)", "", '$modelname "schmal/whelen_legacy_%s_lights.mdl"' % size, "" ]
	for number in range( 1, len( bodyparts ) + 1 ):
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
	parts = read_bar( size )
	everything = [ t for tris in parts.values() for t in tris ]
	found = {
		"linear": find_modules( parts["bar"], where ),
		"tir3": [ light for name in ( "takedown", "alley" ) if name in parts for light in find_tir3s( parts[name], where ) ],
	}
	elements = BARS[size]
	for shape, kinds in ( ( "linear", ( "front", "rear" ) ), ( "tir3", ( "tir3", ) ) ):
		wanted = sum( 1 for e in elements if e[1] in kinds )
		if len( found[shape] ) != wanted:
			sys.exit( "%s: found %d %s lights for %d elements" % ( where, len( found[shape] ), shape, wanted ) )

	out = os.path.join( SOURCES, "whelen_legacy_%s_lights" % size )
	os.makedirs( out, exist_ok = True )

	print( '%s\nelement  kind   light at (model space)  facing  length  room in front' % where )
	meshes = { kind: [] for kind in KINDS }
	taken = set()
	for element, kind, x, y, facing in elements:
		shape = "tir3" if kind == "tir3" else "linear"
		lights = found[shape]
		at = np.array( [ x, y ] )
		nearest = min( range( len( lights ) ), key = lambda i: np.linalg.norm( lights[i]["center"][:2] - at ) )
		light = lights[nearest]
		if ( shape, nearest ) in taken or np.linalg.norm( light["center"][:2] - at ) > 1.5:
			sys.exit( "%s: no light of its own near element %d" % ( where, element ) )
		taken.add( ( shape, nearest ) )
		faces = np.degrees( np.arctan2( light["facing"][1], light["facing"][0] ) )
		if abs( ( faces - facing + 180 ) % 360 - 180 ) > 6:
			sys.exit( "%s: the light nearest element %d faces %.1f, not %.1f" % ( where, element, faces, facing ) )

		mesh = light["mesh"]()
		# Nothing of the bar may be close in front of the mesh, where it could cut through.
		points = np.array( [ p for corners in mesh for p, _, _ in corners ] )
		room = cast( everything, points, light["facing"] ).min()
		if room < FRONT_MARGIN:
			sys.exit( "%s: element %d's mesh has only %.3f in front of it" % ( where, element, room ) )

		meshes[kind].append( ( element, mesh ) )
		print( "%7d  %-5s  ( %6.2f, %6.2f, %5.2f )  %6.1f  %5.2f  %5.2f" % ( element, kind, *light["center"], faces, light["length"], room ) )

	bodyparts = []
	for number in range( max( len( m ) for m in meshes.values() ) ):
		held = { kind: meshes[kind][number] for kind in KINDS if number < len( meshes[kind] ) }
		write_smd( os.path.join( out, "lights_%02d.smd" % ( number + 1 ) ), { kind: mesh for kind, ( _, mesh ) in held.items() } )
		bodyparts.append( [ ( kind, element ) for kind, ( element, _ ) in held.items() ] )
	if len( bodyparts ) > 32:
		sys.exit( "%s: %d bodyparts, and Source allows 32" % ( where, len( bodyparts ) ) )

	write_idle( os.path.join( out, "idle.smd" ) )
	write_qc( os.path.join( out, "whelen_legacy_%s_lights.qc" % size ), size, bodyparts )
	print( "wrote whelen_legacy_%s_lights.qc, idle.smd and lights_01..%02d.smd\n" % ( size, len( bodyparts ) ) )


if __name__ == "__main__":
	for bar in sys.argv[1:] or BARS:
		derive( bar )
