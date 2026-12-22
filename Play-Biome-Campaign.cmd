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
echo Zero Depth - campaign playtest. Uses a fresh in-memory profile.
echo 1 The Wispwood      2 The Silent Belfry      3 The Hanging Market
choice /c 123 /n /m "First biome? "
if errorlevel 1 set "biome=wispwood"
if errorlevel 2 set "biome=belfry"
if errorlevel 3 set "biome=hanging_market"
echo 1 Full floor       2 Jump to the guardian
choice /c 12 /n /m "Where to start? "
set "practice="
if errorlevel 2 set "practice=--guardian"
echo 1 Keeper           2 Duelist         3 Summoner          4 Engineer
choice /c 1234 /n /m "Character? "
if errorlevel 1 set "hero=gun"
if errorlevel 2 set "hero=blade"
if errorlevel 3 set "hero=summoner"
if errorlevel 4 set "hero=engineer"
"%engine%" --path . -s res://scripts/shots/biome_trial/campaign.gd -- %biome% %hero% %practice%
if errorlevel 1 pause
