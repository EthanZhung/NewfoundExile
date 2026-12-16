@echo off
rem Opens a Lv.100 warrior in village_warrior with isolated playtest saves to verify camera zoom (2.8) and portal scaling/clicking.
rem Optional: pass --scene=star_ring_city, --scene=dungeon, --scene=sky_city, or --scene=wild_red_rock_1.
call "%~dp0play_warrior.cmd" --scene=village_warrior %*
