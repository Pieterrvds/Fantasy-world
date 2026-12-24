class_name Flora
extends Node3D
## Zet de planten neer rond de speler: dichtbij volledig, ver weg als foto's.

const NEAR := 185.0
const FAR := 900.0
const FAR_TILE := {Plants.PINE: 0, Plants.BROAD: 1, Plants.PALM: 2, Plants.CARDON: 3, Plants.DRAGO: 4, Plants.BANANA: 5}
## Grootste maat van elke plant, voor de foto's: halve breedte en hoogte.
const FAR_SIZE := {Plants.PINE: Vector2(4.2, 13.4), Plants.BROAD: Vector2(4.0, 7.4), Plants.PALM: Vector2(4.6, 12.0),
	Plants.CARDON: Vector2(1.5, 3.0), Plants.DRAGO: Vector2(3.8, 7.0), Plants.BANANA: Vector2(3.0, 5.0)}
const SCALE := {Plants.PINE: [0.75, 1.35], Plants.BROAD: [0.7, 1.3], Plants.PALM: [0.7, 1.15], Plants.CARDON: [0.7, 1.5], Plants.SHRUB: [0.7, 1.7],
	Plants.GRASS: [0.6, 1.4], Plants.ROCK: [0.5, 2.3], Plants.AGAVE: [0.7, 1.5], Plants.DRAGO: [0.7, 1.2], Plants.BANANA: [0.8, 1.2]}
const SOLID := {Plants.PINE: 0.45, Plants.BROAD: 0.4, Plants.PALM: 0.45, Plants.DRAGO: 0.65, Plants.ROCK: 0.9}

static var _bytes: PackedByteArray
static var _offsets: PackedInt32Array

var _meshes: Array[ArrayMesh] = []
var _far_mesh: ArrayMesh
var _near := {}
var _distant := {}
## Vaste dingen per vak: [positie, straal] om tegenaan te rijden.
var solids := {}


func _ready() -> void:
	load_data()
	for k in 10:
		_meshes.append(Plants.build(k))
	_far_mesh = far_mesh()


static func load_data() -> void:
	if not _bytes.is_empty():
		return
	var raw := FileAccess.get_file_as_bytes("res://data/plants.bin").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var head := (Island.CHUNKS * Island.CHUNKS + 1) * 4
	_offsets = raw.slice(0, head).to_int32_array()
	_bytes = raw.slice(head)


static func far_mesh() -> ArrayMesh:
	var k := MeshKit.new()
	for d: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var f := k.v.size()
		for q: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]:
			k.vert(d * q.x + Vector3(0, q.y, 0), Vector3.UP, Color.WHITE, Vector2(q.x * 0.5 + 0.5, 1.0 - q.y))
		k.idx.append_array([f, f + 2, f + 1, f + 1, f + 2, f + 3])
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/far_plant.gdshader")
	if ResourceLoader.exists("res://textures/far_plants.png"):
		m.set_shader_parameter("atlas", load("res://textures/far_plants.png"))
	return k.mesh(m)


func update(eye: Vector3, budget := 1.0) -> void:
	var cx := int((eye.x + Island.HALF) / Island.CHUNK)
	var cz := int((eye.z + Island.HALF) / Island.CHUNK)
	var r := int(FAR / Island.CHUNK) + 1
	var todo: Array = []
	for z in range(maxi(0, cz - r), mini(Island.CHUNKS, cz + r + 1)):
		for x in range(maxi(0, cx - r), mini(Island.CHUNKS, cx + r + 1)):
			var id := z * Island.CHUNKS + x
			if _offsets[id + 1] == _offsets[id]:
				continue
			var d := _dist(x, z, eye)
			if d < NEAR and not _near.has(id):
				todo.append([d, id, true])
			elif d >= NEAR and d < FAR and not _distant.has(id) and not _near.has(id):
				todo.append([d + 200.0, id, false])
	todo.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for t: Array in todo.slice(0, maxi(1, int(budget * 2.0))):
		if t[2]:
			_make_near(t[1])
		else:
			_make_far(t[1])
	for id: int in _near.keys():
		if _dist(id % Island.CHUNKS, id / Island.CHUNKS, eye) > NEAR + 40.0:
			_drop(_near, id)
			solids.erase(id)
			_make_far(id)
	for id: int in _distant.keys():
		if _near.has(id) or _dist(id % Island.CHUNKS, id / Island.CHUNKS, eye) > FAR + 80.0:
			_drop(_distant, id)


func _dist(x: int, z: int, eye: Vector3) -> float:
	var a := x * Island.CHUNK - Island.HALF
	var b := z * Island.CHUNK - Island.HALF
	return Vector2(maxf(0.0, maxf(a - eye.x, eye.x - a - Island.CHUNK)), maxf(0.0, maxf(b - eye.z, eye.z - b - Island.CHUNK))).length()


func _drop(set_: Dictionary, id: int) -> void:
	for n: Node in set_[id]:
		n.queue_free()
	set_.erase(id)


## Leest plant `i`: [soort, positie, draaiing, schaal].
static func read(i: int) -> Array:
	var o := i * 6
	var x := _bytes.decode_u16(o) / 65535.0 * Island.HALF * 2.0 - Island.HALF
	var z := _bytes.decode_u16(o + 2) / 65535.0 * Island.HALF * 2.0 - Island.HALF
	var k := _bytes[o + 4]
	var f := _bytes[o + 5] / 255.0
	return [k, Vector3(x, Island.height(x, z) - 0.05, z), f * 97.0, lerpf(SCALE[k][0], SCALE[k][1], fmod(f * 7.3, 1.0))]


func _make_near(id: int) -> void:
	var groups := {}
	var hard := []
	for i in range(_offsets[id], _offsets[id + 1]):
		var p := read(i)
		if not Houses.free_spot(p[1].x, p[1].z):
			continue
		if not groups.has(p[0]):
			groups[p[0]] = []
		groups[p[0]].append(p)
		if SOLID.has(p[0]) and (p[0] != Plants.ROCK or p[3] > 1.1):
			hard.append([p[1], SOLID[p[0]] * p[3], p[0]])
	solids[id] = hard
	var nodes := []
	var origin := _center(id)
	for k: int in groups:
		var list: Array = groups[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _meshes[k]
		mm.instance_count = list.size()
		for j in list.size():
			var p: Array = list[j]
			var b := Basis(Vector3.UP, p[2]).scaled(Vector3.ONE * p[3])
			if k == Plants.ROCK:
				b = Basis.from_euler(Vector3(p[2], p[2] * 1.7, p[2] * 0.6)).scaled(Vector3(p[3], p[3] * 0.9, p[3]))
			mm.set_instance_transform(j, Transform3D(b, p[1] - origin))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.position = origin
		if k in [Plants.GRASS, Plants.AGAVE]:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		nodes.append(n)
	_near[id] = nodes


func _make_far(id: int) -> void:
	if _distant.has(id):
		return
	var list := []
	for i in range(_offsets[id], _offsets[id + 1]):
		if FAR_TILE.has(int(_bytes[i * 6 + 4])):
			var p := read(i)
			if Houses.free_spot(p[1].x, p[1].z):
				list.append(p)
	_distant[id] = []
	if list.is_empty():
		return
	var origin := _center(id)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _far_mesh
	mm.instance_count = list.size()
	for j in list.size():
		var p: Array = list[j]
		var s: Vector2 = FAR_SIZE[p[0]] * p[3]
		mm.set_instance_transform(j, Transform3D(Basis(Vector3.UP, p[2]).scaled_local(Vector3(s.x, s.y, s.x)), p[1] - origin))
		mm.set_instance_custom_data(j, Color(FAR_TILE[p[0]], 0, 0, 0))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.position = origin
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	_distant[id] = [n]


func _center(id: int) -> Vector3:
	var x := (id % Island.CHUNKS + 0.5) * Island.CHUNK - Island.HALF
	var z := (id / Island.CHUNKS + 0.5) * Island.CHUNK - Island.HALF
	return Vector3(x, Island.height(x, z), z)
