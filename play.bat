@echo off
rem Double-click to play. Needs Godot 4.8: https://godotengine.org/download
setlocal
set "GODOT="
if exist "%USERPROFILE%\bin\godot.cmd" set "GODOT=%USERPROFILE%\bin\godot.cmd"
if not defined GODOT for %%F in ("%~dp0Godot_v4*.exe") do set "GODOT=%%~fF"
if not defined GODOT for /f "delims=" %%F in ('where godot 2^>nul') do if not defined GODOT set "GODOT=%%F"
if not defined GODOT (
  echo Godot 4.8 was not found.
  echo Download it from https://godotengine.org/download/windows
  echo unzip it, put the Godot_v4.8 exe file in this folder, and run play.bat again.
  pause
  exit /b 1
)
rem The first run has to prepare the project files
if not exist "%~dp0.godot\global_script_class_cache.cfg" (
  echo Preparing the game for the first time...
  call "%GODOT%" --headless --path "%~dp0." --import
)
call "%GODOT%" --path "%~dp0."
