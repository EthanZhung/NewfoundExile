@echo off
chcp 65001 >nul
rem MOTION-1 playground: Lv.100 fourth-job warrior / ninja in sky_city (walls, sky walkway edge).
rem Own save files (user://playtest_skill_motion.json, playtest_skill_motion_account.json).
rem   play_skill_motion.cmd                 warrior (E 躍擊)
rem   play_skill_motion.cmd --job=ninja     ninja (Q 雙重打擊)
rem   play_skill_motion.cmd --scene=dungeon walls and monsters, no walkway
rem Keys: F9 warrior / ninja, F10 back to the walkway edge, F6 16 monsters, F7 male / female, F8 cannot die.
cd /d "%~dp0.."
set "GODOT=Godot_v4.7.2-stable_win64_console.exe"
where %GODOT% >nul 2>nul
if errorlevel 1 (
  echo Godot 4.7.2 not found on PATH.
  pause
  exit /b 1
)
if not exist ".godot\imported" %GODOT% --headless --path . --import
%GODOT% --path . --script res://tools/play_skill_motion.gd -- %*
if errorlevel 1 pause
