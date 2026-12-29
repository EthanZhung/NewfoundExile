@echo off
chcp 65001 >nul
rem Dungeon at Lv.20, for trying auto-battle around walls. Own save files; see play_auto_battle.gd.
cd /d "%~dp0.."
set "GODOT=Godot_v4.7.2-stable_win64_console.exe"
where %GODOT% >nul 2>nul
if errorlevel 1 (
  echo Godot 4.7.2 not found on PATH.
  pause
  exit /b 1
)
if not exist ".godot\imported" %GODOT% --headless --path . --import
%GODOT% --path . --script res://tools/play_auto_battle.gd -- %*
if errorlevel 1 pause
