@echo off
chcp 65001 >nul
rem Lv.100 fourth-job lancer in a wild map to test the polished Q/W/E/R art (DEC-347, male/female).
rem Own save files (user://playtest_lancer.json, playtest_lancer_account.json); F6 = 16 monsters around you, F7 = male / female, F8 = invincible.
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
if not exist ".godot\imported\pierce_s_0.png-*.ctex" set "NEED_IMPORT=1"
if not exist ".godot\imported\rush_s_0.png-*.ctex" set "NEED_IMPORT=1"
if not exist ".godot\imported\sk_lan_03_back_s.png-*.ctex" set "NEED_IMPORT=1"
if "%NEED_IMPORT%"=="1" (
  %GODOT% --headless --path . --import
  if errorlevel 1 (
    pause
    exit /b 1
  )
)
%GODOT% --path . --script res://tools/play_lancer.gd -- %*
if errorlevel 1 pause
endlocal
