@echo off
rem Called by the playtest launchers. Prefer the colocated editor and reject
rem other engine versions before they touch the project's import cache.
set "engine=%~dp0..\..\Tools\4.8\Godot_v4.8-stable_win64.exe"
if not exist "%engine%" set "engine=%GODOT_EXE%"
if not defined engine set "engine=%~dp0..\..\Godot-4.8\Tools\4.8\Godot_v4.8-stable_win64.exe"
if not exist "%engine%" set "engine=%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe"
if not exist "%engine%" for %%G in (godot.exe godot4.exe) do if not "%%~$PATH:G"=="" set "engine=%%~$PATH:G"
if not exist "%engine%" exit /b 1
set "version_check=%engine%"
if exist "%engine:~0,-4%_console.exe" set "version_check=%engine:~0,-4%_console.exe"
"%version_check%" --version | "%SystemRoot%\System32\findstr.exe" /L /B /C:"4.8.stable." >nul
exit /b %errorlevel%
