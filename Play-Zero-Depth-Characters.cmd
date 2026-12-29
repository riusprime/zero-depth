@echo off
setlocal
cd /d "%~dp0"
call "%~dp0scripts\find_godot.cmd"
if errorlevel 1 (
    echo Set GODOT_EXE to the path of Godot 4.8 stable.
    pause
    exit /b 1
)
echo Zero Depth - Character playtest. Separate playtest profile and Continue slot.
"%engine%" --path "%CD%" -- --character-playtest
if errorlevel 1 pause
