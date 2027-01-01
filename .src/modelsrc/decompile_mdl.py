"""
Decompiles a Source engine model (MDL v44-v49, with its VVD, DX90 VTX and PHY)
into SMD reference meshes, an idle animation SMD, a collision SMD and a QC.

It is deliberately narrow: it handles what Photon's prop models use (rigid
skinning, any number of static bones, bodygroups, skin families, a single
idle sequence, LOD 0 only, and one or more convex collision pieces). Flexes,
eyeballs, multi-frame animations, attachments' parent offsets beyond the
basics, and IK are not decompiled. Run it on a model and read the QC it
writes before relying on it for something new.

Usage:
	python decompile_mdl.py <path/to/model.mdl> <output folder>

The QC it writes compiles back with GMod's bin/win64/studiomdl.exe to a model
whose vertices, normals, UVs, bodygroups and skins match the original. Check
that with compare_mdl.py before replacing a shipped model.
"""

import math
import os
import struct
import sys

# --------------------------------------------------------------------------
# Binary helpers
# --------------------------------------------------------------------------


class Reader:
	def __init__( self, data ):
		self.d = data

	def i32( self, o ):
		return struct.unpack_from( "<i", self.d, o )[0]

	def u16( self, o ):
		return struct.unpack_from( "<H", self.d, o )[0]

	def i16( self, o ):
		return struct.unpack_from( "<h", self.d, o )[0]

	def u8( self, o ):
		return self.d[o]

	def f32( self, o ):
		return struct.unpack_from( "<f", self.d, o )[0]

	def vec( self, o, n = 3 ):
		return struct.unpack_from( "<%df" % n, self.d, o )

	def cstr( self, o ):
		end = self.d.index( b"\0", o )
		return self.d[o:end].decode( "latin1" )

	def fixed_str( self, o, n ):
		return self.d[o:o + n].split( b"\0" )[0].decode( "latin1" )


# --------------------------------------------------------------------------
# MDL
# --------------------------------------------------------------------------

STUDIOHDR_FLAGS = {
	0x4: "$opaque",
	0x8: "$mostlyopaque",
	0x10: "$staticprop",
	0x800: "$noforcedfade",
	0x20000: "$donotcastshadows",
	0x40000: "$casttextureshadows",
	0x2000: "$constantdirectionallight",  # value comes from constdirectionallightdot
	0x10000: "$ambientboost",
}


class Mdl:
	def __init__( self, path ):
		r = self.r = Reader( open( path, "rb" ).read() )
		if r.d[0:4] != b"IDST":
			raise ValueError( "not an MDL: " + path )
		self.version = r.i32( 4 )
		if not 44 <= self.version <= 49:
			raise ValueError( "unsupported MDL version %d" % self.version )
		self.checksum = r.i32( 8 )
		self.name = r.fixed_str( 12, 64 )
		self.eyeposition = r.vec( 80 )
		self.illumposition = r.vec( 92 )
		self.hull = ( r.vec( 104 ), r.vec( 116 ) )
		self.view_bb = ( r.vec( 128 ), r.vec( 140 ) )
		self.flags = r.i32( 152 )

		h = {}
		names = [
			"numbones", "boneindex", "numbonecontrollers", "bonecontrollerindex",
			"numhitboxsets", "hitboxsetindex", "numlocalanim", "localanimindex",
			"numlocalseq", "localseqindex", "activitylistversion", "eventsindexed",
			"numtextures", "textureindex", "numcdtextures", "cdtextureindex",
			"numskinref", "numskinfamilies", "skinindex", "numbodyparts", "bodypartindex",
			"numlocalattachments", "localattachmentindex", "numlocalnodes", "localnodeindex",
			"localnodenameindex", "numflexdesc", "flexdescindex", "numflexcontrollers",
			"flexcontrollerindex", "numflexrules", "flexruleindex", "numikchains", "ikchainindex",
			"nummouths", "mouthindex", "numlocalposeparameters", "localposeparamindex",
			"surfacepropindex", "keyvalueindex", "keyvaluesize",
		]
		for k, n in enumerate( names ):
			h[n] = r.i32( 156 + 4 * k )
		self.h = h
		self.mass = r.f32( 328 )
		self.contents = r.i32( 332 )
		self.constdirectionallightdot = r.u8( 376 )
		self.surfaceprop = r.cstr( h["surfacepropindex"] )
		self.keyvalues = r.d[h["keyvalueindex"]:h["keyvalueindex"] + h["keyvaluesize"]].rstrip( b"\0" ).decode( "latin1" ) if h["keyvaluesize"] else ""

		if h["numflexdesc"] or h["numikchains"] or h["nummouths"] or h["numlocalposeparameters"]:
			print( "WARNING: model has flexes / IK / pose parameters, which this tool does not decompile" )

		self.read_bones()
		self.read_textures()
		self.read_bodyparts()
		self.read_attachments()
		self.read_sequences()
		self.read_hitboxes()

	def read_bones( self ):
		r, h = self.r, self.h
		self.bones = []
		for b in range( h["numbones"] ):
			o = h["boneindex"] + b * 216
			self.bones.append( {
				"name": r.cstr( o + r.i32( o ) ),
				"parent": r.i32( o + 4 ),
				"pos": r.vec( o + 32 ),
				"quat": r.vec( o + 44, 4 ),
				"rot": r.vec( o + 60 ),
				"flags": r.i32( o + 160 ),
				"proctype": r.i32( o + 164 ),
				"surfaceprop": r.cstr( o + r.i32( o + 176 ) ),
				"contents": r.i32( o + 180 ),
			} )
			if self.bones[-1]["proctype"]:
				print( "WARNING: bone %s has a procedural rule, which this tool does not decompile" % self.bones[-1]["name"] )

	def read_textures( self ):
		r, h = self.r, self.h
		self.textures = []
		for t in range( h["numtextures"] ):
			o = h["textureindex"] + t * 64
			self.textures.append( r.cstr( o + r.i32( o ) ) )
		self.cdmaterials = [ r.cstr( r.i32( h["cdtextureindex"] + 4 * t ) ) for t in range( h["numcdtextures"] ) ]
		self.skins = []
		for f in range( h["numskinfamilies"] ):
			self.skins.append( list( struct.unpack_from( "<%dh" % h["numskinref"], r.d, h["skinindex"] + f * h["numskinref"] * 2 ) ) )

	def read_bodyparts( self ):
		r, h = self.r, self.h
		self.bodyparts = []
		for bp in range( h["numbodyparts"] ):
			o = h["bodypartindex"] + bp * 16
			part = { "name": r.cstr( o + r.i32( o ) ), "base": r.i32( o + 8 ), "models": [] }
			nmodels, modelindex = r.i32( o + 4 ), r.i32( o + 12 )
			for m in range( nmodels ):
				mo = o + modelindex + m * 148
				model = {
					"name": r.fixed_str( mo, 64 ),
					"numvertices": r.i32( mo + 80 ),
					"vertexindex": r.i32( mo + 84 ),
					"meshes": [],
				}
				if r.i32( mo + 100 ):
					print( "WARNING: model %s has eyeballs, which this tool does not decompile" % model["name"] )
				for me in range( r.i32( mo + 72 ) ):
					meo = mo + r.i32( mo + 76 ) + me * 116
					if r.i32( meo + 16 ):
						print( "WARNING: mesh in %s has flexes, which this tool does not decompile" % model["name"] )
					model["meshes"].append( {
						"material": r.i32( meo ),
						"numvertices": r.i32( meo + 8 ),
						"vertexoffset": r.i32( meo + 12 ),
					} )
				part["models"].append( model )
			self.bodyparts.append( part )

	def read_attachments( self ):
		r, h = self.r, self.h
		self.attachments = []
		for a in range( h["numlocalattachments"] ):
			o = h["localattachmentindex"] + a * 92
			m = r.vec( o + 12, 12 )
			self.attachments.append( {
				"name": r.cstr( o + r.i32( o ) ),
				"bone": r.i32( o + 8 ),
				"matrix": m,
			} )

	def read_sequences( self ):
		r, h = self.r, self.h
		self.sequences = []
		for s in range( h["numlocalseq"] ):
			o = h["localseqindex"] + s * 212
			self.sequences.append( {
				"name": r.cstr( o + r.i32( o + 4 ) ),
				"activity": r.cstr( o + r.i32( o + 8 ) ),
				"flags": r.i32( o + 12 ),
				"actweight": r.i32( o + 20 ),
			} )
		self.anims = []
		for a in range( h["numlocalanim"] ):
			o = h["localanimindex"] + a * 100
			self.anims.append( {
				"name": r.cstr( o + r.i32( o + 4 ) ),
				"fps": r.f32( o + 8 ),
				"flags": r.i32( o + 12 ),
				"numframes": r.i32( o + 16 ),
			} )
		for a in self.anims:
			if a["numframes"] > 1:
				print( "WARNING: animation %s has %d frames; only the bind pose is written" % ( a["name"], a["numframes"] ) )

	def read_hitboxes( self ):
		r, h = self.r, self.h
		self.hitboxsets = []
		for hs in range( h["numhitboxsets"] ):
			o = h["hitboxsetindex"] + hs * 12
			boxes = []
			for i in range( r.i32( o + 4 ) ):
				ho = o + r.i32( o + 8 ) + i * 68
				boxes.append( ( r.i32( ho ), r.i32( ho + 4 ), r.vec( ho + 8 ), r.vec( ho + 20 ) ) )
			self.hitboxsets.append( ( r.cstr( o + r.i32( o ) ), boxes ) )


# --------------------------------------------------------------------------
# VVD
# --------------------------------------------------------------------------


class Vvd:
	VERTEX = struct.Struct( "<3f3BB3f3f2f" )

	def __init__( self, path, checksum ):
		r = Reader( open( path, "rb" ).read() )
		if r.d[0:4] != b"IDSV":
			raise ValueError( "not a VVD: " + path )
		if r.i32( 8 ) != checksum:
			raise ValueError( "VVD checksum does not match the MDL" )
		num_lod_verts = r.i32( 16 )  # LOD 0
		num_fixups, fixup_start, vertex_start = r.i32( 48 ), r.i32( 52 ), r.i32( 56 )

		def vertex( i ):
			v = self.VERTEX.unpack_from( r.d, vertex_start + i * 48 )
			return {
				"weights": v[0:3],
				"bones": v[3:6],
				"numbones": v[6],
				"pos": v[7:10],
				"normal": v[10:13],
				"uv": v[13:15],
			}

		if num_fixups:
			# Rebuild the LOD 0 vertex list from the fixup table.
			self.vertices = []
			for f in range( num_fixups ):
				lod, src, count = struct.unpack_from( "<3i", r.d, fixup_start + f * 12 )
				if lod >= 0:
					self.vertices.extend( vertex( src + k ) for k in range( count ) )
		else:
			self.vertices = [ vertex( i ) for i in range( num_lod_verts ) ]


# --------------------------------------------------------------------------
# VTX (OptimizedModel, version 7)
# --------------------------------------------------------------------------


class Vtx:
	def __init__( self, path, checksum, mdl ):
		r = Reader( open( path, "rb" ).read() )
		if r.i32( 0 ) != 7:
			raise ValueError( "unsupported VTX version %d" % r.i32( 0 ) )
		if r.i32( 16 ) != checksum:
			raise ValueError( "VTX checksum does not match the MDL" )
		# Newer (MDL v49-era) compilers added topology fields to the strip group
		# header, making it 33 bytes instead of 25. Parse with each size and keep
		# the one whose every triangle references a real mesh vertex.
		errors = []
		for size in ( 25, 33 ):
			try:
				self.triangles = self.read_triangles( r, size )
				self.validate( mdl )
				self.strip_group_size = size
				return
			except ( struct.error, IndexError, ValueError ) as e:
				errors.append( "%d-byte strip groups: %s" % ( size, e ) )
		raise ValueError( "could not parse VTX (%s)" % "; ".join( errors ) )

	def read_triangles( self, r, strip_group_size ):
		num_bodyparts, bodypart_offset = r.i32( 28 ), r.i32( 32 )
		# triangles[bodypart][model][mesh] = list of (a, b, c) mesh-local vertex ids
		triangles = []
		for bp in range( num_bodyparts ):
			bpo = bodypart_offset + bp * 8
			models = []
			for m in range( r.i32( bpo ) ):
				mo = bpo + r.i32( bpo + 4 ) + m * 8
				lodo = mo + r.i32( mo + 4 )  # LOD 0 only
				meshes = []
				for me in range( r.i32( lodo ) ):
					meo = lodo + r.i32( lodo + 4 ) + me * 9
					tris = []
					for sg in range( r.i32( meo ) ):
						sgo = meo + r.i32( meo + 4 ) + sg * strip_group_size
						tris.extend( self.read_strip_group( r, sgo ) )
					meshes.append( tris )
				models.append( meshes )
			triangles.append( models )
		return triangles

	def validate( self, mdl ):
		if len( self.triangles ) != len( mdl.bodyparts ):
			raise ValueError( "body part count differs from the MDL" )
		for bp, part in enumerate( mdl.bodyparts ):
			if len( self.triangles[bp] ) != len( part["models"] ):
				raise ValueError( "model count differs in body part %s" % part["name"] )
			for m, model in enumerate( part["models"] ):
				if len( self.triangles[bp][m] ) != len( model["meshes"] ):
					raise ValueError( "mesh count differs in %s" % model["name"] )
				for me, mesh in enumerate( model["meshes"] ):
					for tri in self.triangles[bp][m][me]:
						if max( tri ) >= mesh["numvertices"]:
							raise ValueError( "vertex index out of range in %s" % model["name"] )

	@staticmethod
	def read_strip_group( r, sgo ):
		num_verts, vert_offset = r.i32( sgo ), r.i32( sgo + 4 )
		num_indices, index_offset = r.i32( sgo + 8 ), r.i32( sgo + 12 )
		num_strips, strip_offset = r.i32( sgo + 16 ), r.i32( sgo + 20 )
		# Each strip group vertex is 9 bytes; origMeshVertID is at +4.
		orig = [ r.u16( sgo + vert_offset + v * 9 + 4 ) for v in range( num_verts ) ]
		indices = struct.unpack_from( "<%dH" % num_indices, r.d, sgo + index_offset )
		tris = []
		for s in range( num_strips ):
			so = sgo + strip_offset + s * 27
			n, io = r.i32( so ), r.i32( so + 4 )
			vo = r.i32( so + 12 )
			flags = r.u8( so + 18 )
			idx = indices[io:io + n]
			if flags & 2:  # triangle strip
				for k in range( len( idx ) - 2 ):
					a, b, c = idx[k], idx[k + 1], idx[k + 2]
					if k & 1:
						a, b = b, a
					if a != b and b != c and a != c:
						tris.append( ( orig[a + vo], orig[b + vo], orig[c + vo] ) )
			else:  # triangle list
				for k in range( 0, len( idx ), 3 ):
					tris.append( ( orig[idx[k] + vo], orig[idx[k + 1] + vo], orig[idx[k + 2] + vo] ) )
		return tris


# --------------------------------------------------------------------------
# PHY
# --------------------------------------------------------------------------

METERS_TO_INCHES = 1 / 0.0254


class Phy:
	def __init__( self, path, checksum ):
		r = Reader( open( path, "rb" ).read() )
		header_size, _, solid_count, phy_checksum = struct.unpack_from( "<4i", r.d, 0 )
		if phy_checksum != checksum:
			print( "WARNING: PHY checksum does not match the MDL" )
		self.solids = []  # list of solids; each solid is a list of convex pieces (points, triangles)
		o = header_size
		for s in range( solid_count ):
			size = r.i32( o )
			start = o + 4
			if r.d[start:start + 4] != b"VPHY":
				raise ValueError( "legacy (pre-VPHY) collision data is not supported" )
			surface = start + 28
			self.solids.append( self.read_compact_surface( r, surface ) )
			o = start + size
		self.text = r.d[o:].rstrip( b"\0" ).decode( "latin1" )

	@staticmethod
	def read_compact_surface( r, surface ):
		ledgetree_root = surface + r.i32( surface + 32 )
		pieces = []
		ledge = surface + 48
		while ledge < ledgetree_root:
			point_offset = r.i32( ledge )
			size = ( r.i32( ledge + 8 ) >> 8 ) * 16
			num_tris = r.i16( ledge + 12 )
			tris = []
			max_point = 0
			for t in range( num_tris ):
				to = ledge + 16 + t * 16
				idx = [ r.i32( to + 4 + e * 4 ) & 0xFFFF for e in range( 3 ) ]
				tris.append( idx )
				max_point = max( max_point, *idx )
			points = []
			for p in range( max_point + 1 ):
				x, y, z = r.vec( ledge + point_offset + p * 16 )
				# IVP space (meters, Y down, Z forward) to Source space (inches).
				points.append( ( x * METERS_TO_INCHES, z * METERS_TO_INCHES, -y * METERS_TO_INCHES ) )
			pieces.append( ( points, tris ) )
			if size <= 0:
				break
			ledge += size
		return pieces


# --------------------------------------------------------------------------
# Writing
# --------------------------------------------------------------------------


def fmt( x ):
	s = "%.6f" % x
	return "0.000000" if s == "-0.000000" else s


def write_skeleton( f, bones ):
	f.write( "version 1\nnodes\n" )
	for i, b in enumerate( bones ):
		f.write( '  %d "%s" %d\n' % ( i, b["name"], b["parent"] ) )
	f.write( "end\nskeleton\ntime 0\n" )
	for i, b in enumerate( bones ):
		f.write( "  %d %s %s\n" % ( i, " ".join( fmt( v ) for v in b["pos"] ), " ".join( fmt( v ) for v in b["rot"] ) ) )
	f.write( "end\n" )


def face_normal( a, b, c ):
	u = [ b[i] - a[i] for i in range( 3 ) ]
	v = [ c[i] - a[i] for i in range( 3 ) ]
	return ( u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0] )


def detect_winding( mdl, vvd, vtx ):
	"""Returns True when VTX triangles must be reversed to face their vertex normals (SMD is CCW)."""
	agree = disagree = 0
	for bp_index, part in enumerate( mdl.bodyparts ):
		for m_index, model in enumerate( part["models"] ):
			base = model["vertexindex"] // 48
			for me_index, mesh in enumerate( model["meshes"] ):
				for a, b, c in vtx.triangles[bp_index][m_index][me_index]:
					va, vb, vc = ( vvd.vertices[base + mesh["vertexoffset"] + i ] for i in ( a, b, c ) )
					n = face_normal( va["pos"], vb["pos"], vc["pos"] )
					avg = [ va["normal"][i] + vb["normal"][i] + vc["normal"][i] for i in range( 3 ) ]
					dot = sum( n[i] * avg[i] for i in range( 3 ) )
					if dot > 0:
						agree += 1
					elif dot < 0:
						disagree += 1
	return disagree > agree


def write_reference( path, mdl, vvd, vtx, bp_index, m_index, reverse ):
	model = mdl.bodyparts[bp_index]["models"][m_index]
	base = model["vertexindex"] // 48
	with open( path, "w", newline = "\n" ) as f:
		write_skeleton( f, mdl.bones )
		f.write( "triangles\n" )
		# A $staticprop has studiomdl's turn baked into its vertices (other models
		# carry it on the root bone instead), so it is undone here.
		unturn = model_to_smd if mdl.flags & 0x10 else ( lambda p: p )
		for me_index, mesh in enumerate( model["meshes"] ):
			material = mdl.textures[mdl.skins[0][mesh["material"]]]
			for tri in vtx.triangles[bp_index][m_index][me_index]:
				if reverse:
					tri = ( tri[0], tri[2], tri[1] )
				f.write( material + "\n" )
				for i in tri:
					v = vvd.vertices[base + mesh["vertexoffset"] + i]
					links = [ ( v["bones"][k], v["weights"][k] ) for k in range( v["numbones"] ) ]
					f.write( "  %d %s %s %s %s %d %s\n" % (
						links[0][0],
						" ".join( fmt( x ) for x in unturn( v["pos"] ) ),
						" ".join( fmt( x ) for x in unturn( v["normal"] ) ),
						fmt( v["uv"][0] ), fmt( 1 - v["uv"][1] ),
						len( links ),
						" ".join( "%d %s" % ( b, fmt( w ) ) for b, w in links ),
					) )
		f.write( "end\n" )


def write_animation( path, mdl ):
	with open( path, "w", newline = "\n" ) as f:
		write_skeleton( f, mdl.bones )


def model_to_smd( p ):
	# studiomdl rotates SMD geometry +90 degrees about Z on compile ((x, y) ->
	# (-y, x)), so model space (+X forward) maps back with (x, y) -> (y, -x).
	return ( p[1], -p[0], p[2] )


def write_collision( path, mdl, phy ):
	# Collision points are stored in model space, after studiomdl's rotation;
	# undo it so they line up with the reference SMDs.
	with open( path, "w", newline = "\n" ) as f:
		write_skeleton( f, mdl.bones )
		f.write( "triangles\n" )
		for solid in phy.solids:
			for points, tris in solid:
				for tri in tris:
					a, b, c = ( model_to_smd( points[i] ) for i in tri )
					n = face_normal( a, c, b )
					length = math.sqrt( sum( x * x for x in n ) ) or 1
					n = " ".join( fmt( x / length ) for x in n )
					f.write( "phy\n" )
					for p in ( a, c, b ):
						f.write( "  0 %s %s 0 0\n" % ( " ".join( fmt( x ) for x in p ), n ) )
		f.write( "end\n" )


def parse_keyvalues( text ):
	out = {}
	for line in text.splitlines():
		parts = line.strip().split( '"' )
		if len( parts ) >= 5:
			out[parts[1]] = parts[3]
	return out


def smd_name( model, fallback ):
	name = os.path.splitext( os.path.basename( model["name"] ) )[0] if model["name"] else ""
	return ( name or fallback ) + ".smd"


def decompile( mdl_path, out_dir ):
	base = os.path.splitext( mdl_path )[0]
	mdl = Mdl( mdl_path )
	vvd = Vvd( base + ".vvd", mdl.checksum )
	vtx = Vtx( base + ".dx90.vtx", mdl.checksum, mdl )
	phy = Phy( base + ".phy", mdl.checksum ) if os.path.exists( base + ".phy" ) else None
	os.makedirs( out_dir, exist_ok = True )

	reverse = detect_winding( mdl, vvd, vtx )

	qc = []
	qc.append( "// Decompiled from %s by .src/modelsrc/decompile_mdl.py (MDL v%d)." % ( mdl.name, mdl.version ) )
	qc.append( '$modelname "%s"' % mdl.name.replace( "\\", "/" ) )
	qc.append( "" )

	used = set()
	written = {}

	def unique_smd( model, fallback ):
		name = smd_name( model, fallback )
		stem, ext = os.path.splitext( name )
		k = 1
		while name.lower() in used:
			k += 1
			name = "%s_%d%s" % ( stem, k, ext )
		used.add( name.lower() )
		return name

	for bp_index, part in enumerate( mdl.bodyparts ):
		entries = []
		for m_index, model in enumerate( part["models"] ):
			if not model["meshes"]:
				entries.append( "\tblank" )
				continue
			name = unique_smd( model, "%s_%d" % ( part["name"], m_index ) )
			write_reference( os.path.join( out_dir, name ), mdl, vvd, vtx, bp_index, m_index, reverse )
			written[( bp_index, m_index )] = name
			entries.append( '\tstudio "%s"' % name )
		qc.append( '$bodygroup "%s"\n{\n%s\n}' % ( part["name"], "\n".join( entries ) ) )
		qc.append( "" )

	qc.append( '$surfaceprop "%s"' % mdl.surfaceprop )
	if mdl.contents not in ( 0, 1 ):
		qc.append( "$contents %d // raw CONTENTS_ flags" % mdl.contents )
	for flag, cmd in STUDIOHDR_FLAGS.items():
		if mdl.flags & flag:
			if flag == 0x2000:
				qc.append( "%s %f" % ( cmd, mdl.constdirectionallightdot / 255 ) )
			else:
				qc.append( cmd )
	qc.append( "" )
	for cd in mdl.cdmaterials:
		qc.append( '$cdmaterials "%s"' % cd.replace( "\\", "/" ) )
	if len( mdl.skins ) > 1:
		# Only the slots that change between families need to be listed.
		columns = [ c for c in range( len( mdl.skins[0] ) ) if len( { fam[c] for fam in mdl.skins } ) > 1 ]
		rows = [ "\t{ %s }" % " ".join( '"%s"' % mdl.textures[fam[c]] for c in columns ) for fam in mdl.skins ]
		qc.append( "$texturegroup \"skinfamilies\"\n{\n%s\n}" % "\n".join( rows ) )
	qc.append( "" )

	if mdl.attachments:
		for a in mdl.attachments:
			m = a["matrix"]
			qc.append( '$attachment "%s" "%s" %s %s %s absolute' % ( a["name"], mdl.bones[a["bone"]]["name"], fmt( m[3] ), fmt( m[7] ), fmt( m[11] ) ) )
		qc.append( "" )

	if not mdl.flags & 0x1:
		# Hitboxes were authored rather than generated; keep them.
		for name, boxes in mdl.hitboxsets:
			qc.append( '$hboxset "%s"' % name )
			for bone, group, bbmin, bbmax in boxes:
				qc.append( '$hbox %d "%s" %s %s' % ( group, mdl.bones[bone]["name"], " ".join( fmt( v ) for v in bbmin ), " ".join( fmt( v ) for v in bbmax ) ) )
		qc.append( "" )

	write_animation( os.path.join( out_dir, "idle.smd" ), mdl )
	for seq in mdl.sequences:
		options = []
		if seq["activity"]:
			options.append( "activity %s %d" % ( seq["activity"], seq["actweight"] ) )
		fps = mdl.anims[0]["fps"] if mdl.anims else 30
		options.append( "fps %g" % fps )
		if seq["flags"] & 0x1:
			options.append( "loop" )
		qc.append( '$sequence "%s" "idle.smd" %s' % ( seq["name"], " ".join( options ) ) )
	qc.append( "" )

	if phy:
		write_collision( os.path.join( out_dir, "collision.smd" ), mdl, phy )
		kv = parse_keyvalues( phy.text )
		pieces = sum( len( s ) for s in phy.solids )
		body = [ '\t$mass %s' % kv.get( "mass", mdl.mass ) ]
		if pieces > 1:
			body.append( "\t$concave" )
		qc.append( '$collisionmodel "collision.smd"\n{\n%s\n}' % "\n".join( body ) )
		if len( phy.solids ) > 1:
			print( "WARNING: %d physics solids (ragdoll) were flattened into one collision model" % len( phy.solids ) )

	with open( os.path.join( out_dir, os.path.splitext( os.path.basename( mdl_path ) )[0] + ".qc" ), "w", newline = "\n" ) as f:
		f.write( "\n".join( qc ) + "\n" )

	print( "Decompiled %s: %d bones, %d bodygroups, %d textures, winding %s" % (
		mdl.name, len( mdl.bones ), len( mdl.bodyparts ), len( mdl.textures ), "reversed" if reverse else "kept" ) )


if __name__ == "__main__":
	if len( sys.argv ) != 3:
		print( __doc__ )
		sys.exit( 1 )
	decompile( sys.argv[1], sys.argv[2] )
