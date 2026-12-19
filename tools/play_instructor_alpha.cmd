@echo off
chcp 65001 >nul
rem Opens the game next to a village instructor to check the hard-edged instructor art (DEC-352).
rem Own save files (user://playtest_instructor_alpha.json); pass --scene=village_mage (or another village) to pick the village.
cd /d "%~dp0.."
set "GODOT=Godot_v4.7.2-stable_win64_console.exe"
where %GODOT% >nul 2>nul
if errorlevel 1 (
  echo Godot 4.7.2 not found on PATH.
  pause
  exit /b 1
)
if not exist ".godot\imported" %GODOT% --headless --path . --import
%GODOT% --path . --script res://tools/play_instructor_alpha.gd -- %*
if errorlevel 1 pause
