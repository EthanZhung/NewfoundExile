@echo off
rem Opens a Lv.100 warrior in village_warrior with isolated playtest saves to verify camera zoom (DEC-350: whole-number scale, zoom 3.0 at 1280x720 and 1920x1080) and portal scaling/clicking.
rem Optional: pass --scene=star_ring_city, --scene=dungeon, --scene=sky_city, or --scene=wild_red_rock_1.
call "%~dp0play_warrior.cmd" --scene=village_warrior %*
