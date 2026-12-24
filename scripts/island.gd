class_name Island
extends RefCounted
## Het echte Gran Canaria op schaal 1:8: hoogte, wegen, plekken en gebouwen.
## Weet niets van het scherm, zodat de tests het ook kunnen gebruiken.

const N := 1793
const CELL := 4.0
const HALF := CELL * (N - 1) / 2.0
const CHUNK := 128.0
const CHUNKS := 56
const HASH := 16.0

static var heights: PackedFloat32Array
static var height_image: Image
static var minmax: PackedFloat32Array
static var data: Dictionary
static var places: Array = []
static var stations: Array = []
## Alle wegpunten achter elkaar: positie, breedte, brug, en bij welke weg ze horen.
static var pts: PackedVector3Array
static var widths: PackedFloat32Array
static var bridge: PackedByteArray
static var rails: PackedByteArray
static var road_of: PackedInt32Array
static var roads: Array = []  # {name, from, to}
static var ring_len := 0.0
static var _hash := {}


static func load_all() -> void:
	if not heights.is_empty():
		return
	var raw := FileAccess.get_file_as_bytes("res://data/height.bin").decompress(N * N * 4, FileAccess.COMPRESSION_GZIP)
	height_image = Image.create_from_data(N, N, false, Image.FORMAT_RF, raw)
	heights = raw.to_float32_array()
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	minmax = PackedFloat32Array(data.minmax)
	places = data.places
	stations = data.stations
	for r: Dictionary in data.roads:
		var p: Array = r.p
		var first := pts.size()
		for i in range(0, p.size(), 5):
			pts.append(Vector3(p[i], p[i + 1], p[i + 2]))
			widths.append(p[i + 3])
			bridge.append(int(p[i + 4]))
			road_of.append(roads.size())
		roads.append({"name": r.name, "from": first, "to": pts.size() - 1})
	for i in pts.size():
		var k := Vector2i(floori(pts[i].x / HASH), floori(pts[i].z / HASH))
		if not _hash.has(k):
			_hash[k] = PackedInt32Array()
		_hash[k].append(i)
	ring_len = roads[0].to * 4.0
	_find_rails()


static func _find_rails() -> void:
	rails.resize(pts.size())
	for r: Dictionary in roads:
		for i in range(r.from, r.to + 1):
			var t := tangent(i)
			var side := Vector3(-t.z, 0, t.x)
			var bits := 0
			for s: int in [0, 1]:
				var out := side * (1.0 if s == 0 else -1.0)
				var edge := pts[i] + out * (widths[i] * 0.5 + 8.0)
				if bridge[i] or height(edge.x, edge.z) < pts[i].y - 4.2:
					bits |= 1 << s
			if bits and not _clear_of_others(i, r):
				bits = 0
			rails[i] = bits


static func _clear_of_others(i: int, r: Dictionary) -> bool:
	if i - r.from < 5 or r.to - i < 5:
		return false
	var p := pts[i]
	for st: Dictionary in stations:
		if absf(st.x - p.x) < 45.0 and absf(st.z - p.z) < 45.0:
			return false
	var cx := floori(p.x / HASH)
	var cz := floori(p.z / HASH)
	for x in range(cx - 1, cx + 2):
		for z in range(cz - 1, cz + 2):
			for j: int in _hash.get(Vector2i(x, z), PackedInt32Array()):
				if road_of[j] != road_of[i] and Vector2(pts[j].x - p.x, pts[j].z - p.z).length() < 17.0 and absf(pts[j].y - p.y) < 6.0:
					return false
	return true


## Hoogte van de grond, precies zoals de driehoeken getekend worden.
static func height(x: float, z: float) -> float:
	var fx := clampf((x + HALF) / CELL, 0.0, N - 1.001)
	var fz := clampf((z + HALF) / CELL, 0.0, N - 1.001)
	var i := int(fx)
	var j := int(fz)
	fx -= i
	fz -= j
	var k := j * N + i
	var a := heights[k]
	var b := heights[k + 1]
	var c := heights[k + N]
	var d := heights[k + N + 1]
	if fx + fz < 1.0:
		return a + (b - a) * fx + (c - a) * fz
	return d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)


static func normal(x: float, z: float, e := 2.5) -> Vector3:
	return Vector3(height(x - e, z) - height(x + e, z), 2.0 * e, height(x, z - e) - height(x, z + e)).normalized()


static func tangent(i: int) -> Vector3:
	var a := i - 1 if i > 0 and road_of[i - 1] == road_of[i] else i
	var b := i + 1 if i + 1 < pts.size() and road_of[i + 1] == road_of[i] else i
	var t := pts[b] - pts[a]
	t.y = 0.0
	return t.normalized()


## Dichtstbijzijnde weg, of een lege lijst als er geen weg in de buurt is.
## Geeft {i, d (met teken: + is rechts), y, width, dir, bridge}.
static func road(x: float, z: float, y := INF, only := -1) -> Dictionary:
	var cx := floori(x / HASH)
	var cz := floori(z / HASH)
	var best := -1
	var best_d := 1e9
	for gx in range(cx - 1, cx + 2):
		for gz in range(cz - 1, cz + 2):
			var list: Variant = _hash.get(Vector2i(gx, gz))
			if list == null:
				continue
			for i: int in list:
				if only >= 0 and road_of[i] != only:
					continue
				var p := pts[i]
				var d := (p.x - x) * (p.x - x) + (p.z - z) * (p.z - z) + road_of[i] * 0.01
				if y != INF and absf(p.y - y) > 7.0:
					d += 300.0
				if d < best_d:
					best_d = d
					best = i
	if best < 0:
		return {}
	# Projecteer op het stukje weg voor of na dit punt.
	var out := {}
	var bd := 1e9
	for s: int in [-1, 0]:
		var a := best + s
		var b := a + 1
		if a < 0 or b >= pts.size() or road_of[a] != road_of[best] or road_of[b] != road_of[best]:
			continue
		var pa := pts[a]
		var ab := pts[b] - pa
		var l2 := ab.x * ab.x + ab.z * ab.z
		if l2 < 0.0001:
			continue
		var f := ((x - pa.x) * ab.x + (z - pa.z) * ab.z) / l2
		var g := clampf(f, 0.0, 1.0)
		var dx := x - pa.x - ab.x * g
		var dz := z - pa.z - ab.z * g
		var d := dx * dx + dz * dz
		if d < bd:
			bd = d
			var l := sqrt(l2)
			var dir := Vector3(ab.x / l, 0, ab.z / l)
			out = {"i": a, "f": g, "d": -dir.z * dx + dir.x * dz, "dist": sqrt(d), "y": pa.y + ab.y * g,
				"width": lerpf(widths[a], widths[b], g), "dir": dir, "bridge": bridge[a] > 0 and bridge[b] > 0,
				"rails": rails[a] & rails[b], "road": road_of[a]}
	return out


## Waar je op staat: wegdek, brug of terrein. `y` is je huidige hoogte.
static func ground(x: float, z: float, y := INF) -> float:
	var h := height(x, z)
	var r := road(x, z, y)
	if r.is_empty():
		return h
	return ground_with(r, h, y)


static func ground_with(r: Dictionary, h: float, y: float) -> float:
	var edge: float = r.dist - r.width * 0.5
	if edge > 2.2 or (r.bridge and y != INF and y < r.y - 3.0):
		return h
	if r.bridge:
		return r.y if edge < 0.7 else h
	return lerpf(r.y, h, smoothstep(0.5, 2.2, edge))


static func ring_point(s: float) -> Vector3:
	var f := clampf(s / 4.0, 0.0, roads[0].to - 0.001)
	return pts[int(f)].lerp(pts[int(f) + 1], f - int(f))


static func ring_dir(s: float) -> Vector3:
	return tangent(clampi(int(s / 4.0), 0, roads[0].to))


static func place(key: String) -> Dictionary:
	for p: Dictionary in places:
		if p.key == key:
			return p
	return {}
