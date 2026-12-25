class_name Flora
extends Node3D
## Zet de planten neer rond de speler: vlakbij volledig, halfver eenvoudig, ver weg als foto's.

## Hoever volledige planten en foto's te zien zijn; de beeldkwaliteit past dit aan.
var near := 72.0
var far := 900.0
const MID := 200.0
const FAR_TILE := {Plants.PINE: 0, Plants.BROAD: 1, Plants.PALM: 2, Plants.CARDON: 3, Plants.DRAGO: 4, Plants.BANANA: 5}
## Grootste maat van elke plant, voor de foto's: halve breedte en hoogte.
const FAR_SIZE := {Plants.PINE: Vector2(4.2, 13.4), Plants.BROAD: Vector2(4.0, 7.4), Plants.PALM: Vector2(4.6, 12.0),
	Plants.CARDON: Vector2(1.5, 3.0), Plants.DRAGO: Vector2(3.8, 7.0), Plants.BANANA: Vector2(3.0, 5.0)}
const SCALE := {Plants.PINE: [0.75, 1.35], Plants.BROAD: [0.7, 1.3], Plants.PALM: [0.7, 1.15], Plants.CARDON: [0.7, 1.5], Plants.SHRUB: [0.7, 1.7],
	Plants.GRASS: [0.6, 1.4], Plants.ROCK: [0.5, 2.3], Plants.AGAVE: [0.7, 1.5], Plants.DRAGO: [0.7, 1.2], Plants.BANANA: [0.8, 1.2]}
const SOLID := {Plants.PINE: 0.45, Plants.BROAD: 0.4, Plants.PALM: 0.45, Plants.DRAGO: 0.65, Plants.ROCK: 0.9}
## Planten die je omver rijdt, met de straal waarbinnen ze geraakt worden.
const SOFT := {Plants.SHRUB: 0.5, Plants.AGAVE: 0.5, Plants.CARDON: 0.7, Plants.BANANA: 0.5}
## Zo ver blijven hoge planten van de rand van de weg, voor vrij zicht.
const VERGE := {Plants.PINE: 6.0, Plants.BROAD: 6.5, Plants.PALM: 3.2, Plants.DRAGO: 6.0, Plants.CARDON: 3.0, Plants.BANANA: 5.0, Plants.SHRUB: 1.4, Plants.ROCK: 1.6, Plants.AGAVE: 1.4}

enum { CARDS = 1, SMALL = 2, FULL = 3 }

static var _bytes: PackedByteArray
static var _offsets: PackedInt32Array
static var _clear: PackedByteArray

var _meshes: Array[ArrayMesh] = []
var _rock_low: ArrayMesh
var _far_mesh: ArrayMesh
## vak -> {deel: [soort weergave, nodes]}; deel 4 is het hele vak, 0 tot 3 zijn de kwarten.
var _shown := {}
## vak -> vier lijsten met planten [soort, plek, draaiing, schaal, plat, multimesh, nummer].
var _lists := {}
## Vaste dingen per vak: [positie, straal, soort] om tegenaan te rijden.
var solids := {}
var _last := Vector3.INF
var _busy := true


func _ready() -> void:
	load_data()
	for k in 10:
		_meshes.append(Plants.build(k))
	var low := MeshKit.new(45)
	low.blob(Vector3(0, 0.35, 0), Vector3(1.0, 0.75, 0.85), Color(0.36, 0.30, 0.25), 0.42, 4, 7, 0.7, -2.0)
	_rock_low = low.mesh(Plants.mat())
	_far_mesh = far_mesh()


static func load_data() -> void:
	if not _bytes.is_empty():
		return
	var raw := FileAccess.get_file_as_bytes("res://data/plants.bin").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var head := (Island.CHUNKS * Island.CHUNKS + 1) * 4
	_offsets = raw.slice(0, head).to_int32_array()
	_bytes = raw.slice(head)
	_clear = FileAccess.get_file_as_bytes("res://data/clear.bin").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)


## Afstand tot de rand van de weg, van -12,7 tot 12,8 meter.
static func off_road(x: float, z: float) -> float:
	var i := clampi(int(round((x + Island.HALF) / Island.CELL)), 0, Island.N - 1)
	var j := clampi(int(round((z + Island.HALF) / Island.CELL)), 0, Island.N - 1)
	return _clear[j * Island.N + i] * 0.1 - 12.7


static func clear_tex() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(Island.N, Island.N, false, Image.FORMAT_L8, _clear))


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
	if not _busy and eye.distance_squared_to(_last) < 16.0:
		return
	_last = eye
	var cx := int((eye.x + Island.HALF) / Island.CHUNK)
	var cz := int((eye.z + Island.HALF) / Island.CHUNK)
	var r := int(far / Island.CHUNK) + 1
	var todo: Array = []
	for z in range(maxi(0, cz - r), mini(Island.CHUNKS, cz + r + 1)):
		for x in range(maxi(0, cx - r), mini(Island.CHUNKS, cx + r + 1)):
			var id := z * Island.CHUNKS + x
			if _offsets[id + 1] == _offsets[id]:
				continue
			var d := _dist(x * Island.CHUNK, z * Island.CHUNK, Island.CHUNK, eye)
			if d >= far:
				continue
			var have: Dictionary = _shown.get(id, {})
			var want := {}
			if d >= near:
				want[4] = SMALL if d < MID else CARDS
				# Rond de grens niet heen en weer wisselen.
				if have.has(4) and have[4][0] == SMALL and d < MID + 25.0:
					want[4] = SMALL
			else:
				for q in 4:
					var e := _dist(x * Island.CHUNK + (q % 2) * 64.0, z * Island.CHUNK + (q / 2) * 64.0, 64.0, eye)
					want[q] = FULL if e < near + (12.0 if have.has(q) and have[q][0] == FULL else 0.0) else SMALL
			var missing := []
			for q: int in want:
				if not have.has(q) or have[q][0] != want[q]:
					missing.append(q)
			if missing.is_empty():
				if have.size() > want.size():
					for q: int in have.keys():
						if not want.has(q):
							_drop(have, q)
			else:
				for q: int in missing:
					todo.append([d, id, q, want[q]])
	for id: int in _shown.keys():
		if _dist((id % Island.CHUNKS) * Island.CHUNK, (id / Island.CHUNKS) * Island.CHUNK, Island.CHUNK, eye) > far + 80.0:
			for q: int in _shown[id].keys():
				_drop(_shown[id], q)
			_shown.erase(id)
			_lists.erase(id)
			solids.erase(id)
	todo.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_busy = not todo.is_empty()
	# Zoveel als er in dit beeldje past: zo hapert het niet bij het rijden.
	var until := Time.get_ticks_usec() + int(1300.0 * budget)
	for t: Array in todo:
		_build(t[1], t[2], t[3])
		if Time.get_ticks_usec() > until:
			break


func _dist(a: float, b: float, w: float, eye: Vector3) -> float:
	a -= Island.HALF
	b -= Island.HALF
	return Vector2(maxf(0.0, maxf(a - eye.x, eye.x - a - w)), maxf(0.0, maxf(b - eye.z, eye.z - b - w))).length()


func _drop(set_: Dictionary, q: int) -> void:
	for n: Node in set_[q][1]:
		n.queue_free()
	set_.erase(q)


## Leest plant `i`: [soort, positie, draaiing, schaal].
static func read(i: int) -> Array:
	var o := i * 6
	var x := _bytes.decode_u16(o) / 65535.0 * Island.HALF * 2.0 - Island.HALF
	var z := _bytes.decode_u16(o + 2) / 65535.0 * Island.HALF * 2.0 - Island.HALF
	var k := _bytes[o + 4]
	var f := _bytes[o + 5] / 255.0
	return [k, Vector3(x, Island.height(x, z) - 0.05, z), f * 97.0, lerpf(SCALE[k][0], SCALE[k][1], fmod(f * 7.3, 1.0)), false, null, 0]


func plants(id: int) -> Array:
	if _lists.has(id):
		return _lists[id]
	var out := [[], [], [], []]
	var hard := []
	var mx := (id % Island.CHUNKS + 0.5) * Island.CHUNK - Island.HALF
	var mz := (id / Island.CHUNKS + 0.5) * Island.CHUNK - Island.HALF
	for i in range(_offsets[id], _offsets[id + 1]):
		var p := read(i)
		var at: Vector3 = p[1]
		if not Houses.free_spot(at.x, at.z) or off_road(at.x, at.z) < VERGE.get(p[0], 0.6):
			continue
		out[(1 if at.x > mx else 0) + (2 if at.z > mz else 0)].append(p)
		if SOLID.has(p[0]) and (p[0] != Plants.ROCK or p[3] > 1.1):
			hard.append([at, SOLID[p[0]] * p[3], p[0]])
	_lists[id] = out
	solids[id] = hard
	return out


func _build(id: int, part: int, mode: int) -> void:
	var all := plants(id)
	var origin := Vector3((id % Island.CHUNKS + 0.5) * Island.CHUNK - Island.HALF, 0, (id / Island.CHUNKS + 0.5) * Island.CHUNK - Island.HALF)
	origin.y = Island.height(origin.x, origin.z)
	var groups := {}
	for q: int in ([0, 1, 2, 3] if part == 4 else [part]):
		for p: Array in all[q]:
			var k: int = p[0]
			if p[4]:
				continue
			if mode != FULL:
				if FAR_TILE.has(k):
					k = 100
				elif mode == CARDS or k == Plants.GRASS:
					continue
			if not groups.has(k):
				groups[k] = []
			groups[k].append(p)
	var nodes := []
	for k: int in groups:
		var list: Array = groups[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = k == 100
		mm.mesh = _far_mesh if k == 100 else (_rock_low if k == Plants.ROCK and mode != FULL else _meshes[k])
		mm.instance_count = list.size()
		for j in list.size():
			var p: Array = list[j]
			var b: Basis
			if k == 100:
				var s: Vector2 = FAR_SIZE[p[0]] * p[3]
				b = Basis(Vector3.UP, p[2]).scaled_local(Vector3(s.x, s.y, s.x))
				mm.set_instance_custom_data(j, Color(FAR_TILE[p[0]], 0, 0, 0))
			elif k == Plants.ROCK:
				b = Basis.from_euler(Vector3(p[2], p[2] * 1.7, p[2] * 0.6)).scaled(Vector3(p[3], p[3] * 0.9, p[3]))
			else:
				b = Basis(Vector3.UP, p[2]).scaled(Vector3.ONE * p[3])
			mm.set_instance_transform(j, Transform3D(b, p[1] - origin))
			if mode == FULL:
				p[5] = mm
				p[6] = j
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.position = origin
		if mode != FULL or k in [Plants.GRASS, Plants.AGAVE]:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		nodes.append(n)
	if not _shown.has(id):
		_shown[id] = {}
	if _shown[id].has(part):
		_drop(_shown[id], part)
	_shown[id][part] = [mode, nodes]


## Rijdt planten plat binnen `r` meter van `at`. Geeft terug wat er geraakt is: [soort, plek, draaiing, schaal].
func trample(at: Vector3, r: float) -> Array:
	var id := int((at.z + Island.HALF) / Island.CHUNK) * Island.CHUNKS + int((at.x + Island.HALF) / Island.CHUNK)
	var out := []
	if not _lists.has(id):
		return out
	var fx := fposmod(at.x + Island.HALF, Island.CHUNK)
	var fz := fposmod(at.z + Island.HALF, Island.CHUNK)
	for p: Array in _lists[id][(1 if fx > 64.0 else 0) + (2 if fz > 64.0 else 0)]:
		if p[4] or not SOFT.has(p[0]):
			continue
		var d: Vector3 = p[1] - at
		var need: float = r + SOFT[p[0]] * p[3]
		if absf(d.x) < need and absf(d.z) < need and absf(d.y) < 2.5:
			p[4] = true
			if p[5] != null:
				(p[5] as MultiMesh).set_instance_transform(p[6], Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
			out.append(p)
	return out


func mesh_of(kind: int) -> ArrayMesh:
	return _meshes[kind]
