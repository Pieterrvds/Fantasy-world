class_name Beast
extends Node3D
## Eén fantasiewezen: denken, bewegen, aanvallen, geraakt worden en sterven.

const KINDS := {
	"tibicena": {"name": "Tibicena", "hp": 45.0, "speed": 13.5, "turn": 5.0, "reach": 2.6, "bite": 9.0, "wait": 1.3, "points": 25, "mass": 1.0, "size": 0.85, "ball": [Vector3(0, 1.0, 0.1), 0.62, Vector3(0, 1.35, -1.05), 0.36]},
	"hagedis": {"name": "Reuzenhagedis", "hp": 95.0, "speed": 10.5, "turn": 3.4, "reach": 3.2, "bite": 14.0, "wait": 1.7, "points": 45, "mass": 2.0, "size": 1.15, "ball": [Vector3(0, 0.65, 0.2), 0.62, Vector3(0, 0.75, -1.45), 0.36]},
	"trol": {"name": "Rotstrol", "hp": 420.0, "speed": 4.6, "turn": 2.0, "reach": 5.2, "bite": 26.0, "wait": 2.6, "points": 160, "mass": 9.0, "size": 1.15, "ball": [Vector3(0, 2.6, 0), 1.25, Vector3(0, 4.0, -0.7), 0.6]},
	"draak": {"name": "Vuurdraak", "hp": 1300.0, "speed": 24.0, "turn": 1.2, "reach": 38.0, "bite": 7.0, "wait": 6.0, "points": 900, "mass": 30.0, "size": 1.25, "ball": [Vector3(0, 0.2, 0), 1.5, Vector3(0, 1.6, -4.6), 0.75]},
}

enum { ROAM, HUNT, STRIKE, FLEE, DEAD }

var kind := ""
var info := {}
var hp := 1.0
var max_hp := 1.0
var state := HUNT
var vel := Vector3.ZERO
var yaw := 0.0
var boss := false
var tribe := ""  # gebeurtenis waar dit wezen bij hoort
var game: Node
var home := Vector3.ZERO
var power := 1.0
var label := ""

var _model: Node3D
var _sk: Skeleton3D
var _bones := {}
var _rest := {}
var _prest := {}
var _clock := randf() * 10.0
var _phase := randf() * TAU
var _wait := 0.0
var _act := 0.0
var _struck := false
var _flinch := 0.0
var _spin := Vector3.ZERO
var _dead_for := 0.0
var _thrown := 0.0
var _orbit := randf() * TAU
var _swoop := 0.0
var _breath: CPUParticles3D
var _side := 1.0 if randf() > 0.5 else -1.0
var _mats: Array = []
var _airborne := false
var foot := 0
var _howl := randf_range(1.0, 5.0)


func setup(k: String, g: Node, tint := Color.WHITE, size := 1.0) -> Beast:
	kind = k
	game = g
	info = KINDS[k]
	label = info.name
	hp = info.hp
	max_hp = hp
	_model = Models.make(k)
	_model.rotation.y = PI
	_model.scale = Vector3.ONE * info.size * size
	add_child(_model)
	_sk = _model.find_children("*", "Skeleton3D", true, false)[0]
	for i in _sk.get_bone_count():
		var n := _sk.get_bone_name(i)
		_bones[n] = i
		_rest[n] = _sk.get_bone_rest(i).basis.get_rotation_quaternion()
		var p := _sk.get_bone_parent(i)
		_prest[n] = _sk.get_bone_global_rest(p).basis.get_rotation_quaternion() if p >= 0 else Quaternion.IDENTITY
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 3.0
		if tint != Color.WHITE:
			for s in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
				if not m.emission_enabled:
					m = m.duplicate()
					m.albedo_color = tint
					mi.set_surface_override_material(s, m)
	return self


func scale_of() -> float:
	return _model.scale.x


func strengthen(f: float) -> void:
	hp *= f
	max_hp *= f
	power = 0.5 + f * 0.6


func forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func center() -> Vector3:
	return global_transform * (info.ball[0] * scale_of())


func alive() -> bool:
	return state != DEAD


## Afstand waarop een schot dit wezen raakt, of INF. x = afstand, y = 1 bij een hoofdschot.
func ray(from: Vector3, dir: Vector3, reach: float) -> Vector2:
	var best := Vector2(INF, 0)
	var s := scale_of()
	for i: int in [2, 0]:
		var c = global_transform * (info.ball[i] * s)
		var r: float = info.ball[i + 1] * s * 1.12
		var t = (c - from).dot(dir)
		if t < 0.0 or t > reach:
			continue
		var d2 = (from + dir * t).distance_squared_to(c)
		if d2 < r * r:
			var hit = t - sqrt(r * r - d2)
			if hit < best.x:
				best = Vector2(maxf(hit, 0.0), 1.0 if i == 2 else 0.0)
	return best


func hurt(amount: float, from: Vector3, push := 0.0) -> void:
	if state == DEAD:
		return
	hp -= amount
	_flinch = minf(1.0, _flinch + amount / max_hp * 3.0 + 0.15)
	if state == ROAM:
		state = HUNT
	var away := (global_position - from) * Vector3(1, 0, 1)
	if push > 0.0 and away.length() > 0.01:
		vel += away.normalized() * push / info.mass
	if hp <= 0.0:
		die(away.normalized() * clampf(push / info.mass, 0.0, 8.0) + Vector3.UP * (2.0 if push > 0.0 else 0.0))


func die(fling: Vector3) -> void:
	state = DEAD
	vel = fling
	_spin = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * fling.length() * 0.45
	if _breath:
		_breath.emitting = false
	game.beast_died(self)


## `prey`: lijst van doelen [positie, straal, node]. `ground` via Island.
func step(delta: float, prey: Array) -> void:
	_clock += delta
	_flinch = maxf(0.0, _flinch - delta * 3.0)
	_wait -= delta
	if state == DEAD:
		_die_step(delta)
		return
	var target: Array = []
	var best := INF
	for p: Array in prey:
		var d = Vector2(p[0].x - position.x, p[0].z - position.z).length() - p[1]
		if d < best:
			best = d
			target = p
	if kind == "draak":
		_fly(delta, target, best)
	else:
		_walk(delta, target, best)
	_howl -= delta
	if _howl < 0.0 and state != ROAM:
		_howl = randf_range(4.0, 11.0)
		game.beast_voice(self)


func _walk(delta: float, target: Array, dist: float) -> void:
	var want := Vector3.ZERO
	var speed := 0.0
	if target.is_empty():
		state = ROAM
	elif state == ROAM and dist < 48.0:
		state = HUNT
	if state == ROAM:
		var o := home + Vector3(cos(_clock * 0.25 + _orbit), 0, sin(_clock * 0.21 + _orbit)) * 9.0
		want = o - position
		speed = info.speed * 0.25 if Vector2(want.x, want.z).length() > 2.0 else 0.0
	else:
		var to: Vector3 = target[0] - position
		to.y = 0.0
		var move: Vector3 = target[2].vel if "vel" in target[2] else Vector3.ZERO
		if state == STRIKE:
			_act += delta
			_strike(delta, target, dist)
			want = to
			speed = 0.0
			if kind == "tibicena" and _act > 0.28 and _act < 0.75:
				speed = info.speed * 1.35
			elif kind == "hagedis" and _act < 0.5:
				speed = info.speed * 0.8
		else:
			# Bij een rijdende camper lopen ze mee en mikken ze een stuk vooruit.
			var lead := clampf(dist / 14.0, 0.0, 1.4)
			want = to + move * lead
			speed = info.speed * (1.0 + 0.35 * clampf(move.length() / 20.0, 0.0, 1.0))
			if dist < info.reach * 0.7:
				speed = move.length() * 0.9
				want = to + move * 0.4
			if _wait > 0.0 and dist < info.reach * 1.6 and move.length() < 4.0:
				# Rondcirkelen tussen twee aanvallen.
				want = to.cross(Vector3.UP) * _side + to * (0.4 if dist > info.reach else -0.7)
				speed = info.speed * 0.42
			if dist < info.reach and _wait <= 0.0:
				_begin()
			elif kind == "trol" and _wait <= 0.0 and dist > 13.0 and dist < 55.0 and _facing(to) > 0.8:
				_begin()
				_thrown = 1.0
	_steer(delta, want, speed)


func _facing(to: Vector3) -> float:
	return forward().dot((to * Vector3(1, 0, 1)).normalized())


func _begin() -> void:
	state = STRIKE
	_act = 0.0
	_struck = false
	_thrown = 0.0


func _strike(_delta: float, target: Array, dist: float) -> void:
	var at: float = {"tibicena": 0.5, "hagedis": 0.45, "trol": 0.85}[kind]
	var long: float = {"tibicena": 0.9, "hagedis": 0.9, "trol": 1.7}[kind]
	if not _struck and _act >= at:
		_struck = true
		if _thrown > 0.0:
			game.throw_rock(self, position + Vector3(0, 4.6 * scale_of(), 0) + forward() * 1.5, target)
		elif kind == "trol":
			game.smash(self, position + forward() * 3.4 * scale_of(), 4.4 * scale_of(), info.bite * power)
		elif dist < info.reach * 0.95:
			game.bite(self, target, info.bite * power)
	if _act > long:
		state = HUNT
		_wait = info.wait * randf_range(0.7, 1.35)
		_side = -_side if randf() < 0.4 else _side


func _steer(delta: float, want: Vector3, speed: float) -> void:
	want.y = 0.0
	if want.length() > 0.2:
		yaw = rotate_toward(yaw, atan2(-want.x, -want.z), info.turn * delta)
	speed *= clampf(_facing(want) * 1.6, 0.15, 1.0) * (1.0 - _flinch * 0.5)
	var f := forward()
	var flat := Vector3(vel.x, 0, vel.z)
	flat = flat.lerp(f * speed, minf(1.0, delta * (2.2 if _airborne else 5.0)))
	# Uit elkaar blijven.
	for b: Beast in game.beasts:
		if b == self or not b.alive() or b.kind == "draak":
			continue
		var d := position - b.position
		d.y = 0.0
		var need: float = (info.ball[1] + b.info.ball[1]) * 1.35
		if d.length_squared() < need * need:
			flat += d.normalized() * delta * 16.0
	position.x += flat.x * delta
	position.z += flat.z * delta
	var push := Houses.push_out(position.x, position.z, position.y, info.ball[1])
	position.x += push.x
	position.z += push.y
	if push != Vector2.ZERO:
		yaw += _side * delta * 3.0
	push = game.keep_from_camper(position, info.ball[1] * 0.8)
	position.x += push.x
	position.z += push.y
	var g := Island.ground(position.x, position.z, position.y)
	if g < -0.6:  # wezens gaan niet zwemmen
		position.x -= flat.x * delta * 2.0
		position.z -= flat.z * delta * 2.0
		g = Island.ground(position.x, position.z, position.y)
	if kind == "tibicena" and state == STRIKE and _act > 0.28 and _act < 0.34 and not _airborne:
		vel.y = 5.2
		_airborne = true
	if _airborne:
		vel.y -= 17.0 * delta
		position.y += vel.y * delta
		if position.y <= g:
			position.y = g
			_airborne = false
	else:
		position.y = lerpf(position.y, g, minf(1.0, delta * 16.0)) if absf(position.y - g) < 1.5 else maxf(g, position.y - 14.0 * delta)
	vel = Vector3(flat.x, vel.y, flat.z)
	var n := Island.normal(position.x, position.z, 1.5)
	var up := Vector3.UP.lerp(n, 0.2 if kind == "trol" else 0.75).normalized()
	basis = basis.slerp(Basis.looking_at(f.slide(up).normalized(), up), minf(1.0, delta * 10.0)).orthonormalized()


func _fly(delta: float, target: Array, dist: float) -> void:
	if target.is_empty():
		target = [home, 1.0, self]
	var goal: Vector3 = target[0]
	_orbit += delta * 0.42 * _side
	if state == ROAM:
		goal = home
		if dist < 170.0:
			state = HUNT
	var run: Vector3 = target[2].vel if target[2] != self and "vel" in target[2] else Vector3.ZERO
	var want := goal + run * 1.2 + Vector3(cos(_orbit) * 42.0, 24.0 + sin(_clock * 0.6) * 5.0, sin(_orbit) * 42.0)
	var speed: float = info.speed
	if state == HUNT and _wait <= 0.0 and dist < 75.0:
		state = STRIKE
		_act = 0.0
	if state == STRIKE:
		_act += delta
		want = goal + run * 0.7 + Vector3(0, 11.0, 0)
		if dist < 7.0 or _act > 5.0:
			_swoop = 1.0
		var on := _act > 0.6 and dist < 34.0 and _swoop == 0.0
		_breathe(on, goal + run * 0.35)
		if on:
			game.burn(self, goal, info.bite * power * delta * 1.7)
		if _swoop > 0.0:
			state = HUNT
			_swoop = 0.0
			_wait = info.wait * randf_range(0.7, 1.2)
			_side = -_side
	else:
		_breathe(false, goal)
	var floor_ := maxf(Island.height(position.x, position.z), 0.0) + 9.0
	want.y = maxf(want.y, floor_)
	var to := want - position
	vel = vel.lerp(to.normalized() * minf(speed + run.length() * 0.8, to.length() * 1.6), minf(1.0, delta * 1.5))
	position += vel * delta
	position.y = maxf(position.y, floor_ - 3.0)
	var look := (goal - position) if state == STRIKE else vel
	look.y = 0.0
	var before := yaw
	if look.length() > 0.5:
		yaw = lerp_angle(yaw, atan2(-look.x, -look.z), minf(1.0, delta * info.turn * 1.8))
	var roll := clampf(angle_difference(before, yaw) / maxf(delta, 0.001) * 0.45, -0.7, 0.7)
	basis = basis.slerp(Basis.from_euler(Vector3(clampf(vel.y * 0.03, -0.4, 0.4), yaw, roll)), minf(1.0, delta * 4.0)).orthonormalized()


func _breathe(on: bool, at: Vector3) -> void:
	if _breath == null:
		if not on:
			return
		_breath = game.fx.stream("breath")
	_breath.emitting = on
	var m := mouth()
	_breath.position = m
	_breath.direction = (at - m).normalized()


func mouth() -> Vector3:
	return _sk.global_transform * (_sk.get_bone_global_pose(_bones["head"]) * Vector3(0, 1.5 if kind == "draak" else 0.4, 0))


func _die_step(delta: float) -> void:
	_dead_for += delta
	var g := Island.ground(position.x, position.z, position.y)
	vel.y -= 18.0 * delta
	position += vel * delta
	if position.y <= g + 0.05:
		if vel.y < -7.0:
			game.fx.burst("dust", position, Vector3.UP, scale_of() * 1.4)
		position.y = g + 0.05
		vel.y = maxf(0.0, -vel.y * 0.28) if vel.y < -4.0 else 0.0
		vel.x *= exp(-5.0 * delta)
		vel.z *= exp(-5.0 * delta)
		_spin *= exp(-6.0 * delta)
		# Op de zij vallen.
		var goal := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, _side * (1.35 if kind != "trol" else 0.0)) * Basis(Vector3.RIGHT, 1.45 if kind == "trol" else 0.0)
		basis = basis.slerp(goal, minf(1.0, delta * 3.5)).orthonormalized()
	elif _spin.length() > 0.1:
		basis = (Basis(_spin.normalized(), _spin.length() * delta) * basis).orthonormalized()
	if _dead_for > 3.2:
		_model.position.y -= delta * 0.9
	if _dead_for > 5.0:
		queue_free()
		game.beasts.erase(self)


# --- houding

func bend(bone: String, e: Vector3) -> void:
	if not _bones.has(bone):
		return
	var q := Quaternion.from_euler(e)
	var p: Quaternion = _prest[bone]
	_sk.set_bone_pose_rotation(_bones[bone], p.inverse() * q * p * _rest[bone])


func animate(delta: float) -> void:
	if state == DEAD and _dead_for > 1.5:
		return
	var v := Vector2(vel.x, vel.z).length()
	match kind:
		"tibicena": _anim_dog(delta, v)
		"hagedis": _anim_lizard(delta, v)
		"trol": _anim_troll(delta, v)
		"draak": _anim_dragon(delta)


func _anim_dog(delta: float, v: float) -> void:
	var run := smoothstep(3.0, 8.0, v)
	_phase += delta * lerpf(3.0 + v * 1.6, 13.0, run)
	var a := lerpf(0.35, 0.95, run) * smoothstep(0.1, 1.5, v)
	var lag := lerpf(PI, 0.5, run)
	var back := lerpf(PI * 0.5, PI * 0.95, run)
	for q: Array in [["fu_l", "fl_l", 0.0, 1.0], ["fu_r", "fl_r", lag, 1.0], ["bu_l", "bl_l", back, -1.0], ["bu_r", "bl_r", back + lag, -1.0]]:
		var s: float = sin(_phase + q[2])
		var c: float = cos(_phase + q[2])
		bend(q[0], Vector3(-s * a, 0, 0))
		bend(q[1], Vector3(maxf(0.0, c) * a * 1.2 * (1.0 if q[3] > 0 else -0.7) , 0, 0))
	var hop := sin(_phase + 0.6) * 0.16 * run
	bend("root", Vector3(hop, 0, 0))
	bend("chest", Vector3(-hop * 1.4, 0, 0))
	var bite := 0.0
	if state == STRIKE:
		bite = sin(clampf(_act / 0.7, 0.0, 1.0) * PI)
	bend("neck", Vector3(0.25 * run - bite * 0.3 + sin(_clock * 1.3) * 0.04, sin(_clock * 0.7) * 0.18 * (1.0 - run), 0))
	bend("head", Vector3(-0.1 * run - bite * 0.25 - _flinch * 0.4, sin(_clock * 0.9) * 0.2 * (1.0 - run), _flinch * 0.4))
	bend("jaw", Vector3(0.12 + bite * 0.7 + maxf(0.0, sin(_clock * 9.0)) * 0.07, 0, 0))
	bend("tail1", Vector3(-0.3 * run, sin(_clock * 6.0) * 0.25, 0))
	bend("tail2", Vector3(-0.2, sin(_clock * 6.0 - 0.8) * 0.3, 0))


func _anim_lizard(delta: float, v: float) -> void:
	_phase += delta * (1.5 + v * 1.25)
	var a := smoothstep(0.1, 2.5, v) * 0.62
	var s := sin(_phase)
	for q: Array in [["fu_l", 0.0, 1.0], ["fu_r", PI, -1.0], ["bu_l", PI, 1.0], ["bu_r", 0.0, -1.0]]:
		var w: float = sin(_phase + q[1])
		var up: float = maxf(0.0, cos(_phase + q[1])) * 0.45 * a
		bend(q[0], Vector3(0, -w * a * q[2], up * q[2]))
	bend("root", Vector3(0, s * 0.18 * a, 0))
	bend("chest", Vector3(0, -s * 0.32 * a, 0))
	var bite := sin(clampf(_act / 0.8, 0.0, 1.0) * PI) if state == STRIKE else 0.0
	bend("neck", Vector3(-bite * 0.25, s * 0.22 * a, 0))
	bend("head", Vector3(-bite * 0.35 - _flinch * 0.3, sin(_clock * 0.8) * 0.15, 0))
	bend("jaw", Vector3(0.06 + bite * 0.75, 0, 0))
	for i in 3:
		bend("tail%d" % (i + 1), Vector3(0, sin(_phase * 1.0 - 0.9 * (i + 1)) * (0.14 + 0.24 * a) + sin(_clock * 1.1 - i) * 0.08, 0))


func _anim_troll(delta: float, v: float) -> void:
	_phase += delta * (1.0 + v * 0.95)
	var a := smoothstep(0.1, 2.0, v)
	var s := sin(_phase)
	var c := cos(_phase)
	bend("root", Vector3(0.08 * a, s * 0.12 * a, c * 0.07 * a))
	bend("chest", Vector3(0.12 + sin(_clock * 1.2) * 0.03, -s * 0.2 * a, 0))
	bend("ul_l", Vector3(-s * 0.55 * a, 0, 0))
	bend("ul_r", Vector3(s * 0.55 * a, 0, 0))
	bend("ll_l", Vector3(maxf(0.0, c) * 0.7 * a, 0, 0))
	bend("ll_r", Vector3(maxf(0.0, -c) * 0.7 * a, 0, 0))
	bend("head", Vector3(-0.1 - _flinch * 0.3, sin(_clock * 0.6) * 0.3 * (1.0 - a), 0))
	var up := 0.0
	var down := 0.0
	if state == STRIKE:
		up = smoothstep(0.0, 0.6, _act) * (1.0 - smoothstep(0.65, 0.88, _act))
		down = smoothstep(0.65, 0.88, _act) * (1.0 - smoothstep(1.1, 1.7, _act))
	bend("jaw", Vector3(0.1 + (up + down) * 0.5, 0, 0))
	if _thrown > 0.0:
		bend("ua_l", Vector3(-up * 2.7 - down * 1.2, 0, 0))
		bend("la_l", Vector3(-up * 0.8, 0, 0))
		bend("ua_r", Vector3(s * 0.4 * a, 0, 0))
	else:
		bend("ua_r", Vector3(s * 0.4 * a - up * 2.6 - down * 0.75, 0, up * 0.2))
		bend("la_r", Vector3(-0.2 - up * 0.7 + down * 0.2, 0, 0))
		bend("ua_l", Vector3(-s * 0.4 * a - up * 0.5, 0, 0))
		bend("la_l", Vector3(-0.25, 0, 0))


func _anim_dragon(delta: float) -> void:
	var climb := clampf(0.7 + vel.y * 0.05 + (0.5 if state == STRIKE else 0.0), 0.35, 1.5)
	_phase += delta * (3.4 + climb * 1.6)
	var s := sin(_phase) * climb
	for q: Array in [["l", 1.0], ["r", -1.0]]:
		bend("w1_" + q[0], Vector3(0, 0, (0.10 + s * 0.42) * q[1]))
		bend("w2_" + q[0], Vector3(0, 0, (-0.05 + sin(_phase - 0.6) * 0.38 * climb) * q[1]))
		bend("w3_" + q[0], Vector3(0, 0, (sin(_phase - 1.3) * 0.40 * climb) * q[1]))
		bend("leg_" + q[0], Vector3(0.75, 0, 0))
		bend("arm_" + q[0], Vector3(0.6, 0, 0))
	_model.position.y = -cos(_phase) * 0.35 * climb
	bend("chest", Vector3(-s * 0.05, 0, 0))
	var fire := 1.0 if _breath != null and _breath.emitting else 0.0
	bend("neck1", Vector3(0.1 + fire * 0.35, sin(_clock * 0.8) * 0.15, 0))
	bend("neck2", Vector3(0.05 + fire * 0.25, sin(_clock * 0.8 - 0.6) * 0.18, 0))
	bend("head", Vector3(fire * 0.1 - _flinch * 0.3, 0, 0))
	bend("jaw", Vector3(0.12 + fire * 0.65, 0, 0))
	for i in 3:
		bend("tail%d" % (i + 1), Vector3(sin(_phase * 0.5 - i * 0.7) * 0.10, sin(_clock * 1.2 - i * 0.8) * 0.2, 0))
