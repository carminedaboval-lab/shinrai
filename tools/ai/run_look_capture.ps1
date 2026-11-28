# Takes same-camera look-pass pictures of Map 1 and files them under reports\look_pass\<label>.
#   powershell -File tools/ai/run_look_capture.ps1
# What to take is read from reports\look_pass\next_run.txt, three optional lines:
#   label=box1
#   views=modern_street,wide_road
#   flags=--plain-boxes
# so a session that cannot type a command line (one working through the desktop) can change
# the run by editing that file and double-clicking tools\ai\look_capture.cmd.
# The run goes through tools\godot_locked.ps1 like every other automated Godot run.
# Pictures, run.log, run.log.err and status.txt (started / exit code / finished) land in the folder.
param([string]$Job = "reports\look_pass\next_run.txt")
$root = (Resolve-Path "$PSScriptRoot\..\..").Path
Set-Location $root
$label = "run"
$views = "modern_street,long_street,shop_ramen,wide_road,wide_pavement,front_door"
$flags = ""
if (Test-Path $Job) {
    foreach ($line in Get-Content $Job) {
        if ($line -match '^\s*(label|views|flags)\s*=\s*(.*)$') { Set-Variable -Name $Matches[1] -Value $Matches[2].Trim() }
    }
}
# Only plain names and capture switches get through: this file is not a way to run anything else.
if ($label -notmatch '^[A-Za-z0-9_]+$') { "bad label: $label"; exit 1 }
if ($views -notmatch '^[A-Za-z0-9_,]+$') { "bad views: $views"; exit 1 }
if ($flags -notmatch '^[A-Za-z0-9_=,. -]*$') { "bad flags: $flags"; exit 1 }
$dir = "reports\look_pass\$label"
New-Item -ItemType Directory -Force $dir | Out-Null
$status = "$dir\status.txt"
"started $(Get-Date -Format s) views=$views flags=$flags" | Set-Content $status
$started = Get-Date
powershell -NoProfile -ExecutionPolicy Bypass -File tools\godot_locked.ps1 -Hidden -Out "$dir\run.log" -TimeoutSec 900 -GodotArgs "--path . --resolution 1600x900 --fixed-fps 60 --script res://tests/map1_world_capture.gd -- --views=$views $flags" | Add-Content $status
foreach ($view in $views.Split(",")) {
    foreach ($f in @(Get-ChildItem "reports\map1_world\look_$view*.jpg" -ErrorAction SilentlyContinue)) {
        if ($f.LastWriteTime -ge $started) { Copy-Item $f.FullName $dir -Force }
    }
}
"finished $(Get-Date -Format s)" | Add-Content $status
