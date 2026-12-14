@echo off
chcp 65001 >nul
rem Lv.100 fourth-job ninja for hands-on testing of E shuriken throw art (male/female, 8 dirs).
rem Own save files (playtest_ninja); press F6 to spawn 16 enemies around you, F7 to toggle gender, F8 for invincibility.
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
if not exist ".godot\imported\shuriken_s_0.png-b3ed90fbc55df559fb76ee3a8eba0115.ctex" set "NEED_IMPORT=1"
if not exist ".godot\imported\shuriken_s_0.png-03f0b08b8fddff4fe8cc32bcef90e7c3.ctex" set "NEED_IMPORT=1"
if "%NEED_IMPORT%"=="1" (
  %GODOT% --headless --path . --import
  if errorlevel 1 (
    pause
    exit /b 1
  )
)
endlocal
call "%~dp0play_ninja.cmd" %*
