@echo off
setlocal
start "" /D "%~dp0." "%~dp0runtime\Godot.exe" --editor --path "%~dp0."
exit /b
