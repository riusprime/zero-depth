@echo off
setlocal
cd /d "%~dp0"
call "%~dp0scripts\find_godot.cmd"
if errorlevel 1 (
    echo Set GODOT_EXE to the path of Godot 4.8 stable.
    pause
    exit /b 1
)
echo Zero Depth - Engineer campaign playtest. Progress stays in this session.
choice /C 123 /N /M "1  Scrap Bomb     2  Grappling Crane     3  Drone Wing    "
if errorlevel 255 exit /b 1
if errorlevel 3 (
    "%engine%" --path "%CD%" res://src/app/character_trial/engineer_play.tscn -- --engineer-drones
) else if errorlevel 2 (
    "%engine%" --path "%CD%" res://src/app/character_trial/engineer_play.tscn -- --engineer-crane
) else (
    "%engine%" --path "%CD%" res://src/app/character_trial/engineer_play.tscn
)
if errorlevel 1 pause
