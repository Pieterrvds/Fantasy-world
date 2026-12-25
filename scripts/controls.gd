class_name Controls
extends Control
## Toetsenbord, muis en aanraakscherm. De rest van het spel leest alleen deze waarden.

const FONT := preload("res://fonts/BarlowCondensed-SemiBold.woff2")

var move := Vector2.ZERO  # x rechts, y vooruit
var look := Vector2.ZERO
var fire := false
var run := false
var zoom := false
var hand_brake := false
var touch := false
var enabled := false
var driving := false
## Eénmalige acties van dit beeldje: act, tank, rocket, swap, map, log, pause, jump, reset, horn.
var pressed := {}
var context := ""  # tekst op de actieknop
var tank_label := ""
var show_rocket := false
## Voor de tests: stuurt in plaats van een mens.
var pilot := Callable()

var _stick_id := -1
var _stick_from := Vector2.ZERO
var _stick := Vector2.ZERO
var _look_id := -1
var _holds := {}
var _had_mouse := false
var _buttons := {}
var _press_id := {}
var _mobile := false
var _last_touch := -9999


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mobile = mobile()
	touch = _mobile


## Gsm of tablet? Een iPad doet zich voor als een Mac; daarom telt of de vinger er het hoofdmiddel is.
static func mobile() -> bool:
	if OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile"):
		return true
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches", true))


## Aanraakscherm herkennen, ook in de menu's; een laptop met beide mag altijd terug naar de muis.
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		touch = true
		_last_touch = Time.get_ticks_msec()
	elif e is InputEventMouseButton and touch and not _mobile and e.device != InputEvent.DEVICE_ID_EMULATION and Time.get_ticks_msec() - _last_touch > 1500:
		touch = false
		release()


## Naar een andere app gaan: het spel wacht.
func _notification(what: int) -> void:
	if touch and enabled and what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		pressed["pause"] = true


func capture(on: bool) -> void:
	if touch or DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


func release() -> void:
	_stick_id = -1
	_look_id = -1
	_stick = Vector2.ZERO
	_press_id.clear()
	_holds.clear()
	move = Vector2.ZERO
	fire = false
	zoom = false


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		# Toetsen op hun plaats (WASD = ZQSD op azerty), maar M waar de letter M staat.
		var k: int = KEY_M if e.keycode == KEY_M else (KEY_NONE if e.physical_keycode == KEY_M else e.physical_keycode)
		var name_: String = {KEY_E: "act", KEY_F: "tank", KEY_ENTER: "ok", KEY_R: "rocket", KEY_Q: "swap", KEY_TAB: "swap", KEY_M: "map", KEY_L: "log", KEY_J: "log",
			KEY_ESCAPE: "pause", KEY_P: "pause", KEY_SPACE: "jump", KEY_BACKSPACE: "reset", KEY_H: "horn"}.get(k, "")
		if name_ != "":
			pressed[name_] = true
	if not enabled:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look += e.relative * 0.0026
	elif e is InputEventMouseButton and not touch:
		if e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			capture(true)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			_holds["mouse"] = e.pressed
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_holds["zoom"] = e.pressed
		elif e.button_index == MOUSE_BUTTON_MIDDLE and e.pressed:
			pressed["rocket"] = true
	elif e is InputEventScreenTouch:
		touch = true
		_touch(e.index, e.position, e.pressed)
	elif e is InputEventScreenDrag:
		if e.index != _stick_id and e.index != _look_id and not _press_id.has(e.index):
			_grab(e.index, e.position)  # de duim lag er al toen het spel verderging
		if e.index == _stick_id:
			_stick = ((e.position - _stick_from) / 78.0).limit_length(1.0)
		elif e.index == _look_id:
			look += e.relative * 0.0052


func _touch(id: int, p: Vector2, down: bool) -> void:
	if not down:
		if id == _stick_id:
			_stick_id = -1
			_stick = Vector2.ZERO
		if id == _look_id:
			_look_id = -1
		_press_id.erase(id)
		return
	for b: String in _buttons:
		var q: Array = _buttons[b]
		if p.distance_to(q[0]) < q[1] * 1.15:
			_press_id[id] = b
			if b == "zoom":
				_holds["zoom"] = not _holds.get("zoom", false)
			elif b not in ["fire", "brake", "turbo"]:
				pressed[b] = true
			if b == "fire":
				_look_id = id
			return
	_grab(id, p)


func _grab(id: int, p: Vector2) -> void:
	if p.x < size.x * 0.42 and p.y > size.y * 0.25:
		if _stick_id < 0:
			_stick_id = id
			_stick_from = p
			_stick = Vector2.ZERO
	elif _look_id < 0:
		_look_id = id


func read() -> void:
	var k := Vector2.ZERO
	if enabled:
		k.x = float(_key(KEY_D) or _key(KEY_RIGHT)) - float(_key(KEY_A) or _key(KEY_LEFT))
		k.y = float(_key(KEY_W) or _key(KEY_UP)) - float(_key(KEY_S) or _key(KEY_DOWN))
	move = k if k != Vector2.ZERO else Vector2(_stick.x, -_stick.y)
	if not enabled:
		move = Vector2.ZERO
	if touch and enabled and size.y > size.x:
		pressed["pause"] = true  # rechtop: de pagina vraagt om te draaien
	if _had_mouse and enabled and not touch and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_had_mouse = false
		pressed["pause"] = true
	elif enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_had_mouse = true
	run = enabled and (_key(KEY_SHIFT) or (touch and not driving and _stick.length() > 0.88) or _press_id.values().has("turbo"))
	zoom = enabled and _holds.get("zoom", false)
	hand_brake = enabled and (_key(KEY_SPACE) or _press_id.values().has("brake"))
	fire = enabled and (_holds.get("mouse", false) or _key(KEY_CTRL) or _press_id.values().has("fire"))
	if pilot.is_valid():
		pilot.call()
	queue_redraw()


func _key(k: int) -> bool:
	return Input.is_physical_key_pressed(k)


func take(what: String) -> bool:
	if pressed.has(what):
		pressed.erase(what)
		return true
	return false


func _draw() -> void:
	_buttons.clear()
	if not touch or not enabled:
		return
	var s := size
	var base := _stick_from if _stick_id >= 0 else Vector2(150, s.y - 150)
	draw_arc(base, 78, 0, TAU, 48, Color(1, 0.95, 0.85, 0.28), 2.0, true)
	draw_circle(base + _stick * 78.0, 32, Color(1, 0.95, 0.85, 0.30))
	_button("fire", Vector2(s.x - 120, s.y - 130), 62, "VUUR", Color(0.95, 0.55, 0.2))
	if driving:
		_button("brake", Vector2(s.x - 262, s.y - 82), 42, "REM")
		_button("turbo", Vector2(s.x - 358, s.y - 82), 40, "TURBO", Color(0.4, 0.75, 0.95))
	else:
		_button("jump", Vector2(s.x - 262, s.y - 82), 42, "SPRING")
	if show_rocket:
		_button("rocket", Vector2(s.x - 252, s.y - 190), 40, "RAKET")
	_button("swap", Vector2(s.x - 56, s.y - 240), 36, "WISSEL")
	_button("zoom", Vector2(s.x - 345, s.y - 178), 36, "ZOOM", Color(0.95, 0.55, 0.2) if zoom else Color(0.95, 0.9, 0.8))
	if context != "":
		_button("act", Vector2(s.x - 158, s.y - 270), 44, context)
	if tank_label != "":
		_button("tank", Vector2(s.x * 0.5, s.y * 0.26), 58, tank_label, Color(0.3, 0.75, 0.6))
	_button("pause", Vector2(s.x - 46, 44), 32, "II")
	_button("map", Vector2(s.x - 124, 44), 34, "KAART")
	_button("log", Vector2(s.x - 204, 44), 34, "BOEK")


func _button(key: String, p: Vector2, r: float, text: String, c := Color(0.95, 0.9, 0.8)) -> void:
	_buttons[key] = [p, r]
	var on := _press_id.values().has(key)
	draw_circle(p, r, Color(0.04, 0.035, 0.05, 0.62 if on else 0.42))
	draw_arc(p, r, 0, TAU, 40, Color(c, 0.9 if on else 0.55), 2.0, true)
	var fs := clampi(int(r * 0.44), 13, 26)
	var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(FONT, p + Vector2(-w * 0.5, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(c, 0.95))
