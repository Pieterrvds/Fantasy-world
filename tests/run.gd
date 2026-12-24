extends SceneTree
## Speelt het spel zonder scherm: een testspeler rijdt, schiet, tankt en koopt.
## godot --headless --fixed-fps 60 -s tests/run.gd -- van tot [zaad]    (meters langs de ringweg; tot 0 = tot het einde)

const DT := 1.0 / 30.0
var game: Game
var goal_s := 0.0
var stopping := false
var wait := 0.0
var log_ := {"dood": 0, "terug": 0, "tank": 0}
var stuck := 0.0
var weak := false
var low := 1.0
var offroad := 0.0
var fails: Array[String] = []

func _initialize() -> void:
	_go.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		fails.append(what)
		print("FOUT: ", what)

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	weak = a.size() > 3
	var from := float(a[0]); goal_s = float(a[1])
	seed(int(a[2]) if a.size() > 2 else 1)
	DirAccess.remove_absolute(Game.SAVE)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.rng.seed = int(a[2]) if a.size() > 2 else 1
	game.sound.play("click")
	step(0.5)
	game.start("pieter")
	step(1.0)
	game.hud._lines.clear(); game.begin_play()
	check(game.phase == Game.PLAY, "spel start niet")
	# Te voet naar de camper en instappen.
	var t := 0.0
	# Tegen de camper aan lopen: je mag er niet doorheen.
	var nearest := 99.0
	while t < 9.0:
		var d := game.camper.position - game.me().position
		nearest = minf(nearest, d.length())
		game.cam_yaw = atan2(-d.x, -d.z)
		game.controls.pilot = func() -> void: game.controls.move = Vector2(0, 1)
		step(DT); t += DT
	check(nearest > 1.2 and nearest < 5.0, "camper niet bereikt of erdoorheen gelopen: %.1f m" % nearest)
	t = 0.0
	while not game.driving and t < 20.0:
		var d := game.camper.position - game.me().position
		game.cam_yaw = atan2(-d.x, -d.z)
		game.controls.pilot = func() -> void: game.controls.move = Vector2(0, 1)
		game.controls.pressed["act"] = true
		step(DT); t += DT
	check(game.driving, "instappen lukt niet")
	if from > 0.0:
		var p := Island.ring_point(from)
		game.furthest = from; game.ring_s = from
		game.camper.place(p, Island.ring_dir(from))
		# Wie later instapt heeft onderweg al iets gekocht.
		var lvl := int(from / 3500.0)
		for k: String in game.upgrades: game.upgrades[k] = mini(5, game.upgrades[k] + lvl - (1 if k in ["raket", "tank"] else 0)) if lvl > 0 else game.upgrades[k]
		game._apply_upgrades(); game.camper.hp = game.camper.max_hp
		game._checkpoint()
	game.controls.pilot = _drive
	var ms := Time.get_ticks_msec()
	var last := 0.0
	while game.elapsed < 2400.0:
		step(DT)
		low = minf(low, game.camper.hp / game.camper.max_hp)
		if game.phase == Game.WON:
			break
		if game.phase == Game.DEAD:
			log_.dood += 1
			print("  dood op ", int(game.ring_s), " m na ", int(game.elapsed), " s; hp max ", game.camper.max_hp, " wezens ", game.beasts.map(func(b: Beast) -> String: return b.label))
			if log_.dood > 6: break
			game.retry()
		if game.phase == Game.MENU:
			_shop()
		if goal_s > 0.0 and game.furthest > goal_s: break
		if game.elapsed - last > 90.0:
			last = game.elapsed
			var c := game.camper
			print("  %4d s  %5d m  hp %d/%d  benzine %d  punten %d  beesten %d  uur %.1f" % [game.elapsed, game.furthest, c.hp, c.max_hp, c.fuel, game.points, game.beasts.size(), game.world.sky.hour])
	var done := game.phase == Game.WON if goal_s <= 0.0 else game.furthest > goal_s
	check(done, "doel niet gehaald, stand %d m" % game.furthest)
	print("KLAAR %s-%s: %s  %d s speltijd, %d ms, %d m, dood %d, teruggezet %d, getankt %d, gedood %d, verdiend %d, stempels %d, laagste stand %d%%, gewonnen %s" % [a[0], a[1], "goed" if fails.is_empty() else "FOUT", game.elapsed, Time.get_ticks_msec() - ms, game.furthest, log_.dood, log_.terug, log_.tank, game.kills, game.earned, game.stamps.size(), low * 100, str(game.cleared.keys())])
	quit(0 if fails.is_empty() else 1)

func step(sec: float) -> void:
	for i in maxi(1, int(sec / DT)):
		game._process(DT)

func _shop() -> void:
	log_.tank += 1
	var name_: String = game.station.get("name", "Vecindario")
	if not game.quizzed.has(name_):
		game.hud._answer(name_, Story.STATIONS[name_].good)
	for k: String in ["dakkanon", "pantser", "schild", "ram", "raket", "dakkanon", "motor", "tank", "pantser"]:
		game.buy(k)
	game.leave_garage()

func _drive() -> void:
	var c := game.controls
	var g := game
	c.move = Vector2.ZERO
	var foe := g._nearest_beast(g.focus(), 95.0)
	c.fire = false
	if foe:
		var to := foe.center() - g.camera.position
		g._cam_idle = 0.0
		g.cam_yaw = lerp_angle(g.cam_yaw, atan2(-to.x, -to.z), 0.25)
		g.cam_pitch = lerpf(g.cam_pitch, clampf(asin(to.normalized().y), -1.0, 0.85), 0.25)
		c.fire = g._aim_beast != null and not g.jammed()
		if weak:  # een beginner: mikt vaak mis
			c.fire = c.fire and randf() < 0.22
			g.cam_yaw += randf_range(-0.05, 0.05)
		if g.upgrades.raket > 0 and g.rocket_ready() >= 1.0 and foe.position.distance_to(g.focus()) > 15.0 and g._aim_beast:
			c.pressed["rocket"] = true
	if not g.driving:
		if g.phase == Game.PLAY: g._enter()
		return
	if g.fuelling >= 0.0:
		return
	var cam := g.camper
	var s := g.ring_s
	var target := Vector3.ZERO
	var want := 24.0
	# Tanken als het nodig is of als de camper beschadigd is.
	var st: Dictionary = {}
	for q: Dictionary in Island.stations:
		if q.s > 0.0 and absf(q.s - s) < 60.0 and not g.fuelled.has(q.name) and (cam.fuel < cam.tank * 0.62 or cam.hp < cam.max_hp * 0.55):
			st = q
	if not st.is_empty():
		target = Vector3(st.x, 0, st.z)
		var d := Vector2(target.x - cam.position.x, target.z - cam.position.z).length()
		want = clampf(d * 0.35, 0.0, 14.0)
		if d < 24.0:
			c.hand_brake = true
			c.pressed["tank"] = true
			return
	elif g.furthest > Island.ring_len - 60.0:
		var p := Island.place("santaana")
		var r := g.route(100.0)
		target = r[mini(4, r.size() - 1)]
		want = 0.0 if cam.position.distance_to(Vector3(p.x, cam.position.y, p.z)) < 45.0 else 15.0
	else:
		var ahead := 9.0 + absf(cam.speed()) * 0.75
		target = Island.ring_point(minf(s + ahead, Island.ring_len - 1.0))
		var d0 := Island.ring_dir(s)
		var d1 := Island.ring_dir(minf(s + ahead * 1.9, Island.ring_len - 1.0))
		want = clampf(30.0 - acos(clampf(d0.dot(d1), -1, 1)) * 26.0, 8.0, 27.0)
		target += Vector3(-d1.z, 0, d1.x) * 2.0
		if g.running.size() > 0:
			want = minf(want, 16.0)
			for b in g.beasts:
				if b.boss and b.alive() and b.position.distance_to(cam.position) < 120.0: want = 3.0
	var to := target - cam.position
	var err := angle_difference(cam.yaw, atan2(-to.x, -to.z))
	c.move.x = clampf(-err * 2.6, -1, 1)
	var v := cam.speed()
	c.move.y = 1.0 if v < want - 1.0 else (-1.0 if v > want + 3.0 else 0.0)
	if absf(v) < 0.8 and want > 4.0:
		stuck += DT
		if stuck > 4.0:
			stuck = 0.0
			log_.terug += 1
			print("  vast op ", int(s), " m  ", cam.position, " benzine ", int(cam.fuel))
			c.pressed["reset"] = true
	else:
		stuck = 0.0
