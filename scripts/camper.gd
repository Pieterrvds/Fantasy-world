class_name Camper
extends Node3D
## De camper: rijden, vering, botsen, schade en alles wat eraan vastzit.

signal hit(speed: float)
signal scraped(at: Vector3)
signal landed(force: float)

const WHEELS := [Vector3(0.87, 0.37, -1.82), Vector3(-0.87, 0.37, -1.82), Vector3(0.87, 0.37, 1.62), Vector3(-0.87, 0.37, 1.62)]
const AXLE_F := 1.82
const AXLE_R := 1.62
const TURRET := Vector3(0, 2.40, -0.42)

var world: World
var yaw := 0.0
var vel := Vector3.ZERO
var grounded := true
var throttle := 0.0
var steer := 0.0
var brake := false
var turbo_on := false
var turbo := false
var turbo_left := 1.0
var spin := 0.0  # draaisnelheid
var slide := 0.0  # hoe hard de achterwielen slippen
var paved := true
## Vermogen, ram- en pantserwaarden komen uit de garage.
var power := 1.0
var hp := 100.0
var max_hp := 100.0
var shield := 0.0
var max_shield := 0.0
var fuel := 100.0
var tank := 100.0
var on_road := true
var surface := {}
var lamps := 0.0

var body := Node3D.new()
var turret := Node3D.new()
var barrel: Node3D
var pods: Node3D
var gunner_seat := Node3D.new()
var muzzle := Node3D.new()
var pod_muzzle := Node3D.new()
var paint := ShaderMaterial.new()
var parts := {}

var _wheels: Array[Node3D] = []
var _spin := 0.0
var _steer := 0.0
var _heights := PackedFloat32Array([0, 0, 0, 0])
var _basis := Basis.IDENTITY
var _push := Vector2.ZERO  # versnelling: vooruit en opzij
var _heave := 0.0
var _heave_v := 0.0
var _tilt := Vector2.ZERO  # stampen en rollen
var _tilt_v := Vector2.ZERO
var _base_v := 0.0
var _head := SpotLight3D.new()
var _bubble := MeshInstance3D.new()
var _bubble_mat := ShaderMaterial.new()
var _flash := 0.0
var _since_hit := 99.0
var _recoil := 0.0
var _lamp_mats: Array[StandardMaterial3D] = []
var _tail: StandardMaterial3D


func _init() -> void:
	add_child(body)
	var m := Models.make("camper")
	var holder := Node3D.new()
	holder.rotation.y = PI
	body.add_child(holder)
	holder.add_child(m)
	paint.shader = preload("res://shaders/camper.gdshader")
	paint.set_shader_parameter("noise", preload("res://textures/noise.webp"))
	for n: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		parts[String(n.name)] = n
		for s in n.mesh.get_surface_count():
			var mat := n.mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null:
				continue
			if mat.resource_name == "koets":
				n.set_surface_override_material(s, paint)
			elif mat.resource_name == "koplamp":
				_lamp_mats.append(mat)
			elif mat.resource_name == "achterlicht":
				_tail = mat
	var w: MeshInstance3D = parts["Wiel"]
	for i in 4:
		var hub := Node3D.new()
		add_child(hub)
		hub.position = WHEELS[i]
		var k: MeshInstance3D = w.duplicate()
		hub.add_child(k)
		k.rotation.y = 0.0 if WHEELS[i].x > 0 else PI
		_wheels.append(hub)
	w.hide()
	turret.position = TURRET
	body.add_child(turret)
	for q: String in ["Koepel", "Loop", "Raketten"]:
		var g: Node3D = parts[q]
		g.reparent(turret, false)
		g.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	barrel = Node3D.new()
	turret.add_child(barrel)
	barrel.position = Vector3(0, 0.40, -0.30)
	parts["Loop"].reparent(barrel, false)
	parts["Koepel"].position = Vector3(0, 0.0, -0.30)
	pods = Node3D.new()
	turret.add_child(pods)
	pods.position = Vector3(0.62, 0.42, -0.2)
	parts["Raketten"].reparent(pods, false)
	muzzle.position = Vector3(0, 0, -1.2)
	barrel.add_child(muzzle)
	pod_muzzle.position = Vector3(0, 0, -0.6)
	pods.add_child(pod_muzzle)
	gunner_seat.position = Vector3(0, -1.02, 0.24)
	turret.add_child(gunner_seat)
	_head.position = Vector3(0, 2.5, -2.2)
	_head.rotation.x = -0.17
	_head.spot_range = 95.0
	_head.spot_angle = 34.0
	_head.spot_attenuation = 0.9
	_head.light_color = Color(1.0, 0.9, 0.72)
	_head.light_energy = 0.0
	body.add_child(_head)
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 40
	sp.rings = 20
	_bubble.mesh = sp
	_bubble.scale = Vector3(2.35, 2.5, 4.1)
	_bubble.position.y = 1.35
	_bubble_mat.shader = preload("res://shaders/shield.gdshader")
	_bubble.material_override = _bubble_mat
	_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bubble.hide()
	add_child(_bubble)
	fit({})


## Laat zien wat er in de garage gekocht is.
func fit(up: Dictionary) -> void:
	parts["Bumper"].visible = up.get("ram", 0) > 0
	pods.visible = up.get("raket", 0) > 0
	for i in 3:
		parts["Pantser%d" % (i + 1)].visible = up.get("pantser", 0) > [0, 1, 3][i]


func place(p: Vector3, dir: Vector3) -> void:
	yaw = atan2(-dir.x, -dir.z)
	vel = Vector3.ZERO
	spin = 0.0
	_push = Vector2.ZERO
	_heave_v = 0.0
	_tilt_v = Vector2.ZERO
	position = Vector3(p.x, Island.ground(p.x, p.z, p.y), p.z)
	grounded = true
	_basis = Basis(Vector3.UP, yaw)
	_settle(1.0)


func forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func right() -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))


func speed() -> float:
	return vel.dot(forward())


func aim_at(p: Vector3, delta: float) -> void:
	var l := body.global_transform.affine_inverse() * p - TURRET - Vector3(0, 0.4, 0)
	turret.rotation.y = lerp_angle(turret.rotation.y, atan2(-l.x, -l.z), minf(1.0, delta * 14.0))
	var pitch := clampf(atan2(l.y, Vector2(l.x, l.z).length()), -0.5, 1.25)
	barrel.rotation.x = lerp_angle(barrel.rotation.x, pitch, minf(1.0, delta * 14.0))
	pods.rotation.x = barrel.rotation.x


func recoil() -> void:
	_recoil = 1.0


func damage(amount: float) -> void:
	_since_hit = 0.0
	if shield > 0.0:
		_flash = 1.0
		var used := minf(shield, amount)
		shield -= used
		amount -= used
	hp = maxf(0.0, hp - amount)


## Een klap van opzij of van onder: de carrosserie veert na.
func jolt(force: float) -> void:
	_heave_v -= force * 0.35
	_tilt_v.x += force * randf_range(-0.10, 0.16)
	_tilt_v.y += force * randf_range(-0.14, 0.14)


func step(delta: float) -> void:
	surface = Island.road(position.x, position.z, position.y)
	on_road = not surface.is_empty() and surface.dist < surface.width * 0.5 + 0.7 and absf(surface.y - position.y) < 4.0
	var dirt_road: bool = on_road and Island.roads[surface.road].name == "Guigui"
	paved = on_road and not dirt_road
	var before := vel
	turbo = turbo_on and turbo_left > 0.02 and throttle > 0.1 and fuel > 0.0
	if turbo:
		turbo_left = maxf(0.0, turbo_left - delta * 0.30)
	elif not turbo_on:
		turbo_left = minf(1.0, turbo_left + delta * 0.035)
	var top := (29.0 if paved else 17.0) * (0.82 + power * 0.18) * (1.32 if turbo else 1.0)
	if fuel <= 0.0:
		top = 4.5
	var limit := lerpf(1.0, 0.62, clampf(absf(speed()) / 26.0, 0.0, 1.0))
	_steer = move_toward(_steer, steer * limit, delta * (3.2 if absf(steer) > 0.05 else 5.0))
	slide = 0.0
	if grounded:
		for i in 3:
			_tyres(delta / 3.0, top)
	else:
		yaw += spin * delta
	var old := position
	position.x += vel.x * delta
	position.z += vel.z * delta
	_rails()
	_obstacles(old)
	_settle(delta)
	var acc := (vel - before) / maxf(delta, 0.001)
	_push = _push.lerp(Vector2(acc.dot(forward()), acc.dot(right())).limit_length(24.0), minf(1.0, delta * 14.0))
	_springs(delta)
	_spin -= (speed() if not (brake and absf(speed()) > 1.0) else 0.0) * delta / 0.37
	fuel = maxf(0.0, fuel - (absf(speed()) * 0.0142 + absf(throttle) * 0.07) * delta)
	_since_hit += delta
	if _since_hit > 6.0:
		shield = minf(max_shield, shield + max_shield * 0.12 * delta)


## Vooras en achteras hebben elk hun eigen grip. Wie de achteras laat uitbreken, drift.
func _tyres(dt: float, top: float) -> void:
	var f := forward()
	var r := right()
	var vf := vel.dot(f)
	var vl := vel.dot(r)
	var nn := _basis.y
	var steep := smoothstep(0.80, 0.66, nn.y) * (0.0 if on_road else 1.0)
	var grip := (15.0 if paved else (11.5 if on_road else 9.5)) * (1.0 - steep * 0.8)
	var drive := 0.0
	if throttle > 0.0 and vf > -0.5:
		drive = throttle * (8.6 * (0.8 + power * 0.2) + (9.0 if turbo else 0.0)) * clampf(1.0 - vf / top, -0.35, 1.0) * (1.0 - steep)
	elif throttle < 0.0 and vf < 0.5:
		drive = throttle * 7.0 * clampf(1.0 + vf / 8.0, 0.0, 1.0)
	vf += drive * dt
	if throttle * vf < 0.0:
		vf = move_toward(vf, 0.0, absf(throttle) * minf(21.0, grip * 1.4) * dt)
	elif throttle == 0.0:
		vf = move_toward(vf, 0.0, (1.2 + absf(vf) * 0.10) * dt)
	if not on_road and absf(vf) > 14.5:
		vf = move_toward(vf, signf(vf) * 14.5, 8.0 * dt)
	if brake:
		vf = move_toward(vf, 0.0, 7.5 * dt)
	# Stuurhoek van de voorwielen: scherp bij traag rijden, klein bij hoge snelheid.
	var angle := _steer * lerpf(0.62, 0.17, clampf(absf(vf) / 24.0, 0.0, 1.0))
	# In een slip draaien de voorwielen vanzelf wat mee met de rijrichting.
	if vf > 4.0:
		angle = clampf(angle + atan2(vl, vf) * (0.55 if not brake else 0.25), -0.7, 0.7)
	var front := (vl - spin * AXLE_F) * cos(angle) - vf * sin(angle)
	var rear := vl + spin * AXLE_R
	var rear_grip := grip * (0.30 if brake else (0.92 if absf(throttle) > 0.5 else 1.0))
	var ff := -clampf(front * 13.0, -grip, grip) * 0.5
	var fr := -clampf(rear * 13.0, -rear_grip, rear_grip) * 0.5
	slide = maxf(slide, clampf((absf(rear) - 1.4) / 4.0, 0.0, 1.0))
	if brake and absf(vf) > 6.0:
		slide = maxf(slide, 0.35)
	vl += (ff * cos(angle) + fr) * dt
	vf += ff * sin(-angle) * dt * 0.35
	spin += (-ff * cos(angle) * AXLE_F + fr * AXLE_R) / 2.7 * dt
	spin *= exp(-dt * (0.6 if brake else 1.6))
	if absf(vf) < 1.0:
		spin *= exp(-dt * 8.0)
	yaw += spin * dt
	var f2 := forward()
	var r2 := right()
	# De snelheid zelf draait niet mee: dat doen de banden.
	vel.x = f.x * vf + r.x * vl
	vel.z = f.z * vf + r.z * vl
	# Hellingen trekken aan de camper, maar op een gewone weg blijft hij staan.
	var pull := Vector3(nn.x, 0, nn.z) * 9.8
	if absf(vf) < 0.6 and throttle == 0.0 and (on_road or brake):
		pull = Vector3.ZERO
		if absf(vl) < 0.8:
			vel.x *= exp(-dt * 6.0)
			vel.z *= exp(-dt * 6.0)
	vel += pull * dt * (0.35 + steep * 1.6)
	# Een klein beetje hulp: op gewone snelheid trekt de camper recht.
	if not brake and f2.dot(f) > 0.0:
		vel -= r2 * vel.dot(r2) * minf(1.0, dt * (1.6 if paved else 0.9))


## Vering: de carrosserie hangt met veren en dempers boven de wielen.
func _springs(dt: float) -> void:
	var base := vel.y
	var kick := clampf((base - _base_v) * 0.55, -3.5, 3.5)
	_base_v = base
	_heave_v += -kick - (_heave * 95.0 + _heave_v * 9.0) * dt
	_heave = clampf(_heave + _heave_v * dt, -0.13, 0.15)
	var want := Vector2(-_push.x * 0.0085, _push.y * 0.0115)
	_tilt_v += ((want - _tilt) * 78.0 - _tilt_v * 8.0) * dt
	_tilt_v.x += kick * 0.10
	_tilt = (_tilt + _tilt_v * dt).clamp(Vector2(-0.13, -0.17), Vector2(0.13, 0.17))


func _settle(delta: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var lowest := INF
	for i in 4:
		var w = position + b * (WHEELS[i] * Vector3(1, 0, 1))
		_heights[i] = Island.ground(w.x, w.z, position.y)
		lowest = minf(lowest, _heights[i])
	var fr := (_heights[0] + _heights[1]) * 0.5
	var re := (_heights[2] + _heights[3]) * 0.5
	var ri := (_heights[0] + _heights[2]) * 0.5
	var le := (_heights[1] + _heights[3]) * 0.5
	var g := (fr + re) * 0.5
	var mid := Island.ground(position.x, position.z, position.y)
	if mid > g + 0.25:
		g = mid - 0.25
	vel.y -= 21.0 * delta
	var y := position.y + vel.y * delta
	if y <= g or (grounded and y - g < 0.22 and vel.y < 3.5):
		var climb := clampf((g - position.y) / maxf(delta, 0.001), -14.0, 11.0)
		if not grounded and vel.y - minf(climb, 0.0) < -5.0:
			landed.emit(-(vel.y - minf(climb, 0.0)))
		position.y = g
		vel.y = climb if delta < 0.9 else 0.0
		grounded = true
	else:
		position.y = y
		grounded = false
	if grounded:
		var fwd := Vector3(0, fr - re, -3.44).normalized()
		var side := Vector3(1.74, ri - le, 0).normalized()
		var up := side.cross(fwd).normalized()
		var goal := (b * Basis(fwd.cross(up).normalized(), up, -fwd)).orthonormalized()
		_basis = goal if delta > 0.9 else _basis.slerp(goal, minf(1.0, delta * 13.0)).orthonormalized()
	else:
		_basis = _basis.slerp((b * Basis(Vector3.RIGHT, -0.10)).orthonormalized(), minf(1.0, delta * 1.1)).orthonormalized()
	basis = _basis


func _rails() -> void:
	var r := Island.road(position.x, position.z, position.y)
	if r.is_empty() or r.rails == 0 or absf(r.y - position.y) > 2.2:
		return
	var lim: float = r.width * 0.5 - 0.95
	var s := signf(r.d)
	if not (r.rails & (1 if s > 0 else 2)) or absf(r.d) < lim or absf(r.d) > r.width * 0.5 + 1.6:
		return
	var side := Vector3(-r.dir.z, 0, r.dir.x) * s
	position -= side * (absf(r.d) - lim)
	var out := vel.dot(side)
	if out > 0.0:
		vel -= side * out * 1.18
		spin *= 0.6
		var along := forward().dot(r.dir)
		yaw = lerp_angle(yaw, atan2(-r.dir.x * signf(along), -r.dir.z * signf(along)), 0.06)
		if absf(speed()) > 3.0:
			scraped.emit(position + side * 1.05 + Vector3(0, 0.7, 0))
		if out > 6.0:
			hit.emit(out)


func _obstacles(_old: Vector3) -> void:
	if world == null:
		return
	for k: float in [-1.75, 0.0, 1.75]:
		var c := position + forward() * k
		var push := world.block(c.x, c.z, position.y, 1.05)
		if push == Vector2.ZERO:
			continue
		var n := Vector3(push.x, 0, push.y)
		position += n
		n = n.normalized()
		var into := -vel.dot(n)
		if into > 0.0:
			# Een klap naast het midden doet de camper draaien.
			spin += clampf(n.cross(forward() * k).y * into * -0.10, -1.2, 1.2)
			jolt(into * 0.5)
			vel += n * into * 1.25
			if into > 4.0:
				hit.emit(into)


func animate(delta: float, night: float) -> void:
	body.basis = Basis.from_euler(Vector3(_tilt.x, 0, _tilt.y))
	body.position.y = _heave
	for i in 4:
		var hub := _wheels[i]
		var w: Vector3 = WHEELS[i]
		var rest := global_transform * (w * Vector3(1, 0, 1))
		var off := clampf(_heights[i] - rest.y, -0.10, 0.12) if grounded else -0.10
		hub.position.y = lerpf(hub.position.y, w.y + off, minf(1.0, delta * 18.0))
		hub.basis = Basis(Vector3.UP, -_steer * 0.5 if i < 2 else 0.0) * Basis(Vector3.RIGHT, _spin)
	_recoil = maxf(0.0, _recoil - delta * 12.0)
	parts["Loop"].position.z = _recoil * 0.09
	lamps = move_toward(lamps, 1.0 if night > 0.12 else 0.0, delta * 2.0)
	_head.light_energy = lamps * 55.0
	_head.visible = lamps > 0.01
	for m in _lamp_mats:
		m.emission_energy_multiplier = 0.25 + lamps * 5.0
	if _tail:
		_tail.emission_energy_multiplier = 0.3 + lamps * 0.8 + (2.5 if brake or (throttle < 0.0 and speed() > 1.0) else 0.0)
	paint.set_shader_parameter("night", lamps)
	paint.set_shader_parameter("damage", clampf(1.0 - hp / max_hp, 0.0, 1.0))
	_flash = maxf(0.0, _flash - delta * 2.2)
	_bubble.visible = _flash > 0.01 or (max_shield > 0.0 and _since_hit < 1.0 and shield > 0.0)
	_bubble_mat.set_shader_parameter("power", _flash)
