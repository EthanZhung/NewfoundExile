@echo off
chcp 65001 >nul
rem Opens the game as a Lv.100 fourth-job Royal Swordsman with Warrior v2 4-skill kit enabled.
cd /d "%~dp0.."
set "GODOT=Godot_v4.7.2-stable_win64_console.exe"
where %GODOT% >nul 2>nul
if errorlevel 1 (
  echo Godot 4.7.2 not found on PATH.
  pause
  exit /b 1
)
if not exist ".godot\imported" %GODOT% --headless --path . --import
%GODOT% --path . --script res://tools/play_warrior_v2.gd -- %*
if errorlevel 1 pause
