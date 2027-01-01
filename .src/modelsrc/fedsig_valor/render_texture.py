"""
Makes materials/photon/lights/fs_valor_mesh.png, the texture the Federal Signal Valor
and Integrity light meshes are drawn with when lit. Run with Blender (4.x):

	blender --background --python render_texture.py
	blender --background --python render_texture.py -- --views <folder>

The texture is rendered rather than drawn. A module of the real bars is a row of LEDs
on the ceiling of a chrome box, shining down onto a reflector that curves from the top
of the box's back to the front of its floor and throws their light out of the front.
The reflector is a parabola in profile with the LEDs at its focus, cut into a flute per
LED, with ribs across the lower part of each flute. From in front, each LED shows in its
flute as a tall streak, broken up by the ribs towards the bottom.

So this builds that module (MODULE's box, from module.py, with a reflector of that
shape in it and six lit LEDs), renders it with Cycles, and lays the renders out as
module.py maps the light mesh: the reflector as seen from in front, and the ceiling,
the floor and a side wall each as seen from a direction they are usually seen from
(a little below, a little above and 45 degrees to the side). A mirror only looks right from where it was
rendered, but each of those parts only shows from around its direction.

The light mesh is drawn in the light's color times this texture, so the texture is
gray: white is the light's full color. FILL is added everywhere, as the box of a lit
module is filled with its color.

--views saves each render, and the mesh's layout over the texture, into a folder.
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix

HERE = os.path.dirname( os.path.abspath( __file__ ) )
sys.dont_write_bytecode = True
sys.path.insert( 0, HERE )

import module

OUTPUT = os.path.normpath( os.path.join( HERE, "..", "..", "..", "materials", "photon", "lights", "fs_valor_mesh.png" ) )

MODULE = module.CANONICAL

# The reflector: a parabola in profile whose deepest point is at the top of the
# module's own reflector, and that passes through its bottom. Its focus is on the
# ceiling, where the LEDs are.
LEDS = 6
PARABOLA = 3.16      # 4 x focal length
FLUTE_DEPTH = 0.05   # how much each flute curves across its width (0 flat; 1 / PARABOLA a true paraboloid)
RIBS_BELOW = 1.15    # the height the ribs reach up to
RIB_PITCH = 0.11     # their spacing
RIB_DEPTH = 0.004    # their depth
REFLECTOR_ROUGHNESS = 0.1
WALL_ROUGHNESS = 0.3

# An LED: a white package on the ceiling with a lit rectangle in it, LED_WIDTH across
# the module and LED_SIZE from back to front. The width sets how wide the streak in each
# flute is. A real LED is square; the streaks are wider than that gives, because wider
# ones carry better at the size the lights are drawn in game.
LED_SIZE = 0.13
LED_WIDTH = 0.245
LED_PACKAGE = 0.24
LED_STRENGTH = 12.0

# Each part's render: the direction it is seen from as yaw and pitch in degrees (yaw to
# the viewer's right of straight in front, pitch above level), and how much its light is
# multiplied by. The walls only catch the light the reflector spills, so they are
# brought up to read as lit beside it.
VIEWS = {
	"reflector": ( 0, 0, 1 ),
	"ceiling": ( 0, -14, 4 ),
	"floor": ( 0, 8, 4 ),
	"wall": ( 45, 0, 1.4 ),
}

# Rendered values are multiplied by EXPOSURE, rolled off towards white, and laid over FILL.
EXPOSURE = 1.0
FILL = 0.38

SAMPLES = 256
# Render pixels per texture pixel.
SUPERSAMPLE = 3


# --------------------------------------------------------------------------
# The module
# --------------------------------------------------------------------------

def box():
	corners, floor, ceiling = MODULE["corners"], MODULE["floor"], MODULE["ceiling"]
	left, right = corners[0][0], corners[1][0]
	back, front = corners[0][1], corners[2][1]
	return left, right, back, front, floor, ceiling


def reflector_depth( x, z ):
	"""How far out of the box the reflector is at ( x, z )."""
	left, right, _, _, _, _ = box()
	top = MODULE["left"][-1]
	y = top[1] + ( top[2] - z ) ** 2 / PARABOLA
	width = ( right - left ) / LEDS
	across = ( ( x - left ) % width ) - width / 2
	y = y + FLUTE_DEPTH * across ** 2
	# Ribs: scallops with a crease between each, fading in below RIBS_BELOW
	fade = np.clip( ( RIBS_BELOW - z ) / 0.1, 0, 1 )
	return y + fade * RIB_DEPTH * np.abs( np.sin( math.pi * z / RIB_PITCH ) )


def led_positions():
	left, right, _, _, _, ceiling = box()
	top = MODULE["left"][-1]
	width = ( right - left ) / LEDS
	return [ ( left + width * ( i + 0.5 ), top[1] + PARABOLA / 4, ceiling ) for i in range( LEDS ) ]


def add_mesh( name, vertices, faces, material, smooth = False ):
	mesh = bpy.data.meshes.new( name )
	mesh.from_pydata( [ tuple( v ) for v in vertices ], [], faces )
	mesh.update()
	if smooth:
		mesh.polygons.foreach_set( "use_smooth", [ True ] * len( mesh.polygons ) )
	mesh.materials.append( material )
	obj = bpy.data.objects.new( name, mesh )
	bpy.context.scene.collection.objects.link( obj )
	return obj


def metal( name, roughness, color = 0.9 ):
	material = bpy.data.materials.new( name )
	material.use_nodes = True
	bsdf = material.node_tree.nodes["Principled BSDF"]
	bsdf.inputs["Base Color"].default_value = ( color, color, color, 1 )
	bsdf.inputs["Metallic"].default_value = 1.0
	bsdf.inputs["Roughness"].default_value = roughness
	return material


def matte( name, color ):
	material = bpy.data.materials.new( name )
	material.use_nodes = True
	bsdf = material.node_tree.nodes["Principled BSDF"]
	bsdf.inputs["Base Color"].default_value = ( color, color, color, 1 )
	bsdf.inputs["Roughness"].default_value = 0.5
	return material


def emitter( name, strength ):
	material = bpy.data.materials.new( name )
	material.use_nodes = True
	nodes = material.node_tree.nodes
	nodes.clear()
	emission = nodes.new( "ShaderNodeEmission" )
	emission.inputs["Strength"].default_value = strength
	output = nodes.new( "ShaderNodeOutputMaterial" )
	material.node_tree.links.new( emission.outputs["Emission"], output.inputs["Surface"] )
	return material


def build_module():
	left, right, back, front, floor, ceiling = box()

	# The box, open at the front. Its walls run on past the reflector, which hides them.
	vertices = [
		( left, back, floor ), ( right, back, floor ), ( right, front, floor ), ( left, front, floor ),
		( left, back, ceiling ), ( right, back, ceiling ), ( right, front, ceiling ), ( left, front, ceiling ),
	]
	faces = [ ( 0, 1, 2, 3 ), ( 4, 7, 6, 5 ), ( 0, 3, 7, 4 ), ( 1, 5, 6, 2 ), ( 0, 4, 5, 1 ) ]
	add_mesh( "box", vertices, faces, metal( "chrome", WALL_ROUGHNESS ) )

	# The reflector
	columns, rows = LEDS * 48, 400
	xs = np.linspace( left, right, columns + 1 )
	zs = np.linspace( floor, ceiling, rows + 1 )
	grid_x, grid_z = np.meshgrid( xs, zs )
	grid_y = reflector_depth( grid_x, grid_z )
	vertices = np.stack( [ grid_x, grid_y, grid_z ], axis = -1 ).reshape( -1, 3 )
	faces = []
	for r in range( rows ):
		for c in range( columns ):
			a = r * ( columns + 1 ) + c
			faces.append( ( a, a + 1, a + columns + 2, a + columns + 1 ) )
	add_mesh( "reflector", vertices, faces, metal( "reflector", REFLECTOR_ROUGHNESS ), smooth = True )

	# The LEDs
	white, lit = matte( "package", 0.8 ), emitter( "led", LED_STRENGTH )
	for i, ( x, y, z ) in enumerate( led_positions() ):
		for name, size, drop, material in ( ( "package", LED_PACKAGE, 0.03, white ), ( "led", LED_SIZE, 0.035, lit ) ):
			h = size / 2
			w = h + ( LED_WIDTH - LED_SIZE ) / 2
			vertices = [ ( x - w, y - h, z - drop ), ( x + w, y - h, z - drop ), ( x + w, y + h, z - drop ), ( x - w, y + h, z - drop ),
				( x - w, y - h, z ), ( x + w, y - h, z ), ( x + w, y + h, z ), ( x - w, y + h, z ) ]
			faces = [ ( 0, 3, 2, 1 ), ( 0, 1, 5, 4 ), ( 1, 2, 6, 5 ), ( 2, 3, 7, 6 ), ( 3, 0, 4, 7 ) ]
			add_mesh( "%s_%d" % ( name, i ), vertices, faces, material )


# --------------------------------------------------------------------------
# Rendering
# --------------------------------------------------------------------------

def setup_render():
	scene = bpy.context.scene
	scene.render.engine = "CYCLES"
	scene.cycles.samples = SAMPLES
	scene.cycles.use_denoising = True
	scene.cycles.max_bounces = 12
	scene.cycles.glossy_bounces = 12
	scene.cycles.diffuse_bounces = 4
	scene.cycles.caustics_reflective = True
	scene.cycles.sample_clamp_indirect = 0
	scene.render.image_settings.file_format = "OPEN_EXR"
	scene.render.image_settings.color_depth = "32"
	scene.render.image_settings.color_mode = "RGB"
	scene.render.film_transparent = False
	world = bpy.data.worlds.new( "world" )
	world.use_nodes = True
	world.node_tree.nodes["Background"].inputs["Color"].default_value = ( 0, 0, 0, 1 )
	scene.world = world

	# A GPU if Cycles can use one
	try:
		preferences = bpy.context.preferences.addons["cycles"].preferences
		for kind in ( "OPTIX", "CUDA", "HIP", "ONEAPI" ):
			try:
				preferences.compute_device_type = kind
			except TypeError:
				continue
			preferences.get_devices()
			devices = [ d for d in preferences.devices if d.type == kind ]
			if devices:
				for d in preferences.devices:
					d.use = d.type == kind
				scene.cycles.device = "GPU"
				print( "Rendering on %s" % ", ".join( d.name for d in devices ) )
				break
	except Exception as error:
		print( "Rendering on the CPU (%s)" % error )


def view_axes( yaw, pitch ):
	"""A view's right, up and the direction it looks from, in module space."""
	yaw, pitch = math.radians( yaw ), math.radians( pitch )
	toward = np.array( [ math.sin( yaw ) * math.cos( pitch ), math.cos( yaw ) * math.cos( pitch ), math.sin( pitch ) ] )
	right = np.cross( [ 0.0, 0.0, 1.0 ], toward )
	right /= np.linalg.norm( right )
	return right, np.cross( toward, right ), toward


def render_view( name, yaw, pitch, folder ):
	"""Renders the module from a direction, as an orthographic view of all of its box.
	Returns the image (rows from the bottom) and a function from points in module space
	to image coordinates."""
	scene = bpy.context.scene
	left, right_side, back, front, floor, ceiling = box()
	right, up, toward = view_axes( yaw, pitch )
	corners = np.array( [ ( x, y, z ) for x in ( left, right_side ) for y in ( back, front ) for z in ( floor, ceiling ) ] )
	h, v = corners @ right, corners @ up
	center = right * ( h.min() + h.max() ) / 2 + up * ( v.min() + v.max() ) / 2 + toward * ( ( corners @ toward ).max() + 10 )
	width, height = np.ptp( h ) * 1.04, np.ptp( v ) * 1.04

	scale = SUPERSAMPLE * ( module.ATLAS["reflector"][2] - module.ATLAS["reflector"][0] ) / ( right_side - left )
	scene.render.resolution_x = int( math.ceil( width * scale ) )
	scene.render.resolution_y = int( math.ceil( height * scale ) )
	scene.render.resolution_percentage = 100
	width, height = scene.render.resolution_x / scale, scene.render.resolution_y / scale

	camera = scene.camera
	if camera is None:
		camera = bpy.data.objects.new( "camera", bpy.data.cameras.new( "camera" ) )
		scene.collection.objects.link( camera )
		scene.camera = camera
	camera.data.type = "ORTHO"
	camera.data.ortho_scale = max( width, height )
	camera.data.clip_start, camera.data.clip_end = 0.1, 100
	matrix = np.eye( 4 )
	matrix[:3, 0], matrix[:3, 1], matrix[:3, 2], matrix[:3, 3] = right, up, toward, center
	camera.matrix_world = Matrix( matrix.tolist() )

	path = os.path.join( folder, "view_%s.exr" % name )
	scene.render.filepath = path
	bpy.ops.render.render( write_still = True )
	image = bpy.data.images.load( path )
	w, h = image.size
	pixels = np.empty( w * h * 4, dtype = np.float32 )
	image.pixels.foreach_get( pixels )
	bpy.data.images.remove( image )
	values = pixels.reshape( h, w, 4 )[:, :, :3].mean( axis = 2 )

	def project( points ):
		offset = points - center
		return ( offset @ right / width + 0.5 ) * w - 0.5, ( offset @ up / height + 0.5 ) * h - 0.5

	return values, project


def sample( image, col, row ):
	"""Bilinear samples of an image at ( col, row ) arrays, clamped to its edges."""
	h, w = image.shape
	col, row = np.clip( col, 0, w - 1 ), np.clip( row, 0, h - 1 )
	c0, r0 = np.floor( col ).astype( int ), np.floor( row ).astype( int )
	c1, r1 = np.minimum( c0 + 1, w - 1 ), np.minimum( r0 + 1, h - 1 )
	fc, fr = col - c0, row - r0
	return ( image[r0, c0] * ( 1 - fc ) + image[r0, c1] * fc ) * ( 1 - fr ) + ( image[r1, c0] * ( 1 - fc ) + image[r1, c1] * fc ) * fr


# --------------------------------------------------------------------------
# The texture
# --------------------------------------------------------------------------

def layout():
	"""The module's light mesh laid over the texture: for each part, a mask of the
	texture's pixels it covers and the point in module space under each."""
	width, height = module.ATLAS_SIZE
	rows, cols = np.mgrid[0:height, 0:width]
	px, py = cols + 0.5, rows + 0.5
	parts = {}
	for part, corners in module.liner( **MODULE ):
		if part == "wall" and corners[0][1][0] < 0:
			continue  # the right wall shares the left wall's area
		mask, points = parts.setdefault( part, ( np.zeros( ( height, width ), bool ), np.zeros( ( height, width, 3 ) ) ) )
		uv = [ module.atlas_uv( part, *st ) for _, _, st in corners ]
		a, b, c = [ np.array( [ u * width, ( 1 - v ) * height ] ) for u, v in uv ]
		area = ( b[0] - a[0] ) * ( c[1] - a[1] ) - ( b[1] - a[1] ) * ( c[0] - a[0] )
		if abs( area ) < 1e-9:
			continue
		w0 = ( ( b[0] - px ) * ( c[1] - py ) - ( b[1] - py ) * ( c[0] - px ) ) / area
		w1 = ( ( c[0] - px ) * ( a[1] - py ) - ( c[1] - py ) * ( a[0] - px ) ) / area
		w2 = 1 - w0 - w1
		inside = ( w0 >= -1e-6 ) & ( w1 >= -1e-6 ) & ( w2 >= -1e-6 )
		for k in range( 3 ):
			points[:, :, k][inside] = ( w0 * corners[0][0][k] + w1 * corners[1][0][k] + w2 * corners[2][0][k] )[inside]
		mask |= inside
	return parts


def spread( texture, known, steps ):
	"""Carries the texture's known pixels out into the unknown ones around them, so a
	mip level does not pull black in over a part's edges."""
	texture, known = texture.copy(), known.copy()
	for _ in range( steps ):
		total = np.zeros_like( texture )
		count = np.zeros_like( texture )
		for dr, dc in ( ( 1, 0 ), ( -1, 0 ), ( 0, 1 ), ( 0, -1 ) ):
			total += np.roll( texture * known, ( dr, dc ), ( 0, 1 ) )
			count += np.roll( known.astype( float ), ( dr, dc ), ( 0, 1 ) )
		grow = ( ~known ) & ( count > 0 )
		texture[grow] = total[grow] / count[grow]
		known = known | grow
	return texture


def save_png( path, values ):
	"""Saves a gray image (rows from the top, 0 to 1) as an 8-bit RGB PNG."""
	h, w = values.shape
	image = bpy.data.images.new( "out", w, h, alpha = False )
	image.colorspace_settings.name = "Non-Color"
	rgba = np.ones( ( h, w, 4 ), dtype = np.float32 )
	rgba[:, :, :3] = np.clip( values[::-1, :, None], 0, 1 )
	image.pixels.foreach_set( rgba.ravel() )
	image.filepath_raw = path
	image.file_format = "PNG"
	image.save()
	bpy.data.images.remove( image )


def tone( values ):
	"""Rendered light to texture values: rolled off towards white, over the fill."""
	return FILL + ( 1 - FILL ) * ( 1 - np.exp( -values * EXPOSURE ) )


def main():
	arguments = sys.argv[sys.argv.index( "--" ) + 1:] if "--" in sys.argv else []
	views = arguments[arguments.index( "--views" ) + 1] if "--views" in arguments else None
	folder = views or bpy.app.tempdir
	os.makedirs( folder, exist_ok = True )

	bpy.ops.wm.read_factory_settings( use_empty = True )
	setup_render()
	build_module()

	width, height = module.ATLAS_SIZE
	texture = np.zeros( ( height, width ) )
	known = np.zeros( ( height, width ), bool )
	for part, ( mask, points ) in layout().items():
		yaw, pitch, gain = VIEWS[part]
		image, project = render_view( part, yaw, pitch, folder )
		image *= gain
		col, row = project( points[mask] )
		texture[mask] = tone( sample( image, col, row ) )
		known |= mask
		if views:
			save_png( os.path.join( views, "view_%s.png" % part ), tone( image[::-1] ) )
	if views:
		save_png( os.path.join( views, "layout.png" ), known.astype( float ) )

	texture = spread( texture, known, 8 )
	save_png( OUTPUT, texture )
	print( "wrote %s" % OUTPUT )


if __name__ == "__main__":
	main()
