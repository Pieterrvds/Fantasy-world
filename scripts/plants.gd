class_name Plants
extends RefCounted
## De planten van Gran Canaria.

enum { PINE, BROAD, PALM, CARDON, SHRUB, GRASS, ROCK, AGAVE, DRAGO, BANANA }

static var material: ShaderMaterial


static func mat() -> ShaderMaterial:
	if material == null:
		material = ShaderMaterial.new()
		material.shader = preload("res://shaders/plant.gdshader")
		material.set_shader_parameter("atlas", preload("res://textures/foliage.png"))
		material.set_shader_parameter("rock_detail", preload("res://textures/rock_detail.webp"))
	return material


static func build(kind: int) -> ArrayMesh:
	var k := MeshKit.new(kind * 7 + 3)
	match kind:
		PINE: _pine(k)
		BROAD: _broad(k)
		PALM: _palm(k)
		CARDON: _cardon(k)
		SHRUB: _shrub(k)
		GRASS: _grass(k)
		ROCK: k.blob(Vector3(0, 0.35, 0), Vector3(1.0, 0.75, 0.85), Color(0.36, 0.30, 0.25), 0.42, 10, 14, 0.7, -2.0)
		AGAVE: _agave(k)
		DRAGO: _drago(k)
		BANANA: _banana(k)
	return k.mesh(mat())


static func _pine(k: MeshKit) -> void:
	k.tube([Vector3(0, -0.6, 0), Vector3(0.05, 1.0, 0), Vector3(0.15, 6.0, 0.1), Vector3(0, 12.4, 0)], [0.42, 0.32, 0.22, 0.05], 7, Color.WHITE, 8)
	for i in 30:
		var f := i / 29.0
		var y := lerpf(4.2, 12.2, f)
		var a := i * 2.4
		var l := lerpf(3.5, 1.1, pow(f, 1.3)) * k.rng.randf_range(0.8, 1.12)
		var d := Vector3(cos(a), lerpf(0.12, 0.8, f), sin(a)).normalized()
		var side := d.cross(Vector3.UP).normalized()
		var shade := Color.WHITE * lerpf(0.72, 1.12, f)
		var o := Vector3(0, y - 1.5, 0)
		k.card(Vector3(0, y, 0) + d * 0.1, d * l, (side + Vector3.UP * k.rng.randf_range(-0.3, 0.3)).normalized() * l * 0.52, 0, shade, l * 0.12, o)
		k.card(Vector3(0, y, 0) + d * 0.1, d * l * 0.95, (side * 0.35 + Vector3.UP).normalized() * l * 0.42, 0, shade * 0.93, l * 0.08, o)


static func _broad(k: MeshKit) -> void:
	k.tube([Vector3(0, -0.5, 0), Vector3(0.1, 1.2, 0), Vector3(0, 3.6, 0.1)], [0.36, 0.26, 0.15], 6, Color.WHITE, 11)
	for i in 5:
		var a := i * 1.3
		k.tube([Vector3(0.05, 2.2, 0), Vector3(cos(a) * 1.3, 4.0, sin(a) * 1.3)], [0.13, 0.05], 5, Color.WHITE, 11)
	for i in 34:
		var la := acos(1.0 - 1.45 * (i + 0.5) / 34.0)
		var lo := i * 2.39996
		var d := Vector3(sin(la) * cos(lo), cos(la), sin(la) * sin(lo))
		var p := Vector3(0, 4.0, 0) + d * Vector3(2.3, 1.75, 2.3) * k.rng.randf_range(0.75, 1.05)
		var x := d.cross(Vector3.UP + Vector3.RIGHT * 0.1).normalized().rotated(d, k.rng.randf() * TAU)
		var y := d.cross(x)
		var s := k.rng.randf_range(1.0, 1.45)
		k.card(p - y * s, y * s * 2.0, x * s, 1, Color.WHITE * lerpf(0.6, 1.15, d.y * 0.5 + 0.5), 0.0, Vector3(0, 3.2, 0))


static func _palm(k: MeshKit) -> void:
	var path := []
	var rad := []
	for i in 9:
		var f := i / 8.0
		path.append(Vector3(sin(f * 1.4) * 0.7, f * 9.0 - 0.4, 0))
		rad.append(lerpf(0.42, 0.27, f) + (0.05 if i % 2 else 0.0) + (0.12 if i == 8 else 0.0))
	k.tube(path, rad, 9, Color.WHITE, 9)
	var top: Vector3 = path[8]
	k.blob(top - Vector3(0, 0.3, 0), Vector3(0.55, 0.75, 0.55), Color(0.42, 0.33, 0.2), 0.2, 5, 8)
	for i in 46:
		var f := i / 45.0
		var a := i * 2.39996
		var d := Vector3(cos(a), lerpf(1.7, -0.75, f), sin(a)).normalized()
		var l := k.rng.randf_range(3.2, 4.2)
		var side := d.cross(Vector3.UP).normalized()
		k.card(top, d * l, (side + Vector3.UP * k.rng.randf_range(-0.5, 0.5)).normalized() * 0.62, 2, Color.WHITE * lerpf(1.12, 0.66, f), lerpf(1.5, 1.0, f) * l * 0.34, top - Vector3(0, 1.6, 0), 5)


static func _cardon(k: MeshKit) -> void:
	for i in 19:
		var a := i * 2.39996
		var r := 0.16 * sqrt(i) * 1.3
		var h := k.rng.randf_range(1.5, 2.7) * (1.0 - r * 0.33)
		var b := Vector3(cos(a) * r, -0.1, sin(a) * r)
		var o := Vector3(cos(a), 0, sin(a))
		var g := Color(0.30, 0.40, 0.25) * k.rng.randf_range(0.8, 1.2)
		k.tube([b, b + o * r * 0.6 + Vector3(0, 0.45, 0), b + o * r * 0.75 + Vector3(0, h * 0.7, 0), b + o * r * 0.8 + Vector3(0, h, 0), b + o * r * 0.8 + Vector3(0, h + 0.07, 0)],
			[0.08, 0.125, 0.125, 0.09, 0.0], 5, g)


static func _shrub(k: MeshKit) -> void:
	for i in 5:
		var a := i * PI / 5.0 + 0.2
		var s := k.rng.randf_range(0.75, 1.0)
		k.card(Vector3(0, -0.12, 0), Vector3(cos(a + 1.5) * 0.15, 1.15 * s, sin(a + 1.5) * 0.15), Vector3(cos(a), 0, sin(a)) * 0.85 * s, 4, Color.WHITE, 0.0, Vector3(0, -0.8, 0))


static func _grass(k: MeshKit) -> void:
	for i in 4:
		var a := i * PI / 4.0
		k.card(Vector3(cos(a + 1.5), 0, sin(a + 1.5)) * 0.1 - Vector3(0, 0.05, 0), Vector3(0, 0.75, 0), Vector3(cos(a), 0, sin(a)) * 0.55, 3, Color.WHITE, 0.0, Vector3(0, -1.5, 0))


static func _agave(k: MeshKit) -> void:
	for i in 20:
		var a := i * 2.39996
		var f := i / 19.0
		var d := Vector3(cos(a), lerpf(1.7, 0.25, f), sin(a)).normalized()
		var s := d.cross(Vector3.UP).normalized()
		var col := Color(0.36, 0.45, 0.38) * k.rng.randf_range(0.85, 1.15)
		var up := s.cross(d)
		var p := d * 0.08
		var a0 := k.vert(p - s * 0.07, up, col * 0.7, Vector2(-1, -1))
		k.vert(p + s * 0.07, up, col * 0.7, Vector2(-1, -1))
		k.vert(p + d * 0.5 - s * 0.10 + up * -0.03, up, col, Vector2(-1, -1))
		k.vert(p + d * 0.5 + s * 0.10 + up * -0.03, up, col, Vector2(-1, -1))
		k.vert(p + d * 1.15 + up * -0.08, up, col * 0.8, Vector2(-1, -1))
		k.idx.append_array([a0, a0 + 2, a0 + 1, a0 + 1, a0 + 2, a0 + 3, a0 + 2, a0 + 4, a0 + 3])


static func _drago(k: MeshKit) -> void:
	k.tube([Vector3(0, -0.5, 0), Vector3(0, 1.0, 0), Vector3(0, 3.0, 0)], [0.62, 0.46, 0.5], 8, Color.WHITE, 9)
	for i in 9:
		var a := i * 2.39996
		var r := 0.6 + sqrt(i) * 0.75
		var tip := Vector3(cos(a) * r, 5.3 - r * 0.33, sin(a) * r)
		k.tube([Vector3(0, 2.8, 0), Vector3(cos(a) * r * 0.55, 4.0, sin(a) * r * 0.55), tip], [0.3, 0.19, 0.15], 6, Color.WHITE, 9)
		for j in 4:
			var b := j * PI / 4.0
			var x := Vector3(cos(b), 0.0, sin(b)) * 1.05
			var y := (Vector3(-sin(b), 0, cos(b)) * 0.7 + Vector3.UP * 0.75).normalized() * 1.05
			k.card(tip - y + Vector3(0, 0.25, 0), y * 2.0, x, 6, Color.WHITE, 0.0, tip - Vector3(0, 1.4, 0))


static func _banana(k: MeshKit) -> void:
	k.tube([Vector3(0, -0.2, 0), Vector3(0, 2.2, 0)], [0.2, 0.12], 7, Color.WHITE, 10)
	for i in 10:
		var a := i * 2.39996
		var d := Vector3(cos(a), k.rng.randf_range(0.7, 1.6), sin(a)).normalized()
		k.card(Vector3(0, 2.0, 0), d * 2.5, d.cross(Vector3.UP).normalized() * 0.8, 5, Color.WHITE * k.rng.randf_range(0.8, 1.1), 1.1, Vector3(0, 1, 0), 4)
