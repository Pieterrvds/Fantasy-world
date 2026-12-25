class_name Fx
extends Node3D
## Kortstondige effecten uit een vaste voorraad: kogelsporen, stof, vuur en ontploffingen.

static var _quad: QuadMesh
static var _puff := {}
static var _glow: StandardMaterial3D
static var _hard: StandardMaterial3D

var _pool := {}
var _tracers: Array = []
var _next := 0
var _flashes: Array[OmniLight3D] = []
var _flash_i := 0
var _skid := MultiMesh.new()
var _skid_i := 0

const SKIDS := 260


static func ramp(c: Array) -> Gradient:
	var g := Gradient.new()
	var o := PackedFloat32Array()
	var k := PackedColorArray()
	for i in c.size():
		o.append(float(i) / (c.size() - 1))
		k.append(c[i])
	g.offsets = o
	g.colors = k
	return g


static func quad() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
	return _quad


static func puff(add: bool) -> StandardMaterial3D:
	if not _puff.has(add):
		var m := StandardMaterial3D.new()
		m.albedo_texture = preload("res://textures/puff.png")
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
		m.vertex_color_use_as_albedo = true
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_puff[add] = m
	return _puff[add]


static func _solid() -> StandardMaterial3D:
	if _hard == null:
		_hard = StandardMaterial3D.new()
		_hard.vertex_color_use_as_albedo = true
		_hard.roughness = 0.8
	return _hard


static func _chunk(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


static func glow() -> StandardMaterial3D:
	if _glow == null:
		_glow = puff(true).duplicate()
		_glow.albedo_texture = preload("res://textures/glow.png")
	return _glow


func _ready() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.72, 0.3)
	var box := BoxMesh.new()
	box.size = Vector3(0.05, 0.05, 1.0)
	for i in 14:
		var n := MeshInstance3D.new()
		n.mesh = box
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.hide()
		add_child(n)
		_tracers.append([n, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0])
	# Remsporen: een vaste voorraad donkere strookjes op het wegdek.
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.015, 0.014, 0.014, 0.42)
	sm.render_priority = -1
	var pl := PlaneMesh.new()
	pl.size = Vector2(1, 1)
	pl.material = sm
	_skid.transform_format = MultiMesh.TRANSFORM_3D
	_skid.mesh = pl
	_skid.instance_count = SKIDS
	for i in SKIDS:
		_skid.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -200, 0)))
	var sn := MultiMeshInstance3D.new()
	sn.multimesh = _skid
	sn.custom_aabb = AABB(Vector3(-4000, -100, -4000), Vector3(8000, 900, 8000))
	sn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sn)
	for i in 3:
		var l := OmniLight3D.new()
		l.light_energy = 0.0
		l.visible = false
		add_child(l)
		_flashes.append(l)


func _process(delta: float) -> void:
	for t: Array in _tracers:
		if t[3] >= t[4]:
			t[0].visible = false
			continue
		t[3] += 260.0 * delta
		var from: Vector3 = t[1]
		var dir: Vector3 = t[2]
		var a := maxf(0.0, t[3] - 7.0)
		var b := minf(t[3], t[4])
		if b - a < 0.05:
			t[0].visible = false
			continue
		t[0].global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).scaled_local(Vector3(1, 1, b - a)), from + dir * (a + b) * 0.5)
	for l in _flashes:
		l.light_energy = move_toward(l.light_energy, 0.0, delta * (l.light_energy * 9.0 + 3.0))
		l.visible = l.light_energy > 0.05


func skid(from: Vector3, to: Vector3, up: Vector3, wide := 0.2) -> void:
	var d := to - from
	if d.length() < 0.02:
		return
	var z := d.normalized()
	var x := up.cross(z).normalized()
	_skid.set_instance_transform(_skid_i, Transform3D(Basis(x * wide, z.cross(x), z * (d.length() + 0.05)), (from + to) * 0.5 + up * 0.045))
	_skid_i = (_skid_i + 1) % SKIDS


func tracer(from: Vector3, to: Vector3) -> void:
	var t: Array = _tracers[_next]
	_next = (_next + 1) % _tracers.size()
	t[1] = from
	t[2] = (to - from).normalized()
	t[3] = 0.0
	t[4] = from.distance_to(to)
	t[0].visible = true


func flash(p: Vector3, c: Color, energy: float, reach: float) -> void:
	var l := _flashes[_flash_i]
	_flash_i = (_flash_i + 1) % _flashes.size()
	l.position = p
	l.light_color = c
	l.light_energy = energy
	l.omni_range = reach


## Haalt een klaarstaande bron op; elke soort heeft er een paar.
func _get_source(kind: String, count: int) -> CPUParticles3D:
	if not _pool.has(kind):
		_pool[kind] = [0]
		for i in count:
			var p := _make(kind)
			p.one_shot = true
			p.emitting = false
			add_child(p)
			_pool[kind].append(p)
	var l: Array = _pool[kind]
	l[0] = l[0] % (l.size() - 1) + 1
	return l[l[0]]


func burst(kind: String, at: Vector3, dir := Vector3.UP, size := 1.0) -> void:
	var p := _get_source(kind, 6 if kind in ["spark", "blood", "dust", "shell", "muzzle", "chips"] else 3)
	p.position = at
	p.direction = dir
	p.scale = Vector3.ONE * size
	p.restart()


func _make(kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = quad()
	p.local_coords = false
	p.explosiveness = 1.0
	p.particle_flag_rotate_y = false
	p.angle_max = 360.0
	if kind in ["shell", "chips", "planks", "leaves"]:
		p.particle_flag_rotate_y = false
	match kind:
		"spark":
			_set_p(p, 12, 0.35, 45, 3, 9, Vector3(0, -12, 0), 0.05, 0.16, [Color(3, 2, 0.9, 1), Color(2, 0.7, 0.1, 0)], glow())
		"dust":
			_set_p(p, 9, 1.4, 60, 0.6, 2.6, Vector3(0, 0.5, 0), 0.7, 1.9, [Color(0.55, 0.43, 0.3, 0.4), Color(0.55, 0.43, 0.3, 0)], puff(false))
		"blood":  # vonkend magisch stof in plaats van bloed
			_set_p(p, 14, 0.7, 60, 1.5, 5, Vector3(0, -5, 0), 0.12, 0.42, [Color(1.5, 0.35, 0.12, 0.95), Color(0.25, 0.03, 0.03, 0)], puff(false))
		"soul":
			_set_p(p, 26, 1.6, 50, 1, 4.5, Vector3(0, 2.6, 0), 0.12, 0.36, [Color(0.7, 2.0, 2.6, 1), Color(0.2, 0.5, 1.4, 0)], glow())
		"fire":
			_set_p(p, 26, 0.75, 180, 3, 11, Vector3(0, 3, 0), 1.2, 3.4, [Color(3.2, 2.0, 0.7, 1), Color(2.2, 0.6, 0.08, 0.8), Color(0.25, 0.05, 0.02, 0)], puff(true))
		"smoke":
			_set_p(p, 14, 2.4, 180, 1.5, 5, Vector3(0, 1.6, 0), 2, 4.6, [Color(0.14, 0.12, 0.11, 0.75), Color(0.2, 0.18, 0.17, 0)], puff(false))
		"splash":
			_set_p(p, 24, 1.1, 40, 3, 9, Vector3(0, -9, 0), 0.4, 1.3, [Color(0.85, 0.93, 1, 0.7), Color(0.85, 0.93, 1, 0)], puff(false))
		"muzzle":
			_set_p(p, 3, 0.06, 6, 1.5, 6, Vector3.ZERO, 0.35, 0.8, [Color(3.6, 2.6, 1.2, 1), Color(2.4, 1.0, 0.2, 0)], glow())
		"shell":
			_set_p(p, 1, 0.8, 22, 2.4, 3.6, Vector3(0, -11, 0), 1, 1, [Color(0.75, 0.52, 0.2), Color(0.75, 0.52, 0.2)], _solid())
			p.mesh = _chunk(Vector3(0.022, 0.022, 0.07))
		"chips":
			_set_p(p, 7, 0.55, 40, 2, 6, Vector3(0, -13, 0), 0.5, 1.4, [Color(0.38, 0.32, 0.26), Color(0.30, 0.25, 0.2)], _solid())
			p.mesh = _chunk(Vector3(0.05, 0.04, 0.05))
		"planks":
			_set_p(p, 14, 1.5, 70, 3, 8, Vector3(0, -13, 0), 0.6, 1.3, [Color(0.46, 0.31, 0.18), Color(0.34, 0.23, 0.13)], _solid())
			p.mesh = _chunk(Vector3(0.12, 0.04, 0.6))
		"pulp":
			_set_p(p, 20, 0.9, 75, 2, 6, Vector3(0, -12, 0), 0.10, 0.34, [Color(0.95, 0.16, 0.12, 1), Color(0.7, 0.06, 0.06, 0)], puff(false))
		"leaves":
			_set_p(p, 16, 1.3, 65, 2, 6, Vector3(0, -5, 0), 0.6, 1.6, [Color(0.28, 0.38, 0.14), Color(0.20, 0.25, 0.10)], _solid())
			p.mesh = _chunk(Vector3(0.11, 0.012, 0.05))
			p.damping_min = 1.5
			p.damping_max = 3.5
		"stone":
			_set_p(p, 18, 1.2, 70, 3, 10, Vector3(0, -14, 0), 0.2, 0.7, [Color(0.25, 0.21, 0.18, 1), Color(0.25, 0.21, 0.18, 0)], puff(false))
	return p


func _set_p(p: CPUParticles3D, n: int, life: float, spread: float, v0: float, v1: float, g: Vector3, s0: float, s1: float, cols: Array, m: Material) -> void:
	p.amount = n
	p.lifetime = life
	p.spread = spread
	p.initial_velocity_min = v0
	p.initial_velocity_max = v1
	p.gravity = g
	p.scale_amount_min = s0
	p.scale_amount_max = s1
	p.color_ramp = ramp(cols)
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func explosion(at: Vector3, size := 1.0) -> void:
	burst("fire", at, Vector3.UP, size)
	burst("smoke", at + Vector3.UP, Vector3.UP, size)
	burst("stone", at, Vector3.UP, size)
	flash(at + Vector3.UP * 1.5, Color(1.0, 0.6, 0.25), 9.0 * size, 26.0 * size)


## Voortdurende bron (stof van de wielen, drakenvuur): de maker zet `emitting`.
func stream(kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = quad()
	p.local_coords = false
	p.angle_max = 360.0
	p.emitting = false
	match kind:
		"wheel":
			_set_p(p, 26, 1.5, 35, 0.5, 2.0, Vector3(0, 0.6, 0), 0.6, 1.7, [Color(0.58, 0.45, 0.32, 0.0), Color(0.58, 0.45, 0.32, 0.30), Color(0.58, 0.45, 0.32, 0)], puff(false))
		"turbo":
			_set_p(p, 22, 0.22, 7, 4, 8, Vector3.ZERO, 0.16, 0.5, [Color(1.2, 2.2, 3.6, 0.9), Color(2.4, 0.9, 0.2, 0.7), Color(1.4, 0.2, 0.03, 0)], glow())
		"smoke_tyre":
			_set_p(p, 30, 1.1, 40, 0.4, 1.6, Vector3(0, 1.0, 0), 0.6, 2.0, [Color(0.75, 0.74, 0.72, 0.0), Color(0.75, 0.74, 0.72, 0.28), Color(0.75, 0.74, 0.72, 0)], puff(false))
		"breath":
			_set_p(p, 60, 0.9, 9, 24, 34, Vector3(0, -3, 0), 0.9, 3.6, [Color(3.4, 2.4, 1.0, 0.9), Color(2.6, 0.8, 0.12, 0.9), Color(0.4, 0.06, 0.02, 0)], puff(true))
		"trail":
			_set_p(p, 36, 0.9, 20, 0.2, 1.2, Vector3(0, 0.8, 0), 0.5, 1.4, [Color(2.4, 1.2, 0.4, 0.9), Color(0.3, 0.27, 0.25, 0.5), Color(0.3, 0.27, 0.25, 0)], puff(false))
		"engine":
			_set_p(p, 16, 1.6, 25, 0.8, 2.0, Vector3(0, 1.5, 0), 0.6, 1.8, [Color(0.1, 0.1, 0.1, 0.0), Color(0.1, 0.1, 0.1, 0.55), Color(0.1, 0.1, 0.1, 0)], puff(false))
	add_child(p)
	return p
