class_name Landmarks
extends Node3D
## Bezienswaardigheden: echt, maar groter en een beetje betoverd.

const FONT := preload("res://fonts/BarlowCondensed-SemiBold.woff2")
const CREAM := Color(0.74, 0.68, 0.57)
const WHITE := Color(0.80, 0.78, 0.73)
const BASALT := Color(0.21, 0.19, 0.18)
const OCHRE := Color(0.50, 0.33, 0.19)

var solid := StandardMaterial3D.new()
var rock := ShaderMaterial.new()
var gloss := StandardMaterial3D.new()
var _noise := FastNoiseLite.new()
var _lamps: Array[StandardMaterial3D] = []
var _beam: Node3D
var _sails: Node3D
var _floaters: Array = []
var _lights: Array = []  # [positie, kleur, bereik, sterkte, alleen 's nachts]
var _pool_lights: Array[OmniLight3D] = []
var _clock := 0.0
var plane: Node3D


var falls: Array[Vector3] = []


func _ready() -> void:
	solid.vertex_color_use_as_albedo = true
	solid.vertex_color_is_srgb = true
	solid.roughness = 0.9
	solid.albedo_color = Color(1.12, 1.10, 1.06)
	solid.albedo_texture = preload("res://textures/plaster.webp")
	solid.uv1_triplanar = true
	solid.uv1_world_triplanar = true
	solid.uv1_scale = Vector3.ONE * 0.06
	gloss.vertex_color_use_as_albedo = true
	gloss.vertex_color_is_srgb = true
	gloss.roughness = 0.28
	gloss.metallic = 0.25
	gloss.albedo_color = Color(0.8, 0.8, 0.8)
	rock = _rock_mat(Color.BLACK)
	_noise.frequency = 0.05
	_airport()
	for s: Dictionary in Island.stations:
		_station(s)
	_faro()
	_nublo()
	_dedo()
	_cathedral()
	_arucas()
	_teror()
	_mogan()
	_falls()
	_window()
	_viewpoint()
	_bones()
	_cross()
	_bandama()
	_balancing()
	_caves()
	_signs()
	for i in 5:
		var o := OmniLight3D.new()
		o.shadow_enabled = false
		o.visible = false
		add_child(o)
		_pool_lights.append(o)


func update(eye: Vector3, delta: float, night: float) -> void:
	_clock += delta
	for m in _lamps:
		m.emission_energy_multiplier = 0.35 + night * 2.6
	if _beam:
		_beam.rotation.y += delta * 0.55
		_beam.visible = night > 0.05
	if _sails:
		_sails.rotate_object_local(Vector3.BACK, delta * 0.5)
	for f: Array in _floaters:
		f[0].position.y = f[1] + sin(_clock * f[2] + f[3]) * f[4]
		f[0].rotation.y += delta * 0.04
	# Vijf echte lampen verhuizen steeds naar de dichtstbijzijnde lichtpunten.
	_lights.sort_custom(func(a: Array, b: Array) -> bool: return a[0].distance_squared_to(eye) < b[0].distance_squared_to(eye))
	for i in mini(_pool_lights.size(), _lights.size()):
		var l: Array = _lights[i]
		var o := _pool_lights[i]
		o.position = l[0]
		o.light_color = l[1]
		o.omni_range = l[2]
		o.light_energy = l[3] * (night if l[4] else 0.35 + night * 0.65)
		o.visible = o.light_energy > 0.02 and l[0].distance_to(eye) < 160.0


# --- gereedschap

func _rock_mat(vein: Color, bands := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/rock.gdshader")
	m.set_shader_parameter("detail", preload("res://textures/rock_detail.webp"))
	m.set_shader_parameter("noise", preload("res://textures/noise.webp"))
	m.set_shader_parameter("vein", vein)
	m.set_shader_parameter("bands", bands)
	return m


func _lamp(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c.darkened(0.4)
	m.emission_enabled = true
	m.emission = c
	_lamps.append(m)
	return m


func _put(m: Mesh, p := Vector3.ZERO, yaw := 0.0, far := 1600.0, parent: Node3D = self) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.position = p
	n.rotation.y = yaw
	n.visibility_range_end = far
	parent.add_child(n)
	return n


func _text(s: String, p: Vector3, yaw: float, size: float, c: Color, parent: Node3D = self) -> Label3D:
	var l := Label3D.new()
	l.text = s
	l.font = FONT
	l.font_size = 96
	l.pixel_size = size / 96.0
	l.outline_size = 0
	l.modulate = c
	l.position = p
	l.rotation.y = yaw
	l.double_sided = false
	l.shaded = false
	l.visibility_range_end = 260.0
	parent.add_child(l)
	return l


static func block(x: float, z: float, rot: float, w: float, d: float, top: float) -> void:
	var g := Vector2i(floori(x / 32.0), floori(z / 32.0))
	if not Houses.grid.has(g):
		Houses.grid[g] = []
	Houses.grid[g].append([Vector2(x, z), rot, w * 0.5, d * 0.5, top])


func _clear(p: Vector3, r: float) -> void:
	Houses.keep_out.append([Vector2(p.x, p.z), r])


func _at(key: String) -> Vector3:
	var p := Island.place(key)
	return Vector3(p.x, Island.height(p.x, p.z), p.z)


## Rotsnaald of blok: profiel [straal, hoogte] met ruis en verticale spleten.
func crag(profile: Array, seed_: int, rough := 0.22, col := OCHRE, sides := 30, steps := 26, squash := 1.0) -> ArrayMesh:
	_noise.seed = seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var h0: float = profile[0].y
	var h1: float = profile[-1].y
	var pts: Array[Vector3] = []
	var size: float = maxf(profile[0].x, (h1 - h0) * 0.3)
	for i in steps + 1:
		var y := lerpf(h0, h1, float(i) / steps)
		var r := 0.0
		for k in profile.size() - 1:
			if y >= profile[k].y - 0.001 and y <= profile[k + 1].y + 0.001:
				var f: float = (y - profile[k].y) / maxf(0.001, profile[k + 1].y - profile[k].y)
				r = lerpf(profile[k].x, profile[k + 1].x, f)
				break
		for s in sides:
			var a := TAU * s / sides
			var q := Vector3(cos(a), 0, sin(a))
			var n1 := _noise.get_noise_3d(q.x * 24.0, y / size * 9.0, q.z * 24.0)
			var n2 := _noise.get_noise_3d(q.x * 70.0 + 50.0, y / size * 26.0, q.z * 70.0)
			var rr := r * (1.0 + rough * (n1 * 2.2 + n2 * 0.9))
			pts.append(Vector3(q.x * rr, y + n2 * size * 0.05 * (0.0 if i == 0 else 1.0), q.z * rr * squash))
	for i in steps:
		for s in sides:
			var a := i * sides + s
			var b := i * sides + (s + 1) % sides
			var c := a + sides
			var d := b + sides
			for t: int in [a, c, b, b, c, d]:
				var sh := 0.86 + 0.28 * _noise.get_noise_3dv(pts[t] * 3.0 / size * 5.0)
				st.set_color(Color(col.r * sh, col.g * sh, col.b * sh))
				st.add_vertex(pts[t])
	for s in sides:
		for t: int in [steps * sides + s, -1, steps * sides + (s + 1) % sides]:
			st.set_color(col)
			st.add_vertex(Vector3(0, h1 + size * 0.03, 0) if t < 0 else pts[t])
	st.index()
	st.generate_normals()
	return st.commit()


# --- plekken

func _airport() -> void:
	var r: Dictionary = Island.data.runway
	var d := Vector3(r.dir[0], 0, r.dir[1])
	var side := Vector3(-d.z, 0, d.x)
	var c := Vector3(r.x, r.y + 0.06, r.z)
	var yaw := atan2(-d.x, -d.z)
	var k := MeshKit.new()
	var L := 390.0
	k.box(Vector3.ZERO, Vector3(24, 0.08, L), Color(0.17, 0.17, 0.18))
	for i in 24:
		k.box(Vector3(0, 0.05, -L * 0.46 + i * L * 0.04), Vector3(0.5, 0.02, 8), Color(0.8, 0.8, 0.78))
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * 11.2, 0.05, 0), Vector3(0.35, 0.02, L), Color(0.8, 0.8, 0.78))
		for i in 8:
			k.box(Vector3(-8.0 + i * 2.28, 0.05, s * L * 0.475), Vector3(1.0, 0.02, 12), Color(0.8, 0.8, 0.78))
	_put(k.mesh(solid), c, yaw)
	var lk := MeshKit.new()
	for i in 28:
		for s: float in [-1.0, 1.0]:
			lk.box(Vector3(s * 12.4, 0.25, -L * 0.5 + i * L / 27.0), Vector3(0.22, 0.4, 0.22), Color.WHITE)
	_put(lk.mesh(_lamp(Color(1.0, 0.86, 0.55))), c, yaw, 900)
	# Het vliegtuig waarmee ze aankwamen.
	plane = Node3D.new()
	add_child(plane)
	var ring := Island.ring_point(10.0)
	var to_ring := signf((ring - c).dot(side))
	plane.position = c + side * to_ring * 26.0 - d * 55.0
	plane.position.y = Island.height(plane.position.x, plane.position.z) + 0.1
	plane.rotation.y = yaw + 0.5 * to_ring
	_put(_plane_mesh().mesh(gloss), Vector3.ZERO, 0, 1500, plane)
	_text("FANTASY AIR", Vector3(2.02, 4.5, -3.0), PI / 2, 1.3, Color(0.93, 0.5, 0.16), plane)
	_text("FANTASY AIR", Vector3(-2.02, 4.5, -3.0), -PI / 2, 1.3, Color(0.93, 0.5, 0.16), plane)
	block(plane.position.x, plane.position.z, plane.rotation.y, 4.5, 30, plane.position.y + 8)
	# Aankomsthal met toren, langs de weg.
	var rd := Island.ring_dir(10.0)
	var out := Vector3(-rd.z, 0, rd.x)
	if (c - ring).dot(out) < 0.0:
		out = -out
	var h := ring + out * 21.0 + rd * 34.0
	h.y = Island.height(h.x, h.z)
	var hy := atan2(out.x, out.z)
	var t := MeshKit.new()
	t.box(Vector3(0, 0.5, 0), Vector3(44, 9, 15), Color(0.72, 0.71, 0.68))
	t.box(Vector3(0, 5.2, -1.5), Vector3(48, 0.7, 21), Color(0.86, 0.85, 0.82), Transform3D.IDENTITY, 0.2)
	for i in 9:
		t.tube([Vector3(-20 + i * 5, -2, -10.5), Vector3(-20 + i * 5, 5, -10.5)], [0.22, 0.22], 8, Color(0.75, 0.75, 0.74))
	t.lathe(Vector3(27, -2, 3), [Vector2(2.2, 0), Vector2(1.9, 17), Vector2(3.6, 19), Vector2(3.6, 19.4)], 20, Color(0.80, 0.79, 0.76))
	t.lathe(Vector3(27, -2, 3), [Vector2(3.9, 22.6), Vector2(3.7, 23.3), Vector2(0.1, 23.9)], 20, Color(0.86, 0.85, 0.82))
	_put(t.mesh(solid), h, hy)
	var g := MeshKit.new()
	g.box(Vector3(0, 2.2, -7.56), Vector3(41, 4.2, 0.1), Color(0.1, 0.14, 0.17))
	g.lathe(Vector3(27, -2, 3), [Vector2(3.5, 19.4), Vector2(3.8, 22.6)], 20, Color(0.08, 0.12, 0.15))
	_put(g.mesh(gloss), h, hy)
	_text("GRAN CANARIA  ·  AEROPUERTO", h + Basis(Vector3.UP, hy) * Vector3(0, 6.6, -11.8), hy + PI, 2.0, Color(1, 0.93, 0.78))
	block(h.x, h.z, hy, 44, 15, h.y + 6)
	_clear(h, 30.0)
	_clear(plane.position, 24.0)
	block(h.x + cos(hy) * 27 + sin(hy) * 3, h.z - sin(hy) * 27 + cos(hy) * 3, hy, 4, 4, h.y + 24)
	_lights.append([h + Vector3(0, 4, 0) - out * 13.0, Color(1.0, 0.85, 0.6), 24.0, 2.5, true])


func _plane_mesh() -> MeshKit:
	var k := MeshKit.new()
	var w := Color(0.84, 0.85, 0.87)
	var o := Color(0.93, 0.47, 0.14)
	k.tube([Vector3(0, 3.3, -16.5), Vector3(0, 3.45, -16.0), Vector3(0, 3.7, -14.5), Vector3(0, 3.9, -12), Vector3(0, 3.9, 6), Vector3(0, 4.3, 12), Vector3(0, 4.9, 16.5)], [0.05, 0.75, 1.5, 1.98, 1.98, 1.35, 0.25], 22, w)
	for s: float in [-1.0, 1.0]:
		_wing(k, Vector3(s * 1.4, 3.1, -3.4), Vector3(s * 16.5, 4.4, 5.0), 5.8, 1.5, 0.55, w)
		_wing(k, Vector3(s * 0.6, 4.7, 12.6), Vector3(s * 6.2, 5.1, 16.0), 3.0, 1.2, 0.25, w)
		k.tube([Vector3(s * 5.4, 2.25, -4.2), Vector3(s * 5.4, 2.25, -3.6), Vector3(s * 5.4, 2.3, -1), Vector3(s * 5.4, 2.4, 0.4)], [0.95, 1.08, 1.0, 0.55], 18, o)
		k.tube([Vector3(s * 2.4, 3.0, 0.8), Vector3(s * 2.4, 0.4, 0.8)], [0.14, 0.12], 8, Color(0.3, 0.3, 0.3))
		k.tube([Vector3(s * 2.1, 0.5, 0.8), Vector3(s * 2.8, 0.5, 0.8)], [0.5, 0.5], 14, Color(0.06, 0.06, 0.06))
		for i in 22:
			k.box(Vector3(s * 1.945, 4.25, -10.5 + i * 0.95), Vector3(0.05, 0.42, 0.28), Color(0.07, 0.09, 0.12))
		k.box(Vector3(s * 0.62, 4.5, -14.35), Vector3(0.9, 0.42, 0.5), Color(0.05, 0.07, 0.1), Transform3D.IDENTITY)
	_wing(k, Vector3(0, 5.3, 11.6), Vector3(0, 11.0, 16.4), 4.4, 2.0, 0.3, o)
	k.tube([Vector3(0, 2.6, -12), Vector3(0, 0.4, -12)], [0.12, 0.1], 8, Color(0.3, 0.3, 0.3))
	k.tube([Vector3(-0.25, 0.38, -12), Vector3(0.25, 0.38, -12)], [0.38, 0.38], 14, Color(0.06, 0.06, 0.06))
	return k


func _wing(k: MeshKit, a: Vector3, b: Vector3, ca: float, cb: float, th: float, col: Color) -> void:
	var up := (b - a).cross(Vector3.BACK).normalized()
	var rows := []
	for e: Array in [[a, ca, th], [b, cb, th * 0.35]]:
		var row := []
		for q: Vector2 in [Vector2(0, 0), Vector2(0.15, 0.5), Vector2(0.45, 0.45), Vector2(1, 0), Vector2(0.45, -0.3), Vector2(0.15, -0.4)]:
			row.append(e[0] + Vector3(0, 0, q.x * e[1]) + up * q.y * e[2])
		rows.append(row)
	for i in 6:
		var j := (i + 1) % 6
		var p: Array = [rows[0][i], rows[0][j], rows[1][j], rows[1][i]]
		var n: Vector3 = (p[1] - p[0]).cross(p[3] - p[0]).normalized()
		var mid: Vector3 = (p[0] + p[1] + p[2] + p[3]) * 0.25
		var ax := (a + b) * 0.5 + Vector3(0, 0, (ca + cb) * 0.25)
		var flip := n.dot(mid - ax) < 0.0
		var f := k.v.size()
		for q: Vector3 in p:
			k.vert(q, -n if flip else n, col, Vector2(-1, -1))
		if flip:
			k.idx.append_array([f, f + 1, f + 2, f, f + 2, f + 3])
		else:
			k.idx.append_array([f, f + 2, f + 1, f, f + 3, f + 2])


## Tankstation: luifel met pompen, winkel en prijzenmast. Het plein is 52 bij 30 meter.
func _station(s: Dictionary) -> void:
	var d := Vector3(s.dir[0], 0, s.dir[1])
	var o := Vector3(s.x, s.y - 0.08, s.z)
	var yaw := atan2(-d.x, -d.z) + (PI if s.side < 0 else 0.0)  # +x wijst weg van de weg
	var b := Basis(Vector3.UP, yaw)
	_clear(o, 31.0)
	var n := Node3D.new()
	n.position = o
	n.rotation.y = yaw
	add_child(n)
	var red := Color(0.72, 0.24, 0.08)
	var k := MeshKit.new()
	k.box(Vector3(0, 0.0, 0), Vector3(29, 0.14, 50), Color(0.27, 0.265, 0.26))
	for z: float in [-9.0, 9.0]:
		k.tube([Vector3(-2, 0, z), Vector3(-2, 5.3, z)], [0.28, 0.28], 12, Color(0.8, 0.8, 0.78))
		k.box(Vector3(-2, 0.18, z), Vector3(1.6, 0.22, 7), Color(0.62, 0.6, 0.55), Transform3D.IDENTITY, 0.05)
	k.box(Vector3(-2, 5.65, 0), Vector3(12, 0.75, 27), Color(0.86, 0.84, 0.79), Transform3D.IDENTITY, 0.12)
	k.box(Vector3(-2, 5.65, 0), Vector3(12.15, 0.28, 27.15), red)
	for z: float in [-10.6, -7.4, 7.4, 10.6]:
		k.box(Vector3(-2, 1.1, z), Vector3(0.75, 1.75, 1.15), Color(0.83, 0.82, 0.78), Transform3D.IDENTITY, 0.07)
		k.box(Vector3(-2, 2.1, z), Vector3(0.6, 0.3, 1.2), red, Transform3D.IDENTITY, 0.05)
		for q: float in [-1.0, 1.0]:
			k.tube([Vector3(-2 + q * 0.42, 1.5, z + 0.4), Vector3(-2 + q * 0.75, 0.75, z + 0.5), Vector3(-2 + q * 0.6, 0.6, z + 0.2), Vector3(-2 + q * 0.43, 1.3, z - 0.3)], [0.035, 0.035, 0.035, 0.05], 6, Color(0.05, 0.05, 0.05))
	# Winkel achteraan.
	k.box(Vector3(10.6, 1.9, 2), Vector3(7, 4.2, 20), CREAM)
	k.box(Vector3(10.4, 4.15, 2), Vector3(8, 0.4, 21), red, Transform3D.IDENTITY, 0.06)
	k.tube([Vector3(-12.6, 0, -21), Vector3(-12.6, 9.2, -21)], [0.24, 0.2], 10, Color(0.7, 0.7, 0.7))
	k.box(Vector3(-12.6, 7.4, -21), Vector3(0.5, 4.4, 3.0), red, Transform3D.IDENTITY, 0.1)
	for i in 5:
		k.box(Vector3(9.0 + i * 0.9 - 2.2, 0.5, -11.5), Vector3(0.7, 0.9, 0.7), [Color(0.2, 0.3, 0.42), Color(0.5, 0.36, 0.1)][i % 2], Transform3D.IDENTITY, 0.08)
	_put(k.mesh(solid), Vector3.ZERO, 0, 900, n)
	var l := MeshKit.new()
	for z: float in [-9.0, 0.0, 9.0]:
		l.box(Vector3(-4.4, 5.25, z), Vector3(1.0, 0.06, 2.4), Color.WHITE)
		l.box(Vector3(0.4, 5.25, z), Vector3(1.0, 0.06, 2.4), Color.WHITE)
	l.box(Vector3(7.05, 2.0, 2), Vector3(0.06, 2.3, 15), Color.WHITE)
	_put(l.mesh(_lamp(Color(1.0, 0.88, 0.66))), Vector3.ZERO, 0, 900, n)
	for q: float in [-1.0, 1.0]:
		_text(String(s.name).to_upper(), Vector3(-12.6 + q * 0.27, 8.6, -21), q * PI / 2, 0.62, Color.WHITE, n)
		_text("GASOLINERA\nAGUA · TALLER", Vector3(-12.6 + q * 0.27, 7.0, -21), q * PI / 2, 0.55, Color(1, 0.9, 0.75), n)
	_text("GASOLINERA " + String(s.name).to_upper(), Vector3(-8.12, 5.66, 0), -PI / 2, 0.75, Color.WHITE, n)
	for z: float in [-9.0, 9.0]:
		var p := o + b * Vector3(-2, 0, z)
		block(p.x, p.z, yaw, 1.6, 6.6, o.y + 2.5)
	var h := o + b * Vector3(10.6, 0, 2)
	block(h.x, h.z, yaw, 7, 20, o.y + 4)
	_lights.append([o + b * Vector3(-3, 4.4, -5), Color(1.0, 0.86, 0.62), 22.0, 2.6, true])
	_lights.append([o + b * Vector3(-3, 4.4, 7), Color(1.0, 0.86, 0.62), 22.0, 2.6, true])


func _faro() -> void:
	var p := _at("faro")
	_clear(p, 14.0)
	var k := MeshKit.new()
	k.box(Vector3(0, 1.5, 0), Vector3(15, 7, 11), WHITE, Transform3D.IDENTITY, 0.1)
	k.box(Vector3(0, 5.2, 0), Vector3(15.6, 0.4, 11.6), Color(0.45, 0.42, 0.38))
	k.lathe(Vector3(0, 0, 0), [Vector2(3.6, 0), Vector2(3.4, 6), Vector2(2.7, 26), Vector2(3.4, 27), Vector2(3.4, 28.2), Vector2(1.9, 28.3), Vector2(1.9, 29.0)], 28, Color(0.77, 0.73, 0.65))
	k.lathe(Vector3(0, 0, 0), [Vector2(2.2, 32.2), Vector2(1.6, 33.6), Vector2(0.2, 34.6), Vector2(0.08, 36)], 24, Color(0.25, 0.3, 0.3))
	_put(k.mesh(solid), p, 0.4, 3500)
	var g := MeshKit.new()
	g.lathe(Vector3.ZERO, [Vector2(1.6, 29.0), Vector2(1.6, 32.2)], 16, Color.WHITE)
	_put(g.mesh(_lamp(Color(1.0, 0.9, 0.6))), p, 0, 3500)
	block(p.x, p.z, 0.4, 15, 11, p.y + 5)
	_beam = Node3D.new()
	_beam.position = p + Vector3(0, 30.6, 0)
	add_child(_beam)
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.vertex_color_use_as_albedo = true
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.disable_fog = true
	for s: float in [-1.0, 1.0]:
		var c := MeshKit.new()
		c.tube([Vector3(0, 0, s * 1.5), Vector3(0, -1, s * 60), Vector3(0, -4, s * 190)], [0.5, 4.0, 13.0], 14, Color.WHITE)
		for i in c.c.size():
			c.c[i] = Color(1.0, 0.85, 0.5, [0.16, 0.06, 0.0][i / 15])
		_put(c.mesh(bm), Vector3.ZERO, 0, 3500, _beam).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Roque Nublo en El Fraile, met gloeiende aders: hier slapen de rotstrollen.
func _nublo() -> void:
	var p := _at("nublo")
	var m := crag([Vector2(15, -8), Vector2(12, 3), Vector2(8.4, 9), Vector2(9.6, 20), Vector2(9.9, 34), Vector2(8.8, 46), Vector2(6.8, 53), Vector2(2.8, 56)], 5, 0.20, Color(0.56, 0.38, 0.22), 40, 40, 0.8)
	var v := _rock_mat(Color(1.0, 0.36, 0.06))
	_put(m, p, 0.5, 6000).material_override = v
	block(p.x, p.z, 0.5, 18, 15, p.y + 50)
	var f := p + Vector3(-27, 0, 12)
	f.y = Island.height(f.x, f.z)
	_put(crag([Vector2(7, -6), Vector2(5, 4), Vector2(3.4, 12), Vector2(3.8, 18), Vector2(2.4, 23), Vector2(0.8, 25)], 9, 0.22, Color(0.52, 0.36, 0.21)), f, 0, 5000).material_override = rock
	block(f.x, f.z, 0, 7, 7, f.y + 20)
	_floating(p + Vector3(0, 34, 0), 30.0, 9, 21)
	_lights.append([p + Vector3(12, 5, 8), Color(1.0, 0.45, 0.12), 34.0, 3.0, false])


func _floating(c: Vector3, r: float, count: int, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for i in count:
		var s := rng.randf_range(1.2, 4.2)
		var a := TAU * i / count + rng.randf_range(-0.3, 0.3)
		var m := crag([Vector2(0.2, -1.5), Vector2(0.55, -0.9), Vector2(0.95, -0.1), Vector2(1.05, 0.25), Vector2(0.8, 0.42)], seed_ + i, 0.26, Color(0.48, 0.34, 0.22), 16, 12)
		var n := _put(m, c + Vector3(cos(a) * r * rng.randf_range(0.75, 1.35), rng.randf_range(-12, 14), sin(a) * r * rng.randf_range(0.75, 1.35)), a, 2600)
		n.material_override = rock
		n.scale = Vector3.ONE * s
		_floaters.append([n, n.position.y, rng.randf_range(0.25, 0.6), rng.randf() * TAU, rng.randf_range(0.6, 1.6)])


func _dedo() -> void:
	# De echte vinger brak af in 2005; hier zweeft de top nog boven het voetstuk.
	var p := _at("dedo")
	var sea := p
	for i in 40:
		var a := TAU * i / 40.0
		for r: float in [22.0, 32.0, 42.0]:
			var q := p + Vector3(cos(a) * r, 0, sin(a) * r)
			q.y = Island.height(q.x, q.z)
			if q.y < -1.0 and q.y > -7.0 and sea == p:
				sea = q
	_put(crag([Vector2(10, -8), Vector2(8, 0), Vector2(5.6, 5), Vector2(3.8, 11), Vector2(2.8, 14)], 31, 0.24, BASALT * 1.5), sea, 0, 3500).material_override = rock
	var v := _rock_mat(Color(0.12, 0.6, 1.0))
	var t := _put(crag([Vector2(0.6, 0), Vector2(1.7, 2), Vector2(1.3, 6), Vector2(1.5, 10), Vector2(0.9, 14), Vector2(0.3, 17)], 32, 0.22, BASALT * 1.5, 22, 22), sea + Vector3(0.5, 15.2, 0), 0, 3500)
	t.material_override = v
	_floaters.append([t, sea.y + 15.2, 0.5, 0.0, 0.6])
	_lights.append([sea + Vector3(0, 16, 0), Color(0.2, 0.65, 1.0), 40.0, 3.0, false])


## Kathedraal Santa Ana met twee torens en het plein met de acht bronzen honden.
func _cathedral() -> void:
	var p := _at("santaana")
	_clear(p + Vector3(0, 0, 30), 27.0)
	_clear(p + Vector3(0, 0, -4), 24.0)
	_clear(p + Vector3(0, 0, -24), 22.0)
	var c := MeshKit.new()
	var st := Color(0.60, 0.54, 0.44)
	var dk := Color(0.33, 0.31, 0.29)
	c.box(Vector3(0, 6, 17), Vector3(26, 16, 34), st)
	c.box(Vector3(0, 14.4, 17), Vector3(27, 0.8, 35), dk)
	c.box(Vector3(0, 8, -0.6), Vector3(12, 20, 2.4), st, Transform3D.IDENTITY, 0.15)
	c.box(Vector3(0, 18.6, -0.6), Vector3(13, 1.0, 3.2), dk, Transform3D.IDENTITY, 0.1)
	c.lathe(Vector3(0, 14, 24), [Vector2(6.5, 0), Vector2(6.5, 5), Vector2(5.8, 8), Vector2(3.6, 10.6), Vector2(1.2, 11.8), Vector2(1.2, 14), Vector2(0.1, 15.5)], 24, st)
	for s: float in [-1.0, 1.0]:
		var x := s * 10.0
		c.box(Vector3(x, 9, 1), Vector3(7, 22, 7), st, Transform3D.IDENTITY, 0.12)
		for y: float in [8.0, 14.0, 20.0]:
			c.box(Vector3(x, y, 1), Vector3(7.7, 0.6, 7.7), dk, Transform3D.IDENTITY, 0.08)
		c.box(Vector3(x, 24, 1), Vector3(5.4, 8, 5.4), st, Transform3D.IDENTITY, 0.12)
		c.box(Vector3(x, 28.2, 1), Vector3(6.2, 0.6, 6.2), dk, Transform3D.IDENTITY, 0.08)
		c.lathe(Vector3(x, 28.4, 1), [Vector2(2.5, 0), Vector2(2.4, 2.6), Vector2(1.6, 4.4), Vector2(0.5, 5.2), Vector2(0.1, 7.4)], 18, st)
	for i in 5:
		c.box(Vector3(0, 0.12 + i * 0.16, -4.5 + i * 0.5), Vector3(20 - i, 0.2, 4.0 - i * 0.6), dk)
	_put(c.mesh(solid), p + Vector3(0, 0, 12), 0, 3500)
	var win := _lamp(Color(1.0, 0.62, 0.25))
	var rose := MeshKit.new()
	rose.tube([Vector3(0, 13.4, -1.85), Vector3(0, 13.4, -1.80)], [2.1, 2.1], 28, Color.WHITE)
	rose.blob(Vector3(0, 13.4, -1.83), Vector3(2.1, 2.1, 0.05), Color.WHITE, 0.0, 10, 28)
	for s: float in [-1.0, 1.0]:
		for y: float in [11.0, 17.0, 24.4]:
			rose.box(Vector3(s * 10, y, -2.55 if y < 20 else -1.75), Vector3(1.3, 2.8, 0.1), Color.WHITE)
	rose.box(Vector3(0, 3.2, -1.85), Vector3(3.2, 6.0, 0.1), Color.WHITE)
	_put(rose.mesh(win), p + Vector3(0, 0, 12), 0, 2500)
	block(p.x, p.z + 29, 0, 26, 36, p.y + 14)
	# Het plein.
	var q := MeshKit.new()
	q.box(Vector3(0, -0.7, -12), Vector3(30, 1.6, 44), Color(0.42, 0.38, 0.33))
	for i in 11:
		for j in 7:
			if (i + j) % 2 == 0:
				q.box(Vector3(-12 + j * 4, 0.11, -32 + i * 4), Vector3(3.9, 0.02, 3.9), Color(0.50, 0.46, 0.40))
	for i in 8:
		var x := (-1.0 if i < 4 else 1.0) * 9.0
		q.box(Vector3(x, 0.8, -26 + (i % 4) * 8), Vector3(1.5, 1.5, 2.6), dk, Transform3D.IDENTITY, 0.08)
		block(p.x + x, p.z - 26 + (i % 4) * 8, 0, 1.5, 2.6, p.y + 1.6)
	_put(q.mesh(solid), p, 0, 1500)
	dogs = Node3D.new()
	dogs.position = p
	add_child(dogs)
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color(0.21, 0.17, 0.10)
	bronze.metallic = 0.75
	bronze.roughness = 0.42
	for i in 8:
		var dog := Models.make("tibicena")
		for mi: MeshInstance3D in dog.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = bronze
			mi.visibility_range_end = 220.0
		dogs.add_child(dog)
		dog.scale = Vector3.ONE * 0.85
		dog.position = Vector3((-1.0 if i < 4 else 1.0) * 9.0, 1.55, -26 + (i % 4) * 8)
		dog.rotation.y = PI / 2 if i < 4 else -PI / 2
	_lights.append([p + Vector3(0, 6, 4), Color(1.0, 0.72, 0.4), 34.0, 3.2, true])
	_lights.append([p + Vector3(0, 5, -20), Color(1.0, 0.72, 0.4), 26.0, 2.6, true])


## De bronzen honden; bij de finale komen ze los.
var dogs: Node3D


## San Juan Bautista: donkere, gotische spitsen van blauwe steen.
func _arucas() -> void:
	var p := _at("arucas")
	var r := Island.road(p.x, p.z)
	var c := MeshKit.new()
	var st := Color(0.25, 0.26, 0.28)
	c.box(Vector3(0, 5, 14), Vector3(17, 16, 32), st)
	c.box(Vector3(0, 9, 20), Vector3(30, 8, 9), st)
	var add := func(x: float, z: float, w: float, h: float) -> void:
		c.box(Vector3(x, h * 0.5 - 2, z), Vector3(w, h + 4, w), st, Transform3D.IDENTITY, 0.1)
		for y in 4:
			c.box(Vector3(x, h * (0.3 + y * 0.23), z), Vector3(w * 1.12, 0.4, w * 1.12), st * 1.25)
		c.lathe(Vector3(x, h, z), [Vector2(w * 0.56, 0), Vector2(w * 0.30, h * 0.24), Vector2(w * 0.1, h * 0.5), Vector2(0.02, h * 0.62)], 8, st * 1.12)
		for a: float in [-1.0, 1.0]:
			for b: float in [-1.0, 1.0]:
				c.lathe(Vector3(x + a * w * 0.45, h, z + b * w * 0.45), [Vector2(w * 0.12, -1), Vector2(w * 0.10, h * 0.08), Vector2(0.01, h * 0.24)], 6, st * 1.2)
	add.call(-7.5, 0.0, 5.0, 22.0)
	add.call(7.5, 0.0, 5.0, 22.0)
	add.call(0.0, 28.0, 6.5, 30.0)
	for i in 5:
		for s: float in [-1.0, 1.0]:
			c.lathe(Vector3(s * 8.6, 12, 5 + i * 5), [Vector2(0.8, 0), Vector2(0.6, 2.2), Vector2(0.02, 6)], 6, st * 1.2)
	var yaw := 0.0
	if not r.is_empty():
		var out := Vector3(-r.dir.z, 0, r.dir.x) * signf(r.d)
		yaw = atan2(out.x, out.z)
		p += out * 6.0
	p.y = Island.height(p.x, p.z)
	_put(c.mesh(solid), p, yaw, 3500)
	var w := MeshKit.new()
	w.blob(Vector3(0, 10.5, -2.05), Vector3(2.4, 2.4, 0.06), Color.WHITE, 0, 10, 24)
	w.box(Vector3(0, 3, -2.05), Vector3(2.6, 5, 0.1), Color.WHITE)
	for s: float in [-1.0, 1.0]:
		w.box(Vector3(s * 7.5, 13, -2.56), Vector3(1.0, 4, 0.1), Color.WHITE)
	c = MeshKit.new()
	c.box(Vector3(0, 6, -0.9), Vector3(11, 18, 2.2), st)
	_put(c.mesh(solid), p, yaw, 3500)
	_put(w.mesh(_lamp(Color(0.55, 0.42, 1.0))), p, yaw, 2500)
	var m := p + Basis(Vector3.UP, yaw) * Vector3(0, 0, 14)
	block(m.x, m.z, yaw, 20, 34, p.y + 20)
	_clear(m, 27.0)
	_clear(p, 18.0)
	_lights.append([p + Basis(Vector3.UP, yaw) * Vector3(0, 8, -8), Color(0.55, 0.45, 1.0), 30.0, 3.0, false])


func _beside(key: String, off: float) -> Array:
	var p := _at(key)
	var r := Island.road(p.x, p.z)
	if r.is_empty():
		return [p, 0.0]
	var side := Vector3(-r.dir.z, 0, r.dir.x) * (signf(r.d) if absf(r.d) > 0.5 else 1.0)
	var q := p + side * (off - absf(r.d))
	q.y = Island.height(q.x, q.z)
	return [q, atan2(side.x, side.z)]


func _teror() -> void:
	var a := _beside("teror", 17.0)
	var c := MeshKit.new()
	var y := Color(0.80, 0.70, 0.48)
	var st := Color(0.47, 0.40, 0.31)
	c.box(Vector3(0, 3, 11), Vector3(17, 14, 24), y)
	c.box(Vector3(0, 10.1, 11), Vector3(18, 0.5, 25), st)
	c.box(Vector3(0, 4, -1.4), Vector3(9, 16, 1.0), st, Transform3D.IDENTITY, 0.1)
	c.lathe(Vector3(0, 12, -1.4), [Vector2(4.6, 0), Vector2(3.4, 1.8), Vector2(0.6, 2.4)], 4, st)
	c.lathe(Vector3(-10.5, -2, 1), [Vector2(3.2, 0), Vector2(3.0, 16), Vector2(3.5, 16.4), Vector2(2.6, 17), Vector2(2.5, 21), Vector2(2.9, 21.4), Vector2(1.6, 23.6), Vector2(0.1, 26)], 8, y)
	_put(c.mesh(solid), a[0], a[1], 2500)
	var w := MeshKit.new()
	w.box(Vector3(0, 2.4, -1.95), Vector3(2.6, 4.6, 0.1), Color.WHITE)
	w.box(Vector3(0, 8.0, -1.95), Vector3(1.6, 2.2, 0.1), Color.WHITE)
	_put(w.mesh(_lamp(Color(1.0, 0.7, 0.32))), a[0], a[1], 1500)
	var m: Vector3 = a[0] + Basis(Vector3.UP, a[1]) * Vector3(-2, 0, 10)
	block(m.x, m.z, a[1], 23, 25, a[0].y + 12)
	_clear(m, 23.0)
	_clear(a[0], 17.0)
	_lights.append([a[0] + Basis(Vector3.UP, a[1]) * Vector3(0, 5, -7), Color(1.0, 0.75, 0.4), 24.0, 2.6, true])


## Puerto de Mogán: bloemenbogen, bootjes en de oude molen in de vallei.
func _mogan() -> void:
	var p := _at("puertomogan")
	_clear(p, 19.0)
	var k := MeshKit.new(6)
	for i in 5:
		var z := i * 7.0 - 14.0
		for s: float in [-1.0, 1.0]:
			k.tube([Vector3(s * 3, -1, z), Vector3(s * 3, 3.6, z)], [0.3, 0.28], 10, WHITE)
		k.tube([Vector3(-3, 3.6, z), Vector3(-2.1, 4.8, z), Vector3(0, 5.3, z), Vector3(2.1, 4.8, z), Vector3(3, 3.6, z)], [0.28, 0.3, 0.3, 0.3, 0.28], 8, WHITE)
		for j in 9:
			var a := PI * j / 8.0
			k.blob(Vector3(-cos(a) * 3.0, 3.5 + sin(a) * 1.9, z + k.rng.randf_range(-0.3, 0.3)), Vector3.ONE * k.rng.randf_range(0.5, 0.85), [Color(0.78, 0.10, 0.40), Color(0.85, 0.22, 0.12), Color(0.70, 0.14, 0.55)][j % 3], 0.5, 5, 7, 0.5)
	_put(k.mesh(solid), p, 0.3, 700)
	var boat := MeshKit.new()
	for i in 7:
		var o := Vector3(0, 0, i * 7.5)
		var col: Color = [WHITE, Color(0.15, 0.32, 0.52), Color(0.75, 0.3, 0.12), Color(0.2, 0.45, 0.35)][i % 4]
		boat.tube([o + Vector3(-4, 0.9, 0), o + Vector3(-2.6, 0.35, 0), o + Vector3(1, 0.25, 0), o + Vector3(3.4, 0.4, 0)], [0.05, 0.85, 1.15, 0.85], 10, col)
		boat.box(o + Vector3(0.6, 1.5, 0), Vector3(2.2, 1.0, 1.4), WHITE, Transform3D.IDENTITY, 0.15)
		boat.tube([o + Vector3(-0.8, 1, 0), o + Vector3(-0.8, 7.5, 0)], [0.07, 0.04], 6, Color(0.6, 0.6, 0.6))
	# Zoek water dicht bij de haven.
	var best := Vector3.INF
	for i in 64:
		var a := TAU * i / 64.0
		for r: float in [30.0, 45.0, 60.0, 80.0, 105.0]:
			var q := p + Vector3(cos(a) * r, 0, sin(a) * r)
			if Island.height(q.x, q.z) < -1.2 and (best == Vector3.INF or q.distance_to(p) < best.distance_to(p)):
				best = q
	if best != Vector3.INF:
		var away := (best - p).normalized()
		best += away * 8.0
		best.y = 0.0
		_put(boat.mesh(gloss), best - Vector3(0, 0, 20), 0, 900)
	var s: Dictionary = Island.stations[3]
	var at := Vector3(s.x, 0, s.z) + Vector3(s.dir[0], 0, s.dir[1]) * 58.0 + Vector3(-s.dir[1], 0, s.dir[0]) * 4.0
	at.y = Island.height(at.x, at.z)
	var m := MeshKit.new()
	m.lathe(Vector3.ZERO, [Vector2(4.0, -2), Vector2(3.6, 3), Vector2(2.9, 10), Vector2(3.1, 10.3)], 24, WHITE)
	m.lathe(Vector3.ZERO, [Vector2(3.3, 10.3), Vector2(1.6, 12.6), Vector2(0.1, 13.6)], 24, Color(0.35, 0.2, 0.12))
	_put(m.mesh(solid), at, 0, 1500)
	block(at.x, at.z, 0, 6, 6, at.y + 12)
	_sails = Node3D.new()
	_sails.position = at + Vector3(0, 10.2, 0) + Vector3(-s.dir[0], 0, -s.dir[1]) * 3.6
	_sails.rotation.y = atan2(-s.dir[0], -s.dir[1])
	add_child(_sails)
	var w := MeshKit.new()
	for i in 6:
		var a := TAU * i / 6.0
		var d := Vector3(cos(a), sin(a), 0)
		w.tube([Vector3.ZERO, d * 7.5], [0.12, 0.06], 6, Color(0.3, 0.2, 0.12))
		var e := Vector3(-d.y, d.x, 0)
		for j in 6:
			w.tube([d * (2.0 + j), d * (2.0 + j) + e * 1.5], [0.05, 0.05], 5, Color(0.72, 0.66, 0.55))
		w.tube([d * 2.0 + e * 1.5, d * 7.0 + e * 1.5], [0.05, 0.05], 5, Color(0.72, 0.66, 0.55))
	_put(w.mesh(solid), Vector3.ZERO, 0, 900, _sails)


# --- magische watervallen

func _falls() -> void:
	_waterfall("azulejos", 46.0, 15.0, Color(0.20, 0.95, 0.85), 1.0)
	_waterfall("charcoazul", 34.0, 11.0, Color(0.16, 0.55, 1.0), 0.9)
	_waterfall("fataga", 30.0, 9.0, Color(0.45, 0.9, 0.55), 0.55)


## Een rotswand met water dat eruit valt, op de kant waar de berg het steilst oploopt.
func _waterfall(key: String, high: float, wide: float, tint: Color, magic: float) -> void:
	var p := _at(key)
	falls.append(p)
	var best := Vector3.FORWARD
	var up := -INF
	for i in 24:
		var a := TAU * i / 24.0
		var d := Vector3(cos(a), 0, sin(a))
		var h := Island.height(p.x + d.x * 42, p.z + d.z * 42)
		var r := Island.road(p.x + d.x * 26, p.z + d.z * 26)
		if not r.is_empty() and r.dist < 24.0:
			h -= 60.0
		if h > up:
			up = h
			best = d
	var foot := p + best * 16.0
	foot.y = Island.height(foot.x, foot.z)
	var yaw := atan2(best.x, best.z)  # +z wijst de berg in
	_clear(foot + best * 8.0, wide * 2.4)
	_clear(foot - best * wide * 0.6, wide * 1.7)
	var n := Node3D.new()
	n.position = foot
	n.rotation.y = yaw
	add_child(n)
	var col := Color(0.30, 0.40, 0.33) if key == "azulejos" else (Color(0.30, 0.27, 0.27) if key == "charcoazul" else Color(0.47, 0.33, 0.22))
	var v := _rock_mat(tint * 0.75)
	for q: Array in [[Vector3(0, 0, 13), 1.0, 1.0], [Vector3(-wide * 1.05, 0, 9), 0.72, 0.8], [Vector3(wide * 1.1, 0, 10), 0.84, 0.7], [Vector3(-wide * 1.9, -3, 13), 0.5, 0.7], [Vector3(wide * 2.0, -3, 14), 0.45, 0.8]]:
		var h: float = high * q[1]
		var w: float = wide * q[2]
		var c := _put(crag([Vector2(w * 1.15, -12), Vector2(w * 1.05, 0), Vector2(w * 0.92, h * 0.5), Vector2(w * 0.82, h * 0.88), Vector2(w * 0.55, h)], int(high + q[0].x * 3), 0.17, col, 34, 30, 0.8), q[0], 0.4 * q[0].x, 3500, n)
		c.material_override = v if q[1] > 0.8 else rock
		var g: Vector3 = foot + Basis(Vector3.UP, yaw) * q[0]
		block(g.x, g.z, 0, w * 1.5, w * 1.5, foot.y + h)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/waterfall.gdshader")
	m.set_shader_parameter("noise", preload("res://textures/noise.webp"))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("magic", magic)
	for layer in 3:
		var w: float = wide * [0.62, 0.42, 0.26][layer]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := 22
		var cols := 8
		var z0 := 13.0 - wide * 0.55
		for i in rows + 1:
			var t := float(i) / rows
			var y := high * 0.97 * (1.0 - t * t * 0.55 - t * 0.45)
			for j in cols + 1:
				var s := float(j) / cols - 0.5
				var z := z0 - 0.5 - layer * 0.7 - sqrt(t) * wide * 0.40 + s * s * 3.0
				st.set_uv(Vector2(s * w * 0.16 + layer * 0.37, t * high * 0.16))
				st.set_uv2(Vector2(s + 0.5, t))
				st.set_normal(Vector3(s * 0.6, 0.2, -1).normalized())
				st.add_vertex(Vector3(s * w * (1.0 + t * 0.35), y, z))
		for i in rows:
			for j in cols:
				var a := i * (cols + 1) + j
				for t: int in [a, a + 1, a + cols + 1, a + 1, a + cols + 2, a + cols + 1]:
					st.add_index(t)
		var f := _put(st.commit(), Vector3.ZERO, 0, 3000, n)
		f.material_override = m
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Waterbekken en nevel.
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://shaders/pool.gdshader")
	pm.set_shader_parameter("noise", preload("res://textures/noise.webp"))
	pm.set_shader_parameter("tint", tint)
	pm.set_shader_parameter("magic", magic * 0.6)
	var pl := PlaneMesh.new()
	pl.size = Vector2(wide * 2.6, wide * 1.9)
	var top := -INF
	for a in 9:
		var q := foot + Basis(Vector3.UP, yaw) * Vector3(cos(a * TAU / 8) * wide * 0.7 * float(a < 8), 0, -wide * 0.5 + sin(a * TAU / 8) * wide * 0.5 * float(a < 8))
		top = maxf(top, Island.height(q.x, q.z))
	var pool := _put(pl, Vector3(0, minf(top - foot.y, 3.0) + 0.15, -wide * 0.5), 0, 900, n)
	pool.material_override = pm
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var k := MeshKit.new(int(high))
	for i in 16:
		var a := TAU * i / 16.0
		k.blob(Vector3(cos(a) * wide * 1.25, top - foot.y - 0.3, -wide * 0.5 + sin(a) * wide * 0.9), Vector3.ONE * k.rng.randf_range(0.8, 2.2), col * 1.2, 0.4, 7, 9, 0.6)
	_put(k.mesh(rock), Vector3.ZERO, 0, 700, n)
	n.add_child(mist(Vector3(0, minf(top - foot.y, 3.0) + 1.0, -wide * 0.35), wide * 0.5, tint.lerp(Color.WHITE, 0.65), 26))
	n.add_child(sparks(Vector3(0, 6, -wide * 0.5), Vector3(wide * 1.5, 6, wide), tint, 40))
	crystals(foot - best * wide * 0.4 + best.cross(Vector3.UP) * wide * 1.35, 5, tint, 2.4)
	crystals(foot - best * wide * 0.4 - best.cross(Vector3.UP) * wide * 1.4, 4, tint, 2.0)
	_floating(foot + Vector3(0, high * 0.75, 0) - best * 14.0, wide * 1.7, 6, int(high * 7))
	_lights.append([foot + Vector3(0, 5, 0) - best * wide * 0.8, tint, 38.0, 4.0, false])


static func mist(p: Vector3, r: float, c: Color, count: int) -> CPUParticles3D:
	var q := CPUParticles3D.new()
	q.position = p
	q.amount = count
	q.lifetime = 4.5
	q.preprocess = 4.0
	q.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	q.emission_sphere_radius = r
	q.direction = Vector3(0, 1, -0.6)
	q.initial_velocity_min = 0.4
	q.initial_velocity_max = 1.6
	q.gravity = Vector3(0, 0.05, 0)
	q.scale_amount_min = r * 0.5
	q.scale_amount_max = r * 1.2
	q.color_ramp = Fx.ramp([Color(c, 0), Color(c, 0.20), Color(c, 0)])
	q.mesh = Fx.quad()
	q.material_override = Fx.puff(false)
	q.visibility_range_end = 420.0
	return q


static func sparks(p: Vector3, size: Vector3, c: Color, count: int) -> CPUParticles3D:
	var q := CPUParticles3D.new()
	q.position = p
	q.amount = count
	q.lifetime = 5.0
	q.preprocess = 5.0
	q.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	q.emission_box_extents = size
	q.direction = Vector3.UP
	q.spread = 60
	q.initial_velocity_min = 0.2
	q.initial_velocity_max = 0.9
	q.gravity = Vector3(0, 0.1, 0)
	q.scale_amount_min = 0.12
	q.scale_amount_max = 0.34
	q.color_ramp = Fx.ramp([Color(c, 0), Color(c * 2.2, 1), Color(c, 0)])
	q.mesh = Fx.quad()
	q.material_override = Fx.glow()
	q.visibility_range_end = 260.0
	return q


func crystals(p: Vector3, count: int, c: Color, size: float) -> void:
	var k := MeshKit.new(int(absf(p.x) * 3.0))
	for i in count:
		var a := TAU * i / count + k.rng.randf()
		var o := Vector3(cos(a), 0, sin(a)) * size * 0.5
		o.y = Island.height(p.x + o.x, p.z + o.z) - p.y - 0.4
		var h := size * k.rng.randf_range(0.7, 1.6)
		var d := (Vector3(cos(a) * 0.5, 1.0, sin(a) * 0.5)).normalized()
		k.tube([o, o + d * h * 0.7, o + d * h], [size * 0.16, size * 0.2, 0.01], 6, c)
	var m := StandardMaterial3D.new()
	m.albedo_color = c.darkened(0.5)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.8
	m.roughness = 0.08
	m.rim_enabled = true
	m.rim = 1.0
	_put(k.mesh(m), p, 0, 700)


## La Ventana del Morro: natuurlijk rotsraam dat naar Roque Nublo kijkt.
func _window() -> void:
	var p := _at("morro")
	var to := _at("nublo") - p
	var yaw := atan2(to.x, to.z)
	var n := Node3D.new()
	n.position = p
	n.rotation.y = yaw
	add_child(n)
	for s: float in [-1.0, 1.0]:
		_put(crag([Vector2(5.5, -10), Vector2(4.4, 0), Vector2(3.4, 6), Vector2(3.6, 12), Vector2(3.0, 15)], int(70 + s), 0.2, OCHRE), Vector3(s * 8, 0, 0), 0, 2500, n).material_override = rock
		var g := p + Basis(Vector3.UP, yaw) * Vector3(s * 8, 0, 0)
		block(g.x, g.z, yaw, 6, 6, p.y + 14)
	var t := _put(crag([Vector2(2.8, -11.5), Vector2(3.6, -6), Vector2(3.0, 0), Vector2(3.8, 6), Vector2(2.6, 11.5)], 77, 0.22, OCHRE), Vector3(0, 14.2, 0), 0, 2500, n)
	t.rotation.z = PI / 2
	t.material_override = rock


func _viewpoint() -> void:
	var p := _at("balcon")
	var r := Island.ring_point(10476.0)
	var d := Island.ring_dir(10476.0)
	var side := Vector3(-d.z, 0, d.x)
	if (p - r).dot(side) < 0.0:
		side = -side
	var o := r + side * 9.0
	var yaw := atan2(side.x, side.z)
	var k := MeshKit.new()
	k.box(Vector3(0, -1.6, 0), Vector3(16, 3.4, 9), Color(0.36, 0.33, 0.30))
	k.box(Vector3(0, -8.5, 1), Vector3(13, 11, 6), Color(0.30, 0.27, 0.25))
	for i in 17:
		k.tube([Vector3(-8 + i, 0, 4.3), Vector3(-8 + i, 1.15, 4.3)], [0.04, 0.04], 6, Color(0.45, 0.47, 0.48))
	k.tube([Vector3(-8, 1.15, 4.3), Vector3(8, 1.15, 4.3)], [0.06, 0.06], 6, Color(0.45, 0.47, 0.48))
	_put(k.mesh(solid), o, yaw, 1800)
	_text("MIRADOR DEL BALCÓN", o + side * -3.9 + Vector3(0, 1.3, 0) + d * 5.0, yaw + PI, 0.6, Color(1, 0.95, 0.85))


## Het geraamte van een oerhagedis in de duinen van Maspalomas.
func _bones() -> void:
	var p := _at("maspalomas")
	_clear(p, 62.0)
	var k := MeshKit.new(3)
	var c := Color(0.80, 0.74, 0.61)
	var spine := []
	var rad := []
	for i in 23:
		var t := i / 22.0
		spine.append(Vector3(sin(t * 4.0) * 4.0, 1.0 + sin(t * PI) * 5.0 - t * 1.5, -22 + t * 48))
		rad.append(lerpf(0.75, 0.12, t))
		if i > 2 and i < 14:
			var q: Vector3 = spine[-1]
			var l := 5.2 * sin((i - 1) / 14.0 * PI)
			for s: float in [-1.0, 1.0]:
				k.tube([q, q + Vector3(s * l * 0.7, 0.3, 0.3), q + Vector3(s * l * 1.05, -l * 0.5, 0.6), q + Vector3(s * l * 0.72, -l * 1.15, 0.5)], [0.3, 0.27, 0.2, 0.06], 7, c)
		k.blob(spine[-1], Vector3.ONE * lerpf(1.0, 0.2, t), c, 0.25, 6, 8, 0.7)
	k.tube(spine, rad, 9, c)
	var h: Vector3 = spine[0] + Vector3(0, 0.6, -3)
	k.blob(h, Vector3(2.3, 1.6, 3.2), c, 0.18, 10, 14, 0.7)
	k.blob(h + Vector3(0, -0.5, -4.2), Vector3(1.4, 0.9, 3.0), c, 0.15, 8, 12, 0.7)
	for s: float in [-1.0, 1.0]:
		k.blob(h + Vector3(s * 1.55, 0.4, -1.3), Vector3(0.75, 0.6, 0.8), Color(0.05, 0.04, 0.03), 0.1, 6, 8, 1.0)
		k.tube([h + Vector3(s * 1.4, 0.8, 1.5), h + Vector3(s * 2.8, 2.8, 4.0), h + Vector3(s * 2.6, 4.6, 5.0)], [0.45, 0.3, 0.03], 8, c)
		for i in 7:
			k.tube([h + Vector3(s * (1.25 - i * 0.1), -0.9, -2.6 - i * 0.62), h + Vector3(s * (1.25 - i * 0.1), -2.0, -2.7 - i * 0.62)], [0.16, 0.01], 5, c)
	_put(k.mesh(solid), p - Vector3(0, 0.6, 0), 0.7, 1500)
	block(p.x, p.z, 0.7, 2.5, 40, p.y + 2)


func _cross() -> void:
	var a := _beside("cruztejeda", 15.0)
	_clear(a[0], 7.0)
	var k := MeshKit.new()
	var st := Color(0.40, 0.38, 0.35)
	k.box(Vector3(0, 0.3, 0), Vector3(4, 1.2, 4), st, Transform3D.IDENTITY, 0.1)
	k.box(Vector3(0, 1.1, 0), Vector3(2.4, 0.8, 2.4), st, Transform3D.IDENTITY, 0.1)
	k.box(Vector3(0, 4.4, 0), Vector3(0.8, 6.4, 0.7), st, Transform3D.IDENTITY, 0.1)
	k.box(Vector3(0, 5.8, 0), Vector3(3.8, 0.8, 0.7), st, Transform3D.IDENTITY, 0.1)
	_put(k.mesh(solid), a[0], a[1], 1200)
	block(a[0].x, a[0].z, a[1], 3, 3, a[0].y + 6)


## De krater van Bandama vol kristallen.
func _bandama() -> void:
	var p := _at("bandama")
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 9:
		var a := TAU * i / 9.0
		var r := rng.randf_range(12, 55)
		var q := p + Vector3(cos(a) * r, 0, sin(a) * r)
		var rd := Island.road(q.x, q.z)
		if not rd.is_empty() and rd.dist < 12.0:
			continue
		q.y = Island.height(q.x, q.z)
		crystals(q, 6, [Color(0.75, 0.25, 1.0), Color(0.3, 0.55, 1.0), Color(1.0, 0.35, 0.55)][i % 3], rng.randf_range(2.5, 6.0))
	_lights.append([p + Vector3(0, 5, 0), Color(0.7, 0.3, 1.0), 45.0, 3.5, false])
	add_child(sparks(p + Vector3(0, 7, 0), Vector3(35, 7, 35), Color(0.7, 0.35, 1.0), 50))


## Gestapelde stenen bij de bergkampen.
func _balancing() -> void:
	for key: String in ["juncos", "pico", "becerra", "mimbre"]:
		var p := _at(key)
		var k := MeshKit.new(int(p.x))
		for i in 5:
			var a := TAU * i / 5.0
			var o := Vector3(cos(a), 0, sin(a)) * 13.0
			o.y = Island.height(p.x + o.x, p.z + o.z) - p.y
			var y := 0.0
			var r := Island.road(p.x + o.x, p.z + o.z)
			if not r.is_empty() and r.dist < 7.0:
				continue
			for j in 5:
				var s := 1.1 - j * 0.18
				k.blob(o + Vector3(k.rng.randf_range(-0.12, 0.12), y + s * 0.4, 0), Vector3(s, s * 0.5, s * 0.9), OCHRE * 1.3, 0.15, 7, 10, 0.75)
				y += s * 0.78
		_put(k.mesh(rock), p, 0, 500)


## Cenobio de Valerón: tientallen graansilo's in een rotswand.
func _caves() -> void:
	var p := _at("valeron")
	var up := Vector3.FORWARD
	var hi := -INF
	for i in 16:
		var a := TAU * i / 16.0
		var h := Island.height(p.x + cos(a) * 24, p.z + sin(a) * 24)
		if h > hi:
			hi = h
			up = Vector3(cos(a), 0, sin(a))
	var o := p + up * 14.0
	o.y = Island.height(o.x, o.z)
	_clear(o, 20.0)
	var n := Node3D.new()
	n.position = o
	n.rotation.y = atan2(up.x, up.z)
	add_child(n)
	_put(crag([Vector2(15, -8), Vector2(14, 3), Vector2(12.5, 12), Vector2(11, 18), Vector2(6, 22)], 44, 0.10, Color(0.66, 0.46, 0.27), 40, 26, 0.55), Vector3(0, 0, 4), 0, 2200, n).material_override = rock
	block(o.x, o.z, n.rotation.y, 24, 14, o.y + 18)
	var k := MeshKit.new(8)
	for row in 5:
		for i in 11:
			var x := (i - 5) * 1.9 + (row % 2) * 0.9
			var z := 4.0 - sqrt(maxf(0.0, 1.0 - pow(x / 14.5, 2.0))) * 8.1 + row * 0.35
			k.blob(Vector3(x, 1.8 + row * 2.6, z), Vector3(0.62, 0.85, 0.7), Color(0.03, 0.022, 0.018), 0.1, 7, 10, 1.0)
	_put(k.mesh(solid), Vector3.ZERO, 0, 700, n)


## Plaatsnaamborden langs de weg.
func _signs() -> void:
	var k := MeshKit.new()
	for p: Dictionary in Island.places:
		if p.road > 170.0 or p.key in ["luchthaven", "laspalmas", "charcones"]:
			continue
		var spot := Vector3.INF
		var dir := Vector3.ZERO
		# Loop vanaf het dichtste punt een eindje terug langs de weg.
		var best := -1
		var bd := INF
		for i in Island.pts.size():
			var d := Vector2(Island.pts[i].x - p.x, Island.pts[i].z - p.z).length_squared()
			if d < bd:
				bd = d
				best = i
		var r: Dictionary = Island.roads[Island.road_of[best]]
		best = clampi(best - 12, r.from + 1, r.to - 1)
		if Island.bridge[best]:
			continue
		dir = Island.tangent(best)
		var side := Vector3(-dir.z, 0, dir.x)
		spot = Island.pts[best] + side * (Island.widths[best] * 0.5 + 1.7)
		spot.y = Island.height(spot.x, spot.z)
		if spot.y < Island.pts[best].y - 3.0:
			continue
		var yaw := atan2(dir.x, dir.z) + PI
		var w := maxf(2.2, String(p.name).length() * 0.26)
		var x := Transform3D(Basis(Vector3.UP, yaw), spot)
		for s: float in [-0.36, 0.36]:
			k.tube([x * Vector3(s * w, -0.3, 0), x * Vector3(s * w, 2.7, 0)], [0.05, 0.05], 6, Color(0.5, 0.5, 0.5))
		k.box(Vector3(0, 2.35, 0), Vector3(w, 0.8, 0.07), Color(0.42, 0.20, 0.10), x, 0.01)
		k.box(Vector3(0, 2.35, 0), Vector3(w - 0.12, 0.68, 0.085), Color(0.46, 0.23, 0.11), x)
		_text(p.name, x * Vector3(0, 2.35, 0.06), yaw, 0.44, Color(0.97, 0.94, 0.88))
	_put(k.mesh(solid), Vector3.ZERO, 0, 0)
