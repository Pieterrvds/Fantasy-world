class_name Houses
extends Node3D
## Steden en dorpen: 7200 gebouwen op de plek waar er in het echt ook gebouwen staan.

const FIELDS := 9

var material := ShaderMaterial.new()
## Per hokje van 32 meter: [midden, draaiing, breedte, diepte], om tegenaan te botsen.
static var grid := {}
static var _filled := false
## Cirkels waar geen gewone huizen of bomen mogen staan: [midden, straal].
static var keep_out: Array = []


static func free_spot(x: float, z: float, extra := 0.0) -> bool:
	for k: Array in keep_out:
		if absf(k[0].x - x) < 70.0 and k[0].distance_squared_to(Vector2(x, z)) < (k[1] + extra) * (k[1] + extra):
			return false
	return true


func _ready() -> void:
	material.shader = preload("res://shaders/house.gdshader")
	material.set_shader_parameter("noise", preload("res://textures/noise.webp"))
	var plain := _block(false).mesh(material)
	var hut := _block(true).mesh(material)
	var d := FileAccess.get_file_as_bytes("res://data/houses.bin").to_float32_array()
	var groups := {}
	for i in range(0, d.size(), FIELDS):
		if not free_spot(d[i], d[i + 1], 6.0):
			continue
		var k := Vector2i(floori(d[i] / 256.0), floori(d[i + 1] / 256.0))
		if not groups.has(k):
			groups[k] = [[], []]
		groups[k][1 if fmod(absf(d[i] * 3.7), 1.0) > 0.55 and d[i + 8] < 1.5 else 0].append(i)
	fill_grid(d)
	for k: Vector2i in groups:
		for t in 2:
			var list: Array = groups[k][t]
			if list.is_empty():
				continue
			var o := Vector3(k.x * 256.0 + 128.0, d[list[0] + 2], k.y * 256.0 + 128.0)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = hut if t else plain
			mm.instance_count = list.size()
			for j in list.size():
				var i: int = list[j]
				var h := d[i + 7] * 3.0 + 0.7 + 4.0
				var b := Basis(Vector3.UP, d[i + 4]).scaled_local(Vector3(d[i + 5], h, d[i + 6]))
				mm.set_instance_transform(j, Transform3D(b, Vector3(d[i], d[i + 2] - 3.9, d[i + 1]) - o))
				mm.set_instance_custom_data(j, Color(d[i + 7], d[i + 8], fmod(absf(d[i] * 1.37 + d[i + 1] * 2.11), 1.0), 0))
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.position = o
			n.visibility_range_end = 1900.0
			add_child(n)


static func fill_grid(d := PackedFloat32Array()) -> void:
	if _filled:
		return
	_filled = true
	if d.is_empty():
		d = FileAccess.get_file_as_bytes("res://data/houses.bin").to_float32_array()
	for i in range(0, d.size(), FIELDS):
		if not free_spot(d[i], d[i + 1], 6.0):
			continue
		var g := Vector2i(floori(d[i] / 32.0), floori(d[i + 1] / 32.0))
		if not grid.has(g):
			grid[g] = []
		grid[g].append([Vector2(d[i], d[i + 1]), d[i + 4], d[i + 5] * 0.5, d[i + 6] * 0.5, d[i + 2] + d[i + 7] * 3.0])


## Duwt een cirkel uit de gebouwen. Geeft de verschuiving terug.
static func push_out(x: float, z: float, y: float, r: float) -> Vector2:
	var out := Vector2.ZERO
	var g := Vector2i(floori(x / 32.0), floori(z / 32.0))
	for a in range(g.x - 1, g.x + 2):
		for b in range(g.y - 1, g.y + 2):
			var list: Variant = grid.get(Vector2i(a, b))
			if list == null:
				continue
			for h: Array in list:
				var rel: Vector2 = Vector2(x, z) + out - h[0]
				if y > h[4] or absf(rel.x) > 30.0 or absf(rel.y) > 30.0:
					continue
				var q := rel.rotated(h[1])
				var ex: float = h[2] + r - absf(q.x)
				var ez: float = h[3] + r - absf(q.y)
				if ex > 0.0 and ez > 0.0:
					var move := Vector2(signf(q.x) * ex, 0) if ex < ez else Vector2(0, signf(q.y) * ez)
					out += move.rotated(-h[1])
	return out


## Eenheidsblok met dakrand, de onderkant op 0.
func _block(hut: bool) -> MeshKit:
	var k := MeshKit.new()
	k.box(Vector3(0, 0.475, 0), Vector3(1, 0.95, 1), Color.WHITE)
	# Borstwering.
	for s: Array in [[Vector3(0, 0.975, 0.485), Vector3(1, 0.05, 0.03)], [Vector3(0, 0.975, -0.485), Vector3(1, 0.05, 0.03)],
			[Vector3(0.485, 0.975, 0), Vector3(0.03, 0.05, 1)], [Vector3(-0.485, 0.975, 0), Vector3(0.03, 0.05, 1)]]:
		k.box(s[0], s[1], Color.WHITE)
	if hut:
		k.box(Vector3(0.22, 1.05, 0.2), Vector3(0.34, 0.22, 0.32), Color.WHITE)
		k.box(Vector3(-0.28, 1.0, -0.25), Vector3(0.14, 0.12, 0.14), Color.WHITE)
	return k


## Voor een nieuw spel: alles wordt opnieuw geplaatst.
static func reset() -> void:
	grid.clear()
	keep_out.clear()
	_filled = false
