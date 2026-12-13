@echo off
REM Builds the Photon 2 shader bloom pixel shaders into shaders\fxc\ at the repo root.
REM
REM COMPILER BINARIES ARE NOT IN THIS REPOSITORY. .src\shadersrc\bin\ is git-ignored.
REM Get them from https://github.com/ficool2/sdk_screenspace_shaders: copy that repo's
REM shadersrc\bin folder to .src\shadersrc\bin\ in this repo. The compiler is ShaderCompile.exe,
REM SCell555's standalone Source shader compiler (https://github.com/SCell555/ShaderCompile).
REM
REM Shader names are versioned from SHADER_VERSION in lua\photon-v2\cl_render_bloom_shader.lua.
REM Bump it there before rebuilding a shader that should be picked up in-game.
REM The work is done by build_shaders.ps1. Pass -nopause to skip the closing pause.

powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0build_shaders.ps1"
set BUILD_EXIT=%ERRORLEVEL%
if /i not "%~1"=="-nopause" pause
exit /b %BUILD_EXIT%