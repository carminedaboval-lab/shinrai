@echo off
rem Runs the Map 1 world probe (tools\ai\run_map1_world_probe.ps1) and keeps its summary in
rem reports\map1_world\probe_summary_latest.txt, for a session that has no Windows shell.
setlocal
cd /d "%~dp0..\.."
echo started %DATE% %TIME% > "reports\map1_world\probe_summary_latest.txt"
powershell -NoProfile -ExecutionPolicy Bypass -File "tools\ai\run_map1_world_probe.ps1" -Tag latest >> "reports\map1_world\probe_summary_latest.txt" 2>&1
echo finished %DATE% %TIME% >> "reports\map1_world\probe_summary_latest.txt"
endlocal
