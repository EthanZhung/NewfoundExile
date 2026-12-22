@echo off
chcp 65001 >nul
rem Opens the game next to a supply merchant to compare merchant v2 and player heights. Own save files; see play_merchant_v2.gd.
rem Default scene star_ring_city. Optional: --scene=village_warrior (or any village), --scene=dungeon, --scene=sky_city. F6 = next merchant.
cd /d "%~dp0.."
set "GODOT=Godot_v4.7.2-stable_win64_console.exe"
where %GODOT% >nul 2>nul
if errorlevel 1 (
  echo Godot 4.7.2 not found on PATH.
  pause
  exit /b 1
)
if not exist ".godot\imported" %GODOT% --headless --path . --import
%GODOT% --path . --script res://tools/play_merchant_v2.gd -- %*
if errorlevel 1 pause
