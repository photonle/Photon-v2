"""
Builds the sources of the Federal Signal Valor and Integrity light meshes:

	models/schmal/fedsig_valor_44_lights.mdl        models/schmal/fedsig_valor_51_lights.mdl
	models/schmal/fedsig_integrity_44_lights.mdl    models/schmal/fedsig_integrity_51_lights.mdl

The photon_fedsig_valor_* and photon_fedsig_integrity_* components draw each of a bar's
modules as a mesh light (PhotonElementMesh). A module's mesh lines the box its light
sits in: the reflector and the ceiling, floor and side walls around it, each a little
inside the bar's own. module.py builds it and says how it is mapped onto the lit
texture, materials/photon/lights/fs_valor_mesh.png (made by render_texture.py).

The bars have no source here, so their modules are read from the compiled models in
models/schmal/. All four bars are modeled the same way, and each module is found by its
shape: a 28 triangle box in the chrome material, with a 6 triangle reflector in it.

The meshes stay where their lights are on the bar, so their elements need no position
or angle, and they scale with the bar. Photon reads them with util.GetModelMeshes, which
gives vertices as stored, before the 90 degree turn about Z that studiomdl gives a
model's root bone. So they are written already turned, into the space the bar's lights
are placed in (+X forward), and a lights model on its own would show turned 90 degrees
from its bar.

Meshes of the same material in one bodypart merge into one, so each light has a bodypart
to itself (Source allows 32). An element finds its mesh by the material (MeshName) and
its MeshSubIndex, which is the element's id: bodypart lights_07 is element 7's.

It writes each model's QC, idle.smd and one lights_NN.smd per light into
../fedsig_<bar>_<size>_lights/. Usage (from this folder; needs numpy):

	python derive_lights.py
	..\\build_models.bat fedsig_valor_44_lights fedsig_valor_51_lights fedsig_integrity_44_lights fedsig_integrity_51_lights
"""

import os
import sys

import numpy as np

sys.dont_write_bytecode = True  # keep __pycache__ out of the source tree

HERE = os.path.dirname( os.path.abspath( __file__ ) )
SOURCES = os.path.normpath( os.path.join( HERE, ".." ) )
MODELS = os.path.normpath( os.path.join( HERE, "..", "..", "..", "models", "schmal" ) )

sys.path.insert( 0, SOURCES )
sys.path.insert( 0, HERE )

import decompile_mdl
import module

# The material the light meshes are given, in the bars' own materials folder.
MATERIALS = "schmal/photon/fedsig_integrity/"
MATERIAL = "light_module"

# The modules of each bar: ( element id in the bar's component, where the element's 2D
# light was as ( x, y ) in the bar's model space ). The 2D lights sat at the lens, in
# front of their modules, so each is matched to the module nearest to it.
BARS = {
	"valor_44": [
		( 1, 10.3, 2.5 ), ( 2, 10.3, -2.5 ), ( 3, 6.91, 7.01 ), ( 4, 6.91, -7.01 ),
		( 5, 3.9, 11 ), ( 6, 3.9, -11 ), ( 7, 0.87, 14.99 ), ( 8, 0.87, -14.99 ),
		( 9, -0.64, 19.5 ), ( 10, -0.64, -19.5 ), ( 11, -2.39, 24.1 ), ( 12, -2.39, -24.1 ),
		( 13, -7.06, 26.7 ), ( 14, -7.06, -26.7 ), ( 15, -11.86, 23.54 ), ( 16, -11.86, -23.54 ),
		( 17, -11.86, 18.28 ), ( 18, -11.86, -18.28 ), ( 19, -11.86, 13.07 ), ( 20, -11.86, -13.07 ),
		( 21, -11.86, 7.83 ), ( 22, -11.86, -7.83 ), ( 23, -11.86, 2.61 ), ( 24, -11.86, -2.61 ),
	],
	"valor_51": [
		( 1, 10.39, 2.37 ), ( 2, 10.39, -2.37 ), ( 3, 6.968, 6.611 ), ( 4, 6.968, -6.611 ),
		( 5, 3.922, 10.386 ), ( 6, 3.922, -10.386 ), ( 7, 0.87, 14.168 ), ( 8, 0.87, -14.168 ),
		( 9, -0.65, 18.45 ), ( 10, -0.65, -18.45 ), ( 11, -0.65, 23.4 ), ( 12, -0.65, -23.4 ),
		( 13, -2.45, 27.75 ), ( 14, -2.45, -27.75 ), ( 15, -7.14, 30.18 ), ( 16, -7.14, -30.18 ),
		( 17, -11.98, 27.22 ), ( 18, -11.98, -27.22 ), ( 19, -11.98, 22.25 ), ( 20, -11.98, -22.25 ),
		( 21, -11.98, 17.3 ), ( 22, -11.98, -17.3 ), ( 23, -11.98, 12.39 ), ( 24, -11.98, -12.39 ),
		( 25, -11.98, 7.41 ), ( 26, -11.98, -7.41 ), ( 27, -11.98, 2.45 ), ( 28, -11.98, -2.45 ),
	],
	"integrity_44": [
		( 1, 5.8, 2.7 ), ( 2, 5.8, -2.7 ), ( 3, 5.8, 8.1 ), ( 4, 5.8, -8.1 ),
		( 5, 5.8, 13.47 ), ( 6, 5.8, -13.47 ), ( 7, 5.8, 18.9 ), ( 8, 5.8, -18.9 ),
		( 9, 3.9, 23.8 ), ( 10, 3.9, -23.8 ), ( 11, -1.01, 26.3 ), ( 12, -1.01, -26.3 ),
		( 13, -6.01, 23.16 ), ( 14, -6.01, -23.16 ), ( 15, -6.01, 18.02 ), ( 16, -6.01, -18.02 ),
		( 17, -6.01, 12.9 ), ( 18, -6.01, -12.9 ), ( 19, -6.01, 7.73 ), ( 20, -6.01, -7.73 ),
		( 21, -6.01, 2.57 ), ( 22, -6.01, -2.57 ),
	],
	"integrity_51": [
		( 1, 5.8, 2.7 ), ( 2, 5.8, -2.7 ), ( 3, 5.8, 8.1 ), ( 4, 5.8, -8.1 ),
		( 5, 5.8, 13.48 ), ( 6, 5.8, -13.48 ), ( 7, 5.8, 18.76 ), ( 8, 5.8, -18.76 ),
		( 9, 5.8, 24.08 ), ( 10, 5.8, -24.08 ), ( 11, 3.94, 28.82 ), ( 12, 3.94, -28.82 ),
		( 13, -0.96, 31.36 ), ( 14, -0.96, -31.36 ), ( 15, -6.05, 28.35 ), ( 16, -6.05, -28.35 ),
		( 17, -6.05, 23.2 ), ( 18, -6.05, -23.2 ), ( 19, -6.05, 18.04 ), ( 20, -6.05, -18.04 ),
		( 21, -6.05, 12.9 ), ( 22, -6.05, -12.9 ), ( 23, -6.05, 7.73 ), ( 24, -6.05, -7.73 ),
		( 25, -6.05, 2.57 ), ( 26, -6.05, -2.57 ),
	],
}

# The least room the light mesh must have in front of it (to the lens).
FRONT_MARGIN = 0.1

UP = np.array( [ 0.0, 0.0, 1.0 ] )


# --------------------------------------------------------------------------
# Reading a bar
# --------------------------------------------------------------------------

def read_bar( name ):
	"""The triangles of a bar's first bodypart (the bar itself, without its feet) as
	( material, [ position x3 ] ), in the space its vertices are stored in. That is the
	space of its SMDs: model space turned -90 degrees about Z."""
	stem = os.path.join( MODELS, "fedsig_%s" % name )
	mdl = decompile_mdl.Mdl( stem + ".mdl" )
	vvd = decompile_mdl.Vvd( stem + ".vvd", mdl.checksum )
	vtx = decompile_mdl.Vtx( stem + ".dx90.vtx", mdl.checksum, mdl )
	model = mdl.bodyparts[0]["models"][0]
	base = model["vertexindex"] // 48
	tris = []
	for index, mesh in enumerate( model["meshes"] ):
		material = mdl.textures[mdl.skins[0][mesh["material"]]]
		for tri in vtx.triangles[0][0][index]:
			tris.append( ( material, [ np.array( vvd.vertices[base + mesh["vertexoffset"] + i]["pos"] ) for i in tri ] ) )
	return tris


def islands( tris ):
	"""Groups of triangles of one material joined by shared corners."""
	parent = list( range( len( tris ) ) )

	def find( a ):
		while parent[a] != a:
			parent[a] = parent[parent[a]]
			a = parent[a]
		return a

	seen = {}
	for i, ( material, points ) in enumerate( tris ):
		for p in points:
			key = ( material, *np.round( p, 3 ) )
			if key in seen:
				parent[find( i )] = find( seen[key] )
			else:
				seen[key] = i
	groups = {}
	for i in range( len( tris ) ):
		groups.setdefault( find( i ), [] ).append( i )
	return list( groups.values() )


def corners_of( tris, island ):
	"""The distinct corner positions of an island's triangles."""
	return np.array( sorted( { tuple( np.round( p, 4 ) ) for i in island for p in tris[i][1] } ) )


def find_modules( tris ):
	"""The bar's modules. Each is its frame (origin, and the x, y and z of module.py's
	module space as vectors in the bar's) and module.liner's arguments in that frame."""
	groups = islands( tris )
	boxes, reflectors = [], []
	for g in groups:
		material = tris[g[0]][0]
		points = corners_of( tris, g )
		if material == "chrome" and len( g ) == 28 and len( points ) == 16:
			boxes.append( points )
		elif material == "mesh" and len( g ) == 6 and len( points ) == 8 and np.ptp( points[:, 2] ) > 1:
			reflectors.append( ( g, points ) )

	modules = []
	for g, points in reflectors:
		inside = [ b for b in boxes if np.all( b.min( 0 ) <= points.mean( 0 ) ) and np.all( points.mean( 0 ) <= b.max( 0 ) ) ]
		if len( inside ) != 1:
			sys.exit( "a reflector at %s is in %d boxes, not one" % ( np.round( points.mean( 0 ), 2 ), len( inside ) ) )
		box = inside[0]

		# The reflector faces out of its box and up.
		area = sum( np.cross( tris[i][1][1] - tris[i][1][0], tris[i][1][2] - tris[i][1][0] ) for i in g )
		area = area if area[2] > 0 else -area
		y = np.array( [ area[0], area[1], 0.0 ] )
		y /= np.linalg.norm( y )
		x = np.cross( UP, y )  # the viewer's right, looking into the box
		origin = np.array( [ *box[:, :2].mean( 0 ), 0.0 ] )

		def local( p ):
			return np.array( [ ( p - origin ) @ x, ( p - origin ) @ y, p[2] ] )

		# The box is an outer and an inner shell: four heights, the middle two the
		# inside's floor and ceiling.
		levels = sorted( set( np.round( box[:, 2], 3 ) ) )
		if len( levels ) != 4:
			sys.exit( "the box at %s has %d heights, not four" % ( np.round( origin, 2 ), len( levels ) ) )
		floor, ceiling = levels[1], levels[2]
		foot = sorted( ( local( p )[:2] for p in box if abs( p[2] - floor ) < 1e-3 ), key = lambda p: p[1] )
		back, front = sorted( foot[:2], key = lambda p: p[0] ), sorted( foot[2:], key = lambda p: p[0] )
		if max( p[1] for p in back ) >= min( p[1] for p in front ):
			sys.exit( "cannot tell the front of the box at %s from its back" % np.round( origin, 2 ) )

		edge = sorted( ( local( p ) for p in points ), key = lambda p: p[0] )
		left = sorted( edge[:4], key = lambda p: p[2] )
		right = sorted( edge[4:], key = lambda p: p[2] )

		modules.append( dict(
			origin = origin, x = x, y = y, center = points.mean( 0 ),
			shape = dict( corners = [ back[0], back[1], front[1], front[0] ], floor = floor, ceiling = ceiling, left = left, right = right ),
		) )
	return modules


# --------------------------------------------------------------------------
# Ray casting against the bar
# --------------------------------------------------------------------------

def cast( tris, origins, direction ):
	"""Distance along each ray to the first triangle hit (inf for none)."""
	t = np.array( [ points for _, points in tris ] )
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

def to_model( v ):
	# The turn studiomdl gives the bar on compile: stored ( x, y ) is model ( -y, x ).
	return ( -v[1], v[0], v[2] )


def write_smd( path, tris ):
	"""tris: [ ( position, normal, uv ) x3 ] in the bar's stored space, all weighted to
	the one bone. Written in the bar's model space: see the notes at the top."""
	out = [ "version 1", "nodes", '  0 "lights" -1', "end", "skeleton", "time 0",
		"  0 0.000000 0.000000 0.000000 0.000000 0.000000 0.000000", "end", "triangles" ]
	for corners in tris:
		out.append( MATERIAL )
		for p, n, uv in corners:
			out.append( "  0 %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f 1 0 1.000000" % ( *to_model( p ), *to_model( n ), *uv ) )
	out.append( "end" )
	with open( path, "w", newline = "\r\n" ) as f:
		f.write( "\n".join( out ) + "\n" )


def write_idle( path ):
	with open( path, "w", newline = "\r\n" ) as f:
		f.write( "version 1\nnodes\n  0 \"lights\" -1\nend\nskeleton\ntime 0\n"
			"  0 0.000000 0.000000 0.000000 0.000000 0.000000 0.000000\nend\n" )


def write_qc( path, name, elements ):
	lines = [
		'// Federal Signal %s light meshes: the meshes the photon_fedsig_%s component' % ( name.replace( "_", " " ).title() + '"', name ),
		'// draws its lights with. Never shown as a model.',
		'//',
		'// Generated by ../fedsig_valor/derive_lights.py from the bar\'s compiled model; run',
		'// it again rather than editing this, then build with ../build_models.bat. The',
		'// meshes are in the bar\'s model space (+X forward), turned 90 degrees from the',
		'// space its vertices are stored in.',
		'//',
		'// Each light has a bodypart to itself. A light is found by its material and its',
		'// MeshSubIndex, which is its bodypart\'s number and its element\'s id.',
		'',
		'$modelname "schmal/fedsig_%s_lights.mdl"' % name,
		'',
	]
	for element in elements:
		lines += [ '$bodygroup "lights_%02d"' % element, "{", '\tstudio "lights_%02d.smd"' % element, "}", "" ]
	lines += [
		'$surfaceprop "default"',
		'$cdmaterials "%s"' % MATERIALS,
		"",
		'$sequence "idle" "idle.smd" activity ACT_IDLE -1 fps 30 loop',
	]
	with open( path, "w", newline = "\n" ) as f:
		f.write( "\n".join( lines ) + "\n" )


# --------------------------------------------------------------------------

def derive( name ):
	tris = read_bar( name )
	modules = find_modules( tris )
	elements = BARS[name]
	if len( modules ) != len( elements ):
		sys.exit( "%s: found %d modules for %d elements" % ( name, len( modules ), len( elements ) ) )
	if [ e[0] for e in elements ] != list( range( 1, len( elements ) + 1 ) ):
		sys.exit( "%s: its elements are not numbered from 1 without gaps" % name )

	out = os.path.join( SOURCES, "fedsig_%s_lights" % name )
	os.makedirs( out, exist_ok = True )

	print( "%s\nelement  module at (model space)  facing  width  room in front" % name )
	taken = set()
	for element, mx, my in elements:
		# Model ( x, y ) is stored ( y, -x ).
		at = np.array( [ my, -mx ] )
		nearest = min( range( len( modules ) ), key = lambda i: np.linalg.norm( modules[i]["center"][:2] - at ) )
		m = modules[nearest]
		if nearest in taken or np.linalg.norm( m["center"][:2] - at ) > 2.5:
			sys.exit( "%s: no module of its own near element %d" % ( name, element ) )
		taken.add( nearest )

		def world( p ):
			return m["origin"] + m["x"] * p[0] + m["y"] * p[1] + UP * p[2]

		def turned( n ):
			return m["x"] * n[0] + m["y"] * n[1] + UP * n[2]

		mesh = [ [ ( world( p ), turned( n ), module.atlas_uv( part, *st ) ) for p, n, st in corners ]
			for part, corners in module.liner( **m["shape"] ) ]

		# Nothing of the bar may be close in front of the mesh, where it could cut through.
		points = np.array( [ p for corners in mesh for p, _, _ in corners ] )
		room = cast( [ t for t in tris if t[0] != "chrome" and t[0] != "mesh" ], points, m["y"] ).min()
		if room < FRONT_MARGIN:
			sys.exit( "%s: element %d's mesh has only %.3f in front of it" % ( name, element, room ) )

		write_smd( os.path.join( out, "lights_%02d.smd" % element ), mesh )
		facing = np.degrees( np.arctan2( *to_model( m["y"] )[1::-1] ) )
		width = np.linalg.norm( np.subtract( m["shape"]["corners"][2], m["shape"]["corners"][3] ) )
		print( "%7d  ( %6.2f, %6.2f )  %6.1f  %5.2f  %5.2f" % ( element, *to_model( m["center"] )[:2], facing, width, room ) )

	write_idle( os.path.join( out, "idle.smd" ) )
	write_qc( os.path.join( out, "fedsig_%s_lights.qc" % name ), name, [ e[0] for e in elements ] )
	print( "wrote fedsig_%s_lights.qc, idle.smd and lights_01..%02d.smd\n" % ( name, len( elements ) ) )


if __name__ == "__main__":
	for bar in sys.argv[1:] or BARS:
		derive( bar )
