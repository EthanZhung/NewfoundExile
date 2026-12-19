@echo off
chcp 65001 >nul
rem DEC-349 hands-on test: walk up to NPCs and portals and press F; the left click only walks.
rem Lv.100 warrior, tutorial done, starts in Star Ring City. Own save files (user://playtest_f_key_interact.json).
rem Optional: --scene=village_warrior, --scene=dungeon, --scene=wild_red_rock_1, ...
cd /d "%~dp0.."
set "GODOT=Godot_v4.7.2-stable_win64_console.exe"
where %GODOT% >nul 2>nul
if errorlevel 1 (
  echo Godot 4.7.2 not found on PATH.
  pause
  exit /b 1
)
if not exist ".godot\imported" %GODOT% --headless --path . --import
%GODOT% --path . --script res://tools/play_f_key_interact.gd -- %*
if errorlevel 1 pause
