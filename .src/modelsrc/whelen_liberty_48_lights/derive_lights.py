"""
Builds the source of models/schmal/whelen_liberty_48_lights.mdl, the light meshes of
the Whelen Liberty (48"), from the bar's own model source in ../whelen_liberty_48/.

The photon_whe_liberty_48 component draws each of the bar's lights as a mesh light
(PhotonElementMesh). Each light's mesh is the light's reflector, taken out of the bar's
geometry and then:

  * moved forward, along the way the light faces, by LIFT. That keeps it clear of the
    reflector it covers (a smaller gap z-fights at a distance) while staying behind the
    lens;
  * shrunk in its own plane only as far as it has to be to stay inside the opening in
    front of it (a module's bezel, or the hole an LED sits in), so it neither cuts
    through the bar nor shows over it;
  * given UVs that lay the 2D light's texture over it, as a planar projection along the
    facing. A module maps its rim onto the pill in whe_lib_detail.png (a corner module,
    whe_lib_corner_detail.png), and each LED cup maps onto one disc of
    whe_lib_tkdn_shape.png.

The meshes stay where their lights are on the bar, so their elements need no position
or angle, and they scale with the bar like the rest of the model. Photon reads them with
util.GetModelMeshes, which gives vertices as stored, before the 90 degree turn about Z
that studiomdl gives a model's root bone. So they are written already turned, into the
space the bar's lights are placed in (+X forward), and this model on its own would show
turned 90 degrees from the bar.

Source allows 32 bodyparts, fewer than there are lights, and meshes of the same material
in one bodypart merge into one. So each light type has its own material, and each
bodypart carries at most one light of each type. An element picks its mesh by the
material (MeshName) and MeshSubIndex: the light's place among the lights of its type, in
the order of LIGHTS below. Keep that order when adding lights, or the component's
MeshSubIndex values have to change with it.

It writes the model's QC, its idle.smd and one lights_NN.smd per bodypart into this
folder. Usage (from this folder; needs numpy):

	python derive_lights.py
	..\\build_models.bat whelen_liberty_48_lights
"""

import os
import sys

import numpy as np

HERE = os.path.dirname( os.path.abspath( __file__ ) )
BAR = os.path.join( HERE, "..", "whelen_liberty_48" )

# How far each light mesh sits in front of its reflector, in model units (the bar is
# usually scaled about 0.8 on a vehicle). The modules' rims sit 0.165 behind the lens.
LIFT = 0.12
# The least room a mesh vertex must leave in front of it (to the lens, or anything else).
FRONT_MARGIN = 0.02

# The bar's geometry that is always or often present around the lights. Both frame
# variants are included, so a mesh is clear of whichever one a vehicle uses.
SCENE = [ "whelen_liberty_48", "frame_halves_f", "frame_thirds_f", "frame_halves_r", "frame_thirds_r" ]
# Scene parts a light's source is not used with, left out of what is around its lights.
# The center sections go with the three-section frame on their face. The two-section
# frame's joint sits at the bar's center, in front of the middle of their module, and
# would have the part of the reflector behind it left out as hidden.
NOT_WITH = {
	"center_f3": [ "frame_halves_f" ],
	"center_r3": [ "frame_halves_r" ],
}

# The material of each light type, and the texture area its rim is mapped onto:
# ( texture width, height, rim left, right, top, bottom in pixels ). The pills are the
# shape textures' bounds; the LED disc is the bottom disc of whe_lib_tkdn_shape.png.
TYPES = {
	"main": ( "light_main", ( 512, 256, 70, 441, 72, 186 ) ),
	"corner": ( "light_corner", ( 512, 256, 6, 505, 72, 186 ) ),
	"takedown": ( "light_takedown", ( 128, 128, 34, 94, 64, 124 ) ),
	"double": ( "light_takedown_double", ( 128, 128, 34, 94, 64, 124 ) ),
	"full": ( "light_takedown_full", ( 128, 128, 34, 94, 64, 124 ) ),
}

# The lights, per type in MeshSubIndex order: ( element id in photon_whe_liberty_48,
# type, source SMD, where the light is in SMD space as ( x, y ) ). SMD space is model
# space turned -90 degrees: SMD ( x, y ) is model ( -y, x ), so the front faces -y.
LIGHTS = [
	( 1, "main", "linear_f3", ( 4.02, -8.6 ) ),
	( 2, "main", "linear_f3", ( -4.1, -8.6 ) ),
	( 3, "main", "linear_f2", ( 12.08, -8.6 ) ),
	( 4, "main", "linear_f2", ( -12.15, -8.6 ) ),
	( 5, "main", "linear_f1", ( 20.04, -8.6 ) ),
	( 6, "main", "linear_f1", ( -20.1, -8.6 ) ),
	( 11, "main", "linear_r1", ( 20.1, 8.6 ) ),
	( 12, "main", "linear_r1", ( -20.04, 8.6 ) ),
	( 13, "main", "linear_r2", ( 12.15, 8.6 ) ),
	( 14, "main", "linear_r2", ( -12.08, 8.6 ) ),
	( 15, "main", "linear_r3", ( 4.1, 8.6 ) ),
	( 16, "main", "linear_r3", ( -4.02, 8.6 ) ),
	( 44, "main", "center_f3", ( -0.04, -8.6 ) ),
	( 47, "main", "center_r3", ( 0.04, 8.6 ) ),

	( 7, "corner", "whelen_liberty_48", ( 30, -4.9 ) ),
	( 8, "corner", "whelen_liberty_48", ( -30, -4.9 ) ),
	( 9, "corner", "whelen_liberty_48", ( 30, 4.9 ) ),
	( 10, "corner", "whelen_liberty_48", ( -30, 4.9 ) ),

	( 17, "takedown", "whelen_liberty_48", ( 34.2, 0 ) ),
	( 18, "takedown", "whelen_liberty_48", ( -34.2, 0 ) ),
	( 19, "takedown", "takedown3_f3", ( 4.05, -8.6 ) ),
	( 20, "takedown", "takedown3_f3", ( -4.05, -8.6 ) ),
	( 25, "takedown", "takedown3_f2", ( 12.1, -8.6 ) ),
	( 26, "takedown", "takedown3_f2", ( -12.1, -8.6 ) ),
	( 31, "takedown", "takedown3_f1", ( 20.07, -8.6 ) ),
	( 32, "takedown", "takedown3_f1", ( -20.07, -8.6 ) ),
	( 45, "takedown", "center_f3", ( 5.98, -8.6 ) ),
	( 46, "takedown", "center_f3", ( -5.98, -8.6 ) ),
	( 48, "takedown", "center_r3", ( 5.98, 8.6 ) ),
	( 49, "takedown", "center_r3", ( -5.98, 8.6 ) ),

	( 21, "double", "takedown32_f3", ( 4.05, -8.6 ) ),
	( 22, "double", "takedown32_f3", ( -4.05, -8.6 ) ),
	( 27, "double", "takedown32_f2", ( 12.1, -8.6 ) ),
	( 28, "double", "takedown32_f2", ( -12.1, -8.6 ) ),
	( 33, "double", "takedown32_f1", ( 20.07, -8.6 ) ),
	( 34, "double", "takedown32_f1", ( -20.07, -8.6 ) ),

	( 23, "full", "takedown62_f3", ( 4.05, -8.6 ) ),
	( 24, "full", "takedown62_f3", ( -4.05, -8.6 ) ),
	( 29, "full", "takedown62_f2", ( 12.1, -8.6 ) ),
	( 30, "full", "takedown62_f2", ( -12.1, -8.6 ) ),
	( 35, "full", "takedown62_f1", ( 20.07, -8.6 ) ),
	( 36, "full", "takedown62_f1", ( -20.07, -8.6 ) ),
]

# How far from a light's position its LEDs may be (SMD units, in x/y).
LED_REACH = { "takedown": 1.3, "double": 3.0, "full": 3.8 }


# --------------------------------------------------------------------------
# SMD
# --------------------------------------------------------------------------

def read_smd( name ):
	"""Triangles of ../whelen_liberty_48/<name>.smd as ( material, [ ( pos, normal, uv ) x3 ] )."""
	tris = []
	lines = open( os.path.join( BAR, name + ".smd" ) ).read().splitlines()
	i = lines.index( "triangles" ) + 1
	while lines[i].strip() != "end":
		vs = []
		for k in range( 1, 4 ):
			p = lines[i + k].split()
			vs.append( ( np.array( p[1:4], float ), np.array( p[4:7], float ), np.array( p[7:9], float ) ) )
		tris.append( ( lines[i].strip(), vs ) )
		i += 4
	return tris


def to_model( v ):
	# The turn studiomdl gives the bar on compile: SMD ( x, y ) is model ( -y, x ).
	return ( -v[1], v[0], v[2] )


def write_smd( path, tris ):
	"""tris: ( material, [ ( pos, normal, uv ) x3 ] ) in the bar's SMD space, all weighted
	to the one bone. Written in the bar's model space: see the notes at the top."""
	out = [ "version 1", "nodes", '  0 "liberty" -1', "end", "skeleton", "time 0",
		"  0 0.000000 0.000000 0.000000 0.000000 0.000000 0.000000", "end", "triangles" ]
	for mat, vs in tris:
		out.append( mat )
		for p, n, uv in vs:
			out.append( "  0 %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f 1 0 1.000000" % ( *to_model( p ), *to_model( n ), *uv ) )
	out.append( "end" )
	with open( path, "w", newline = "\r\n" ) as f:
		f.write( "\n".join( out ) + "\n" )


def write_idle( path ):
	with open( path, "w", newline = "\r\n" ) as f:
		f.write( "version 1\nnodes\n  0 \"liberty\" -1\nend\nskeleton\ntime 0\n"
			"  0 0.000000 0.000000 0.000000 0.000000 0.000000 0.000000\nend\n" )


def write_qc( path, report ):
	"""report: ( element, type, index, ... ) for every light."""
	lines = [
		'// Whelen Liberty (48") light meshes: the meshes the photon_whe_liberty_48 component',
		'// draws its lights with. Never shown as a model.',
		'//',
		'// Generated by derive_lights.py from ../whelen_liberty_48/; run it again rather',
		'// than editing this, then build with ../build_models.bat. The meshes are in the',
		'// bar\'s model space (+X forward), turned 90 degrees from its SMDs.',
		'//',
		'// Each bodypart holds at most one light of each type, each type with its own',
		'// material. A light is found by its material and its place among the lights of',
		'// its type (MeshSubIndex), which is its bodypart\'s number:',
		'//',
	]
	for index in sorted( { r[2] for r in report } ):
		here = sorted( ( r for r in report if r[2] == index ), key = lambda r: list( TYPES ).index( r[1] ) )
		lines.append( "//   lights_%02d  %s" % ( index, ", ".join( "%s %d" % ( TYPES[r[1]][0], r[0] ) for r in here ) ) )
	lines += [ "//   (light_<type> <element id>)", "", '$modelname "schmal/whelen_liberty_48_lights.mdl"', "" ]
	for index in sorted( { r[2] for r in report } ):
		lines += [ '$bodygroup "lights_%02d"' % index, "{", '\tstudio "lights_%02d.smd"' % index, "}", "" ]
	lines += [
		'$surfaceprop "default"',
		'$cdmaterials "schmal/photon/whelen_liberty/"',
		"",
		'$sequence "idle" "idle.smd" activity ACT_IDLE -1 fps 30 loop',
	]
	with open( path, "w", newline = "\n" ) as f:
		f.write( "\n".join( lines ) + "\n" )


# --------------------------------------------------------------------------
# Finding the lights
# --------------------------------------------------------------------------

def islands( tris ):
	"""Groups of triangles joined by shared vertices (same material, position and UV)."""
	parent = list( range( len( tris ) ) )

	def find( a ):
		while parent[a] != a:
			parent[a] = parent[parent[a]]
			a = parent[a]
		return a

	seen = {}
	for i, ( mat, vs ) in enumerate( tris ):
		for p, n, uv in vs:
			key = ( mat, *np.round( p, 3 ), *np.round( uv, 4 ) )
			if key in seen:
				parent[find( i )] = find( seen[key] )
			else:
				seen[key] = i
	groups = {}
	for i in range( len( tris ) ):
		groups.setdefault( find( i ), [] ).append( i )
	return list( groups.values() )


def kind( tris, island ):
	"""'module' for a module reflector (the pill reflector in liberty.vtf), 'led' for a
	takedown LED cup (the LED in the same texture), None otherwise."""
	if tris[island[0]][0] != "liberty":
		return None
	uv = np.array( [ v[2] for i in island for v in tris[i][1] ] )
	cols, rows = uv[:, 0] * 1024, ( 1 - uv[:, 1] ) * 1024
	if cols.min() > 5 and cols.max() < 335 and rows.min() > 205 and rows.max() < 340:
		return "module"
	if cols.min() > 0 and cols.max() < 90 and rows.min() > 395 and rows.max() < 490:
		return "led"
	return None


def frame( tris, island ):
	"""The reflector's frame: the facing (out of the cup), its right and up as seen looking
	at it, the center of its outline (in the plane of its front-most point) and the
	outline's half width and height."""
	area = sum( np.cross( vs[1][0] - vs[0][0], vs[2][0] - vs[0][0] ) for vs in ( tris[i][1] for i in island ) )
	facing = area / np.linalg.norm( area )
	facing[np.abs( facing ) < 1e-3] = 0
	facing /= np.linalg.norm( facing )
	up = np.array( [ 0.0, 0.0, 1.0 ] ) - facing * facing[2]
	up /= np.linalg.norm( up )
	right = np.cross( up, facing )  # the viewer's right, looking along -facing
	pts = np.array( [ v[0] for i in island for v in tris[i][1] ] )
	depth = pts @ facing
	h, w = pts @ right, pts @ up
	center = facing * depth.max() + right * ( h.min() + h.max() ) / 2 + up * ( w.min() + w.max() ) / 2
	return dict( facing = facing, right = right, up = up, center = center,
		half_w = ( h.max() - h.min() ) / 2, half_h = ( w.max() - w.min() ) / 2 )


# --------------------------------------------------------------------------
# Ray casting against the bar
# --------------------------------------------------------------------------

class Scene:
	def __init__( self, tris ):
		"""tris: lists of three ( pos, normal, uv ) vertices."""
		t = np.array( [ [ v[0] for v in vs ] for vs in tris ] ).reshape( -1, 3, 3 )
		self.v0, self.e1, self.e2 = t[:, 0], t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]

	def near( self, lo, hi ):
		"""The part of the scene whose bounds touch the box lo..hi."""
		s = Scene.__new__( Scene )
		mn = np.minimum( self.v0, np.minimum( self.v0 + self.e1, self.v0 + self.e2 ) )
		mx = np.maximum( self.v0, np.maximum( self.v0 + self.e1, self.v0 + self.e2 ) )
		keep = np.all( ( mx >= lo ) & ( mn <= hi ), axis = 1 )
		s.v0, s.e1, s.e2 = self.v0[keep], self.e1[keep], self.e2[keep]
		return s

	def cast( self, origins, d, slack = 0.0 ):
		"""Distance along each ray to the first triangle hit (inf for none). d is one
		direction for every ray, or one per ray. slack widens each triangle a little."""
		o = np.asarray( origins )[:, None, :]
		d = np.broadcast_to( d, np.shape( origins ) )[:, None, :]
		h = np.cross( d, self.e2[None] )
		a = np.einsum( "rtk,tk->rt", h, self.e1 )
		ok = np.abs( a ) > 1e-12
		f = np.where( ok, 1 / np.where( ok, a, 1 ), 0 )
		s = o - self.v0[None]
		u = f * np.einsum( "rtk,rtk->rt", s, h )
		q = np.cross( s, self.e1[None] )
		v = f * np.einsum( "rtk,rtk->rt", q, d )
		t = f * np.einsum( "tk,rtk->rt", self.e2, q )
		hit = ok & ( u >= -slack ) & ( v >= -slack ) & ( u + v <= 1 + slack ) & ( t > 1e-6 )
		return np.where( hit, t, np.inf ).min( axis = 1 )


# --------------------------------------------------------------------------
# Building each light's mesh
# --------------------------------------------------------------------------

def place( tris, island, fr, k ):
	"""The island's triangles shrunk by k in the reflector's plane and moved forward by
	LIFT. Each vertex is ( new position, normal, uv, where it was before the move )."""
	c, f, r, u = fr["center"], fr["facing"], fr["right"], fr["up"]
	out = []
	for i in island:
		vs = []
		for p, n, uv in tris[i][1]:
			o = p - c
			s = c + k * ( o @ r ) * r + k * ( o @ u ) * u + ( o @ f ) * f
			vs.append( ( s + LIFT * f, n, uv, s ) )
		out.append( vs )
	return out


def fits( placed, fr, others ):
	"""True if, placed, the mesh leaves FRONT_MARGIN in front of every vertex, no vertex
	passed through anything as it moved forward (which would leave it showing over a
	bezel or the face around an LED instead of under it), and no edge cuts through
	anything."""
	moves = { tuple( np.round( v[0], 6 ) ): v[3] for vs in placed for v in vs }
	new = np.array( list( moves ) )
	old = np.array( list( moves.values() ) )
	if ( others.cast( new, fr["facing"] ) < FRONT_MARGIN ).any():
		return False
	if ( others.cast( old, fr["facing"] ) < LIFT ).any():
		return False
	edges = { tuple( sorted( ( tuple( np.round( a[0], 6 ) ), tuple( np.round( b[0], 6 ) ) ) ) )
		for vs in placed for a, b in ( ( vs[0], vs[1] ), ( vs[1], vs[2] ), ( vs[2], vs[0] ) ) }
	a = np.array( [ e[0] for e in edges ] )
	b = np.array( [ e[1] for e in edges ] )
	length = np.linalg.norm( b - a, axis = 1 )
	return not ( others.cast( a, ( b - a ) / length[:, None] ) < length - 1e-6 ).any()


def texture( placed, fr, k, area ):
	"""UVs projecting the texture area onto the placed mesh along the facing."""
	w, h, left, right, top, bottom = area
	c, r, u = fr["center"], fr["right"], fr["up"]
	out = []
	for vs in placed:
		nv = []
		for p, n, _, _ in vs:
			x = ( ( p - c ) @ r ) / ( k * fr["half_w"] )  # -1 .. 1, left to right
			y = ( ( p - c ) @ u ) / ( k * fr["half_h"] )  # -1 .. 1, bottom to top
			col = ( left + right ) / 2 + x * ( right - left ) / 2
			row = ( top + bottom ) / 2 - y * ( bottom - top ) / 2
			nv.append( ( p, n, np.array( [ col / w, 1 - row / h ] ) ) )
		out.append( nv )
	return out


def visible( tris, island, facing, opaque ):
	"""The island's triangles that are mostly in view from in front: those whose middle
	nothing opaque hides."""
	centers = np.array( [ np.mean( [ v[0] for v in tris[i][1] ], axis = 0 ) for i in island ] )
	shown = ~np.isfinite( opaque.cast( centers, facing ) )
	return [ i for i, ok in zip( island, shown ) if ok ]


def liftable( tris, island, facing, opaque ):
	"""The island's triangles with no corner that something opaque sits right in front of,
	closer than the lift."""
	corners = np.array( [ v[0] for i in island for v in tris[i][1] ] )
	blocked = ( opaque.cast( corners, facing ) < LIFT + FRONT_MARGIN ).reshape( -1, 3 ).any( axis = 1 )
	return [ i for i, bad in zip( island, blocked ) if not bad ]


def fit( tris, island, others, shrink ):
	"""The largest k (down to shrink) the island fits at, with its frame; None if none."""
	fr = frame( tris, island )
	for k in np.arange( 1000, shrink * 1000 - 1, -5 ) / 1000:
		placed = place( tris, island, fr, k )
		if fits( placed, fr, others ):
			return k, fr, placed
	return None


def build( smd, tris, island, scene, opaque, mat, area ):
	"""The light mesh of one reflector, the k it was shrunk by and the room left in front.

	First the parts mostly hidden behind something are left out. What is left is shrunk
	as little as it takes to clear what it still reaches under: a module's rim can reach
	under its bezel, an LED cup's under the edge of its hole. If shrinking a little does
	not do it, the reflector reaches behind something it cannot be pulled out from under
	(the 12-LED takedown's LED housings stand in holes in its face plate, their outer
	walls running back behind it), and the triangles that would have to pass through it
	are left out too."""
	pts = np.array( [ v[0] for i in island for v in tris[i][1] ] )
	lo, hi = pts.min( 0 ) - 1.5, pts.max( 0 ) + 1.5
	others, opaque = scene.near( lo, hi ), opaque.near( lo, hi )
	facing = frame( tris, island )["facing"]
	island = visible( tris, island, facing, opaque )
	result = fit( tris, island, others, 0.9 ) or fit( tris, liftable( tris, island, facing, opaque ), others, 0.7 )
	if not result:
		sys.exit( "no fit for a light in %s at %s" % ( smd, np.round( frame( tris, island )["center"], 3 ) ) )
	k, fr, placed = result
	mesh = [ ( mat, vs ) for vs in texture( placed, fr, k, area ) ]
	front = others.cast( np.array( [ v[0] for _, vs in mesh for v in vs ] ), fr["facing"] ).min()
	return mesh, k, front


def main():
	cache = {}

	def source( name ):
		if name not in cache:
			tris = read_smd( name )
			groups = islands( tris )
			cache[name] = ( tris, groups, { id( g ): kind( tris, g ) for g in groups } )
		return cache[name]

	parts = {}
	counts = {}
	report = []
	for element, typ, smd, at in LIGHTS:
		mat, area = TYPES[typ]
		tris, groups, kinds = source( smd )
		want = "module" if typ in ( "main", "corner" ) else "led"
		found = []
		for g in groups:
			if kinds[id( g )] != want:
				continue
			c = frame( tris, g )["center"]
			dist = np.hypot( c[0] - at[0], c[1] - at[1] )
			found.append( ( dist, g ) )
		found.sort( key = lambda e: e[0] )
		if want == "module":
			chosen = [ g for dist, g in found[:1] if dist < 1.0 ]
		else:
			chosen = [ g for dist, g in found if dist < LED_REACH[typ] ]
		expected = { "main": 1, "corner": 1, "takedown": 3, "double": 6, "full": 12 }[typ]
		if len( chosen ) != expected:
			sys.exit( "element %d: found %d reflector(s) in %s, expected %d" % ( element, len( chosen ), smd, expected ) )

		# Everything else in the bar around this light: the scene (but for the parts its
		# SMD is not used with) plus the light's own SMD, without the reflectors being
		# turned into this mesh.
		taken = { i for g in chosen for i in g }
		local = [ t for i, t in enumerate( tris ) if i not in taken ]
		without = { smd, *NOT_WITH.get( smd, () ) }
		around = local + [ t for name in SCENE if name not in without for t in source( name )[0] ]
		scene = Scene( [ vs for _, vs in around ] )
		opaque = Scene( [ vs for m, vs in around if m != "lens" ] )

		mesh, ks, fronts = [], [], []
		for g in chosen:
			m, k, front = build( smd, tris, g, scene, opaque, mat, area )
			mesh += m
			ks.append( k )
			fronts.append( front )
		counts[typ] = counts.get( typ, 0 ) + 1
		index = counts[typ]
		parts.setdefault( index, [] ).extend( mesh )
		report.append( ( element, typ, index, smd, min( ks ), min( fronts ) ) )

	for index in sorted( parts ):
		write_smd( os.path.join( HERE, "lights_%02d.smd" % index ), parts[index] )
	write_idle( os.path.join( HERE, "idle.smd" ) )
	write_qc( os.path.join( HERE, "whelen_liberty_48_lights.qc" ), report )

	print( "element  type      index  source             shrink  room in front" )
	for element, typ, index, smd, k, front in sorted( report, key = lambda r: ( list( TYPES ).index( r[1] ), r[2] ) ):
		print( "%7d  %-8s  %5d  %-17s  %6.3f  %6.3f" % ( element, typ, index, smd, k, front ) )
	print( "wrote whelen_liberty_48_lights.qc, idle.smd and lights_01..%02d.smd" % max( parts ) )


if __name__ == "__main__":
	main()
