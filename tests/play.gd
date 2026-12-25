extends SceneTree
## Foto's van het echte spel: godot -s tests/play.gd -- uitmap scene ...
## Scenes staan in _scene(). Draait met vaste stappen van 1/60 s.

var game: Game
var out := ""
var n := 0

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.remove_absolute(Game.SAVE)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.controls.touch = OS.has_environment("AANRAAK")
	game.quality.auto = false
	game.quality.level = int(OS.get_environment("BEELD")) if OS.has_environment("BEELD") else 2
	game.quality.apply()
	await run(0.8)
	for i in range(1, a.size()):
		await _scene(a[i])
	quit()

func run(sec: float, each := Callable()) -> void:
	var k := int(sec * 60.0)
	for i in k:
		if each.is_valid():
			each.call()
		game._process(1.0 / 60.0)
		if i % 6 == 0:
			await process_frame

func snap(name_: String) -> void:
	for i in 3:
		game.world.update(game.camera.position, 0.02, 60.0)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/p%02d_%s.png" % [out, n, name_])
	print("foto ", n, " ", name_, "  tekenopdrachten ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "  driehoeken ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), "  beesten ", game.beasts.size())
	n += 1

func play() -> void:
	if game.phase == Game.TITLE:
		game.start("pieter")
	if game.phase == Game.INTRO:
		game.hud._lines.clear()
		game.begin_play()

func at(s: float) -> void:
	play()
	if not game.driving:
		game._enter()
	var p := Island.ring_point(s)
	var d := Island.ring_dir(s)
	game.furthest = s
	game.world.sky.hour = 17.4
	for i in 400:
		game._clock(5.0)
	game.camper.place(p + Vector3(-d.z, 0, d.x) * 2.0, d)
	game.cam_yaw = game.camper.yaw
	game.cam_pitch = -0.13
	game.hud._banner_t = 0.0
	game.hud._fact_t = 0.0
	for i in 5:
		game.world.update(p, 0.02, 90.0)

func _scene(s: String) -> void:
	print("scene ", s)
	var q := s.split(":")
	match q[0]:
		"titel":
			await run(3.0); await snap("titel")
		"intro":
			game.start("pieter")
			await run(2.5); await snap("intro1")
			game.hud.skip_intro(); await run(1.5); await snap("intro2")
			for i in 3: game.hud.skip_intro()
			await run(1.0); await snap("intro3")
		"start":
			play(); print(game.me().position, " terrein ", Island.height(game.me().position.x, game.me().position.z), " weg ", Island.road(game.me().position.x, game.me().position.z, game.me().position.y))
			await run(3.0); await snap("start")
		"hilke":  # Hilke als speler: van achter, van opzij, van voor en vurend
			play()
			game.active = "hilke"
			await run(1.0); game.hud._banner_t = 0.0
			var y := game.cam_yaw
			for k: float in [0.0, 1.5, 2.8]:
				game.cam_yaw = y + k; game.cam_pitch = -0.08
				await run(0.5); await snap("hilke")
			game.cam_yaw = y; game.controls.pilot = func() -> void: game.controls.fire = true
			await run(0.7); await snap("vuur"); game.controls.pilot = Callable()
		"lopen":
			play()
			await run(1.0, func() -> void: game.controls.pilot = func() -> void: game.controls.move = Vector2(0, 1))
			game.controls.pilot = func() -> void: game.controls.fire = true
			await run(0.8); print("geweer ", game.me().human.gun.global_transform, " mens ", game.me().global_transform, " richt ", game.me().human.aim, " zichtbaar ", game.me().human.gun.is_visible_in_tree(), " grond ", Island.height(game.me().position.x, game.me().position.z), " breedte ", Island.widths[6]); await snap("schieten")
			game.controls.pilot = Callable()
		"drift":  # drift:s
			at(float(q[1]))
			game.camper.vel = game.camper.forward() * 21.0
			game.controls.pilot = func() -> void:
				game.controls.move = Vector2(1, 1); game.controls.hand_brake = true
			await run(0.75); await snap("drift")
			game.controls.pilot = Callable()
		"spullen":  # spullen:soort:n  bij het n-de voorwerp van die soort, en er dan doorheen
			play()
			var l := game.props.items.filter(func(i: Props.Item) -> bool: return i.kind == int(q[1]))
			var it: Props.Item = l[int(q[2])]
			var best := 0
			for k in Island.roads[0].to: if Island.pts[k].distance_squared_to(it.home) < Island.pts[best].distance_squared_to(it.home): best = k
			at(best * 4.0 - 26.0)
			await run(1.0); await snap("spullen")
			var d := Island.ring_dir(best * 4.0)
			game.camper.place(it.home - d * 9.0, d); game.camper.vel = d * 17.0
			game.controls.pilot = func() -> void: game.controls.move = Vector2(0, 1)
			await run(0.85); await snap("erdoor")
			game.controls.pilot = Callable()
		"zoom":  # zoom:s:soort:afstand
			at(float(q[1]))
			game.spawn(q[2], game.camper.position + game.camper.forward() * float(q[3]))
			game.controls.pilot = func() -> void:
				game.controls.zoom = true
				if game.beasts.size():
					var t: Vector3 = game.beasts[0].center() - game.camera.position
					game.cam_yaw = lerp_angle(game.cam_yaw, atan2(-t.x, -t.z), 0.2)
					game.cam_pitch = lerpf(game.cam_pitch, asin(t.normalized().y), 0.2)
			await run(0.8); await snap("zoom"); game.controls.zoom = false
			game.controls.pilot = Callable()
		"grond":  # grond:s  te voet naast de weg
			at(float(q[1]))
			game.camper.position += game.camper.right() * -9.0
			game._leave()
			for w: Walker in game.walkers.values(): w.position += game.camper.right() * -11.0; w.position.y = Island.ground(w.position.x, w.position.z)
			await run(0.2)
			game.cam_yaw = game.camper.yaw + 0.7; game.cam_pitch = -0.28
			await run(0.8); await snap("grond")
			game.me().position = game.camper.position + game.camper.right() * -1.8; game.cam_yaw = game.camper.yaw + 1.6; game.cam_pitch = -0.1
			await run(0.6); await snap("naast")
			game._enter()
		"rijden":
			at(float(q[1]))
			game.controls.pilot = func() -> void: game.controls.move = Vector2(0, 1)
			await run(1.6); await snap("rijden")
			game.controls.pilot = Callable()
		"beest":  # beest:s:soort:afstand[:groot]
			at(float(q[1]))
			var f := game.camper.position + game.camper.forward() * float(q[3])
			for i in 3 if q[2] in ["tibicena", "hagedis"] else 1:
				game.spawn(q[2], f + game.camper.right() * (i * 3.0 - 3.0), "", Color.WHITE, float(q[4]) if q.size() > 4 else 1.0)
			game.controls.pilot = func() -> void:
				game.controls.fire = true
				if game.beasts.size():
					var t: Vector3 = game.beasts[0].center() - game.camera.position
					game.cam_yaw = lerp_angle(game.cam_yaw, atan2(-t.x, -t.z), 0.1)
					game.cam_pitch = lerpf(game.cam_pitch, asin(t.normalized().y), 0.1)
			await run(0.9); await snap(q[2]); await run(0.8); await snap(q[2] + "2")
			game.controls.pilot = Callable()
		"draak":  # draak:s
			at(float(q[1]))
			var d := game.spawn("draak", game.camper.position + game.camper.forward() * 70.0)
			for k in 1400:
				var t: Vector3 = d.center() - game.camera.position
				game._cam_idle = 0.0
				game.cam_yaw = lerp_angle(game.cam_yaw, atan2(-t.x, -t.z), 0.3)
				game.cam_pitch = lerpf(game.cam_pitch, clampf(asin(t.normalized().y) - 0.12, -1, 0.8), 0.3)
				await run(0.02)
				if (d._breath and d._breath.emitting and t.length() < 45.0): break
			await run(0.25); await snap("draak")
		"plek":  # plek:sleutel[:afstand]
			var p := Island.place(q[1])
			play()
			if not game.driving: game._enter()
			var r := {}
			for k in Island.pts.size():
				var l := Vector2(Island.pts[k].x - p.x, Island.pts[k].z - p.z).length()
				if r.is_empty() or absf(l - (float(q[2]) if q.size() > 2 else 30.0)) < r.l:
					r = {"l": absf(l - (float(q[2]) if q.size() > 2 else 30.0)), "i": k}
			at(game.furthest)
			game.camper.place(Island.pts[r.i], Island.tangent(r.i))
			var side: Vector3 = Vector3(p.x, 0, p.z) - Vector3(Island.pts[r.i].x, 0, Island.pts[r.i].z)
			game._cam_idle = 0.0
			game.cam_yaw = atan2(-side.x, -side.z)
			for k in 4: game.world.update(Island.pts[r.i], 0.02, 90.0)
			await run(1.9); await snap(q[1])
		"tanken":
			play()
			if not game.driving: game._enter()
			var st: Dictionary = Island.stations[int(q[1])]
			game.furthest = st.s
			at(maxf(st.s, 0.0))
			var d := Vector3(st.dir[0], 0, st.dir[1])
			game.hud._banner_t = 0.0
			game.camper.place(Vector3(st.x, st.y, st.z), d)
			game.camper.fuel = 20.0
			await run(0.5)
			game.controls.pressed["tank"] = true
			await run(6.5); await snap("tanken")
			for b in game.beasts.duplicate(): b.hurt(9999, Vector3.ZERO)
			game.fuelling = 0.999
			await run(2.5); 
			for b in game.beasts.duplicate(): b.hurt(9999, Vector3.ZERO)
			await run(1.0); await snap("garage")
			game.points = 5000
			game.buy("raket"); game.buy("schild"); game.buy("pantser"); game.buy("ram")
			game.leave_garage()
		"menu":
			play(); game.open_menu(q[1]); await run(0.3); await snap(q[1]); game.close_menu()
		"dood":
			play(); game._die("De camper is gesloopt"); await run(2.0); await snap("dood"); game.retry(); await run(0.5)
		"winst":
			at(16000.0); game._win(); await run(3.0); await snap("winst")
		"raak":
			play(); game.controls.touch = true; await run(0.4); await snap("aanraken"); game.controls.touch = false
