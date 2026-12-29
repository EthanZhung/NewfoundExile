@echo off
chcp 65001 >nul
rem Star Ring City with a well-filled bag, to try the five bag pages (I) and selling in bulk at the merchant (F).
rem Own save files (user://playtest_bag.json, playtest_bag_account.json); F4 = fill the bag again.
setlocal
cd /d "%~dp0.."
set "GODOT=Godot_v4.7.2-stable_win64_console.exe"
where %GODOT% >nul 2>nul
if errorlevel 1 (
  echo Godot 4.7.2 not found on PATH.
  pause
  exit /b 1
)
if not exist ".godot\imported\enhancement_stone.png-*.ctex" (
  %GODOT% --headless --path . --import
  if errorlevel 1 (
    pause
    exit /b 1
  )
)
%GODOT% --path . --script res://tools/play_bag.gd -- %*
if errorlevel 1 pause
endlocal
