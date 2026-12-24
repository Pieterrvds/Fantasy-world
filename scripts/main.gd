class_name Game
extends Node3D
## Het spelverloop: aankomst, rijden, vechten, tanken, de garage en het einde.

enum { TITLE, INTRO, PLAY, MENU, DEAD, WON }

const SAVE := "user://fantasy_world.json"
const GRAVITY := 20.0

var world := World.new()
var fx := Fx.new()
var controls := Controls.new()
var hud := Hud.new()
var sound := Sound.new()
var camera := Camera3D.new()

var phase := TITLE
var active := "pieter"
var walkers := {}
var camper := Camper.new()
var driving := false
var beasts: Array[Beast] = []
var points := 0
var earned := 0
var kills := 0
var upgrades := {"geweer": 0, "dakkanon": 1, "raket": 0, "schild": 0, "pantser": 0, "ram": 0, "motor": 0, "tank": 0}
var stamps := {}      # bezochte plekken
var cleared := {}     # gewonnen gebeurtenissen
var fuelled := {}     # tankstations die al hielpen
var quizzed := {}
var running := {}     # gebeurtenis: sleutel -> {left, boss}
var furthest := 0.0   # verste punt op de ringweg
var ring_s := 0.0
var elapsed := 0.0
var station: Dictionary = {}
var fuelling := -1.0  # voortgang van 0 tot 1, of -1
var checkpoint := {}

var cam_yaw := 0.0
var cam_pitch := -0.12
var _cam_pos := Vector3.ZERO
var _cam_idle := 9.0
var _cam_dist := 8.0
var _shake := 0.0
var _heat := 0.0
var _jammed := false
var _gun_cool := 0.0
var _rocket_cool := 0.0
var _rockets: Array = []
var _rocks: Array = []
var _spawn_in := 12.0
var _wave_in := 0.0
var _combo := 0
var _combo_left := 0.0
var _aim_point := Vector3.ZERO
var _aim_beast: Beast
var _wheel_dust: CPUParticles3D
var _engine_smoke: CPUParticles3D
var _rock_mesh: ArrayMesh
var _rocket_mesh: ArrayMesh
var _intro_t := 0.0
var _heal_t := 0.0
var _stuck := 0.0
var _final_dragon := false
var _place_check := 0.0
var _gems := {}
var _from_ring := {}  # afstand van elke plek tot de ringweg
var _ram_cool := {}
var _low_fuel_said := false
var _lift := 0.0
var _slow := 0.0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	add_child(world)
	add_child(fx)
	add_child(sound)
	camera.fov = 66
	camera.near = 0.15
	camera.far = 9000
	add_child(camera)
	camera.make_current()
	camper.world = world
	add_child(camper)
	camper.hit.connect(_camper_hit)
	camper.scraped.connect(func(p: Vector3) -> void:
		if rng.randf() < 0.3:
			fx.burst("spark", p, Vector3.UP)
			sound.play("scrape", -10.0))
	camper.landed.connect(func(f: float) -> void:
		_shake = maxf(_shake, f * 0.03)
		sound.play("thud", -6.0)
		if f > 11.0:
			_hurt_camper((f - 11.0) * 2.2))
	for w: String in ["pieter", "hylke"]:
		var n := Walker.new().setup(w)
		n.world = world
		walkers[w] = n
		add_child(n)
	var layer := CanvasLayer.new()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	hud.game = self
	layer.add_child(hud)
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(controls)
	hud.controls = controls
	_wheel_dust = fx.stream("wheel")
	_engine_smoke = fx.stream("engine")
	_rock_mesh = world.landmarks.crag([Vector2(0.3, -0.9), Vector2(0.9, -0.4), Vector2(1.0, 0.2), Vector2(0.6, 0.8), Vector2(0.2, 0.95)], 5, 0.2, Color(0.4, 0.33, 0.27), 12, 8)
	var k := MeshKit.new()
	k.tube([Vector3(0, 0, -0.45), Vector3(0, 0, -0.25), Vector3(0, 0, 0.4)], [0.01, 0.09, 0.09], 10, Color(0.6, 0.2, 0.08))
	_rocket_mesh = k.mesh(world.landmarks.solid)
	_reset_positions()
	world.sky.hour = 18.0
	hud.show_title(FileAccess.file_exists(SAVE))
	sound.music(0.0)


	for q: Dictionary in Island.places:
		var d := INF
		for i in range(Island.roads[0].from, Island.roads[0].to, 3):
			d = minf(d, Vector2(Island.pts[i].x - q.x, Island.pts[i].z - q.z).length())
		_from_ring[q.key] = d


func _reset_positions() -> void:
	var p := Island.ring_point(26.0)
	var d := Island.ring_dir(26.0)
	var side := Vector3(-d.z, 0, d.x)
	camper.place(p + side * 2.6, d)
	var hall := world.landmarks.plane.position
	var towards := signf((hall - p).dot(side))
	for i in 2:
		var w: Walker = walkers[["pieter", "hylke"][i]]
		w.position = p + side * towards * (6.9 + i * 1.5) + d * (-8.5 - i * 0.9)
		w.position.y = Island.ground(w.position.x, w.position.z, p.y)
		var t := camper.position - w.position
		w.yaw = atan2(-t.x, -t.z)
		w.rotation.y = w.yaw
		w.hp = 100.0
		w.down = 0.0


# --- starten en bewaren

func start(who: String) -> void:
	active = who
	phase = INTRO
	_intro_t = 0.0
	hud.clear_menu()
	hud.intro(who)


func begin_play() -> void:
	if phase != INTRO:
		return
	phase = PLAY
	hud.end_intro()
	controls.enabled = true
	controls.capture(true)
	var w := me()
	cam_yaw = w.yaw
	_visit("luchthaven")
	hud.goal("Stap in de camper en rijd rond het eiland naar Las Palmas")
	_checkpoint()


func resume_saved() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if d is Dictionary and d.has("s"):
		checkpoint = d
		phase = PLAY
		hud.clear_menu()
		retry(false)


func _checkpoint() -> void:
	checkpoint = {"x": camper.position.x, "y": camper.position.y, "z": camper.position.z, "yaw": camper.yaw, "s": furthest, "points": points, "earned": earned, "kills": kills,
		"up": upgrades.duplicate(), "stamps": stamps.duplicate(), "cleared": cleared.duplicate(), "fuelled": fuelled.duplicate(), "quizzed": quizzed.duplicate(),
		"hour": world.sky.hour, "active": active, "elapsed": elapsed, "fuel": camper.fuel}
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(checkpoint))


## Opnieuw vanaf de laatste tankbeurt. Doodgaan kost een kwart van je punten.
func retry(penalty := true) -> void:
	var c := checkpoint
	for b in beasts:
		b.queue_free()
	beasts.clear()
	for l: Array in [_rockets, _rocks]:
		for r: Array in l:
			r[0].queue_free()
		l.clear()
	running.clear()
	fuelling = -1.0
	_final_dragon = false
	world.landmarks.dogs.show()
	points = int(c.points * (0.75 if penalty else 1.0))
	earned = int(c.earned)
	kills = int(c.kills)
	for k: String in c.up:
		upgrades[k] = int(c.up[k])
	stamps = c.stamps.duplicate()
	cleared = c.cleared.duplicate()
	fuelled = c.fuelled.duplicate()
	quizzed = c.quizzed.duplicate()
	furthest = c.s
	elapsed = c.elapsed
	active = c.active
	world.sky.hour = c.hour
	_apply_upgrades()
	camper.hp = camper.max_hp
	camper.shield = camper.max_shield
	camper.fuel = maxf(c.fuel, camper.tank * 0.5)
	camper.place(Vector3(c.x, c.y, c.z), Vector3(-sin(c.yaw), 0, -cos(c.yaw)))
	for w: String in walkers:
		walkers[w].hp = 100.0
		walkers[w].down = 0.0
	phase = PLAY
	_spawn_in = 14.0
	_enter()
	controls.enabled = true
	controls.release()
	controls.capture(true)
	hud.clear_menu()
	_cam_pos = camper.position - camper.forward() * 9.0 + Vector3(0, 4, 0)
	cam_yaw = camper.yaw


func _apply_upgrades() -> void:
	var old := camper.max_hp
	camper.max_hp = 100.0 + upgrades.pantser * 28.0
	camper.hp += maxf(0.0, camper.max_hp - old)
	camper.max_shield = upgrades.schild * 26.0
	camper.shield = maxf(camper.shield, 0.0)
	camper.power = 1.0 + upgrades.motor * 0.35
	camper.tank = 100.0 + upgrades.tank * 30.0
	camper.fit(upgrades)


func buy(key: String) -> bool:
	var l: int = upgrades[key]
	var c := Story.cost(key, l if key != "dakkanon" else l - 1)
	if l >= Story.MAX_LEVEL or points < c:
		sound.play("deny", -8.0)
		return false
	points -= c
	upgrades[key] = l + 1
	_apply_upgrades()
	if key == "schild":
		camper.shield = camper.max_shield
	if key == "tank":
		camper.fuel = camper.tank
	sound.play("upgrade", -4.0)
	return true


func me() -> Walker:
	return walkers[active]


func mate() -> Walker:
	return walkers["hylke" if active == "pieter" else "pieter"]


func _name(who: String) -> String:
	return who.capitalize()


# --- hoofdlus

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	controls.read()
	match phase:
		TITLE:
			_title_cam(delta)
		INTRO:
			_intro_cam(delta)
			if controls.take("act") or controls.take("ok") or controls.take("jump"):
				hud.skip_intro()
		PLAY:
			if controls.take("pause"):
				open_menu("pause")
			elif controls.take("map"):
				open_menu("map")
			elif controls.take("log"):
				open_menu("log")
			else:
				_play(delta)
		MENU:
			for q: String in ["pause", "map", "log", "act"]:
				if controls.take(q) and hud.menu != "garage" and hud.menu != "quiz":
					close_menu()
					break
		DEAD, WON:
			_orbit_cam(delta)
			for b in beasts:
				b.step(delta, [])
				b.animate(delta)
	controls.pressed.clear()
	var eye := camera.position
	world.update(eye, delta, 1.0 if phase == PLAY else 3.0)
	camper.animate(delta, world.sky.night())
	hud.refresh(delta)
	_music(delta)


func open_menu(what: String) -> void:
	phase = MENU
	controls.enabled = false
	controls.release()
	controls.capture(false)
	hud.open(what)


func close_menu() -> void:
	hud.clear_menu()
	phase = PLAY
	controls.enabled = true
	controls.capture(true)


func _play(delta: float) -> void:
	elapsed += delta
	controls.driving = driving
	controls.show_rocket = upgrades.raket > 0 and driving
	if controls.take("swap"):
		_swap()
	_look(delta)
	if driving:
		_drive(delta)
	else:
		_walk(delta)
	_aim()
	_shoot(delta)
	_step_beasts(delta)
	_projectiles(delta)
	_stations(delta)
	_places(delta)
	_ambient(delta)
	_survive(delta)
	_camera(delta)
	_clock(delta)
	sound.engine(driving, absf(camper.speed()), camper.throttle, camper.fuel > 0.0)


func _clock(delta: float) -> void:
	# De tijd volgt de reis: zonsondergang in het zuiden, nacht in het westen, zonsopgang in Las Palmas.
	var p := furthest / Island.ring_len
	var goal := 17.4
	var keys := [[0.0, 17.4], [0.24, 18.7], [0.42, 19.6], [0.52, 20.6], [0.80, 28.6], [0.95, 30.3], [1.0, 30.9]]
	for i in keys.size() - 1:
		if p >= keys[i][0]:
			goal = lerpf(keys[i][1], keys[i + 1][1], clampf((p - keys[i][0]) / (keys[i + 1][0] - keys[i][0]), 0.0, 1.0))
	var now := world.sky.hour
	if now < 12.0:
		now += 24.0
	if goal > now:
		world.sky.hour = now + minf(goal - now, delta * 0.03)
	var danger := false
	for b in beasts:
		if b.alive() and (b.kind == "draak" or b.boss) and b.position.distance_to(focus()) < 260.0:
			danger = true
	world.sky.menace = 1.0 if danger else 0.0


## De route vooruit: eerst de ringweg, daarna van Las Palmas naar het plein.
func route(length: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var last: int = Island.roads[0].to
	var i := int(ring_s / 4.0)
	if furthest < Island.ring_len - 420.0 or ring_s < Island.ring_len * 0.5:
		for k in range(i, mini(i + int(length / 4.0), last)):
			out.append(Island.pts[k])
		if i + int(length / 4.0) <= last:
			return out
	var north: Dictionary = Island.roads[1]
	var goal := Island.place("santaana")
	var f := focus()
	var near := -1
	var end_ := -1
	var a := INF
	var b := INF
	for k in range(north.from, north.to):
		var q := Island.pts[k]
		var d := Vector2(q.x - f.x, q.z - f.z).length()
		var e := Vector2(q.x - goal.x, q.z - goal.z).length()
		if d < a:
			a = d
			near = k
		if e < b:
			b = e
			end_ = k
	if a > 60.0:
		near = north.to - 1
	for k in range(near, end_, -1 if near > end_ else 1):
		out.append(Island.pts[k])
	out.append(Vector3(goal.x, goal.y, goal.z))
	return out


func focus() -> Vector3:
	return camper.position if driving else me().position


# --- camera

func _title_cam(delta: float) -> void:
	_intro_t += delta
	var shots := [["balcon", 105.0, 28.0, 210.0], ["nublo", 95.0, 26.0, 30.0], ["azulejos", 62.0, 14.0, 330.0], ["faro", 80.0, 14.0, 60.0]]
	var i := int(_intro_t / 14.0) % shots.size()
	var f := fmod(_intro_t, 14.0) / 14.0
	var s: Array = shots[i]
	var p := Island.place(s[0])
	var c := Vector3(p.x, Island.height(p.x, p.z) + 14.0, p.z)
	var a := deg_to_rad(s[3]) + f * 0.35
	var e: Vector3 = c + Vector3(sin(a), 0, cos(a)) * s[1]
	e.y = maxf(maxf(Island.height(e.x, e.z), 0.0) + 4.0, c.y + s[2] - 14.0)
	camera.look_at_from_position(e, c)
	hud.fade_to(1.0 - minf(1.0, minf(f, 1.0 - f) * 9.0))
	world.sky.hour = 18.35


func _intro_cam(delta: float) -> void:
	_intro_t += delta
	var pl := world.landmarks.plane
	if hud.intro_step == 0:
		var a := 0.6 + _intro_t * 0.05
		var c := pl.position + Vector3(0, 4, 0)
		var e := c + pl.basis * Vector3(sin(a) * 30.0, 4.0, -cos(a) * 30.0)
		e.y = maxf(e.y, Island.height(e.x, e.z) + 2.0)
		camera.look_at_from_position(e, c)
	else:
		var m: Vector3 = (walkers.pieter.position + walkers.hylke.position) * 0.5
		var out: Vector3 = (m - camper.position).normalized()
		var side := out.cross(Vector3.UP)
		var e: Vector3 = m + out * -3.1 + side * (1.1 - _intro_t * 0.03) + Vector3(0, 1.62, 0)
		var look := m + Vector3(0, 1.38, 0)
		if hud.intro_step >= 2:
			e = camper.position + camper.forward() * 7.5 + out * 4.5 + Vector3(0, 1.8, 0)
			look = camper.position + Vector3(0, 1.2, 0)
		camera.look_at_from_position(e, look)
	for w: Walker in walkers.values():
		w.animate(delta)
	world.sky.hour = 17.4


func _orbit_cam(delta: float) -> void:
	_intro_t += delta
	var c := focus() + Vector3(0, 1.4, 0)
	var a := cam_yaw + _intro_t * 0.12
	var e := c + Vector3(sin(a) * 11.0, 4.0, cos(a) * 11.0)
	e.y = maxf(e.y, Island.height(e.x, e.z) + 1.0)
	camera.position = camera.position.lerp(e, minf(1.0, delta * 1.5))
	camera.look_at(c)


func _look(delta: float) -> void:
	var l := controls.look
	controls.look = Vector2.ZERO
	if l.length() > 0.0005:
		_cam_idle = 0.0
	else:
		_cam_idle += delta
	cam_yaw = wrapf(cam_yaw - l.x, -PI, PI)
	cam_pitch = clampf(cam_pitch - l.y, -1.0, 0.85)
	if driving and _cam_idle > (2.2 if not controls.fire else 9.0) and absf(camper.speed()) > 3.0 and fuelling < 0.0:
		var back := camper.yaw if camper.speed() > -1.0 else camper.yaw + PI
		cam_yaw = lerp_angle(cam_yaw, back, minf(1.0, delta * 2.4))
		var fw := -camper.basis.z
		cam_pitch = lerpf(cam_pitch, clampf(asin(clampf(fw.y, -1, 1)) * 0.7 - 0.13, -0.6, 0.5), minf(1.0, delta * 2.0))


func _camera(delta: float) -> void:
	var b := Basis.from_euler(Vector3(cam_pitch, cam_yaw, 0))
	# Omhoog kijken draait de blik, maar de camera zakt niet achter de camper weg.
	var arm := Basis.from_euler(Vector3(minf(cam_pitch, -0.02 if driving else 0.2), cam_yaw, 0))
	var pivot: Vector3
	var want: Vector3
	if driving:
		var sp := absf(camper.speed())
		pivot = camper.position + Vector3(0, 3.1, 0)
		_cam_dist = lerpf(_cam_dist, 9.4 + sp * 0.07, minf(1.0, delta * 3.0))
		want = pivot + arm * Vector3(0, 0.35 + maxf(0.0, cam_pitch) * 1.5, _cam_dist)
		camera.fov = lerpf(camera.fov, 64.0 + sp * 0.45, minf(1.0, delta * 3.0))
	else:
		var w := me()
		pivot = w.position + Vector3(0, 1.62, 0)
		var close := 1.0 if controls.fire or w.human.aim > 0.5 else 0.0
		_cam_dist = lerpf(_cam_dist, lerpf(3.6, 2.5, close), minf(1.0, delta * 7.0))
		want = pivot + arm * Vector3(0.62, 0.12, _cam_dist)
		camera.fov = lerpf(camera.fov, lerpf(66.0, 58.0, close), minf(1.0, delta * 7.0))
	# Niet door de grond of door een gevel.
	var dir := want - pivot
	var len_ := dir.length()
	dir /= len_
	var ok := len_
	var t := 0.6
	while t < len_:
		var q := pivot + dir * t
		var g := maxf(Island.height(q.x, q.z), 0.0)
		if q.y < g + 0.35 or Houses.push_out(q.x, q.z, q.y, 0.25) != Vector2.ZERO:
			ok = maxf(0.6, t - 0.5)
			break
		t += 0.45
	want = pivot + dir * ok
	_cam_pos = want if ok < len_ or _cam_pos.distance_to(want) > 20.0 else _cam_pos.lerp(want, minf(1.0, delta * 22.0))
	_shake = maxf(0.0, _shake - delta * 1.8)
	var j := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0) * minf(_shake, 0.7) * 0.22
	camera.transform = Transform3D(b, _cam_pos + b * j)


# --- rijden en lopen

func _enter() -> void:
	driving = true
	me().hide()
	var m := mate()
	m.show()
	_seat_gunner()
	_cam_dist = 6.0
	sound.play("door", -6.0)
	hud.goal("")


func _seat_gunner() -> void:
	for w: Walker in walkers.values():
		if w.human.get_parent() != w:
			w.human.reparent(w, false)
			w.human.transform = Transform3D.IDENTITY
	# Tijdens het tanken staat de speler zelf aan het kanon en houdt de ander de slang vast.
	var g := me() if fuelling >= 0.0 else mate()
	g.human.reparent(camper.gunner_seat, false)
	g.human.transform = Transform3D.IDENTITY
	g.show()


func _leave() -> void:
	if absf(camper.speed()) > 5.0:
		hud.toast("Rem eerst af voor je uitstapt")
		return
	driving = false
	camper.throttle = 0.0
	var side := camper.right()
	for i in 2:
		var w: Walker = [me(), mate()][i]
		if w.human.get_parent() != w:
			w.human.reparent(w, false)
		w.human.transform = Transform3D.IDENTITY
		w.show()
		if fuelling >= 0.0 and i == 1:
			continue
		w.position = camper.position + side * (2.0 if i == 1 else -2.0) - camper.forward() * 0.4
		w.position.y = Island.ground(w.position.x, w.position.z, camper.position.y + 0.5)
		w.vel = Vector3.ZERO
		w.yaw = cam_yaw
		w.grounded = true
	sound.play("door", -6.0)


func _swap() -> void:
	if not mate().alive() or fuelling >= 0.0:
		return
	active = mate().who
	if driving:
		me().hide()
		_seat_gunner()
	hud.toast("Je speelt nu met " + _name(active))
	sound.play("swap", -10.0)


func _drive(delta: float) -> void:
	var m := controls.move
	camper.throttle = m.y if fuelling < 0.0 else 0.0
	camper.steer = m.x if fuelling < 0.0 else 0.0
	camper.brake = controls.hand_brake or fuelling >= 0.0
	camper.step(delta)
	_ram()
	for w: Walker in walkers.values():
		if fuelling < 0.0 or w == me():
			w.position = camper.position
	var foe := _aim_beast != null
	var g := me() if fuelling >= 0.0 else mate()
	g.human.aim = 1.0
	g.human.pitch = clampf(camper.barrel.rotation.x, -0.4, 0.7)
	g.human.animate(delta)
	camper.aim_at(_aim_point, delta * (1.0 if foe or controls.fire else 0.6))
	if controls.take("act") and fuelling < 0.0:
		_leave()
		return
	if controls.take("reset"):
		_unstick()
	if controls.take("horn"):
		sound.play("horn", -4.0)
	var sp := absf(camper.speed())
	_wheel_dust.emitting = camper.grounded and ((not camper.on_road and sp > 4.0) or (controls.hand_brake and sp > 6.0))
	_wheel_dust.position = camper.position - camper.forward() * 1.9 + Vector3(0, 0.25, 0)
	_wheel_dust.direction = -camper.forward() + Vector3.UP * 0.7
	var hurt := camper.hp / camper.max_hp < 0.35
	_engine_smoke.emitting = hurt
	_engine_smoke.position = camper.position + camper.forward() * 2.5 + Vector3(0, 1.1, 0)
	# Vast of ondersteboven: vanzelf terug op de weg.
	if camper.position.y < -1.3:
		fx.burst("splash", camper.position + Vector3.UP, Vector3.UP, 1.6)
		sound.play("splash")
		_hurt_camper(22.0, true)
		_unstick()
		hud.toast("Een camper is geen boot!")
	if absf(m.y) > 0.5 and sp < 0.7 and fuelling < 0.0 and camper.fuel > 0.0:
		_stuck += delta
		if _stuck > 3.0:
			hud.toast("Vast? Druk op Backspace" if not controls.touch else "Vast? Tik op KAART en dan op 'Terug naar de weg'")
			_stuck = -6.0
	else:
		_stuck = maxf(0.0, _stuck - delta)
	if camper.fuel < camper.tank * 0.2 and fuelling < 0.0 and station.is_empty() and not _low_fuel_said:
		_low_fuel_said = true
		hud.say(mate().who, "De benzine is bijna op! Waar is het volgende tankstation?")
	elif camper.fuel > camper.tank * 0.4:
		_low_fuel_said = false


func _unstick() -> void:
	var best := 0
	var bd := INF
	for i in Island.pts.size():
		var d := Island.pts[i].distance_squared_to(camper.position)
		if d < bd and not Island.bridge[i]:
			bd = d
			best = i
	var t := Island.tangent(best)
	if t.dot(camper.forward()) < 0.0:
		t = -t
	var side := Vector3(-t.z, 0, t.x)
	camper.place(Island.pts[best] + side * Island.widths[best] * 0.22, t)
	cam_yaw = camper.yaw


func _walk(delta: float) -> void:
	var w := me()
	var m := controls.move
	var wish := Basis(Vector3.UP, cam_yaw) * Vector3(m.x, 0, -m.y)
	var aim := controls.fire
	var speed := 6.8 if controls.run and not aim else (3.0 if aim else 4.2)
	w.step(delta, wish, speed, controls.take("jump"))
	w.human.aim = 1.0 if aim else 0.0
	w.human.pitch = clampf(cam_pitch, -0.8, 0.8)
	if aim:
		w.face(delta, cam_yaw, 16.0)
	elif wish.length() > 0.15 and w.alive():
		w.face(delta, atan2(-wish.x, -wish.z))
	w.animate(delta)
	var c := mate()
	if fuelling < 0.0:
		var foe := _nearest_beast(c.position, 38.0)
		c.follow(delta, w.position, w.yaw, foe)
		c.animate(delta)
		if foe and c.alive():
			c.cool -= delta
			if c.cool <= 0.0:
				c.cool = 0.34
				_fire_rifle(c, foe.center() + Vector3(rng.randfn(0, 0.5), rng.randfn(0, 0.4), rng.randfn(0, 0.5)), 0.55)
	for q: Walker in walkers.values():
		var out := keep_from_camper(q.position, 0.35)
		q.position += Vector3(out.x, 0, out.y)
	# De camper blijft gewoon staan.
	camper.throttle = 0.0
	camper.brake = true
	camper.step(delta)
	var d := (w.position - camper.position).length()
	controls.context = "INSTAP" if d < 5.0 else ""
	hud.hint("E  Instappen" if d < 5.0 else "")
	if d < 5.0 and controls.take("act") and w.alive():
		_enter()


func keep_from_camper(p: Vector3, r: float) -> Vector2:
	var l := camper.global_transform.affine_inverse() * p
	var ex := 1.05 + r - absf(l.x)
	var ez := 2.9 + r - absf(l.z)
	if ex <= 0.0 or ez <= 0.0 or absf(l.y) > 3.0 or absf(camper.speed()) > 5.0:
		return Vector2.ZERO
	var o := Vector3(signf(l.x) * ex, 0, 0) if ex < ez else Vector3(0, 0, signf(l.z) * ez)
	o = camper.basis * o
	return Vector2(o.x, o.z)


# --- mikken en schieten

func _aim() -> void:
	var from := camera.position
	var dir := -camera.basis.z
	var best: Beast = null
	var reach := 230.0
	var dist := reach
	for b in beasts:
		if b.alive():
			var r := b.ray(from, dir, reach)
			if r.x < dist:
				dist = r.x
				best = b
	if best == null:
		# Kleine hulp bij het mikken; op een aanraakscherm wat meer.
		var help := 0.085 if controls.touch else 0.030
		for b in beasts:
			if not b.alive():
				continue
			var to := b.center() - from
			var l := to.length()
			var off := to.normalized().angle_to(dir)
			if l < 150.0 and off < help + 0.7 / l:
				help = off
				best = b
				dist = l
				dir = to.normalized()
	_aim_beast = best
	var t := 3.0
	while t < dist:
		var q := from + dir * t
		if q.y < Island.height(q.x, q.z):
			dist = t
			_aim_beast = null
			break
		t += 1.2 + t * 0.02
	_aim_point = from + dir * dist
	hud.on_target = _aim_beast != null


func _shoot(delta: float) -> void:
	_gun_cool -= delta
	_rocket_cool = maxf(0.0, _rocket_cool - delta)
	_heat = maxf(0.0, _heat - delta * (0.24 + upgrades.dakkanon * 0.03))
	if _heat <= 0.25:
		_jammed = false
	if driving and controls.take("rocket"):
		_fire_rocket()
	if not controls.fire or _gun_cool > 0.0:
		return
	if driving:
		if _jammed:
			return
		_gun_cool = 0.085
		_heat += 0.034 - upgrades.dakkanon * 0.0022
		if _heat >= 1.0:
			_jammed = true
			sound.play("steam", -6.0)
			hud.toast("Het dakkanon is oververhit")
		camper.recoil()
		var from := camper.muzzle.global_position
		var to := _aim_point + Vector3(rng.randfn(0, 0.12), rng.randfn(0, 0.12), rng.randfn(0, 0.12))
		fx.tracer(from, to)
		fx.flash(from, Color(1.0, 0.75, 0.35), 2.2, 9.0)
		sound.play("cannon", -9.0, rng.randf_range(0.94, 1.06))
		_shake = maxf(_shake, 0.07)
		_impact(from, to, (9.0 + upgrades.dakkanon * 3.6), 1.6)
	elif me().alive() and me().human.aim > 0.5:
		_gun_cool = 0.17 - upgrades.geweer * 0.012
		_fire_rifle(me(), _aim_point, 1.0)


func _fire_rifle(w: Walker, to: Vector3, share: float) -> void:
	w.human.kick()
	var from := w.muzzle.global_position
	fx.tracer(from, to)
	fx.flash(from, Color(1.0, 0.75, 0.35), 1.4, 6.0)
	sound.play("rifle", -10.0 if share > 0.9 else -16.0, rng.randf_range(0.95, 1.05))
	_impact(from, to, (13.0 + upgrades.geweer * 5.5) * share, 1.0)


func _impact(from: Vector3, to: Vector3, dmg: float, push: float) -> void:
	var dir := (to - from).normalized()
	var reach := from.distance_to(to) + 2.0
	var best := Vector2(INF, 0)
	var who: Beast
	for b in beasts:
		if b.alive():
			var r := b.ray(from, dir, reach)
			if r.x < best.x:
				best = r
				who = b
	if who:
		var at := from + dir * best.x
		fx.burst("blood", at, -dir, 1.0)
		sound.play("hit", -13.0, rng.randf_range(0.9, 1.15))
		hud.marker(best.y > 0.5)
		who.hurt(dmg * (1.9 if best.y > 0.5 else 1.0), from, push)
	elif reach < 200.0:
		fx.burst("dust", to, Vector3.UP, 0.35)


func _fire_rocket() -> void:
	if upgrades.raket < 1:
		return
	if _rocket_cool > 0.0:
		sound.play("deny", -12.0)
		return
	_rocket_cool = 6.0 - upgrades.raket * 0.7
	var n := MeshInstance3D.new()
	n.mesh = _rocket_mesh
	add_child(n)
	n.position = camper.pod_muzzle.global_position
	var trail := fx.stream("trail")
	trail.emitting = true
	var dir := (_aim_point - n.position).normalized()
	_rockets.append([n, dir * 26.0 + camper.vel * 0.6, _aim_beast, 0.0, trail, _aim_point])
	sound.play("rocket", -3.0)
	_shake = maxf(_shake, 0.25)


func throw_rock(b: Beast, from: Vector3, target: Array) -> void:
	var n := MeshInstance3D.new()
	n.mesh = _rock_mesh
	n.material_override = world.landmarks.rock
	add_child(n)
	n.position = from
	n.scale = Vector3.ONE * 1.1 * (1.4 if b.boss else 1.0)
	var to: Vector3 = target[0] + Vector3(0, 1, 0)
	if "vel" in target[2]:
		to += target[2].vel * 0.55
	var d := Vector2(to.x - from.x, to.z - from.z).length()
	var t := clampf(d / 27.0, 0.6, 2.4)
	var v := (to - from) / t
	v.y += GRAVITY * 0.5 * t
	_rocks.append([n, v, b, 0.0, 24.0 * b.power])
	sound.play("throw", -4.0)


func _projectiles(delta: float) -> void:
	for r: Array in _rockets.duplicate():
		var n: Node3D = r[0]
		r[3] += delta
		var v: Vector3 = r[1]
		var goal: Vector3 = r[5]
		if is_instance_valid(r[2]) and r[2] != null and r[2].alive():
			goal = r[2].center()
		var want := (goal - n.position).normalized()
		v = v.lerp(want * 78.0, minf(1.0, delta * 3.2))
		n.position += v * delta
		r[1] = v
		n.basis = Basis.looking_at(v.normalized(), Vector3.UP if absf(v.normalized().y) < 0.95 else Vector3.RIGHT)
		r[4].position = n.position
		var boom: bool = r[3] > 5.0 or n.position.y < Island.height(n.position.x, n.position.z) + 0.2 or n.position.distance_to(goal) < 2.2
		for b in beasts:
			if b.alive() and b.center().distance_to(n.position) < b.info.ball[1] * b.scale_of() + 0.8:
				boom = true
		if boom:
			blast(n.position, 8.0 + upgrades.raket * 0.8, 110.0 + upgrades.raket * 75.0)
			_end_trail(r[4])
			n.queue_free()
			_rockets.erase(r)
	for r: Array in _rocks.duplicate():
		var n: Node3D = r[0]
		r[3] += delta
		r[1] += Vector3.DOWN * GRAVITY * delta
		n.position += r[1] * delta
		n.rotate(Vector3(0.6, 0.2, 0.7).normalized(), delta * 6.0)
		var done := false
		if driving or n.position.distance_to(camper.position) < 3.4:
			var l := camper.global_transform.affine_inverse() * n.position
			if absf(l.x) < 2.0 and absf(l.z) < 3.9 and l.y < 3.2 and l.y > -1.5:
				done = true
				_hurt_camper(r[4])
				camper.vel += r[1] * Vector3(0.12, 0, 0.12)
		if not driving:
			for w: Walker in walkers.values():
				if w.alive() and (w.position + Vector3.UP).distance_to(n.position) < 1.9:
					done = true
					_hurt_walker(w, r[4])
		if n.position.y < Island.ground(n.position.x, n.position.z, n.position.y) + 0.5 or r[3] > 6.0:
			done = true
		if done:
			fx.burst("stone", n.position, Vector3.UP, 1.4)
			fx.burst("dust", n.position, Vector3.UP, 1.8)
			sound.play("thud", -3.0)
			if n.position.distance_to(focus()) < 12.0:
				_shake = maxf(_shake, 0.45)
			n.queue_free()
			_rocks.erase(r)


func _end_trail(p: CPUParticles3D) -> void:
	p.emitting = false
	get_tree().create_timer(1.5, false).timeout.connect(p.queue_free)


func blast(at: Vector3, radius: float, dmg: float) -> void:
	fx.explosion(at, radius / 8.0)
	sound.play("boom", 0.0 if at.distance_to(camera.position) < 60.0 else -8.0)
	_shake = maxf(_shake, clampf(1.0 - at.distance_to(camera.position) / 70.0, 0.0, 0.9))
	for b in beasts.duplicate():
		if b.alive():
			var d: float = b.center().distance_to(at)
			if d < radius + 1.5:
				b.hurt(dmg * clampf(1.25 - d / (radius + 1.5), 0.25, 1.0), at, 13.0)


# --- wezens raken ons, wij raken wezens

func _ram() -> void:
	var inv := camper.global_transform.affine_inverse()
	var v := camper.vel
	for b in beasts:
		if not b.alive() or b.kind == "draak":
			continue
		var l := inv * (b.position + Vector3(0, 0.6, 0))
		var r: float = b.info.ball[1] * b.scale_of() * 0.8
		if absf(l.x) > 1.05 + r or absf(l.z) > 2.95 + r or absf(l.y) > 3.0:
			continue
		var rel := v - b.vel * Vector3(1, 0, 1) * 0.4
		var s := rel.length()
		var now := Time.get_ticks_msec()
		if s < 5.0 or now < _ram_cool.get(b.get_instance_id(), 0):
			continue
		_ram_cool[b.get_instance_id()] = now + 500
		var dmg: float = s * s * 0.34 * (1.0 + upgrades.ram * 0.55)
		var heavy: float = b.info.mass
		var at := camper.position + (b.position - camper.position) * 0.7 + Vector3.UP
		fx.burst("blood", at, v.normalized() + Vector3.UP * 0.5, 1.8)
		fx.burst("dust", at, Vector3.UP, 1.2)
		sound.play("crunch", -2.0, rng.randf_range(0.9, 1.1))
		_shake = maxf(_shake, minf(0.6, 0.15 + heavy * 0.05))
		camper.vel *= maxf(0.25, 1.0 - heavy * 0.045)
		_hurt_camper(heavy * 1.1 * clampf(s / 14.0, 0.3, 1.2) / (1.0 + upgrades.ram * 0.6))
		var had := b.hp
		b.hurt(dmg, camper.position, 0.0)
		if b.hp <= 0.0 and had > 0.0:
			b.vel = v * (0.95 if heavy < 5.0 else 0.35) + Vector3.UP * (6.5 if heavy < 5.0 else 1.5) + camper.right() * signf(l.x) * 3.0
			b._spin = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * 7.0
			hud.score_pop("OVERREDEN", 0)
		else:
			b.vel += v * 0.5


func bite(b: Beast, target: Array, dmg: float) -> void:
	sound.play("bite", -4.0, rng.randf_range(0.9, 1.1))
	if target[2] is Walker:
		_hurt_walker(target[2], dmg)
	else:
		_hurt_camper(dmg)
		fx.burst("spark", b.position + b.forward() * 1.6 + Vector3.UP, -b.forward(), 1.0)
		camper.vel += b.forward() * 0.8


func smash(b: Beast, at: Vector3, r: float, dmg: float) -> void:
	at.y = Island.ground(at.x, at.z, at.y + 1.0)
	fx.burst("stone", at, Vector3.UP, 1.4)
	fx.burst("dust", at, Vector3.UP, 2.6)
	sound.play("boom", -7.0, 1.3)
	_shake = maxf(_shake, clampf(1.0 - at.distance_to(camera.position) / 40.0, 0.0, 0.8))
	if at.distance_to(camper.position) < r + 2.0:
		_hurt_camper(dmg)
		camper.vel += (camper.position - b.position).normalized() * Vector3(6, 0, 6)
	if not driving:
		for w: Walker in walkers.values():
			if w.alive() and w.position.distance_to(at) < r:
				_hurt_walker(w, dmg)
				w.vel.y = 5.0
				w.grounded = false


func burn(_b: Beast, _at: Vector3, dmg: float) -> void:
	if driving or camper.position.distance_to(_at) < 5.0:
		_hurt_camper(dmg, true)
	if not driving:
		for w: Walker in walkers.values():
			if w.alive() and w.position.distance_to(_at) < 4.0:
				_hurt_walker(w, dmg * 1.2)
	_shake = maxf(_shake, 0.16)


func _camper_hit(speed: float) -> void:
	sound.play("crash", -4.0)
	fx.burst("spark", camper.position + camper.forward() * 2.8 + Vector3.UP, Vector3.UP, 1.2)
	_shake = maxf(_shake, speed * 0.03)
	if speed > 7.0:
		_hurt_camper((speed - 7.0) * 1.5)


func _hurt_camper(d: float, quiet := false) -> void:
	if phase != PLAY:
		return
	camper.damage(d)
	if not quiet:
		sound.play("metal", -8.0, rng.randf_range(0.9, 1.1))
	hud.pain(minf(1.0, d / 30.0))
	if camper.hp <= 0.0:
		blast(camper.position + Vector3.UP, 9.0, 60.0)
		_die("De camper is gesloopt")


func _hurt_walker(w: Walker, d: float) -> void:
	if phase != PLAY or not w.alive():
		return
	w.hurt(d)
	if w == me():
		hud.pain(minf(1.0, d / 25.0))
		_shake = maxf(_shake, 0.3)
	if w.hp <= 0.0:
		w.down = 14.0
		sound.play("down", -4.0)
		if not mate().alive() and not me().alive():
			_die("Pieter en Hylke zijn allebei neergegaan")
			return
		hud.toast("%s is neer! Hou vol, over 14 seconden staat %s weer op" % [_name(w.who), _name(w.who)])
		if w == me():
			active = mate().who


func _die(why: String) -> void:
	phase = DEAD
	_intro_t = 0.0
	controls.enabled = false
	controls.release()
	controls.capture(false)
	sound.play("lose", -2.0)
	sound.engine(false, 0, 0, false)
	hud.show_dead(why)


func beast_died(b: Beast) -> void:
	kills += 1
	_combo = _combo + 1 if _combo_left > 0.0 else 1
	_combo_left = 5.0
	var mult := 1.0 + minf(2.0, (_combo - 1) * 0.2)
	var p := int(b.info.points * mult * (4.0 if b.boss else 1.0))
	gain(p, b.label if _combo < 3 else "%s  ×%.1f" % [b.label, mult])
	fx.burst("soul", b.center(), Vector3.UP, maxf(1.0, b.scale_of()))
	sound.play("die_" + b.kind, -3.0, rng.randf_range(0.93, 1.07))
	if b.kind == "draak" or b.boss:
		fx.explosion(b.center(), 1.5)
		sound.play("boom")
		_shake = 0.8
	var r: Dictionary = running.get(b.tribe, {})
	if not r.is_empty():
		r.left -= 1
		if r.left <= 0:
			if r.get("pending", false):
				return
			_won_event(b.tribe)


func gain(p: int, why: String) -> void:
	points += p
	earned += p
	hud.score_pop(why, p)


func beast_voice(b: Beast) -> void:
	var d := b.position.distance_to(focus())
	if d < 130.0:
		sound.play("roar_" + b.kind, clampf(-2.0 - d * 0.13, -24.0, 0.0), rng.randf_range(0.9, 1.1))


func _prey() -> Array:
	var p := []
	if driving or fuelling >= 0.0:
		p.append([camper.position, 2.3, camper])
	if not driving:
		for w: Walker in walkers.values():
			if w.alive() and (fuelling < 0.0 or w == me()):
				p.append([w.position, 0.4, w])
	return p


func _step_beasts(delta: float) -> void:
	_combo_left -= delta
	var prey := _prey()
	var eye := focus()
	for b in beasts.duplicate():
		b.step(delta, prey)
		b.animate(delta)
		var d: float = b.position.distance_to(eye)
		if d > (260.0 if b.tribe == "" else 300.0) and b.alive():
			# Weggereden: het gevecht telt dan niet als gewonnen, maar kan opnieuw.
			if b.tribe != "" and running.has(b.tribe):
				running.erase(b.tribe)
				stamps[b.tribe] = 1
			beasts.erase(b)
			b.queue_free()


func _nearest_beast(p: Vector3, reach: float) -> Beast:
	var best: Beast
	for b in beasts:
		if b.alive():
			var d := b.position.distance_to(p)
			if d < reach:
				reach = d
				best = b
	return best


func spawn(kind: String, at: Vector3, tribe := "", tint := Color.WHITE, size := 1.0, strong := 1.0) -> Beast:
	var b := Beast.new().setup(kind, self, tint, size)
	b.strengthen(strong * (1.0 + furthest / Island.ring_len * 1.6))
	b.tribe = tribe
	at.y = Island.ground(at.x, at.z, at.y)
	if kind == "draak":
		at.y += 55.0
	b.position = at
	b.home = at
	add_child(b)
	beasts.append(b)
	var t := focus() - at
	b.yaw = atan2(-t.x, -t.z)
	return b


## Vrije plek op `r` meter van `c`, niet in zee en niet in een huis.
func _spot(c: Vector3, r0: float, r1: float, toward := Vector3.ZERO) -> Vector3:
	for i in 24:
		var a := rng.randf() * TAU
		if toward != Vector3.ZERO and i < 16:
			a = atan2(toward.z, toward.x) + rng.randf_range(-0.7, 0.7)
		var r := rng.randf_range(r0, r1)
		var p := c + Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = Island.height(p.x, p.z)
		if p.y > 0.2 and Houses.push_out(p.x, p.z, p.y, 1.5) == Vector2.ZERO and Island.normal(p.x, p.z).y > 0.62:
			return p
	return c + Vector3(r0, 0, 0)


func _living() -> int:
	var n := 0
	for b in beasts:
		if b.alive():
			n += 1
	return n


func _ambient(delta: float) -> void:
	if not running.is_empty() or fuelling >= 0.0 or not station.is_empty() or _living() > 4:
		_spawn_in = maxf(_spawn_in, 7.0)
		return
	_spawn_in -= delta * (1.0 if driving else 0.6)
	if _spawn_in > 0.0 or focus().distance_to(Island.ring_point(26.0)) < 170.0:
		return
	_spawn_in = rng.randf_range(13.0, 23.0)
	var f := focus()
	var here := f.y
	var kind := "tibicena"
	var roll := rng.randf()
	if here > 90.0:
		kind = "trol" if roll < 0.4 else "tibicena"
	elif f.x < -1200.0:
		kind = "trol" if roll < 0.22 else ("hagedis" if roll < 0.55 else "tibicena")
	else:
		kind = "hagedis" if roll < (0.6 if world.sky.night() < 0.5 else 0.3) else "tibicena"
	var count: int = {"tibicena": rng.randi_range(2, 4), "hagedis": rng.randi_range(1, 3), "trol": 1}[kind]
	# Liefst op de weg vóór de camper, zodat je kunt kiezen: schieten of overrijden.
	var r := Island.road(f.x, f.z, f.y)
	var c := _spot(f, 45, 65, camper.forward() if driving else Vector3.ZERO)
	if driving and not r.is_empty():
		var way := 1 if r.dir.dot(camper.forward()) >= 0.0 else -1
		var o: Dictionary = Island.roads[r.road]
		var i := clampi(r.i + way * int(rng.randf_range(80, 115) / 4.0), o.from, o.to)
		c = Island.pts[i]
	for i in count:
		spawn(kind, c + Vector3(rng.randf_range(-5, 5), 0.5, rng.randf_range(-5, 5)) * (1.0 if i else 0.4))


# --- plekken

func _visit(key: String) -> void:
	var p := Island.place(key)
	var s: Dictionary = Story.PLACES[key]
	stamps[key] = 1
	hud.banner(p.name, s.tale, p.day)
	hud.fact(p.name, s.fact)
	sound.play("stamp", -4.0)
	if key != "luchthaven":
		gain(100, "Stempel: " + p.name)


func _places(delta: float) -> void:
	_place_check -= delta
	if _place_check > 0.0:
		_heal(delta)
		return
	_place_check = 0.25
	var f := focus()
	var r := Island.road(f.x, f.z, f.y, 0)
	if not r.is_empty() and r.dist < 40.0:
		ring_s = (r.i + r.f) * 4.0
		if ring_s > furthest and ring_s < furthest + 900.0:
			furthest = ring_s
	for p: Dictionary in Island.places:
		if not Story.PLACES.has(p.key):
			continue
		var d := Vector2(p.x - f.x, p.z - f.z).length()
		var reach: float = maxf(p.r, p.road + 24.0 if p.road < 185.0 else 0.0)
		if _from_ring[p.key] < 230.0:
			reach = maxf(reach, _from_ring[p.key] + 30.0)
		if p.key == "santaana":
			reach = 85.0
		if d > reach:
			continue
		if p.key in ["santaana", "laspalmas"] and furthest < Island.ring_len * 0.9:
			hud.hint("Een vloek sluit Las Palmas af. Rijd eerst rond het eiland, langs het zuiden!")
			continue
		if not stamps.has(p.key):
			_visit(p.key)
			if running.is_empty() or p.key == "santaana":
				_start_event(p)
		elif not cleared.has(p.key) and not running.has(p.key) and running.is_empty() and d < reach * 0.8 and p.key != "luchthaven":
			_start_event(p)
	_take_gems(f)


func _start_event(p: Dictionary) -> void:
	var s: Dictionary = Story.PLACES[p.key]
	var c := Vector3(p.x, Island.height(p.x, p.z), p.z)
	var f := focus()
	var mid := f.lerp(c, 0.4) if f.distance_to(c) > 60.0 else c
	var tint: Color = s.get("tint", Color.WHITE)
	var n := 0
	if s.get("final", false):
		world.landmarks.dogs.hide()
		for i in 8:
			var at := c + Vector3((-1.0 if i < 4 else 1.0) * 9.0, 1.0, -26.0 + (i % 4) * 8)
			var b := spawn("tibicena", at, p.key, Color(3.4, 2.6, 1.3), 1.25, 1.5)
			b.label = "Hond van Santa Ana"
			n += 1
		running[p.key] = {"left": n, "pending": true}
		sound.play("roar_draak", 0.0)
		hud.goal("Versla de acht honden van Santa Ana")
		return
	for e: Array in s.get("foes", []):
		for i in int(e[1]):
			spawn(e[0], _spot(mid, 26, 52), p.key, tint)
			n += 1
	if s.has("boss"):
		var o: Array = s.boss
		var at := _spot(c, 10, 30) if o[0] != "draak" else c + Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60))
		var b := spawn(o[0], at, p.key, tint if tint != Color.WHITE else (Color.WHITE if o[0] == "draak" else Color(1.35, 1.0, 0.7)), o[3], o[2])
		b.boss = true
		b.label = o[1]
		n += 1
		sound.play("roar_" + String(o[0]), 0.0)
		_shake = 0.5
	if n > 0:
		running[p.key] = {"left": n}
	else:
		cleared[p.key] = 1


func _won_event(key: String) -> void:
	running.erase(key)
	cleared[key] = 1
	var p := Island.place(key)
	if key == "santaana":
		_win()
		return
	if key == "laspalmas":
		hud.goal("Rijd over de snelweg naar het plein van Santa Ana")
	gain(150 if not Story.PLACES[key].has("boss") else 500, "%s is veilig" % p.name)
	sound.play("win_event", -3.0)
	hud.say(["pieter", "hylke"][rng.randi() % 2], ["Goed geschoten! Verder langs de kust.", "Dat was op het nippertje.", "Zagen jullie dat? Wat een beest!", "Eén plek minder om bang voor te zijn.", "Snel weer de camper in!"][rng.randi() % 5])


## Magisch water herstelt camper en mensen.
func _heal(delta: float) -> void:
	_heal_t -= delta
	if _heal_t > 0.0:
		return
	_heal_t = 0.5
	for key: String in ["azulejos", "charcoazul", "fataga"]:
		var p := Island.place(key)
		var f := focus()
		if Vector2(p.x - f.x, p.z - f.z).length() < 48.0:
			var had := camper.hp < camper.max_hp - 0.5 or me().hp < 99.0
			camper.hp = minf(camper.max_hp, camper.hp + camper.max_hp * 0.05)
			camper.shield = minf(camper.max_shield, camper.shield + camper.max_shield * 0.08)
			for w: Walker in walkers.values():
				w.hp = minf(100.0, w.hp + 6.0)
			if had:
				hud.hint("Het magische water geneest jullie")
				fx.burst("soul", f + Vector3(0, 1, 0), Vector3.UP, 1.2)
				if rng.randf() < 0.3:
					sound.play("heal", -10.0)


func _take_gems(f: Vector3) -> void:
	var p := Island.place("bandama")
	if Vector2(p.x - f.x, p.z - f.z).length() > 90.0:
		return
	var g := Vector2i(int(f.x / 14.0), int(f.z / 14.0))
	if not _gems.has(g) and _gems.size() < 12:
		_gems[g] = 1
		gain(40, "Kristal")
		sound.play("gem", -5.0)


# --- tankstations

func _stations(delta: float) -> void:
	station = {}
	var f := focus()
	for s: Dictionary in Island.stations:
		if Vector2(s.x - f.x, s.z - f.z).length() < 30.0:
			station = s
	controls.tank_label = ""
	if fuelling >= 0.0:
		_fuel_step(delta)
		return
	if station.is_empty():
		if driving:
			controls.context = "UITSTAP" if absf(camper.speed()) < 5.0 else ""
			hud.hint("E  Uitstappen" if absf(camper.speed()) < 0.5 and beasts.is_empty() else "")
		return
	var ready := driving and absf(camper.speed()) < 2.0
	if fuelled.get(station.name, -99.0) > elapsed - 60.0:
		hud.hint("F  Garage openen" if ready else "")
		controls.tank_label = "GARAGE" if ready else ""
		if ready and controls.take("tank"):
			open_menu("garage")
		return
	hud.hint("F  Tanken en verdedigen" if ready else "Stop bij de pomp om te tanken")
	controls.tank_label = "TANKEN" if ready else ""
	if driving:
		controls.context = "UITSTAP" if absf(camper.speed()) < 5.0 else ""
	if ready and controls.take("tank"):
		_start_fuel()


func _start_fuel() -> void:
	fuelling = 0.0
	_wave_in = 2.5
	camper.vel = Vector3.ZERO
	_seat_gunner()
	var m := mate()
	m.show()
	var side := camper.right()
	m.position = camper.position + side * 1.75 + camper.forward() * -1.7
	m.position.y = Island.ground(m.position.x, m.position.z, camper.position.y)
	m.face(1.0, atan2(side.x, side.z), 100.0)
	m.human.aim = 0.0
	hud.goal("Verdedig de camper tot de tank vol is")
	hud.say(m.who, "Ik tank! Kruip jij achter het kanon, er komt iets aan!")
	sound.play("pump", -6.0)


func _fuel_step(delta: float) -> void:
	mate().animate(delta)
	var before := fuelling
	fuelling = minf(1.0, fuelling + delta / 32.0)
	camper.fuel = maxf(camper.fuel, camper.tank * fuelling)
	hud.hint("")
	_wave_in -= delta
	var level := 1 + int(furthest / Island.ring_len * 7.0)
	if _wave_in <= 0.0 and fuelling < 0.88 and _living() < 7:
		_wave_in = rng.randf_range(5.4, 7.8) - level * 0.2
		var c := Vector3(station.x, station.y, station.z) if not station.is_empty() else camper.position
		var roll := rng.randf()
		if roll < 0.10 + level * 0.025 and level > 1:
			spawn("trol", _spot(c, 48, 62), "pomp")
		elif roll < 0.5:
			for i in 1 + level / 3:
				spawn("hagedis", _spot(c, 42, 58), "pomp")
		else:
			var at := _spot(c, 44, 60)
			for i in 2 + level / 3:
				spawn("tibicena", at + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4)), "pomp")
	if fuelling >= 1.0:
		if before < 1.0:
			hud.goal("De tank is vol. Versla de laatste beesten")
			sound.play("ding", -4.0)
		if _living() == 0:
			_end_fuel()


func _end_fuel() -> void:
	fuelling = -1.0
	hud.goal("")
	camper.hp = minf(camper.max_hp, camper.hp + camper.max_hp * 0.6)
	for w: Walker in walkers.values():
		w.hp = 100.0
		w.down = 0.0
	if driving:
		me().hide()
		_seat_gunner()
	if not station.is_empty():
		if not fuelled.has(station.name):
			gain(200, "Tankstation " + station.name + " verdedigd")
		fuelled[station.name] = elapsed
	sound.play("win_event", -3.0)
	_checkpoint()
	open_menu("garage")


func leave_garage() -> void:
	_checkpoint()
	close_menu()
	hud.toast("Voortgang bewaard")


# --- overleven en winnen

func _survive(delta: float) -> void:
	for w: Walker in walkers.values():
		if w.down > 0.0:
			w.down -= delta
			var near := (mate() if w == me() else me()).position.distance_to(w.position) < 2.6
			if near and w != me():
				w.down -= delta * 2.0
			if w.down <= 0.0:
				w.down = 0.0
				w.hp = 45.0
				hud.toast(_name(w.who) + " staat weer recht")
	if running.has("santaana") and not _final_dragon and running.santaana.left <= 0:
		_final_dragon = true
		var p := Island.place("santaana")
		var b := spawn("draak", Vector3(p.x - 60, p.y, p.z - 60), "santaana", Color(0.35, 0.3, 0.42), 1.35, 1.25)
		b.boss = true
		b.label = "De laatste draak"
		running.santaana = {"left": 1}
		hud.goal("Versla de laatste draak!")
		hud.banner("De laatste draak", "Ze heeft eeuwen geslapen onder de stad", 7)
		sound.play("roar_draak", 2.0)


func _win() -> void:
	phase = WON
	_intro_t = 0.0
	gain(2000, "Las Palmas bereikt")
	controls.enabled = false
	controls.release()
	controls.capture(false)
	sound.engine(false, 0, 0, false)
	sound.play("win", 0.0)
	for w: Walker in walkers.values():
		w.human.aim = 0.0
	hud.show_win()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)


func boss() -> Beast:
	for b in beasts:
		if b.alive() and b.boss and b.position.distance_to(focus()) < 300.0:
			return b
	return null


func heat() -> float:
	return _heat


func jammed() -> bool:
	return _jammed


func rocket_ready() -> float:
	return 1.0 - _rocket_cool / maxf(0.1, 6.0 - upgrades.raket * 0.7)


func _music(_delta: float) -> void:
	var d := 0.0
	if phase == PLAY:
		for b in beasts:
			if b.alive():
				var r := b.position.distance_to(focus())
				if r < 90.0:
					d = maxf(d, 0.65 if not b.boss and b.kind != "draak" else 1.0)
		if fuelling >= 0.0:
			d = maxf(d, 0.8)
	sound.music(d)
