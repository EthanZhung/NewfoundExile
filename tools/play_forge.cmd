@echo off
chcp 65001 >nul
rem Lv.100 warrior with gear, both kinds of stones and gold, to try enhance, reforge and dismantle in the O window.
rem Own save files (user://playtest_forge.json, playtest_forge_account.json); O = forge, F4 = plenty / too few stones / too little gold.
rem Options: --poor starts without stones, --job=lancer or --job=ninja, --gender=female.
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
%GODOT% --path . --script res://tools/play_forge.gd -- %*
if errorlevel 1 pause
endlocal
