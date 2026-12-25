class_name Hud
extends Control
## Alles op het scherm: meters, kaart, teksten en menu's.

const TITLE_FONT := preload("res://fonts/Marcellus.woff2")
const TEXT := preload("res://fonts/BarlowCondensed-Medium.woff2")
const BOLD := preload("res://fonts/BarlowCondensed-SemiBold.woff2")
const IVORY := Color(0.95, 0.92, 0.85)
const AMBER := Color(0.97, 0.63, 0.25)
const INK := Color(0.045, 0.038, 0.052)
const SEA := Color(0.36, 0.76, 0.80)
const RED := Color(0.90, 0.25, 0.16)

var game: Game
var controls: Controls
var menu := ""
var on_target := false
var on_prop := false
var intro_step := 0

var _root: Control
var _map_mat := ShaderMaterial.new()
var _black := ColorRect.new()
var _black_to := 0.0
var _hint := ""
var _goal := ""
var _goal_t := 0.0
var _toast := ""
var _toast_t := 0.0
var _banner := []
var _banner_t := 0.0
var _fact := []
var _fact_t := 0.0
var _say := []
var _say_t := 0.0
var _pops: Array = []
var _pain := 0.0
var _mark := 0.0
var _mark_head := false
var _shown_points := 0.0
var _lines: Array = []
var _line_t := 0.0
var _big_map: Control
var _tex: Texture2D = preload("res://textures/map.webp")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_map_mat.shader = preload("res://shaders/minimap.gdshader")
	var tr := TextureRect.new()
	tr.texture = _tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.material = _map_mat
	tr.size = Vector2(164, 164)
	tr.position = Vector2(22, 20)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.name = "Kaartje"
	tr.show_behind_parent = true
	add_child(tr)
	# Zachte donkere hoeken: het beeld krijgt meer diepte.
	var vig := ColorRect.new()
	var vm := ShaderMaterial.new()
	vm.shader = preload("res://shaders/vignette.gdshader")
	vig.material = vm
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig.show_behind_parent = true
	vig.name = "Hoeken"
	add_child(vig)
	move_child(vig, 0)
	_black.color = Color(0.02, 0.015, 0.025, 0)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)


# --- berichten

func hint(t: String) -> void:
	_hint = t


func goal(t: String) -> void:
	_goal = t
	_goal_t = 0.0


func toast(t: String) -> void:
	_toast = t
	_toast_t = 3.6


func banner(title: String, sub: String, day: int) -> void:
	_banner = [title, sub, "DAG %d" % day if day > 0 else "ONTDEKT"]
	_banner_t = 6.5


func fact(place: String, text: String) -> void:
	_fact = [place, text]
	_fact_t = 17.0


func say(who: String, text: String) -> void:
	_say = [who.capitalize(), text]
	_say_t = 5.0


func score_pop(why: String, p: int) -> void:
	_pops.push_front([why, p, 2.4])
	if _pops.size() > 5:
		_pops.pop_back()


func pain(f: float) -> void:
	_pain = minf(1.0, _pain + f * 0.7 + 0.12)


func marker(head: bool) -> void:
	_mark = 1.0
	_mark_head = head


func fade_to(a: float) -> void:
	_black_to = a
	_black.color.a = a


# --- elk beeldje

func refresh(delta: float) -> void:
	var win := get_window()
	var big := fit(Vector2(win.size), maxf(1.0, DisplayServer.screen_get_scale()))
	if absf(win.content_scale_factor - big) > 0.01:
		win.content_scale_factor = big
	_goal_t += delta
	_toast_t -= delta
	_banner_t -= delta
	if not (_small() and _banner_t > 0.0):  # op een gsm eerst de titel, dan het weetje
		_fact_t -= delta
	_say_t -= delta
	_pain = maxf(0.0, _pain - delta * 1.3)
	_mark = maxf(0.0, _mark - delta * 6.0)
	_shown_points = lerpf(_shown_points, game.points, minf(1.0, delta * 8.0))
	for p: Array in _pops.duplicate():
		p[2] -= delta
		if p[2] <= 0.0:
			_pops.erase(p)
	if game._warm_left > 0:  # voorladen blijft verborgen, ook op een traag toestel
		_black.color.a = 1.0
	elif game.phase != Game.TITLE:
		_black.color.a = move_toward(_black.color.a, _black_to, delta * 1.6)
	var playing := game.phase == Game.PLAY
	var m: TextureRect = $Kaartje
	m.visible = playing
	if playing:
		var f := game.focus()
		_map_mat.set_shader_parameter("center", Vector2(f.x, f.z) / (Island.HALF * 2.0) + Vector2(0.5, 0.5))
		_map_mat.set_shader_parameter("angle", -game.cam_yaw)
		_map_mat.set_shader_parameter("zoom", 0.05 if not game.driving else 0.075)
	if game.phase == Game.INTRO:
		_intro_step(delta)
	queue_redraw()


func _str(f: Font, p: Vector2, t: String, s: int, c: Color, align := 0, w := -1.0) -> void:
	# Zachte schaduw zodat tekst ook op een lichte lucht leesbaar blijft.
	var width := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	if align == 1:
		p.x -= width * 0.5
	elif align == 2:
		p.x -= width
	draw_string(f, p + Vector2(1.5, 1.5), t, HORIZONTAL_ALIGNMENT_LEFT, w, s, Color(0, 0, 0, c.a * 0.65))
	draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, w, s, c)


func _bar(p: Vector2, w: float, h: float, f: float, c: Color, back := 0.45) -> void:
	draw_rect(Rect2(p, Vector2(w, h)), Color(INK, back))
	draw_rect(Rect2(p, Vector2(w * clampf(f, 0.0, 1.0), h)), c)


func _small() -> bool:
	return controls.touch and size.y < 640.0


## Op een klein scherm wordt alles tijdens het rijden groter, zodat knoppen en tekst goed te raken en te lezen zijn.
func fit(window: Vector2, density: float) -> float:
	if not controls.touch or window.x <= window.y or window.y / density > 560.0:
		return 1.0
	# De garage en de kaart hebben het hele scherm nodig.
	var most: float = {"garage": 1.04, "map": 1.12, "title": 1.35, "log": 1.25}.get(menu, 1.25 if menu != "" else 1.3)
	return clampf(maxf(1280.0, 720.0 * window.x / window.y) / 1110.0, 1.0, most)


func _draw() -> void:
	var s := size
	if _pain > 0.01:
		for i in 7:
			var k := float(i) / 7.0
			draw_rect(Rect2(Vector2.ONE * i * 13.0, s - Vector2.ONE * i * 26.0), Color(0.75, 0.06, 0.03, _pain * 0.42 * (1.0 - k)), false, 14.0)
	if game.phase == Game.INTRO:
		_draw_intro(s)
	if game.phase != Game.PLAY:
		return
	_draw_map()
	_draw_meters(s)
	_draw_foes(s)
	_draw_cross(s * 0.5)
	_str(BOLD, Vector2(s.x - 26, 124 if controls.touch else 50), "%d" % int(round(_shown_points)), 38, IVORY, 2)
	_str(BOLD, Vector2(s.x - 26, 144 if controls.touch else 70), "PUNTEN", 15, Color(AMBER, 0.95), 2)
	var y := (172.0 if controls.touch else 100.0)
	for p: Array in _pops:
		var a := clampf(p[2] * 1.4, 0.0, 1.0)
		var t: String = p[0] if p[1] == 0 else "%s   +%d" % [p[0], p[1]]
		_str(BOLD, Vector2(s.x - 26, y), t, 20, Color(IVORY if p[1] else AMBER, a), 2)
		y += 25
	if _goal != "":
		var a := clampf(_goal_t * 2.0, 0.0, 1.0)
		draw_rect(Rect2(204, 34, 3, 24), Color(AMBER, a))
		_str(TEXT, Vector2(216, 53), _goal, 21, Color(IVORY, a))
	var boss := game.boss()
	if boss:
		var w := minf(480.0, s.x * 0.4)
		_str(TITLE_FONT, Vector2(s.x * 0.5, 36), boss.label, 24, IVORY, 1)
		_bar(Vector2(s.x * 0.5 - w * 0.5, 46), w, 7, boss.hp / boss.max_hp, RED, 0.6)
	if _banner_t > 0.0 and _banner.size() == 3:
		_draw_banner(s)
	if _fact_t > 0.0 and _fact.size() == 2 and not (_small() and _banner_t > 0.0):
		_draw_fact(s)
	if game.fuelling >= 0.0:
		var w := 320.0
		var p := Vector2(s.x * 0.5 - w * 0.5, s.y - 92)
		_str(BOLD, Vector2(s.x * 0.5, p.y - 9), "TANK VOL  %d%%" % int(game.fuelling * 100) if game.fuelling < 1.0 else "TANK VOL, VERSLA DE REST", 19, AMBER, 1)
		_bar(p, w, 8, game.fuelling, AMBER, 0.6)
	if _hint != "" and not controls.touch:
		_str(BOLD, Vector2(s.x * 0.5, s.y - 84), _hint, 22, IVORY, 1)
	elif _hint != "" and not _hint.begins_with("E  ") and not _hint.begins_with("F  "):
		_str(BOLD, Vector2(s.x * 0.5, s.y * 0.64), _hint, 22, IVORY, 1)
	if _toast_t > 0.0:
		_str(BOLD, Vector2(s.x * 0.5, s.y * 0.76), _toast, 22, Color(AMBER, clampf(_toast_t * 2.0, 0, 1)), 1)
	if _say_t > 0.0 and _say.size() == 2:
		var a := clampf(_say_t * 2.0, 0.0, 1.0)
		var t: String = _say[1]
		var w := TEXT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var ty := s.y - 138.0
		draw_rect(Rect2(s.x * 0.5 - w * 0.5 - 18, ty - 48, w + 36, 62), Color(INK, 0.55 * a))
		_str(BOLD, Vector2(s.x * 0.5, ty - 24), String(_say[0]).to_upper(), 16, Color(AMBER, a), 1)
		_str(TEXT, Vector2(s.x * 0.5, ty + 2), t, 24, Color(IVORY, a), 1)


func _draw_map() -> void:
	var c := Vector2(104, 102)
	var r := 82.0
	draw_arc(c, r, 0, TAU, 64, Color(IVORY, 0.55), 1.6, true)
	var f := game.focus()
	var span := Island.HALF * 2.0 * (0.05 if not game.driving else 0.075)
	var put := func(x: float, z: float, clamp_: bool) -> Vector2:
		var d := Vector2(x - f.x, z - f.z).rotated(game.cam_yaw) / span * r
		if clamp_:
			return c + d.limit_length(r - 7.0)
		return c + d if d.length() < r - 5.0 else Vector2.INF
	# De route: volg de oranje lijn.
	var line := PackedVector2Array()
	for w in game.route(span * 1.3):
		var q: Vector2 = put.call(w.x, w.z, false)
		if q == Vector2.INF:
			break
		line.append(q)
	if line.size() > 1:
		draw_polyline(line, Color(INK, 0.7), 5.5, true)
		draw_polyline(line, AMBER, 3.0, true)
	for p: Dictionary in Island.places:
		var q: Vector2 = put.call(p.x, p.z, false)
		if q != Vector2.INF:
			var known := game.stamps.has(p.key)
			draw_circle(q, 5.0, Color(INK, 0.8))
			draw_circle(q, 3.2, SEA if known else AMBER)
	var near: Dictionary = {}
	var nd := INF
	for st: Dictionary in Island.stations:
		var ahead: bool = st.s < 0.0 or st.s > game.ring_s - 100.0
		var d := Vector2(st.x - f.x, st.z - f.z).length() + (0.0 if ahead else 900.0)
		if d < nd:
			nd = d
			near = st
		var q: Vector2 = put.call(st.x, st.z, false)
		if q != Vector2.INF:
			_pump(q)
	if not near.is_empty():
		var q: Vector2 = put.call(near.x, near.z, true)
		_pump(q)
	for b in game.beasts:
		if b.alive():
			var q: Vector2 = put.call(b.position.x, b.position.z, false)
			if q != Vector2.INF:
				draw_circle(q, 5.5 if b.boss else 3.4, RED)
	# Pijl: jijzelf.
	var yaw := game.camper.yaw if game.driving else game.me().yaw
	var a := game.cam_yaw - yaw
	var pts := PackedVector2Array([Vector2(0, -10), Vector2(6.5, 7), Vector2(0, 3.5), Vector2(-6.5, 7)])
	for i in 4:
		pts[i] = c + pts[i].rotated(a)
	draw_colored_polygon(pts, IVORY)
	var n := c + Vector2(0, -r).rotated(game.cam_yaw)
	draw_circle(n, 9, Color(INK, 0.9))
	_str(BOLD, n + Vector2(0, 5.5), "N", 15, AMBER, 1)
	if not near.is_empty():
		var dist := Vector2(near.x - f.x, near.z - f.z).length() * 8.0 / 1000.0
		_str(BOLD, Vector2(104, 206), "%s  %.1f km" % [near.name, dist], 17, Color(IVORY, 0.9), 1)


func _pump(q: Vector2) -> void:
	draw_circle(q, 8.0, Color(0.86, 0.36, 0.10))
	draw_rect(Rect2(q + Vector2(-3, -4), Vector2(4.5, 8)), IVORY)
	draw_line(q + Vector2(3, -3), q + Vector2(3, 3), IVORY, 1.4)


func _draw_meters(s: Vector2) -> void:
	var c := game.camper
	if game.driving:
		var w := 250.0
		var x := s.x * 0.5 - w * 0.5
		var y := s.y - 46.0
		if controls.touch:  # tussen de stuurknop en de knoppen rechts
			w = 190.0
			x = 300.0
		_str(BOLD, Vector2(x - 22, y + 24), "%d" % int(absf(c.speed()) * 3.6), 46, IVORY, 2)
		_str(BOLD, Vector2(x - 22, y + 38), "KM/U", 13, Color(IVORY, 0.7), 2)
		_label_bar("CAMPER", Vector2(x, y - 2), w, c.hp / c.max_hp, IVORY if c.hp > c.max_hp * 0.3 else RED)
		if c.max_shield > 0.0:
			_bar(Vector2(x, y + 7), w, 3, c.shield / c.max_shield, SEA)
		var low := c.fuel < c.tank * 0.2
		_label_bar("BENZINE", Vector2(x, y + 20), w, c.fuel / c.tank, AMBER if not low or fmod(game.elapsed, 0.7) < 0.42 else RED)
		var gx := x + w + 24.0
		_label_bar("TURBO", Vector2(gx + 112, y - 2), 92, c.turbo_left, Color(0.45, 0.78, 1.0) if c.turbo_left > 0.15 else Color(IVORY, 0.5))
		_label_bar("KANON", Vector2(gx, y - 2), 92, 1.0 - game.heat(), SEA if not game.jammed() else RED)
		if game.upgrades.raket > 0:
			_label_bar("RAKET", Vector2(gx, y + 20), 92, game.rocket_ready(), SEA if game.rocket_ready() >= 1.0 else Color(IVORY, 0.5))
	else:
		var y := s.y - 34.0
		var x := s.x * 0.5
		for i in 2:
			var who: String = ["pieter", "hilke"][i]
			var w: Walker = game.walkers[who]
			var p := Vector2(x + (-230 if i == 0 else 20), y)
			_label_bar(who.to_upper() + ("" if w.alive() else "  STAAT OP OVER %d" % int(ceil(w.down))), p, 210, w.hp / 100.0, (AMBER if who == game.active else IVORY) if w.hp > 30 else RED)


func _label_bar(t: String, p: Vector2, w: float, f: float, c: Color) -> void:
	_str(BOLD, p - Vector2(0, 4), t, 13, Color(IVORY, 0.8))
	_bar(p, w, 6, f, c)


func _draw_cross(c: Vector2) -> void:
	var col := Color(RED if on_target else (AMBER if on_prop else IVORY), 0.9)
	var g := 7.0
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(c + d * g, c + d * (g + 8), Color(0, 0, 0, 0.5), 3.4)
		draw_line(c + d * g, c + d * (g + 8), col, 1.6)
	draw_circle(c, 1.5, col)
	if _mark > 0.0:
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + d * 9, c + d * 16, Color(AMBER if _mark_head else IVORY, _mark), 2.4)


## Balkje boven gewonde wezens, en een pijl aan de rand voor wie buiten beeld zit.
func _draw_foes(s: Vector2) -> void:
	var cam := game.camera
	var mid := s * 0.5
	for b in game.beasts:
		if not b.alive() or b.boss:
			continue
		var d := b.position.distance_to(game.focus())
		if d > 85.0:
			continue
		var top := b.center() + Vector3.UP * (float(b.info.ball[1]) * b.scale_of() + 0.7)
		var seen := not cam.is_position_behind(top)
		var p := cam.unproject_position(top) if seen else Vector2.ZERO
		if seen and Rect2(Vector2.ZERO, s).has_point(p):
			if b.hp < b.max_hp:
				_bar(p + Vector2(-24, -8), 48, 5, b.hp / b.max_hp, RED, 0.6)
			continue
		var l := cam.global_transform.affine_inverse() * b.center()
		var dir := Vector2(l.x, l.z * 0.6).normalized()
		var q := mid + dir * Vector2(s.x * 0.5 - 60.0, s.y * 0.5 - 70.0)
		var side := dir.orthogonal()
		var f := clampf(1.3 - d / 85.0, 0.3, 1.0)
		draw_colored_polygon(PackedVector2Array([q + dir * 15.0, q - dir * 6.0 + side * 11.0, q - dir * 6.0 - side * 11.0]), Color(RED, f))


func _draw_banner(s: Vector2) -> void:
	var a := clampf(minf((6.5 - _banner_t) * 1.8, _banner_t * 1.4), 0.0, 1.0)
	if game._aiming > 0.4:
		# Tijdens een gevecht blijft het midden vrij: klein bovenaan, naast de kaart.
		_str(TITLE_FONT, Vector2(216, 92), _banner[0], 30, Color(IVORY, a))
		_str(TEXT, Vector2(216, 117), _banner[1], 19, Color(IVORY, a * 0.9))
		return
	var y := s.y * 0.23
	var w := TITLE_FONT.get_string_size(_banner[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 54).x
	_str(BOLD, Vector2(s.x * 0.5, y - 50), _banner[2], 18, Color(AMBER, a), 1)
	_str(TITLE_FONT, Vector2(s.x * 0.5, y), _banner[0], 54, Color(IVORY, a), 1)
	var l := (w * 0.5 + 30) * smoothstep(0.0, 1.0, (6.5 - _banner_t) * 1.2)
	draw_line(Vector2(s.x * 0.5 - l, y + 16), Vector2(s.x * 0.5 + l, y + 16), Color(AMBER, a * 0.8), 1.4)
	_str(TEXT, Vector2(s.x * 0.5, y + 44), _banner[1], 23, Color(IVORY, a), 1)


func _draw_fact(s: Vector2) -> void:
	var a := clampf(minf((17.0 - _fact_t - 1.5) * 1.6, _fact_t * 1.4), 0.0, 1.0)
	if a <= 0.0:
		return
	var w := 330.0
	var p := Vector2(24, 238) if not _small() else Vector2(214, 74)
	var h := TEXT.get_multiline_string_size(_fact[1], HORIZONTAL_ALIGNMENT_LEFT, w - 34, 20).y
	draw_rect(Rect2(p, Vector2(w, h + 62)), Color(INK, 0.66 * a))
	draw_rect(Rect2(p, Vector2(3, h + 62)), Color(SEA, a))
	draw_string(BOLD, p + Vector2(18, 27), "ECHT WAAR  ·  " + String(_fact[0]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w - 30, 15, Color(SEA, a))
	draw_multiline_string(TEXT, p + Vector2(18, 53), _fact[1], HORIZONTAL_ALIGNMENT_LEFT, w - 34, 20, -1, Color(IVORY, a))


# --- menu's

func clear_menu() -> void:
	menu = ""
	if _root:
		_root.queue_free()
		_root = null


func _new_menu(name_: String, dim := 0.72) -> Control:
	clear_menu()
	menu = name_
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	if dim > 0.0:
		var r := ColorRect.new()
		r.color = Color(INK, dim)
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(r)
	return _root


func _label(t: String, f: Font, s: int, c := IVORY, wrap := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", s)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _button(t: String, on: Callable, s := 26, main := false) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_override("font", BOLD)
	b.add_theme_font_size_override("font_size", s)
	b.add_theme_color_override("font_color", INK if main else IVORY)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_focus_color", INK if main else IVORY)
	b.add_theme_color_override("font_disabled_color", Color(IVORY, 0.35))
	for q: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var st := StyleBoxFlat.new()
		st.bg_color = {"normal": AMBER if main else Color(INK, 0.55), "hover": Color(1.0, 0.76, 0.42), "pressed": AMBER, "disabled": Color(INK, 0.35), "focus": Color(0, 0, 0, 0)}[q]
		st.border_color = Color(AMBER, 0.85 if q != "disabled" else 0.2)
		st.border_width_bottom = 2
		if q == "focus":
			st.draw_center = false
		st.content_margin_left = 24
		st.content_margin_right = 24
		st.content_margin_top = 9
		st.content_margin_bottom = 9
		b.add_theme_stylebox_override(q, st)
	b.pressed.connect(func() -> void:
		game.sound.play("click", -8.0)
		on.call())
	return b


func _center_box(gap := 14) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", gap)
	_root.add_child(v)
	return v


func _shrink(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return c


func show_title(saved: bool) -> void:
	_new_menu("title", 0.0)
	var g := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.gradient = Fx.ramp([Color(INK, 0.0), Color(INK, 0.25), Color(INK, 0.9)])
	gt.fill_to = Vector2(0, 1)
	g.texture = gt
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(g)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_bottom = -46
	v.alignment = BoxContainer.ALIGNMENT_END
	v.add_theme_constant_override("separation", 8)
	_root.add_child(v)
	v.add_child(_shrink(_label("FANTASY WORLD", TITLE_FONT, 92)))
	v.add_child(_shrink(_label("Zeven dagen Gran Canaria, één camper en een eiland vol draken", TEXT, 25, Color(IVORY, 0.92))))
	var sp := Control.new()
	sp.custom_minimum_size.y = 12
	v.add_child(sp)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	v.add_child(_shrink(h))
	if saved:
		h.add_child(_button("Verder rijden", func() -> void: game.resume_saved(), 28, true))
	h.add_child(_button("Speel als Pieter", func() -> void: game.start("pieter"), 28, not saved))
	h.add_child(_button("Speel als Hilke", func() -> void: game.start("hilke"), 28, not saved))
	v.add_child(_shrink(_label("Onderweg kun je altijd wisselen", TEXT, 18, Color(IVORY, 0.65))))


func intro(who: String) -> void:
	intro_step = 0
	_line_t = 0.0
	fade_to(1.0)
	_black_to = 0.0
	var other := "Hilke" if who == "pieter" else "Pieter"
	_lines = [
		["", "Luchthaven Gran Canaria, vlak voor zonsondergang", 0],
		["Hilke", "Zeven dagen, een camper en een heel eiland. Ik heb de route klaar!", 1],
		["Pieter", "En de man van de verhuur gaf me dit geweer mee. Voor de hagedissen, zei hij.", 1],
		["Hilke", "Hagedissen? Die zijn hier toch schattig?", 1],
		["Pieter", "Hij zei ook dat er een kanon op het dak zit. En dat we voor de laatste draak in Las Palmas moeten zijn.", 2],
		[who.capitalize(), "%s, instappen. We rijden het hele eiland rond, en we komen er levend uit." % other, 2],
	]


func _intro_step(delta: float) -> void:
	if _lines.is_empty():
		return
	_line_t += delta
	intro_step = _lines[0][2]
	if _line_t > 2.2 + String(_lines[0][1]).length() * 0.045:
		skip_intro()


func skip_intro() -> void:
	_line_t = 0.0
	if not _lines.is_empty():
		_lines.pop_front()
	if _lines.is_empty():
		game.begin_play()


func end_intro() -> void:
	_lines.clear()


func _gui_input(_e: InputEvent) -> void:
	pass


func _unhandled_input(e: InputEvent) -> void:
	if game == null or game.phase != Game.INTRO:
		return
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
		if _line_t > 0.25:
			skip_intro()


func _draw_intro(s: Vector2) -> void:
	draw_rect(Rect2(0, 0, s.x, 74), Color(0, 0, 0, 1))
	draw_rect(Rect2(0, s.y - 118, s.x, 118), Color(0, 0, 0, 1))
	if _lines.is_empty():
		return
	var a := clampf(_line_t * 3.0, 0.0, 1.0)
	var l: Array = _lines[0]
	if l[0] != "":
		_str(BOLD, Vector2(s.x * 0.5, s.y - 78), String(l[0]).to_upper(), 18, Color(AMBER, a), 1)
	_str(TEXT, Vector2(s.x * 0.5, s.y - 46), l[1], 26, Color(IVORY, a), 1)
	_str(TEXT, Vector2(s.x - 26, 46), "Tik om door te gaan" if controls.touch else "Tik of druk op E om door te gaan", 17, Color(IVORY, 0.5), 2)


func open(what: String) -> void:
	match what:
		"pause": _pause()
		"map": _open_map()
		"log": _log()
		"garage": _garage()


func _pause() -> void:
	_new_menu("pause")
	var v := _center_box(12)
	v.add_child(_shrink(_label("Pauze", TITLE_FONT, 60)))
	v.add_child(_shrink(_button("Verder", game.close_menu, 28, true)))
	v.add_child(_shrink(_button("Kaart", func() -> void: open("map"), 24)))
	v.add_child(_shrink(_button("Reisboek", func() -> void: open("log"), 24)))
	v.add_child(_shrink(_button("Geluid aan/uit", func() -> void: game.sound.toggle(), 24)))
	v.add_child(_shrink(_button("Beeld:  " + game.quality.label(), func() -> void:
		game.quality.cycle()
		open("pause"), 24)))
	v.add_child(_shrink(_button("Opnieuw vanaf laatste tankbeurt", func() -> void: game.retry(false), 24)))
	if not controls.touch:
		var t := "ZQSD of pijltjes: rijden en lopen     Muis: kijken en schieten     Rechtermuisknop: inzoomen     R: raket     E: in- en uitstappen     F: tanken\nSpatie: handrem of springen     Shift: turbo of rennen     Tab: wisselen     M: kaart     L: reisboek     H: toeter     Backspace: terug naar de weg"
		var l := _label(t, TEXT, 19, Color(IVORY, 0.75))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(_shrink(l))


func _open_map() -> void:
	_new_menu("map", 0.86)
	_big_map = Control.new()
	_big_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_big_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big_map.draw.connect(_draw_big_map)
	_root.add_child(_big_map)
	var v := VBoxContainer.new()
	v.position = Vector2(30, 28)
	v.add_theme_constant_override("separation", 10)
	_root.add_child(v)
	v.add_child(_label("Gran Canaria", TITLE_FONT, 44))
	v.add_child(_label("%d van de %d plekken bezocht" % [game.stamps.size(), Story.PLACES.size()], TEXT, 21, Color(IVORY, 0.8)))
	v.add_child(_label("Oranje pomp: tankstation\nBlauwe stip: bezocht\nGele stip: nog te ontdekken", TEXT, 19, Color(IVORY, 0.65)))
	v.add_child(_button("Terug naar het spel", game.close_menu, 22, true))
	if game.driving and game.fuelling < 0.0:
		v.add_child(_button("Vast? Terug naar de weg", func() -> void:
			game.close_menu()
			game._unstick(), 20))


func _draw_big_map() -> void:
	var s := _big_map.size
	var w := minf(s.y - 30.0, s.x * 0.72)
	var o := Vector2(s.x - w - 20.0, (s.y - w) * 0.5)
	_big_map.draw_texture_rect(_tex, Rect2(o, Vector2(w, w)), false, Color(0.95, 0.9, 0.84))
	var to := func(x: float, z: float) -> Vector2: return o + (Vector2(x, z) / (Island.HALF * 2.0) + Vector2(0.5, 0.5)) * w
	var line := PackedVector2Array()
	for i in range(0, Island.roads[0].to, 6):
		line.append(to.call(Island.pts[i].x, Island.pts[i].z))
	_big_map.draw_polyline(line, Color(INK, 0.8), 5.0, true)
	_big_map.draw_polyline(line, AMBER, 2.4, true)
	for r in range(1, Island.roads.size()):
		var l := PackedVector2Array()
		for i in range(Island.roads[r].from, Island.roads[r].to, 5):
			l.append(to.call(Island.pts[i].x, Island.pts[i].z))
		if l.size() > 1:
			_big_map.draw_polyline(l, Color(IVORY, 0.6), 1.3, true)
	var used: Array[Rect2] = []
	for st: Dictionary in Island.stations:
		var q: Vector2 = to.call(st.x, st.z)
		used.append(Rect2(q - Vector2(8, 8), Vector2(16, 16)))
		_big_map.draw_circle(q, 7.5, Color(0.86, 0.36, 0.10))
		_big_map.draw_rect(Rect2(q + Vector2(-2.6, -3.6), Vector2(4.2, 7.2)), IVORY)
	for p: Dictionary in Island.places:
		var q: Vector2 = to.call(p.x, p.z)
		_big_map.draw_circle(q, 5.2, Color(INK, 0.85))
		_big_map.draw_circle(q, 3.6, SEA if game.stamps.has(p.key) else Color(1.0, 0.86, 0.3))
	for p: Dictionary in Island.places:
		var q: Vector2 = to.call(p.x, p.z)
		var tw := BOLD.get_string_size(p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		for d: Vector2 in [Vector2(9, 5), Vector2(-9 - tw, 5), Vector2(-tw * 0.5, -10), Vector2(-tw * 0.5, 20)]:
			var box := Rect2(q + d - Vector2(1, 13), Vector2(tw + 2, 16))
			var free := box.end.x < s.x - 24.0
			for u in used:
				if u.intersects(box):
					free = false
			if free:
				used.append(box)
				_big_map.draw_string_outline(BOLD, q + d, p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(INK, 0.85))
				_big_map.draw_string(BOLD, q + d, p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, IVORY)
				break
	var f := game.focus()
	var c: Vector2 = to.call(f.x, f.z)
	var a := -(game.camper.yaw if game.driving else game.me().yaw)
	var pts := PackedVector2Array([Vector2(0, -15), Vector2(10, 11), Vector2(0, 5), Vector2(-10, 11)])
	for i in 4:
		pts[i] = c + pts[i].rotated(a)
	_big_map.draw_colored_polygon(pts, RED)
	pts.append(pts[0])
	_big_map.draw_polyline(pts, IVORY, 1.8, true)


func _log() -> void:
	_new_menu("log", 0.88)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 60
	v.offset_right = -60
	v.offset_top = 24
	v.offset_bottom = -20
	v.add_theme_constant_override("separation", 10)
	_root.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var t := _label("Reisboek", TITLE_FONT, 44)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	h.add_child(_button("Terug naar het spel", game.close_menu, 22, true))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var l := VBoxContainer.new()
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_constant_override("separation", 5)
	sc.add_child(l)
	for d: int in [1, 2, 3, 4, 5, 6, 7, 0]:
		l.add_child(_label(("Dag %d  ·  " % d if d else "") + Story.DAYS[d], TITLE_FONT, 27, AMBER))
		for p: Dictionary in Island.places:
			if int(p.day) != d or not Story.PLACES.has(p.key):
				continue
			var known := game.stamps.has(p.key)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 16)
			var n := _label(p.name, BOLD, 21, IVORY if known else Color(IVORY, 0.4))
			n.custom_minimum_size.x = 250
			n.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			row.add_child(n)
			var q := _label(Story.PLACES[p.key].fact if known else "Nog niet bezocht", TEXT, 20, Color(IVORY, 0.85 if known else 0.35), true)
			q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(q)
			l.add_child(row)
	l.add_child(_label("Gelezen aan de pomp", TITLE_FONT, 27, AMBER))
	for s: String in game.fuelled:
		l.add_child(_label(s + ":  " + Story.STATIONS[s].fact, TEXT, 20, Color(IVORY, 0.85), true))


func _garage() -> void:
	_new_menu("garage", 0.80)
	var st: Dictionary = game.station
	var name_: String = st.get("name", "Vecindario")
	var info: Dictionary = Story.STATIONS[name_]
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 44
	h.offset_right = -44
	h.offset_top = 22
	h.offset_bottom = -22
	h.add_theme_constant_override("separation", 40)
	_root.add_child(h)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.55
	left.add_theme_constant_override("separation", 7)
	h.add_child(left)
	var head := HBoxContainer.new()
	left.add_child(head)
	var t := _label("Garage " + name_, TITLE_FONT, 40)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var pts := _label("%d punten" % game.points, BOLD, 28, AMBER)
	head.add_child(pts)
	for s: Array in Story.SHOP:
		left.add_child(_shop_row(s))
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	h.add_child(right)
	right.add_child(_label("Tip van de garagist", BOLD, 20, AMBER))
	right.add_child(_label(info.tip, TEXT, 21, IVORY, true))
	right.add_child(_label("Wist je dat?", BOLD, 20, SEA))
	right.add_child(_label(info.fact, TEXT, 21, IVORY, true))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(gap)
	if not game.quizzed.has(name_):
		right.add_child(_label("Vraag voor 150 punten", BOLD, 20, AMBER))
		right.add_child(_label(info.ask, TEXT, 22, IVORY, true))
		for i in 3:
			right.add_child(_button(info.options[i], func() -> void: _answer(name_, i), 21))
	else:
		right.add_child(_label("Goed geantwoord! +150 punten" if int(game.quizzed[name_]) == 1 else "Helaas. Het juiste antwoord: " + info.options[info.good], BOLD, 21, SEA if int(game.quizzed[name_]) == 1 else AMBER, true))
	right.add_child(_button("Verder rijden", game.leave_garage, 28, true))


func _shop_row(s: Array) -> Control:
	var key: String = s[0]
	var l: int = game.upgrades[key]
	var c := Story.cost(key, l if key != "dakkanon" else l - 1)
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(1, 0.95, 0.85, 0.055)
	st.content_margin_left = 14
	st.content_margin_right = 8
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", st)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", -3)
	h.add_child(v)
	v.add_child(_label(s[1], BOLD, 23))
	v.add_child(_label(s[2], TEXT, 17, Color(IVORY, 0.7)))
	var dots := Control.new()
	dots.custom_minimum_size = Vector2(98, 10)
	dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dots.draw.connect(func() -> void:
		for i in Story.MAX_LEVEL:
			dots.draw_rect(Rect2(i * 20, 1, 15, 8), AMBER if i < l else Color(IVORY, 0.18)))
	h.add_child(dots)
	var b := _button("%d" % c if l < Story.MAX_LEVEL else "MAX", func() -> void:
		if game.buy(key):
			_garage(), 22, l < Story.MAX_LEVEL and game.points >= c)
	b.custom_minimum_size.x = 104
	b.disabled = l >= Story.MAX_LEVEL or game.points < c
	h.add_child(b)
	return p


func _answer(name_: String, i: int) -> void:
	var ok: bool = i == Story.STATIONS[name_].good
	game.quizzed[name_] = 1 if ok else 0
	if ok:
		game.gain(150, "Quizvraag")
		game.sound.play("win_event", -4.0)
	else:
		game.sound.play("deny", -6.0)
	_garage()


func show_dead(why: String) -> void:
	_new_menu("dead", 0.55)
	var v := _center_box()
	v.add_child(_shrink(_label("Het eiland wint", TITLE_FONT, 72)))
	v.add_child(_shrink(_label(why, TEXT, 27, Color(IVORY, 0.9))))
	v.add_child(_shrink(_label("Je verliest een kwart van je punten", TEXT, 20, Color(IVORY, 0.65))))
	v.add_child(_shrink(_button("Opnieuw vanaf de laatste tankbeurt", func() -> void: game.retry(), 28, true)))
	v.add_child(_shrink(_button("Naar het begin", _restart, 22)))


func show_win() -> void:
	_new_menu("win", 0.5)
	var v := _center_box(10)
	v.add_child(_shrink(_label("Las Palmas, bij zonsopgang", TEXT, 24, AMBER)))
	v.add_child(_shrink(_label("Jullie zijn rond!", TITLE_FONT, 78)))
	var min_ := int(game.elapsed / 60.0)
	for t: String in ["Pieter en Hilke hebben Gran Canaria overleefd", "%d punten verdiend     %d beesten verslagen     %d van de %d plekken bezocht     %d minuten onderweg" % [game.earned, game.kills, game.stamps.size(), Story.PLACES.size(), min_]]:
		v.add_child(_shrink(_label(t, TEXT, 25)))
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	v.add_child(gap)
	v.add_child(_shrink(_button("Nog een keer", _restart, 28, true)))


func _restart() -> void:
	if FileAccess.file_exists(Game.SAVE):
		DirAccess.remove_absolute(Game.SAVE)
	Houses.reset()
	get_tree().reload_current_scene()
