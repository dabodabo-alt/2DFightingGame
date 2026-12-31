@echo off
rem SIGRUN FIGHT launcher: double-click to play. Uses Godot 4.7.2 installed with winget.
set "GODOT=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  for /f "delims=" %%G in ('where Godot_v4.7.2-stable_win64.exe 2^>nul') do set "GODOT=%%G"
)
if not exist "%GODOT%" (
  echo Godot 4.7.2 was not found.
  echo Install it with:  winget install GodotEngine.GodotEngine
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0."