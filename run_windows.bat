@echo off
rem Runs Soli straight from source. Looks for Godot next to the project first,
rem then in tools\godot, then on PATH.
cd /d "%~dp0"
set GODOT=
if exist "Godot_v4.7.2-stable_win64.exe" set GODOT=Godot_v4.7.2-stable_win64.exe
if "%GODOT%"=="" if exist "tools\godot\Godot_v4.7.2-stable_win64.exe" set GODOT=tools\godot\Godot_v4.7.2-stable_win64.exe
if "%GODOT%"=="" set GODOT=godot
start "" "%GODOT%" --path "%~dp0"
