@echo off
chcp 65001 >nul
rem Lv.100 fourth-job lancer in a wild map to try the Q/W/E/R motion timeline (DEC-355, male/female).
rem Own save files (user://playtest_lancer_motion.json, playtest_lancer_motion_account.json); F6 = monsters around you, F7 = male / female, F8 = invincible.
setlocal
cd /d "%~dp0.."
set "GODOT=Godot_v4.7.2-stable_win64_console.exe"
where %GODOT% >nul 2>nul
if errorlevel 1 (
  echo Godot 4.7.2 not found on PATH.
  pause
  exit /b 1
)
set "NEED_IMPORT=0"
if not exist ".godot\imported\overlordcharge_s_0.png-*.ctex" set "NEED_IMPORT=1"
if not exist ".godot\imported\tornadofloat_s_0.png-*.ctex" set "NEED_IMPORT=1"
if not exist ".godot\imported\rushalt_s_0.png-*.ctex" set "NEED_IMPORT=1"
if "%NEED_IMPORT%"=="1" (
  %GODOT% --headless --path . --import
  if errorlevel 1 (
    pause
    exit /b 1
  )
)
%GODOT% --path . --script res://tools/play_lancer_motion.gd -- %*
if errorlevel 1 pause
endlocal
