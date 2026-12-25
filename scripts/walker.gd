class_name Walker
extends Node3D
## Pieter of Hilke te voet: lopen, springen, volgen en neergaan.

var who := ""
var human := Human.new()
var vel := Vector3.ZERO
var yaw := 0.0
var hp := 100.0
var down := 0.0  # seconden tot hij of zij weer opstaat
var grounded := true
var world: World
var muzzle := Node3D.new()
var cool := 0.0
var _side := 1.0
var _hurt_at := 99.0


func setup(name_: String) -> Walker:
	who = name_
	_side = 1.0 if name_ == "pieter" else -1.0
	add_child(human)
	human.setup(name_)
	human.gun.add_child(_rifle())
	muzzle.position = Vector3(0, 0.03, -0.72)
	human.gun.add_child(muzzle)
	return self


static func _rifle() -> MeshInstance3D:
	var k := MeshKit.new()
	var steel := Color(0.10, 0.10, 0.11)
	var wood := Color(0.26, 0.14, 0.07)
	k.box(Vector3(0, 0.02, -0.08), Vector3(0.055, 0.09, 0.42), steel, Transform3D.IDENTITY, 0.012)
	k.tube([Vector3(0, 0.03, -0.28), Vector3(0, 0.03, -0.70)], [0.018, 0.016], 8, steel)
	k.tube([Vector3(0, 0.03, -0.60), Vector3(0, 0.03, -0.71)], [0.027, 0.027], 8, steel)
	k.box(Vector3(0, 0.0, -0.36), Vector3(0.05, 0.05, 0.22), wood, Transform3D.IDENTITY, 0.012)
	k.box(Vector3(0, -0.02, 0.24), Vector3(0.045, 0.11, 0.26), wood, Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3.ZERO), 0.012)
	k.box(Vector3(0, -0.065, 0.06), Vector3(0.036, 0.19, 0.05), wood, Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3.ZERO), 0.01)
	k.box(Vector3(0, -0.085, -0.12), Vector3(0.034, 0.20, 0.06), steel, Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3.ZERO), 0.008)
	k.tube([Vector3(0, 0.095, 0.02), Vector3(0, 0.095, -0.18)], [0.022, 0.026], 10, steel)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.45
	m.metallic = 0.3
	var n := MeshInstance3D.new()
	n.mesh = k.mesh(m)
	return n


func alive() -> bool:
	return down <= 0.0


func hurt(amount: float) -> void:
	hp = maxf(0.0, hp - amount)
	_hurt_at = 0.0


func step(delta: float, wish: Vector3, speed: float, jump := false) -> void:
	_hurt_at += delta
	if _hurt_at > 7.0 and alive():
		hp = minf(100.0, hp + delta * 5.0)
	if not alive():
		wish = Vector3.ZERO
	var flat := Vector3(vel.x, 0, vel.z).lerp(wish.limit_length(1.0) * speed, minf(1.0, delta * (11.0 if grounded else 2.5)))
	var old := position
	position.x += flat.x * delta
	position.z += flat.z * delta
	if world:
		var p := world.block(position.x, position.z, position.y, 0.36)
		position.x += p.x
		position.z += p.y
	var g := Island.ground(position.x, position.z, position.y)
	# Te steil of te diep water: niet verder.
	if grounded and (g - old.y > maxf(0.9 * Vector2(position.x - old.x, position.z - old.z).length() * 1.7, 0.0) + 0.35 or g < -1.0):
		position.x = old.x
		position.z = old.z
		g = Island.ground(position.x, position.z, position.y)
		flat *= 0.2
	if jump and grounded and alive():
		vel.y = 5.6
		grounded = false
	if grounded and position.y - g < 0.5:
		position.y = lerpf(position.y, g, minf(1.0, delta * 20.0)) if g < position.y else g
		vel.y = 0.0
	else:
		grounded = false
		vel.y -= 15.0 * delta
		position.y += vel.y * delta
		if position.y <= g:
			if vel.y < -13.0:
				hurt((-vel.y - 13.0) * 6.0)
			position.y = g
			grounded = true
	vel = Vector3(flat.x, vel.y, flat.z)


func face(delta: float, to: float, rate := 10.0) -> void:
	yaw = lerp_angle(yaw, to, minf(1.0, delta * rate))
	rotation.y = yaw


func animate(delta: float) -> void:
	human.speed = Vector2(vel.x, vel.z).length()
	if down > 0.0:
		human.rotation.x = lerp_angle(human.rotation.x, 1.45, minf(1.0, delta * 6.0))
		human.position.y = lerpf(human.position.y, 0.14, minf(1.0, delta * 6.0))
		human.speed = 0.0
		human.aim = 0.0
	else:
		human.rotation.x = lerp_angle(human.rotation.x, 0.0, minf(1.0, delta * 5.0))
		human.position.y = lerpf(human.position.y, 0.0, minf(1.0, delta * 5.0))
	human.animate(delta)


## Loopt mee met `lead` en blijft uit zijn of haar vuurlijn.
func follow(delta: float, lead: Vector3, lead_yaw: float, foe: Beast) -> void:
	var b := Basis(Vector3.UP, lead_yaw)
	var spot := lead + b * Vector3(1.9 * _side, 0, 1.5)
	var to := (spot - position) * Vector3(1, 0, 1)
	var d := to.length()
	if d > 45.0:
		position = spot
		position.y = Island.ground(spot.x, spot.z, lead.y + 1.0)
		vel = Vector3.ZERO
		return
	var wish := to.normalized() * clampf((d - 0.7) / 2.0, 0.0, 1.0)
	step(delta, wish, 6.6 if d > 4.0 else 3.4)
	if not alive():
		return
	if foe:
		var t := foe.center() - position - Vector3(0, 1.4, 0)
		face(delta, atan2(-t.x, -t.z))
		human.aim = 1.0
		human.pitch = atan2(t.y, Vector2(t.x, t.z).length())
	else:
		human.aim = 0.0
		if Vector2(vel.x, vel.z).length() > 0.4:
			face(delta, atan2(-vel.x, -vel.z), 8.0)
