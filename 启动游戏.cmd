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
if exist "%~dp0runtime\Roomshift.pck" (
    start "" /D "%~dp0." "%~dp0runtime\Godot.exe" --main-pack "%~dp0runtime\Roomshift.pck" --log-file "%~dp0runtime\session.log"
) else (
    start "" /D "%~dp0." "%~dp0runtime\Godot.exe" --path "%~dp0." --log-file "%~dp0runtime\session.log"
)
exit /b
