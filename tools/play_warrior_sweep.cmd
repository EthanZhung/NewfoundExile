@echo off
chcp 65001 >nul
rem Opens the game as a Lv.100 fourth-job warrior to test Q 270-degree flame sweep (male/female, 4-dir body + 270-deg flame VFX).
rem Own save files (user://playtest_warrior.json, playtest_warrior_account.json); F6=16 monsters, F7=gender, F8=invincible.
cd /d "%~dp0.."
set "GODOT=Godot_v4.7.2-stable_win64_console.exe"
where %GODOT% >nul 2>nul
if errorlevel 1 (
  echo Godot 4.7.2 not found on PATH.
  pause
  exit /b 1
)
if exist ".godot\imported" (
  del /q ".godot\imported\sweep_*" >nul 2>nul
  del /q ".godot\imported\sk_war_02_once*" >nul 2>nul
)
%GODOT% --headless --path . --import
if errorlevel 1 (
  echo Godot --import failed.
  pause
  exit /b 1
)
%GODOT% --path . --script res://tools/play_warrior.gd -- %*
if errorlevel 1 pause
