@echo off
setlocal
cd /d "%~dp0"
call "%~dp0scripts\find_godot.cmd"
if errorlevel 1 (
    echo Set GODOT_EXE to the path of Godot 4.8 stable.
    pause
    exit /b 1
)
echo Zero Depth - New Keeper run. Uses a separate playtest profile and Continue slot.
"%engine%" --path . res://scripts/shots/atelier_02/keeper_run.tscn
if errorlevel 1 pause
