"""
Builds the model sources of the Whelen CenCom Sapphire control head:

	../whelen_cencom_sapphire/          models/schmal/whelen_cencom_sapphire.mdl
	../whelen_cencom_sapphire_lights/   models/schmal/whelen_cencom_sapphire_lights.mdl

The control head is modeled from photos (there is no drawing): Whelen's product
shot, nearly straight down, sets the face's layout (layout.py), and a three-quarter
photo from the front sets the body's profile. Its size assumes the upper housing is
6.42" wide. The body is three stacked rounded boxes: the lower housing, closed
underneath, with a narrower band along the bottom of each end and a notch in the
middle of its front wall; a flange of two rounded ridges round the unit; and the
upper housing, whose top is the face. On the face stand 18 frosted keycaps, each
with a sticker sunk into its top, standing in a cutout in the face a little larger
than itself (its corners rounded, as the cap's are), and every LED is a silicone
cylinder standing a little out of a hole of its own, a gap round it. The slide panel is level with the face, a raised border
round it; it holds the slide switch: a steel tab up out of a slot, carrying a black
knob, that leans from OFF on the left over to 3 on the right. The knob is the same
section all the way across: a narrow ridge on top, carrying the white line, flaring
out in a smooth concave curve on each side to a wide foot (an upside down T, seen
from the front).

Everything is built in inches in the design frame: x to the unit's right (toward
HORN), y toward the top row, z out of the face; the origin is the middle of the face
in plan and the underside of the flange in height, so a unit sunk into a console to
its flange sits at z = 0. The body's SMDs are written in this frame, which studiomdl
turns 90 degrees: in game, model +X is the unit's bottom edge (toward the user), +Y
its right and +Z out of the face, as the Federal Signal SCSB's. The light meshes are
written already turned (stored ( x, y ) is model ( -y, x )), because Photon reads them
with util.GetModelMeshes, before that turn.

Materials: body (everything but the stickers, one sheet: the face drawn in place in
its top half, regions in its bottom half, see layout.BODY_REGIONS), then sticker_01
to sticker_18, in that order, so a sub-material's index is 0 for the body and n for
button n's sticker. Each sticker is one quad, mapped 0 to 1 across it, a little below
the cap's top in a pocket whose floor and walls are the cap's, so a sticker swapped
for an invisible material leaves a bare cap.

The lever: bone "lever", a child of the root bone "sapphire", at the pivot below the
slot, its local Z along the hinge (design -y). The model offers it three ways: the
pose parameter "slide" (0 OFF to 1 position 3, blending the four detents evenly;
the idle sequence is this blend), one static sequence per detent (slide_0 to
slide_3), and the bone itself for a Bone element.

The lights model is drawn by Photon as mesh lights (PhotonElementMesh): 31 LEDs (each
the end and the side of its cylinder), one per bodypart (lights_NN is the light's
MeshSubIndex in light_led; see layout.leds() for the order), the 18 keycaps'
backlight as one mesh, light_key, in lights_01: each cap's walls, the rim of its top
round the sticker, the pocket's walls down to the sticker, and the pocket's floor
under the sticker, which shows only on a button with no sticker; and, in lights_01 to lights_18, light_legend: a quad just
over each button's sticker, mapped as the sticker is, that the component draws with
the sticker's lit material to light its design.

Usage (needs numpy; meshkit comes from ../whelen_justice):

	python build_sapphire.py
	python textures/make_textures.py
	python ../build_models.py whelen_cencom_sapphire whelen_cencom_sapphire_lights
"""

import math
import os
import sys
import textwrap

import numpy as np

sys.dont_write_bytecode = True
HERE = os.path.dirname( os.path.abspath( __file__ ) )
sys.path.insert( 0, HERE )
sys.path.insert( 0, os.path.join( HERE, "..", "whelen_justice" ) )
import layout as L  # noqa: E402
import meshkit as mk  # noqa: E402

OUT = os.path.normpath( os.path.join( HERE, ".." ) )
NAME = "whelen_cencom_sapphire"
UNITS = L.UNITS

# ---------------------------------------------------------------------------
# The body (inches). Footprints are ( width x, depth y, corner radius ).
# ---------------------------------------------------------------------------

FACE_Z = 0.64           # the face: the upper housing's top
FLANGE_TOP = 0.16       # the flange, from z = 0 up to here, then the upper housing
LOWER_BOTTOM = -0.46    # the lower housing's bottom
UPPER = ( 6.42, 3.14, 0.33 )
# The flange stands out round the upper housing by this much (the three-quarter photo
# shows about 0.05; its corners stay concentric with the upper housing's)
FLANGE_OUT = 0.06
FLANGE = ( UPPER[0] + 2 * FLANGE_OUT, UPPER[1] + 2 * FLANGE_OUT, UPPER[2] + FLANGE_OUT )
# The lower housing is set in under the flange: the photo shows it about 93% of the
# upper housing's width
LOWER = ( 6.04, 2.76, 0.20 )
# Along the bottom of each end the lower housing steps in: a band FOOT_INSET shorter
# at each end, from the bottom up to FOOT_TOP, flush with the front and back walls
FOOT_TOP = -0.35
FOOT_INSET = 0.33
# A notch in the middle of the front (-y) wall's bottom edge: width, depth into the
# housing, height above the bottom
NOTCH = ( 0.28, 0.12, 0.19 )
NOTCH_TOP = LOWER_BOTTOM + NOTCH[2]
TOP_ROUND = 0.06        # the radius of the upper housing's top edge
TOP_ROUND_STEPS = 4
# A shallow groove round the upper housing's foot, just above the flange (a dark line
# in the photo): its depth into the wall and its height
SEAM = ( 0.02, 0.04 )
CORNER_STEPS = 6        # segments in a rounded corner of the body
# The flange's section, from its underside up to the upper housing: ( in from the
# flange's outline, z ). Two rounded ridges with a shallow groove between them, the top
# one rolling in onto a ledge that meets the seam.
FLANGE_PROFILE = (
	( 0.035, 0.0 ), ( 0.009, 0.011 ), ( 0.0, 0.034 ), ( 0.008, 0.057 ),
	( 0.022, 0.072 ),
	( 0.008, 0.087 ), ( 0.0, 0.108 ), ( 0.006, 0.13 ), ( 0.024, 0.148 ), ( 0.045, 0.157 ),
	( FLANGE_OUT + SEAM[0], FLANGE_TOP ),
)

# The slide panel: level with the face, a raised border round it just inside its
# outline, bevelled both sides
BORDER = ( L.PANEL_BORDER, 0.018 )  # its width and height
BORDER_SLOPE = 0.012        # how far each side runs as it climbs
FLOOR_Z = FACE_Z            # the panel's surface
# Every keycap stands in a cutout in the face, a gap round it
KEY_GAP = 0.03
KEY_WELL = 0.05             # the cutout's depth
# The cutout's corners: rounder than the cap's by half the gap (by the whole gap they
# would be concentric with the cap's, and look much rounder than it)
KEY_CUTOUT_RADIUS = L.KEY_RADIUS + KEY_GAP / 2
# Every LED is a cylinder standing out of a hole: the hole is LED_GAP wider than the
# cylinder at its mouth and closes onto it LED_WELL down
LED_RISE = 0.025            # how far its end stands above its surface
LED_GAP = 0.0225
LED_WELL = 0.03
LED_SIDES = 12
# Its side takes the body sheet's painted LED from near its rim (at the foot) in to
# here (at the top), as fractions of its radius
LED_SIDE_UV = ( 0.95, 0.75 )
SLOT_DEPTH = 0.15
SLOT_FLOOR = FLOOR_Z - SLOT_DEPTH
# The screw's pan head, round its centre: ( radius, height above the floor ), from just
# under the floor up its side and over its dome
SCREW_PROFILE = ( ( 0.095, -0.005 ), ( 0.095, 0.01 ), ( 0.089, 0.02 ), ( 0.074, 0.027 ), ( 0.048, 0.031 ), ( 0.02, 0.032 ) )
SCREW_SIDES = 12

# Keycaps (frosted silicone) and their stickers
KEY_HEIGHT = 0.04       # how far a cap stands above the face
KEY_BEVEL = 0.006       # its top edge's bevel
KEY_CORNER_STEPS = 2
KEY_TOP = FACE_Z + KEY_HEIGHT
# The sticker sits in a pocket in the cap's top, the cap's rim standing round it
POCKET_DEPTH = 0.03     # the pocket's floor, below the cap's top
STICKER_INSET = 0.012   # the sticker, below the cap's top: above the floor, so it hides the lit floor under it
POCKET_FLOOR = KEY_TOP - POCKET_DEPTH
STICKER_Z = KEY_TOP - STICKER_INSET
LIT_FLOOR_Z = ( POCKET_FLOOR + STICKER_Z ) / 2     # the pocket's lit floor, between the two

# The lever: a flat steel tab up out of the slot, carrying the knob. In the lever's
# own frame the pivot is the origin, +z runs out along the lever and +x is the travel
# toward 3.
PIVOT_DROP = 0.10       # the pivot, below the panel's floor, on the slot's centre
PIVOT = ( L.SLOT_CENTER[0], L.SLOT_CENTER[1], FLOOR_Z - PIVOT_DROP )
TAB = ( 0.03, 0.10 )    # the tab's thickness (along the travel) and width (y)
TAB_ROOT = 0.03         # how far it reaches back past the pivot
# The knob, seen along y: a narrow ridge on top flaring out to a wide foot, the same
# both ways along the travel; it keeps this section all the way across in y. Smooth
# all over.
KNOB_OUTER = 0.92       # the ridge's top, out from the pivot
KNOB_LENGTH = 0.40      # from there in to the foot's underside
KNOB_INNER = KNOB_OUTER - KNOB_LENGTH
KNOB_Y = 0.47           # across the lever, in y
KNOB_RIDGE = 0.17       # the ridge, along the travel, bevels and all
KNOB_RIDGE_BEVEL = 0.02
KNOB_FOOT = 0.42        # the foot, along the travel
KNOB_FOOT_EDGE = 0.03   # the foot's upright edge, where the flank ends
KNOB_FLANK_POWER = 2.2  # how hollow a flank is: 1 a straight slope; more keeps it upright longer, then sweeps out
KNOB_FLANK_STEPS = 8
# The knob_end region's height stands for this much of the travel, so the white line
# keeps its width whatever the ridge's
KNOB_END_SPAN = 0.48
KNOB_PLAIN = ( 0.03, 0.40 )     # the plain rows of knob_end above the line (fractions down it): the knob's ends
KNOB_FOOT_ROWS = 0.92   # down knob_side, where the flank ends and the foot's edge starts
TAB_INTO_KNOB = 0.02
# The four detents: tilt from upright toward +x (position 3), degrees: OFF, 1, 2, 3
DETENTS = ( -54.0, -18.0, 18.0, 54.0 )
KNOB_CLEARANCE = 0.02   # the knob must clear the panel's floor by this much at both ends of travel
SCREW_CLEARANCE = 0.01  # and the screws' heads by this much at every detent
CLEARANCE_SAMPLES = 12  # points along each edge of a knob triangle when checking it over a screw

# Lights
LIFT = 0.012            # how far a light mesh stands off what it covers
LIT_SINK = 0.005        # a lit cap's walls reach this far below the face, so no seam shows at their foot
LED_LIT_GROW = 0.006    # how far a lit LED's side stands off its cylinder: less than LED_GAP
LEGEND_LIFT = 0.005     # how far a sticker's lit design stands above it: less than STICKER_INSET
POCKET_LIT_INSET = 0.004    # how far a lit cap's pocket walls stand in from the pocket's own
# A lit LED's side takes the lit texture's LED from here (at its foot) in to here (at the
# top), as fractions of its radius
LED_LIT_SIDE_UV = ( 0.98, 0.85 )

BONE_ROOT = "sapphire"
BONE_LEVER = "lever"
# The lever bone's rest orientation, SMD Euler angles (radians, applied x, then y, then
# z): +90 degrees about x turns its local Y up along the lever and its local Z to
# design -y, the hinge, so a Bone element's yaw swings it.
LEVER_REST = ( math.pi / 2, 0.0, 0.0 )

QC_WIDTH = 92           # QC comment lines wrap at this width
REGION_MARGIN = 2.0     # pixels a mapped region's UVs stay inside its edge
WALL_PPI = L.FACE_PPI   # the housing's walls keep the face's pixels an inch (and its $detail grain)


# ---------------------------------------------------------------------------
# Texture coordinates
# ---------------------------------------------------------------------------

def px_uv( px, py ):
	"""SMD UV of a body sheet pixel (an SMD's v runs up the image)."""
	return ( px / L.BODY_SIZE, 1.0 - py / L.BODY_SIZE )


def face_uv( x, y, *_ ):
	return px_uv( *L.face_px( x, y ) )


def region_uv( name, fx, fy, margin = REGION_MARGIN ):
	"""UV of the point fx across and fy down a body region, kept margin pixels inside it."""
	x0, y0, x1, y1 = L.BODY_REGIONS[name]
	return px_uv( x0 + margin + fx * ( x1 - x0 - 2 * margin ), y0 + margin + fy * ( y1 - y0 - 2 * margin ) )


def fit_uv( name, lo, hi ):
	"""uv( x, y ) laying the box lo..hi (2D, seen from above, +y up the image) over a
	whole region: for flat parts nobody looks at closely."""
	def uv( x, y, *_ ):
		return region_uv( name, ( x - lo[0] ) / ( hi[0] - lo[0] ), ( hi[1] - y ) / ( hi[1] - lo[1] ) )
	return uv


# ---------------------------------------------------------------------------
# Building blocks meshkit lacks
# ---------------------------------------------------------------------------

class Part:
	"""A mesh whose triangles each remember the body region their UVs point into, so
	the build can check them (see check_uvs)."""

	def __init__( self ):
		self.mesh = mk.Mesh()
		self.tags = []

	def mark( self, region ):
		"""Tags every triangle added since the last mark."""
		self.tags += [ region ] * ( len( self.mesh.tris ) - len( self.tags ) )

	def add( self, other ):
		self.mesh.add( other.mesh )
		self.tags += other.tags


def rrect( cx, cy, w, h, r, steps ):
	return mk.rounded_rect( cx - w / 2, cx + w / 2, cy - h / 2, cy + h / 2, [ r ] * 4, [ steps ] * 4 )


def points( outline, inset = 0.0 ):
	return [ tuple( p ) for p in outline.inset( inset ) ]


def resample( outline, step ):
	"""outline with its long sides split so no segment is longer than step."""
	pts, nrm = [], []
	n = len( outline )
	for i in range( n ):
		j = ( i + 1 ) % n
		a, b = outline.p[i], outline.p[j]
		pts.append( a )
		nrm.append( outline.n[i] )
		count = max( 1, int( math.ceil( np.linalg.norm( b - a ) / step - 1e-9 ) ) )
		for k in range( 1, count ):
			f = k / count
			pts.append( a + f * ( b - a ) )
			nrm.append( mk.normalize( outline.n[i] * ( 1 - f ) + outline.n[j] * f ) )
	return mk.Outline( pts, nrm )


def polygon_outline( pts ):
	"""An Outline of a closed counterclockwise polygon, each point's normal the mean of
	its two sides' (for walls straight up and down, whose profile has no inset)."""
	p = np.array( pts, dtype = float )
	edge = np.roll( p, -1, axis = 0 ) - p
	side = np.stack( ( edge[:, 1], -edge[:, 0] ), axis = 1 )
	side /= np.linalg.norm( side, axis = 1 )[:, None]
	return mk.Outline( p, [ mk.normalize( a + b ) for a, b in zip( np.roll( side, 1, axis = 0 ), side ) ] )


def sweep_mapped( mesh, mat, group, outline, profile, uvf, bone = 0 ):
	"""mk.sweep round a closed outline, mapped per segment: uvf( i, end, k, point )
	gives the UV of segment i's start (end 0) or end (end 1) at profile point k."""
	prof = np.array( profile, dtype = float )
	n = len( outline )
	for i in range( n ):
		j = ( i + 1 ) % n
		if np.allclose( outline.p[i], outline.p[j] ):
			continue
		for k in range( len( prof ) - 1 ):
			( d0, z0 ), ( d1, z1 ) = prof[k], prof[k + 1]
			a = ( *( outline.p[i] - d0 * outline.n[i] ), z0 )
			b = ( *( outline.p[j] - d0 * outline.n[j] ), z0 )
			c = ( *( outline.p[j] - d1 * outline.n[j] ), z1 )
			d = ( *( outline.p[i] - d1 * outline.n[i] ), z1 )
			uvs = ( uvf( i, 0, k, a ), uvf( i, 1, k, b ), uvf( i, 1, k + 1, c ), uvf( i, 0, k + 1, d ) )
			mesh.quad( mat, group, ( a, b, c, d ), uvs, bone )


def profile_lengths( profile ):
	prof = np.array( profile, dtype = float )
	return np.concatenate( ( [ 0.0 ], np.cumsum( np.linalg.norm( np.diff( prof, axis = 0 ), axis = 1 ) ) ) )


def wall( part, group, outline, profile, region = "plastic", ppi = WALL_PPI ):
	"""Sweeps profile (climbing) round outline and maps it into region at ppi pixels an
	inch, its top at the region's top. A wall longer than the region is laid in runs
	side by side, a new run starting where the next segment would leave the region, so
	a long wall keeps the face's texel density inside a small region."""
	x0, y0, x1, y1 = L.BODY_REGIONS[region]
	width = x1 - x0 - 2 * REGION_MARGIN
	outline = resample( outline, width / ppi )
	plen = profile_lengths( profile )
	assert plen[-1] * ppi <= y1 - y0 - 2 * REGION_MARGIN, "a %.3f\" wall does not fit region %s" % ( plen[-1], region )
	runs = []
	run = 0.0
	n = len( outline )
	for i in range( n ):
		length = np.linalg.norm( outline.p[( i + 1 ) % n] - outline.p[i] ) * ppi
		if run + length > width + 1e-6:
			run = 0.0
		runs.append( ( run, run + length ) )
		run += length

	def uvf( i, end, k, p ):
		return px_uv( x0 + REGION_MARGIN + runs[i][end], y0 + REGION_MARGIN + ( plen[-1] - plen[k] ) * ppi )
	sweep_mapped( part.mesh, L.BODY_MATERIAL, group, outline, profile, uvf )
	part.mark( region )


def straight_wall( part, group, pts, z0, z1, region = "plastic" ):
	"""An upright wall round a counterclockwise polygon, facing out."""
	wall( part, group, polygon_outline( pts ), ( ( 0.0, z0 ), ( 0.0, z1 ) ), region )


def cross( o, a, b ):
	return ( a[0] - o[0] ) * ( b[1] - o[1] ) - ( a[1] - o[1] ) * ( b[0] - o[0] )


def segments_cross( p, q, a, b ):
	"""Whether segments p-q and a-b cross, touching ends not counted."""
	d1, d2 = cross( a, b, p ), cross( a, b, q )
	d3, d4 = cross( p, q, a ), cross( p, q, b )
	return ( ( d1 > 1e-12 and d2 < -1e-12 ) or ( d1 < -1e-12 and d2 > 1e-12 ) ) and ( ( d3 > 1e-12 and d4 < -1e-12 ) or ( d3 < -1e-12 and d4 > 1e-12 ) )


def area2( pts ):
	p = np.array( pts, dtype = float )
	return float( np.sum( p[:, 0] * np.roll( p[:, 1], -1 ) - np.roll( p[:, 0], -1 ) * p[:, 1] ) )


def bridge( outer, hole ):
	"""One polygon for mk.triangulate: outer (counterclockwise) with hole cut out of it,
	the two joined by a cut from the hole's rightmost point to the nearest outer point
	it can see."""
	outer = list( outer ) if area2( outer ) > 0 else list( outer )[::-1]
	hole = list( hole ) if area2( hole ) < 0 else list( hole )[::-1]
	m = max( range( len( hole ) ), key = lambda i: ( hole[i][0], hole[i][1] ) )
	start = hole[m]
	edges = [ ( outer[i], outer[( i + 1 ) % len( outer )] ) for i in range( len( outer ) ) ]
	edges += [ ( hole[i], hole[( i + 1 ) % len( hole )] ) for i in range( len( hole ) ) ]
	for i in sorted( range( len( outer ) ), key = lambda i: math.dist( start, outer[i] ) ):
		if not any( segments_cross( start, outer[i], a, b ) for a, b in edges ):
			return outer[:i + 1] + hole[m:] + hole[:m + 1] + outer[i:]
	sys.exit( "no cut joins the hole to its outline" )


def on_segment( p, a, b ):
	"""Whether p lies on segment a-b, its ends not counted."""
	if abs( cross( a, b, p ) ) > 1e-9:
		return False
	t = ( p[0] - a[0] ) * ( b[0] - a[0] ) + ( p[1] - a[1] ) * ( b[1] - a[1] )
	return 1e-9 < t < ( b[0] - a[0] ) ** 2 + ( b[1] - a[1] ) ** 2 - 1e-9


def in_corner( before, corner, after, p ):
	"""Whether p is on the inner side of a counterclockwise polygon's corner, between
	its two sides and on neither's line."""
	a, b = cross( before, corner, p ), cross( corner, after, p )
	if cross( before, corner, after ) > 1e-12:
		return a > 1e-12 and b > 1e-12
	return ( a > 1e-12 or b > 1e-12 ) and abs( a ) > 1e-12 and abs( b ) > 1e-12


def ring_edges( pts ):
	return [ ( pts[i], pts[( i + 1 ) % len( pts )] ) for i in range( len( pts ) ) ]


def bridge_all( outer, holes ):
	"""One counterclockwise polygon: outer with every hole cut out of it, each joined in
	by a cut from its rightmost point to the nearest point of the polygon so far that it
	can see: the cut crosses no edge, touches no other point, and comes into its end
	point between that point's two sides (a point an earlier cut ended on is in the
	polygon more than once, each time with other sides)."""
	poly = [ tuple( map( float, p ) ) for p in ( outer if area2( outer ) > 0 else list( outer )[::-1] ) ]
	holes = [ [ tuple( map( float, p ) ) for p in ( h if area2( h ) < 0 else list( h )[::-1] ) ] for h in holes ]
	holes.sort( key = lambda h: -max( p[0] for p in h ) )
	for n, hole in enumerate( holes ):
		m = max( range( len( hole ) ), key = lambda i: ( hole[i][0], hole[i][1] ) )
		start = hole[m]
		edges = ring_edges( poly ) + [ e for h in holes[n:] for e in ring_edges( h ) ]
		others = [ p for ring in [ poly ] + holes[n:] for p in ring ]
		for i in sorted( range( len( poly ) ), key = lambda i: math.dist( start, poly[i] ) ):
			end = poly[i]
			if not in_corner( poly[i - 1], end, poly[( i + 1 ) % len( poly )], start ):
				continue
			if any( segments_cross( start, end, a, b ) for a, b in edges ) or any( on_segment( p, start, end ) for p in others ):
				continue
			poly = poly[:i + 1] + hole[m:] + hole[:m + 1] + poly[i:]
			break
		else:
			sys.exit( "no cut joins a hole to its outline" )
	return poly


def ear_clip( pts ):
	"""Index triples (counterclockwise) covering the counterclockwise polygon pts, which
	may touch itself along cuts (bridge_all). Takes the first ear it finds, going on
	round the polygon from the last, so it stays quick on a few hundred points."""
	idx = [ i for k, i in enumerate( range( len( pts ) ) ) if pts[i] != pts[i - 1] ]
	out = []
	k = 0
	while len( idx ) > 3:
		n = len( idx )
		for step in range( n ):
			j = ( k + step ) % n
			i0, i1, i2 = idx[j - 1], idx[j], idx[( j + 1 ) % n]
			a, b, c = pts[i0], pts[i1], pts[i2]
			if cross( a, b, c ) <= 1e-12:
				continue
			for m in idx:
				p = pts[m]
				if p == a or p == b or p == c:
					continue
				if cross( a, b, p ) >= -1e-12 and cross( b, c, p ) >= -1e-12 and cross( c, a, p ) >= -1e-12:
					break
			else:
				out.append( ( i0, i1, i2 ) )
				del idx[j]
				k = j
				break
		else:
			# No ear left: only a point in line with its neighbours may go
			flat = [ j for j in range( n ) if abs( cross( pts[idx[j - 1]], pts[idx[j]], pts[idx[( j + 1 ) % n]] ) ) <= 1e-12 ]
			assert flat, "a holed face cannot be triangulated"
			del idx[flat[0]]
	out.append( tuple( idx ) )
	return out


def inside( p, ring ):
	"""Whether p is inside the polygon ring (even-odd)."""
	hit = False
	for ( ax, ay ), ( bx, by ) in ring_edges( ring ):
		if ( ay > p[1] ) != ( by > p[1] ) and p[0] < ax + ( p[1] - ay ) * ( bx - ax ) / ( by - ay ):
			hit = not hit
	return hit


def fill_holed( part, group, outer, holes, z, uv, region ):
	"""A flat face at height z facing up: outer with the holes cut out of it. Checks
	the triangles tile exactly that area: each one counterclockwise, its middle inside
	the outline and outside every hole, no side of it crossing a side of either, and
	their areas adding up."""
	outer = [ tuple( map( float, p ) ) for p in outer ]
	holes = [ [ tuple( map( float, p ) ) for p in h ] for h in holes ]
	poly = bridge_all( outer, holes )
	edges = [ e for ring in [ outer ] + holes for e in ring_edges( ring ) ]
	got = 0.0
	for tri in ear_clip( poly ):
		a, b, c = ( poly[i] for i in tri )
		area = cross( a, b, c ) / 2
		assert area > 0, "a holed face has a triangle turned over"
		mid = ( ( a[0] + b[0] + c[0] ) / 3, ( a[1] + b[1] + c[1] ) / 3 )
		assert inside( mid, outer ) and not any( inside( mid, h ) for h in holes ), "a holed face has a triangle outside it"
		lo = ( min( a[0], b[0], c[0] ), min( a[1], b[1], c[1] ) )
		hi = ( max( a[0], b[0], c[0] ), max( a[1], b[1], c[1] ) )
		for p, q in edges:
			if max( p[0], q[0] ) < lo[0] or min( p[0], q[0] ) > hi[0] or max( p[1], q[1] ) < lo[1] or min( p[1], q[1] ) > hi[1]:
				continue
			assert not any( segments_cross( s, t, p, q ) for s, t in ( ( a, b ), ( b, c ), ( c, a ) ) ), "a holed face has a triangle across an edge"
		got += area
		part.mesh.tri( L.BODY_MATERIAL, group, [ ( *p, z ) for p in ( a, b, c ) ], [ uv( *p ) for p in ( a, b, c ) ] )
	want = ( abs( area2( outer ) ) - sum( abs( area2( h ) ) for h in holes ) ) / 2
	assert abs( got - want ) < 1e-6 * want, "a holed face's triangles cover %.5f sq in, not %.5f" % ( got, want )
	part.mark( region )


def quad_mapped( part, mat, group, pts, uvs, region, bone = 0 ):
	part.mesh.quad( mat, group, pts, uvs, bone )
	part.mark( region )


# ---------------------------------------------------------------------------
# The body
# ---------------------------------------------------------------------------

def upper_housing( part ):
	"""The upper housing's wall (with the seam at its foot and its rounded top edge) and
	the face, with the slide panel, every keycap's cutout and every LED's hole cut out
	of it."""
	outline = rrect( 0.0, 0.0, *UPPER, CORNER_STEPS )
	profile = [ ( SEAM[0], FLANGE_TOP ), ( SEAM[0], FLANGE_TOP + SEAM[1] ), ( 0.0, FLANGE_TOP + SEAM[1] + SEAM[0] ) ]
	for k in range( TOP_ROUND_STEPS + 1 ):
		a = math.radians( 90.0 * k / TOP_ROUND_STEPS )
		profile.append( ( TOP_ROUND * ( 1 - math.cos( a ) ), FACE_Z - TOP_ROUND + TOP_ROUND * math.sin( a ) ) )
	wall( part, part.mesh.group( 40 ), outline, profile )
	holes = [ points( panel_outline() ) ]
	holes += [ key_cutout( x, y ) for x, y in L.buttons() ]
	holes += [ led_ring( x, y, LED_GAP ) for _, x, y, on_panel in L.leds() if not on_panel ]
	fill_holed( part, part.mesh.group( 1 ), points( outline, TOP_ROUND ), holes, FACE_Z, face_uv, "face" )
	for _, x, y, on_panel in L.leds():
		led( part, x, y, FLOOR_Z if on_panel else FACE_Z )


def flange( part ):
	outline = rrect( 0.0, 0.0, *FLANGE, CORNER_STEPS )
	wall( part, part.mesh.group( 60 ), outline, FLANGE_PROFILE )
	# Its underside, from the lower housing out to the lower ridge
	inner = points( rrect( 0.0, 0.0, *LOWER, CORNER_STEPS ) )
	outer = points( outline, FLANGE_PROFILE[0][0] )
	assert len( inner ) == len( outer )
	uv = fit_uv( "plastic", ( -FLANGE[0] / 2, -FLANGE[1] / 2 ), ( FLANGE[0] / 2, FLANGE[1] / 2 ) )
	g = part.mesh.group( 1 )
	z = FLANGE_PROFILE[0][1]
	for i in range( len( inner ) ):
		j = ( i + 1 ) % len( inner )
		pts = ( ( *inner[i], z ), ( *inner[j], z ), ( *outer[j], z ), ( *outer[i], z ) )
		part.mesh.quad( L.BODY_MATERIAL, g, pts, [ uv( *p ) for p in pts ] )
	part.mark( "plastic" )


def notched( pts, y0 ):
	"""A rounded rectangle's points with the notch cut into its -y side, at y0."""
	half, depth = NOTCH[0] / 2, NOTCH[1]
	for i in range( len( pts ) ):
		a, b = pts[i], pts[( i + 1 ) % len( pts )]
		if abs( a[1] - y0 ) < 1e-9 and abs( b[1] - y0 ) < 1e-9 and a[0] < -half and b[0] > half:
			return pts[:i + 1] + [ ( -half, y0 ), ( -half, y0 + depth ), ( half, y0 + depth ), ( half, y0 ) ] + pts[i + 1:]
	sys.exit( "no straight -y side to cut the notch into" )


def end_step( lower, foot ):
	"""The downward face where the lower housing's +x end steps in to its foot band:
	between the two outlines, beyond where the band's corner starts."""
	xs = ( LOWER[0] / 2 - FOOT_INSET ) - LOWER[2]      # where the band's corner starts
	y0, y1 = -LOWER[1] / 2, LOWER[1] / 2

	def end( pts ):
		# The points round the +x end, counterclockwise from the -y side: the lists start
		# at the +x+y corner, so turn them to start where the -y side's corner does
		pts = [ p for p in pts if p[0] > xs + 1e-9 ]
		k = [ i for i in range( len( pts ) ) if pts[i][1] < 0 and pts[i - 1][1] > 0 ]
		assert len( k ) == 1, "cannot find where the end starts"
		return pts[k[0]:] + pts[:k[0]]
	return [ ( xs, y0 ) ] + end( lower ) + [ ( xs, y1 ) ] + end( foot )[::-1]


def lower_housing( part ):
	y0 = -LOWER[1] / 2
	lower = points( rrect( 0.0, 0.0, *LOWER, CORNER_STEPS ) )
	foot_w = LOWER[0] - 2 * FOOT_INSET
	foot = points( rrect( 0.0, 0.0, foot_w, LOWER[1], LOWER[2], CORNER_STEPS ) )
	g = part.mesh.group( 35 )
	straight_wall( part, g, lower, NOTCH_TOP, FLANGE_PROFILE[0][1] )
	straight_wall( part, g, notched( lower, y0 ), FOOT_TOP, NOTCH_TOP )
	straight_wall( part, g, notched( foot, y0 ), LOWER_BOTTOM, FOOT_TOP )
	# The faces looking down: the bottom, the steps at the ends, the notch's ceiling
	flat = part.mesh.group( 1 )
	uv = fit_uv( "plastic", ( -LOWER[0] / 2, -LOWER[1] / 2 ), ( LOWER[0] / 2, LOWER[1] / 2 ) )
	mk.fill( part.mesh, L.BODY_MATERIAL, flat, notched( foot, y0 ), LOWER_BOTTOM, False, uv )
	step = end_step( lower, foot )
	mk.fill( part.mesh, L.BODY_MATERIAL, flat, step, FOOT_TOP, False, uv )
	mk.fill( part.mesh, L.BODY_MATERIAL, flat, [ ( -x, y ) for x, y in step[::-1] ], FOOT_TOP, False, uv )
	half = NOTCH[0] / 2
	mk.fill( part.mesh, L.BODY_MATERIAL, flat, [ ( -half, y0 ), ( half, y0 ), ( half, y0 + NOTCH[1] ), ( -half, y0 + NOTCH[1] ) ], NOTCH_TOP, False, uv )
	part.mark( "plastic" )


def panel_outline():
	x0, x1, y0, y1 = L.PANEL
	return mk.rounded_rect( x0, x1, y0, y1, [ L.PANEL_RADIUS ] * 4, [ CORNER_STEPS ] * 4 )


def slot_outline():
	( cx, cy ), ( w, h ) = L.SLOT_CENTER, L.SLOT_SIZE
	return mk.rounded_rect( cx - w / 2, cx + w / 2, cy - h / 2, cy + h / 2, [ 0.0 ] * 4, [ 1 ] * 4 )


def led_ring( x, y, grow = 0.0, scale = 1.0 ):
	"""An LED's outline (grown by grow, then scaled about its centre), counterclockwise."""
	r = ( L.LED_DIAMETER / 2 + grow ) * scale
	return [ ( x + r * px, y + r * py ) for px, py in mk.circle( 1.0, LED_SIDES ) ]


def led( part, x, y, surface ):
	"""An LED in the surface at height surface: its hole, dark, closing onto the cylinder
	as it drops, and the cylinder standing out of it. The cylinder's end is mapped
	straight down like the face (the body sheet paints it); its side takes the painted
	LED's rim."""
	low, top = surface - LED_WELL, surface + LED_RISE
	mouth, ring = led_ring( x, y, LED_GAP ), led_ring( x, y )
	foot_uv, top_uv = ( [ face_uv( *p ) for p in led_ring( x, y, 0.0, f ) ] for f in LED_SIDE_UV )
	hole, side = part.mesh.group( 60 ), part.mesh.group( 60 )
	for i in range( LED_SIDES ):
		j = ( i + 1 ) % LED_SIDES
		# The hole's wall, facing in and up
		quad_mapped( part, L.BODY_MATERIAL, hole, ( ( *ring[j], low ), ( *ring[i], low ), ( *mouth[i], surface ), ( *mouth[j], surface ) ),
			( region_uv( "dark", 0, 1 ), region_uv( "dark", 1, 1 ), region_uv( "dark", 1, 0 ), region_uv( "dark", 0, 0 ) ), "dark" )
		quad_mapped( part, L.BODY_MATERIAL, side, ( ( *ring[i], low ), ( *ring[j], low ), ( *ring[j], top ), ( *ring[i], top ) ),
			( foot_uv[i], foot_uv[j], top_uv[j], top_uv[i] ), "face" )
	mk.fill( part.mesh, L.BODY_MATERIAL, part.mesh.group( 1 ), ring, top, True, face_uv )
	part.mark( "face" )


def slide_panel( part ):
	"""The raised border round the panel and the panel's surface (both mapped straight
	down, like the face), the slot through it and the screws beside the slot."""
	assert FLOOR_Z == FACE_Z
	panel = panel_outline()
	width, height = BORDER
	section = ( ( 0.0, FACE_Z ), ( BORDER_SLOPE, FACE_Z + height ), ( width - BORDER_SLOPE, FACE_Z + height ), ( width, FACE_Z ) )
	mk.sweep( part.mesh, L.BODY_MATERIAL, part.mesh.group( 30 ), panel, section, point_uv = face_uv )
	part.mark( "face" )
	slot = slot_outline()
	holes = [ points( slot ) ] + [ led_ring( x, y, LED_GAP ) for _, x, y, on_panel in L.leds() if on_panel ]
	fill_holed( part, part.mesh.group( 1 ), points( panel, width ), holes, FLOOR_Z, face_uv, "face" )
	# The slot: its walls (facing in) and its floor
	perimeter = slot.s[-1]
	mk.sweep( part.mesh, L.BODY_MATERIAL, part.mesh.group( 1 ), slot, ( ( 0.0, FLOOR_Z ), ( 0.0, SLOT_FLOOR ) ),
		uv = lambda s, t: region_uv( "slot", s / perimeter, t / SLOT_DEPTH ) )
	( cx, cy ), ( w, h ) = L.SLOT_CENTER, L.SLOT_SIZE
	mk.fill( part.mesh, L.BODY_MATERIAL, part.mesh.group( 1 ), points( slot ), SLOT_FLOOR, True,
		fit_uv( "slot", ( cx - w / 2, cy - h / 2 ), ( cx + w / 2, cy + h / 2 ) ) )
	part.mark( "slot" )
	# The screws' pan heads, each mapped straight down: the region spans its diameter
	r = L.SCREW_DIAMETER / 2
	for sx, sy in L.SCREWS:
		loops = [ [ ( sx + x, sy + y, FLOOR_Z + z ) for x, y in mk.circle( rr, SCREW_SIDES ) ] for rr, z in SCREW_PROFILE ]
		uv = fit_uv( "screw", ( sx - r, sy - r ), ( sx + r, sy + r ) )
		g = part.mesh.group( 50 )
		for k in range( len( loops ) - 1 ):
			for i in range( SCREW_SIDES ):
				j = ( i + 1 ) % SCREW_SIDES
				pts = ( loops[k][i], loops[k][j], loops[k + 1][j], loops[k + 1][i] )
				part.mesh.quad( L.BODY_MATERIAL, g, pts, [ uv( *p ) for p in pts ] )
		mk.cap( part.mesh, L.BODY_MATERIAL, g, loops[-1], uv = lambda i, p, top = loops[-1], uv = uv: uv( *top[i] ) )
		part.mark( "screw" )


# ---------------------------------------------------------------------------
# Keycaps and stickers
# ---------------------------------------------------------------------------

def key_outline( x, y, grow = 0.0 ):
	"""A cap's outline, grown by grow each way (its corners no rounder for it)."""
	return rrect( x, y, L.KEY_SIZE[0] + 2 * grow, L.KEY_SIZE[1] + 2 * grow, L.KEY_RADIUS, KEY_CORNER_STEPS )


def pocket_corners( x, y, inset = 0.0 ):
	"""A cap's pocket (its sticker's outline), in by inset, counterclockwise from above."""
	w, h = L.STICKER_SIZE[0] - 2 * inset, L.STICKER_SIZE[1] - 2 * inset
	return ( ( x - w / 2, y - h / 2 ), ( x + w / 2, y - h / 2 ), ( x + w / 2, y + h / 2 ), ( x - w / 2, y + h / 2 ) )


def key_cutout( x, y ):
	"""A cap's cutout in the face, its corners rounded, counterclockwise from above."""
	pts = points( rrect( x, y, L.KEY_SIZE[0] + 2 * KEY_GAP, L.KEY_SIZE[1] + 2 * KEY_GAP, KEY_CUTOUT_RADIUS, KEY_CORNER_STEPS ) )
	return pts if area2( pts ) > 0 else pts[::-1]


def key_well( part, x, y ):
	"""A cap's cutout below the face: its walls and, round the cap, its floor. Dark."""
	outline = key_cutout( x, y )
	low = FACE_Z - KEY_WELL
	walls = part.mesh.group( 50 )
	for i in range( len( outline ) ):
		( ax, ay ), ( bx, by ) = outline[i], outline[( i + 1 ) % len( outline )]
		# Facing into the cutout
		quad_mapped( part, L.BODY_MATERIAL, walls, ( ( bx, by, low ), ( ax, ay, low ), ( ax, ay, FACE_Z ), ( bx, by, FACE_Z ) ),
			( region_uv( "dark", 0, 1 ), region_uv( "dark", 1, 1 ), region_uv( "dark", 1, 0 ), region_uv( "dark", 0, 0 ) ), "dark" )
	w, h = L.KEY_SIZE[0] / 2 + KEY_GAP, L.KEY_SIZE[1] / 2 + KEY_GAP
	fill_holed( part, part.mesh.group( 1 ), outline, [ points( key_outline( x, y ) ) ], low, fit_uv( "dark", ( x - w, y - h ), ( x + w, y + h ) ), "dark" )


def keycap( part, x, y ):
	"""A cap's wall, from its cutout's floor up (and its top edge's bevel), mapped into
	keycap_side, and its top, the whole cap over keycap_top: the rim round the pocket,
	the pocket's floor, and the pocket's walls (keycap_side again, its top row at the
	cap's top)."""
	outline = key_outline( x, y )
	profile = ( ( 0.0, FACE_Z - KEY_WELL ), ( 0.0, KEY_TOP - KEY_BEVEL ), ( KEY_BEVEL, KEY_TOP ) )
	plen = profile_lengths( profile )
	x0, y0, x1, y1 = L.BODY_REGIONS["keycap_side"]
	n = len( outline )

	def uvf( i, end, k, p ):
		# u along the side, the region's middle at the side's middle; v down the region
		# from the cap's top to the cutout's floor
		nrm = outline.n[i] + outline.n[( i + 1 ) % n]
		along = p[1] - y if abs( nrm[0] ) >= abs( nrm[1] ) else p[0] - x
		return px_uv( ( x0 + x1 ) / 2 + along * L.KEYCAP_PPI, y0 + 1 + ( 1 - plen[k] / plen[-1] ) * ( y1 - y0 - 2 ) )
	sweep_mapped( part.mesh, L.BODY_MATERIAL, part.mesh.group( 35 ), outline, profile, uvf )
	part.mark( "keycap_side" )
	w, h = L.KEY_SIZE
	tx0, ty0, tx1, ty1 = L.BODY_REGIONS["keycap_top"]
	top_uv = lambda px, py, *_: px_uv( tx0 + ( ( px - x ) / w + 0.5 ) * ( tx1 - tx0 ), ty0 + ( 0.5 - ( py - y ) / h ) * ( ty1 - ty0 ) )
	corners = pocket_corners( x, y )
	fill_holed( part, part.mesh.group( 1 ), points( outline, KEY_BEVEL ), [ corners ], KEY_TOP, top_uv, "keycap_top" )
	quad_mapped( part, L.BODY_MATERIAL, part.mesh.group( 1 ), [ ( *c, POCKET_FLOOR ) for c in corners ], [ top_uv( *c ) for c in corners ], "keycap_top" )
	g = part.mesh.group( 1 )
	for i in range( 4 ):
		( ax, ay ), ( bx, by ) = corners[i], corners[( i + 1 ) % 4]
		ua, ub = ( ( x0 + x1 ) / 2 + ( ( p[0] - x ) if ay == by else ( p[1] - y ) ) * L.KEYCAP_PPI for p in ( ( ax, ay ), ( bx, by ) ) )
		va, vb = y0 + POCKET_DEPTH * L.KEYCAP_PPI, y0
		# Facing into the pocket
		quad_mapped( part, L.BODY_MATERIAL, g, ( ( bx, by, POCKET_FLOOR ), ( ax, ay, POCKET_FLOOR ), ( ax, ay, KEY_TOP ), ( bx, by, KEY_TOP ) ),
			( px_uv( ub, va ), px_uv( ua, va ), px_uv( ua, vb ), px_uv( ub, vb ) ), "keycap_side" )


def sticker( part, n, x, y ):
	"""Button n's sticker: one quad in the material sticker_NN, in its cap's pocket a
	little below the cap's top, mapped 0 to 1 across it (the texture's top at the
	sticker's top edge)."""
	quad_mapped( part, L.sticker_material( n ), part.mesh.group( 1 ), [ ( *c, STICKER_Z ) for c in pocket_corners( x, y ) ],
		( ( 0, 0 ), ( 1, 0 ), ( 1, 1 ), ( 0, 1 ) ), "sticker" )


# ---------------------------------------------------------------------------
# The lever
# ---------------------------------------------------------------------------

def lever_mesh():
	"""The tab and the knob in the lever's own frame (the pivot at the origin, upright
	along +z, +x toward position 3)."""
	part = Part()
	# The tab: each face over the whole metal region, its outer end at the top
	tx, ty = TAB[0] / 2, TAB[1] / 2
	z0, z1 = -TAB_ROOT, KNOB_INNER + TAB_INTO_KNOB
	g = part.mesh.group( 1 )
	ring = ( ( tx, -ty ), ( tx, ty ), ( -tx, ty ), ( -tx, -ty ) )
	for i in range( 4 ):
		( ax, ay ), ( bx, by ) = ring[i], ring[( i + 1 ) % 4]
		quad_mapped( part, L.BODY_MATERIAL, g, ( ( ax, ay, z0 ), ( bx, by, z0 ), ( bx, by, z1 ), ( ax, ay, z1 ) ),
			( region_uv( "metal", 0, 1 ), region_uv( "metal", 1, 1 ), region_uv( "metal", 1, 0 ), region_uv( "metal", 0, 0 ) ), "metal" )
	mk.fill( part.mesh, L.BODY_MATERIAL, g, ring, z0, False, lambda x, y: region_uv( "metal", 0.5 + x / TAB[1], 0.5 + y / TAB[1] ) )
	part.mark( "metal" )
	# The knob: its section swept across in y. Each side of the section is ( kind, points ),
	# the points running counterclockwise seen from -y (x right, z up).
	hy = KNOB_Y / 2
	flat = part.mesh.group( 1 )
	for kind, pts in knob_section():
		g = part.mesh.group( 40 ) if kind == "flank" else flat
		if kind == "flank":
			# Down knob_side by the distance along the flank from the ridge
			run = np.concatenate( ( [ 0.0 ], np.cumsum( [ math.dist( a, b ) for a, b in zip( pts, pts[1:] ) ] ) ) )
			top = pts[0][1] > pts[-1][1]
			rows = [ KNOB_FOOT_ROWS * ( r if top else run[-1] - r ) / run[-1] for r in run ]
		for k, ( ( ax, az ), ( bx, bz ) ) in enumerate( zip( pts, pts[1:] ) ):
			if kind == "flank":
				region, fa, fb = "knob_side", rows[k], rows[k + 1]
			elif kind == "edge":
				region, ( fa, fb ) = "knob_side", ( ( 1.0, KNOB_FOOT_ROWS ) if az < bz else ( KNOB_FOOT_ROWS, 1.0 ) )
			elif kind == "ridge":
				# Region x is design y, region down is +x (the line runs in y)
				region, fa, fb = "knob_end", 0.5 + ax / KNOB_END_SPAN, 0.5 + bx / KNOB_END_SPAN
			else:
				# The underside, facing the panel: unseen
				region, fa, fb = "dark", 0.5 + ax / KNOB_FOOT, 0.5 + bx / KNOB_FOOT
			quad_mapped( part, L.BODY_MATERIAL, g, ( ( ax, -hy, az ), ( ax, hy, az ), ( bx, hy, bz ), ( bx, -hy, bz ) ),
				( region_uv( region, 0, fa ), region_uv( region, 1, fa ), region_uv( region, 1, fb ), region_uv( region, 0, fb ) ), region )
	# Its two ends: the whole section over the plain part of knob_end
	outline = [ p for _, pts in knob_section() for p in pts[:-1] ]
	f0, f1 = KNOB_PLAIN
	end_uv = lambda x, z: region_uv( "knob_end", 0.5 + x / ( KNOB_FOOT / 0.8 ), f0 + ( f1 - f0 ) * ( KNOB_OUTER - z ) / KNOB_LENGTH )
	mk.fill_plane( part.mesh, L.BODY_MATERIAL, flat, [ ( x, -z ) for x, z in outline ], mk.translate( 0, hy, 0 ) @ mk.rotate_x( -90 ), lambda x, y: end_uv( x, -y ) )
	mk.fill_plane( part.mesh, L.BODY_MATERIAL, flat, outline, mk.translate( 0, -hy, 0 ) @ mk.rotate_x( 90 ), end_uv )
	part.mark( "knob_end" )
	return part


def knob_section():
	"""The knob's section in the lever's frame, ( x along the travel, z out along the
	lever ): its sides in order counterclockwise, each ( kind, points ), every side
	starting where the last ended."""
	ridge, foot = KNOB_RIDGE / 2, KNOB_FOOT / 2
	shoulder = KNOB_OUTER - KNOB_RIDGE_BEVEL
	heel = KNOB_INNER + KNOB_FOOT_EDGE
	# A flank, from the ridge down to the foot: upright at the ridge, sweeping out
	flank = [ ( ridge + ( foot - ridge ) * ( k / KNOB_FLANK_STEPS ) ** KNOB_FLANK_POWER, shoulder + ( heel - shoulder ) * k / KNOB_FLANK_STEPS ) for k in range( KNOB_FLANK_STEPS + 1 ) ]
	mirror = lambda pts: [ ( -x, z ) for x, z in pts ]
	top = [ ( ridge, shoulder ), ( ridge - KNOB_RIDGE_BEVEL, KNOB_OUTER ), ( -( ridge - KNOB_RIDGE_BEVEL ), KNOB_OUTER ), ( -ridge, shoulder ) ]
	return (
		( "under", [ ( -foot, KNOB_INNER ), ( foot, KNOB_INNER ) ] ),
		( "edge", [ ( foot, KNOB_INNER ), ( foot, heel ) ] ),
		( "flank", flank[::-1] ),
		( "ridge", top ),
		( "flank", mirror( flank ) ),
		( "edge", [ ( -foot, heel ), ( -foot, KNOB_INNER ) ] ),
	)


def rotation_y( degrees ):
	return mk.rotate_y( degrees )[:3, :3]


def screw_height( r ):
	"""How far a screw's head stands above the floor, r from its centre (None past its edge)."""
	if r > SCREW_PROFILE[0][0]:
		return None
	for ( ra, za ), ( rb, zb ) in zip( SCREW_PROFILE[1:], SCREW_PROFILE[2:] ):
		if rb <= r <= ra:
			return za + ( zb - za ) * ( ra - r ) / ( ra - rb )
	return SCREW_PROFILE[-1][1]     # inside the dome's flat top


def check_knob_over_screws():
	"""At every detent, the knob's surface (sampled across each triangle) clears both
	screws' heads."""
	n = CLEARANCE_SAMPLES
	weights = [ ( a / n, b / n, ( n - a - b ) / n ) for a in range( n + 1 ) for b in range( n + 1 - a ) ]
	part = lever_mesh()
	for degrees in DETENTS:
		tilt = rotation_y( degrees )
		for t, tag in zip( part.mesh.tris, part.tags ):
			if tag == "metal":
				continue
			corners = [ np.asarray( p ) @ tilt.T + PIVOT for p in t[3] ]
			for wa, wb, wc in weights:
				q = wa * corners[0] + wb * corners[1] + wc * corners[2]
				for sx, sy in L.SCREWS:
					head = screw_height( math.hypot( q[0] - sx, q[1] - sy ) )
					if head is not None:
						gap = q[2] - FLOOR_Z - head
						assert gap >= SCREW_CLEARANCE, "the knob comes within %.3f\" of the screw at %s at %g degrees" % ( gap, ( sx, sy ), degrees )


def check_lever():
	"""The knob clears the panel's floor at both ends of travel, and the tab stays
	inside the slot where it passes through the floor."""
	check_knob_over_screws()
	( cx, cy ), ( w, h ) = L.SLOT_CENTER, L.SLOT_SIZE
	for degrees in ( DETENTS[0], DETENTS[-1] ):
		tilt = rotation_y( degrees )
		part = lever_mesh()
		knob = [ p @ tilt.T + PIVOT for t, tag in zip( part.mesh.tris, part.tags ) if tag != "metal" for p in t[3] ]
		low = min( p[2] for p in knob )
		assert low >= FLOOR_Z + KNOB_CLEARANCE, "the knob comes within %.3f\" of the floor at %g degrees" % ( low - FLOOR_Z, degrees )
		# Where the tab crosses the floor's level, its section must lie inside the slot
		for t, tag in zip( part.mesh.tris, part.tags ):
			if tag != "metal":
				continue
			for p in t[3]:
				q = p @ tilt.T + PIVOT
				if q[2] <= FLOOR_Z + 1e-9:
					assert abs( q[0] - cx ) < w / 2 and abs( q[1] - cy ) < h / 2, "the tab leaves the slot at %g degrees" % degrees
		# The tab's sides cross the floor's level within the slot's length
		reach = ( PIVOT_DROP ) * math.tan( math.radians( abs( degrees ) ) ) + TAB[0] / 2 / math.cos( math.radians( degrees ) )
		assert reach < w / 2, "the tab hits the slot's end at %g degrees" % degrees


# ---------------------------------------------------------------------------
# The models
# ---------------------------------------------------------------------------

def body_part():
	part = Part()
	upper_housing( part )
	flange( part )
	lower_housing( part )
	slide_panel( part )
	for x, y in L.buttons():
		key_well( part, x, y )
		keycap( part, x, y )
	lever = lever_mesh()
	lever.mesh.set_bone( 1 )
	moved = Part()
	moved.mesh.add( lever.mesh, mk.translate( *PIVOT ) )
	moved.tags = lever.tags
	part.add( moved )
	for n, ( x, y ) in enumerate( L.buttons(), 1 ):
		sticker( part, n, x, y )
	return part


def check_uvs( part ):
	"""Every body triangle's UVs lie inside the region it was mapped to; every sticker's
	inside its cell."""
	bad = []
	for t, tag in zip( part.mesh.tris, part.tags ):
		uv = t[4]
		if tag == "sticker":
			ok = np.all( uv >= -1e-9 ) and np.all( uv <= 1 + 1e-9 )
		else:
			x0, y0, x1, y1 = L.FACE_RECT if tag == "face" else L.BODY_REGIONS[tag]
			px, py = uv[:, 0] * L.BODY_SIZE, ( 1 - uv[:, 1] ) * L.BODY_SIZE
			ok = np.all( px >= x0 - 1e-6 ) and np.all( px <= x1 + 1e-6 ) and np.all( py >= y0 - 1e-6 ) and np.all( py <= y1 + 1e-6 )
		if not ok:
			bad.append( ( tag, uv.tolist() ) )
	assert not bad, "%d triangles map outside their region, first: %s" % ( len( bad ), bad[0] )
	assert len( part.tags ) == len( part.mesh.tris )


def material_order( mesh ):
	"""The order studiomdl numbers the materials in: first use. Triangles are sorted so
	it is body, then sticker_01 to sticker_18."""
	want = [ L.BODY_MATERIAL ] + [ L.sticker_material( n ) for n in range( 1, L.BUTTON_COUNT + 1 ) ]
	rank = { m: i for i, m in enumerate( want ) }
	stray = { t[0] for t in mesh.tris } - set( want )
	assert not stray, "materials outside the list: %s" % stray
	mesh.tris.sort( key = lambda t: rank[t[0]] )
	got = []
	for t in mesh.tris:
		if t[0] not in got:
			got.append( t[0] )
	assert got == want, "material order %s" % got
	return got


def collision_mesh():
	m = mk.Mesh()
	g = m.group( 1 )
	mk.box( m, L.BODY_MATERIAL, g, ( -FLANGE[0] / 2, -FLANGE[1] / 2, LOWER_BOTTOM ), ( FLANGE[0] / 2, FLANGE[1] / 2, KEY_TOP ) )
	return m


def lit_px_uv( px, py ):
	return ( px / L.LIT_SIZE[0], 1.0 - py / L.LIT_SIZE[1] )


def led_light( x, y, surface ):
	"""A lit LED: its cylinder's end, LIFT above it, and its side down to just under its
	surface, LED_LIT_GROW outside it. The end spans the lit texture's LED; the side
	takes its rim."""
	m = mk.Mesh()
	cx, cy, r = L.LIT_LED
	low, top = surface - LIT_SINK, surface + LED_RISE + LIFT
	ring = led_ring( x, y, LED_LIT_GROW )
	radius = L.LED_DIAMETER / 2 + LED_LIT_GROW
	uv = lambda px, py, f = 1.0: lit_px_uv( cx + ( px - x ) / radius * f * r, cy - ( py - y ) / radius * f * r )
	foot, rim = LED_LIT_SIDE_UV
	g = m.group( 60 )
	for i in range( LED_SIDES ):
		a, b = ring[i], ring[( i + 1 ) % LED_SIDES]
		m.quad( L.LIGHT_LED, g, ( ( *a, low ), ( *b, low ), ( *b, top ), ( *a, top ) ), ( uv( *a, foot ), uv( *b, foot ), uv( *b, rim ), uv( *a, rim ) ) )
	mk.fill( m, L.LIGHT_LED, m.group( 1 ), ring, top, True, uv )
	return m


def legend_light( x, y ):
	"""A sticker's lit design: the sticker's quad again, just above it, mapped as it is."""
	m = mk.Mesh()
	m.quad( L.LIGHT_LEGEND, m.group( 1 ), [ ( *c, STICKER_Z + LEGEND_LIFT ) for c in pocket_corners( x, y ) ], ( ( 0, 0 ), ( 1, 0 ), ( 1, 1 ), ( 0, 1 ) ) )
	return m


def key_light():
	"""All 18 caps lit: each cap's walls and the rim of its top, LIFT outside the cap; its
	pocket's walls, POCKET_LIT_INSET inside the pocket's own, from the rim down past the
	sticker; and its pocket's floor, under the sticker (so it shows only where a button
	has none). The top spans the lit texture's keycap; a wall takes the texture of the
	top's edge above it."""
	m = mk.Mesh()
	kx0, ky0, kx1, ky1 = L.LIT_KEY
	w, h = L.KEY_SIZE[0] + 2 * LIFT, L.KEY_SIZE[1] + 2 * LIFT
	for x, y in L.buttons():
		outline = key_outline( x, y, LIFT )
		uv = lambda px, py, *_: lit_px_uv( kx0 + ( ( px - x ) / w + 0.5 ) * ( kx1 - kx0 ), ky0 + ( 0.5 - ( py - y ) / h ) * ( ky1 - ky0 ) )
		sweep_mapped( m, L.LIGHT_KEY, m.group( 35 ), outline, ( ( 0.0, FACE_Z - LIT_SINK ), ( 0.0, KEY_TOP + LIFT ) ), lambda i, end, k, p: uv( *p ) )
		inner = pocket_corners( x, y, POCKET_LIT_INSET )
		mk.fill( m, L.LIGHT_KEY, m.group( 1 ), bridge( points( outline ), inner ), KEY_TOP + LIFT, True, uv )
		g = m.group( 1 )
		for i in range( 4 ):
			a, b = inner[i], inner[( i + 1 ) % 4]
			# Facing into the pocket
			m.quad( L.LIGHT_KEY, g, ( ( *b, LIT_FLOOR_Z ), ( *a, LIT_FLOOR_Z ), ( *a, KEY_TOP + LIFT ), ( *b, KEY_TOP + LIFT ) ), ( uv( *b ), uv( *a ), uv( *a ), uv( *b ) ) )
		corners = pocket_corners( x, y )
		m.quad( L.LIGHT_KEY, m.group( 1 ), [ ( *c, LIT_FLOOR_Z ) for c in corners ], [ uv( *c ) for c in corners ] )
	return m


# ---------------------------------------------------------------------------
# Output
# ---------------------------------------------------------------------------

def to_model( v ):
	"""The design frame (stored) to model space, as studiomdl turns it."""
	return np.array( ( -v[1], v[0], v[2] ) )


def euler_matrix( rx, ry, rz ):
	"""An SMD bone's rotation: about x, then y, then z."""
	return mk.rotate_z( math.degrees( rz ) )[:3, :3] @ mk.rotate_y( math.degrees( ry ) )[:3, :3] @ mk.rotate_x( math.degrees( rx ) )[:3, :3]


def matrix_euler( m ):
	ry = math.asin( max( -1.0, min( 1.0, -m[2, 0] ) ) )
	rx = math.atan2( m[2, 1], m[2, 2] )
	rz = math.atan2( m[1, 0], m[0, 0] )
	assert np.allclose( euler_matrix( rx, ry, rz ), m, atol = 1e-9 ), "Euler angles do not rebuild the rotation"
	return ( rx, ry, rz )


def lever_pose( degrees ):
	"""The lever bone's local rotation (SMD Euler) at a tilt toward +x."""
	return matrix_euler( rotation_y( degrees ) @ euler_matrix( *LEVER_REST ) )


def bones( lever_euler = LEVER_REST ):
	"""( name, parent, local position (inches), local Euler angles )"""
	return [ ( BONE_ROOT, -1, ( 0.0, 0.0, 0.0 ), ( 0.0, 0.0, 0.0 ) ), ( BONE_LEVER, 0, PIVOT, lever_euler ) ]


def write_smd( path, mesh, skeleton, space = None ):
	"""A reference (or, without a mesh, an animation frame) SMD. Unlike mk.write_smd
	its bones carry rotations. space turns a design-frame vector into the SMD's."""
	space = space or ( lambda v: np.asarray( v, dtype = float ) )
	out = [ "version 1", "nodes" ]
	for i, ( name, parent, _, _ ) in enumerate( skeleton ):
		out.append( '  %d "%s" %d' % ( i, name, parent ) )
	out += [ "end", "skeleton", "time 0" ]
	for i, ( name, parent, pos, rot ) in enumerate( skeleton ):
		out.append( "  %d %.6f %.6f %.6f %.6f %.6f %.6f" % ( i, *( space( pos ) * UNITS ), *rot ) )
	out.append( "end" )
	if mesh is not None:
		N, area = mesh.normals()
		out.append( "triangles" )
		for t, ( mat, bone, g, P, uv ) in enumerate( mesh.tris ):
			if area[t] < 1e-9:
				continue
			out.append( mat )
			for k in range( 3 ):
				out.append( "  %d %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f 1 %d 1.000000" % ( bone, *( space( P[k] ) * UNITS ), *space( N[t, k] ), uv[k, 0], uv[k, 1], bone ) )
		out.append( "end" )
	with open( path, "w", newline = "\r\n" ) as f:
		f.write( "\n".join( out ) + "\n" )


def comment( text, lead = "// " ):
	"""A long QC comment, wrapped."""
	return textwrap.wrap( text, QC_WIDTH, initial_indent = lead, subsequent_indent = lead + "  " )


def write_qc( path, lines ):
	with open( path, "w", newline = "\n" ) as f:
		f.write( "\n".join( lines ) + "\n" )


def write_body( part ):
	folder = os.path.join( OUT, NAME )
	os.makedirs( folder, exist_ok = True )
	order = material_order( part.mesh )
	write_smd( os.path.join( folder, "body.smd" ), part.mesh, bones() )
	for k, degrees in enumerate( DETENTS ):
		write_smd( os.path.join( folder, "slide_%d.smd" % k ), None, bones( lever_pose( degrees ) ) )
	write_smd( os.path.join( folder, "collision.smd" ), collision_mesh(), bones() )
	detents = ", ".join( "%d %s (%+g deg)" % ( k, label, d ) for k, ( label, d ) in enumerate( zip( ( "OFF", "1", "2", "3" ), DETENTS ) ) )
	lines = [
		"// Whelen CenCom Sapphire control head. Generated by ../whelen_cencom_sapphire/build_sapphire.py:",
		"// run it again rather than editing this, then build with ../build_models.py.",
		"//",
		*comment( "Materials, in this order (a sub-material's index): %s" % ", ".join( "%d %s" % ( i, m ) for i, m in enumerate( order ) ) ),
		"// Bones: %s (root), %s (the slide switch, at its pivot; local Z is the hinge, design -y)" % ( BONE_ROOT, BONE_LEVER ),
		"// The lever's detents: %s, tilting toward position 3" % detents,
		"//   pose parameter slide: 0 OFF to 1 position 3, the detents evenly; idle is this blend",
		"//   sequences slide_0 to slide_3: one detent each",
		"",
		'$modelname "schmal/%s.mdl"' % NAME,
		"",
		'$bodygroup "body"',
		"{",
		'\tstudio "body.smd"',
		"}",
		"",
		'$surfaceprop "plastic"',
		'$cdmaterials "%s/"' % L.MATERIALS,
		"",
		'$poseparameter "slide" 0 1',
	]
	for k in range( len( DETENTS ) ):
		lines.append( '$animation "a_slide_%d" "slide_%d.smd" fps 30' % ( k, k ) )
	lines += [
		"",
		'$sequence "idle" {',
		"\t" + " ".join( '"a_slide_%d"' % k for k in range( len( DETENTS ) ) ),
		"\tblendwidth %d" % len( DETENTS ),
		'\tblend "slide" 0 1',
		"\tactivity ACT_IDLE -1",
		"\tfps 30",
		"\tloop",
		"}",
	]
	for k in range( len( DETENTS ) ):
		lines.append( '$sequence "slide_%d" "a_slide_%d" fps 30 loop' % ( k, k ) )
	lines += [
		"",
		'$collisionmodel "collision.smd"',
		"{",
		"\t$mass 1.0",
		"}",
	]
	write_qc( os.path.join( folder, NAME + ".qc" ), lines )


def write_lights():
	folder = os.path.join( OUT, NAME + "_lights" )
	os.makedirs( folder, exist_ok = True )
	skeleton = [ ( BONE_ROOT, -1, ( 0.0, 0.0, 0.0 ), ( 0.0, 0.0, 0.0 ) ) ]
	report = []
	keys = key_light()
	buttons = L.buttons()
	assert LEGEND_LIFT < STICKER_INSET and LED_LIT_GROW < LED_GAP
	for n, ( label, x, y, on_panel ) in enumerate( L.leds(), 1 ):
		mesh = led_light( x, y, FLOOR_Z if on_panel else FACE_Z )
		if n == 1:
			mesh.add( keys )
		if n <= len( buttons ):
			mesh.add( legend_light( *buttons[n - 1] ) )
		write_smd( os.path.join( folder, "lights_%02d.smd" % n ), mesh, skeleton, to_model )
		report.append( ( n, label, mesh.count() ) )
	write_smd( os.path.join( folder, "idle.smd" ), None, skeleton, to_model )
	lines = [
		"// Whelen CenCom Sapphire light meshes: the meshes the photon_whe_cencom_sapphire component",
		"// draws its lights with. Never shown as a model.",
		"//",
		"// Generated by ../whelen_cencom_sapphire/build_sapphire.py; run it again rather than",
		"// editing this, then build with ../build_models.py. The meshes are in the control head's",
		"// model space (+X toward the user), turned 90 degrees from its SMDs.",
		"//",
		"// One LED per bodypart, material %s: its MeshSubIndex is its bodypart's number." % L.LIGHT_LED,
		*comment( ", ".join( "%d %s" % ( n, label ) for n, label, _ in report ), "//   " ),
		"// %s: all 18 keycaps' backlight, one mesh (MeshSubIndex 1), in lights_01." % L.LIGHT_KEY,
		"// %s: button n's lit sticker design (MeshSubIndex n), in lights_01 to lights_%02d." % ( L.LIGHT_LEGEND, L.BUTTON_COUNT ),
		"",
		'$modelname "schmal/%s_lights.mdl"' % NAME,
		"",
	]
	for n, _, _ in report:
		lines += [ '$bodygroup "lights_%02d"' % n, "{", '\tstudio "lights_%02d.smd"' % n, "}", "" ]
	lines += [
		'$surfaceprop "default"',
		'$cdmaterials "%s/"' % L.MATERIALS,
		"",
		'$sequence "idle" "idle.smd" activity ACT_IDLE -1 fps 30 loop',
	]
	write_qc( os.path.join( folder, NAME + "_lights.qc" ), lines )
	return report, keys.count()


def describe( part ):
	"""Prints what was built, and where the buttons and LEDs are in model space (what a
	component's element Vectors use)."""
	lo, hi = part.mesh.bounds()
	print( "%s: %d triangles (budget about 7500), bounds (inches, design frame, lever upright) %s to %s" % ( NAME, part.mesh.count(), np.round( lo, 3 ), np.round( hi, 3 ) ) )
	print( "  model space (units): %s to %s" % ( np.round( np.minimum( to_model( lo ), to_model( hi ) ) * UNITS, 3 ), np.round( np.maximum( to_model( lo ), to_model( hi ) ) * UNITS, 3 ) ) )
	print( "  buttons (sticker centre, model space):" )
	for n, ( x, y ) in enumerate( L.buttons(), 1 ):
		print( "    %2d %-12s Vector( %7.3f, %7.3f, %6.3f )" % ( n, L.DEFAULT_STICKERS[n - 1], *( to_model( ( x, y, STICKER_Z ) ) * UNITS ) ) )
	print( "  LEDs (centre, on the surface each stands out of, model space):" )
	for n, ( label, x, y, on_panel ) in enumerate( L.leds(), 1 ):
		print( "    %2d %-14s Vector( %7.3f, %7.3f, %6.3f )" % ( n, label, *( to_model( ( x, y, FLOOR_Z if on_panel else FACE_Z ) ) * UNITS ) ) )
	print( "  lever pivot (model space): Vector( %.3f, %.3f, %.3f )" % tuple( to_model( PIVOT ) * UNITS ) )
	rest = euler_matrix( *LEVER_REST )
	for axis, col in zip( "XYZ", rest.T ):
		print( "  lever local %s = design %s = model %s" % ( axis, np.round( col, 3 ) + 0.0, np.round( to_model( col ), 3 ) + 0.0 ) )


def main():
	global OUT
	args = sys.argv[1:]
	if "--out" in args:
		i = args.index( "--out" )
		OUT = os.path.abspath( args[i + 1] )
	check_lever()
	part = body_part()
	check_uvs( part )
	assert sum( 1 for tag in part.tags if tag == "keycap_top" ) > 0
	assert len( { t[0] for t in part.mesh.tris } ) == 1 + L.BUTTON_COUNT
	write_body( part )
	report, key_tris = write_lights()
	describe( part )
	print( "%s_lights: %d triangles in %d bodyparts (budget about 2000); %s %d triangles in lights_01" % (
		NAME, sum( n for _, _, n in report ), len( report ), L.LIGHT_KEY, key_tris ) )


if __name__ == "__main__":
	main()
