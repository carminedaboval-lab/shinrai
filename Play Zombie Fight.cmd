@echo off
rem The Map 1 city at night with the M4A1 (RAIDEN, HOTARU HX3 holo), the Glock (AKANE, TAKA R3 mini
rem dot) and the M40A5 (HAYATE, TSURUGI T-12 3-12x scope), unlimited spare ammo, and thirty zombies
rem that keep coming: when one dies another walks in from out of sight. You start on the flat roof of
rem the three-storey shop 1716, 30 m from the old street spawn, so the zombies can't overrun you at once.
rem Y (pad Y) changes gun. T (pad View) puts the next sight on the gun in your hands: on the M4 the
rem   HX3 holo, A2 micro dot, T4 4x prism, K6 1-6x scope, then irons. Aimed through the K6 or the
rem   T-12, the mouse wheel (pad D-pad up / down) turns the zoom. docs/SIGHTS.md has the details.
rem G (pad D-pad down, when not aiming) switches the chest light on and off.
rem Keyboard: Space jump / climb, Shift sprint, Ctrl crouch / slide / hang,
rem   Z prone (Q / C roll), right mouse aim, left mouse fire, R reload.
rem Controller: A jump / climb, L3 sprint, B crouch / hang (hold B prone), LT aim, RT fire, X reload.
rem Loot (houses within 200 m, docs/LOOT.md): hold E to search a drawer, fridge or cupboard, then
rem   click Take / F take all / E or Esc close. I or Tab bag (wear gloves, hold a bar, use). V crowbar
rem   in hand (left mouse swings it, V again for the gun). Hold E on a board with a crowbar to prise
rem   it off. H treats bleeding with a bandage or tourniquet.
rem Loot on the pad: hold RB to search, A take, X take all, B close; D-pad up bag; Y cycles the guns
rem   then a found crowbar; RT swings it; LB dresses a wound.
setlocal
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "tools\godot_locked.ps1" -Play -Out "%TEMP%\shinrai_zombie_fight.log" -GodotArgs "--path . res://scenes/shinrai_map1_blockout.tscn -- --night --zombies=30 --zombie-respawn --infinite-ammo --guns=raiden_r56:eotech_exps3,akane:rmr,hayate:sb_pm2_3_12 --spawn=87.6,476.5,-90,14.0"
endlocal
