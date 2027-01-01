"""
Compares two compiled Source models (MDL + VVD + DX90 VTX + PHY) for the
things that matter in game: header flags and bounds, bones, materials, skins,
bodygroups, sequences, collision hull, and per-mesh triangle geometry
(positions, normals and UVs, compared as unordered sets so a compiler's vertex
reordering does not count as a difference).

Usage:
	python compare_mdl.py <a.mdl> <b.mdl>

The second model may have extra bodygroups, bodygroup options and materials
appended (that is how new options are added without disturbing existing
indices); those are listed but are not differences. Exit code is 0 when
everything shared matches.
"""

import collections
import os
import sys

sys.dont_write_bytecode = True  # keep __pycache__ out of the source tree

from decompile_mdl import Mdl, Phy, Vtx, Vvd

TOLERANCE_DIGITS = 3  # positions/normals/UVs compared to 1/1000


class Loaded:
	def __init__( self, path ):
		base = os.path.splitext( path )[0]
		self.mdl = Mdl( path )
		self.vvd = Vvd( base + ".vvd", self.mdl.checksum )
		self.vtx = Vtx( base + ".dx90.vtx", self.mdl.checksum, self.mdl )
		self.phy = Phy( base + ".phy", self.mdl.checksum ) if os.path.exists( base + ".phy" ) else None

	def mesh_triangles( self, bp, m ):
		"""material name -> Counter of canonical triangles."""
		mdl, vvd = self.mdl, self.vvd
		model = mdl.bodyparts[bp]["models"][m]
		base = model["vertexindex"] // 48
		out = collections.defaultdict( collections.Counter )
		for me, mesh in enumerate( model["meshes"] ):
			material = mdl.textures[mdl.skins[0][mesh["material"]]]
			for tri in self.vtx.triangles[bp][m][me]:
				verts = []
				for i in tri:
					v = vvd.vertices[base + mesh["vertexoffset"] + i]
					verts.append( tuple( round( x, TOLERANCE_DIGITS ) + 0.0 for x in v["pos"] + v["normal"] + v["uv"] ) )
				# Rotate so the smallest vertex is first; keeps winding, ignores start.
				k = verts.index( min( verts ) )
				out[material][tuple( verts[k:] + verts[:k] )] += 1
		return out


def close( a, b, eps = 1e-3 ):
	return all( abs( x - y ) <= eps for x, y in zip( a, b ) )


def unmatched( only_a, only_b ):
	"""Pairs leftover triangles that differ only by rounding at a bucket edge.
	Returns how many on each side have no partner within tolerance."""
	left = list( only_a.elements() )
	right = list( only_b.elements() )

	def same( x, y ):
		for k in range( 3 ):  # allow any rotation of the vertex order
			y_rot = y[k:] + y[:k]
			if all( close( p, q, 2e-3 ) for p, q in zip( x, y_rot ) ):
				return True
		return False

	for x in list( left ):
		for i, y in enumerate( right ):
			if same( x, y ):
				left.remove( x )
				del right[i]
				break
	return len( left ), len( right )


def compare( path_a, path_b ):
	a, b = Loaded( path_a ), Loaded( path_b )
	problems, notes = [], []

	def check( label, x, y ):
		if x != y:
			problems.append( "%s: %r != %r" % ( label, x, y ) )

	def check_appended( label, x, y ):
		# New bodygroups can bring new materials, which studiomdl appends;
		# existing indices (used by SubMaterials) must not move.
		if y[:len( x )] != x:
			problems.append( "%s: %r != %r" % ( label, x, y ) )
		elif len( y ) > len( x ):
			notes.append( "%s added: %r" % ( label, y[len( x ):] ) )

	ma, mb = a.mdl, b.mdl
	check( "name", ma.name, mb.name )
	check( "flags", hex( ma.flags ), hex( mb.flags ) )
	check( "surfaceprop", ma.surfaceprop, mb.surfaceprop )
	check( "contents", ma.contents, mb.contents )
	check_appended( "textures", ma.textures, mb.textures )
	check( "cdmaterials", ma.cdmaterials, mb.cdmaterials )
	if len( ma.skins ) != len( mb.skins ) or any( y[:len( x )] != x for x, y in zip( ma.skins, mb.skins ) ):
		problems.append( "skins: %r != %r" % ( ma.skins, mb.skins ) )
	check( "sequences", [ ( s["name"], s["activity"], s["flags"] ) for s in ma.sequences ], [ ( s["name"], s["activity"], s["flags"] ) for s in mb.sequences ] )
	check( "attachments", [ x["name"] for x in ma.attachments ], [ x["name"] for x in mb.attachments ] )
	if ma.version != mb.version:
		notes.append( "MDL version %d -> %d" % ( ma.version, mb.version ) )
	if not ( close( ma.hull[0], mb.hull[0] ) and close( ma.hull[1], mb.hull[1] ) ):
		notes.append( "hull %s -> %s" % ( ma.hull, mb.hull ) )
	if not close( ma.illumposition, mb.illumposition ):
		notes.append( "illumposition %s -> %s" % ( ma.illumposition, mb.illumposition ) )

	bones_a = [ x["name"] for x in ma.bones ]
	bones_b = [ x["name"] for x in mb.bones ]
	if bones_b[:len( bones_a )] != bones_a:
		problems.append( "bone order differs: %s != %s" % ( bones_a, bones_b ) )
	else:
		for x, y in zip( ma.bones, mb.bones ):
			if x["parent"] != y["parent"] or not close( x["pos"], y["pos"] ) or not close( x["rot"], y["rot"] ):
				problems.append( "bone %s differs" % x["name"] )
		if len( bones_b ) > len( bones_a ):
			notes.append( "bones added: %s" % bones_b[len( bones_a ):] )

	if [ p["name"] for p in ma.bodyparts ] != [ p["name"] for p in mb.bodyparts[:len( ma.bodyparts )] ]:
		problems.append( "bodygroup names/order differ" )
	for extra in mb.bodyparts[len( ma.bodyparts ):]:
		notes.append( "added bodygroup %s: %s" % ( extra["name"], [ m["name"] or "blank" for m in extra["models"] ] ) )
	for bp, part in enumerate( ma.bodyparts ):
		if bp >= len( mb.bodyparts ):
			break
		part_b = mb.bodyparts[bp]
		if len( part_b["models"] ) < len( part["models"] ):
			problems.append( "bodygroup %s lost options" % part["name"] )
			continue
		for extra in part_b["models"][len( part["models"] ):]:
			notes.append( "bodygroup %s: added option %r" % ( part["name"], extra["name"] ) )
		for m, model in enumerate( part["models"] ):
			ta, tb = a.mesh_triangles( bp, m ), b.mesh_triangles( bp, m )
			label = "%s[%d] %s" % ( part["name"], m, model["name"] or "blank" )
			if set( ta ) != set( tb ):
				problems.append( "%s: materials %s != %s" % ( label, sorted( ta ), sorted( tb ) ) )
				continue
			for material in ta:
				if ta[material] != tb[material]:
					missing, added = unmatched( ta[material] - tb[material], tb[material] - ta[material] )
					if missing or added:
						problems.append( "%s / %s: %d triangles only in A, %d only in B (of %d)" % ( label, material, missing, added, sum( ta[material].values() ) ) )

	if a.phy and b.phy:
		pa = sorted( tuple( round( x, 2 ) for x in p ) for s in a.phy.solids for pts, _ in s for p in pts )
		pb = sorted( tuple( round( x, 2 ) for x in p ) for s in b.phy.solids for pts, _ in s for p in pts )
		if len( pa ) != len( pb ) or not all( close( x, y, 0.05 ) for x, y in zip( pa, pb ) ):
			problems.append( "collision hull points differ:\n    %s\n    %s" % ( pa, pb ) )
	elif bool( a.phy ) != bool( b.phy ):
		problems.append( "only one model has collision" )

	for n in notes:
		print( "note: " + n )
	for p in problems:
		print( "DIFF: " + p )
	print( "%s: %d difference(s)" % ( "MATCH" if not problems else "MISMATCH", len( problems ) ) )
	return not problems


if __name__ == "__main__":
	if len( sys.argv ) != 3:
		print( __doc__ )
		sys.exit( 2 )
	sys.exit( 0 if compare( sys.argv[1], sys.argv[2] ) else 1 )
