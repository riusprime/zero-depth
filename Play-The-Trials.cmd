@echo off
setlocal
cd /d "%~dp0"
call "%~dp0scripts\find_godot.cmd"
if errorlevel 1 (
    echo Set GODOT_EXE to the path of Godot 4.8 stable.
    pause
    exit /b 1
)
echo Zero Depth - Opening The Trials. The first launch may take a minute.
"%engine%" --path "%CD%" res://src/app/the_trials/the_trials.tscn
if errorlevel 1 pause
