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
