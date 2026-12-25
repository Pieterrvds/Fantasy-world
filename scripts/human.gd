class_name Human
extends Node3D
## Pieter of Hilke: laadt het model en beweegt het skelet met wiskunde in plaats van met opnames.

const MODELS := {"pieter": preload("res://models/pieter.glb"), "hilke": preload("res://models/hilke.glb")}

enum { IDLE, SIT, DRIVE }

var skeleton: Skeleton3D
var speed := 0.0
var aim := 0.0  # 0 niet, 1 volledig gericht
var pitch := 0.0
var pose := IDLE
var hand := Node3D.new()
## Hier hangt het geweer: voor de borst, of op de rug.
var gun := Node3D.new()

var _phase := 0.0
var _clock := randf() * 9.0
var _aim := 0.0
var _axes := {}
const TWIST := -0.75
var _speed := 0.0
var _kick := 0.0
var _bones := {}
var _rest := {}
var _parent_rest := {}


func setup(who: String) -> Human:
	var m: Node3D = MODELS[who].instantiate()
	m.rotation.y = PI  # het model kijkt naar +z, wij rijden naar -z
	add_child(m)
	skeleton = m.find_children("*", "Skeleton3D", true, false)[0]
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i)
		_bones[n] = i
		_rest[n] = skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
		var p := skeleton.get_bone_parent(i)
		_parent_rest[n] = skeleton.get_bone_global_rest(p).basis.get_rotation_quaternion() if p >= 0 else Quaternion.IDENTITY
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 1.0
		if mi.name.begins_with("Pony"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED if mat.resource_name in ["haar", "pony", "wimper", "horloge"] else BaseMaterial3D.CULL_BACK
			if mat.albedo_texture and mat.resource_name in ["haar", "pony", "pluk", "wimper"]:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS if mat.resource_name != "wimper" else BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.vertex_color_use_as_albedo = true
			mat.albedo_color = Color.WHITE
			if mat.resource_name in ["stof", "denim"]:
				mat.rim_enabled = true
				mat.rim = 0.25
				mat.rim_tint = 0.8
	var at := BoneAttachment3D.new()
	at.bone_name = "hand_r"
	skeleton.add_child(at)
	at.add_child(hand)
	add_child(gun)
	_relax_fingers()
	animate(0.0)
	return self


func kick() -> void:
	_kick = 1.0


## Draait een bot in modelruimte: x opzij, y omhoog, z naar voren.
func bend(bone: String, e: Vector3) -> void:
	var q := Quaternion.from_euler(e)
	var p: Quaternion = _parent_rest[bone]
	skeleton.set_bone_pose_rotation(_bones[bone], p.inverse() * q * p * _rest[bone])


func _relax_fingers() -> void:
	for s: String in ["l", "r"]:
		var k := 1.0 if s == "l" else -1.0
		for f: String in ["index", "middle", "ring", "pinky"]:
			for j in 3:
				bend("%s_0%d_%s" % [f, j + 1, s], Vector3(0, 0, -k * 0.45))


func animate(delta: float) -> void:
	_clock += delta
	_speed = lerpf(_speed, speed, minf(1.0, delta * 9.0))
	_aim = lerpf(_aim, aim, minf(1.0, delta * 11.0))
	_kick = maxf(0.0, _kick - delta * 7.0)
	if pose != IDLE:
		_sit()
		return
	var run := smoothstep(2.2, 5.5, _speed)
	var move := smoothstep(0.05, 1.2, _speed)
	_phase += delta * lerpf(5.2, 10.4, run) * clampf(_speed / 1.6, 0.5, 1.25)
	var s := sin(_phase)
	var c := cos(_phase)
	var breathe := sin(_clock * 1.7) * 0.014
	var leg := lerpf(0.46, 0.86, run) * move
	var knee := lerpf(0.75, 1.5, run) * move
	var lean := run * 0.2 * (1.0 - _aim * 0.6)
	var bob := absf(c) * lerpf(0.025, 0.07, run) * move
	var hips: int = _bones["pelvis"]
	skeleton.set_bone_pose_position(hips, skeleton.get_bone_rest(hips).origin)
	skeleton.position.y = bob - 0.035 * move - (1.0 - move) * 0.004
	bend("pelvis", Vector3(lean * 0.5, s * 0.1 * move, c * 0.045 * move))
	bend("spine_01", Vector3(lean * 0.4 + breathe, -s * 0.08 * move - _aim * 0.25, -c * 0.03 * move))
	bend("spine_02", Vector3(lean * 0.3 - pitch * _aim * 0.3, -s * 0.1 * move - _aim * 0.25, 0))
	bend("spine_03", Vector3(breathe * 2.0 - pitch * _aim * 0.3, -s * 0.06 * move, 0))
	bend("neck_01", Vector3(-lean * 0.4, s * 0.06 * move + _aim * 0.25, 0))
	bend("head", Vector3(-lean * 0.4 - pitch * _aim * 0.35, sin(_clock * 0.37) * 0.16 * (1.0 - move) * (1.0 - _aim) + _aim * 0.22, 0))
	bend("thigh_l", Vector3(-s * leg - 0.1 * run, 0, -0.085))
	bend("thigh_r", Vector3(s * leg - 0.1 * run, 0, 0.085))
	bend("calf_l", Vector3(maxf(0.0, c + 0.25) * knee * 0.75 + 0.04, 0, 0))
	bend("calf_r", Vector3(maxf(0.0, -c + 0.25) * knee * 0.75 + 0.04, 0, 0))
	bend("foot_l", Vector3(s * 0.22 * move, 0, 0))
	bend("foot_r", Vector3(-s * 0.22 * move, 0, 0))
	# Armen: slingeren of een wapen vasthouden.
	var arm := lerpf(0.42, 0.85, run) * move
	var elbow := lerpf(0.22, 1.45, run)
	var free_l := Quaternion.from_euler(Vector3(s * arm, 0, -0.74 + breathe))
	var free_r := Quaternion.from_euler(Vector3(-s * arm, 0, 0.74 - breathe))
	var up := -pitch * 0.5
	# Rechterhand aan de greep, linkerhand onder de loop.
	var aim_r := Quaternion(Vector3.RIGHT, -0.22 + up + _kick * 0.10) * Quaternion.from_euler(Vector3(0, 0.0, 0.62))
	var aim_l := Quaternion(Vector3.RIGHT, -0.72 + up) * Quaternion.from_euler(Vector3(0, -0.35, -0.66))
	_turn("upperarm_l", free_l.slerp(aim_l, _aim))
	_turn("upperarm_r", free_r.slerp(aim_r, _aim))
	# Handpalmen naar het lichaam in plaats van naar voren.
	var tw := 1.15 * (1.0 - _aim)
	var axis_l := _arm_axis("l")
	var axis_r := _arm_axis("r")
	_turn("lowerarm_l", (Quaternion(Vector3.RIGHT, -elbow) * Quaternion(axis_l, -tw * TWIST)).slerp(Quaternion(Vector3.UP, -0.5) * Quaternion(Vector3.RIGHT, -0.45), _aim))
	_turn("lowerarm_r", (Quaternion(Vector3.RIGHT, -elbow) * Quaternion(axis_r, tw * TWIST)).slerp(Quaternion(Vector3.UP, 0.42) * Quaternion(Vector3.RIGHT, -0.86 - _kick * 0.1), _aim))
	var k := smoothstep(0.35, 0.65, _aim)
	var sh := skeleton.get_bone_global_pose(_bones["spine_03"]).origin
	var chest := Vector3(-sh.x, sh.y + skeleton.position.y, -sh.z)
	var front := Transform3D(Basis(Vector3.RIGHT, pitch), chest + Vector3(0.16, 0.19, -0.42 + _kick * 0.05))
	var back := Transform3D(Basis.from_euler(Vector3(-1.25, 0.0, 0.5)), chest + Vector3(0.02, 0.0, 0.19))
	gun.transform = back.interpolate_with(front, k)
	if _aim > 0.02:
		# Beide handen echt op het wapen: rechts aan de greep, links onder de loop.
		var hold := smoothstep(0.1, 0.8, _aim)
		_reach("r", _to_skeleton(gun.transform * Vector3(0.0, -0.10, 0.10)), Vector3(-0.75, -0.65, -0.35), hold)
		_reach("l", _to_skeleton(gun.transform * Vector3(-0.01, -0.06, -0.24)), Vector3(0.6, -0.8, 0.0), hold)


func _to_skeleton(p: Vector3) -> Vector3:
	return Vector3(-p.x, p.y - skeleton.position.y, -p.z)


## Buigt schouder en elleboog zodat de pols op `goal` uitkomt. `pole` is waar de elleboog heen wijst.
func _reach(side: String, goal: Vector3, pole: Vector3, weight: float) -> void:
	var up: int = _bones["upperarm_" + side]
	var lo: int = _bones["lowerarm_" + side]
	var ha: int = _bones["hand_" + side]
	var a := skeleton.get_bone_global_pose(up).origin
	var r_up := skeleton.get_bone_global_rest(up)
	var r_lo := skeleton.get_bone_global_rest(lo)
	var r_ha := skeleton.get_bone_global_rest(ha)
	var l1 := r_up.origin.distance_to(r_lo.origin)
	var l2 := r_lo.origin.distance_to(r_ha.origin)
	var to := goal - a
	var d := clampf(to.length(), absf(l1 - l2) + 0.02, l1 + l2 - 0.005)
	var dir := to.normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var out := (pole - dir * pole.dot(dir)).normalized()
	var elbow := a + dir * along + out * sqrt(maxf(0.0, l1 * l1 - along * along))
	var q1 := Quaternion((r_lo.origin - r_up.origin).normalized(), (elbow - a).normalized()) * r_up.basis.get_rotation_quaternion()
	var q2 := Quaternion((r_ha.origin - r_lo.origin).normalized(), (a + dir * d - elbow).normalized()) * r_lo.basis.get_rotation_quaternion()
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(up)).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(up, skeleton.get_bone_pose_rotation(up).slerp(parent.inverse() * q1, weight))
	skeleton.set_bone_pose_rotation(lo, skeleton.get_bone_pose_rotation(lo).slerp(q1.inverse() * q2, weight))


func _arm_axis(s: String) -> Vector3:
	if not _axes.has(s):
		_axes[s] = (skeleton.get_bone_global_rest(_bones["hand_" + s]).origin - skeleton.get_bone_global_rest(_bones["lowerarm_" + s]).origin).normalized()
	return _axes[s]


func _turn(bone: String, q: Quaternion) -> void:
	var p: Quaternion = _parent_rest[bone]
	skeleton.set_bone_pose_rotation(_bones[bone], p.inverse() * q * p * _rest[bone])


func _sit() -> void:
	skeleton.position.y = 0.0
	bend("pelvis", Vector3(-0.12, 0, 0))
	bend("spine_01", Vector3(-0.05, 0, 0))
	bend("spine_02", Vector3.ZERO)
	bend("spine_03", Vector3(sin(_clock * 1.6) * 0.02, 0, 0))
	bend("neck_01", Vector3(0.1, 0, 0))
	bend("head", Vector3(0, sin(_clock * 0.5 + (0.0 if pose == DRIVE else 2.0)) * (0.1 if pose == DRIVE else 0.5), 0))
	for s: String in ["l", "r"]:
		var k := 1.0 if s == "l" else -1.0
		bend("thigh_" + s, Vector3(-1.35, 0, k * 0.08))
		bend("calf_" + s, Vector3(1.25, 0, 0))
		bend("foot_" + s, Vector3(0.1, 0, 0))
		if pose == DRIVE:
			_turn("upperarm_" + s, Quaternion(Vector3.RIGHT, -0.75) * Quaternion.from_euler(Vector3(0, 0, -k * 0.7)))
			_turn("lowerarm_" + s, Quaternion(Vector3.RIGHT, -0.75) * Quaternion(Vector3.UP, -k * 0.2))
		else:
			_turn("upperarm_" + s, Quaternion(Vector3.RIGHT, -0.25) * Quaternion.from_euler(Vector3(0, 0, -k * 0.75)))
			_turn("lowerarm_" + s, Quaternion(Vector3.RIGHT, -0.9))
