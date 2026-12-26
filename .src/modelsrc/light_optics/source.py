"""
Reads the parts of a compiled model that light_optics works from, in the space a light is
placed in, and works in the frame of a light: x out of the light, y to the viewer's right as
they look at it, z up. The frame of a light at ( position, angles ) is the space of a model
placed there with those angles, so a mesh modeled facing +X is a light's mesh as it is.
"""

import math
import os
import struct
import sys

import numpy as np

sys.dont_write_bytecode = True  # keep __pycache__ out of the source tree

HERE = os.path.dirname( os.path.abspath( __file__ ) )
SOURCES = os.path.normpath( os.path.join( HERE, ".." ) )
REPO = os.path.normpath( os.path.join( SOURCES, "..", ".." ) )

sys.path.insert( 0, SOURCES )

import decompile_mdl

STATIC_PROP = 0x10

# How the root bone of a model is turned about Z in the game, in degrees, where it is not the
# usual 90 (0 for a model compiled as a static prop). Read from the game with GetBoneMatrix.
ROOT_TURN = { "sentry/props/nforce_18": -90 }


def rotation( angles ):
	"""The matrix of a Source ( pitch, yaw, roll ), its columns forward, left and up."""
	p, y, r = ( math.radians( a ) for a in angles )
	cp, sp, cy, sy, cr, sr = math.cos( p ), math.sin( p ), math.cos( y ), math.sin( y ), math.cos( r ), math.sin( r )
	return np.array( [
		[ cp * cy, sr * sp * cy - cr * sy, cr * sp * cy + sr * sy ],
		[ cp * sy, sr * sp * sy + cr * cy, cr * sp * sy - sr * cy ],
		[ -sp, sr * cp, cr * cp ],
	] )


def _quaternion( q ):
	x, y, z, w = q
	return np.array( [
		[ 1 - 2 * ( y * y + z * z ), 2 * ( x * y - z * w ), 2 * ( x * z + y * w ) ],
		[ 2 * ( x * y + z * w ), 1 - 2 * ( x * x + z * z ), 2 * ( y * z - x * w ) ],
		[ 2 * ( x * z - y * w ), 2 * ( y * z + x * w ), 1 - 2 * ( x * x + y * y ) ],
	] )


class Model:
	"""Every triangle of a model: material, bodypart and model (choice) of the bodypart, and
	its corners' positions, normals and texture coordinates.

	bone: the name of a bone to give positions in the space of, for lights with a BoneParent;
	only what is weighted to that bone is read. Without it they are in the entity's space."""

	def __init__( self, name, bone = None ):
		self.name = name
		stem = os.path.join( REPO, "models", *name.split( "/" ) )
		mdl = decompile_mdl.Mdl( stem + ".mdl" )
		vvd = decompile_mdl.Vvd( stem + ".vvd", mdl.checksum )
		vtx = decompile_mdl.Vtx( stem + ".dx90.vtx", mdl.checksum, mdl )

		names = [ b["name"] for b in mdl.bones ]
		if bone is not None and bone not in names:
			sys.exit( "%s has no bone %s (it has %s)" % ( name, bone, ", ".join( names ) ) )
		transforms = self._transforms( mdl, name )

		material, part, choice, position, normal, uv = [], [], [], [], [], []
		for p, bodypart in enumerate( mdl.bodyparts ):
			for c, model in enumerate( bodypart["models"] ):
				base = model["vertexindex"] // 48
				for index, mesh in enumerate( model["meshes"] ):
					for tri in vtx.triangles[p][c][index]:
						corners = [ vvd.vertices[base + mesh["vertexoffset"] + i] for i in tri ]
						on = corners[0]["bones"][0]
						if bone is not None and names[on] != bone:
							continue
						pose, to_bone = transforms[on]
						m = to_bone if bone is not None else pose @ to_bone
						material.append( mdl.textures[mdl.skins[0][mesh["material"]]].lower() )
						part.append( p )
						choice.append( c )
						position.append( [ m[:3, :3] @ v["pos"] + m[:3, 3] for v in corners ] )
						normal.append( [ m[:3, :3] @ v["normal"] for v in corners ] )
						uv.append( [ v["uv"] for v in corners ] )
		self.material = np.array( material )
		self.part, self.choice = np.array( part ), np.array( choice )
		self.position, self.normal, self.uv = np.array( position ), np.array( normal ), np.array( uv )
		self._pieces = {}

	def shown( self, choices ):
		"""Which triangles show with these bodygroup choices ( bodypart to choice, 0 where it is
		not given )."""
		wanted = np.zeros( self.part.max() + 1, int )
		for part, choice in choices.items():
			wanted[part] = choice
		return self.choice == wanted[self.part]

	def pieces( self, material ):
		"""The connected pieces of a material, each of one model of one bodypart."""
		if material not in self._pieces:
			self._pieces[material] = []
			of = self.material == material
			for part, choice in sorted( set( zip( self.part[of].tolist(), self.choice[of].tolist() ) ) ):
				index = np.where( of & ( self.part == part ) & ( self.choice == choice ) )[0]
				self._pieces[material] += [ index[piece] for piece in connected( self.position[index] ) ]
		return self._pieces[material]

	@staticmethod
	def _transforms( mdl, name ):
		"""Each bone's ( bone to entity at the idle pose, stored to bone )."""
		data, out = mdl.r.d, []
		turn = ROOT_TURN.get( name, 0 if mdl.flags & STATIC_PROP else 90 )
		for i in range( mdl.h["numbones"] ):
			at = mdl.h["boneindex"] + i * 216
			parent = struct.unpack_from( "<i", data, at + 4 )[0]
			pose = np.eye( 4 )
			pose[:3, :3] = _quaternion( struct.unpack_from( "<4f", data, at + 44 ) )
			pose[:3, 3] = struct.unpack_from( "<3f", data, at + 32 )
			if parent >= 0:
				pose = out[parent][0] @ pose
			else:
				root = np.eye( 4 )
				root[:3, :3] = rotation( ( 0, turn, 0 ) )
				pose = root @ pose
			to_bone = np.vstack( [ np.array( struct.unpack_from( "<12f", data, at + 96 ) ).reshape( 3, 4 ), [ 0, 0, 0, 1 ] ] )
			out.append( ( pose, to_bone ) )
		return out

	def frame( self, position, angles ):
		"""The model in the frame of a light at ( position, angles )."""
		return Frame( self, np.array( position, float ), rotation( angles ) )


class Frame:
	"""A model in a light's frame."""

	def __init__( self, model, origin, axes ):
		self.model, self.origin, self.axes = model, origin, axes
		self.position = ( model.position - origin ) @ axes
		self.normal = model.normal @ axes
		self.material = model.material

	def outward( self, points ):
		"""Points of the light's frame in the model's space."""
		return np.asarray( points ) @ self.axes.T + self.origin

	def outward_normals( self, normals ):
		return np.asarray( normals ) @ self.axes.T

	def select( self, material, width, height, near, far, choices = {} ):
		"""The triangles of a material whose middle is within width and height of the light
		and from near to far out of it, as indices. choices: the model shown for a bodypart
		( bodypart number to choice, 0 where it is not given )."""
		middle = self.position.mean( 1 )
		inside = ( np.abs( middle[:, 1] ) < width ) & ( np.abs( middle[:, 2] ) < height )
		inside &= ( middle[:, 0] > near ) & ( middle[:, 0] < far ) & ( self.material == material )
		return np.where( inside & self.model.shown( choices ) )[0]

	def islands( self, material, width, height, near, far, choices = {} ):
		"""The same, but whole connected pieces: every piece with its middle in the box."""
		pieces = []
		shown = self.model.shown( choices )
		for index in self.model.pieces( material ):
			if not shown[index[0]]:
				continue
			points = self.position[index].reshape( -1, 3 )
			middle = ( points.min( 0 ) + points.max( 0 ) ) / 2
			if abs( middle[1] ) < width and abs( middle[2] ) < height and near < middle[0] < far:
				pieces.append( index )
		return pieces

	def bounds( self, index ):
		points = self.position[index].reshape( -1, 3 )
		return points.min( 0 ), points.max( 0 )


def connected( triangles ):
	"""Groups of triangles joined by shared corners, as lists of indices, largest first."""
	parent = list( range( len( triangles ) ) )

	def find( a ):
		while parent[a] != a:
			parent[a] = parent[parent[a]]
			a = parent[a]
		return a

	seen = {}
	for i, corners in enumerate( np.round( triangles, 3 ) ):
		for corner in corners:
			key = tuple( corner + 0.0 )
			if key in seen:
				parent[find( i )] = find( seen[key] )
			else:
				seen[key] = i
	groups = {}
	for i in range( len( triangles ) ):
		groups.setdefault( find( i ), [] ).append( i )
	return sorted( ( np.array( g ) for g in groups.values() ), key = len, reverse = True )


def cast( triangles, origins, direction ):
	"""Distance along each ray to the first triangle hit (inf for none)."""
	origins = np.asarray( origins, float )
	out = np.full( len( origins ), np.inf )
	if not len( triangles ):
		return out
	v0, e1, e2 = triangles[:, 0], triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0]
	d = np.asarray( direction, float )
	h = np.cross( d, e2 )
	a = np.einsum( "tk,tk->t", h, e1 )
	ok = np.abs( a ) > 1e-12
	f = np.where( ok, 1 / np.where( ok, a, 1 ), 0 )
	for i, o in enumerate( origins ):
		s = o - v0
		u = f * np.einsum( "tk,tk->t", s, h )
		q = np.cross( s, e1 )
		v = f * ( q @ d )
		t = f * np.einsum( "tk,tk->t", e2, q )
		hit = ok & ( u >= 0 ) & ( v >= 0 ) & ( u + v <= 1 ) & ( t > 1e-6 )
		if hit.any():
			out[i] = t[hit].min()
	return out
