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
start "" /D "%~dp0." "%~dp0runtime\Godot.exe" --editor --path "%~dp0."
exit /b
