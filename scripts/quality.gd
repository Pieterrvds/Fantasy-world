class_name Quality
extends Node
## Houdt het spel vloeiend: meet de beeldsnelheid en past de beeldkwaliteit daarop aan.

const NAMES := ["Laag", "Gemiddeld", "Hoog", "Ultra"]
const FILE := "user://beeld.json"
# beeldpunten, schaduwkaart, schaduwafstand, msaa, planten dichtbij, planten ver, gras, gloed, terrein
const LEVELS := [
	[960 * 540, 1024, 55.0, Viewport.MSAA_DISABLED, 38.0, 420.0, 0, false, 1.15],
	[1280 * 720, 2048, 85.0, Viewport.MSAA_DISABLED, 55.0, 650.0, 1100, true, 1.3],
	[1600 * 900, 2048, 115.0, Viewport.MSAA_2X, 72.0, 900.0, 2400, true, 1.5],
	[2560 * 1440, 4096, 170.0, Viewport.MSAA_4X, 105.0, 1100.0, 3600, true, 1.8],
]

var world: World
var level := 2
var auto := true
var fps := 60.0

var _sum := 0.0
var _count := 0
var _good := 0.0
var _cap := 3
var _still := 2.0
var _size := Vector2i.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Sky3D.low_end():
		level = 0
	if FileAccess.file_exists(FILE):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if d is Dictionary:
			auto = bool(d.get("auto", true))
			level = clampi(int(d.get("level", level)), 0, 3)
	get_viewport().size_changed.connect(func() -> void:
		if get_window().size != _size:
			apply())
	apply()


func label() -> String:
	return ("Automatisch (%s)" % NAMES[level].to_lower()) if auto else NAMES[level]


## Volgende stand: automatisch, laag, gemiddeld, hoog, ultra.
func cycle() -> void:
	if auto:
		auto = false
		level = 0
	elif level < 3:
		level += 1
	else:
		auto = true
		level = 2
		_cap = 3
	apply()
	_store()


func _store() -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"auto": auto, "level": level}))


func apply() -> void:
	var q: Array = LEVELS[level]
	var v := get_viewport()
	_size = get_window().size
	var s := Vector2(_size)
	v.scaling_3d_scale = clampf(sqrt(q[0] / maxf(1.0, s.x * s.y)), 0.3, 1.0)
	v.msaa_3d = q[3]
	v.mesh_lod_threshold = [5.0, 3.0, 2.0, 1.0][level]
	RenderingServer.directional_shadow_atlas_set_size(q[1], true)
	var sky := world.sky
	sky.env.glow_enabled = q[7]
	for l: DirectionalLight3D in [sky.sun, sky.moon]:
		l.directional_shadow_max_distance = q[2]
	world.flora.near = q[4]
	world.flora.far = q[5]
	world.clutter.amount(q[6])
	world.terrain.detail = q[8]
	world.terrain.redo()
	_sum = 0.0
	_count = 0
	_still = 2.5


func _process(delta: float) -> void:
	# Laden, wisselen van tabblad en de eerste seconden tellen niet mee.
	if delta > 0.25:
		_still = maxf(_still, 1.0)
		return
	_still -= delta
	if _still > 0.0:
		return
	_sum += delta
	_count += 1
	if _sum < 1.5:
		return
	fps = _count / _sum
	_sum = 0.0
	_count = 0
	if not auto:
		return
	if fps < 48.0 and level > 0:
		_cap = level - 1  # deze stand is te zwaar gebleken
		level -= 1
		_good = 0.0
		apply()
		_store()
	elif fps > 57.0:
		_good += 1.5
		if _good > 15.0 and level < _cap:
			level += 1
			_good = 0.0
			apply()
			_store()
	else:
		_good = 0.0
