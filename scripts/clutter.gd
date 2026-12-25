class_name Clutter
extends Node3D
## Grasjes en steentjes vlak rond de speler. De plaatsing gebeurt volledig in de shader.

var _parts: Array = []


func _ready() -> void:
	var clear_map := Flora.clear_tex()
	var tuft := MeshKit.new(3)
	for i in 3:
		var a := i * PI / 3.0
		tuft.card(Vector3(0, -0.04, 0), Vector3(cos(a + 1.5) * 0.10, 0.66, sin(a + 1.5) * 0.10), Vector3(cos(a), 0, sin(a)) * 0.34, 3, Color.WHITE)
	var pebble := MeshKit.new(4)
	pebble.blob(Vector3(0, 0.05, 0), Vector3(0.22, 0.14, 0.18), Color.WHITE, 0.4, 3, 6, 0.8)
	for s in 2:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/clutter.gdshader")
		m.set_shader_parameter("heights", Terrain.height_tex())
		m.set_shader_parameter("clear_map", clear_map)
		m.set_shader_parameter("colors", preload("res://textures/ground.webp"))
		m.set_shader_parameter("atlas", preload("res://textures/foliage.png"))
		m.set_shader_parameter("stone", float(s))
		m.set_shader_parameter("area", 84.0 if s == 0 else 60.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = (tuft if s == 0 else pebble).mesh(m)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11 + s
		mm.instance_count = 3600 if s == 0 else 900
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf_range(0.6, 1.5) if s == 0 else pow(rng.randf(), 2.0) * 1.5 + 0.3, rng.randf()))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.custom_aabb = AABB(Vector3(-60, -80, -60), Vector3(120, 160, 120))
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		_parts.append([n, m])


func amount(n: int) -> void:
	visible = n > 0
	_parts[0][0].multimesh.visible_instance_count = n
	_parts[1][0].multimesh.visible_instance_count = n / 4


func update(eye: Vector3) -> void:
	for p: Array in _parts:
		p[0].position = eye
		p[1].set_shader_parameter("eye", eye)
