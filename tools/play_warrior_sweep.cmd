@echo off
chcp 65001 >nul
rem Opens the game as a fourth-job warrior to test the updated E/W/N sweep art (Q). Own save files; see play_warrior.gd.
cd /d "%~dp0.."
set "GODOT=Godot_v4.7.2-stable_win64_console.exe"
where %GODOT% >nul 2>nul
if errorlevel 1 (
  echo Godot 4.7.2 not found on PATH.
  pause
  exit /b 1
)
if exist ".godot\imported" (
  del /q ".godot\imported\sweep_e_*" >nul 2>nul
  del /q ".godot\imported\sweep_w_*" >nul 2>nul
  del /q ".godot\imported\sweep_n_*" >nul 2>nul
)
%GODOT% --headless --path . --import
if errorlevel 1 (
  echo Godot --import failed.
  pause
  exit /b 1
)
%GODOT% --path . --script res://tools/play_warrior.gd -- %*
if errorlevel 1 pause
