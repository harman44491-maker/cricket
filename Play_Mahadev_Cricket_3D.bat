@echo off
rem Mahadev Cricket 3D - launcher
cd /d "%~dp0"
if exist "%LOCALAPPDATA%\Godot\Godot_v4.8-stable_win64.exe" (
  start "" "%LOCALAPPDATA%\Godot\Godot_v4.8-stable_win64.exe" --path "%~dp0"
  exit /b
)
if exist "C:\Users\mahad\Godot\Godot_v4.8-stable_win64.exe" (
  start "" "C:\Users\mahad\Godot\Godot_v4.8-stable_win64.exe" --path "%~dp0"
  exit /b
)
echo Godot 4 was not found. Install Godot 4.8 and open this folder as a project.
pause
