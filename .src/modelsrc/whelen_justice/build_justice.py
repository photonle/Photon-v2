"""
Builds the model sources of the Whelen Justice lightbars, 44", 50" and 56" long:

	../whelen_justice_<size>/          models/schmal/whelen_justice_<size>.mdl
	../whelen_justice_<size>_lights/   models/schmal/whelen_justice_<size>_lights.mdl

The bar is modeled from Whelen's installation guides (14E23, 14615) and photos.

It is built from sections like the real one: two 22" end sections and 0, 1 or 2
center sections of 6.125". A section is a black base tray with a clear dome
screwed over it, and the sections meet at a black seal. The lights sit on the
base inside the dome: linear (LIN6) or Con-3 modules along the front and rear,
a corner module across each rounded corner, an LR11 alley light at each end and
an LR11 takedown at each front corner. The bar stands on two MKEZ feet clamped
to the rails of the aluminum extrusion under it, and each foot has a strap mount:
an anchor plate, a tension bolt and a strap out to a hook on the roof's edge. A
strap's hook follows its own bone (strap_l, strap_r), a child of its foot's, and
the strap stretches between the two.

The domes are the bar's last part, after a frosted cap under each one's top and
a tint for each, shown when its dome is colored. What is clear is drawn in the
model's order, unsorted, so the clear parts inside the bar come first, then the
caps, the tints, and the domes over them (see Bar.dome() and ALLEY_WINDOW).

Everything is built in inches in the bar's model space (+X forward, +Y left,
+Z up; the bar centered, z = 0 at the bottom of the base) and written at
UNITS model units an inch. The bar's SMDs are turned -90 degrees about Z, as
studiomdl turns them back (SMD ( x, y ) is model ( -y, x )). The light meshes
are not: Photon reads them with util.GetModelMeshes, before that turn, so they
are written in model space.

Each light is drawn by Photon as a mesh from the _lights model (PhotonElementMesh):
the reflector or optic it covers, lifted LIFT forward, and for a linear or corner
module the LED strip in front of it (see rod_light()). An element finds its mesh by
material (the light's type) and MeshSubIndex: the light's place among the lights of
its type, in the order of light_order(). Keep that order, or the components'
MeshSubIndex values change with it.

Usage (from this folder; needs numpy):

	python build_justice.py
	..\\build_models.bat whelen_justice_50 whelen_justice_50_lights
"""

import math
import os
import sys

import numpy as np

sys.dont_write_bytecode = True
HERE = os.path.dirname( os.path.abspath( __file__ ) )
sys.path.insert( 0, HERE )
import meshkit as mk  # noqa: E402

OUT = os.path.normpath( os.path.join( HERE, ".." ) )

UNITS = 1.4725          # model units per inch (the Liberty 48 is 70.68 units long)
SIZES = { 44: 0, 50: 1, 56: 2 }  # bar length in inches: its center sections

# The bar (inches)
HALF = 6.0              # half the bar's depth (12")
HEIGHT = 2.25           # base bottom to the top of the dome
BASE_TOP = 0.55         # top of the black base band, where the dome sits on it
FLOOR = 0.24            # the base tray's floor
END_LEN = 22.0          # an end section, from the bar's end to the middle of its joint
CENTER_LEN = 6.125      # a center section
END_RADIUS = 3.8        # the bar's corners, seen from above
JOINT_RADIUS = 0.28     # a section's corners at a joint, and its dome's roll down to the joint
GAP = 0.07              # half the gap between two sections
# The dome walls' texture (lens_wall.vtf) holds two walls, one over the other, each
# from the dome's foot (its bottom) to the top's slope: the rounded ends', fluted up
# their whole height, and the long sides', plain but for a comb of short teeth under
# the roll and an upright rib in the middle of each SIDE_TILE (as the photos show
# them; a side's tiles count from its section's joints).
WALL_TILE = 2.0         # inches of a rounded end's wall one width of lens_wall covers
SIDE_TILE = 6.0         # inches of a side's wall one width covers
WALL_V = { "end": ( 0.5, 1.0 ), "side": ( 0.0, 0.5 ) }
# A dome's cap: a second, frosted layer just under its top, so the top hides more of
# what is inside than the walls do, like the real dome's diffused top. It is not a
# real part: a sheet following the top, CAP_INSET in from the section's edges, with a
# bevel painted round its edge. lens_cap.vtf holds the bevel in a strip along its
# bottom (its outer edge lowest) and the frosted fill above, which runs once across
# the bar and tiles along it.
CAP_DROP = 0.035        # how far under the dome's top the cap lies
CAP_INSET = 0.62        # its edge, in from the section's outline (the dome's roll ends at 0.515)
CAP_BEVEL = 0.30        # the width of the bevel round its edge
CAP_TILE = 16.0         # inches along the bar one width of lens_cap covers
CAP_V = { "bevel": ( 0.02, 0.23 ), "fill": ( 0.28, 0.98 ) }
# Colored domes. Each section's dome has materials of its own, lens_<s> and
# lens_wall_<s>, so a vehicle can swap one section's for a colored pair, and a tint,
# tint_<s>: a copy of the dome that multiplies what is seen through it by its color
# (a DecalModulate material), in a bodygroup that is blank while the dome is clear.
# <s> is l or r for the left and right end sections, c for a 50"'s center section,
# cl and cr for a 56"'s. Its cap has one too, cap_<s>, to be colored with the dome.
# A colored end dome stays clear in front of its alley light: a window in the middle
# of the end's wall, ALLEY_WINDOW either side of the bar's middle, from above the
# dome's foot up to its roll. The window is a material of its own, lens_window, and
# no tint covers it.
ALLEY_WINDOW = 0.75
# The aluminum extrusion the bar is built on (Whelen 14615 item 1) is set into a recess
# in the bases' undersides. What shows of it from below is a flat floor between two
# rails, each with a track down it that the feet's hardware slides in; the feet sit
# up against the rails. The real rails stand 0.36" below the floor: the model's base
# is too thin for that, so its recess and rails are shallower.
EXTRUSION_SHORT = 8.125 # the extrusion is this much shorter than the bar
RAIL = ( 1.25, 2.46 )   # a rail's inner and outer sides, from the bar's middle
RAIL_TRACK = ( 1.705, 2.005, 0.14 )     # the track down a rail: its sides, and its ceiling's height
EXTRUSION_FLOOR = 0.17  # the height of the extrusion's floor between the rails
RECESS = ( 2.49, 0.2 )  # the bases' recess for it: half its width, its depth
FOOT_IN = 8.9           # where the feet meet the bar (their saddles' middle), from the bar's ends

# The dome's section, as an inset from the bar's outline at a height: a plain band above
# the base ends at a small ledge; the fluted wall above it leans in as it rises (WALL_BOW
# times the rise squared) until it is WALL_TURN degrees from level, then rolls over
# through two arcs (ROLL_RADIUS to ROLL_BEND degrees, then the tighter one that lands it
# on the top's slope) onto the top. The top falls TOP_SLOPE degrees from a flat panel, the
# outline inset PANEL_INSET, so it reads as faceted: a panel, bands along the sides and
# across the end, and a cone round each corner.
LIP = 0.04              # the dome's foot, inside the base's top edge
LEDGE = ( 0.86, 0.9, 0.03 )   # the ledge: from z, to z, and the wall's inset above it
WALL_BOW = 0.23125
WALL_TURN = 63.0
ROLL_RADIUS = 0.37
ROLL_BEND = 35.0
TOP_SLOPE = 1.5
PANEL_INSET = 3.75

# The lights (inches). u is the distance from the bar's end, along it.
MODULE_Z = 1.38         # height of the modules' centers (the alley light's lenses, seen through the dome end on, set it)
FACE_X = HALF - 0.45    # where a front or rear module's reflector opens, clear of the leaning wall
CON3_SETBACK = 0.25     # a Con-3's cups sit this far behind FACE_X, so its optic clears the wall too
FRONT_U = ( 9.8, 14.5, 19.2 )   # front modules: outer, middle, inner
REAR_U = ( 8.3, 13.6, 18.8 )    # rear modules
TAKEDOWN_U = 6.55
# A corner module's face runs across the rounded corner, from near the middle of
# the bar's end to the front: its center and the way it faces, seen from above.
CORNER_CENTER = ( 3.25, END_LEN - 3.05 )
CORNER_FACING = 40.0    # degrees from forward, toward the end (Whelen's drawing: 40.5)
LIFT = 0.06             # how far a light mesh sits in front of what it covers

# Dome screws: ( u or offset along the section, x )
END_SCREWS = [ ( u, x ) for u in ( 5.0, 13.0, 21.0 ) for x in ( 3.0, -3.0 ) ]
CENTER_SCREWS = [ ( y, x ) for y in ( 2.15, -2.15 ) for x in ( 3.0, -3.0 ) ]

# The detail texture (detail.vtf, 1024 x 1024): regions in pixels. Every opaque part but
# the black base is drawn with it. A bar's cost is its draws (each material of each
# bodypart shown is one; its triangles are all but free), so the metals are finishes on
# this sheet, not materials of their own: a part is built in "chrome", "aluminum" or
# "reflector", and on_sheet() maps it to that region when the bar is put together.
# textures/make_textures.py paints them, with each one's shine and reflections.
DETAIL_SIZE = 1024
DETAIL = {
	"plate": ( 8, 8, 344, 728 ),           # top of an end section's lighthead plate
	"plate_center": ( 712, 392, 1016, 576 ),  # top of a center section's
	"badge": ( 360, 8, 840, 88 ),          # WHELEN badge on the base's ends
	"pcb_linear": ( 360, 104, 850, 234 ),  # back of a linear module's board
	"pcb_con3": ( 360, 250, 816, 376 ),    # back of a Con-3's board
	"pcb_lr11": ( 832, 250, 1012, 376 ),   # front of an LR11's board
	"led": ( 856, 8, 904, 56 ),            # one LED emitter
	"screw": ( 920, 8, 984, 72 ),          # a pan head screw, from above
	"dark": ( 928, 104, 1008, 184 ),       # plain dark
	"pad": ( 8, 744, 120, 856 ),           # one of a foot's pad's feet, from below: a hole group
	"tray": ( 136, 744, 496, 934 ),        # the floor of a foot's tray, from above
	"led_strip": ( 8, 992, 712, 1016 ),    # a linear module's LED strip, inside its rod
	"molex": ( 736, 744, 808, 784 ),       # the face of a module's connector
	"white": ( 824, 744, 864, 784 ),       # plain white (a white wire)
	"green": ( 880, 744, 920, 784 ),       # plain green (a green wire)
	"reflector": ( 376, 408, 632, 664 ),   # the modules' chrome reflectors: once round one across, its mouth at the bottom
	"chrome": ( 648, 408, 704, 464 ),      # the modules' housings, the screws and the bolts
	"aluminum": ( 648, 480, 704, 536 ),    # the brackets, the plates' edges, the extrusion and the strap mounts
}
FINISH_STEP = 0.8       # pixels of a plain finish's region one unit of a part's own UVs covers

# The dome top texture (lens.vtf, 1024 x 1024): an end section's top and a center
# section's, 40 pixels an inch, the bar's end (or the section's left) at the left
# and its front at the top.
LENS_SIZE = 1024
LENS_PPI = 40
LENS_END = ( 8, 8 )
LENS_CENTER = ( 8, 520 )

# The light textures (materials/photon/lights): ( file size, the pill's rect in pixels,
# a rect inside the solid white bar along the pill's middle, the texture's own LED rod )
LIGHT_LINEAR = ( ( 512, 256 ), ( 70, 72, 441, 186 ), ( 126, 122, 376, 136 ) )   # whe_lib_detail.png
LIGHT_CORNER = ( ( 512, 256 ), ( 6, 72, 505, 186 ), ( 68, 122, 438, 136 ) )     # whe_lib_corner_detail.png
LED_DISCS = {  # whe_lib_tkdn_shape.png: two discs over one
	"left": ( 2, 4, 62, 64 ),
	"right": ( 66, 4, 126, 64 ),
	"bottom": ( 34, 64, 94, 124 ),
}

BONES_ROOT = "justice"


def detail_uv( region, fx, fy ):
	"""UV of the point fx across and fy down region of the detail texture."""
	x0, y0, x1, y1 = DETAIL[region]
	return ( ( x0 + fx * ( x1 - x0 ) ) / DETAIL_SIZE, 1 - ( y0 + fy * ( y1 - y0 ) ) / DETAIL_SIZE )


def on_sheet( mesh ):
	"""mesh with its metals moved onto the detail sheet. The reflectors' UVs run from 0
	to 1 across their region; a plain finish looks the same all over, so its parts only
	need some room in the middle of it (without any, a face has no tangents)."""
	def place( mat, uv ):
		if mat == "reflector":
			return [ detail_uv( mat, u, 1 - v ) for u, v in uv ]
		x0, y0, x1, y1 = DETAIL[mat]
		f = uv * FINISH_STEP / ( x1 - x0 )
		if np.abs( f ).max() > 0.5:
			sys.exit( "on_sheet: a %s face's UVs reach %.1f, past the edge of its region" % ( mat, np.abs( uv ).max() ) )
		return [ detail_uv( mat, 0.5 + u, 0.5 - v ) for u, v in f ]
	mesh.tris = [ ( "detail", bone, g, p, np.array( place( mat, uv ) ) ) if mat in ( "chrome", "aluminum", "reflector" ) else ( mat, bone, g, p, uv )
		for mat, bone, g, p, uv in mesh.tris ]
	return mesh


def rect_uv( size, rect, fx, fy ):
	x0, y0, x1, y1 = rect
	return ( ( x0 + fx * ( x1 - x0 ) ) / size[0], 1 - ( y0 + fy * ( y1 - y0 ) ) / size[1] )


def solid_uv( region ):
	"""Maps everything onto the middle of a detail region."""
	uv = detail_uv( region, 0.5, 0.5 )
	return lambda *a: uv


def ubox( m, mat, g, lo, hi, faces = "xXyYzZ", uvf = None ):
	"""An axis-aligned box whose faces are mapped by uvf( face, point ), or onto one
	spot. Faces wind as in meshkit.box."""
	x0, y0, z0 = lo
	x1, y1, z1 = hi
	sides = {
		"X": ( ( x1, y0, z0 ), ( x1, y1, z0 ), ( x1, y1, z1 ), ( x1, y0, z1 ) ),
		"x": ( ( x0, y1, z0 ), ( x0, y0, z0 ), ( x0, y0, z1 ), ( x0, y1, z1 ) ),
		"Y": ( ( x1, y1, z0 ), ( x0, y1, z0 ), ( x0, y1, z1 ), ( x1, y1, z1 ) ),
		"y": ( ( x0, y0, z0 ), ( x1, y0, z0 ), ( x1, y0, z1 ), ( x0, y0, z1 ) ),
		"Z": ( ( x0, y0, z1 ), ( x1, y0, z1 ), ( x1, y1, z1 ), ( x0, y1, z1 ) ),
		"z": ( ( x0, y1, z0 ), ( x1, y1, z0 ), ( x1, y0, z0 ), ( x0, y0, z0 ) ),
	}
	if uvf is None:
		uvf = lambda f, p: ( 0.0, 0.0 )
	for f in faces:
		pts = sides[f]
		m.quad( mat, g, pts, [ uvf( f, p ) for p in pts ] )


def face_region_uv( face, region, lo, hi, other = "dark" ):
	"""uvf for ubox: face shows region the right way round seen from outside the box
	(a +X face reads toward +Y), the other faces a plain spot of region other."""
	spot = detail_uv( other, 0.5, 0.5 )

	def uvf( f, p ):
		if f != face:
			return spot
		x, y, z = p
		if f in "xX":
			fx = ( y - lo[1] ) / ( hi[1] - lo[1] )
			if f == "x":
				fx = 1 - fx
			return detail_uv( region, fx, 1 - ( z - lo[2] ) / ( hi[2] - lo[2] ) )
		if f in "yY":
			fx = ( x - lo[0] ) / ( hi[0] - lo[0] )
			if f == "Y":
				fx = 1 - fx
			return detail_uv( region, fx, 1 - ( z - lo[2] ) / ( hi[2] - lo[2] ) )
		return detail_uv( region, ( x - lo[0] ) / ( hi[0] - lo[0] ), 1 - ( y - lo[1] ) / ( hi[1] - lo[1] ) )
	return uvf


def ray_hit( poly, origin, direction ):
	"""Distance along a ray (2D) to the first edge of a closed polygon it crosses."""
	best = math.inf
	o = np.asarray( origin, dtype = float )
	d = mk.normalize( direction )
	for i in range( len( poly ) ):
		a, b = np.asarray( poly[i] ), np.asarray( poly[( i + 1 ) % len( poly )] )
		e = b - a
		den = d[0] * e[1] - d[1] * e[0]
		if abs( den ) < 1e-12:
			continue
		w = a - o
		t = ( w[0] * e[1] - w[1] * e[0] ) / den
		s = ( w[0] * d[1] - w[1] * d[0] ) / den
		if t > 1e-9 and -1e-9 <= s <= 1 + 1e-9:
			best = min( best, t )
	return best


# ---------------------------------------------------------------------------
# Sections: the dome, the base and what is inside, in a section's own space.
# An end section runs from its joint at y = 0 to the bar's end at y = END_LEN; a
# center section is centered on y = 0.
# ---------------------------------------------------------------------------

def end_outline():
	return mk.rounded_rect( -HALF, HALF, GAP, END_LEN, ( END_RADIUS, END_RADIUS, JOINT_RADIUS, JOINT_RADIUS ), ( 12, 12, 4, 4 ) )


def end_path( y0 = GAP + JOINT_RADIUS ):
	"""An end section's outline without its joint side: from the front at y0 (by
	default where its dome starts rolling down to the joint), around the bar's end and
	back to the rear. An open Outline, counterclockwise seen from above."""
	pts, nrm = [ ( HALF, y0 ) ], [ ( 1.0, 0.0 ) ]
	for cx, start in ( ( HALF - END_RADIUS, 0.0 ), ( -HALF + END_RADIUS, 90.0 ) ):
		for i in range( 13 ):
			a = math.radians( start + 90.0 * i / 12 )
			pts.append( ( cx + END_RADIUS * math.cos( a ), END_LEN - END_RADIUS + END_RADIUS * math.sin( a ) ) )
			nrm.append( ( math.cos( a ), math.sin( a ) ) )
	pts.append( ( -HALF, y0 ) )
	nrm.append( ( -1.0, 0.0 ) )
	return mk.Outline( pts, nrm )


def dome_profile():
	"""The dome's section from its foot to the edge of its top panel, as ( inset, z )
	pairs, and the index each of its parts starts at: "wall" (above the ledge),
	"roll", "roll2" (the roll's wider arc) and "top" (the top's slope)."""
	def arc( r, a0, a1 ):
		"""How far in and up an arc of radius r goes while its slope falls from a0 to
		a1 degrees."""
		a0, a1 = math.radians( a0 ), math.radians( a1 )
		return r * ( math.sin( a0 ) - math.sin( a1 ) ), r * ( math.cos( a1 ) - math.cos( a0 ) )

	p = [ ( LIP, BASE_TOP ), ( 0.0, BASE_TOP + 0.05 ), ( 0.0, LEDGE[0] ), ( LEDGE[2], LEDGE[1] ) ]
	marks = { "wall": len( p ) - 1 }
	rise = math.tan( math.radians( 90.0 - WALL_TURN ) ) / ( 2 * WALL_BOW )
	for i in range( 1, 9 ):
		t = rise * i / 8
		p.append( ( LEDGE[2] + WALL_BOW * t * t, LEDGE[1] + t ) )
	marks["roll"] = len( p ) - 1
	# The second arc's radius is the one that lands it on the top's slope
	slope = math.tan( math.radians( TOP_SLOPE ) )
	d, z = p[-1]
	d1, z1 = arc( ROLL_RADIUS, WALL_TURN, ROLL_BEND )
	u2, w2 = arc( 1.0, ROLL_BEND, TOP_SLOPE )
	r2 = ( HEIGHT - slope * ( PANEL_INSET - d - d1 ) - z - z1 ) / ( w2 - slope * u2 )
	if r2 <= 0:
		raise ValueError( "the dome's wall and roll rise past HEIGHT (second arc %.3f)" % r2 )
	for r, a0, a1, n, mark in ( ( ROLL_RADIUS, WALL_TURN, ROLL_BEND, 4, "roll2" ), ( r2, ROLL_BEND, TOP_SLOPE, 5, "top" ) ):
		d, z = p[-1]
		for i in range( 1, n + 1 ):
			dd, dz = arc( r, a0, a0 + ( a1 - a0 ) * i / n )
			p.append( ( d + dd, z + dz ) )
		marks[mark] = len( p ) - 1
	p.append( ( PANEL_INSET, HEIGHT ) )
	return p, marks


def profile_length( prof ):
	return float( np.sum( np.linalg.norm( np.diff( np.array( prof ), axis = 0 ), axis = 1 ) ) )


def wall_profile():
	"""The part of the dome's section that lens_wall covers, from its foot to the top's
	slope, and its length."""
	prof, marks = dome_profile()
	wall = prof[:marks["top"] + 1]
	return wall, profile_length( wall )


def wall_uv( part, s, t, length ):
	"""lens_wall's coordinates s along a wall and t up it (of length), on the rounded
	ends' wall ("end") or a side's ("side")."""
	v0, v1 = WALL_V[part]
	return ( s / ( WALL_TILE if part == "end" else SIDE_TILE ), v0 + ( v1 - v0 ) * t / length )


def top_z( inset ):
	"""The height of the dome's top at inset, from where the roll ends inward."""
	return HEIGHT - math.tan( math.radians( TOP_SLOPE ) ) * max( 0.0, PANEL_INSET - inset )


def dome_section():
	"""The dome's section across the bar, from its front foot over the top to its rear
	foot: ( x, z, ox, oz, t ) per point, with ( ox, oz ) the way the point moves as the
	section shrinks to roll down to a joint (inward, square to the dome; level up the
	plain band, so the ledge keeps its shape), and t its distance up lens_wall, None
	on the top's slope and panel."""
	prof, marks = dome_profile()
	pts = np.array( prof, dtype = float )
	seg = np.diff( pts, axis = 0 )
	# Outward, in ( x, z ) on the front, of each span: going up the profile by ( dd, dz ) is ( -dd, dz ) in x
	seg_out = [ mk.normalize( ( dz, dd ) ) for dd, dz in seg ]
	t_up = np.concatenate( ( [ 0.0 ], np.cumsum( np.linalg.norm( seg, axis = 1 ) ) ) )
	front = []
	for i, ( d, z ) in enumerate( prof ):
		outs = ( [ seg_out[i - 1] ] if i > 0 else [] ) + ( [ seg_out[i] ] if i < len( seg ) else [ np.array( ( 0.0, 1.0 ) ) ] )
		out = mk.normalize( sum( outs ) )
		if z <= LEDGE[1] + 1e-6:
			out = np.array( ( 1.0, 0.0 ) )
		front.append( ( HALF - d, z, -out[0], -out[1], float( t_up[i] ) if i <= marks["top"] else None ) )
	rear = [ ( -x, z, -ox, oz, t ) for x, z, ox, oz, t in front ]
	return front + rear[::-1]


def roll_loops( section, y_flat, toward ):
	"""The dome's section rolling down to a joint, JOINT_RADIUS from y_flat toward
	( 1 or -1 ) it: ( points, y_round ) for each of its loops from y_flat, y_round being
	how far round the corner a loop is, in the outline's terms (for lens_wall's u)."""
	r = JOINT_RADIUS
	loops = []
	for k in range( 5 ):
		a = math.radians( 22.5 * k )
		off = r * ( 1 - math.cos( a ) )
		y = y_flat + toward * r * math.sin( a )
		loops.append( ( [ ( x + off * ox, y, z + off * oz ) for x, z, ox, oz, t in section ], y_flat + toward * r * a ) )
	return loops


def dome_strip( m, groups, section, hi, lo, s_front, s_rear, top_uv, length ):
	"""Joins two loops of the dome's section (as roll_loops gives them), hi the one
	further along y, faces out: lens_wall up the walls (a side's), lens over the top.
	s_front( y_round ) and s_rear give the distance along each side from its
	section's joint, for lens_wall's u."""
	gw, gp = groups
	( A, ya ), ( B, yb ) = hi, lo
	panel = len( section ) // 2 - 1
	for i in range( len( section ) - 1 ):
		j = i + 1
		pts = ( A[i], A[j], B[j], B[i] )
		ti, tj = section[i][4], section[j][4]
		if ti is not None and tj is not None:
			s = s_front if section[i][0] > 0 else s_rear
			m.quad( "lens_wall", gw, pts, [ wall_uv( "side", s( y ), t, length ) for y, t in ( ( ya, ti ), ( ya, tj ), ( yb, tj ), ( yb, ti ) ) ] )
		else:
			m.quad( "lens", gp if i == panel else gw, pts, [ top_uv( p[0], p[1] ) for p in pts ] )


def end_dome():
	"""An end section's dome: swept round the bar's end and rolled down to its joint."""
	m = mk.Mesh()
	groups = gw, gp = m.group( 30 ), m.group( 30 )
	# The end's straight run has a point at each side of the alley light's window
	path = end_path()
	k = len( path ) // 2
	path = mk.Outline(
		[ *path.p[:k], ( ALLEY_WINDOW, END_LEN ), ( -ALLEY_WINDOW, END_LEN ), *path.p[k:] ],
		[ *path.n[:k], ( 0.0, 1.0 ), ( 0.0, 1.0 ), *path.n[k:] ] )
	prof, marks = dome_profile()
	wall, length = wall_profile()
	top_uv = lens_uv( LENS_END, END_LEN )
	# The wall: the sides' from the joint to where the end's rounding starts (their
	# lens_wall counted from the joint, y = 0), and the rounded end's
	y0, n = path.p[0][1], len( path )
	for a, b, uv in (
		( 0, 1, lambda s, t: wall_uv( "side", y0 + s, t, length ) ),
		( 1, n - 2, lambda s, t: wall_uv( "end", s, t, length ) ),
		( n - 2, n - 1, lambda s, t: wall_uv( "side", END_LEN - END_RADIUS - s, t, length ) ),
	):
		mk.sweep( m, "lens_wall", gw, mk.Outline( path.p[a:b + 1], path.n[a:b + 1] ), wall, uv = uv, closed = False )
	# The window: the wall between those two points, from above the foot to the roll
	z0, z1 = wall[1][1] - 1e-6, wall[marks["roll"]][1] + 1e-6
	inside = lambda q: abs( q[0] ) < ALLEY_WINDOW + 1e-6 and q[1] > END_LEN - 1.0 and z0 < q[2] < z1
	m.tris = [ ( "lens_window" if all( inside( q ) for q in t[3] ) else t[0], *t[1:] ) for t in m.tris ]
	mk.sweep( m, "lens", gw, path, prof[marks["top"]:], closed = False, point_uv = lambda x, y, z: top_uv( x, y ) )
	mk.fill( m, "lens", gp, path.inset( PANEL_INSET ), HEIGHT, True, top_uv )
	section = dome_section()
	loops = roll_loops( section, y0, -1 )
	for hi, lo in zip( loops, loops[1:] ):
		dome_strip( m, groups, section, hi, lo, lambda y: y, lambda y: y, top_uv, length )
	return m


def center_dome():
	"""A center section's dome: the section run straight and rolled down to both joints."""
	m = mk.Mesh()
	groups = m.group( 30 ), m.group( 30 )
	section = dome_section()
	wall, length = wall_profile()
	top_uv = lens_uv( LENS_CENTER, CENTER_LEN / 2 )
	h = CENTER_LEN / 2 - GAP - JOINT_RADIUS
	# Its sides' lens_wall puts a tile's middle, and its rib, at the section's middle
	s_front = s_rear = lambda y: y + SIDE_TILE / 2
	up, down = roll_loops( section, h, 1 ), roll_loops( section, -h, -1 )
	dome_strip( m, groups, section, up[0], down[0], s_front, s_rear, top_uv, length )
	for a, b in zip( up, up[1:] ):
		dome_strip( m, groups, section, b, a, s_front, s_rear, top_uv, length )
	for a, b in zip( down, down[1:] ):
		dome_strip( m, groups, section, a, b, s_front, s_rear, top_uv, length )
	return m


def section_dome( dome, section ):
	"""A section's dome (end_dome() or center_dome()) in the section's own materials."""
	m = mk.Mesh().add( dome )
	for mat in ( "lens_wall", "lens" ):
		m.set_material( mat, "%s_%s" % ( mat, section ) )
	return m


def section_tint( dome, section ):
	"""A section's tint: its dome again, less the alley light's window."""
	m = mk.Mesh().add( dome )
	m.tris = [ ( "tint_" + section, *t[1:] ) for t in m.tris if t[0] != "lens_window" ]
	return m


def lens_uv( origin, y_ref ):
	"""Top of a dome: pixel x grows from y_ref toward -y, pixel y from the front back."""
	ox, oy = origin
	return lambda x, y: ( ( ox + ( y_ref - y ) * LENS_PPI ) / LENS_SIZE, 1 - ( oy + ( HALF - x ) * LENS_PPI ) / LENS_SIZE )


def cap_layer( rings, inset ):
	"""A dome's cap from its three rings of ( x, y ) points, counterclockwise seen from
	above and matched point for point: its edge, the inside of its bevel and the edge
	of the dome's top panel. inset( x, y ) is how far a point is in from the bar's
	outline, which sets its height."""
	m = mk.Mesh()
	edge, inner, panel = [ [ ( x, y, top_z( inset( x, y ) ) - CAP_DROP ) for x, y in ring ] for ring in rings ]
	( b0, b1 ), ( f0, f1 ) = CAP_V["bevel"], CAP_V["fill"]
	fill_uv = lambda x, y, z = 0.0: ( y / CAP_TILE, f0 + ( f1 - f0 ) * ( x + HALF ) / ( 2 * HALF ) )
	n = len( edge )
	g = m.group( 20 )
	for i in range( n ):
		j = ( i + 1 ) % n
		m.quad( "lens_cap", g, ( edge[i], edge[j], inner[j], inner[i] ), ( ( 0.0, b0 ), ( 1.0, b0 ), ( 1.0, b1 ), ( 0.0, b1 ) ) )
		pts = ( inner[i], inner[j], panel[j], panel[i] )
		m.quad( "lens_cap", g, pts, [ fill_uv( *p ) for p in pts ] )
	mk.fill( m, "lens_cap", g, [ p[:2] for p in panel ], HEIGHT - CAP_DROP, True, fill_uv )
	return m


def end_cap():
	"""An end section's cap."""
	def ring( d, yj ):
		r = END_RADIUS - d
		pts = [ ( HALF - d, yj ) ]
		for cx, start in ( ( HALF - END_RADIUS, 0.0 ), ( -HALF + END_RADIUS, 90.0 ) ):
			for i in range( 13 ):
				a = math.radians( start + 90.0 * i / 12 )
				pts.append( ( cx + r * math.cos( a ), END_LEN - END_RADIUS + r * math.sin( a ) ) )
		# Along the joint, a point under each edge of the top's panel
		px = HALF - PANEL_INSET
		return pts + [ ( -( HALF - d ), yj ), ( -px, yj ), ( px, yj ) ]

	def inset( x, y ):
		ax, c = abs( x ), HALF - END_RADIUS
		if ax > c and y > END_LEN - END_RADIUS:
			return END_RADIUS - math.hypot( ax - c, y - ( END_LEN - END_RADIUS ) )
		return min( HALF - ax, END_LEN - y )
	a, b = CAP_INSET, CAP_INSET + CAP_BEVEL
	return cap_layer( [ ring( a, GAP + a ), ring( b, GAP + b ), ring( PANEL_INSET, GAP + b ) ], inset )


def center_cap():
	"""A center section's cap."""
	def ring( d, dj ):
		x, h, px = HALF - d, CENTER_LEN / 2 - GAP - dj, HALF - PANEL_INSET
		return [ ( x, -h ), ( x, h ), ( px, h ), ( -px, h ), ( -x, h ), ( -x, -h ), ( -px, -h ), ( px, -h ) ]
	a, b = CAP_INSET, CAP_INSET + CAP_BEVEL
	return cap_layer( [ ring( a, a ), ring( b, b ), ring( PANEL_INSET, b ) ], lambda x, y: HALF - abs( x ) )


# The base's side rolls under it like a bull-nose: a quarter ellipse from the bottom,
# BASE_ROLL[0] in from the outline, out and up to the outline BASE_ROLL[1] up.
BASE_ROLL = ( 0.70, 0.50 )
BASE_TILE = 6.0         # inches of base one width of its texture covers


def base_profile():
	"""The base's section: from its bottom's edge round its rolled side and over its
	top edge, then down inside it to the floor, as ( inset, z ) pairs."""
	ex, ez = BASE_ROLL
	p = [ ( ex * ( 1 - math.sin( a ) ), ez * ( 1 - math.cos( a ) ) ) for a in np.radians( np.linspace( 0.0, 90.0, 13 ) ) ]
	return p + [ ( 0.015, BASE_TOP - 0.012 ), ( 0.05, BASE_TOP ), ( 0.18, BASE_TOP ), ( 0.18, FLOOR ) ]


def base_cut():
	"""The base's section across the bar, as its cut ends show it: ( x, z ) from the
	front's bottom edge up its side, across the floor and down the rear's side,
	counterclockwise seen from +y."""
	front = [ ( HALF - d, z ) for d, z in base_profile() ]
	w, depth = RECESS
	return front + [ ( -x, z ) for x, z in front[::-1] ] + [ ( -w, 0.0 ), ( -w, depth ), ( w, depth ), ( w, 0.0 ) ]


def cut_face( m, mat, g, poly, y, facing, uv ):
	"""A flat face across the bar at y, of a polygon of ( x, z ) points, facing 1 or -1
	along y. uv( x, z ) maps a point."""
	if facing > 0:
		mk.fill_plane( m, mat, g, [ ( x, -z ) for x, z in poly ], mk.translate( 0, y, 0 ) @ mk.rotate_x( -90 ), lambda x, z: uv( x, -z ) )
	else:
		mk.fill_plane( m, mat, g, poly, mk.translate( 0, y, 0 ) @ mk.rotate_x( 90 ), uv )


def base( paths, cuts, bottoms, recess ):
	"""A section's base, cut square at its joints like the real one: base_profile()
	swept along paths (open Outlines round the section's outside, in turn
	counterclockwise seen from above), its floor filled inside them, its bottom the
	polygons bottoms, the recess for the extrusion from recess[0] to recess[1] along
	it (closed at recess[1] if recess[2]), and a cut end at each of cuts,
	( y, facing 1 or -1 along y )."""
	m = mk.Mesh()
	tile = BASE_TILE
	prof = base_profile()
	g = m.group( 40 )
	for path in paths:
		mk.sweep( m, "base", g, path, prof, uv = lambda s, t: ( s / tile, t / tile ), closed = False )
	flat = lambda x, y: ( x / tile, y / tile )
	for poly in bottoms:
		mk.fill( m, "base", m.group( 1 ), poly, 0.0, False, flat )
	w, depth = RECESS
	y0, y1, closed = recess
	g = m.group( 1 )
	uv = ( ( 0, 0 ), ( 1, 0 ), ( 1, 1 ), ( 0, 1 ) )
	m.quad( "base", g, ( ( w, y1, 0.0 ), ( w, y0, 0.0 ), ( w, y0, depth ), ( w, y1, depth ) ), uv )
	m.quad( "base", g, ( ( -w, y0, 0.0 ), ( -w, y1, 0.0 ), ( -w, y1, depth ), ( -w, y0, depth ) ), uv )
	if closed:
		m.quad( "base", g, ( ( -w, y1, 0.0 ), ( w, y1, 0.0 ), ( w, y1, depth ), ( -w, y1, depth ) ), uv )
	mk.fill( m, "base", g, [ ( -w, y0 ), ( w, y0 ), ( w, y1 ), ( -w, y1 ) ], depth, False, flat )
	mk.fill( m, "base", m.group( 1 ), np.concatenate( [ p.inset( 0.18 ) for p in paths ] ), FLOOR, True, flat )
	for y, facing in cuts:
		cut_face( m, "base", m.group( 1 ), base_cut(), y, facing, flat )
	return m


def end_base():
	path = end_path( GAP )
	# The recess runs from the joint to just past the extrusion's end
	w, y1 = RECESS[0], END_LEN - EXTRUSION_SHORT / 2 + 0.03
	bottom = list( path.inset( BASE_ROLL[0] ) ) + [ ( -w, GAP ), ( -w, y1 ), ( w, y1 ), ( w, GAP ) ]
	return base( [ path ], [ ( GAP, -1 ) ], [ bottom ], ( GAP, y1, True ) )


def center_base():
	h = CENTER_LEN / 2 - GAP
	sides = [ mk.Outline( [ ( HALF, -h ), ( HALF, h ) ], [ ( 1.0, 0.0 ) ] * 2 ), mk.Outline( [ ( -HALF, h ), ( -HALF, -h ) ], [ ( -1.0, 0.0 ) ] * 2 ) ]
	w, x = RECESS[0], HALF - BASE_ROLL[0]
	bottoms = [ [ ( w, -h ), ( x, -h ), ( x, h ), ( w, h ) ], [ ( -x, -h ), ( -w, -h ), ( -w, h ), ( -x, h ) ] ]
	return base( sides, [ ( h, 1 ), ( -h, -1 ) ], bottoms, ( -h, h, False ) )


def screw_heads( points ):
	"""Chrome pan heads on top of the dome, sitting on its slope."""
	m = mk.Mesh()
	for x, y in points:
		z = top_z( HALF - abs( x ) )
		head = mk.Mesh()
		g = head.group( 60 )
		ring = [ ( 0.17 * math.cos( a ), 0.17 * math.sin( a ) ) for a in np.radians( np.arange( 0, 360, 45 ) + 22.5 ) ]
		top = [ ( 0.12 * math.cos( a ), 0.12 * math.sin( a ) ) for a in np.radians( np.arange( 0, 360, 45 ) + 22.5 ) ]
		mk.loft( head, "chrome", g, [ [ ( *p, z - 0.01 ) for p in ring ], [ ( *p, z + 0.045 ) for p in ring ], [ ( *p, z + 0.07 ) for p in top ] ] )
		mk.cap( head, "detail", head.group( 0 ), [ ( *p, z + 0.07 ) for p in top ],
			uv = lambda i, p: detail_uv( "screw", 0.5 + p[0] / 0.34, 0.5 - p[1] / 0.34 ) )
		m.add( head, mk.translate( x, y ) )
	return m


def plate( m, pieces, uv_box, region ):
	"""The aluminum lighthead plate: flat pieces 0.03 thick, the top mapped onto
	region over uv_box ( x0, x1, y0, y1 ), the rear at the region's left and y1 at
	its top."""
	x0, x1, y0, y1 = uv_box
	top_uv = lambda x, y: detail_uv( region, ( x - x0 ) / ( x1 - x0 ), ( y1 - y ) / ( y1 - y0 ) )
	for poly in pieces:
		mk.fill( m, "detail", m.group( 1 ), poly, 0.56, True, top_uv )
		mk.fill( m, "aluminum", m.group( 1 ), poly, 0.53, False )
		pts = np.array( poly, dtype = float )
		g = m.group( 1 )
		for i in range( len( pts ) ):
			a, b = pts[i], pts[( i + 1 ) % len( pts )]
			m.quad( "aluminum", g, ( ( *a, 0.53 ), ( *b, 0.53 ), ( *b, 0.56 ), ( *a, 0.56 ) ), ( ( 0, 0 ), ( 1, 0 ), ( 1, 1 ), ( 0, 1 ) ) )


def dome_mount( m, ys, reach = 3.0 ):
	"""Whelen's dome mount bracket, across the bar at ys: a hub on a post up from the
	floor, and an arm rising from it to a boss under each of the dome's screws."""
	g = m.group( 30 )
	hub_z = 1.95
	ubox( m, "base", g, ( -0.2, ys - 0.2, FLOOR ), ( 0.2, ys + 0.2, hub_z ), "xXyY" )
	hub = mk.Mesh()
	mk.cylinder( hub, "base", hub.group( 50 ), 0.32, hub_z - 0.05, hub_z + 0.16, n = 10 )
	m.add( hub, mk.translate( 0, ys ) )
	for sx in ( -1, 1 ):
		boss_top = top_z( HALF - reach ) - 0.09
		mk.beam( m, "base", g, ( sx * 0.25, ys, hub_z + 0.06 ), ( sx * ( reach - 0.15 ), ys, boss_top - 0.22 ), 0.24, 0.15 )
		boss = mk.Mesh()
		mk.cylinder( boss, "base", boss.group( 50 ), 0.2, boss_top - 0.42, boss_top, n = 10 )
		m.add( boss, mk.translate( sx * reach, ys ) )


def end_interior():
	m = mk.Mesh()
	g = m.group( 30 )
	inner = end_outline().inset( 0.18 )
	# The channel down the middle that the wiring runs in
	for x in ( -1.1, 1.1 ):
		ubox( m, "base", g, ( x - 0.04, GAP + 0.18, FLOOR ), ( x + 0.04, END_LEN - 4.2, 0.5 ), "xXyYZ" )
	# Ribs fanning out across the rounded end
	center = np.array( ( 0.0, END_LEN - 3.0 ) )
	for a in ( -70, -35, 0, 35, 70 ):
		d = np.array( ( math.sin( math.radians( a ) ), math.cos( math.radians( a ) ) ) )
		reach = ray_hit( inner, center, d )
		rib = mk.Mesh()
		ubox( rib, "base", rib.group( 30 ), ( -0.04, 0.9, FLOOR ), ( 0.04, reach, 0.5 ), "xXyZ" )
		m.add( rib, mk.chain( mk.translate( *center ), mk.rotate_z( -a ) ) )
	# Ribs across the floor at the sides
	for y in ( 4.0, 9.5, 15.0 ):
		for x0, x1 in ( ( 1.14, HALF - 0.18 ), ( -HALF + 0.18, -1.14 ) ):
			ubox( m, "base", g, ( x0, y - 0.04, FLOOR ), ( x1, y + 0.04, 0.42 ), "yYZ" )
	# The lighthead plate, open over the channel
	a = GAP + 0.3
	pieces = [
		[ ( 1.2, a ), ( 4.6, a ), ( 4.6, 16.0 ), ( 1.2, 16.0 ) ],
		[ ( -4.6, a ), ( -1.2, a ), ( -1.2, 16.0 ), ( -4.6, 16.0 ) ],
		[ ( -1.2, a ), ( 1.2, a ), ( 1.2, a + 0.8 ), ( -1.2, a + 0.8 ) ],
		[ ( -1.2, 15.0 ), ( 1.2, 15.0 ), ( 1.2, 16.0 ), ( -1.2, 16.0 ) ],
		[ ( -4.6, 16.0 ), ( 4.6, 16.0 ), ( 1.6, 18.2 ), ( -1.6, 18.2 ) ],
	]
	plate( m, pieces, ( -4.6, 4.6, a, 18.2 ), "plate" )
	for x in ( -2.9, 2.9 ):
		for y in ( 2.0, 8.0, 14.0 ):
			ubox( m, "base", g, ( x - 0.15, y - 0.15, FLOOR ), ( x + 0.15, y + 0.15, 0.53 ), "xXyY" )
	# Brackets for the dome's screws
	for u in sorted( { u for u, x in END_SCREWS } ):
		dome_mount( m, END_LEN - u )
	# The cable grommet
	grommet = mk.Mesh()
	mk.cylinder( grommet, "base", grommet.group( 50 ), 0.7, FLOOR, FLOOR + 0.18, n = 12, caps = ( False, True ) )
	mk.cylinder( grommet, "detail", grommet.group( 50 ), 0.32, FLOOR + 0.18, FLOOR + 0.2, n = 12, caps = ( False, True ),
		uv = solid_uv( "dark" ), cap_uv = solid_uv( "dark" ) )
	m.add( grommet, mk.translate( 0, 5.5 ) )
	return m


def center_interior():
	m = mk.Mesh()
	g = m.group( 30 )
	h = CENTER_LEN / 2 - GAP - 0.3
	pieces = [
		[ ( 1.2, -h ), ( 4.6, -h ), ( 4.6, h ), ( 1.2, h ) ],
		[ ( -4.6, -h ), ( -1.2, -h ), ( -1.2, h ), ( -4.6, h ) ],
	]
	plate( m, pieces, ( -4.6, 4.6, -h, h ), "plate_center" )
	for x in ( -1.1, 1.1 ):
		ubox( m, "base", g, ( x - 0.04, -h, FLOOR ), ( x + 0.04, h, 0.5 ), "xXZ" )
	for x in ( -2.9, 2.9 ):
		ubox( m, "base", g, ( x - 0.15, -0.15, FLOOR ), ( x + 0.15, 0.15, 0.53 ), "xXyY" )
	for y in sorted( { y for y, x in CENTER_SCREWS } ):
		dome_mount( m, y )
	return m


def end_section():
	"""An end section but for its dome."""
	m = mk.Mesh()
	m.add( end_base() )
	m.add( end_interior() )
	m.add( screw_heads( [ ( x, END_LEN - u ) for u, x in END_SCREWS ] ) )
	return m


def center_section():
	"""A center section but for its dome."""
	m = mk.Mesh()
	m.add( center_base() )
	m.add( center_interior() )
	m.add( screw_heads( [ ( x, y ) for y, x in CENTER_SCREWS ] ) )
	return m


SEAL_SINK = 0.03        # how far the seal sits below the bases' surface between their cut ends


def seal():
	"""The black seal between two sections, centered on y = 0: a strip round the inside
	of their domes' ends, just under where they roll down to it, on a block filling the
	gap between their bases' cut ends, SEAL_SINK below their surface."""
	m = mk.Mesh()
	r, depth, w = JOINT_RADIUS + 0.01, 0.14, GAP + 0.06
	section = dome_section()
	outer = [ ( x + r * ox, z + r * oz ) for x, z, ox, oz, t in section ]
	inward = [ ( ox, oz ) for x, z, ox, oz, t in section ]
	inner = [ ( x + depth * ox, z + depth * oz ) for ( x, z ), ( ox, oz ) in zip( outer, inward ) ]
	g = m.group( 30 )
	uv = ( ( 0, 0 ), ( 0, 1 ), ( 1, 1 ), ( 1, 0 ) )
	for prof in ( outer, inner[::-1] ):
		for ( x0, z0 ), ( x1, z1 ) in zip( prof, prof[1:] ):
			m.quad( "base", g, ( ( x0, -w, z0 ), ( x0, w, z0 ), ( x1, w, z1 ), ( x1, -w, z1 ) ), uv )
	# Its two sides, against the domes' ends
	gs = m.group( 1 )
	for i in range( len( outer ) - 1 ):
		( ox0, oz0 ), ( ox1, oz1 ) = outer[i], outer[i + 1]
		( ix0, iz0 ), ( ix1, iz1 ) = inner[i], inner[i + 1]
		m.quad( "base", gs, ( ( ox0, w, oz0 ), ( ix0, w, iz0 ), ( ix1, w, iz1 ), ( ox1, w, oz1 ) ), uv )
		m.quad( "base", gs, ( ( ox0, -w, oz0 ), ( ox1, -w, oz1 ), ( ix1, -w, iz1 ), ( ix0, -w, iz0 ) ), uv )
	# The block between the bases, a U across the bar like their section: their
	# outside, SEAL_SINK in along its normals, its walls up to the strip's foot and a
	# little below their floor between them. Its ends sit inside the bases.
	prof = base_profile()[:-3]
	tangent = np.gradient( np.array( prof ), axis = 0 )
	front = []
	for ( d, z ), ( dd, dz ) in zip( prof, tangent ):
		n = mk.normalize( ( -dz, dd ) )   # outward, in ( inset, z )
		front.append( ( HALF - ( d - SEAL_SINK * n[0] ), z - SEAL_SINK * n[1] ) )
	wall = HALF - LIP - r - depth
	front += [ ( HALF - 0.05 - SEAL_SINK, BASE_TOP ), ( wall, BASE_TOP ), ( wall, FLOOR - 0.01 ) ]
	poly = front + [ ( -x, z ) for x, z in front[::-1] ]
	# Notched over the extrusion, like the bases' recess
	w, zb = RECESS[0], front[0][1]
	poly += [ ( -w, zb ), ( -w, RECESS[1] + 0.015 ), ( w, RECESS[1] + 0.015 ), ( w, zb ) ]
	mk.prism_y( m, "base", m.group( 30 ), poly, -GAP - 0.02, GAP + 0.02 )
	return m


# The WHELEN badge on each of the base's ends (photos end on and from above): a molded
# plate on the rolled end, seen end on a trapezoid wider at the top, its lower
# corners well rounded. Its texture region is its top's width by its height.
BADGE_W = ( 1.275, 1.10 )       # half its width at the top, and along its bottom
BADGE_Z = ( 0.075, 0.50 )       # its bottom and its top, up the base's end
BADGE_ROUND = ( 0.04, 0.12 )    # its top corners' rounding, and its bottom corners'
BADGE_T = 0.03


def slab( poly, h0, h1 ):
	"""The part of a convex polygon of ( s, h ) points between heights h0 and h1."""
	for h, above in ( ( h0, True ), ( h1, False ) ):
		out = []
		for i in range( len( poly ) ):
			p, q = poly[i], poly[( i + 1 ) % len( poly )]
			p_in, q_in = ( p[1] >= h ) == above, ( q[1] >= h ) == above
			if p_in:
				out.append( p )
			if p_in != q_in:
				t = ( h - p[1] ) / ( q[1] - p[1] )
				out.append( ( p[0] + t * ( q[0] - p[0] ), h ) )
		poly = out
	return poly


def badge():
	"""The WHELEN badge on the end of the base, built facing +X with the bar's end at
	x = 0, its text reading toward +Y: a plate BADGE_T thick on the base's rolled end,
	mapped as it is seen end on."""
	m = mk.Mesh()
	( wt, wb ), ( z0, z1 ), ( rt, rb ) = BADGE_W, BADGE_Z, BADGE_ROUND
	# The base's end at a height, and the badge's face BADGE_T out from it along its normals
	ex, ez = BASE_ROLL
	a = np.radians( np.linspace( 0.0, 90.0, 91 ) )
	d, z = ex * ( 1 - np.sin( a ) ), ez * ( 1 - np.cos( a ) )
	nd, nz = -ez * np.sin( a ), -ex * np.cos( a )
	k = np.hypot( nd, nz )
	nd, nz = nd / k, nz / k

	def at( t ):
		"""( s, h ) on the end view to a point t out from the base's end."""
		zz, dd = z + t * nz, d + t * nd
		return lambda s, h: ( -float( np.interp( h, zz, dd ) ), s, h )
	back, face = at( 0.0 ), at( BADGE_T )
	outline = bevel( [ ( -wb, z0 ), ( wb, z0 ), ( wt, z1 ), ( -wt, z1 ) ], [ rb, rb, rt, rt ] )
	uv = lambda s, h: detail_uv( "badge", 0.5 + s / ( 2 * wt ), ( z1 - h ) / ( z1 - z0 ) )
	# The face, in bands up the end so it follows the roll
	g = m.group( 30 )
	levels = np.linspace( z0, z1, 9 )
	for h0, h1 in zip( levels, levels[1:] ):
		band = slab( outline, h0, h1 )
		for tri in mk.triangulate( band ):
			pts = [ band[i] for i in tri ]
			m.tri( "detail", g, [ face( *p ) for p in pts ], [ uv( *p ) for p in pts ] )
	# Its edge
	g = m.group( 50 )
	edge = detail_uv( "badge", 0.5, 0.03 )
	for i in range( len( outline ) ):
		p, q = outline[i], outline[( i + 1 ) % len( outline )]
		m.quad( "detail", g, ( back( *p ), back( *q ), face( *q ), face( *p ) ), ( edge, ) * 4 )
	return m


# ---------------------------------------------------------------------------
# Modules, built facing +X with the middle of their face at the origin
# ---------------------------------------------------------------------------

def stadium( half_len, half_h, n = 6 ):
	"""A pill in the YZ plane, counterclockwise seen from +X."""
	r = half_h
	c = half_len - r
	pts = []
	for i in range( n + 1 ):
		a = math.radians( -90 + 180 * i / n )
		pts.append( ( c + r * math.cos( a ), r * math.sin( a ) ) )
	for i in range( n + 1 ):
		a = math.radians( 90 + 180 * i / n )
		pts.append( ( -c + r * math.cos( a ), r * math.sin( a ) ) )
	return pts


def rounded_square( hw, hh, r, n = 3 ):
	"""A rounded rectangle in the YZ plane, counterclockwise seen from +X."""
	pts = []
	for cx, cy, a0 in ( ( hw - r, hh - r, 0 ), ( -hw + r, hh - r, 90 ), ( -hw + r, -hh + r, 180 ), ( hw - r, -hh + r, 270 ) ):
		for i in range( n + 1 ):
			a = math.radians( a0 + 90 * i / n )
			pts.append( ( cx + r * math.cos( a ), cy + r * math.sin( a ) ) )
	return pts


def square_around( hw, hh, r, n = 3 ):
	"""The rectangle around rounded_square( hw, hh, r, n ), point for point."""
	pts = []
	for sx, sy in ( ( 1, 1 ), ( -1, 1 ), ( -1, -1 ), ( 1, -1 ) ):
		for i in range( n + 1 ):
			if i == 0:
				p = ( sx * hw, sy * ( hh - r ) ) if sx * sy > 0 else ( sx * ( hw - r ), sy * hh )
			elif i == n:
				p = ( sx * ( hw - r ), sy * hh ) if sx * sy > 0 else ( sx * hw, sy * ( hh - r ) )
			else:
				p = ( sx * hw, sy * hh )
			pts.append( p )
	return pts


def at( x, loop ):
	return [ ( x, y, z ) for y, z in loop ]


def rod( m, mat, r, y0, y1, x, z, n = 8 ):
	"""A cylinder along Y."""
	c = mk.Mesh()
	mk.cylinder( c, mat, c.group( 50 ), r, y0, y1, n = n, uv = lambda i, k: ( i / n, k ) )
	# cylinder runs along Z: turn Z onto Y
	m.add( c, mk.chain( mk.translate( x, 0, z ), mk.rotate_x( -90 ) ) )


def screw_x( m, x, y, z, r = 0.075, h = 0.05 ):
	"""A chrome screw head facing +X, its seat at x."""
	s = mk.Mesh()
	mk.cylinder( s, "chrome", s.group( 60 ), r, 0.0, h, n = 8, caps = ( False, True ) )
	m.add( s, mk.chain( mk.translate( x, y, z ), mk.rotate_y( 90 ) ) )


# A module's bracket stands on the lighthead plate (its top is at 0.56)
BRACKET_BOTTOM = 0.565 - MODULE_Z


def bracket( m, x_back, half_w, top, foot = 0.75, bottom = BRACKET_BOTTOM ):
	"""A module's aluminum L-bracket: a plate up the module's back to top, and a foot
	back from its bottom, screwed down to the lighthead plate."""
	g = m.group( 20 )
	t = 0.04
	ubox( m, "aluminum", g, ( x_back - t, -half_w, bottom ), ( x_back, half_w, top ) )
	ubox( m, "aluminum", g, ( x_back - foot, -half_w, bottom ), ( x_back - t, half_w, bottom + t ), "xyYZ" )
	# Its stiffening ribs, bent up at the ends of the foot
	for y in ( -half_w, half_w - t ):
		ubox( m, "aluminum", g, ( x_back - foot, y, bottom ), ( x_back - t, y + t, bottom + 0.18 ), "xyYZ" )
	for y in ( -half_w * 0.6, half_w * 0.6 ):
		screw = mk.Mesh()
		mk.cylinder( screw, "chrome", screw.group( 60 ), 0.09, 0.0, 0.05, n = 8 )
		m.add( screw, mk.translate( x_back - foot * 0.55, y, bottom + t ) )


def wires( m, start, colors, toward, length = 1.4, drop = None ):
	"""Wires from a connector at start, looping back (toward, a horizontal
	direction) and down onto the lighthead plate: one per color, side by side."""
	drop = BRACKET_BOTTOM + 0.05 if drop is None else drop
	b = mk.normalize( ( *toward, 0.0 ) )
	side = np.array( ( -b[1], b[0], 0.0 ) )
	s = np.asarray( start, dtype = float )
	for k, color in enumerate( colors ):
		o = side * 0.07 * ( k - ( len( colors ) - 1 ) / 2 )
		path = [ s + o, s + o + b * 0.25 + ( 0, 0, 0.12 ), s + o + b * 0.55 + ( 0, 0, 0.05 ), s + o * 1.5 + b * 0.75 + ( 0, 0, ( drop - s[2] ) * 0.6 ),
			np.array( ( *( s + o * 2 + b * 0.95 )[:2], drop ) ), np.array( ( *( s + o * 2 + b * length )[:2], drop ) ) ]
		mk.tube( m, "detail", m.group( 60 ), path, 0.03, n = 5, uv = solid_uv( color ), caps = False )


def molex( m, x_back, y, z ):
	"""A white Molex connector on the back of a module's board, its face toward -x."""
	lo, hi = ( x_back - 0.2, y - 0.2, z - 0.11 ), ( x_back, y + 0.2, z + 0.11 )
	ubox( m, "detail", m.group( 20 ), lo, hi, "xyYzZ", face_region_uv( "x", "molex", lo, hi, "white" ) )


def paraboloid( r_mouth, r_back, steps = ( 0.0, 0.22, 0.48, 0.74, 1.0 ) ):
	"""A parabolic reflector's radius, mouth to back: ( fraction of its depth, radius )."""
	return [ ( t, math.sqrt( r_mouth ** 2 - t * ( r_mouth ** 2 - r_back ** 2 ) ) ) for t in steps ]


def linear_loops( half_len, half_h, depth, x0 = 0.0, k = 1.0 ):
	"""A linear module's reflector, mouth to back: a pill narrowing like a parabola,
	its straight run kept."""
	c = half_len - half_h
	return [ at( x0 - t * depth, stadium( ( c + r ) * k, r * k ) ) for t, r in paraboloid( half_h, half_h * 0.42 ) ]


# A rod's LED strip: how far short of the rod's ends it stops, and its thickness. Its
# face is on the rod's axis.
STRIP = ( 0.05, 0.03 )


def linear_rod( half_len, depth ):
	"""A linear module's rod: half its length, its radius, its axis behind the mouth,
	and half the height of the LED strip inside it."""
	return half_len - 0.5, 0.15, depth * 0.45, 0.065


def linear_module( half_len = 2.32, half_h = 0.6, depth = 1.1, board = "pcb_linear" ):
	"""A linear (LIN6) module: a chrome pill reflector with a clear rod down it, the
	LEDs on a strip inside the rod, its board behind with a connector and wires, on
	an L-bracket."""
	m = mk.Mesh()
	loops = linear_loops( half_len, half_h, depth )
	back = loops[-1]
	outer_mouth = stadium( half_len + 0.05, half_h + 0.05 )
	outer_back = stadium( half_len - half_h + half_h * 0.42 + 0.05, half_h * 0.42 + 0.05 )
	n = len( loops[0] )
	mk.loft( m, "reflector", m.group( 30 ), loops, uv = lambda i, k: ( i / n, k / ( len( loops ) - 1 ) ) )
	mk.loft( m, "chrome", m.group( 60 ), [ at( -depth - 0.03, outer_back ), at( 0.0, outer_mouth ) ], uv = lambda i, k: ( i / n, k ) )
	mk.loft( m, "chrome", m.group( 10 ), [ at( 0.0, outer_mouth ), loops[0] ], uv = lambda i, k: ( i / n, k ) )
	mk.cap( m, "detail", m.group( 0 ), back, uv = solid_uv( "dark" ) )
	mk.cap( m, "chrome", m.group( 0 ), at( -depth - 0.03, outer_back ), flip = True )
	lo, hi = ( -depth - 0.1, -half_len - 0.08, -half_h - 0.06 ), ( -depth - 0.03, half_len + 0.08, half_h + 0.06 )
	ubox( m, "detail", m.group( 20 ), lo, hi, "xyYzZ", face_region_uv( "x", board, lo, hi ) )
	# The rod, and the LED strip inside it facing out
	run, r, back, strip = linear_rod( half_len, depth )
	xr = -back
	rod( m, "optic", r, -run, run, xr, 0.0 )
	slo, shi = ( xr - STRIP[1], -run + STRIP[0], -strip ), ( xr, run - STRIP[0], strip )
	ubox( m, "detail", m.group( 20 ), slo, shi, "XxzZ", face_region_uv( "X", "led_strip", slo, shi ) )
	for y in ( -run, run ):
		ubox( m, "detail", m.group( 20 ), ( xr - 0.17, y - 0.04, -0.17 ), ( xr + 0.17, y + 0.04, 0.17 ), "xXyYzZ", lambda f, p: detail_uv( "dark", 0.5, 0.5 ) )
	molex( m, -depth - 0.1, -half_len + 0.6, 0.22 )
	wires( m, ( -depth - 0.3, -half_len + 0.6, 0.22 ), ( "white", "dark" ), ( -1.0, 0.0 ) )
	bracket( m, -depth - 0.1, half_len - 0.25, -0.3 )
	return m


def rod_light( m, mat, run, r, x, strip, n, uv ):
	"""The lit core of a module's rod (half its length run, its radius r, its axis at
	x, n sides): a tube round the LED strip inside it (strip: half its height). The
	strip is not part of the reflector and stands in front of it, so without this it
	stays a dark bar across the lit reflector. The core is LIFT inside the rod, sided
	and turned as the rod is; the rod is clear and drawn over it. uv( along, down )
	maps it as it is seen from in front, both from 0 to 1."""
	radius = r - LIFT
	reach = math.hypot( strip, STRIP[1] )
	if radius * math.cos( math.pi / n ) <= reach:
		sys.exit( "rod_light: a core of radius %.3f inside a rod of %.3f does not cover its LED strip, which reaches %.3f from the rod's axis" % ( radius, r, reach ) )
	half = run - STRIP[0]
	ring = mk.circle( radius, n, 180.0 / n )
	c = mk.Mesh()
	# As rod(): a cylinder along Z turned onto Y, which puts a ring's point ( a, b ) at x = a, z = -b
	mk.cylinder( c, mat, c.group( 50 ), radius, -half, half, n = n, caps = ( False, False ),
		uv = lambda i, k: uv( k, 0.5 + ring[i % n][1] / ( 2 * radius ) ) )
	m.add( c, mk.chain( mk.translate( x, 0, 0 ), mk.rotate_x( -90 ) ) )


def linear_light( half_len, half_h, depth, size, rect, bar, mat ):
	"""The lit face of a linear module: its reflector, lifted and mapped onto a 2D
	light's pill, and its rod's core, mapped onto the pill's bar."""
	m = mk.Mesh()
	uv = lambda p: rect_uv( size, rect, 0.5 + p[1] / ( 2 * half_len ), 0.5 - p[2] / ( 2 * half_h ) )
	loops = linear_loops( half_len, half_h, depth, LIFT, 0.97 )
	g = m.group( 60 )
	for a, b in zip( loops, loops[1:] ):
		for i in range( len( a ) ):
			j = ( i + 1 ) % len( a )
			pts = ( a[i], a[j], b[j], b[i] )
			m.quad( mat, g, pts, [ uv( p ) for p in pts ] )
	mk.cap( m, mat, m.group( 0 ), loops[-1], uv = lambda i, p: uv( loops[-1][i] ) )
	run, r, back, strip = linear_rod( half_len, depth )
	rod_light( m, mat, run, r, -back, strip, 8, lambda fx, fy: rect_uv( size, bar, fx, fy ) )
	return m


# A Con-3 (Whelen 14615 sheet 4: items 26/27 the reflector sub-assembly, 28 its
# lens-optic, 29 its screws; and photos), built facing +X with the reflector's mouth
# at x = 0. Its lengths are scaled off the drawing (6.125" a center section):
#   the reflector is one chrome molding: a body with a flat top and bottom, and three
#     round cups through it, each a paraboloid from its mouth to a seat round its LED.
#     The cups are wider than the body is tall, so their rims stand clear of its top
#     and bottom as scallops, and they nearly meet between them;
#   the board is screwed to its back;
#   the lens-optic is a shallow clear tray over the mouths, fluted upright, taller than
#     the body, its corners cut off, held by a latch at one end and a hinge at the other.
CON3_CUPS = ( -1.52, 0.0, 1.52 )    # the cups' middles along the module
CUP_R = 0.72            # a cup's radius at its mouth
CUP_SEAT = 0.26         # and at its back, round the LED
CUP_DEPTH = 0.75
CUP_WALL = 0.04         # a cup's wall, where it stands clear of the body
CUP_SIDES = 16
CUP_STEPS = ( 0.0, 0.14, 0.3, 0.48, 0.66, 0.84, 1.0 )   # its rings, mouth to back, as fractions of its depth
CON3_BODY = ( 2.28, 0.515, 0.85 )   # the reflector's body: half its length, half its height, its depth
CON3_BOARD = ( 2.345, 0.555, 0.06 ) # the board: half its length, half its height, its thickness
CON3_LENS = ( 2.155, 0.70, 0.25 )   # the lens: half its length, half its height, how far its face stands off the mouths
CON3_LENS_CLIP = ( ( 0.44, 0.38 ), ( 0.25, 0.24 ) )     # its cut corners, top and bottom: ( along, up )
CON3_DROP = 0.08        # a Con-3 sits this far below MODULE_Z, its lens just clear of the plate and the dome


def cup_radius( f ):
	"""A cup's radius f of the way from its mouth to its back: a paraboloid."""
	return math.sqrt( CUP_R ** 2 - f * ( CUP_R ** 2 - CUP_SEAT ** 2 ) )


def cup_ring( r, x, y = 0.0, z = 0.0 ):
	"""A circle in the YZ plane round ( y, z ), counterclockwise seen from +X, from +Y."""
	return [ ( x, y + a, z + b ) for a, b in mk.circle( r, CUP_SIDES ) ]


def con3_cup_loops( x0 = 0.0, k = 1.0 ):
	"""A Con-3 cup's rings, mouth to back."""
	return [ cup_ring( cup_radius( f ) * k, x0 - f * CUP_DEPTH ) for f in CUP_STEPS ]


def face_x( m, mat, g, poly, x, uv = None ):
	"""A flat polygon of ( y, z ) points at x, facing +X."""
	if uv is None:
		uv = lambda y, z: ( y, z )
	pts = [ tuple( p ) for p in poly ]
	for tri in mk.triangulate( pts ):
		m.tri( mat, g, [ ( x, *pts[i] ) for i in tri ], [ uv( *pts[i] ) for i in tri ] )


def con3_lens_outline():
	"""The lens's face: ( y, z ) points, counterclockwise seen from +X."""
	L, H, d = CON3_LENS
	( ta, tu ), ( ba, bu ) = CON3_LENS_CLIP
	return [ ( L, -H + bu ), ( L, H - tu ), ( L - ta, H ), ( -L + ta, H ), ( -L, H - tu ), ( -L, -H + bu ), ( -L + ba, -H ), ( L - ba, -H ) ]


def con3_reflector():
	"""A Con-3's reflector: the body and its three cups."""
	m = mk.Mesh()
	L, h, depth = CON3_BODY
	n = CUP_SIDES
	ro = CUP_R + CUP_WALL
	gc = m.group( 20 )
	for yc in CON3_CUPS:
		cup = mk.Mesh()
		loops = con3_cup_loops()
		mk.loft( cup, "reflector", cup.group( 40 ), loops, uv = lambda i, k: ( i / n, k / ( len( loops ) - 1 ) ) )
		# The seat round the LED (0.26" from its middle) maps inside the led region
		mk.cap( cup, "detail", cup.group( 0 ), loops[-1], uv = lambda i, p: detail_uv( "led", 0.5 + p[0] / 0.56, 0.5 - p[1] / 0.56 ) )
		# Its rim, and the outside of its wall where it stands clear of the body's top
		# and bottom: from the mouth back to the ring that has sunk into the body
		inner, outer = loops[0], cup_ring( ro, 0.0 )
		g = cup.group( 10 )
		for i in range( n ):
			j = ( i + 1 ) % n
			cup.quad( "chrome", g, ( inner[i], outer[i], outer[j], inner[j] ), ( ( 0, 0 ), ( 0, 1 ), ( 1, 1 ), ( 1, 0 ) ) )
		shell = []
		for f in CUP_STEPS:
			shell.append( cup_ring( cup_radius( f ) + CUP_WALL, -f * CUP_DEPTH ) )
			if cup_radius( f ) + CUP_WALL < h:
				break
		gs = cup.group( 40 )
		for first in ( 1, n // 2 + 1 ):         # the top's arc, then the bottom's
			arcs = [ ring[first:first + n // 2 - 1] for ring in shell[::-1] ]
			mk.loft( cup, "chrome", gs, arcs, closed = False, uv = lambda i, k: ( i / n, k / len( shell ) ) )
		m.add( cup, mk.translate( 0, yc, 0 ) )
	# The body's front, between the cups' rims: above and below where two rims touch
	rim = mk.circle( ro, n )
	cross = None
	for a, b in zip( rim, rim[1:] ):
		if a[1] < h <= b[1]:
			t = ( h - a[1] ) / ( b[1] - a[1] )
			cross = [ p for p in rim if 0 <= p[1] <= a[1] and p[0] > 0 ] + [ ( a[0] + t * ( b[0] - a[0] ), h ) ]
	edges = [ -L ] + [ y for y in CON3_CUPS ] + [ L ]
	for sz in ( 1, -1 ):
		for k in range( len( edges ) - 1 ):
			left, right = edges[k], edges[k + 1]
			poly = []
			if k > 0:
				poly += [ ( left + y, sz * z ) for y, z in cross ]
			else:
				poly += [ ( left, 0.0 ), ( left, sz * h ) ]
			if k < len( edges ) - 2:
				poly += [ ( right - y, sz * z ) for y, z in cross[::-1] ]
			else:
				poly += [ ( right, sz * h ), ( right, 0.0 ) ]
			if abs( mk._area2( np.array( poly ) ) ) > 1e-6:
				face_x( m, "chrome", gc, poly, 0.0 )
	# Its top and bottom, notched where the cups come up through them. A notch runs
	# inside a cup's wall, between its two sides.
	edge = [ ( -depth, -L ), ( 0.0, -L ) ]
	f_end = ( CUP_R ** 2 - ( h - 0.012 ) ** 2 ) / ( CUP_R ** 2 - CUP_SEAT ** 2 )
	for yc in CON3_CUPS:
		fs = np.linspace( 0.0, f_end, 6 )
		ws = [ math.sqrt( max( ( cup_radius( f ) + 0.012 ) ** 2 - h * h, 0.0 ) ) for f in fs ]
		edge += [ ( -f * CUP_DEPTH, yc - w ) for f, w in zip( fs, ws ) ]
		edge += [ ( -f * CUP_DEPTH, yc + w ) for f, w in zip( fs[-2::-1], ws[-2::-1] ) ]
	edge += [ ( 0.0, L ), ( -depth, L ) ]
	mk.fill( m, "chrome", m.group( 1 ), edge, h, True )
	mk.fill( m, "chrome", m.group( 1 ), edge, -h, False )
	ubox( m, "chrome", gc, ( -depth, -L, -h ), ( 0.0, L, h ), "yY" )
	# The screws down through its top (item 29)
	for y in ( -0.76, 0.76 ):
		screw = mk.Mesh()
		mk.cylinder( screw, "chrome", screw.group( 60 ), 0.085, h, h + 0.045, n = 8, caps = ( False, True ) )
		m.add( screw, mk.translate( -0.62, y, 0 ) )
	return m


def con3_lens():
	"""A Con-3's lens-optic: its fluted face (con3_lens.vtf spans it once), its sides
	back to the reflector, and its latch and hinge."""
	m = mk.Mesh()
	L, H, d = CON3_LENS
	outline = con3_lens_outline()
	uv = lambda y, z: ( 0.5 + y / ( 2 * L ), 0.5 + z / ( 2 * H ) )
	face_x( m, "con3_lens", m.group( 1 ), outline, d, uv )
	g = m.group( 20 )
	for i in range( len( outline ) ):
		a, b = outline[i], outline[( i + 1 ) % len( outline )]
		# A side carries its edge of the face back, so the flutes run over the top and bottom
		m.quad( "con3_lens", g, ( ( d, *a ), ( 0.01, *a ), ( 0.01, *b ), ( d, *b ) ), ( uv( *a ), uv( *a ), uv( *b ), uv( *b ) ) )
	spot = lambda f, p: uv( L, 0.0 )
	body = CON3_BODY[0]
	# The latch: out from the face's end and back round the reflector's
	ubox( m, "con3_lens", g, ( 0.01, -body - 0.06, -0.18 ), ( 0.13, -L, 0.18 ), "xXyzZ", spot )
	ubox( m, "con3_lens", g, ( -0.36, -body - 0.06, -0.18 ), ( 0.01, -body - 0.015, 0.18 ), "xyYzZ", spot )
	# The hinge
	ubox( m, "con3_lens", g, ( -0.08, L, -0.3 ), ( 0.11, body + 0.05, 0.3 ), "xXYzZ", spot )
	return m


def con3_module():
	"""A Con-3: its chrome reflector behind its fluted lens, its board behind with a
	connector and wires, on an L-bracket. Built CON3_SETBACK behind the module's face
	and CON3_DROP below it, so its lens clears the dome."""
	m = mk.Mesh()
	m.add( con3_reflector() )
	m.add( con3_lens() )
	depth = CON3_BODY[2]
	bl, bh, bt = CON3_BOARD
	lo, hi = ( -depth - bt, -bl, -bh ), ( -depth, bl, bh )
	ubox( m, "detail", m.group( 20 ), lo, hi, "xXyYzZ", face_region_uv( "x", "pcb_con3", lo, hi ) )
	back = -depth - bt
	molex( m, back, bl - 0.55, 0.22 )
	wires( m, ( back - 0.2, bl - 0.55, 0.22 ), ( "green", "dark" ), ( -1.0, 0.0 ), drop = BRACKET_BOTTOM + CON3_DROP + 0.05 )
	bracket( m, back, bl - 0.4, -0.2, bottom = BRACKET_BOTTOM + CON3_DROP )
	return m.moved( mk.translate( -CON3_SETBACK, 0, -CON3_DROP ) )


def con3_light( mat ):
	"""The lit face of a Con-3: its cups, lifted and mapped onto a 2D light's disc."""
	m = mk.Mesh()
	for y in CON3_CUPS:
		loops = con3_cup_loops( LIFT, 0.97 )
		uv = lambda p: rect_uv( ( 128, 128 ), LED_DISCS["bottom"], 0.5 + p[1] / ( 2 * CUP_R ), 0.5 - p[2] / ( 2 * CUP_R ) )
		g = m.group( 60 )
		move = lambda p, y = y: ( p[0] - CON3_SETBACK, p[1] + y, p[2] - CON3_DROP )
		for a, b in zip( loops, loops[1:] ):
			for i in range( len( a ) ):
				j = ( i + 1 ) % len( a )
				pts = ( a[i], a[j], b[j], b[i] )
				m.quad( mat, g, [ move( p ) for p in pts ], [ uv( p ) for p in pts ] )
		back = loops[-1]
		mk.cap( m, mat, m.group( 0 ), [ move( p ) for p in back ], uv = lambda i, p, l = back, f = uv: f( l[i] ) )
	return m


# An LR11 (takedown or alley light; photos), built facing +X with its lenses' faces
# just ahead of x = 0: a small board with three LEDs, and a clear optic held off it on
# three screws: a plate with a cone behind each lens, narrowing back onto its LED.
# The LEDs painted on the board (pcb_lr11), their emitters, the cones, the lenses
# and the lit discs all sit at LR11_LENSES, and the screws at LR11_SCREWS.
LR11_LENSES = ( ( "right", 0.41, 0.25 ), ( "left", -0.41, 0.25 ), ( "bottom", 0.0, -0.34 ) )  # disc, y, z (measured through the dome end on)
LR11_LENS_R = 0.28
LR11_SCREWS = ( ( -0.62, -0.45 ), ( 0.62, -0.45 ), ( 0.0, 0.46 ) )
LR11_BOARD = ( ( -0.42, -0.9, -0.7 ), ( -0.36, 0.9, 0.62 ) )
LR11_PLATE = ( ( -0.11, -0.8, -0.65 ), ( -0.02, 0.8, 0.57 ) )
# clear.vtf is a ramp up its height: v 0 the light, nearly opaque look of an edge
# catching the light, v 1 the plain clear of a face
CLEAR_EDGE, CLEAR_RIM, CLEAR_FACE, CLEAR_DEEP = 0.04, 0.3, 0.7, 0.96


def lr11_module():
	"""An LR11: its board, its LEDs and its clear optic, on an L-bracket."""
	m = mk.Mesh()
	lo, hi = LR11_BOARD
	ubox( m, "detail", m.group( 20 ), lo, hi, "XyYzZ", face_region_uv( "X", "pcb_lr11", lo, hi ) )
	# The plate: its edges light, and a light border round its face
	( x0, y0, z0 ), ( x1, y1, z1 ) = LR11_PLATE
	g = m.group( 20 )
	ubox( m, "clear", g, ( x0, y0, z0 ), ( x1, y1, z1 ), "xyYzZ", lambda f, p: ( 0.5, CLEAR_EDGE ) )
	b = 0.07
	outer = [ ( y1, z0 ), ( y1, z1 ), ( y0, z1 ), ( y0, z0 ) ]
	inner = [ ( y1 - b, z0 + b ), ( y1 - b, z1 - b ), ( y0 + b, z1 - b ), ( y0 + b, z0 + b ) ]
	for i in range( 4 ):
		j = ( i + 1 ) % 4
		m.quad( "clear", g, ( ( x1, *outer[i] ), ( x1, *outer[j] ), ( x1, *inner[j] ), ( x1, *inner[i] ) ),
			( ( 0.0, CLEAR_EDGE ), ( 1.0, CLEAR_EDGE ), ( 1.0, CLEAR_FACE ), ( 0.0, CLEAR_FACE ) ) )
	face_x( m, "clear", g, inner, x1, lambda y, z: ( 0.5, CLEAR_FACE ) )
	n = 12
	ring = mk.circle( 1.0, n )
	for disc, y, z in LR11_LENSES:
		part = mk.Mesh()
		gl = part.group( 60 )
		# The lens, standing off the plate's face
		r = LR11_LENS_R
		loops = [ [ ( x1, a * r, b * r ) for a, b in ring ], [ ( x1 + 0.06, a * r, b * r ) for a, b in ring ], [ ( x1 + 0.09, a * r * 0.68, b * r * 0.68 ) for a, b in ring ] ]
		vs = ( CLEAR_EDGE, CLEAR_RIM, CLEAR_FACE )
		mk.loft( part, "clear", gl, loops, uv = lambda i, k: ( i / n, vs[k] ) )
		mk.cap( part, "clear", part.group( 0 ), loops[-1], uv = lambda i, p: ( 0.5, CLEAR_FACE ) )
		# The cone behind it, down to the LED: its outside, and its inside as it is seen
		# from in front, darkening toward the LED
		back = lo[0] + 0.075
		cone = [ [ ( x0, a * r, b * r ) for a, b in ring ], [ ( back, a * 0.1, b * 0.1 ) for a, b in ring ] ]
		cv = ( CLEAR_EDGE, CLEAR_DEEP )
		mk.loft( part, "clear", gl, cone, uv = lambda i, k: ( i / n, cv[k] ) )
		mk.loft( part, "clear", gl, cone[::-1], uv = lambda i, k: ( i / n, cv[1 - k] ) )
		# The LED's emitter on the board
		ubox( part, "detail", part.group( 0 ), ( hi[0], -0.07, -0.07 ), ( hi[0] + 0.005, 0.07, 0.07 ), "X",
			lambda f, p: detail_uv( "led", 0.5 + p[1] / 0.14, 0.5 - p[2] / 0.14 ) )
		m.add( part, mk.translate( 0, y, z ) )
	# The screws holding the optic off the board
	for y, z in LR11_SCREWS:
		post = mk.Mesh()
		mk.cylinder( post, "chrome", post.group( 60 ), 0.045, hi[0], x0, n = 6, caps = ( False, False ) )
		m.add( post, mk.chain( mk.translate( 0, y, z ), mk.rotate_y( 90 ) ) )
		screw_x( m, x1, y, z, r = 0.07, h = 0.035 )
	bracket( m, lo[0], 0.9, 0.45, foot = 1.0 )
	return m


def lr11_light( mat ):
	m = mk.Mesh()
	r = LR11_LENS_R - 0.02
	k = r / 0.46            # a disc's texture spans a little more than the lens
	for disc, y, z in LR11_LENSES:
		ring = mk.circle( r, 12 )
		loop = [ ( LR11_PLATE[1][0] + 0.09 + LIFT, y + a, z + b ) for a, b in ring ]
		mk.cap( m, mat, m.group( 0 ), loop, uv = lambda i, p, l = loop, y = y, z = z, d = disc:
			rect_uv( ( 128, 128 ), LED_DISCS[d], 0.5 + ( l[i][1] - y ) / k, 0.5 - ( l[i][2] - z ) / k ) )
	return m


# A corner module (Whelen 14615 sheet 4, item 12 "corner LED 6"; photos), built facing
# +X with its mouth at x = 0. Not a pill like the linear modules but a trough of flat
# chrome faces: an upper and a lower one closing in from a tall mouth on a clear rod
# with the LEDs behind it, and a slanted facet at each end; the mouth's two lower
# corners are cut off, and a screw holds each end of the rod. The drawing's mouth is
# 6.0" by 1.57": the model's is as long but CORNER_MOUTH[1] * 2 high, all that fits
# under its dome, which has no thickness to give.
CORNER_MOUTH = ( 3.0, 0.715 )       # half the mouth's length, and half its height
CORNER_CLIP = ( 0.55, 0.57 )        # its lower corners' cut: ( along, up )
CORNER_THROAT = ( 2.5, 0.2, 0.62 )  # the trough's back: half its length, half its height, its depth
CORNER_ROD = ( 2.42, 0.19, 0.47, 0.08 )     # the rod: half its length, its radius, its axis behind the mouth, and half the height of the LED strip inside it
CORNER_DROP = 0.04      # a corner module sits this far below MODULE_Z, clear of the plate and the dome


def hexagon( half_len, half_h, along, up ):
	"""A rectangle in the YZ plane with its two lower corners cut off, counterclockwise
	seen from +X."""
	L, H = half_len, half_h
	return [ ( L, -H + up ), ( L, H ), ( -L, H ), ( -L, -H + up ), ( -L + along, -H ), ( L - along, -H ) ]


def corner_loops( x0 = 0.0, k = 1.0 ):
	"""A corner module's trough: its mouth and its back."""
	l, t, depth = CORNER_THROAT
	mouth = hexagon( CORNER_MOUTH[0] * k, CORNER_MOUTH[1] * k, *CORNER_CLIP )
	return [ at( x0, mouth ), at( x0 - depth, hexagon( l * k, t * k, 0.1, 0.1 ) ) ]


def corner_module():
	"""A corner module: its chrome trough with the rod down it and the LEDs on a strip
	inside the rod, its board behind with a connector and wires, on an L-bracket."""
	m = mk.Mesh()
	( L, H ), ( l, t, depth ) = CORNER_MOUTH, CORNER_THROAT
	run, r, xr, strip = CORNER_ROD
	loops = corner_loops()
	n = len( loops[0] )
	# Flat faces: each its own, so none shades into the next
	mk.loft( m, "reflector", m.group( 5 ), loops, uv = lambda i, k: ( i / n, k ) )
	mk.cap( m, "detail", m.group( 0 ), loops[-1], uv = solid_uv( "dark" ) )
	lip = 0.04
	outer_mouth = [ ( y * ( L + lip ) / L, z * ( H + lip ) / H ) for y, z in hexagon( L, H, *CORNER_CLIP ) ]
	outer_back = [ ( y * ( l + 0.08 ) / l, z * ( t + 0.12 ) / t ) for y, z in hexagon( l, t, 0.1, 0.1 ) ]
	back = -depth - 0.03
	mk.loft( m, "chrome", m.group( 5 ), [ at( back, outer_back ), at( 0.0, outer_mouth ) ], uv = lambda i, k: ( i / n, k ) )
	mk.loft( m, "chrome", m.group( 5 ), [ at( 0.0, outer_mouth ), loops[0] ], uv = lambda i, k: ( i / n, k ) )
	mk.cap( m, "chrome", m.group( 0 ), at( back, outer_back ), flip = True )
	lo, hi = ( back - 0.07, -l - 0.15, -0.42 ), ( back, l + 0.15, 0.42 )
	ubox( m, "detail", m.group( 20 ), lo, hi, "xXyYzZ", face_region_uv( "x", "pcb_linear", lo, hi ) )
	# The rod, the LED strip inside it facing out, and the screw at each of its ends
	rod( m, "optic", r, -run, run, -xr, 0.0, n = 10 )
	slo, shi = ( -xr - STRIP[1], -run + STRIP[0], -strip ), ( -xr, run - STRIP[0], strip )
	ubox( m, "detail", m.group( 20 ), slo, shi, "XxzZ", face_region_uv( "X", "led_strip", slo, shi ) )
	for sy in ( -1, 1 ):
		y = sy * ( run + 0.04 )
		ubox( m, "detail", m.group( 20 ), ( -depth, y - 0.05, -0.2 ), ( -xr + 0.12, y + 0.05, 0.2 ), "xXyYzZ", lambda f, p: detail_uv( "dark", 0.5, 0.5 ) )
		screw_x( m, -xr + 0.12, y, 0.0 )
	molex( m, back - 0.07, -l + 0.5, 0.2 )
	wires( m, ( back - 0.27, -l + 0.5, 0.2 ), ( "white", "dark" ), ( -1.0, 0.0 ), drop = BRACKET_BOTTOM + CORNER_DROP + 0.05 )
	bracket( m, back - 0.07, l - 0.2, -0.3, bottom = BRACKET_BOTTOM + CORNER_DROP )
	return m.moved( mk.translate( 0, 0, -CORNER_DROP ) )


def corner_light( size, rect, bar, mat ):
	"""The lit face of a corner module: its trough, lifted and mapped onto a 2D light's
	pill, and its rod's core, mapped onto the pill's bar."""
	m = mk.Mesh()
	L, H = CORNER_MOUTH
	uv = lambda p: rect_uv( size, rect, 0.5 + p[1] / ( 2 * L ), 0.5 - p[2] / ( 2 * H ) )
	move = lambda p: ( p[0], p[1], p[2] - CORNER_DROP )
	mouth, back = corner_loops( LIFT, 0.97 )
	g = m.group( 5 )
	for i in range( len( mouth ) ):
		j = ( i + 1 ) % len( mouth )
		pts = ( mouth[i], mouth[j], back[j], back[i] )
		m.quad( mat, g, [ move( p ) for p in pts ], [ uv( p ) for p in pts ] )
	mk.cap( m, mat, m.group( 0 ), [ move( p ) for p in back ], uv = lambda i, p: uv( back[i] ) )
	run, r, xr, strip = CORNER_ROD
	core = mk.Mesh()
	rod_light( core, mat, run, r, -xr, strip, 10, lambda fx, fy: rect_uv( size, bar, fx, fy ) )
	m.add( core, mk.translate( 0, 0, -CORNER_DROP ) )
	return m


# ---------------------------------------------------------------------------
# Feet
# ---------------------------------------------------------------------------

# An MKEZ foot, in its own space: x across the bar, y along it with the bar's end toward
# +y, z up from the extrusion's bottom. It is a frame of thin molded walls:
#   the spine, a wall across the bar at the trays' inner side: its top under the
#     bar, its ends sloping down to the trays, a window through its middle with an
#     arch over it;
#   the saddle, a plate reaching in along the bar from the spine's top, under the
#     extrusion, held up by a triangular web each side;
#   a tower each end: a tray reaching out toward the bar's end from the spine's
#     foot, on a rubber pad, braced to the spine by three triangular ribs, one
#     along the window's side and two running out across the bar as well;
#   a tie between the trays under the window.
FOOT_H = 2.08           # the extrusion's bottom to the pads' bottom
FOOT_DROP = 0.04        # the extrusion's bottom, below the base's
SPINE_Y = 2.05          # the spine's outer face, toward the bar's end
SPINE_T = 0.15          # its thickness
SPINE_TOP_X = 4.29      # where the spine's top starts sloping down to a tray
WINDOW_X = 1.855        # half the window's width
WINDOW_TOP = -0.73      # the window's top beside the arch
ARCH = ( 1.408, -1.40 ) # the arch over the window, up through the spine's top: its radius and its center's height
SADDLE_IN = -1.7        # how far in along the bar the saddle reaches
SADDLE_T = 0.07
TRAY_X = 6.15           # a tray's outer end; it runs in to the window
TRAY_Y = 4.45           # a tray's outer side; it runs in to the spine
RIM_Z = -1.27           # the trays' rims
TRAY_FLOOR = -1.54      # their floors
TRAY_BOTTOM = -1.97     # their bottoms, on the pads
RIB_RUN = 1.75          # how far out from the spine the ribs reach a tray's floor
RIBS = ( ( WINDOW_X + 0.05, 0.0 ), ( 2.2, 1.43 ), ( 3.65, 1.61 ) )  # each rib: where it leaves the spine, how far it runs out across the bar
PADS_X = ( 2.59, 3.94, 5.30 )   # the pads' feet under a tray, across the bar


def bevel( pts, radii, steps = 3 ):
	"""A polygon with its corners rounded: radii[i] for corner i (0 keeps it sharp),
	each round a quadratic curve between points radii[i] from the corner."""
	out = []
	n = len( pts )
	for i in range( n ):
		p = np.asarray( pts[i], dtype = float )
		r = radii[i]
		if r <= 0:
			out.append( tuple( p ) )
			continue
		a = p + mk.normalize( np.asarray( pts[i - 1] ) - p ) * r
		b = p + mk.normalize( np.asarray( pts[( i + 1 ) % n] ) - p ) * r
		for k in range( steps + 1 ):
			t = k / steps
			out.append( tuple( ( 1 - t ) ** 2 * a + 2 * ( 1 - t ) * t * p + t * t * b ) )
	return out


def prism_x( m, mat, g, poly_yz, x0, x1 ):
	"""A prism along x, from x0 to x1, of a polygon of ( y, z ) points."""
	part = mk.Mesh()
	mk.prism_y( part, mat, part.group( g ), [ ( -y, z ) for y, z in poly_yz ], x0, x1 )
	m.add( part, mk.rotate_z( -90 ) )


def foot_spine( m ):
	"""The spine's +x half, seen from the bar's end: level under the bar, sloping down
	to the tray at its end, the window and its arch cut out of its middle (the arch
	runs up through the spine's top, so the halves meet only through the saddle)."""
	r, zc = ARCH
	ax = math.sqrt( r * r - ( WINDOW_TOP - zc ) ** 2 )
	cut = math.sqrt( max( r * r - zc * zc, 1e-4 ) )
	a0, a1 = math.degrees( math.atan2( WINDOW_TOP - zc, ax ) ), math.degrees( math.atan2( -zc, cut ) )
	arch = [ ( r * math.cos( math.radians( a ) ), zc + r * math.sin( math.radians( a ) ) ) for a in np.linspace( a0, a1, 7 )[:-1] ]
	end = TRAY_X - 0.14
	outer = [ ( cut, 0.0 ), ( SPINE_TOP_X, 0.0 ), ( end, RIM_Z ), ( end, TRAY_FLOOR ), ( WINDOW_X, TRAY_FLOOR ), ( WINDOW_X, WINDOW_TOP ) ]
	pts = bevel( outer, [ 0, 0.4, 0.12, 0, 0, 0 ] ) + arch
	mk.prism_y( m, "base", m.group( 30 ), pts, SPINE_Y - SPINE_T, SPINE_Y )


def foot_rib( m, x0, dx, t = 0.1 ):
	"""A triangular rib out from the spine's outer face at x0 to a tray's floor,
	running dx out across the bar as it goes."""
	part = mk.Mesh()
	length = math.hypot( dx, RIB_RUN )
	mk.prism_y( part, "base", part.group( 20 ), [ ( 0.0, 0.0 ), ( 0.0, TRAY_FLOOR ), ( length, TRAY_FLOOR ) ], -t / 2, t / 2 )
	f = ( dx / length, RIB_RUN / length, 0.0 )
	m.add( part, mk.frame( ( x0, SPINE_Y, 0.0 ), f, ( f[1], -f[0], 0.0 ), ( 0, 0, 1 ) ) )


def foot_tower( m ):
	"""The +x tower: its tray and pad, and its ribs."""
	y0 = SPINE_Y - SPINE_T
	tray = mk.rounded_rect( WINDOW_X, TRAY_X, y0, TRAY_Y, ( 0.3, 0.15, 0.0, 0.0 ), ( 3, 2, 1, 1 ) )
	# Its rim round the three sides clear of the spine, from the outer end's foot to the
	# window's; under the spine, a plain wall continues the spine's inner face down
	rim = mk.Outline( [ tray.p[-1] ] + list( tray.p[:-1] ), [ ( 1.0, 0.0 ) ] + list( tray.n[:-2] ) + [ ( -1.0, 0.0 ) ] )
	mk.sweep( m, "base", m.group( 40 ), rim, [ ( 0.0, TRAY_BOTTOM ), ( 0.0, RIM_Z - 0.03 ), ( 0.03, RIM_Z ), ( 0.1, RIM_Z ), ( 0.1, TRAY_FLOOR ) ], closed = False )
	m.quad( "base", m.group( 1 ), ( ( WINDOW_X, y0, TRAY_BOTTOM ), ( TRAY_X, y0, TRAY_BOTTOM ), ( TRAY_X, y0, TRAY_FLOOR ), ( WINDOW_X, y0, TRAY_FLOOR ) ),
		( ( 0, 0 ), ( 1, 0 ), ( 1, 1 ), ( 0, 1 ) ) )
	# The rim's cut end, beyond the spine's
	cut_face( m, "base", m.group( 1 ), [ ( TRAY_X - 0.1, TRAY_FLOOR ), ( TRAY_X, TRAY_FLOOR ), ( TRAY_X, RIM_Z - 0.03 ), ( TRAY_X - 0.03, RIM_Z ), ( TRAY_X - 0.1, RIM_Z ) ],
		y0, -1, lambda x, z: ( x, z ) )
	# Its floor, run in under the spine so nothing shows past the spine's end
	floor = tray.inset( 0.1 )
	floor[-2:, 1] = y0
	mk.fill( m, "detail", m.group( 1 ), floor, TRAY_FLOOR, True,
		lambda x, y: detail_uv( "tray", ( x - WINDOW_X - 0.1 ) / ( TRAY_X - WINDOW_X - 0.2 ), min( 1.0, ( TRAY_Y - 0.1 - y ) / ( TRAY_Y - y0 - 0.2 ) ) ) )
	mk.fill( m, "base", m.group( 1 ), tray.p, TRAY_BOTTOM, False )
	for x0, dx in RIBS:
		foot_rib( m, x0, dx )
	# The pad's feet, each under one of its hole groups
	yc = ( y0 + TRAY_Y ) / 2
	for px in PADS_X:
		lo, hi = ( px - 0.4, yc - 0.42, -FOOT_H ), ( px + 0.4, yc + 0.42, TRAY_BOTTOM )
		ubox( m, "detail", m.group( 1 ), lo, hi, "xXyYz", face_region_uv( "z", "pad", lo, hi, "dark" ) )


def foot():
	"""An MKEZ foot for the bar's left end, centered under the bar's middle across it
	(x = 0) with its saddle's middle at y = 0, the bar's end toward +y and its top at
	the extrusion's bottom."""
	m = mk.Mesh()
	half = mk.Mesh()
	foot_spine( half )
	foot_tower( half )
	m.add( half ).add( half, mk.scale( -1, 1, 1 ) )
	g = m.group( 30 )
	y0 = SPINE_Y - SPINE_T
	# The saddle and its webs
	ubox( m, "base", g, ( -WINDOW_X, SADDLE_IN, -SADDLE_T ), ( WINDOW_X, y0, 0.0 ) )
	for sx in ( -1, 1 ):
		x0, x1 = sorted( ( sx * ( WINDOW_X - 0.08 ), sx * WINDOW_X ) )
		prism_x( m, "base", 20, [ ( SADDLE_IN, -SADDLE_T ), ( y0, -SADDLE_T ), ( y0, TRAY_FLOOR ) ], x0, x1 )
	# The tie between the trays
	ubox( m, "base", g, ( -WINDOW_X, SPINE_Y + 0.3, TRAY_BOTTOM + 0.06 ), ( WINDOW_X, SPINE_Y + 1.9, TRAY_FLOOR + 0.02 ), "yYzZ" )
	# The set screws locking it to the extrusion, under the saddle
	for x in ( -1.48, 1.48 ):
		screw = mk.Mesh()
		mk.cylinder( screw, "aluminum", screw.group( 60 ), 0.12, -SADDLE_T - 0.06, -SADDLE_T, n = 6, caps = ( True, False ) )
		m.add( screw, mk.translate( x, 0.0, 0 ) )
	return m


# The strap mount (Whelen 14114 and 14C78, sheet 3: the MKEZ foot's hardware), in the
# foot's space. A sheet metal strap lies through the foot's window, over the tie
# between its trays, and runs out past the bar's end to the roof's edge, where it
# turns down and hooks under the gutter, held by two sheet metal screws. A tab at
# its inner end takes the tension bolt, which runs in under the saddle to a nut on
# the anchor plate, hung from the extrusion's rails: tightening it pulls the strap
# in. Whelen makes the straps to fit each vehicle, so the hook follows its own bone
# (strap_l, strap_r) and the strap's run stretches to it: move the bone to the
# roof's edge.
STRAP_W = 1.5           # half the strap's width
STRAP_T = 0.06          # its thickness
STRAP_Z = TRAY_FLOOR + 0.08     # the top of its run, over the tie
STRAP_TAB = ( SPINE_Y + 0.14, -0.42, 0.55 )     # its tab: where it stands along the bar, its top, half its width
STRAP_BEND = ( FOOT_IN - 0.55, STRAP_Z - 0.12 ) # where it turns down, just inside the bar's end: along the bar, and its height
STRAP_HOOK = ( 1.15, 2.1 )      # the hook: how far out and down it runs from the bend
BOLT_Z = -0.72          # the tension bolt's height
ANCHOR_Y = ( -2.75, -1.85 )     # the anchor plate, along the bar
STRAP_TIE = SPINE_Y + 1.9       # the tie's outer side, where a strap made for a car leaves the foot
STRAP_SCREWS = ( 0.85, 0.5 )    # its hook's screws: from its middle, and up from the roof's lip

# Adds straps that are shaped to the roof of each car in STRAPS. Unfinished: it needs
# ../straps, which isn't part of the repository yet. The generic pair is always built.
CAR_STRAPS = False
if CAR_STRAPS:
	sys.path.insert( 0, os.path.join( HERE, "..", "straps" ) )
	import straps

# Where along each car the bar stands, and its scale there. A size of the bar gets a strap
# for every roof its feet fit on.
STRAPS = {
	"fpiu20": ( -20.0, 0.86 ),
	"fpiu16": ( -15.0, 0.86 ),
	"fpiu13": ( -14.0, 0.86 ),
	"durango21": ( -14.0, 0.85 ),
	"f150": ( 6.2, 0.79 ),
	"fpis13": ( -7.6, 0.91 ),
	"charger15": ( -18.0, 0.85 ),
	"caprice13": ( -19.2, 0.80 ),
	"caprice91": ( -20.0, 0.79 ),
	"cvpi10": ( -19.2, 0.80 ),
	"cvpi96": ( -17.0, 0.82 ),
}


def ribbon( m, mat, g, path, x0, x1, t ):
	"""A strip of sheet metal from x0 to x1 across, t thick: path is ( y, z ) points
	down the middle of one face, the other face to its right going along it (below,
	for a path running toward +y)."""
	P = np.array( path, dtype = float )
	seg = [ mk.normalize( ( -( b[1] - a[1] ), b[0] - a[0] ) ) for a, b in zip( P, P[1:] ) ]
	Q = []
	for i in range( len( P ) ):
		ns = seg[max( i - 1, 0 ):i + 1]
		n = mk.normalize( sum( ns ) )
		Q.append( P[i] - n * min( t / max( np.dot( n, ns[0] ), 1e-6 ), 2 * t ) )
	uv = ( ( 0, 0 ), ( 1, 0 ), ( 1, 1 ), ( 0, 1 ) )
	gs = m.group( 1 )
	for i in range( len( P ) - 1 ):
		a, b, c, d = P[i], P[i + 1], Q[i + 1], Q[i]
		m.quad( mat, g, ( ( x0, *a ), ( x1, *a ), ( x1, *b ), ( x0, *b ) ), uv )
		m.quad( mat, g, ( ( x1, *d ), ( x0, *d ), ( x0, *c ), ( x1, *c ) ), uv )
		m.quad( mat, gs, ( ( x1, *d ), ( x1, *c ), ( x1, *b ), ( x1, *a ) ), uv )
		m.quad( mat, gs, ( ( x0, *c ), ( x0, *d ), ( x0, *a ), ( x0, *b ) ), uv )
	m.quad( mat, gs, ( ( x0, *Q[0] ), ( x1, *Q[0] ), ( x1, *P[0] ), ( x0, *P[0] ) ), uv )
	m.quad( mat, gs, ( ( x1, *Q[-1] ), ( x0, *Q[-1] ), ( x0, *P[-1] ), ( x1, *P[-1] ) ), uv )


def strap_mount():
	"""The strap mount of the bar's left foot, in the foot's space: ( the parts that
	follow the foot, the hook, the strap's run between them ). The run's corners at
	or beyond STRAP_BEND follow the hook."""
	fixed, hook, run = mk.Mesh(), mk.Mesh(), mk.Mesh()
	ty, tz, tw = STRAP_TAB
	by, bz = STRAP_BEND
	hy, hz = by + STRAP_HOOK[0], bz - STRAP_HOOK[1]
	# The tab, standing on the run's inner end, and the run out to the bend
	ribbon( fixed, "aluminum", fixed.group( 30 ), [ ( ty, tz ), ( ty, STRAP_Z ) ], -tw, tw, STRAP_T )
	ribbon( run, "aluminum", run.group( 30 ), [ ( ty - STRAP_T, STRAP_Z ), ( by, bz ) ], -STRAP_W, STRAP_W, STRAP_T )
	# The hook: round the bend, down to the gutter and curled in under it
	down = [ ( by, bz ), ( by + 0.07, bz - 0.02 ), ( by + 0.15, bz - 0.11 ), ( hy, hz ), ( hy + 0.01, hz - 0.1 ), ( hy - 0.07, hz - 0.18 ), ( hy - 0.2, hz - 0.2 ) ]
	ribbon( hook, "aluminum", hook.group( 40 ), down, -STRAP_W, STRAP_W, STRAP_T )
	# Its two sheet metal screws
	a, b = np.array( down[2] ), np.array( down[3] )
	n = mk.normalize( ( -( b[1] - a[1] ), b[0] - a[0] ) )
	at_y, at_z = a + ( b - a ) * 0.72
	for x in ( -0.85, 0.85 ):
		screw = mk.Mesh()
		mk.cylinder( screw, "chrome", screw.group( 60 ), 0.1, 0.0, 0.05, n = 8, caps = ( False, True ) )
		up = ( 0.0, n[0], n[1] )
		hook.add( screw, mk.frame( ( x, at_y, at_z ), ( 1, 0, 0 ), np.cross( ( 1, 0, 0 ), up ), up ) )
	# The tension bolt, its head against the tab, and the nut it runs to
	rod( fixed, "chrome", 0.065, ANCHOR_Y[0] - 0.14, ty, 0.0, BOLT_Z, n = 6 )
	rod( fixed, "chrome", 0.16, ty, ty + 0.07, 0.0, BOLT_Z, n = 8 )
	ubox( fixed, "chrome", fixed.group( 20 ), ( -0.2, ANCHOR_Y[0] - 0.09, BOLT_Z - 0.2 ), ( 0.2, ANCHOR_Y[0], BOLT_Z + 0.2 ) )
	# The anchor plate under the rails, and its flange down to the nut
	g = fixed.group( 20 )
	ubox( fixed, "aluminum", g, ( -RAIL[1] + 0.1, ANCHOR_Y[0], -0.05 ), ( RAIL[1] - 0.1, ANCHOR_Y[1], 0.0 ), "xXyYz" )
	ubox( fixed, "aluminum", g, ( -0.5, ANCHOR_Y[0], BOLT_Z - 0.3 ), ( 0.5, ANCHOR_Y[0] + 0.05, -0.05 ), "xXyYz" )
	for x in ( -1.48, 1.48 ):
		screw = mk.Mesh()
		mk.cylinder( screw, "chrome", screw.group( 60 ), 0.1, -0.09, -0.05, n = 6, caps = ( True, False ) )
		fixed.add( screw, mk.translate( x, sum( ANCHOR_Y ) / 2, 0 ) )
	return fixed, hook, run


def fitted_strap( place, foot_y ):
	"""The strap of the bar's left foot ( foot_y from the bar's middle ) made for the roof of
	place, in the bar's space: over the tie like the generic one, then pulled tight over the
	roof and hooked in at its lip."""
	inner, tie = foot_y + STRAP_TAB[0] - STRAP_T, foot_y + STRAP_TIE
	z = STRAP_Z - FOOT_DROP - STRAP_T - straps.CLEAR
	paths = straps.even( [ straps.taut( place, x, ( tie, z ) ) for x in ( -STRAP_W, STRAP_W ) ] )
	low, high = [], []
	for x, path in zip( ( -STRAP_W, STRAP_W ), paths ):
		path = straps.lift( np.concatenate( [ [ ( inner, z ) ], path ] ), straps.CLEAR )
		lip = len( path ) - 1
		path = np.concatenate( [ path, straps.hook( path ) ] )
		for line, into in ( ( path, low ), ( straps.lift( path, STRAP_T ), high ) ):
			into.append( [ np.array( ( x, *p ) ) for p in line ] )
	m = straps.sheet( mk.Mesh(), "aluminum", lambda p, across, along: ( across, along ), low, high )
	# Its two sheet metal screws, a little up from the lip
	out, up = STRAP_SCREWS
	for x in ( -out, out ):
		line = [ a + ( b - a ) * ( x + STRAP_W ) / ( 2 * STRAP_W ) for a, b in zip( *high ) ][:lip + 1]
		left = up
		while len( line ) > 2 and np.linalg.norm( line[-1] - line[-2] ) < left:
			left -= np.linalg.norm( line[-1] - line[-2] )
			line.pop()
		along = mk.normalize( line[-1] - line[-2] )
		face = np.cross( ( 1.0, 0.0, 0.0 ), along )
		screw = mk.Mesh()
		mk.cylinder( screw, "chrome", screw.group( 60 ), 0.1, 0.0, 0.05, n = 8, caps = ( False, True ) )
		m.add( screw, mk.frame( line[-1] - along * left, ( 1, 0, 0 ), along, face ) )
	return m


# ---------------------------------------------------------------------------
# A bar
# ---------------------------------------------------------------------------

def facing( deg ):
	a = math.radians( deg )
	return ( math.cos( a ), math.sin( a ), 0.0 )


def module_frame( x, y, z, f ):
	"""Places a module facing f (a horizontal direction) with its face's middle at
	( x, y, z )."""
	f = mk.normalize( f )
	right = ( f[1], -f[0], 0.0 )
	return mk.frame( ( x, y, z ), f, right, ( 0, 0, 1 ) )


def end_places():
	"""Where the lights of the left end section sit, in its own space."""
	p = {}
	for name, u in zip( ( "outer", "middle", "inner" ), FRONT_U ):
		p["front_" + name] = module_frame( FACE_X, END_LEN - u, MODULE_Z, ( 1, 0, 0 ) )
	for name, u in zip( ( "outer", "middle", "inner" ), REAR_U ):
		p["rear_" + name] = module_frame( -FACE_X, END_LEN - u, MODULE_Z, ( -1, 0, 0 ) )
	cx, cy = CORNER_CENTER
	p["corner_front"] = module_frame( cx, cy, MODULE_Z, facing( CORNER_FACING ) )
	p["corner_rear"] = module_frame( -cx, cy, MODULE_Z, facing( 180 - CORNER_FACING ) )
	p["takedown"] = module_frame( HALF - 0.42, END_LEN - TAKEDOWN_U, MODULE_Z, ( 1, 0, 0 ) )
	p["alley"] = module_frame( 0.0, END_LEN - 0.45, MODULE_Z, ( 0, 1, 0 ) )
	return p


class Bar:
	def __init__( self, size ):
		self.size = size
		self.centers = SIZES[size]
		self.joint = self.centers * CENTER_LEN / 2           # the left joint
		self.end = self.joint + END_LEN                      # the left end
		self.left = mk.translate( 0, self.joint )            # left end section's space -> bar
		self.left_mirror = mk.chain( mk.scale( 1, -1, 1 ), self.left )   # right end, mirrored
		self.right = mk.chain( mk.rotate_z( 180 ), self.left )            # right end, turned
		self.center_y = [ ( self.centers - 1 ) / 2 * CENTER_LEN - k * CENTER_LEN for k in range( self.centers ) ]
		self.joints = [ self.joint - k * CENTER_LEN for k in range( self.centers + 1 ) ]
		self.foot_y = self.end - FOOT_IN
		self.places = end_places()

	@property
	def name( self ):
		return "whelen_justice_%d" % self.size

	def bones( self ):
		z = -FOOT_DROP - FOOT_H / 2
		sy, sz = self.foot_y + STRAP_BEND[0], STRAP_BEND[1] - FOOT_DROP
		return [
			( BONES_ROOT, -1, ( 0, 0, 0 ) ),
			( "foot_r", 0, ( 0, -self.foot_y, z ) ),
			( "foot_l", 0, ( 0, self.foot_y, z ) ),
			# The straps' hooks, at their bends: each follows its foot
			( "strap_r", 1, ( 0, -sy, sz ) ),
			( "strap_l", 2, ( 0, sy, sz ) ),
		]

	def body( self ):
		m = mk.Mesh()
		end = end_section()
		m.add( end, self.left ).add( end, self.right )
		if self.centers:
			center = center_section()
			for y in self.center_y:
				m.add( center, mk.translate( 0, y ) )
		s = seal()
		for y in self.joints:
			m.add( s, mk.translate( 0, y ) )
		b = badge()
		m.add( b, module_frame( 0, self.end, 0, ( 0, 1, 0 ) ) )
		m.add( b, module_frame( 0, -self.end, 0, ( 0, -1, 0 ) ) )
		# The extrusion, in the bases' recess: its floor, its two rails and their tracks
		length = self.end - EXTRUSION_SHORT / 2
		( ri, ro ), ( t0, t1, tz ), top, low = RAIL, RAIL_TRACK, RECESS[1] - 0.005, -FOOT_DROP
		half = [ ( ri, EXTRUSION_FLOOR ), ( ri, low ), ( t0, low ), ( t0, tz ), ( t1, tz ), ( t1, low ), ( ro, low ), ( ro, top ) ]
		profile = [ ( -x, z ) for x, z in half[::-1] ] + half
		mk.prism_y( m, "aluminum", m.group( 20 ), profile, -length, length )
		# The tracks are dark inside
		for sx in ( -1, 1 ):
			a, b = sorted( ( sx * t0, sx * t1 ) )
			mk.fill( m, "base", m.group( 1 ), [ ( a, -length ), ( b, -length ), ( b, length ), ( a, length ) ], tz - 0.004, False )
		return m

	def sections( self ):
		"""The bar's sections from its left end to its right: ( name, whether it is an end
		section, its place ). The names are the <s> of the domes' materials."""
		names = ( (), ( "c", ), ( "cl", "cr" ) )[self.centers]
		centers = [ ( name, False, mk.translate( 0, y ) ) for name, y in zip( names, self.center_y ) ]
		return [ ( "l", True, self.left ) ] + centers + [ ( "r", True, self.right ) ]

	def cap( self ):
		"""The frosted caps under the domes' tops, each section's in a material of its own."""
		m = mk.Mesh()
		end, center = end_cap(), center_cap()
		for name, is_end, place in self.sections():
			m.add( ( end if is_end else center ).moved( place ).set_material( "lens_cap", "cap_" + name ) )
		return m

	def tints( self ):
		"""Each section's tint, as a bodygroup: ( name, [ blank, ( smd name, Mesh ) ] )."""
		end, center = end_dome(), center_dome()
		return [ ( "tint_" + name, [ None, ( "tint_" + name, section_tint( end if is_end else center, name ).moved( place ) ) ] )
			for name, is_end, place in self.sections() ]

	def dome( self ):
		"""The clear domes. They are the model's last parts, after the caps and the
		tints, so that what is seen through a dome is drawn in this order: the clear
		parts inside the bar, the cap, the tint, the dome. Source draws a model's
		translucent meshes in its parts' order, and a part's in its materials' order,
		unsorted; the triangles here are put in the order their materials are to be
		drawn in: the window, the walls, the tops."""
		m = mk.Mesh()
		end, center = end_dome(), center_dome()
		for name, is_end, place in self.sections():
			m.add( section_dome( end if is_end else center, name ), place )
		m.tris.sort( key = lambda t: 0 if t[0] == "lens_window" else 1 if t[0].startswith( "lens_wall" ) else 2 )
		return m

	def pair( self, part, place ):
		"""part at place on both ends, mirrored."""
		m = mk.Mesh()
		frame = self.places[place]
		m.add( part, mk.chain( self.left, frame ) )
		m.add( part, mk.chain( self.left_mirror, frame ) )
		return m

	def center_frames( self, side ):
		x, f = ( FACE_X, ( 1, 0, 0 ) ) if side == "front" else ( -FACE_X, ( -1, 0, 0 ) )
		return [ module_frame( x, y, MODULE_Z, f ) for y in self.center_y ]

	def bodygroups( self ):
		"""( name, [ ( smd name, Mesh ) or None for blank ] ) in QC order."""
		linear, con3 = linear_module(), con3_module()
		groups = []
		for side in ( "front", "rear" ):
			for pos in ( "outer", "middle", "inner" ):
				place = "%s_%s" % ( side, pos )
				groups.append( ( place, [ ( place + "_linear", self.pair( linear, place ) ), ( place + "_con3", self.pair( con3, place ) ), None ] ) )
			if self.centers:
				frames = self.center_frames( side )
				opts = []
				for kind, part in ( ( "linear", linear ), ( "con3", con3 ) ):
					m = mk.Mesh()
					for f in frames:
						m.add( part, f )
					opts.append( ( "%s_center_%s" % ( side, kind ), m ) )
				groups.append( ( side + "_center", opts + [ None ] ) )
		corner = corner_module()
		m = self.pair( corner, "corner_front" ).add( self.pair( corner, "corner_rear" ) )
		groups.append( ( "corners", [ ( "corners", m ), None ] ) )
		lr11 = lr11_module()
		groups.append( ( "takedowns", [ ( "takedowns", self.pair( lr11, "takedown" ) ), None ] ) )
		groups.append( ( "alleys", [ ( "alleys", self.pair( lr11, "alley" ) ), None ] ) )
		feet = mk.Mesh()
		f = foot()
		feet.add( f.moved( mk.translate( 0, self.foot_y, -FOOT_DROP ) ).set_bone( 2 ) )
		feet.add( f.moved( mk.chain( mk.translate( 0, -self.foot_y, -FOOT_DROP ), mk.scale( 1, -1, 1 ) ) ).set_bone( 1 ) )
		groups.append( ( "feet", [ ( "feet", feet ), None ] ) )
		fixed, hook, run = strap_mount()
		sides = (
			( mk.translate( 0, self.foot_y, -FOOT_DROP ), 1, 2, 4 ),
			( mk.chain( mk.translate( 0, -self.foot_y, -FOOT_DROP ), mk.scale( 1, -1, 1 ) ), -1, 1, 3 ),
		)

		def stretched( part, start, foot_bone, strap_bone ):
			"""A strap's run, from its foot to what follows its own bone, start out."""
			return part.map_bones( lambda p: strap_bone if abs( p[1] ) >= start else foot_bone )

		generic = mk.Mesh()
		for place, way, foot_bone, strap_bone in sides:
			generic.add( fixed.moved( place ).set_bone( foot_bone ) )
			generic.add( hook.moved( place ).set_bone( strap_bone ) )
			generic.add( stretched( run.moved( place ), self.foot_y + STRAP_BEND[0] - 0.01, foot_bone, strap_bone ) )
		# The cars' come after the blank, so that 0 and 1 stay what they are
		options = [ ( "straps", generic ), None ]
		for roof, at in self.strap_places().items():
			m = mk.Mesh()
			strap = fitted_strap( at, self.foot_y )
			for place, way, foot_bone, strap_bone in sides:
				m.add( fixed.moved( place ).set_bone( foot_bone ) )
				m.add( stretched( strap.moved( mk.scale( 1, way, 1 ) ), self.foot_y + STRAP_TIE + 0.05, foot_bone, strap_bone ) )
			options.append( ( "straps_" + roof, m ) )
		groups.append( ( "straps", options ) )
		return groups

	def strap_places( self ):
		"""Where the bar stands on each roof it has straps for: { roof: straps.Place }."""
		if not CAR_STRAPS:
			return {}
		yc = self.foot_y + ( SPINE_Y - SPINE_T + TRAY_Y ) / 2
		pads = [ ( px + a, yc + b, -FOOT_DROP - FOOT_H ) for px in PADS_X for a in ( -0.4, 0.4 ) for b in ( -0.42, 0.42 ) ]
		places = {}
		for roof, ( y, scale ) in STRAPS.items():
			place = straps.seat( roof, y, scale, UNITS, pads )
			# The feet have to stand clear of the roof's edge
			if place.section( 0.0 )[-1, 0] > self.foot_y + TRAY_Y + 0.5:
				places[roof] = place
		return places

	def light_order( self ):
		"""Each light type's lights in MeshSubIndex order: ( type, label, Mesh in bar space )."""
		lights = []
		linear = linear_light( 2.32, 0.6, 1.1, *LIGHT_LINEAR, "light_linear" )
		con3 = con3_light( "light_con3" )
		corner = corner_light( *LIGHT_CORNER, "light_corner" )
		lr11 = lr11_light( "light_lr11" )
		for kind, part in ( ( "linear", linear ), ( "con3", con3 ) ):
			for side in ( "front", "rear" ):
				for pos in ( "outer", "middle", "inner" ):
					frame = self.places["%s_%s" % ( side, pos )]
					lights.append( ( kind, "%s %s left" % ( side, pos ), part.moved( mk.chain( self.left, frame ) ) ) )
					lights.append( ( kind, "%s %s right" % ( side, pos ), part.moved( mk.chain( self.left_mirror, frame ) ) ) )
			for side in ( "front", "rear" ):
				for k, f in enumerate( self.center_frames( side ) ):
					label = "%s center" % side if self.centers == 1 else "%s center %s" % ( side, ( "left", "right" )[k] )
					lights.append( ( kind, label, part.moved( f ) ) )
		for place, label in ( ( "corner_front", "front corner" ), ( "corner_rear", "rear corner" ) ):
			frame = self.places[place]
			lights.append( ( "corner", label + " left", corner.moved( mk.chain( self.left, frame ) ) ) )
			lights.append( ( "corner", label + " right", corner.moved( mk.chain( self.left_mirror, frame ) ) ) )
		for place in ( "alley", "takedown" ):
			frame = self.places[place]
			lights.append( ( "lr11", place + " left", lr11.moved( mk.chain( self.left, frame ) ) ) )
			lights.append( ( "lr11", place + " right", lr11.moved( mk.chain( self.left_mirror, frame ) ) ) )
		return lights

	def collision( self ):
		m = mk.Mesh()
		ubox( m, "phy", m.group( 1 ), ( -HALF, -self.end, 0.0 ), ( HALF, self.end, HEIGHT ) )
		return m


# ---------------------------------------------------------------------------
# Output
# ---------------------------------------------------------------------------

def to_smd( v ):
	"""Model space to the bar's SMD space (turned back by studiomdl)."""
	return np.array( ( v[1], -v[0], v[2] ) )


def to_model( v ):
	return np.asarray( v, dtype = float )


def write_idle( path, bones, space ):
	mk.write_smd( path, None, bones, space, UNITS )


def write_bar( bar ):
	folder = os.path.join( OUT, bar.name )
	os.makedirs( folder, exist_ok = True )
	bones = bar.bones()
	written = []

	def smd( name, mesh ):
		mk.write_smd( os.path.join( folder, name + ".smd" ), mesh, bones, to_smd, UNITS )
		written.append( ( name, mesh.count() ) )

	smd( "body", on_sheet( bar.body() ) )
	groups = bar.bodygroups()
	for name, options in groups:
		for opt in options:
			if opt:
				smd( opt[0], on_sheet( opt[1] ) )
	smd( "cap", bar.cap() )
	tints = bar.tints()
	for name, options in tints:
		smd( *options[1] )
	smd( "dome", bar.dome() )
	smd( "collision", bar.collision() )
	write_idle( os.path.join( folder, "idle.smd" ), bones, to_smd )

	lines = [
		'// Whelen Justice (%d"). Generated by ../whelen_justice/build_justice.py: run it' % bar.size,
		"// again rather than editing this, then build with ../build_models.bat.",
		"//",
		"// Bodygroups (both ends' modules switch together):",
	]
	for name, options in groups:
		labels = [ ( opt[0][len( name ) + 1:] if opt[0].startswith( name + "_" ) else "shown" ) if opt else "blank" for opt in options ]
		lines.append( "//   %-14s %s" % ( name, ", ".join( "%d %s" % ( i, l ) for i, l in enumerate( labels ) ) ) )
	lines.append( "//   %-14s 0 blank, 1 shown: a section's tint, for a colored dome" % ", ".join( name for name, options in tints ) )
	if CAR_STRAPS:
		lines += [ "//", "// The cars' straps fit a bar placed so on the car:" ]
	lines += [ "//   %-20s %s" % ( "straps_" + roof, place ) for roof, place in bar.strap_places().items() ]
	lines += [ "", '$modelname "schmal/%s.mdl"' % bar.name, "", '$bodygroup "body"', "{", '\tstudio "body.smd"', "}", "" ]
	for name, options in groups:
		lines += [ '$bodygroup "%s"' % name, "{" ]
		for opt in options:
			lines.append( '\tstudio "%s.smd"' % opt[0] if opt else "\tblank" )
		lines += [ "}", "" ]
	lines += [
		"// The caps, the tints and the domes come last, in the order they are drawn in,",
		"// after the clear parts inside the bar",
		'$bodygroup "cap"', "{", '\tstudio "cap.smd"', "}", "",
	]
	for name, options in tints:
		lines += [ '$bodygroup "%s"' % name, "{", "\tblank", '\tstudio "%s.smd"' % options[1][0], "}", "" ]
	lines += [
		'$bodygroup "dome"', "{", '\tstudio "dome.smd"', "}", "",
		'$surfaceprop "default"',
		"$mostlyopaque",
		"$illumposition 0 0 %.4f" % ( HEIGHT / 2 * UNITS ),
		'$cdmaterials "schmal/photon/whelen_justice/"',
		"",
		'$sequence "idle" "idle.smd" activity ACT_IDLE -1 fps 30 loop',
		'$collisionmodel "collision.smd"',
		"{",
		"\t$mass 1.0",
		"}",
	]
	with open( os.path.join( folder, bar.name + ".qc" ), "w", newline = "\n" ) as f:
		f.write( "\n".join( lines ) + "\n" )
	return written


def write_lights( bar ):
	folder = os.path.join( OUT, bar.name + "_lights" )
	os.makedirs( folder, exist_ok = True )
	bones = [ ( BONES_ROOT, -1, ( 0, 0, 0 ) ) ]
	lights = bar.light_order()
	index = {}
	parts = {}
	report = []
	for kind, label, mesh in lights:
		index[kind] = index.get( kind, 0 ) + 1
		k = index[kind]
		parts.setdefault( k, mk.Mesh() ).add( mesh )
		report.append( ( k, kind, label ) )
	for k, mesh in parts.items():
		mk.write_smd( os.path.join( folder, "lights_%02d.smd" % k ), mesh, bones, to_model, UNITS )
	write_idle( os.path.join( folder, "idle.smd" ), bones, to_model )
	lines = [
		'// Whelen Justice (%d") light meshes: the meshes the photon_whe_justice_%d component' % ( bar.size, bar.size ),
		"// draws its lights with. Never shown as a model.",
		"//",
		"// Generated by ../whelen_justice/build_justice.py; run it again rather than",
		"// editing this, then build with ../build_models.bat. The meshes are in the bar's",
		"// model space (+X forward), turned 90 degrees from its SMDs.",
		"//",
		"// Each bodypart holds at most one light of each type, each type with its own",
		"// material. A light is found by its material and its place among the lights of",
		"// its type (MeshSubIndex), which is its bodypart's number:",
		"//",
	]
	for kind in ( "linear", "con3", "corner", "lr11" ):
		entries = [ "%d %s" % ( k, label ) for k, t, label in report if t == kind ]
		lines.append( "//   light_%s: %s" % ( kind, ", ".join( entries ) ) )
	lines += [ "", '$modelname "schmal/%s_lights.mdl"' % bar.name, "" ]
	for k in sorted( parts ):
		lines += [ '$bodygroup "lights_%02d"' % k, "{", '\tstudio "lights_%02d.smd"' % k, "}", "" ]
	lines += [
		'$surfaceprop "default"',
		'$cdmaterials "schmal/photon/whelen_justice/"',
		"",
		'$sequence "idle" "idle.smd" activity ACT_IDLE -1 fps 30 loop',
	]
	with open( os.path.join( folder, bar.name + "_lights.qc" ), "w", newline = "\n" ) as f:
		f.write( "\n".join( lines ) + "\n" )
	return report


def main():
	global OUT
	args = sys.argv[1:]
	if "--out" in args:
		i = args.index( "--out" )
		OUT = os.path.abspath( args[i + 1] )
		del args[i:i + 2]
	sizes = [ int( a ) for a in args ] or sorted( SIZES )
	for size in sizes:
		bar = Bar( size )
		written = write_bar( bar )
		report = write_lights( bar )
		total = sum( n for name, n in written if name != "collision" and not name.startswith( "straps_" ) )
		print( '%s: %d triangles in %d SMDs, %d lights' % ( bar.name, total, len( written ), len( report ) ) )
		for name, n in written:
			print( "    %-22s %6d" % ( name, n ) )


if __name__ == "__main__":
	main()
