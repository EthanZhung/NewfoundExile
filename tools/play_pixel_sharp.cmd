@echo off
chcp 65001 >nul
rem Sharp-picture check (DEC-350) at the default 1280x720 window: art at 2x, camera zoom 3.0.
rem Own save files; see play_pixel_sharp.gd. Add --scene=star_ring_city to start in Star Ring City.
rem play_pixel_sharp_1080.cmd opens the same full screen (1920x1080 on a 1080p monitor, 3x). --window=WxH picks any size.
cd /d "%~dp0.."
set "GODOT=Godot_v4.7.2-stable_win64_console.exe"
where %GODOT% >nul 2>nul
if errorlevel 1 (
  echo Godot 4.7.2 not found on PATH.
  pause
  exit /b 1
)
if not exist ".godot\imported" %GODOT% --headless --path . --import
%GODOT% --path . --script res://tools/play_pixel_sharp.gd -- %*
if errorlevel 1 pause
