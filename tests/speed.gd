extends SceneTree
## Meet hoe lang één beeldje rekenwerk kost tijdens het rijden (zonder tekenen):
## godot --headless --path . -s tests/speed.gd -- van seconden
var game: Game
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var a := OS.get_cmdline_user_args()
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game); game.set_process(false)
	game.start("pieter"); game._process(0.02); game.hud._lines.clear(); game.begin_play(); game._enter()
	var s := float(a[0]); game.furthest = s; game.ring_s = s
	game.camper.place(Island.ring_point(s), Island.ring_dir(s))
	for i in 60: game.world.update(game.camper.position, 0.016, 60.0)
	game.controls.pilot = func() -> void:
		var c := game.camper
		var t := Island.ring_point(game.ring_s + 10.0 + c.speed() * 0.7) - c.position
		game.controls.move = Vector2(clampf(-angle_difference(c.yaw, atan2(-t.x, -t.z)) * 2.6, -1, 1), 1.0 if c.speed() < 22.0 else 0.0)
		game.controls.fire = true
	var parts := {"alles": [], "wereld": []}
	var n := int(float(a[1]) * 60.0)
	for i in n:
		game.camper.hp = 100.0; game.camper.fuel = 50.0
		var t0 := Time.get_ticks_usec()
		game._process(1.0 / 60.0)
		var t1 := Time.get_ticks_usec()
		parts.alles.append((t1 - t0) / 1000.0)
		if i % 3 == 0:
			t0 = Time.get_ticks_usec(); game.world.update(game.camera.position, 0.016, 1.0); parts.wereld.append((Time.get_ticks_usec() - t0) / 1000.0)
		if i % 20 == 0: await process_frame
	for k: String in parts:
		var l: Array = parts[k]; l.sort()
		print("%s %s: midden %.2f ms, 95%% %.2f, 99%% %.2f, ergste %.2f" % [a[0], k, l[l.size() / 2], l[int(l.size() * 0.95)], l[int(l.size() * 0.99)], l[-1]])
	quit()
