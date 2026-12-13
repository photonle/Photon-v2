<#
	Builds the Photon 2 shader bloom pixel shaders (shader model 2.0b) into shaders/fxc/ at the
	repo root. Run it through build_shaders.bat.

	COMPILER BINARIES ARE NOT IN THIS REPOSITORY. .src/shadersrc/bin/ is git-ignored.
	Get them from https://github.com/ficool2/sdk_screenspace_shaders: copy that repo's
	shadersrc/bin folder to .src/shadersrc/bin/ in this repo. The compiler is ShaderCompile.exe, SCell555's
	standalone Source shader compiler (https://github.com/SCell555/ShaderCompile).
	common.hlsl in this folder comes from the same SDK.

	Output names carry a version, e.g. photon2_bloom_down_v1_ps20b.vcs. The engine caches a
	compiled shader by name for the whole session, so every rebuild that should be picked up
	needs a new name. The version is read from the SHADER_VERSION line in
	lua/photon-v2/cl_render_bloom_shader.lua, which is the one place to bump it.
	Sources stay unversioned. Each one is copied to a versioned name in .src/shadersrc/build/
	(git-ignored) and compiled from there.

	When every shader builds, older versions of these shaders are removed from shaders/fxc/.
#>

$ErrorActionPreference = "Stop"

$sourceDir = $PSScriptRoot
# This script lives in .src/shadersrc/, two levels below the repo root.
$repoDir   = ( Resolve-Path ( Join-Path $sourceDir "..\.." ) ).Path
$compiler  = Join-Path $sourceDir "bin\ShaderCompile.exe"
$listFile  = Join-Path $sourceDir "compile_shader_list.txt"
$luaFile   = Join-Path $repoDir "lua\photon-v2\cl_render_bloom_shader.lua"
$buildDir  = Join-Path $sourceDir "build"
$outputDir = Join-Path $repoDir "shaders\fxc"

if ( -not ( Test-Path $compiler ) ) {
	Write-Host "ERROR: $compiler not found."
	Write-Host "Copy shadersrc/bin from https://github.com/ficool2/sdk_screenspace_shaders to .src/shadersrc/bin/ in this repo."
	exit 1
}

$versionLine = Select-String -Path $luaFile -Pattern '^\s*local\s+SHADER_VERSION\s*=\s*(\d+)' | Select-Object -First 1
if ( -not $versionLine ) {
	Write-Host "ERROR: no 'local SHADER_VERSION = <number>' line found in $luaFile."
	exit 1
}
$version = $versionLine.Matches[0].Groups[1].Value
Write-Host "Shader version: v$version"

$sources = @( Get-Content $listFile | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" -and -not $_.StartsWith( "//" ) } )
if ( $sources.Count -eq 0 ) {
	Write-Host "ERROR: no shaders listed in $listFile."
	exit 1
}

# Fresh build folder holding the include files and the versioned copies of each source.
if ( Test-Path $buildDir ) { Remove-Item -Recurse -Force $buildDir }
New-Item -ItemType Directory -Path $buildDir | Out-Null
Get-ChildItem -Path $sourceDir -Filter "*.hlsl" | Where-Object { $_.Name -notlike "*_ps2x.hlsl" } | Copy-Item -Destination $buildDir

New-Item -ItemType Directory -Force -Path $outputDir | Out-Null

$built = @()
$failed = @()

foreach ( $source in $sources ) {
	if ( $source -notmatch '^(.+)_ps2x\.hlsl$' ) {
		Write-Host "ERROR: $source does not end in _ps2x.hlsl."
		$failed += $source
		continue
	}
	$baseName = $Matches[1]
	$versionedSource = "${baseName}_v${version}_ps2x.hlsl"
	$outputName = "${baseName}_v${version}_ps20b.vcs"

	Copy-Item -Path ( Join-Path $sourceDir $source ) -Destination ( Join-Path $buildDir $versionedSource )

	Write-Host ""
	Write-Host "=== $source -> $outputName"
	& $compiler /O 3 -ver 20b -shaderpath $buildDir $versionedSource
	$exitCode = $LASTEXITCODE
	Write-Host ""

	$compiled = Join-Path $buildDir "shaders\fxc\$outputName"
	if ( ( $exitCode -ne 0 ) -or -not ( Test-Path $compiled ) ) {
		Write-Host "FAILED: $source (exit code $exitCode)"
		$failed += $source
		continue
	}

	Copy-Item -Path $compiled -Destination $outputDir -Force
	$built += $outputName
}

Write-Host ""
if ( $failed.Count -gt 0 ) {
	Write-Host "Build FAILED for: $( $failed -join ', ' )"
	Write-Host "Nothing was removed from $outputDir."
	exit 1
}

# Remove older versions of the shaders that were just built.
foreach ( $source in $sources ) {
	$baseName = $source -replace '_ps2x\.hlsl$', ''
	Get-ChildItem -Path $outputDir -Filter "${baseName}_v*_ps20b.vcs" |
		Where-Object { ( $_.Name -match "^$( [regex]::Escape( $baseName ) )_v(\d+)_ps20b\.vcs$" ) -and ( $Matches[1] -ne $version ) } |
		ForEach-Object {
			Write-Host "Removing old version $( $_.Name )"
			Remove-Item -Path $_.FullName -Force
		}
}

Write-Host "Built into ${outputDir}:"
$built | ForEach-Object { Write-Host "  $_" }
exit 0
