@echo off
setlocal
cd /d "%~dp0"
call "%~dp0scripts\find_godot.cmd"
if errorlevel 1 (
    echo Set GODOT_EXE to the path of Godot 4.8 stable.
    pause
    exit /b 1
)
if not exist "scripts\shots\biome_trial\trial.gd" (
    echo This visual trial needs the biome_trial folder in scripts\shots.
    pause
    exit /b 1
)
echo Zero Depth - Biome visual trial. Uses an in-memory profile.
echo 1 Wispwood    2 Silent Belfry    3 Hanging Market    H HUD    R Recenter
"%engine%" --path . -s res://scripts/shots/biome_trial/trial.gd
if errorlevel 1 pause
