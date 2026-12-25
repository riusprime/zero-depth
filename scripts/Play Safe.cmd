@echo off
setlocal DisableDelayedExpansion
if not exist "%~dp0ZeroDepth.exe" exit /b 2
start "" /D "%~dp0." "%~dp0ZeroDepth.exe" --render-thread safe
endlocal
