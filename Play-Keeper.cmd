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
echo Zero Depth - New Keeper run. Uses a separate playtest profile and Continue slot.
"%engine%" --path . res://scripts/shots/atelier_02/keeper_run.tscn
if errorlevel 1 pause
