@echo off
setlocal
cd /d "%~dp0"
set "engine=%GODOT_EXE%"
if not defined engine set "engine=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
if not exist "%engine%" for %%G in (godot.exe godot4.exe) do if not "%%~$PATH:G"=="" set "engine=%%~$PATH:G"
if not exist "%engine%" (
    echo Set GODOT_EXE to the path of Godot 4.7.2.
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
