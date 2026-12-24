class_name Sound
extends Node
## Muziek in twee lagen (rust en gevaar) die gelijk lopen, plus alle effecten.

const FILES := ["rifle", "cannon", "rocket", "boom", "hit", "bite", "crunch", "metal", "crash", "scrape", "thud", "splash", "door", "swap", "deny", "upgrade", "click", "horn", "steam",
	"stamp", "win_event", "win", "lose", "down", "heal", "gem", "pump", "ding", "throw", "roar_tibicena", "roar_hagedis", "roar_trol", "roar_draak", "die_tibicena", "die_hagedis", "die_trol", "die_draak"]

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _calm := AudioStreamPlayer.new()
var _danger := AudioStreamPlayer.new()
var _engine := AudioStreamPlayer.new()
var _level := 0.0
var _last := {}
var _muted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for f: String in FILES:
		_streams[f] = load("res://sounds/%s.ogg" % f)
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	for a: Array in [[_calm, "music_calm"], [_danger, "music_danger"], [_engine, "engine"]]:
		var s: AudioStreamOggVorbis = load("res://sounds/%s.ogg" % a[1])
		s.loop = true
		a[0].stream = s
		a[0].volume_db = -80.0
		add_child(a[0])
	_calm.play()
	_danger.play()
	_engine.play()


func toggle() -> void:
	_muted = not _muted
	AudioServer.set_bus_mute(0, _muted)


func play(name_: String, db := 0.0, pitch := 1.0) -> void:
	if not _streams.has(name_):
		return
	var now := Time.get_ticks_msec()
	if now - _last.get(name_, -999) < 45:
		return
	_last[name_] = now
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[name_]
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


func music(danger: float) -> void:
	var d := get_process_delta_time()
	_level = move_toward(_level, danger, d * (0.9 if danger > _level else 0.22))
	_calm.volume_db = linear_to_db(maxf(0.0001, 0.62 * (1.0 - _level * 0.55)))
	_danger.volume_db = linear_to_db(maxf(0.0001, 0.78 * _level))


func engine(on: bool, speed: float, throttle: float, fuel: bool) -> void:
	var goal := 0.0 if not on or not fuel else 0.14 + 0.13 * absf(throttle) + minf(speed, 30.0) * 0.004
	var now := db_to_linear(_engine.volume_db)
	_engine.volume_db = linear_to_db(maxf(0.0001, lerpf(now, goal, 0.12)))
	# Vier versnellingen: de toon zakt bij elke schakeling.
	var gear := fmod(speed / 8.5, 1.0) if speed < 34.0 else 1.0
	var tone := 0.72 + gear * 0.55 + minf(speed / 8.5, 3.0) * 0.10 + absf(throttle) * 0.08
	_engine.pitch_scale = lerpf(_engine.pitch_scale, tone, 0.10)
