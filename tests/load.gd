extends SceneTree
## Wat kost het tekenen? Zet onderdelen één voor één uit en vergelijk: godot -s tests/load.gd -- meter
func _initialize() -> void: _go.call_deferred()
var game: Game
func count(what: String) -> void:
	for i in 2: await process_frame
	var t := Time.get_ticks_usec()
	for i in 2: await RenderingServer.frame_post_draw
	print("%-22s opdrachten %5d  driehoeken %8d  %.0f ms" % [what, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), (Time.get_ticks_usec() - t) / 2000.0])
func _go() -> void:
	game = load("res://scenes/main.tscn").instantiate(); root.add_child(game); game.set_process(false)
	game.start("pieter"); game._process(0.02); game.hud._lines.clear(); game.begin_play(); game._enter()
	for m in OS.get_cmdline_user_args():
		var s := float(m); game.furthest = s
		game.world.sky.hour = 17.4
		game.camper.place(Island.ring_point(s), Island.ring_dir(s)); game.cam_yaw = game.camper.yaw
		for i in 60: game._process(0.016)
		for i in 90: game.world.update(game.camper.position, 0.016, 60.0)
		print("== ", m); await count("alles")
		var w := game.world
		w.sky.sun.shadow_enabled = false; await count("zonder schaduw"); w.sky.sun.shadow_enabled = true
		for q: Array in [["planten", w.flora], ["huizen", w.houses], ["terrein", w.terrain], ["weg", w.road], ["bezienswaardigheden", w.landmarks], ["zee", w.sea]]:
			q[1].hide(); await count("zonder " + q[0]); q[1].show()
		root.scaling_3d_scale = 0.6; await count("resolutie 60%"); root.scaling_3d_scale = 1.0
		root.msaa_3d = Viewport.MSAA_DISABLED; await count("zonder msaa"); root.msaa_3d = Viewport.MSAA_2X
		w.sky.env.glow_enabled = false; await count("zonder gloed"); w.sky.env.glow_enabled = true
	quit()
