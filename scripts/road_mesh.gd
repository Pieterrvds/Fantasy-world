class_name RoadMesh
extends Node3D
## Asfalt, bermen, viaducten en vangrails, in stukken van 160 meter.

const PIECE := 40


func _ready() -> void:
	var asphalt := ShaderMaterial.new()
	asphalt.shader = preload("res://shaders/road.gdshader")
	asphalt.set_shader_parameter("noise", preload("res://textures/noise.webp"))
	asphalt.set_shader_parameter("ground_detail", preload("res://textures/ground_detail.webp"))
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color(0.42, 0.40, 0.375)
	concrete.roughness = 0.95
	concrete.cull_mode = BaseMaterial3D.CULL_DISABLED
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.52, 0.54, 0.56)
	steel.metallic = 0.55
	steel.roughness = 0.45
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	for r: Dictionary in Island.roads:
		var a: int = r.from
		while a < r.to:
			var b: int = mini(a + PIECE, r.to)
			_piece(a, b, r, asphalt, concrete, steel)
			a = b


func _piece(a: int, b: int, r: Dictionary, asphalt: Material, concrete: Material, steel: Material) -> void:
	var origin := Island.pts[(a + b) / 2]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var solid := SurfaceTool.new()
	solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var metal := SurfaceTool.new()
	metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any_solid := false
	var any_metal := false
	var kind := 1.0 if r.name == "Guigui" else 0.0
	for i in range(a, b + 1):
		var t := Island.tangent(i)
		var side := Vector3(-t.z, 0, t.x)
		var hw := Island.widths[i] * 0.5
		var p := Island.pts[i] - origin
		var up := _up(i, side)
		var deck := Island.bridge[i] > 0
		for q: Vector2 in [Vector2(-hw - 2.6, -1.3), Vector2(-hw - 0.7, -0.06), Vector2(-hw, 0.0), Vector2(0, 0.03),
				Vector2(hw, 0.0), Vector2(hw + 0.7, -0.06), Vector2(hw + 2.6, -1.3)]:
			var x := q.x
			if deck and absf(x) > hw + 1.0:
				x = signf(x) * (hw + 0.72)
			v.append(p + side * x + Vector3(0, q.y, 0))
			n.append(up if absf(q.x) < hw + 1.0 else (up + side * signf(x) * 0.7).normalized())
			uv.append(Vector2(q.x, (i - r.from) * 4.0))
			uv2.append(Vector2(hw, kind))
		if i < b:
			var k := (i - a) * 7
			for c in 6:
				idx.append_array([k + c, k + c + 7, k + c + 1, k + c + 1, k + c + 7, k + c + 8])
			var t2 := Island.tangent(i + 1)
			var s2 := Vector3(-t2.z, 0, t2.x)
			var p2 := Island.pts[i + 1] - origin
			var hw2 := Island.widths[i + 1] * 0.5
			for s: float in [1.0, -1.0]:
				var e1 := p + side * s * (hw + 0.72)
				var e2 := p2 + s2 * s * (hw2 + 0.72)
				if deck and Island.bridge[i + 1] > 0:
					any_solid = true
					# Betonnen rand en onderkant van het viaduct.
					_quad(solid, e1 + Vector3(0, 0.55, 0), e2 + Vector3(0, 0.55, 0), e2 - Vector3(0, 1.5, 0), e1 - Vector3(0, 1.5, 0))
					var in1 := e1 - side * s * 0.35 + Vector3(0, 0.55, 0)
					var in2 := e2 - s2 * s * 0.35 + Vector3(0, 0.55, 0)
					_quad(solid, e1 + Vector3(0, 0.55, 0), e2 + Vector3(0, 0.55, 0), in2, in1)
					_quad(solid, in1, in2, in2 - Vector3(0, 0.6, 0), in1 - Vector3(0, 0.6, 0))
					_quad(solid, e1 - Vector3(0, 1.5, 0), e2 - Vector3(0, 1.5, 0), p2 - Vector3(0, 1.5, 0), p - Vector3(0, 1.5, 0))
				var bit := 1 if s > 0 else 2
				if Island.rails[i] & bit and Island.rails[i + 1] & bit:
					any_metal = true
					var g1 := p + side * s * (hw + 0.45)
					var g2 := p2 + s2 * s * (hw2 + 0.45)
					var h0 := 0.75 if deck else 0.42
					_quad(metal, g1 + Vector3(0, h0 + 0.36, 0), g2 + Vector3(0, h0 + 0.36, 0), g2 + Vector3(0, h0 + 0.2, 0) + s2 * s * 0.06, g1 + Vector3(0, h0 + 0.2, 0) + side * s * 0.06)
					_quad(metal, g1 + Vector3(0, h0 + 0.2, 0) + side * s * 0.06, g2 + Vector3(0, h0 + 0.2, 0) + s2 * s * 0.06, g2 + Vector3(0, h0, 0), g1 + Vector3(0, h0, 0))
					var w := t * 0.07
					var o := side * s * 0.08
					_quad(metal, g1 + w + o + Vector3(0, h0 + 0.3, 0), g1 - w + o + Vector3(0, h0 + 0.3, 0), g1 - w + o - Vector3(0, 0.6, 0), g1 + w + o - Vector3(0, 0.6, 0))
			if deck and i % 7 == 0:
				var foot := Island.height(Island.pts[i].x, Island.pts[i].z) - origin.y - 1.0
				if p.y - foot > 5.0:
					any_solid = true
					_pillar(solid, p, foot, t, side, hw)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = idx
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, asphalt)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = origin
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 2600.0
	add_child(mi)
	if any_solid:
		_add(solid, concrete, origin, 2600.0, true)
	if any_metal:
		_add(metal, steel, origin, 420.0, false)


func _add(st: SurfaceTool, mat: Material, origin: Vector3, far: float, shadow: bool) -> void:
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = mat
	m.position = origin
	m.visibility_range_end = far
	if not shadow:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func _up(i: int, side: Vector3) -> Vector3:
	var a := maxi(0, i - 1)
	var b := mini(Island.pts.size() - 1, i + 1)
	if Island.road_of[a] != Island.road_of[b]:
		return Vector3.UP
	return side.cross(Island.pts[b] - Island.pts[a]).normalized() if a != b else Vector3.UP


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for p: Vector3 in [a, b, c, a, c, d]:
		st.set_smooth_group(-1)
		st.add_vertex(p)


func _pillar(st: SurfaceTool, p: Vector3, foot: float, t: Vector3, side: Vector3, hw: float) -> void:
	var c: Array[Vector3] = []
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		c.append(t * s.x * 0.7 + side * s.y * hw * 0.45)
	for k in 4:
		var a := p + c[k] + Vector3(0, -1.4, 0)
		var b := p + c[(k + 1) % 4] + Vector3(0, -1.4, 0)
		_quad(st, a, b, Vector3(b.x, foot, b.z), Vector3(a.x, foot, a.z))
