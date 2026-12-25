class_name Terrain
extends Node3D
## Tekent het eiland met een vierboom: dichtbij fijn, ver weg grof.

const ROOT := 8192.0
const GRID := 32

var detail := 1.5
static var _height_tex: ImageTexture

var _mesh: ArrayMesh
var _material := ShaderMaterial.new()
var _used := {}
var _pool: Array[MeshInstance3D] = []
var _last := Vector3.INF
var _ranges := {}


static func height_tex() -> ImageTexture:
	if _height_tex == null:
		_height_tex = ImageTexture.create_from_image(Island.height_image)
	return _height_tex


func _ready() -> void:
	_mesh = _grid()
	var normals := Island.height_image.duplicate() as Image
	normals.bump_map_to_normal_map(1.0 / Island.CELL)
	normals.generate_mipmaps()
	_material.shader = preload("res://shaders/terrain.gdshader")
	_material.set_shader_parameter("heights", height_tex())
	_material.set_shader_parameter("normals", ImageTexture.create_from_image(normals))
	_material.set_shader_parameter("colors", preload("res://textures/ground.webp"))
	_material.set_shader_parameter("ground_detail", preload("res://textures/ground_detail.webp"))
	_material.set_shader_parameter("rock_detail", preload("res://textures/rock_detail.webp"))
	_material.set_shader_parameter("noise", preload("res://textures/noise.webp"))
	_material.set_shader_parameter("half_size", Island.HALF)


## Vierkant van 1 bij 1 met een rokje eromheen dat naden verbergt.
func _grid() -> ArrayMesh:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	var w := GRID + 3
	for j in w:
		for i in w:
			var x := clampi(i - 1, 0, GRID)
			var z := clampi(j - 1, 0, GRID)
			var skirt := x != i - 1 or z != j - 1
			v.append(Vector3(float(x) / GRID, -1.0 if skirt else 0.0, float(z) / GRID))
	for j in w - 1:
		for i in w - 1:
			var a := j * w + i
			idx.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func redo() -> void:
	_last = Vector3.INF


func update(eye: Vector3) -> void:
	if eye.distance_squared_to(_last) < 100.0:
		return
	_last = eye
	var want := {}
	_visit(Vector2(-Island.HALF, -Island.HALF), ROOT, eye, want)
	for k: Vector3 in _used.keys():
		if not want.has(k):
			_used[k].hide()
			_pool.append(_used[k])
			_used.erase(k)
	for k: Vector3 in want:
		if _used.has(k):
			continue
		var m: MeshInstance3D
		if _pool.is_empty():
			m = MeshInstance3D.new()
			m.mesh = _mesh
			m.material_override = _material
			add_child(m)
		else:
			m = _pool.pop_back()
			m.show()
		var mm: Vector2 = want[k]
		m.transform = Transform3D(Basis.from_scale(Vector3(k.z, k.z, k.z)), Vector3(k.x, 0, k.y))
		m.custom_aabb = AABB(Vector3(0, (mm.x - k.z * 0.06) / k.z, 0), Vector3(1, (mm.y - mm.x + k.z * 0.06) / k.z, 1))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k.z <= 256.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_used[k] = m


func _visit(o: Vector2, size: float, eye: Vector3, want: Dictionary) -> void:
	var mm := _range(o, size)
	if mm.y < -20.0:
		return
	var d := Vector3(maxf(0.0, maxf(o.x - eye.x, eye.x - o.x - size)), maxf(0.0, eye.y - mm.y) * 0.7,
		maxf(0.0, maxf(o.y - eye.z, eye.z - o.y - size))).length()
	if size > Island.CHUNK and d < size * detail:
		var h := size * 0.5
		for q: Vector2 in [Vector2.ZERO, Vector2(h, 0), Vector2(0, h), Vector2(h, h)]:
			_visit(o + q, h, eye, want)
		return
	want[Vector3(o.x, o.y, size)] = mm


func _range(o: Vector2, size: float) -> Vector2:
	var key := Vector3(o.x, o.y, size)
	if _ranges.has(key):
		return _ranges[key]
	var a := int((o.x + Island.HALF) / Island.CHUNK)
	var b := int((o.y + Island.HALF) / Island.CHUNK)
	var n := int(size / Island.CHUNK)
	var lo := 1e9
	var hi := -1e9
	var step := maxi(1, n / 16)
	for j in range(b, mini(b + n, Island.CHUNKS), step):
		for i in range(a, mini(a + n, Island.CHUNKS), step):
			var k := (j * Island.CHUNKS + i) * 2
			lo = minf(lo, Island.minmax[k])
			hi = maxf(hi, Island.minmax[k + 1])
	_ranges[key] = Vector2(lo, hi) if step == 1 else Vector2(-42.0, 340.0)
	return _ranges[key]
