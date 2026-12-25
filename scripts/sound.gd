class_name Sound
extends Node
## Muziek in lagen (rust, nacht, gevaar, eindbaas), effecten met varianten en richting, en doorlopende omgevingsgeluiden.

## Naam -> aantal varianten (naam.ogg, naam2.ogg, ...). Er klinkt nooit twee keer na elkaar dezelfde.
const FILES := {"rifle": 4, "cannon": 4, "rocket": 1, "boom": 3, "hit": 3, "bite": 3, "crunch": 3, "metal": 3, "crash": 3, "scrape": 1, "thud": 3, "splash": 1, "door": 1,
	"swap": 1, "deny": 1, "upgrade": 1, "click": 1, "horn": 3, "steam": 1, "stamp": 1, "win_event": 1, "win": 1, "lose": 1, "down": 1, "heal": 1, "gem": 1, "pump": 1, "ding": 1, "throw": 1,
	"roar_tibicena": 3, "roar_hagedis": 3, "roar_trol": 3, "roar_draak": 3, "die_tibicena": 3, "die_hagedis": 3, "die_trol": 1, "die_draak": 1,
	"step_road": 4, "step_sand": 4, "dirt": 4, "ricochet": 3, "wood": 3, "plastic": 3, "barrel": 3, "rustle": 3, "splat": 3, "shell": 3, "stomp": 3, "paw": 3, "flap": 3, "whizz": 3, "gravel": 3,
	"turbo": 1, "start": 1, "gear": 1, "beep": 1, "jump": 1, "land": 1, "combo": 1, "crit": 1, "loot": 1, "whoosh": 1, "magic": 1,
	"gull": 2, "owl": 1, "bird": 2, "goat": 1, "goat_bell": 1, "dog": 1, "rooster": 1, "bell": 1, "thunder": 1, "ship": 1}
const LOOPS := ["wind", "sea", "tyre", "gravel", "skid", "fire", "fall", "night", "heart"]
const MUSIC := ["calm", "danger", "night", "boss"]

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _places: Array[AudioStreamPlayer3D] = []
var _next := 0
var _next3 := 0
var _engine := AudioStreamPlayer.new()
var _music := {}
var _loops := {}
var _want := {}
var _level := 0.0
var _boss := 0.0
var _night := 0.0
var _last := {}
var _pick := {}
var _gear := 0
var _muted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for f: String in FILES:
		_streams[f] = []
		for i: int in FILES[f]:
			_streams[f].append(load("res://sounds/%s%s.ogg" % [f, "" if i == 0 else str(i + 1)]))
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	for i in 16:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 16.0
		p.max_distance = 320.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.attenuation_filter_cutoff_hz = 20500.0
		p.panning_strength = 0.8
		p.max_db = 3.0
		add_child(p)
		_places.append(p)
	for m: String in MUSIC:
		_music[m] = _looping("music_" + m)
	for l: String in LOOPS:
		_loops[l] = _looping("loop_" + l)
		_want[l] = [0.0, 1.0]
	var s: AudioStreamOggVorbis = load("res://sounds/engine.ogg")
	s.loop = true
	_engine.stream = s
	_engine.volume_db = -80.0
	add_child(_engine)
	_engine.play()
	_music.calm.play()
	_music.danger.play()


func _looping(f: String) -> AudioStreamPlayer:
	var s: AudioStreamOggVorbis = load("res://sounds/%s.ogg" % f)
	s.loop = true
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = -80.0
	add_child(p)
	return p


func toggle() -> void:
	_muted = not _muted
	AudioServer.set_bus_mute(0, _muted)


func _choose(name_: String, gap: int) -> AudioStream:
	if not _streams.has(name_):
		push_error("onbekend geluid " + name_)
		return null
	var now := Time.get_ticks_msec()
	if now - _last.get(name_, -999) < gap:
		return null
	_last[name_] = now
	var l: Array = _streams[name_]
	var i := randi() % l.size()
	if l.size() > 1 and i == _pick.get(name_, -1):
		i = (i + 1) % l.size()
	_pick[name_] = i
	return l[i]


func play(name_: String, db := 0.0, pitch := 1.0) -> void:
	var s := _choose(name_, 45)
	if s == null:
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


## Geluid op een plek in de wereld: je hoort waar het vandaan komt.
func at(name_: String, where: Vector3, db := 0.0, spread := 0.07) -> void:
	var s := _choose(name_, 35)
	if s == null:
		return
	var p := _places[_next3]
	_next3 = (_next3 + 1) % _places.size()
	p.stream = s
	p.position = where
	p.volume_db = db
	p.pitch_scale = randf_range(1.0 - spread, 1.0 + spread)
	p.play()


## Doorlopend geluid: sterkte 0 tot 1. Wat niet gevraagd wordt, zakt vanzelf weg.
func loop(name_: String, level: float, pitch := 1.0) -> void:
	_want[name_] = [maxf(_want[name_][0], level), pitch]


func _process(delta: float) -> void:
	for l: String in LOOPS:
		var p: AudioStreamPlayer = _loops[l]
		var goal: float = _want[l][0]
		var now := db_to_linear(p.volume_db)
		if goal < 0.002 and now < 0.003:
			if p.playing:
				p.stop()
		else:
			if not p.playing:
				p.play()
			p.volume_db = linear_to_db(maxf(0.0001, lerpf(now, goal, minf(1.0, delta * 7.0))))
			p.pitch_scale = lerpf(p.pitch_scale, _want[l][1], minf(1.0, delta * 8.0))
		_want[l][0] = 0.0


func music(danger: float, boss := 0.0, night := 0.0) -> void:
	var d := get_process_delta_time()
	_level = move_toward(_level, danger, d * (0.9 if danger > _level else 0.22))
	_boss = move_toward(_boss, boss, d * 0.5)
	_night = move_toward(_night, night, d * 0.12)
	var rest := 0.62 * (1.0 - _level * 0.55) * (1.0 - _boss)
	_layer("calm", rest * cos(_night * PI * 0.5), true)
	_layer("night", rest * sin(_night * PI * 0.5) * 1.05)
	_layer("danger", 0.78 * _level * (1.0 - _boss), true)
	_layer("boss", 0.80 * _boss)


func _layer(name_: String, level: float, keep := false) -> void:
	var p: AudioStreamPlayer = _music[name_]
	if not keep:
		if level > 0.002 and not p.playing:
			p.play()
		elif level <= 0.0 and p.playing:
			p.stop()
	p.volume_db = linear_to_db(maxf(0.0001, level))


func engine(on: bool, speed: float, throttle: float, fuel: bool, boost := false) -> void:
	var goal := 0.0 if not on or not fuel else 0.14 + 0.13 * absf(throttle) + minf(speed, 30.0) * 0.004 + (0.08 if boost else 0.0)
	var now := db_to_linear(_engine.volume_db)
	_engine.volume_db = linear_to_db(maxf(0.0001, lerpf(now, goal, 0.12)))
	# Vier versnellingen: de toon zakt bij elke schakeling.
	var gear := fmod(speed / 8.5, 1.0) if speed < 34.0 else 1.0
	var n := mini(int(speed / 8.5), 3)
	if n > _gear and on:
		play("gear", -20.0)
	_gear = n
	var tone := 0.72 + gear * 0.55 + minf(speed / 8.5, 3.0) * 0.10 + absf(throttle) * 0.08 + (0.22 if boost else 0.0)
	_engine.pitch_scale = lerpf(_engine.pitch_scale, tone, 0.10)
