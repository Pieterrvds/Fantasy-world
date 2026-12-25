class_name Props
extends Node3D
## Losse voorwerpen langs de weg: ze vliegen weg, stuiteren, breken of ontploffen.

enum { CONE, CRATE, BARREL, SIGN, MELON, CHAIR, HAY, POST, TRUNK, STEM }

## Straal, hoogte van het midden, gewicht (camper = 1), stuiter, geluid.
const INFO := {
	CONE: {"r": 0.32, "h": 0.36, "mass": 0.004, "bounce": 0.45, "sound": "plastic"},
	CRATE: {"r": 0.50, "h": 0.42, "mass": 0.02, "bounce": 0.25, "sound": "wood"},
	BARREL: {"r": 0.46, "h": 0.48, "mass": 0.03, "bounce": 0.3, "sound": "barrel"},
	SIGN: {"r": 0.45, "h": 1.15, "mass": 0.03, "bounce": 0.2, "sound": "metal"},
	MELON: {"r": 0.24, "h": 0.22, "mass": 0.006, "bounce": 0.2, "sound": "splat"},
	CHAIR: {"r": 0.42, "h": 0.45, "mass": 0.008, "bounce": 0.4, "sound": "plastic"},
	HAY: {"r": 0.72, "h": 0.62, "mass": 0.05, "bounce": 0.15, "sound": "rustle"},
	POST: {"r": 0.22, "h": 0.5, "mass": 0.006, "bounce": 0.35, "sound": "plastic"},
	TRUNK: {"r": 0.6, "h": 1.0, "mass": 0.03, "bounce": 0.1, "sound": "rustle"},
	STEM: {"r": 0.5, "h": 1.2, "mass": 0.03, "bounce": 0.1, "sound": "rustle"},
}
const SHOW := 190.0
const SLOTS := 60
const FEW := 8  # voor omvergereden planten


class Item:
	var kind := 0
	var home := Vector3.ZERO
	var turn := 0.0
	var pos := Vector3.ZERO
	var rot := Basis.IDENTITY
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO
	var size := 1.0
	var slot := -1
	var moving := false
	var gone := false
	var fuse := -1.0
	var quiet := 0.0
	var age := 0.0
	var loose := false  # tijdelijk brokstuk

	func center() -> Vector3:
		return pos + Vector3(0, INFO[kind].h * size, 0) if not moving else pos + rot.y * (INFO[kind].h * size)


var game: Node
var items: Array[Item] = []
var active: Array[Item] = []
var _mm := {}
var _free := {}
var _groups := {}  # stuk van de ringweg -> voorwerpen
var _check := 0.0


func _ready() -> void:
	for k in INFO:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _mesh(k)
		var slots := FEW if k in [TRUNK, STEM] else SLOTS
		mm.instance_count = slots
		_free[k] = []
		for i in slots:
			mm.set_instance_transform(i, _hidden())
			_free[k].append(slots - 1 - i)
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.custom_aabb = AABB(Vector3(-4000, -100, -4000), Vector3(8000, 900, 8000))
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(n)
		n.visible = false
		_mm[k] = [mm, n]
	_scatter()


func _hidden() -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -200, 0))


func _mesh(k: int) -> Mesh:
	if k == TRUNK:
		return Plants.build(Plants.CARDON)
	if k == STEM:
		return Plants.build(Plants.BANANA)
	var m := MeshKit.new(k + 60)
	var orange := Color(0.92, 0.27, 0.06)
	var white := Color(0.86, 0.85, 0.82)
	var wood := Color(0.42, 0.28, 0.16)
	match k:
		CONE:
			m.box(Vector3(0, 0.02, 0), Vector3(0.44, 0.045, 0.44), Color(0.07, 0.07, 0.08), Transform3D.IDENTITY, 0.01)
			m.lathe(Vector3.ZERO, [Vector2(0.165, 0.04), Vector2(0.125, 0.24)], 12, orange)
			m.lathe(Vector3.ZERO, [Vector2(0.125, 0.24), Vector2(0.095, 0.40)], 12, white)
			m.lathe(Vector3.ZERO, [Vector2(0.095, 0.40), Vector2(0.03, 0.72), Vector2(0.0, 0.73)], 12, orange)
		CRATE:
			m.box(Vector3(0, 0.42, 0), Vector3(0.74, 0.76, 0.74), wood * 0.55)
			for y: float in [0.1, 0.31, 0.53, 0.74]:
				m.box(Vector3(0, y, 0), Vector3(0.80, 0.17, 0.80), wood * m.rng.randf_range(0.85, 1.2), Transform3D.IDENTITY, 0.012)
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				m.box(Vector3(q.x * 0.385, 0.42, q.y * 0.385), Vector3(0.09, 0.82, 0.09), wood * 1.15, Transform3D.IDENTITY, 0.01)
		BARREL:
			var red := Color(0.62, 0.07, 0.04)
			m.lathe(Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(0.29, 0.0), Vector2(0.30, 0.03), Vector2(0.29, 0.06), Vector2(0.29, 0.30), Vector2(0.31, 0.32), Vector2(0.29, 0.34)], 18, red)
			m.lathe(Vector3.ZERO, [Vector2(0.292, 0.36), Vector2(0.292, 0.58)], 18, Color(0.88, 0.62, 0.10))
			m.lathe(Vector3.ZERO, [Vector2(0.29, 0.60), Vector2(0.31, 0.62), Vector2(0.29, 0.64), Vector2(0.29, 0.88), Vector2(0.30, 0.91), Vector2(0.27, 0.93), Vector2(0.26, 0.90), Vector2(0.0, 0.90)], 18, red)
			m.box(Vector3(0.1, 0.92, 0.08), Vector3(0.07, 0.05, 0.07), Color(0.1, 0.1, 0.1))
		SIGN:
			m.tube([Vector3(0, -0.2, 0), Vector3(0, 2.25, 0)], [0.035, 0.035], 8, Color(0.45, 0.46, 0.48))
			for i in 2:
				var d := 0.04 + i * 0.012
				m.v.append_array([Vector3(-0.42 + i * 0.09, 1.55 + i * 0.05, -d), Vector3(0.42 - i * 0.09, 1.55 + i * 0.05, -d), Vector3(0, 2.28 - i * 0.1, -d)])
				var f := m.v.size() - 3
				for q in 3:
					m.n.append(Vector3.FORWARD)
					m.c.append(Color(0.75, 0.07, 0.05) if i == 0 else Color(0.92, 0.90, 0.80))
					m.uv.append(Vector2(-1, -1))
				m.idx.append_array([f, f + 1, f + 2])
			m.box(Vector3(0, 1.80, -0.06), Vector3(0.05, 0.22, 0.01), Color(0.05, 0.05, 0.05))
			m.box(Vector3(0, 1.65, -0.06), Vector3(0.05, 0.05, 0.01), Color(0.05, 0.05, 0.05))
			m.box(Vector3(0, 1.83, 0.01), Vector3(0.5, 0.36, 0.012), Color(0.35, 0.36, 0.38))
		MELON:
			m.blob(Vector3(0, 0.21, 0), Vector3(0.27, 0.21, 0.21), Color(0.09, 0.30, 0.10), 0.0, 9, 14, 0.75)
		CHAIR:
			var blue := Color(0.10, 0.36, 0.52)
			m.box(Vector3(0, 0.45, 0), Vector3(0.44, 0.04, 0.44), blue, Transform3D.IDENTITY, 0.01)
			for y: float in [0.62, 0.74, 0.86]:
				m.box(Vector3(0, y, 0.21), Vector3(0.42, 0.07, 0.025), blue)
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				m.tube([Vector3(q.x * 0.21, 0, q.y * 0.21), Vector3(q.x * 0.2, 0.92 if q.y > 0 else 0.45, q.y * 0.21)], [0.017, 0.017], 6, white)
		HAY:
			m.tube([Vector3(-0.55, 0.62, 0), Vector3(-0.54, 0.62, 0), Vector3(0.54, 0.62, 0), Vector3(0.55, 0.62, 0)], [0.0, 0.62, 0.62, 0.0], 16, Color(0.66, 0.50, 0.22))
			for x: float in [-0.3, 0.0, 0.3]:
				m.tube([Vector3(x - 0.02, 0.62, 0), Vector3(x + 0.02, 0.62, 0)], [0.632, 0.632], 16, Color(0.42, 0.31, 0.14))
		POST:
			m.box(Vector3(0, 0.5, 0), Vector3(0.13, 1.0, 0.09), white, Transform3D.IDENTITY, 0.02)
			m.box(Vector3(0, 0.80, 0), Vector3(0.135, 0.2, 0.095), Color(0.06, 0.06, 0.07))
			m.box(Vector3(0, 0.80, -0.05), Vector3(0.07, 0.14, 0.012), orange)
	return m.mesh(game.world.landmarks.solid if k in [CRATE, HAY, CHAIR] else game.world.landmarks.gloss)


# --- plaatsen

func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var ring: Dictionary = Island.roads[0]
	var i: int = ring.from + 34
	while i < ring.to - 20:
		var here := i
		i += rng.randi_range(13, 27)
		if Island.bridge[here] or not _clear_spot(here):
			continue
		var t := Island.tangent(here)
		var side := Vector3(-t.z, 0, t.x) * (1.0 if rng.randf() < 0.62 else -1.0)
		var edge := Island.widths[here] * 0.5 + 0.9
		var p := Island.pts[here]
		var town := Houses.grid.has(Vector2i(floori((p.x + side.x * 24.0) / 32.0), floori((p.z + side.z * 24.0) / 32.0)))
		var roll := rng.randf()
		if roll < 0.20:
			# Wegwerkzaamheden: kegels in een schuine lijn, met een bord ervoor.
			_put(SIGN, here - 3, side, edge + 0.3, atan2(-t.x, -t.z) + PI)
			for k in 7:
				_put(CONE, here + k, side, edge - 0.6 - minf(k, 5) * 0.42, rng.randf() * TAU)
			for k in 2:
				_put(BARREL, here + 5 + k, side, edge - 0.7, rng.randf() * TAU)
		elif roll < 0.42:
			for k in rng.randi_range(2, 4):
				_put(BARREL, here + k / 2, side, edge + rng.randf_range(0.0, 1.5), rng.randf() * TAU, rng.randf_range(-1.4, 1.4))
			if rng.randf() < 0.5:
				_put(CRATE, here + 2, side, edge + 0.6, rng.randf() * TAU)
		elif roll < 0.60 or (town and roll < 0.68):
			for k in rng.randi_range(3, 6):
				_put(CRATE, here + k / 3, side, edge + rng.randf_range(0.0, 1.7), rng.randf() * TAU, rng.randf_range(-1.8, 1.8))
			for k in rng.randi_range(0, 6):
				_put(MELON, here, side, edge + rng.randf_range(-0.7, 1.8), rng.randf() * TAU, rng.randf_range(-2.2, 2.2))
		elif town:
			for k in rng.randi_range(4, 6):
				_put(CHAIR, here, side, edge + rng.randf_range(0.2, 2.6), rng.randf() * TAU, rng.randf_range(-3.0, 3.0))
		elif p.y > 60.0 and roll < 0.85:
			for k in rng.randi_range(1, 3):
				_put(HAY, here + k, side, edge + rng.randf_range(0.5, 1.6), rng.randf() * TAU)
		else:
			for k in 5:
				_put(POST, here + k * 2, side, edge + 0.1, atan2(-t.x, -t.z))
	# Vaten bij elk tankstation: handig als de beesten komen.
	for s: Dictionary in Island.stations:
		if s.s < 0.0:
			continue
		var c := int(s.s / 4.0)
		var away := Vector3(Island.pts[c].x - s.x, 0, Island.pts[c].z - s.z).normalized()
		for q: int in [-9, -8, 9, 10, 11]:
			_put(BARREL, c + q, away, Island.widths[c] * 0.5 + 1.2, rng.randf() * TAU)
	_groups.clear()
	for it in items:
		var g := Vector2i(floori(it.home.x / 64.0), floori(it.home.z / 64.0))
		if not _groups.has(g):
			_groups[g] = []
		_groups[g].append(it)


func _clear_spot(i: int) -> bool:
	for s: Dictionary in Island.stations:
		if Vector2(s.x - Island.pts[i].x, s.z - Island.pts[i].z).length() < 60.0:
			return false
	return Houses.free_spot(Island.pts[i].x, Island.pts[i].z, 4.0)


func _put(kind: int, i: int, side: Vector3, off: float, turn: float, along := 0.0) -> void:
	i = clampi(i, Island.roads[0].from, Island.roads[0].to - 1)
	if Island.bridge[i]:
		return
	var p := Island.pts[i] + side * off + Island.tangent(i) * along
	if Island.rails[i] and off > Island.widths[i] * 0.5 + 0.2:
		return
	p.y = Island.ground(p.x, p.z, Island.pts[i].y + 1.0)
	if absf(p.y - Island.pts[i].y) > 1.6 or Houses.push_out(p.x, p.z, p.y, 0.6) != Vector2.ZERO:
		return
	for o in range(maxi(0, items.size() - 10), items.size()):
		if items[o].home.distance_squared_to(p) < 0.45:
			return
	var it := Item.new()
	it.kind = kind
	it.home = p
	it.turn = turn
	items.append(it)


# --- elk beeldje

func update(eye: Vector3, delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.4
		_refresh(eye)
	for it: Item in active.duplicate():
		if it.fuse >= 0.0:
			it.fuse -= delta
			if it.fuse <= 0.0:
				_explode(it)
				continue
		if it.moving:
			_move(it, delta)
			it.age += delta
			if it.loose and it.age > 9.0:
				_remove(it)


func _refresh(eye: Vector3) -> void:
	var g := Vector2i(floori(eye.x / 64.0), floori(eye.z / 64.0))
	for a in range(g.x - 3, g.x + 4):
		for b in range(g.y - 3, g.y + 4):
			for it: Item in _groups.get(Vector2i(a, b), []):
				if it.slot < 0 and not it.gone and it.home.distance_squared_to(eye) < SHOW * SHOW:
					_show(it)
	for it: Item in active.duplicate():
		if it.pos.distance_squared_to(eye) > (SHOW + 25.0) * (SHOW + 25.0):
			_remove(it)
			# Wie later terugkomt, vindt alles weer op zijn plaats.
			if not it.loose and it.home.distance_squared_to(eye) > SHOW * SHOW:
				it.gone = false


func _show(it: Item) -> bool:
	if _free[it.kind].is_empty():
		return false
	it.slot = _free[it.kind].pop_back()
	it.pos = it.home
	it.rot = Basis(Vector3.UP, it.turn)
	it.moving = false
	it.fuse = -1.0
	it.vel = Vector3.ZERO
	active.append(it)
	_mm[it.kind][1].visible = true
	_draw_item(it)
	return true


func _draw_item(it: Item) -> void:
	_mm[it.kind][0].set_instance_transform(it.slot, Transform3D(it.rot.scaled(Vector3.ONE * it.size), it.pos))


func _remove(it: Item) -> void:
	if it.slot >= 0:
		_mm[it.kind][0].set_instance_transform(it.slot, _hidden())
		_free[it.kind].append(it.slot)
		_mm[it.kind][1].visible = _free[it.kind].size() < _mm[it.kind][0].instance_count
		it.slot = -1
	it.moving = false
	active.erase(it)


## Geeft een voorwerp een duw. Vanaf dan volgt het de zwaartekracht.
func push(it: Item, v: Vector3, spin := Vector3.INF) -> void:
	it.vel = v
	it.spin = spin if spin != Vector3.INF else Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)).normalized() * clampf(v.length() * 0.7, 1.0, 14.0)
	it.moving = true
	it.quiet = 0.0
	it.age = 0.0


func _move(it: Item, delta: float) -> void:
	var info: Dictionary = INFO[it.kind]
	var h: float = info.h * it.size
	it.vel.y -= 18.0 * delta
	# Rekenen met het midden van het voorwerp, tekenen vanaf de voet.
	var c := it.pos + it.rot.y * h + it.vel * delta
	if it.spin.length_squared() > 0.001:
		it.rot = (Basis(it.spin.normalized(), it.spin.length() * delta) * it.rot).orthonormalized()
	var up := absf(it.rot.y.y)
	# Hoe schuiner het ligt, hoe dichter het midden bij de grond komt.
	var rest: float = lerpf(minf(info.r, h) * 0.8 * it.size, h, up * up)
	var g := Island.ground(c.x, c.z, c.y) + rest
	if c.y < g:
		c.y = g
		var n := Island.normal(c.x, c.z, 1.0)
		var into := it.vel.dot(n)
		if into < 0.0:
			if into < -3.0:
				game.sound.at(info.sound, c, clampf(into * -1.2 - 16.0, -16.0, -4.0))
				if it.kind == MELON:
					_break(it)
					return
			it.vel -= n * into * (1.0 + info.bounce)
			it.spin = it.spin * 0.7 + n.cross(it.vel) * (0.9 / maxf(info.r, 0.2)) * 0.3
		var slide := exp(-delta * (1.6 if it.kind in [MELON, BARREL, HAY] else 4.5))
		it.vel.x *= slide
		it.vel.z *= slide
		it.spin *= exp(-delta * 3.0)
		# Omvallen: liggend is stabieler dan half recht.
		if it.vel.length() < 2.0 and up < 0.93:
			var axis := it.rot.y.cross(Vector3(it.rot.y.x, 0, it.rot.y.z).normalized())
			it.spin += axis * delta * 14.0
	var wall := Houses.push_out(c.x, c.z, c.y, info.r)
	if wall != Vector2.ZERO:
		var n := Vector3(wall.x, 0, wall.y).normalized()
		c += Vector3(wall.x, 0, wall.y)
		if it.vel.dot(n) < 0.0:
			it.vel -= n * it.vel.dot(n) * 1.4
	it.pos = c - it.rot.y * h
	if it.vel.length() < 0.35 and it.spin.length() < 0.5:
		it.quiet += delta
		if it.quiet > 0.35 and not it.loose:
			it.moving = false
	else:
		it.quiet = 0.0
	_draw_item(it)


# --- botsen, schieten, ontploffen

## De camper rijdt overal doorheen; elk voorwerp neemt een stukje snelheid weg.
func ram(camper: Camper) -> void:
	var v := camper.vel
	var speed := Vector2(v.x, v.z).length()
	var inv := camper.global_transform.affine_inverse()
	for it: Item in active.duplicate():
		if it.pos.distance_squared_to(camper.position) > 25.0:
			continue
		var info: Dictionary = INFO[it.kind]
		var l: Vector3 = inv * it.center()
		var r: float = info.r * it.size
		if absf(l.x) > 1.05 + r or absf(l.z) > 2.85 + r or l.y > 2.6 or l.y < -1.2:
			continue
		if speed < 0.8:
			continue
		if it.moving and it.vel.dot(v) > speed * speed * 0.8:
			continue
		var out := camper.right() * signf(l.x) * randf_range(0.5, 3.0)
		camper.vel *= 1.0 - info.mass * clampf(speed / 10.0, 0.3, 1.0)
		camper.jolt(info.mass * speed * 2.0)
		game.sound.at(info.sound, it.center(), clampf(speed * 0.6 - 12.0, -12.0, -1.0))
		if speed > 7.0 and it.kind in [CRATE, MELON]:
			_break(it, v)
			game.smashed(it.kind, it.center())
			continue
		push(it, v * randf_range(1.05, 1.3) + out + Vector3.UP * randf_range(1.5, 2.0 + speed * 0.22))
		if it.kind == BARREL and speed > 5.0 and it.fuse < 0.0:
			it.fuse = 0.55


## Een loper duwt voorwerpen gewoon opzij.
func nudge(p: Vector3, v: Vector3) -> void:
	if v.length_squared() < 0.5:
		return
	for it in active:
		var d := it.center() - p - Vector3(0, 0.6, 0)
		if absf(d.x) < 0.8 and absf(d.z) < 0.8 and absf(d.y) < 1.1 and Vector2(d.x, d.z).length() < INFO[it.kind].r + 0.35:
			push(it, v * 0.8 + Vector3(d.x, 0, d.z).normalized() * 1.2 + Vector3.UP * 0.7)
			game.sound.at(INFO[it.kind].sound, it.pos, -16.0)


## Eerste voorwerp op de lijn, of null.
func ray(from: Vector3, dir: Vector3, reach: float) -> Item:
	var best: Item = null
	for it in active:
		var info: Dictionary = INFO[it.kind]
		var c := it.center()
		var t := (c - from).dot(dir)
		if t > 0.5 and t < reach and (from + dir * t).distance_squared_to(c) < pow(info.r * it.size * 1.15, 2.0):
			reach = t
			best = it
	return best


func shot(it: Item, dir: Vector3) -> void:
	var info: Dictionary = INFO[it.kind]
	game.sound.at(info.sound, it.center(), -7.0)
	if it.kind == BARREL:
		_explode(it)
	elif it.kind in [CRATE, MELON]:
		_break(it, dir * 5.0)
		game.smashed(it.kind, it.center())
	else:
		push(it, dir * randf_range(5.0, 8.0) + Vector3.UP * randf_range(2.0, 4.0))


func blast(at: Vector3, r: float) -> void:
	for it: Item in active.duplicate():
		var d := it.center() - at
		var l := d.length()
		if l > r * 1.5:
			continue
		if it.kind == BARREL:
			if it.fuse < 0.0:
				it.fuse = randf_range(0.10, 0.30)  # kettingreactie
		elif it.kind in [CRATE, MELON] and l < r * 0.8:
			_break(it, d.normalized() * 8.0)
		else:
			push(it, d.normalized() * lerpf(16.0, 4.0, clampf(l / (r * 1.5), 0.0, 1.0)) + Vector3.UP * randf_range(3.0, 7.0))


func _explode(it: Item) -> void:
	var c := it.center()
	it.gone = true
	_remove(it)
	game.blast(c, 7.5, 130.0)


func _break(it: Item, v := Vector3.ZERO) -> void:
	var c := it.center()
	it.gone = true
	_remove(it)
	game.fx.burst("planks" if it.kind == CRATE else "pulp", c, (v * 0.1 + Vector3.UP).normalized(), 1.0)


## Een omvergereden plant wordt een brokstuk dat wegrolt.
func uproot(kind: int, p: Vector3, turn: float, size: float, v: Vector3) -> void:
	var it := Item.new()
	it.kind = kind
	it.home = p
	it.turn = turn
	it.size = size
	it.loose = true
	if _show(it):
		var side := v.cross(Vector3.UP).normalized()
		push(it, v * 0.75 + Vector3.UP * randf_range(2.0, 4.0), -side * randf_range(3.0, 6.0) + Vector3(0, randf_range(-2, 2), 0))


## Voor een nieuwe poging: alles staat weer recht.
func reset() -> void:
	for it: Item in active.duplicate():
		_remove(it)
	for it in items:
		it.gone = false
	_check = 0.0
