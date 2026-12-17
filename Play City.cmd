@echo off
rem Opens the Map 1 city at night with the real, armed player and twelve zombies down the street.
rem Keyboard: Space jump / vault / climb (hold W in the air to catch a ledge), Shift sprint,
rem   Ctrl crouch (slide at a sprint, roll on a long drop, hang while hands are on an edge),
rem   Z prone (Q / C roll onto a side or the back), right mouse aim, left mouse fire, R reload.
rem Controller: A jump / climb, L3 sprint, B crouch / hang (hold B prone), D-pad left/right
rem   lean or roll when prone, LT aim, RT fire, X reload.
rem F3 = fly, L = map marks, Esc = mouse.
rem Time of day: --night below is full night (no sun or moon; lamps, windows and shops light it).
rem   Change it to --evening for dusk (sun just down, sky still bright in the west), or remove it
rem   for day.
setlocal
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "tools\godot_locked.ps1" -Play -Out "%TEMP%\shinrai_city_play.log" -GodotArgs "--path . res://scenes/shinrai_map1_blockout.tscn -- --night --zombies=12 --spawn=100,448.5,-90"
endlocal
