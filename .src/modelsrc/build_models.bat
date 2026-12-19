@echo off
REM Builds the model sources in .src\modelsrc\<model>\ into models\ at the repo root.
REM
REM Uses Garry's Mod's own studiomdl (bin\win64\studiomdl.exe in the GMod install this
REM addon sits in) and Python 3. The work is done by build_models.py; pass model folder
REM names to build only those, --no-install to compile and compare without installing,
REM and -nopause to skip the closing pause.
REM
REM To recover the source of a model that has none here yet:
REM   python decompile_mdl.py ..\..\models\<path>.mdl <model folder>
REM then check the round trip with compare_mdl.py before editing it.

setlocal
set ARGS=
:collect
if "%~1"=="" goto run
if /i not "%~1"=="-nopause" set ARGS=%ARGS% %1
if /i "%~1"=="-nopause" set NOPAUSE=1
shift
goto collect

:run
python "%~dp0build_models.py"%ARGS%
set BUILD_EXIT=%ERRORLEVEL%
if not defined NOPAUSE pause
exit /b %BUILD_EXIT%
