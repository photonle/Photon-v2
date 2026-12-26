"""
A small kit for building model sources in code, used by build_justice.py.

A Mesh is a list of triangles, each with a material, a bone (or one per corner), a
smoothing group, three corner positions and three texture coordinates. Normals are worked out
when the mesh is written: a corner's normal averages the faces of its smoothing
group that meet at that point at less than the group's angle, so a part keeps
its hard edges and its curves still shade smoothly.

Faces are wound counterclockwise seen from the side they face. Lengths are
whatever the caller works in; write_smd scales them on the way out.
"""

import math

import numpy as np


def vec( *v ):
	return np.array( v, dtype = float )


def normalize( v ):
	v = np.asarray( v, dtype = float )
	n = np.linalg.norm( v )
	return v / n if n > 1e-12 else v


# ---------------------------------------------------------------------------
# Matrices (4x4, acting on column vectors)
# ---------------------------------------------------------------------------

def translate( x, y = 0.0, z = 0.0 ):
	m = np.eye( 4 )
	m[:3, 3] = ( x, y, z )
	return m


def scale( x, y = None, z = None ):
	m = np.eye( 4 )
	m[0, 0], m[1, 1], m[2, 2] = x, x if y is None else y, x if z is None else z
	return m


def rotate_z( degrees ):
	a = math.radians( degrees )
	c, s = math.cos( a ), math.sin( a )
	m = np.eye( 4 )
	m[0, 0], m[0, 1], m[1, 0], m[1, 1] = c, -s, s, c
	return m


def rotate_x( degrees ):
	a = math.radians( degrees )
	c, s = math.cos( a ), math.sin( a )
	m = np.eye( 4 )
	m[1, 1], m[1, 2], m[2, 1], m[2, 2] = c, -s, s, c
	return m


def rotate_y( degrees ):
	a = math.radians( degrees )
	c, s = math.cos( a ), math.sin( a )
	m = np.eye( 4 )
	m[0, 0], m[0, 2], m[2, 0], m[2, 2] = c, s, -s, c
	return m


def frame( origin, forward, right, up ):
	"""The matrix that takes a part built facing +X (right = -Y, up = +Z) to origin,
	facing forward."""
	m = np.eye( 4 )
	m[:3, 0] = normalize( forward )
	m[:3, 1] = -normalize( right )
	m[:3, 2] = normalize( up )
	m[:3, 3] = origin
	return m


def chain( *matrices ):
	"""chain( a, b, c ) applies c first, then b, then a."""
	m = np.eye( 4 )
	for x in matrices:
		m = m @ x
	return m


# ---------------------------------------------------------------------------
# Mesh
# ---------------------------------------------------------------------------

class Mesh:
	def __init__( self ):
		self.tris = []    # ( material, bone, group, positions (3, 3), uvs (3, 2) )
		self.groups = []  # cosine of each smoothing group's angle

	def group( self, angle = 35.0 ):
		"""A new smoothing group: faces in it meeting at less than angle shade as one."""
		self.groups.append( math.cos( math.radians( angle ) ) )
		return len( self.groups ) - 1

	def tri( self, mat, group, p, uv, bone = 0 ):
		self.tris.append( ( mat, bone, group, np.array( p, dtype = float ), np.array( uv, dtype = float ) ) )

	def quad( self, mat, group, p, uv, bone = 0 ):
		"""p: four corners, counterclockwise seen from the side the quad faces."""
		self.tri( mat, group, ( p[0], p[1], p[2] ), ( uv[0], uv[1], uv[2] ), bone )
		self.tri( mat, group, ( p[0], p[2], p[3] ), ( uv[0], uv[2], uv[3] ), bone )

	def add( self, other, matrix = None, bone = None ):
		"""Adds other's triangles, moved by matrix. A mirroring matrix keeps the faces
		facing out."""
		base = len( self.groups )
		self.groups += other.groups
		flip = matrix is not None and np.linalg.det( matrix[:3, :3] ) < 0
		for mat, b, g, p, uv in other.tris:
			if matrix is not None:
				p = p @ matrix[:3, :3].T + matrix[:3, 3]
			if flip:
				p, uv = p[[0, 2, 1]], uv[[0, 2, 1]]
				if isinstance( b, tuple ):
					b = ( b[0], b[2], b[1] )
			self.tris.append( ( mat, b if bone is None else bone, g + base, p, uv ) )
		return self

	def moved( self, matrix ):
		return Mesh().add( self, matrix )

	def set_bone( self, bone ):
		self.tris = [ ( m, bone, g, p, uv ) for m, b, g, p, uv in self.tris ]
		return self

	def map_bones( self, pick ):
		"""Gives each corner its own bone, pick( point ): a part whose corners follow
		different bones stretches between them. pick can also share a corner among up to
		three bones, as a tuple of ( bone, weight )."""
		self.tris = [ ( m, tuple( pick( q ) for q in p ), g, p, uv ) for m, b, g, p, uv in self.tris ]
		return self

	def set_material( self, old, new ):
		self.tris = [ ( new if m == old else m, b, g, p, uv ) for m, b, g, p, uv in self.tris ]
		return self

	def bounds( self ):
		P = np.array( [ t[3] for t in self.tris ] ).reshape( -1, 3 )
		return P.min( axis = 0 ), P.max( axis = 0 )

	def normals( self ):
		"""Per-corner normals, and each triangle's area (degenerate ones are skipped)."""
		n = len( self.tris )
		P = np.array( [ t[3] for t in self.tris ] )
		fn = np.cross( P[:, 1] - P[:, 0], P[:, 2] - P[:, 0] )
		area = np.linalg.norm( fn, axis = 1 ) / 2
		un = fn / np.maximum( area * 2, 1e-15 )[:, None]
		angle = np.zeros( ( n, 3 ) )
		for k in range( 3 ):
			a = P[:, ( k + 1 ) % 3] - P[:, k]
			b = P[:, ( k + 2 ) % 3] - P[:, k]
			c = np.einsum( "ij,ij->i", a, b ) / np.maximum( np.linalg.norm( a, axis = 1 ) * np.linalg.norm( b, axis = 1 ), 1e-15 )
			angle[:, k] = np.arccos( np.clip( c, -1, 1 ) )
		G = [ t[2] for t in self.tris ]
		key = np.round( P * 2e4 ).astype( np.int64 )
		buckets = {}
		for i in range( n ):
			if area[i] < 1e-9:
				continue
			for k in range( 3 ):
				buckets.setdefault( ( G[i], *key[i, k] ), [] ).append( ( i, k ) )
		N = np.zeros( ( n, 3, 3 ) )
		for kk, corners in buckets.items():
			limit = self.groups[kk[0]] - 1e-6
			idx = np.array( [ c[0] for c in corners ] )
			ks = np.array( [ c[1] for c in corners ] )
			U = un[idx]
			W = angle[idx, ks]
			S = ( ( U @ U.T ) >= limit ) * W[None, :] @ U
			N[idx, ks] = S / np.maximum( np.linalg.norm( S, axis = 1 ), 1e-15 )[:, None]
		return N, area

	def count( self ):
		return len( self.tris )


# ---------------------------------------------------------------------------
# Outlines (closed 2D loops in the XY plane, counterclockwise seen from +Z)
# ---------------------------------------------------------------------------

class Outline:
	"""A closed loop of points with outward normals and distance along the loop."""

	def __init__( self, points, normals ):
		self.p = np.array( points, dtype = float )
		self.n = np.array( normals, dtype = float )
		seg = np.linalg.norm( np.roll( self.p, -1, axis = 0 ) - self.p, axis = 1 )
		self.s = np.concatenate( ( [ 0.0 ], np.cumsum( seg ) ) )  # len + 1, last = perimeter

	def __len__( self ):
		return len( self.p )

	def inset( self, d ):
		"""Points moved d inward."""
		return self.p - d * self.n


def rounded_rect( x0, x1, y0, y1, radii, segments ):
	"""A rectangle from x0..x1 by y0..y1 with rounded corners, as an Outline.
	radii and segments are given per corner in the order ( +x+y, -x+y, -x-y, +x-y ),
	going counterclockwise from the +X side. Each straight side gets its two ends
	only. A corner of radius 0 is sharp: one point whose normal is the sum of the two
	sides', so an inset moves both sides in by the same distance."""
	corners = [
		( x1, y1, 0.0 ),     # front left: arc from +X facing to +Y facing
		( x0, y1, 90.0 ),    # rear left
		( x0, y0, 180.0 ),   # rear right
		( x1, y0, 270.0 ),   # front right
	]
	pts, nrm = [], []
	for ( cx, cy, start ), r, segs in zip( corners, radii, segments ):
		if r <= 0:
			a0, a1 = math.radians( start ), math.radians( start + 90 )
			pts.append( ( cx, cy ) )
			nrm.append( ( math.cos( a0 ) + math.cos( a1 ), math.sin( a0 ) + math.sin( a1 ) ) )
			continue
		ox = cx - r * math.copysign( 1, cx - ( x0 + x1 ) / 2 )
		oy = cy - r * math.copysign( 1, cy - ( y0 + y1 ) / 2 )
		for i in range( segs + 1 ):
			a = math.radians( start + 90.0 * i / segs )
			pts.append( ( ox + r * math.cos( a ), oy + r * math.sin( a ) ) )
			nrm.append( ( math.cos( a ), math.sin( a ) ) )
	return Outline( pts, nrm )


# ---------------------------------------------------------------------------
# Primitives
# ---------------------------------------------------------------------------

def sweep( mesh, mat, group, outline, profile, uv = None, bone = 0, closed = True, point_uv = None ):
	"""Sweeps profile, a list of ( inset, z ) pairs, around outline (along it, from
	its first point to its last, if not closed). The faces look outward where the
	profile climbs, up where it runs inward. uv( s, t ) gives the texture coordinate
	for distance s along the outline and t along the profile; point_uv( x, y, z ),
	if given, maps each corner by where it is instead."""
	prof = np.array( profile, dtype = float )
	plen = np.concatenate( ( [ 0.0 ], np.cumsum( np.linalg.norm( np.diff( prof, axis = 0 ), axis = 1 ) ) ) )
	count = len( outline ) if closed else len( outline ) - 1
	if uv is None:
		uv = lambda s, t: ( s, t )
	for i in range( count ):
		j = ( i + 1 ) % len( outline )
		s0, s1 = outline.s[i], outline.s[i + 1]
		if np.allclose( outline.p[i], outline.p[j] ) and np.allclose( outline.n[i], outline.n[j] ):
			continue
		for k in range( len( prof ) - 1 ):
			( d0, z0 ), ( d1, z1 ) = prof[k], prof[k + 1]
			a = ( *( outline.p[i] - d0 * outline.n[i] ), z0 )
			b = ( *( outline.p[j] - d0 * outline.n[j] ), z0 )
			c = ( *( outline.p[j] - d1 * outline.n[j] ), z1 )
			d = ( *( outline.p[i] - d1 * outline.n[i] ), z1 )
			if point_uv is not None:
				uvs = [ point_uv( *p ) for p in ( a, b, c, d ) ]
			else:
				uvs = ( uv( s0, plen[k] ), uv( s1, plen[k] ), uv( s1, plen[k + 1] ), uv( s0, plen[k + 1] ) )
			mesh.quad( mat, group, ( a, b, c, d ), uvs, bone )


def _area2( poly ):
	x, y = poly[:, 0], poly[:, 1]
	return np.sum( x * np.roll( y, -1 ) - np.roll( x, -1 ) * y )


def triangulate( poly ):
	"""Ear-clips a simple polygon (list of 2D points, either winding). Returns index
	triples, counterclockwise."""
	poly = np.array( poly, dtype = float )
	idx = list( range( len( poly ) ) )
	# Drop repeated points
	idx = [ i for k, i in enumerate( idx ) if not np.allclose( poly[i], poly[idx[k - 1]] ) ]
	if _area2( poly[idx] ) < 0:
		idx.reverse()
	out = []

	def cross( o, a, b ):
		return ( a[0] - o[0] ) * ( b[1] - o[1] ) - ( a[1] - o[1] ) * ( b[0] - o[0] )

	guard = 0
	while len( idx ) > 3 and guard < 10000:
		guard += 1
		best = None
		for k in range( len( idx ) ):
			i0, i1, i2 = idx[k - 1], idx[k], idx[( k + 1 ) % len( idx )]
			a, b, c = poly[i0], poly[i1], poly[i2]
			cr = cross( a, b, c )
			if cr <= 1e-12:
				if abs( cr ) <= 1e-12 and best is None:
					best = ( k, -1.0 )  # collinear: remove if nothing better
				continue
			inside = False
			for m in idx:
				if m in ( i0, i1, i2 ):
					continue
				p = poly[m]
				if cross( a, b, p ) >= -1e-12 and cross( b, c, p ) >= -1e-12 and cross( c, a, p ) >= -1e-12:
					if not ( np.allclose( p, a ) or np.allclose( p, b ) or np.allclose( p, c ) ):
						inside = True
						break
			if inside:
				continue
			# Prefer the ear with the largest smallest angle, for well-shaped triangles
			def ang( o, u, v ):
				u, v = u - o, v - o
				return math.acos( max( -1, min( 1, np.dot( u, v ) / ( np.linalg.norm( u ) * np.linalg.norm( v ) + 1e-15 ) ) ) )
			quality = min( ang( a, b, c ), ang( b, c, a ), ang( c, a, b ) )
			if best is None or quality > best[1]:
				best = ( k, quality )
		if best is None:
			break
		k = best[0]
		i0, i1, i2 = idx[k - 1], idx[k], idx[( k + 1 ) % len( idx )]
		if best[1] >= 0:
			out.append( ( i0, i1, i2 ) )
		del idx[k]
	if len( idx ) == 3:
		out.append( tuple( idx ) )
	return out


def fill( mesh, mat, group, points, z, up = True, uv = None, bone = 0 ):
	"""A flat polygon at height z facing up (or down). uv( x, y ) maps a point."""
	pts = np.array( points, dtype = float )
	if uv is None:
		uv = lambda x, y: ( x, y )
	for i0, i1, i2 in triangulate( pts ):
		tri = [ i0, i1, i2 ] if up else [ i0, i2, i1 ]
		mesh.tri( mat, group, [ ( *pts[i], z ) for i in tri ], [ uv( *pts[i] ) for i in tri ], bone )


def fill_plane( mesh, mat, group, points, matrix, uv = None, bone = 0 ):
	"""A flat polygon given in 2D, placed by matrix (its +Z is the face's normal)."""
	part = Mesh()
	part.groups = [ None ]
	fill( part, mat, 0, points, 0.0, True, uv, bone )
	for m, b, g, p, t in part.tris:
		mesh.tris.append( ( m, b, group, p @ matrix[:3, :3].T + matrix[:3, 3], t ) )


def box( mesh, mat, group, lo, hi, uv_scale = 1.0, uv_origin = ( 0, 0 ), bone = 0, faces = "xXyYzZ" ):
	"""An axis-aligned box. faces picks the sides drawn: x/X for -X/+X and so on.
	Each side is mapped flat, uv_scale texture units per length unit."""
	x0, y0, z0 = lo
	x1, y1, z1 = hi
	ou, ov = uv_origin
	sides = {
		"X": ( ( x1, y0, z0 ), ( x1, y1, z0 ), ( x1, y1, z1 ), ( x1, y0, z1 ), ( 1, 2 ) ),
		"x": ( ( x0, y1, z0 ), ( x0, y0, z0 ), ( x0, y0, z1 ), ( x0, y1, z1 ), ( 1, 2 ) ),
		"Y": ( ( x1, y1, z0 ), ( x0, y1, z0 ), ( x0, y1, z1 ), ( x1, y1, z1 ), ( 0, 2 ) ),
		"y": ( ( x0, y0, z0 ), ( x1, y0, z0 ), ( x1, y0, z1 ), ( x0, y0, z1 ), ( 0, 2 ) ),
		"Z": ( ( x0, y0, z1 ), ( x1, y0, z1 ), ( x1, y1, z1 ), ( x0, y1, z1 ), ( 0, 1 ) ),
		"z": ( ( x0, y1, z0 ), ( x1, y1, z0 ), ( x1, y0, z0 ), ( x0, y0, z0 ), ( 0, 1 ) ),
	}
	for f in faces:
		a, b, c, d, ( i, j ) = sides[f]
		mesh.quad( mat, group, ( a, b, c, d ), [ ( ou + p[i] * uv_scale, ov + p[j] * uv_scale ) for p in ( a, b, c, d ) ], bone )


def loft( mesh, mat, group, loops, closed = True, uv = None, bone = 0 ):
	"""Joins loops of 3D points (all the same length) with quads, in order. With each
	loop counterclockwise seen from ahead (from where the loops advance to), the
	faces look outward. uv( i, k ) gives loop k point i's texture coordinate (i runs
	to len( loop ) at a closed loop's seam)."""
	loops = [ np.array( l, dtype = float ) for l in loops ]
	n = len( loops[0] )
	if uv is None:
		uv = lambda i, k: ( i / n, k / max( len( loops ) - 1, 1 ) )
	count = n if closed else n - 1
	for k in range( len( loops ) - 1 ):
		A, B = loops[k], loops[k + 1]
		for i in range( count ):
			j = ( i + 1 ) % n
			mesh.quad( mat, group, ( A[i], A[j], B[j], B[i] ), ( uv( i, k ), uv( i + 1, k ), uv( i + 1, k + 1 ), uv( i, k + 1 ) ), bone )


def cap( mesh, mat, group, loop, flip = False, uv = None, bone = 0 ):
	"""Closes a planar 3D loop with a polygon facing the way the loop winds
	counterclockwise (or the other way, flip)."""
	loop = np.array( loop, dtype = float )
	c = loop.mean( axis = 0 )
	nrm = normalize( sum( np.cross( loop[i] - c, loop[( i + 1 ) % len( loop )] - c ) for i in range( len( loop ) ) ) )
	if flip:
		nrm = -nrm
	ax = normalize( loop[0] - c )
	ay = np.cross( nrm, ax )
	pts2 = [ ( np.dot( p - c, ax ), np.dot( p - c, ay ) ) for p in loop ]
	if uv is None:
		uv = lambda i, p: p
	for t in triangulate( pts2 ):
		mesh.tri( mat, group, [ loop[i] for i in t ], [ uv( i, pts2[i] ) for i in t ], bone )


def circle( r, n, start = 0.0 ):
	return [ ( r * math.cos( math.radians( start + 360.0 * i / n ) ), r * math.sin( math.radians( start + 360.0 * i / n ) ) ) for i in range( n ) ]


def cylinder( mesh, mat, group, r, z0, z1, n = 8, caps = ( True, True ), uv = None, bone = 0, r1 = None, cap_uv = None ):
	"""An upright cylinder (or cone frustum, with r1 at the top) around the Z axis.
	uv( i, k ) maps its side as in loft, and cap_uv( i, p ) its caps as in cap; by
	default a cap spans the whole texture."""
	r1 = r if r1 is None else r1
	lo = [ ( x, y, z0 ) for x, y in circle( r, n, 180.0 / n ) ]
	hi = [ ( x, y, z1 ) for x, y in circle( r1, n, 180.0 / n ) ]
	if uv is None:
		uv = lambda i, k: ( i / n, k )
	loft( mesh, mat, group, [ lo, hi ], True, uv, bone )
	if caps[0] and r > 0:
		cap( mesh, mat, group, lo[::-1], uv = cap_uv or ( lambda i, p: ( 0.5 + p[0] / ( 2 * r ), 0.5 + p[1] / ( 2 * r ) ) ), bone = bone )
	if caps[1] and r1 > 0:
		cap( mesh, mat, group, hi, uv = cap_uv or ( lambda i, p: ( 0.5 + p[0] / ( 2 * r1 ), 0.5 + p[1] / ( 2 * r1 ) ) ), bone = bone )


def tube( mesh, mat, group, path, r, n = 6, uv = None, bone = 0, caps = True ):
	"""A round tube of radius r along path, a list of 3D points, its section carried
	along without twisting. uv( i, k ) as in loft."""
	path = [ np.asarray( p, dtype = float ) for p in path ]
	t = normalize( path[1] - path[0] )
	u = normalize( np.cross( t, ( 0.0, 0.0, 1.0 ) if abs( t[2] ) < 0.9 else ( 1.0, 0.0, 0.0 ) ) )
	loops = []
	for i, p in enumerate( path ):
		if 0 < i < len( path ) - 1:
			t = normalize( normalize( p - path[i - 1] ) + normalize( path[i + 1] - p ) )
		elif i:
			t = normalize( p - path[i - 1] )
		u = normalize( u - np.dot( u, t ) * t )
		v = np.cross( t, u )
		loops.append( [ p + r * ( math.cos( a ) * u + math.sin( a ) * v ) for a in ( 2 * math.pi * k / n for k in range( n ) ) ] )
	loft( mesh, mat, group, loops, True, uv, bone )
	if caps:
		cap( mesh, mat, group, loops[0][::-1], bone = bone )
		cap( mesh, mat, group, loops[-1], bone = bone )


def beam( mesh, mat, group, p0, p1, w, h, up = ( 0.0, 0.0, 1.0 ), uv = None, bone = 0, caps = ( True, True ) ):
	"""A square-ended bar from p0 to p1, w wide and h deep (h along up, squared to the
	bar). uv( i, k ) as in loft; the ends are mapped flat."""
	p0, p1 = np.asarray( p0, dtype = float ), np.asarray( p1, dtype = float )
	t = normalize( p1 - p0 )
	v = normalize( np.asarray( up, dtype = float ) - np.dot( up, t ) * t )
	u = np.cross( v, t )
	corners = ( ( -w / 2, -h / 2 ), ( w / 2, -h / 2 ), ( w / 2, h / 2 ), ( -w / 2, h / 2 ) )
	loops = [ [ p + a * u + b * v for a, b in corners ] for p in ( p0, p1 ) ]
	loft( mesh, mat, group, loops, True, uv, bone )
	g = mesh.group( 1 )
	if caps[0]:
		cap( mesh, mat, g, loops[0][::-1], bone = bone )
	if caps[1]:
		cap( mesh, mat, g, loops[1], bone = bone )


def prism_y( mesh, mat, group, poly, y0, y1, uv = None, bone = 0 ):
	"""A prism along Y, from y0 to y1 (y0 < y1), of a polygon of ( x, z ) points.
	uv( x, z ) maps the end faces; the sides run along the polygon."""
	pts = [ tuple( map( float, p ) ) for p in poly ]
	n = len( pts )
	if sum( pts[i][0] * pts[( i + 1 ) % n][1] - pts[( i + 1 ) % n][0] * pts[i][1] for i in range( n ) ) < 0:
		pts = pts[::-1]  # counterclockwise with x right and z up
	s = 0.0
	for i in range( n ):
		( ax, az ), ( bx, bz ) = pts[i], pts[( i + 1 ) % n]
		l = math.hypot( bx - ax, bz - az )
		mesh.quad( mat, group, ( ( ax, y0, az ), ( ax, y1, az ), ( bx, y1, bz ), ( bx, y0, bz ) ),
			( ( s, y0 ), ( s, y1 ), ( s + l, y1 ), ( s + l, y0 ) ), bone )
		s += l
	if uv is None:
		uv = lambda x, z: ( x, z )
	flat = mesh.group( 1 )
	# rotate_x( -90 ) lays local ( x, y ) at ( x, 0, -y ) facing +Y; rotate_x( 90 ) at ( x, 0, y ) facing -Y
	fill_plane( mesh, mat, flat, [ ( x, -z ) for x, z in pts ], translate( 0, y1, 0 ) @ rotate_x( -90 ), lambda x, y: uv( x, -y ), bone )
	fill_plane( mesh, mat, flat, pts, translate( 0, y0, 0 ) @ rotate_x( 90 ), uv, bone )


def extrude( mesh, mat, group, outline2d, z0, z1, uv_scale = 1.0, caps = ( True, True ), side_group = None, bone = 0, cap_uv = None ):
	"""A prism: a 2D polygon (counterclockwise) from z0 up to z1."""
	pts = np.array( outline2d, dtype = float )
	if _area2( pts ) < 0:
		pts = pts[::-1]
	n = len( pts )
	sg = group if side_group is None else side_group
	s = 0.0
	for i in range( n ):
		a, b = pts[i], pts[( i + 1 ) % n]
		l = np.linalg.norm( b - a )
		mesh.quad( mat, sg, ( ( *a, z0 ), ( *b, z0 ), ( *b, z1 ), ( *a, z1 ) ),
			( ( s * uv_scale, z0 * uv_scale ), ( ( s + l ) * uv_scale, z0 * uv_scale ), ( ( s + l ) * uv_scale, z1 * uv_scale ), ( s * uv_scale, z1 * uv_scale ) ), bone )
		s += l
	if cap_uv is None:
		cap_uv = lambda x, y: ( x * uv_scale, y * uv_scale )
	if caps[1]:
		fill( mesh, mat, group, pts, z1, True, cap_uv, bone )
	if caps[0]:
		fill( mesh, mat, group, pts, z0, False, cap_uv, bone )


# ---------------------------------------------------------------------------
# Output
# ---------------------------------------------------------------------------

def write_smd( path, mesh, bones, to_space, units ):
	"""Writes mesh as a reference SMD. bones: ( name, parent index, position ) with
	positions in mesh space; to_space turns a mesh-space vector into SMD space, and
	units scales lengths."""
	if mesh is not None and not mesh.tris:
		mesh = None
	if mesh is not None:
		N, area = mesh.normals()
	out = [ "version 1", "nodes" ]
	for i, ( name, parent, _ ) in enumerate( bones ):
		out.append( '  %d "%s" %d' % ( i, name, parent ) )
	out += [ "end", "skeleton", "time 0" ]
	for i, ( name, parent, pos ) in enumerate( bones ):
		local = np.asarray( pos, dtype = float ) - ( np.asarray( bones[parent][2], dtype = float ) if parent >= 0 else 0 )
		out.append( "  %d %.6f %.6f %.6f 0.000000 0.000000 0.000000" % ( i, *( to_space( local ) * units ) ) )
	out += [ "end" ]
	if mesh is not None:
		out.append( "triangles" )
		for t, ( mat, bone, g, P, uv ) in enumerate( mesh.tris ):
			if area[t] < 1e-9:
				continue
			out.append( mat )
			for k in range( 3 ):
				p = to_space( P[k] ) * units
				n = to_space( N[t, k] )
				b = bone[k] if isinstance( bone, tuple ) else bone
				links = b if isinstance( b, tuple ) else ( ( b, 1.0 ), )
				out.append( "  %d %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f %d %s" % (
					links[0][0], *p, *n, uv[k, 0], uv[k, 1], len( links ), " ".join( "%d %.6f" % link for link in links ) ) )
		out.append( "end" )
	with open( path, "w", newline = "\r\n" ) as f:
		f.write( "\n".join( out ) + "\n" )
