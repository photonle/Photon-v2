"""
Builds the source of models/schmal/pushbar_cvpi10.mdl, a Setina PB100-style push bumper
(12" pads, no fender wraps) for the 2006-2011 Crown Victoria, from the shipped
models/schmal/pushbar_cvpi96.mdl.

The two bumpers are the same design: two flat-bar hoops, each with a rubber pad down
its front leg, joined by a cross tube that passes between the hoops' legs. Measured
against a photo of a Bellingham (WA) Police car, the later bumper differs in its
proportions, so this takes the older model apart and:

  * moves the hoops outward until their centers are HOOP_CENTER either side of the
    middle, and stretches the cross tube and its rubber strip to match;
  * widens the hoops' flat bar by BAR_WIDEN and the pads by PAD_WIDEN, each about the
    hoop's center, so everything fixed to a hoop (the tube's end caps, the mounting
    straps) stays where it was on it;
  * stands each hoop's rear leg up, moving its foot forward by REAR_LEG_FORWARD so it is
    nearly parallel to the front leg;
  * shortens the hoops and pads to HEIGHT of their length, measured down from the top of
    the pads, which makes the pads 12" long;
  * carries the far end of the strap that runs back from each hoop's foot another
    STRAP_EXTEND back and STRAP_DROP down, so it passes under the car's bumper cover and
    ends out of sight above its underside;
  * raises the cross tube, its rubber strip, its end caps and the straps that run back
    from it by TUBE_RAISE.

The origin, the materials (schmal/setina/) and the orientation stay those of
pushbar_cvpi96: the model faces +Y at Angle( 0, 0, 0 ) on a vehicle whose front is +Y,
and the top of the pads is 14.6 above the origin.

It decompiles pushbar_cvpi96.mdl into ../build/ (git-ignored) and writes this model's
QC, pushbar_cvpi10.smd, collision.smd and idle.smd into this folder. Usage (from this
folder):

	python derive_pushbar.py
	..\\build_models.bat pushbar_cvpi10
"""

import contextlib
import io
import os
import sys

sys.dont_write_bytecode = True  # keep __pycache__ out of the source tree

HERE = os.path.dirname( os.path.abspath( __file__ ) )
MODELSRC = os.path.normpath( os.path.join( HERE, ".." ) )
REPO = os.path.normpath( os.path.join( MODELSRC, "..", ".." ) )
SOURCE_MDL = os.path.join( REPO, "models", "schmal", "pushbar_cvpi96.mdl" )
SOURCE_DIR = os.path.join( MODELSRC, "build", "pushbar_cvpi96" )
NAME = "pushbar_cvpi10"

# Model units are about 1.18 to the inch.
# Where the hoops' centers go, either side of the middle (they start at 14.8).
HOOP_CENTER = 18.6
# The hoops' flat bar goes from 1.8 to 2.9 wide (2.5"), and the pads from 1.45 to 2.75.
BAR_WIDEN = 1.6
PAD_WIDEN = 1.9
# How far the foot of each hoop's rear leg moves forward. The leg leans back 2.1 over
# its height to begin with.
REAR_LEG_FORWARD = 1.2
# The length of the hoops and pads as a fraction of what it was. The pads start at 14.95.
HEIGHT = 0.94
# How far the rear end of each hoop's lower mounting strap moves back and down.
STRAP_EXTEND = 6.9
STRAP_DROP = 1.1
# How far the cross tube moves up. Its center ends up three quarters of the way up the
# pads; it starts a little over halfway up.
TUBE_RAISE = 3.3

# The SMDs are in studiomdl's space, a quarter turn from the model's: +X is the
# bumper's front and Y runs across it.
FRONT, ACROSS, UP = 0, 1, 2
# Vertices closer to the middle than this stay put; only the tube has any (at 0).
MIDDLE = 1.0
# A part belongs to the cross tube when it lies wholly inside this height band. The
# hoops and their pads run the full height of the bumper.
TUBE_BAND = ( 5.0, 9.5 )
# A hoop's vertices behind this line belong to its rear leg, which starts leaning at
# REAR_LEG_TOP (where the arch ends) and reaches its foot at REAR_LEG_FOOT.
REAR_LEG_BEHIND = 4.0
REAR_LEG_TOP = 15.0
REAR_LEG_FOOT = -1.9
# A hoop's vertices behind this line are the rear end of its lower mounting strap.
STRAP_END_BEHIND = -5.0


def read_smd( path ):
	"""Returns ( header lines, [ ( material, [ vertex fields ] * 3 ) ] )."""
	lines = open( path ).read().splitlines()
	start = lines.index( "triangles" )
	tris = []
	i = start + 1
	while lines[i].strip() != "end":
		tris.append( ( lines[i].strip(), [ lines[i + k].split() for k in ( 1, 2, 3 ) ] ) )
		i += 4
	return lines[:start], tris


def position( fields ):
	return tuple( float( v ) for v in fields[1:4] )


def islands( tris ):
	"""Groups triangle indices into parts that share vertex positions (per material)."""
	parent = {}

	def find( a ):
		while parent[a] != a:
			parent[a] = parent[parent[a]]
			a = parent[a]
		return a

	keys = []
	for material, vertices in tris:
		ks = [ ( material, ) + tuple( round( c, 3 ) for c in position( v ) ) for v in vertices ]
		for k in ks:
			parent.setdefault( k, k )
		for k in ks[1:]:
			parent[find( k )] = find( ks[0] )
		keys.append( ks[0] )
	groups = {}
	for i, k in enumerate( keys ):
		groups.setdefault( find( k ), [] ).append( i )
	return list( groups.values() )


def across_center( tris, group ):
	"""How far a part's middle is from the middle of the bumper."""
	across = [ abs( position( v )[ACROSS] ) for i in group for v in tris[i][1] ]
	return ( min( across ) + max( across ) ) / 2


def widen( p, center, factor ):
	"""Scales a point's distance from a hoop's center line, and moves that line to HOOP_CENTER."""
	if abs( p[ACROSS] ) > MIDDLE:
		side = 1 if p[ACROSS] > 0 else -1
		p[ACROSS] = side * ( HOOP_CENTER + ( abs( p[ACROSS] ) - center ) * factor )


def shorten( p, top ):
	p[UP] = top + ( p[UP] - top ) * HEIGHT


def stand_up( p ):
	"""Moves a point of a hoop's rear leg forward, by more the nearer it is to the foot."""
	if p[FRONT] < REAR_LEG_BEHIND and p[UP] < REAR_LEG_TOP:
		p[FRONT] += REAR_LEG_FORWARD * min( 1.0, ( REAR_LEG_TOP - p[UP] ) / ( REAR_LEG_TOP - REAR_LEG_FOOT ) )


def with_position( fields, p ):
	return [ fields[0] ] + [ "%.6f" % c for c in p ] + fields[4:]


def write_smd( path, header, tris ):
	with open( path, "w", newline = "\r\n" ) as f:
		f.write( "\n".join( header ) + "\ntriangles\n" )
		for material, vertices in tris:
			f.write( material + "\n" )
			for v in vertices:
				f.write( "  " + " ".join( v ) + "\n" )
		f.write( "end\n" )


def write_qc( path ):
	with open( path, "w", newline = "\n" ) as f:
		f.write( """// Setina-style push bumper without fender wraps, for the 2006-2011 Crown Victoria.
//
// Generated by derive_pushbar.py from models/schmal/pushbar_cvpi96.mdl; run it again
// rather than editing this, then build with ../build_models.bat.

$modelname "schmal/%s.mdl"

$bodygroup "%s"
{
	studio "%s.smd"
}

$surfaceprop "default"
$opaque
$staticprop

$cdmaterials "schmal/setina/"

$sequence "idle" "idle.smd" activity ACT_IDLE -1 fps 1

$collisionmodel "collision.smd"
{
	$mass 1.0
}
""" % ( NAME, NAME, NAME ) )


def main():
	sys.path.insert( 0, MODELSRC )
	from decompile_mdl import decompile
	with contextlib.redirect_stdout( io.StringIO() ):
		decompile( SOURCE_MDL, SOURCE_DIR )

	header, tris = read_smd( os.path.join( SOURCE_DIR, "pushbar_cvpi96.smd" ) )
	groups = islands( tris )

	def kind( group ):
		heights = [ position( v )[UP] for i in group for v in tris[i][1] ]
		if TUBE_BAND[0] < min( heights ) and max( heights ) < TUBE_BAND[1]:
			return "tube"
		return "pad" if tris[group[0]][0] == "rubber" else "hoop"

	kinds = [ kind( g ) for g in groups ]
	# The tube, its rubber strip, and an end cap and a strap on each side.
	found = { k: kinds.count( k ) for k in ( "hoop", "pad", "tube" ) }
	if found != { "hoop": 2, "pad": 2, "tube": 6 }:
		sys.exit( "unexpected parts in pushbar_cvpi96: %s" % found )
	hoop_center = sum( across_center( tris, g ) for g, k in zip( groups, kinds ) if k == "hoop" ) / 2
	pad_top = max( position( v )[UP] for g, k in zip( groups, kinds ) if k == "pad" for i in g for v in tris[i][1] )

	out = [ None ] * len( tris )
	for group, k in zip( groups, kinds ):
		pad_center = across_center( tris, group )
		for i in group:
			material, vertices = tris[i]
			moved = []
			for v in vertices:
				p = list( position( v ) )
				if k == "tube":
					widen( p, hoop_center, BAR_WIDEN )
					p[UP] += TUBE_RAISE
				elif k == "pad":
					widen( p, pad_center, PAD_WIDEN )
					shorten( p, pad_top )
				else:
					widen( p, hoop_center, BAR_WIDEN )
					strap_end = p[FRONT] < STRAP_END_BEHIND
					stand_up( p )
					shorten( p, pad_top )
					if strap_end:
						p[FRONT] -= STRAP_EXTEND
						p[UP] -= STRAP_DROP
				moved.append( with_position( v, p ) )
			out[i] = ( material, moved )
	write_smd( os.path.join( HERE, NAME + ".smd" ), header, out )

	# The collision model is one box around the front of the bumper; it only widens.
	header, tris = read_smd( os.path.join( SOURCE_DIR, "collision.smd" ) )
	box = []
	for material, vertices in tris:
		moved = []
		for v in vertices:
			p = list( position( v ) )
			widen( p, hoop_center, BAR_WIDEN )
			moved.append( with_position( v, p ) )
		box.append( ( material, moved ) )
	write_smd( os.path.join( HERE, "collision.smd" ), header, box )

	with open( os.path.join( HERE, "idle.smd" ), "w", newline = "\r\n" ) as f:
		f.write( open( os.path.join( SOURCE_DIR, "idle.smd" ) ).read() )
	write_qc( os.path.join( HERE, NAME + ".qc" ) )

	across = [ position( v )[ACROSS] for _, vs in out for v in vs ]
	print( "wrote %s.qc, %s.smd (%d triangles, %.2f wide), collision.smd and idle.smd" % ( NAME, NAME, len( out ), max( across ) - min( across ) ) )


if __name__ == "__main__":
	main()
