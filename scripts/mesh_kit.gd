class_name MeshKit
extends RefCounted
## Bouwt gladde, organische meshes: takken, rotsen, bladkaarten en afgeronde blokken.
## Hoekpuntkleur is de albedo; UV verwijst naar de bladatlas.

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var idx := PackedInt32Array()
var rng := RandomNumberGenerator.new()


func _init(s := 1) -> void:
	rng.seed = s


## Tegel uit de atlas; (x, y) loopt van 0 tot 1.
static func tile(t: int, x: float, y: float) -> Vector2:
	return Vector2((t % 4 + 0.01 + x * 0.98) / 4.0, (t / 4 + 0.01 + y * 0.98) / 4.0)


func vert(p: Vector3, nn: Vector3, col: Color, t := Vector2.ZERO) -> int:
	v.append(p)
	n.append(nn)
	c.append(col)
	uv.append(t)
	return v.size() - 1


func face(a: int, b: int, d: int) -> void:
	idx.append_array([a, b, d])


## Buis langs punten met straal per punt.
func tube(path: Array, radii: Array, sides: int, col: Color, t := -1, repeat := 2.0) -> MeshKit:
	var first := v.size()
	var along := 0.0
	for i in path.size():
		var p: Vector3 = path[i]
		var dir: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var a := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.8 else Vector3.FORWARD).normalized()
		var b := dir.cross(a)
		if i > 0:
			along += p.distance_to(path[i - 1])
		for s in sides + 1:
			var w := TAU * s / sides
			var o := a * cos(w) + b * sin(w)
			var y := absf(fposmod(along * 0.18, 2.0) - 1.0)
			vert(p + o * float(radii[i]), o, col, tile(t, float(s) / sides, y) if t >= 0 else Vector2(-1, -1))
	for i in path.size() - 1:
		for s in sides:
			var k := first + i * (sides + 1) + s
			var m := k + sides + 1
			idx.append_array([k, m, k + 1, k + 1, m, m + 1])
	return self


## Bol met ruis: struiken, keien, wolken stof.
func blob(at: Vector3, size: Vector3, col: Color, rough := 0.0, rings := 7, sides := 10, dark := 0.55, tex := -1.0) -> MeshKit:
	var first := v.size()
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.9
	for i in rings + 1:
		var la := PI * i / rings
		for s in sides + 1:
			var lo := TAU * (s % sides) / sides
			var d := Vector3(sin(la) * cos(lo), cos(la), sin(la) * sin(lo))
			var r := 1.0 + rough * noise.get_noise_3dv(d * 2.2) * 2.0
			vert(at + d * r * size, (d / size).normalized(), col * lerpf(dark, 1.1, d.y * 0.5 + 0.5), Vector2(tex, tex))
	for i in rings:
		for s in sides:
			var k := first + i * (sides + 1) + s
			var m := k + sides + 1
			idx.append_array([k, m, k + 1, k + 1, m, m + 1])
	return self


## Bladkaart: vlak van `base` in richting `dir`, met `wide` als halve breedte. Kan doorhangen.
func card(base: Vector3, dir: Vector3, wide: Vector3, t: int, col := Color.WHITE, sag := 0.0, center := Vector3.INF, steps := 1) -> MeshKit:
	var first := v.size()
	var nn := wide.cross(dir).normalized()
	for i in steps + 1:
		var f := float(i) / steps
		var p := base + dir * f + Vector3.DOWN * sag * f * f
		for s: float in [-1.0, 1.0]:
			var q := p + wide * s
			var m := nn if center == Vector3.INF else (q - center).normalized()
			vert(q, m, col, tile(t, s * 0.5 + 0.5, 1.0 - f))
	for i in steps:
		var k := first + i * 2
		idx.append_array([k, k + 2, k + 1, k + 1, k + 2, k + 3])
	return self


## Blok met schuine randen.
func box(at: Vector3, size: Vector3, col: Color, xf := Transform3D.IDENTITY, bevel := 0.0) -> MeshKit:
	var h := size * 0.5
	for ax in 3:
		for s: float in [-1.0, 1.0]:
			var d := Vector3.ZERO
			d[ax] = s
			var a := Vector3.ZERO
			a[(ax + 1) % 3] = 1.0
			var b := d.cross(a)
			var f := v.size()
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var e := a * (h[(ax + 1) % 3] - bevel) * q.x + b * (h[(ax + 2) % 3] - bevel) * q.y
				vert(xf * (at + d * h[ax] + e), (xf.basis * d).normalized(), col, Vector2(-1, -1))
			idx.append_array([f, f + 2, f + 1, f, f + 3, f + 2])
	if bevel > 0.0:
		_bevel(at, h, col, xf, bevel)
	return self


func _bevel(at: Vector3, h: Vector3, col: Color, xf: Transform3D, r: float) -> void:
	for ax in 3:
		var u := (ax + 1) % 3
		var w := (ax + 2) % 3
		for su: float in [-1.0, 1.0]:
			for sw: float in [-1.0, 1.0]:
				var f := v.size()
				for e: float in [-1.0, 1.0]:
					for k in 2:
						var p := Vector3.ZERO
						p[ax] = e * (h[ax] - r)
						p[u] = su * (h[u] - (r if k else 0.0))
						p[w] = sw * (h[w] - (0.0 if k else r))
						var nn := Vector3.ZERO
						nn[w if k else u] = sw if k else su
						vert(xf * (at + p), (xf.basis * nn).normalized(), col, Vector2(-1, -1))
				if su * sw > 0:
					idx.append_array([f, f + 2, f + 1, f + 1, f + 2, f + 3])
				else:
					idx.append_array([f, f + 1, f + 2, f + 1, f + 3, f + 2])
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var s := Vector3(sx, sy, sz)
				var f := v.size()
				for k in 3:
					var p := s * (h - Vector3.ONE * r)
					p[k] = s[k] * h[k]
					var nn := Vector3.ZERO
					nn[k] = s[k]
					vert(xf * (at + p), (xf.basis * nn).normalized(), col, Vector2(-1, -1))
				if sx * sy * sz > 0:
					idx.append_array([f, f + 2, f + 1])
				else:
					idx.append_array([f, f + 1, f + 2])


## Omwentelingslichaam: profiel als [straal, hoogte].
func lathe(at: Vector3, profile: Array, sides: int, col: Color, flat := false) -> MeshKit:
	var first := v.size()
	for i in profile.size():
		var q: Vector2 = profile[i]
		var a: Vector2 = profile[maxi(0, i - 1)]
		var b: Vector2 = profile[mini(profile.size() - 1, i + 1)]
		var sl := Vector2(b.y - a.y, a.x - b.x).normalized()
		for s in sides + 1:
			var w := TAU * s / sides
			vert(at + Vector3(cos(w) * q.x, q.y, sin(w) * q.x), Vector3(cos(w) * sl.x, sl.y, sin(w) * sl.x).normalized(), col, Vector2(-1, -1))
	for i in profile.size() - 1:
		for s in sides:
			var k := first + i * (sides + 1) + s
			var m := k + sides + 1
			idx.append_array([k, m, k + 1, k + 1, m, m + 1])
	return self


func mesh(mat: Material = null) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	if mat != null:
		m.surface_set_material(0, mat)
	return m
