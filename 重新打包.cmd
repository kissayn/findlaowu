@echo off
setlocal
if not exist "%~dp0runtime\Godot.exe" (
    if exist "%~dp0runtime\Godot.exe.zip" (
        echo First run: extracting Godot.exe, please wait a moment ...
        powershell -NoProfile -Command "Expand-Archive -LiteralPath '%~dp0runtime\Godot.exe.zip' -DestinationPath '%~dp0runtime' -Force"
    )
)
if not exist "%~dp0runtime\Godot.exe" (
    echo Missing runtime\Godot.exe. Please copy the complete roomshift folder.
    pause
    exit /b 1
)
"%~dp0runtime\Godot.exe" --headless --editor --path "%~dp0." --import --quit
if errorlevel 1 exit /b 1
"%~dp0runtime\Godot.exe" --headless --path "%~dp0." --export-pack "Portable Pack" "%~dp0runtime\Roomshift.pck"
if errorlevel 1 exit /b 1
echo Game pack updated. You can now launch the game.
pause
