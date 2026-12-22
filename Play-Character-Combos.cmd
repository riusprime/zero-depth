@echo off
setlocal
cd /d "%~dp0"
set "engine=%GODOT_EXE%"
if not defined engine set "engine=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
if not exist "%engine%" for %%G in (godot.exe godot4.exe) do if not "%%~$PATH:G"=="" set "engine=%%~$PATH:G"
if not exist "%engine%" (
    echo Open src/app/character_trial/trial.tscn in Godot 4.7.2 and press F6.
    pause
    exit /b 1
)
echo Zero Depth - Loading Moonwheel and Rail Saw. The first launch can take a minute.
"%engine%" --path "%CD%" res://src/app/character_trial/trial.tscn -- --combo-playtest
if errorlevel 1 pause
