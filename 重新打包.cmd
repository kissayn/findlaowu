@echo off
setlocal
"%~dp0runtime\Godot.exe" --headless --editor --path "%~dp0." --import --quit
if errorlevel 1 exit /b 1
"%~dp0runtime\Godot.exe" --headless --path "%~dp0." --export-pack "Portable Pack" "%~dp0runtime\Roomshift.pck"
if errorlevel 1 exit /b 1
echo Game pack updated. You can now launch the game.
pause
