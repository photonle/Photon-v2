"""
Compiles model sources in .src/modelsrc/<model>/<model>.qc with Garry's Mod's
own studiomdl (bin/win64/studiomdl.exe in the GMod install) and installs the
result into models/ at the repo root.

	python build_models.py                 build every .src/modelsrc/*/*.qc
	python build_models.py whelen_liberty_48 [...]
	python build_models.py --no-install ... compile and compare only

Before installing, the new model is compared with the one already in models/
(see compare_mdl.py) and the differences are printed, so an unintended change
to existing bodygroups is visible before it ships.

studiomdl needs a game folder; build/game/ (git-ignored) is generated with a
gameinfo.txt that searches this addon and garrysmod/ for materials. Set
GMOD_STUDIOMDL to use a studiomdl.exe elsewhere.
"""

import os
import re
import shutil
import subprocess
import sys

sys.dont_write_bytecode = True  # keep __pycache__ out of the source tree

HERE = os.path.dirname( os.path.abspath( __file__ ) )
REPO = os.path.normpath( os.path.join( HERE, "..", ".." ) )
GMOD = os.path.normpath( os.path.join( REPO, "..", "..", ".." ) )
BUILD_GAME = os.path.join( HERE, "build", "game" )
OUTPUT_EXTENSIONS = ( ".mdl", ".vvd", ".dx90.vtx", ".dx80.vtx", ".phy" )

GAMEINFO = """"GameInfo"
{
	game	"Photon 2 model build"
	type	multiplayer_only

	FileSystem
	{
		SteamAppId	4000
		ToolsAppId	211

		SearchPaths
		{
			mod+mod_write+default_write_path	|gameinfo_path|.
			game	"%s"
			game	"%s"
		}
	}
}
"""


def find_studiomdl():
	path = os.environ.get( "GMOD_STUDIOMDL" ) or os.path.join( GMOD, "bin", "win64", "studiomdl.exe" )
	if not os.path.isfile( path ):
		sys.exit( "studiomdl.exe not found at %s (set GMOD_STUDIOMDL)" % path )
	return path


def model_name( qc ):
	for line in open( qc, encoding = "latin1" ):
		m = re.match( r'\s*\$modelname\s+"?([^"\s]+)', line )
		if m:
			name = m.group( 1 ).replace( "\\", "/" )
			return name if name.endswith( ".mdl" ) else name + ".mdl"
	sys.exit( "%s has no $modelname" % qc )


def compile_qc( studiomdl, qc ):
	os.makedirs( BUILD_GAME, exist_ok = True )
	with open( os.path.join( BUILD_GAME, "gameinfo.txt" ), "w" ) as f:
		f.write( GAMEINFO % ( REPO, os.path.join( GMOD, "garrysmod" ) ) )
	name = model_name( qc )
	stem = os.path.join( BUILD_GAME, "models", os.path.splitext( name )[0] )
	for ext in OUTPUT_EXTENSIONS:
		if os.path.exists( stem + ext ):
			os.remove( stem + ext )
	result = subprocess.run( [ studiomdl, "-game", BUILD_GAME, "-nop4", "-verbose", qc ], capture_output = True, text = True, errors = "replace" )
	log = result.stdout + result.stderr
	log_path = os.path.join( HERE, "build", os.path.splitext( os.path.basename( qc ) )[0] + ".log" )
	with open( log_path, "w" ) as f:
		f.write( log )
	problems = [ l for l in log.splitlines() if re.search( r"\b(ERROR|WARNING)\b", l ) and "mount.cfg" not in l ]
	for line in problems:
		print( "  " + line.strip() )
	if result.returncode != 0 or "Completed" not in log or not os.path.exists( stem + ".mdl" ):
		sys.exit( "  studiomdl failed on %s; see %s" % ( qc, log_path ) )
	return name, stem


def install( name, stem ):
	dest = os.path.join( REPO, "models", os.path.splitext( name )[0] )
	os.makedirs( os.path.dirname( dest ), exist_ok = True )
	for ext in OUTPUT_EXTENSIONS:
		if os.path.exists( stem + ext ):
			shutil.copyfile( stem + ext, dest + ext )
		elif os.path.exists( dest + ext ):
			os.remove( dest + ext )
			print( "  removed %s (not produced by this build)" % ( dest + ext ) )
	# GMod's studiomdl writes no software-renderer VTX; one left behind would
	# carry the old checksum.
	if os.path.exists( dest + ".sw.vtx" ):
		os.remove( dest + ".sw.vtx" )
		print( "  removed stale %s" % ( dest + ".sw.vtx" ) )
	print( "  installed models/%s" % name )


def main( args ):
	no_install = "--no-install" in args
	names = [ a for a in args if not a.startswith( "--" ) ]
	if names:
		qcs = [ os.path.join( HERE, n, n + ".qc" ) for n in names ]
	else:
		qcs = sorted(
			os.path.join( HERE, d, f )
			for d in os.listdir( HERE ) if os.path.isdir( os.path.join( HERE, d ) ) and d != "build"
			for f in os.listdir( os.path.join( HERE, d ) ) if f.endswith( ".qc" )
		)
	studiomdl = find_studiomdl()
	sys.path.insert( 0, HERE )
	from compare_mdl import compare

	for qc in qcs:
		if not os.path.isfile( qc ):
			sys.exit( "no such QC: %s" % qc )
		print( "Building %s" % os.path.relpath( qc, REPO ) )
		name, stem = compile_qc( studiomdl, qc )
		shipped = os.path.join( REPO, "models", name )
		if os.path.exists( shipped ):
			print( "  compared with the shipped model:" )
			compare( shipped, stem + ".mdl" )
		if not no_install:
			install( name, stem )


if __name__ == "__main__":
	main( sys.argv[1:] )
