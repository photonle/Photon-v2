"""
Makes the textures the meshes in optics.py are drawn with when lit, materials/photon/lights/:

	simulated   code3_xt_mesh, code3_torus_mesh, fs_impaxx_mesh, sos_ford96t_mesh,
	            sos_undercover_mesh, whe_dominator_mesh, whe_inneredge_mesh, whe_ion_mesh
	composed    code3_board_mesh, fs_opticom_mesh, sos_mpower_mesh, whe_par46_mesh

A simulated one is a head's own reflector, read from its model, with emitters where its LEDs
are, path traced from straight ahead. The Ion and the Dominator have no reflector in their
models, so theirs is made here: a parabolic cup around each LED behind a finely ribbed cover.
A composed one puts the lit floor below into a picture of a 2D light.

The game draws a light as texture times color, so the textures are gray: white is the light's
full color, and FLOOR what an optic shows where no LED is seen in it.

Usage (Blender 4.5 or later; add names to make only those):

	blender --background --python render_optics.py [-- whe_ion_mesh ...]
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True  # keep __pycache__ out of the source tree

HERE = os.path.dirname( os.path.abspath( __file__ ) )
sys.path.insert( 0, HERE )

import optics
import source

LIGHTS = os.path.join( source.REPO, "materials", "photon", "lights" )

FLOOR = 0.36
# The brightness that shows as full color is set by this percentile of the picture, times
# GAIN: high enough that the LEDs are solid, low enough that the reflections have shape.
PERCENTILE = 93
GAIN = 1.7
SAMPLES = 300


# --------------------------------------------------------------------------
# Scene
# --------------------------------------------------------------------------

def reset():
	bpy.ops.wm.read_factory_settings( use_empty = True )
	scene = bpy.context.scene
	scene.render.engine = "CYCLES"
	preferences = bpy.context.preferences.addons["cycles"].preferences
	for kind in ( "OPTIX", "CUDA", "HIP", "METAL", "ONEAPI" ):
		try:
			preferences.compute_device_type = kind
		except TypeError:
			continue
		preferences.get_devices()
		if any( d.type == kind for d in preferences.devices ):
			for d in preferences.devices:
				d.use = d.type == kind
			scene.cycles.device = "GPU"
			break
	cycles = scene.cycles
	cycles.samples, cycles.use_denoising = SAMPLES, True
	cycles.caustics_reflective = cycles.caustics_refractive = True
	cycles.sample_clamp_indirect, cycles.blur_glossy = 0, 0.2
	cycles.max_bounces, cycles.glossy_bounces = 16, 12
	cycles.transmission_bounces = cycles.transparent_max_bounces = 16
	scene.view_settings.view_transform = "Raw"
	scene.world = bpy.data.worlds.new( "dark" )
	scene.world.color = ( 0, 0, 0 )
	return scene


def material( kind, value, roughness = 0.0 ):
	"""kind: mirror, matte ( value: how much they reflect ), glass ( refraction ) or light."""
	m = bpy.data.materials.new( kind )
	m.use_nodes = True
	nodes = m.node_tree.nodes
	nodes.clear()
	shader = nodes.new( { "mirror": "ShaderNodeBsdfGlossy", "matte": "ShaderNodeBsdfDiffuse", "glass": "ShaderNodeBsdfGlass", "light": "ShaderNodeEmission" }[kind] )
	if kind == "light":
		shader.inputs["Strength"].default_value = value
	elif kind == "glass":
		shader.inputs["IOR"].default_value = value
		shader.inputs["Roughness"].default_value = roughness
	else:
		shader.inputs["Color"].default_value = ( value, value, value, 1 )
		if kind == "mirror":
			shader.inputs["Roughness"].default_value = roughness
	m.node_tree.links.new( shader.outputs[0], nodes.new( "ShaderNodeOutputMaterial" ).inputs[0] )
	return m


def add( vertices, faces, of, normals = None, smooth = False ):
	mesh = bpy.data.meshes.new( "part" )
	mesh.from_pydata( [ tuple( map( float, v ) ) for v in vertices ], [], faces )
	mesh.materials.append( of )
	mesh.update()
	if normals is not None:
		mesh.normals_split_custom_set( normals )
	elif smooth:
		mesh.shade_smooth()
	bpy.context.scene.collection.objects.link( bpy.data.objects.new( "part", mesh ) )


def surface( frame, index, of ):
	"""Triangles of the model. Source winds them the other way round from Blender."""
	add( frame.position[index][:, [ 0, 2, 1 ]].reshape( -1, 3 ), [ ( 3 * i, 3 * i + 1, 3 * i + 2 ) for i in range( len( index ) ) ], of,
		frame.normal[index][:, [ 0, 2, 1 ]].reshape( -1, 3 ).tolist() )


def emitter( center, facing, size, strength = 12.0, round = False ):
	"""An LED: a flat square, or a disc, size across."""
	facing, center = Vector( facing ), Vector( center )
	u = Vector( ( 0, 1, 0 ) )
	v = facing.cross( u )
	if round:
		points = [ center + ( u * math.cos( t ) + v * math.sin( t ) ) * size / 2 for t in np.linspace( 0, 2 * math.pi, 33 )[:-1] ]
	else:
		points = [ center + ( u * a + v * b ) * size / 2 for a, b in ( ( -1, -1 ), ( 1, -1 ), ( 1, 1 ), ( -1, 1 ) ) ]
	add( points, [ tuple( range( len( points ) ) ) ], material( "light", strength ) )


def wall( x, brightness ):
	add( [ ( x, -9, -9 ), ( x, 9, -9 ), ( x, 9, 9 ), ( x, -9, 9 ) ], [ ( 0, 1, 2, 3 ) ], material( "matte", brightness ) )


def cup( y, depth, radius, back, of ):
	"""A parabolic cup with its mouth at back + depth, around an LED near its focus."""
	focus = radius * radius / ( 4 * depth )
	profile = [ ( back + r * r / ( 4 * focus ), r ) for r in np.linspace( 0.07, radius, 24 ) ]
	turns = np.linspace( 0, 2 * math.pi, 65 )[:-1]
	points = [ ( x, y + r * math.cos( t ), r * math.sin( t ) ) for x, r in profile for t in turns ]
	n = len( turns )
	faces = [ ( i * n + j, i * n + ( j + 1 ) % n, ( i + 1 ) * n + ( j + 1 ) % n, ( i + 1 ) * n + j ) for i in range( len( profile ) - 1 ) for j in range( n ) ]
	add( points, faces, of, smooth = True )
	emitter( ( back + focus * 0.9, y, 0 ), ( 1, 0, 0 ), 0.18, round = True )


def ribs( back, front, width, height, pitch, depth, of ):
	"""A clear cover with upright ribs on its front."""
	ys = np.arange( -width, width + 1e-6, pitch / 12 )
	xs = [ front + depth * ( math.cos( 2 * math.pi * y / pitch ) + 1 ) / 2 for y in ys ]
	n = len( ys )
	points = [ ( x, y, z ) for z in ( -height, height ) for x, y in zip( xs, ys ) ] + [ ( back, y, z ) for z in ( -height, height ) for y in ys ]
	faces = [ ( i, i + 1, n + i + 1, n + i ) for i in range( n - 1 ) ] + [ ( 2 * n + i, 3 * n + i, 3 * n + i + 1, 2 * n + i + 1 ) for i in range( n - 1 ) ]
	add( points, faces, of, smooth = True )


def shoot( scene, name, columns ):
	"""The scene from straight ahead over the texture's window, as linear brightness."""
	width, height = optics.WINDOWS[name]
	camera = bpy.data.objects.new( "camera", bpy.data.cameras.new( "camera" ) )
	scene.collection.objects.link( camera )
	scene.camera = camera
	camera.data.type = "ORTHO"
	camera.data.ortho_scale = 2 * max( width, height )
	camera.matrix_world = Matrix( ( ( 0, 0, 1, 40 ), ( 1, 0, 0, 0 ), ( 0, 1, 0, 0 ), ( 0, 0, 0, 1 ) ) )
	render = scene.render
	render.resolution_x, render.resolution_y, render.resolution_percentage = columns, round( columns * height / width ), 100
	render.image_settings.file_format = "OPEN_EXR"
	render.image_settings.color_depth = "32"
	render.filepath = os.path.join( bpy.app.tempdir, name + ".exr" )
	bpy.ops.render.render( write_still = True )
	return read( render.filepath )


# --------------------------------------------------------------------------
# Pictures
# --------------------------------------------------------------------------

def read( path ):
	"""An image's brightness as stored, its top row first."""
	image = bpy.data.images.load( path )
	image.colorspace_settings.name = "Non-Color"
	pixels = np.empty( image.size[0] * image.size[1] * 4, np.float32 )
	image.pixels.foreach_get( pixels )
	return pixels.reshape( image.size[1], image.size[0], 4 )[::-1, :, 0].copy()


def write( name, picture ):
	"""picture: from 0 (the floor) to 1 (full color)."""
	picture = FLOOR + ( 1 - FLOOR ) * np.clip( picture, 0, 1 )
	rows, columns = picture.shape
	image = bpy.data.images.new( name, columns, rows )
	image.colorspace_settings.name = "Non-Color"
	pixels = np.ones( ( rows, columns, 4 ), np.float32 )
	pixels[..., :3] = picture[::-1, :, None]
	image.pixels.foreach_set( pixels.ravel() )
	settings = bpy.context.scene.render.image_settings
	settings.file_format, settings.color_mode, settings.color_depth = "PNG", "RGB", "8"
	bpy.context.scene.view_settings.view_transform = "Raw"
	path = os.path.join( LIGHTS, name + ".png" )
	image.filepath_raw, image.file_format = path, "PNG"
	image.save()
	print( "wrote %s.png, %d x %d, mean %.2f" % ( name, columns, rows, picture.mean() ) )


def expose( light, percentile = PERCENTILE ):
	return 1 - np.exp( -light * GAIN / max( np.percentile( light, percentile ), 1e-6 ) )


def blur( picture, pixels ):
	"""A soft glow of a picture, pixels wide."""
	rows, columns = picture.shape
	fy, fx = np.fft.fftfreq( rows )[:, None], np.fft.rfftfreq( columns )[None]
	return np.fft.irfft2( np.fft.rfft2( picture ) * np.exp( -2 * ( math.pi * pixels ) ** 2 * ( fx * fx + fy * fy ) ), picture.shape )


def sample( picture, column, row ):
	"""A picture's brightness at places given in its pixels, 0 outside it."""
	rows, columns = picture.shape
	c0, r0 = np.floor( column - 0.5 ).astype( int ), np.floor( row - 0.5 ).astype( int )
	fc, fr = column - 0.5 - c0, row - 0.5 - r0
	out = 0
	for dr, wr in ( ( 0, 1 - fr ), ( 1, fr ) ):
		for dc, wc in ( ( 0, 1 - fc ), ( 1, fc ) ):
			c, r = c0 + dc, r0 + dr
			inside = ( c >= 0 ) & ( c < columns ) & ( r >= 0 ) & ( r < rows )
			out = out + wr * wc * np.where( inside, picture[np.clip( r, 0, rows - 1 ), np.clip( c, 0, columns - 1 )], 0 )
	return out


def grid( name, columns ):
	"""Where each pixel of a texture is, as ( y, z )."""
	width, height = optics.WINDOWS[name]
	rows = round( columns * height / width )
	y = ( ( np.arange( columns ) + 0.5 ) / columns * 2 - 1 ) * width
	z = ( 1 - ( np.arange( rows ) + 0.5 ) / rows * 2 ) * height
	return np.meshgrid( y, z )


# --------------------------------------------------------------------------
# Textures
# --------------------------------------------------------------------------

def head( name ):
	"""A head's model in the frame its mesh is made in, with its anchor."""
	h = optics.HEADS[name]
	frame = source.Model( h.model, h.bone ).frame( h.position, h.angles )
	index, middle = h.find( frame )
	return source.Frame( frame.model, frame.outward( middle ), frame.axes ), index


def code3_xt_mesh( name ):
	scene = reset()
	frame, index = head( "code3_xt3" )
	surface( frame, optics.facing_out( frame, index ), material( "mirror", 0.9, 0.3 ) )
	emitter( ( -0.416, 0, 0 ), ( 1, 0, 0 ), 0.14, round = True )
	write( name, expose( shoot( scene, name, 256 ) ) )


def code3_torus_mesh( name ):
	scene = reset()
	frame = source.Model( "schmal/code3_rx2700_58" ).frame( ( 6.05, 6.16, -1.36 ), ( 0, 0, 0 ) )
	index, middle = optics.find_anchor( frame, optics.TORUS, {} )
	frame = source.Frame( frame.model, frame.outward( middle ), frame.axes )
	surface( frame, frame.select( "modules", 3.4, 1, -3, 1 ), material( "mirror", 0.9, 0.45 ) )
	for y in np.linspace( -2.3, 2.3, 12 ):
		emitter( ( -0.88, y, 0 ), ( 1, 0, 0 ), 0.21 )
	ribs( -0.73, -0.60, 2.62, 0.27, 0.0958, 0.03, material( "glass", 1.49, 0.12 ) )
	write( name, expose( shoot( scene, name, 1024 ) ) )


def fs_impaxx_mesh( name ):
	scene = reset()
	frame, index = head( "fedsig_impaxx" )
	surface( frame, frame.select( "impaxx_chrome", 2.8, 0.8, -2, 1, optics.shown_with( frame, index ) ), material( "mirror", 0.9, 0.38 ) )
	for y in np.linspace( -2.23, 2.23, 6 ):
		emitter( ( -0.36, y, 0.406 ), ( 0, 0, -1 ), 0.24 )
	write( name, expose( shoot( scene, name, 1024 ), 78 ) )


def cups( name, columns, count, width, height, radius ):
	"""A row of cups behind a ribbed cover."""
	scene = reset()
	pitch, mirror = 2 * width / count, material( "mirror", 0.9, 0.1 )
	for i in range( count ):
		cup( ( i - ( count - 1 ) / 2 ) * pitch * 0.985, 0.55, radius, -0.70, mirror )
	wall( -0.85, 0.3 )
	ribs( -0.08, -0.02, width, height, pitch / 8, 0.02, material( "glass", 1.49, 0.16 ) )
	write( name, expose( shoot( scene, name, columns ) ) )


def whe_ion_mesh( name ):
	cups( name, 1024, 6, 2.9, 0.51, 0.47 )


def whe_dominator_mesh( name ):
	cups( name, 512, 3, 1.575, 0.58, 0.5 )


def whe_inneredge_mesh( name ):
	scene = reset()
	frame, index = head( "whelen_inneredge" )
	surface( frame, frame.select( "chrome", 1.6, 0.7, -1.5, 0.5 ), material( "mirror", 0.9, 0.1 ) )
	surface( frame, frame.select( "chrome_dull", 1.6, 0.7, -1.5, 0.5 ), material( "mirror", 0.9, 0.25 ) )
	for column in range( 6 ):
		emitter( ( -0.587, ( column - 2.5 ) * optics.INNEREDGE_PITCH, 0 ), ( 1, 0, 0 ), 0.13 )
	write( name, expose( shoot( scene, name, 1024 ) ) )


def sos_ford96t_mesh( name ):
	scene = reset()
	frame, index = head( "sos_ford96t" )
	surface( frame, index, material( "matte", 0.7 ) )
	for piece in source.connected( frame.position[index] ):
		low, high = frame.bounds( index[piece] )
		emitter( ( -0.10, ( low[1] + high[1] ) / 2, ( low[2] + high[2] ) / 2 ), ( 1, 0, 0 ), 0.16 )
	write( name, expose( shoot( scene, name, 512 ) ) )


def sos_undercover_mesh( name ):
	scene = reset()
	wall( 0, 0.75 )
	for angle in range( 0, 360, 60 ):
		emitter( ( 0.12, 0.946 * math.cos( math.radians( angle ) ), 0.946 * math.sin( math.radians( angle ) ) ), ( 1, 0, 0 ), 0.34, round = True )
		emitter( ( 0.119, 0.946 * math.cos( math.radians( angle ) ), 0.946 * math.sin( math.radians( angle ) ) ), ( -1, 0, 0 ), 0.34, round = True )
	write( name, expose( shoot( scene, name, 512 ) ) )


def code3_board_mesh( name ):
	"""One LED of the RX2700's boards: a square package around a round emitter."""
	y, z = grid( name, 128 )
	r = np.hypot( y, z )
	emitting = np.clip( ( 0.165 - r ) / 0.012, 0, 1 )
	write( name, np.maximum( emitting, 0.75 * np.exp( -np.maximum( r - 0.165, 0 ) / 0.05 ) ) )


def fs_opticom_mesh( name ):
	"""The LEDs of the 2D light's picture, which is mirrored, at the size and height that put
	them over the panel's own."""
	drawn = read( os.path.join( LIGHTS, "opticom_detail.png" ) )
	y, z = grid( name, 1024 )
	leds = sample( drawn, ( 0.5 - y / 46.3 ) * drawn.shape[1], ( 0.5 - ( z - 0.37 ) / 12.65 ) * drawn.shape[0] )
	write( name, np.maximum( leds * 0.98, 1.1 * blur( leds, 9 ) ) )


def whe_par46_mesh( name ):
	drawn = read( os.path.join( LIGHTS, "sgm_par46_dots.png" ) )
	y, z = grid( name, 512 )
	leds = sample( drawn, ( 0.5 + y / 7.6 ) * drawn.shape[1], ( 0.5 - ( z - 0.028 ) / 7.6 ) * drawn.shape[0] )
	write( name, np.maximum( leds, 0.9 * blur( leds, 22 ) ) )


def sos_mpower_mesh( name ):
	"""One optic from each picture the mPower's maker traced of a module: all its LEDs lit, the
	first color's, the second color's and the middle one."""
	width, height = optics.CELL_WINDOW
	per_unit = 1024 / 7.4
	size = ( 256, 128 )
	out = np.zeros( ( 2 * size[1], 2 * size[0] ), np.float32 )
	y = ( ( np.arange( size[0] ) + 0.5 ) / size[0] * 2 - 1 ) * width * per_unit
	z = ( ( np.arange( size[1] ) + 0.5 ) / size[1] * 2 - 1 ) * height * per_unit
	y, z = np.meshgrid( y, z )
	for cell, traced in ( ( "all", "sos_mpower_6_all" ), ( "first", "sos_mpower_6_1" ), ( "second", "sos_mpower_6_2" ), ( "center", "sos_mpower_6_c" ) ):
		picture = read( os.path.join( LIGHTS, traced + ".png" ) )[:, :160]
		column, row = optics.CELLS[cell]
		out[row * size[1]:( row + 1 ) * size[1], column * size[0]:( column + 1 ) * size[0]] = sample( picture, 72 + y, 64 + z )
	write( name, out )


if __name__ == "__main__":
	wanted = sys.argv[sys.argv.index( "--" ) + 1:] if "--" in sys.argv else []
	for name in wanted or [ n for n in dir() if n.endswith( "_mesh" ) ]:
		globals()[name]( name )
