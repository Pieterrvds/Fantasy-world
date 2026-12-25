class_name Sky3D
extends Node3D
## Dag, avond en nacht. `hour` loopt van 0 tot 24.

const NOISE := preload("res://textures/noise.webp")

var hour := 17.6
## Hoe dreigend de lucht is (0 tot 1), bijvoorbeeld bij een draak.
var menace := 0.0

var env := Environment.new()
var sun := DirectionalLight3D.new()
var moon := DirectionalLight3D.new()
## Zacht tegenlicht uit de hemel, zodat schaduwen niet dichtslibben.
var fill := DirectionalLight3D.new()
var _mat := ShaderMaterial.new()
var _menace := 0.0
var _drawn := Vector2(-99, 0)

# uur, boven, horizon, zonkleur, zonsterkte, omgevingslicht, sterkte
const KEYS := [
	[0.0, Color("0a1024"), Color("18213c"), Color("000000"), 0.0, Color("5c74b0"), 0.62],
	[5.2, Color("0d1630"), Color("2a2c48"), Color("30202a"), 0.0, Color("6076ac"), 0.62],
	[6.6, Color("2b4470"), Color("d98a62"), Color("ff9a58"), 0.75, Color("8c90b4"), 0.62],
	[8.5, Color("3a6db0"), Color("c9cdd0"), Color("ffdcae"), 1.7, Color("a9bcd8"), 0.60],
	[13.0, Color("2f66b0"), Color("b4cbdc"), Color("fff2dc"), 2.1, Color("b4c8e4"), 0.60],
	[16.6, Color("35639f"), Color("d6c3a4"), Color("ffd394"), 1.85, Color("b0b6cc"), 0.56],
	[18.2, Color("2c4879"), Color("eb9a5c"), Color("ff9c4c"), 1.45, Color("9c94b2"), 0.56],
	[19.2, Color("1e2b55"), Color("c4594a"), Color("ff6a34"), 0.55, Color("7f7cab"), 0.60],
	[20.2, Color("101a38"), Color("453556"), Color("50242a"), 0.0, Color("667ab6"), 0.62],
	[24.0, Color("0a1024"), Color("18213c"), Color("000000"), 0.0, Color("5c74b0"), 0.62],
]


func _ready() -> void:
	_mat.shader = preload("res://shaders/sky.gdshader")
	_mat.set_shader_parameter("noise", NOISE)
	var sky := Sky.new()
	sky.sky_material = _mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.05
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.02
	env.adjustment_saturation = 0.96
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	for l: DirectionalLight3D in [sun, moon]:
		l.shadow_enabled = l == sun
		l.shadow_bias = 0.06
		l.shadow_normal_bias = 1.6
		l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		l.directional_shadow_max_distance = 115.0
		l.directional_shadow_split_1 = 0.22
		l.directional_shadow_fade_start = 0.85
		l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		add_child(l)
	moon.light_color = Color(0.55, 0.68, 1.0)
	fill.light_specular = 0.0
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(fill)
	refresh(0.0)


static func low_end() -> bool:
	return OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile")


func night() -> float:
	return clampf(maxf(smoothstep(19.0, 20.3, hour), 1.0 - smoothstep(5.2, 6.6, hour)), 0.0, 1.0)


func refresh(delta: float) -> void:
	hour = fposmod(hour, 24.0)
	_menace = lerpf(_menace, menace, minf(1.0, delta * 0.7)) if delta > 0.0 else menace
	var k := 0
	while k < KEYS.size() - 2 and KEYS[k + 1][0] <= hour:
		k += 1
	var a: Array = KEYS[k]
	var b: Array = KEYS[k + 1]
	var f: float = (hour - a[0]) / (b[0] - a[0])
	var top: Color = a[1].lerp(b[1], f)
	var hor: Color = a[2].lerp(b[2], f)
	var sc: Color = a[3].lerp(b[3], f)
	var power := lerpf(a[4], b[4], f)
	var amb: Color = a[5].lerp(b[5], f)
	top = top.lerp(top.darkened(0.55), _menace)
	hor = hor.lerp(Color(0.33, 0.13, 0.09), _menace * 0.5)
	# De zon gaat onder in het westen (-x) en komt op in het oosten.
	var ang := (hour - 6.3) / 12.9 * PI
	var dir := Vector3(cos(ang), sin(ang) * 0.86, sin(ang) * 0.38 + 0.12).normalized()
	var n := night()
	sun.visible = power > 0.02
	if sun.visible:
		var d := dir
		d.y = maxf(d.y, 0.07)
		sun.look_at_from_position(Vector3.ZERO, -d.normalized(), Vector3.UP)
	sun.light_color = sc
	sun.light_energy = power * (1.0 - _menace * 0.45)
	var md := Vector3(-0.42, 0.66, 0.5).normalized()
	moon.look_at_from_position(Vector3.ZERO, -md, Vector3.UP)
	moon.visible = n > 0.05
	moon.light_energy = 0.62 * n
	moon.shadow_enabled = n > 0.6 and not sun.visible
	fill.look_at_from_position(Vector3.ZERO, Vector3(dir.x * 0.7, -0.8, dir.z * 0.7 - 0.2), Vector3.UP)
	fill.light_color = amb
	fill.light_energy = lerpf(0.42, 0.2, n)
	env.ambient_light_color = amb
	env.ambient_light_energy = lerpf(a[6], b[6], f) * 2.0
	env.fog_light_color = hor.lerp(top, 0.35)
	env.fog_light_energy = 0.8
	env.fog_sun_scatter = 0.25 * (1.0 - n)
	env.fog_density = lerpf(0.00026, 0.00042, n) + _menace * 0.0006
	if absf(hour - _drawn.x) < 0.012 and absf(_menace - _drawn.y) < 0.015:
		return
	_drawn = Vector2(hour, _menace)
	_mat.set_shader_parameter("top", top)
	_mat.set_shader_parameter("horizon", hor)
	_mat.set_shader_parameter("sun_color", sc)
	_mat.set_shader_parameter("sun_dir", dir)
	_mat.set_shader_parameter("moon_dir", md)
	_mat.set_shader_parameter("night", n)
	_mat.set_shader_parameter("menace", _menace)
	_mat.set_shader_parameter("cloud_shift", hour * 0.12)
