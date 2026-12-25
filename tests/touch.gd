extends SceneTree
## Speelt alleen met vingers op het scherm: lopen, instappen, rijden, turbo, vuren, zoomen, tanken, menu's.
## godot --headless --path . -s tests/touch.gd

const DT := 1.0 / 30.0
var game: Game
var fails := 0

func _initialize() -> void:
	_go.call_deferred()

func check(ok: bool, what: String) -> void:
	print("goed: " if ok else "FOUT: ", what)
	if not ok:
		fails += 1

func step(sec: float, until := Callable()) -> void:
	for i in maxi(1, int(sec / DT)):
		game._process(DT)
		await process_frame
		if until.is_valid() and until.call():
			return

func finger(id: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = id
	e.position = game.controls.get_viewport_transform() * p
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func slide(id: int, from: Vector2, to: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = id
	var t := game.controls.get_viewport_transform()
	e.position = t * to
	e.relative = t.basis_xform(to - from)
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func button(key: String) -> Vector2:
	if not game.controls._buttons.has(key):
		check(false, "knop %s staat niet op het scherm" % key)
		return Vector2(-99, -99)
	return game.controls._buttons[key][0]

func tap(key: String) -> void:
	var p := button(key)
	finger(5, p, true)
	await step(0.07)
	finger(5, p, false)
	await step(0.1)

func _go() -> void:
	DirAccess.remove_absolute(Game.SAVE)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	await step(1.5)
	game.start("hilke")
	await step(0.5)
	finger(0, Vector2(600, 300), true)
	finger(0, Vector2(600, 300), false)
	check(game.controls.touch, "aanraakscherm herkend")
	game.hud._lines.clear()
	game.begin_play()
	game.cam_yaw = atan2(game.me().position.x - game.camper.position.x, game.me().position.z - game.camper.position.z)
	await step(0.2)
	var c := game.controls
	var home := Vector2(150, c.size.y - 150)
	finger(0, home, true)
	slide(0, home, home + Vector2(0, -78))
	var from := game.me().position
	await step(8.0, func() -> bool: return c._buttons.has("act"))
	check(game.me().position.distance_to(from) > 2.0, "lopen met de stuurknop")
	finger(0, home, false)
	await step(0.3)
	check(c.move == Vector2.ZERO, "loslaten stopt")
	await tap("act")
	check(game.driving, "instappen")
	# Rijden: gas met links, turbo en vuur met rechts, allemaal tegelijk.
	game.camper.place(Island.ring_point(900.0), Island.ring_dir(900.0))
	finger(0, home, true)
	slide(0, home, home + Vector2(0, -78))
	await step(2.0)
	var v := game.camper.speed()
	check(v > 5.0, "gas geven, %.0f km/u" % (v * 3.6))
	finger(1, button("turbo"), true)
	await step(0.5)
	check(game.camper.turbo, "turbo")
	finger(1, button("turbo"), false)
	var b := game.spawn("hagedis", game.camper.position + game.camper.forward() * 40.0 + game.camper.right() * 14.0)
	var hp := b.hp
	await step(0.1)
	finger(2, button("fire"), true)
	await step(3.0, func() -> bool: return b.hp < hp)
	check(b.hp < hp, "VUUR vasthouden volgt en raakt een beest")
	finger(2, button("fire"), false)
	for q in game.beasts.duplicate():
		q.hurt(99999.0, Vector3.ZERO)
	await tap("zoom")
	check(c.zoom, "zoom aan")
	await tap("zoom")
	check(not c.zoom, "zoom uit")
	var yaw := game.cam_yaw
	finger(3, Vector2(800, 300), true)
	slide(3, Vector2(800, 300), Vector2(950, 300))
	await step(0.1)
	check(absf(wrapf(game.cam_yaw - yaw, -PI, PI)) > 0.3, "rondkijken met rechts")
	finger(3, Vector2(950, 300), false)
	# Menu openen met de duim nog op het gas: die moet daarna gewoon verder werken.
	await tap("map")
	check(game.phase == Game.MENU and game.hud.menu == "map", "kaart")
	game.close_menu()
	await step(0.1)
	slide(0, home + Vector2(0, -78), home)
	slide(0, home, home + Vector2(0, -78))
	await step(0.2)
	check(c.move.y > 0.5, "duim blijft werken na een menu")
	finger(0, home, false)
	# Tanken
	var st: Dictionary = Island.stations[0]
	game.camper.place(Vector3(st.x, st.y, st.z), Vector3(st.dir[0], 0, st.dir[1]))
	game.camper.fuel = 20.0
	await step(0.5)
	await tap("tank")
	check(game.fuelling >= 0.0, "tanken")
	await tap("pause")
	check(game.hud.menu == "pause", "pauze")
	print("KLAAR aanraken: ", "goed" if fails == 0 else "%d FOUT" % fails)
	quit(1 if fails else 0)
