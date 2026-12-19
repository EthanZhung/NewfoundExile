@echo off
rem Sharp-picture check (DEC-350) full screen: 1920x1080 on a 1080p monitor, art at 3x, camera zoom 3.0.
rem See play_pixel_sharp.cmd; F11 leaves full screen.
call "%~dp0play_pixel_sharp.cmd" --window=full %*
