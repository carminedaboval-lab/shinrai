extends SceneTree
## What the loot slice costs a frame at the spawn of "Play Zombie Fight.cmd" (windowed, no pictures):
##   godot --path . --fixed-fps 60 --script res://tests/probe_loot_frame_cost.gd -- --night --spawn=100,448.5,-90 [--no-loot]
## Run once with and once with --no-loot, each in its own clean process. Stands the player at the
## spawn and turns him to four headings; each heading settles 3 s, then 120 frames are averaged.
## Prints LOOT_COST lines: GPU ms, CPU render ms, process ms, draw calls, primitives.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var map: Node3D = Blockout.new()
	root.add_child(map)
	for i: int in 10: await process_frame
	var player: Node3D = map.player
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var tag := "no_loot" if "--no-loot" in OS.get_cmdline_user_args() else "loot"
	await _settle(6.0)
	var sums := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var worst := 0.0
	for heading: float in [-90.0, 0.0, 90.0, 180.0]:
		player.rotation.y = deg_to_rad(heading)
		await _settle(3.0)
		var gpu := 0.0; var cpu := 0.0; var proc := 0.0; var draws := 0.0; var prims := 0.0; var peak := 0.0
		for i: int in 120:
			await process_frame
			var g := RenderingServer.viewport_get_measured_render_time_gpu(rid)
			gpu += g
			peak = maxf(peak, g)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
			proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		print("LOOT_COST %s heading=%d gpu_ms=%.2f peak_gpu_ms=%.2f cpu_render_ms=%.2f process_ms=%.2f draws=%d prims=%d" % [tag, int(heading), gpu / 120.0, peak, cpu / 120.0, proc / 120.0, int(draws / 120.0), int(prims / 120.0)])
		sums[0] += gpu / 120.0; sums[1] += cpu / 120.0; sums[2] += proc / 120.0; sums[3] += draws / 120.0; sums[4] += prims / 120.0
		worst = maxf(worst, peak)
	print("LOOT_COST_MEAN %s gpu_ms=%.2f cpu_render_ms=%.2f process_ms=%.2f draws=%d prims=%d worst_gpu_ms=%.2f" % [tag, sums[0] / 4.0, sums[1] / 4.0, sums[2] / 4.0, int(sums[3] / 4.0), int(sums[4] / 4.0), worst])
	quit(0)


func _settle(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until: await process_frame
