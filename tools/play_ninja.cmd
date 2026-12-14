@echo off
chcp 65001 >nul
rem Opens the game as a fourth-job ninja for a hands-on test. Own save files; see play_ninja.gd.
cd /d "%~dp0.."
set "GODOT=Godot_v4.7.2-stable_win64_console.exe"
where %GODOT% >nul 2>nul
if errorlevel 1 (
  echo Godot 4.7.2 not found on PATH.
  pause
  exit /b 1
)
if not exist ".godot\imported" %GODOT% --headless --path . --import
%GODOT% --path . --script res://tools/play_ninja.gd -- %*
if errorlevel 1 pause
