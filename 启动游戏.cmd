@echo off
setlocal
if not exist "%~dp0runtime\Godot.exe" (
    echo Missing runtime\Godot.exe. Please copy the complete roomshift folder.
    pause
    exit /b 1
)
if exist "%~dp0runtime\Roomshift.pck" (
    start "" /D "%~dp0." "%~dp0runtime\Godot.exe" --main-pack "%~dp0runtime\Roomshift.pck" --log-file "%~dp0runtime\session.log"
) else (
    start "" /D "%~dp0." "%~dp0runtime\Godot.exe" --path "%~dp0." --log-file "%~dp0runtime\session.log"
)
exit /b
