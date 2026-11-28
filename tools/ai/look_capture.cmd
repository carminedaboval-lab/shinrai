@echo off
rem Takes the look-pass pictures named in reports\look_pass\next_run.txt.
rem See tools\ai\run_look_capture.ps1 for what the three lines of that file mean.
setlocal
cd /d "%~dp0..\.."
powershell -NoProfile -ExecutionPolicy Bypass -File "tools\ai\run_look_capture.ps1"
endlocal
