"""
Builds the sources of the light meshes that Photon's smaller light heads, and four families
of lightbar, are drawn with when lit:

	models/schmal/light_optics.mdl            one mesh of every kind of head
	models/schmal/code3_rx2700_*_lights.mdl   the Code 3 RX2700, 47", 52" and 58"
	models/schmal/fedsig_legend_45_lights.mdl the Federal Signal Legend
	models/schmal/sos_mpower_*_lights.mdl     the SoundOff mPower, 48" and 55"

optics.py has the shape of every light and says how it is mapped onto its texture in
materials/photon/lights/; render_optics.py makes the textures. Both work from the lights'
compiled models, as most have no source here.

A head's mesh faces +X, its middle at the origin, so an element gives its place and facing:
	{ "Light", Vector( 0, 0.53, 0 ), Angle( 0, 90, 0 ) }
The table printed at the end says where each head's origin is on the model it was made from.
A lightbar's meshes stay where their lights are on the bar, so their elements need neither.

Photon reads the meshes with util.GetModelMeshes, which gives vertices as stored, before the
90 degree turn about Z that studiomdl gives a model's root bone. So they are written already
in the space they are placed in, and the models would show turned 90 degrees on their own.

An element finds its mesh by material (MeshName, "schmal/photon/light_optics/<name>") and by
its place among the meshes of that material (MeshSubIndex). A head has a material to itself.
Meshes of one material in one bodypart merge into one, so each of a lightbar's lights has a
bodypart of its own.

Usage (needs numpy):

	python derive_lights.py
	python ../build_models.py light_optics code3_rx2700_47_lights code3_rx2700_52_lights code3_rx2700_58_lights fedsig_legend_45_lights sos_mpower_48_lights sos_mpower_55_lights
"""

import os
import sys

import numpy as np

sys.dont_write_bytecode = True  # keep __pycache__ out of the source tree

HERE = os.path.dirname( os.path.abspath( __file__ ) )
sys.path.insert( 0, HERE )

import optics
import source

MATERIALS = "schmal/photon/light_optics/"

# The least room a mesh must have in front of it.
FRONT_MARGIN = 0.02


# --------------------------------------------------------------------------
# The lightbars
# --------------------------------------------------------------------------

def both_sides( rows ):
	"""( first element, kind, x, y, yaw ) for lights on the bar's left ( +y ), each followed
	by its twin on the right."""
	out = []
	for element, kind, x, y, yaw in rows:
		out += [ ( element, kind, x, y, yaw ), ( element + 1, MIRRORED.get( kind, kind ), x, -y, -yaw ) ]
	return out


MIRRORED = { "code3_torus_left": "code3_torus_right", "code3_torus_right": "code3_torus_left" }


def rx2700( front, corner, alley, ends = (), boards = () ):
	"""The lights of an RX2700. front: ( first element, y ) of its straight modules at the
	front, whose twins at the back are numbered the other way round, up to 16."""
	rows = list( ends )
	for element, y in front:
		rows.append( ( element, "code3_torus", 6.05, y, 0 ) )
	for element, x, yaw in ( ( 7, 4.07, 45 ), ( 9, -4.07, 135 ) ):
		rows.append( ( element, "code3_torus", x, corner, yaw ) )
	return both_sides( sorted( rows ) + list( boards ) + [ alley ] )


def mpower( straight, end ):
	"""The lights of an mPower: a place for each module, in its elements' order. Each place
	has a light of either color and one for the LED in the middle."""
	places = [ ( "", x, y, yaw ) for x, yaw in ( ( -6.47, 180 ), ( 6.47, 0 ) ) for y in straight ]
	for side in ( -1, 1 ):
		for x, y, yaw in ( ( -5.863, 0, 163 ), ( -3.62, 3.178, 127 ), ( 0, 4.363, 90 ), ( 3.62, 3.178, 53 ), ( 5.863, 0, 17 ) ):
			places.append( ( "end_", x, side * ( end + y ), side * yaw ) )
	return [ ( i + 1, "sos_mpower_%s%s" % ( where, color ), *at ) for i, ( where, *at ) in enumerate( places ) for color in ( "1", "2", "c" ) ]


# A lightbar: ( its model, how high its lights are, the bodygroup choices that show them all,
# its lights as ( number, kind, x, y, yaw ) ). The number is the light's bodypart; it is the
# element's id where the bar has one light to a place.
BARS = {
	"code3_rx2700_47": ( "schmal/code3_rx2700_47", -1.36, {}, rx2700(
		[ ( 3, 9.99 ), ( 5, 16.85 ) ], 23.43, ( 19, "code3_board", 0, 24.86, 90 ),
		[ ( 1, "code3_torus_right", 6.05, 0.0001, 0 ), ( 11, "code3_torus", -6.05, 16.85, 180 ), ( 13, "code3_torus", -6.05, 9.99, 180 ), ( 15, "code3_torus_left", -6.05, 0.0001, 180 ) ],
		[ ( 17, "code3_board", 5.77, 4.51, 0 ) ] ) ),
	"code3_rx2700_52": ( "schmal/code3_rx2700_52", -1.36, { 1: 1 }, rx2700(
		[ ( 1, 4.46 ), ( 3, 12.76 ), ( 5, 19.62 ) ], 26.2, ( 19, "code3_board", 0, 27.63, 90 ),
		[ ( 11, "code3_torus", -6.05, 19.62, 180 ), ( 13, "code3_torus", -6.05, 12.76, 180 ), ( 15, "code3_torus", -6.05, 4.46, 180 ) ],
		[ ( 17, "code3_board", 5.77, 4.466, 0 ) ] ) ),
	"code3_rx2700_58": ( "schmal/code3_rx2700_58", -1.36, {}, rx2700(
		[ ( 1, 6.16 ), ( 3, 16.15 ), ( 5, 23.01 ) ], 29.59, ( 17, "code3_board", 0, 31.02, 90 ),
		[ ( 11, "code3_torus", -6.05, 23.01, 180 ), ( 13, "code3_torus", -6.05, 16.15, 180 ), ( 15, "code3_torus", -6.05, 6.16, 180 ) ] ) ),
	"fedsig_legend_45": ( "schmal/fedsig_legend_45", 0.15, {}, both_sides( [
		( 1, "fedsig_legend", 6.7, 3.85, 0 ), ( 3, "fedsig_legend", 6.7, 10.6, 0 ), ( 5, "fedsig_legend", 6.7, 17.4, 0 ),
		( 7, "fedsig_legend", 6.49, 22.9, 11 ), ( 9, "fedsig_legend", 5.3, 25.8, 34 ), ( 11, "fedsig_legend", 3.3, 28, 62 ),
		( 13, "fedsig_legend", 0, 28.8, 90 ), ( 15, "fedsig_legend", -3.3, 28, 118 ), ( 17, "fedsig_legend", -5.3, 25.8, 146 ),
		( 19, "fedsig_legend", -6.49, 22.9, 169 ), ( 21, "fedsig_legend", -6.7, 17.4, 180 ), ( 23, "fedsig_legend", -6.7, 10.6, 180 ),
		( 25, "fedsig_legend", -6.7, 3.85, 180 ) ] ) ),
	"sos_mpower_48": ( "sentry/props/mpower_48", 0, {}, mpower( [ 8.112 * i for i in ( -2.5, -1.5, -0.5, 0.5, 1.5, 2.5 ) ], 26.278 ) ),
	"sos_mpower_55": ( "sentry/props/mpower_55", 0, {}, mpower( [ 8.112 * i for i in ( -3, -2, -1, 0, 1, 2, 3 ) ], 30.334 ) ),
}


# --------------------------------------------------------------------------
# Writing
# --------------------------------------------------------------------------

SKELETON = [ "version 1", "nodes", '  0 "lights" -1', "end", "skeleton", "time 0",
	"  0 0.000000 0.000000 0.000000 0.000000 0.000000 0.000000", "end" ]


def write( path, lines, newline ):
	with open( path, "w", newline = newline ) as f:
		f.write( "\n".join( lines ) + "\n" )


def write_model( name, parts, notes ):
	"""parts: ( bodypart name, { material: triangles } ), in order."""
	if len( parts ) > 32:
		sys.exit( "%s: %d bodyparts, and Source allows 32" % ( name, len( parts ) ) )
	out = os.path.join( source.SOURCES, name )
	os.makedirs( out, exist_ok = True )
	for old in os.listdir( out ):
		if old.startswith( "lights_" ) and old.endswith( ".smd" ):
			os.remove( os.path.join( out, old ) )

	qc = [ "// " + line if line else "//" for line in notes ] + [
		"//", "// Generated by ../light_optics/derive_lights.py; run it again rather than editing this,",
		"// then build with ../build_models.py. The meshes are in the space they are placed in (+X",
		"// forward), turned 90 degrees from the space a model's vertices are stored in.", "",
		'$modelname "schmal/%s.mdl"' % name, "" ]
	for part, meshes in parts:
		lines = SKELETON + [ "triangles" ]
		for material, triangles in meshes.items():
			for corners in triangles:
				lines.append( material )
				for p, n, uv in corners:
					lines.append( "  0 %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f 1 0 1.000000" % ( *p, *n, *uv ) )
		write( os.path.join( out, "lights_%s.smd" % part ), lines + [ "end" ], "\r\n" )
		qc += [ '$bodygroup "%s"' % part, "{", '\tstudio "lights_%s.smd"' % part, "}", "" ]
	write( os.path.join( out, "idle.smd" ), SKELETON, "\r\n" )
	write( os.path.join( out, name + ".qc" ), qc + [ '$surfaceprop "default"', '$cdmaterials "%s"' % MATERIALS, "",
		'$sequence "idle" "idle.smd" activity ACT_IDLE -1 fps 30 loop' ], "\n" )
	print( "wrote %s: %d bodyparts, %d triangles\n" % ( name, len( parts ), sum( len( t ) for _, m in parts for t in m.values() ) ) )


def write_material( name, texture ):
	folder = os.path.join( source.REPO, "materials", *MATERIALS.strip( "/" ).split( "/" ) )
	os.makedirs( folder, exist_ok = True )
	write( os.path.join( folder, name + ".vmt" ), [
		'"UnlitGeneric"', "{",
		"\t// Names a light mesh so that components can find it (MeshName). Photon draws it with",
		"\t// a material of its own, from photon/lights/%s.png; this one is only seen" % texture,
		"\t// if the model is spawned by itself. Written by .src/modelsrc/light_optics/.",
		'\t"$basetexture" "color/white"', '\t"$translucent" "1"', '\t"$nocull" "1"', "}" ], "\r\n" )


def room( frame, triangles, near, choices ):
	"""The least room in front of a mesh, not counting what it is made of."""
	corners = np.array( [ [ c[0] for c in t ] for t in triangles ] )
	points = np.concatenate( [ corners.mean( 1 ), corners.reshape( -1, 3 ) * 0.98 + corners.mean( 1 ).repeat( 3, 0 ) * 0.02 ] )
	other = ~np.isin( frame.material, near ) & frame.model.shown( choices )
	# Only what is over the mesh can be hit.
	low, high = points.min( 0 ), points.max( 0 )
	other &= ( frame.position.max( 1 ) >= ( low[0], low[1], low[2] ) ).all( 1 )
	other &= ( frame.position[..., 1:].min( 1 ) <= high[1:] ).all( 1 )
	return source.cast( frame.position[other], points, ( 1, 0, 0 ) ).min()


# --------------------------------------------------------------------------

def derive_heads():
	parts, lines = [], []
	for name, head in optics.HEADS.items():
		triangles, frame = head.make()
		space = room( frame, triangles, head.near, head.choices )
		if space < FRONT_MARGIN:
			sys.exit( "%s has only %.3f in front of it" % ( name, space ) )
		write_material( name, head.texture )
		parts.append( ( name, { name: triangles } ) )
		lines.append( "%-20s %4d triangles  room %5.2f  at ( %7.3f, %7.3f, %7.3f ) on %s%s" % (
			name, len( triangles ), space, *frame.origin, head.model, ", bone " + head.bone if head.bone else "" ) )
	print( "\n".join( lines ) )
	write_model( "light_optics", parts, [ "The light meshes of Photon's light heads. Never shown as a model.", "",
		"Each head has a bodypart and a material to itself, both named after it. Its mesh faces +X,",
		"with the origin at the middle of its front." ] )


def derive_bar( name ):
	path, height, choices, lights = BARS[name]
	model = source.Model( path )
	parts, count, taken = {}, {}, set()
	print( "%s\nlight  kind               at (model space)           mesh index  room in front" % name )
	for number, kind, x, y, yaw in lights:
		anchor, build, texture, near = optics.MODULES[kind]
		frame = model.frame( ( x, y, height ), ( 0, yaw, 0 ) )
		index, middle = optics.find_anchor( frame, anchor, choices if kind != "code3_board" else {} )
		place = frame.outward( middle )
		if np.linalg.norm( ( place - frame.origin )[:2] ) > 1.6:
			sys.exit( "%s: light %d's module is at %s, too far away" % ( name, number, np.round( place, 2 ) ) )
		key = ( kind, int( index[0] ) )
		if key in taken:
			sys.exit( "%s: light %d has the same module as another" % ( name, number ) )
		taken.add( key )

		frame = source.Frame( model, place, frame.axes )
		triangles = build( frame, index )
		space = room( frame, triangles, near, choices if kind != "code3_board" else {} )
		if space < FRONT_MARGIN:
			sys.exit( "%s: light %d has only %.3f in front of it" % ( name, number, space ) )

		# Halves and ends are the same kind of light as the rest.
		material = "code3_torus" if kind.startswith( "code3_torus" ) else kind.replace( "_end", "" )
		write_material( material, texture )
		meshes = parts.setdefault( number, {} )
		if material in meshes:
			sys.exit( "%s: two lights of one kind in bodypart %d" % ( name, number ) )
		meshes[material] = [ [ ( frame.outward( p ), frame.outward_normals( n ), uv ) for p, n, uv in t ] for t in triangles ]
		count[material] = count.get( material, 0 ) + 1
		print( "%5d  %-18s ( %6.2f, %6.2f, %5.2f )  %9d  %9.3f" % ( number, kind, *place, count[material], space ) )
	if list( parts ) != sorted( parts ):
		sys.exit( "%s: its lights are not in the order of their numbers" % name )

	write_model( name + "_lights", [ ( "%02d" % n, m ) for n, m in parts.items() ], [
		"The light meshes of %s. Never shown as a model." % path, "",
		"The lights are where they are on the lightbar. A light is found by its material and its",
		"place among the meshes of that material (MeshSubIndex), in the order of the bodyparts." ] )


if __name__ == "__main__":
	for wanted in sys.argv[1:] or [ "heads", *BARS ]:
		if wanted == "heads":
			derive_heads()
		else:
			derive_bar( wanted )
