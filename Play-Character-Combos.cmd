@echo off
setlocal
cd /d "%~dp0"
call "%~dp0scripts\find_godot.cmd"
if errorlevel 1 (
    echo Set GODOT_EXE to the path of Godot 4.8 stable.
    pause
    exit /b 1
)
echo Zero Depth - Loading Moonwheel and Rail Saw. The first launch can take a minute.
"%engine%" --path "%CD%" res://src/app/character_trial/trial.tscn -- --combo-playtest
if errorlevel 1 pause
