shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rock_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float sway = 1.0;
#include "res://shaders/clear.gdshaderinc"
varying vec3 wpos;
varying vec3 opos;
varying vec3 tint;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	opos = VERTEX * length(MODEL_MATRIX[1].xyz) + root;
	float h = UV.x < -1.5 ? 0.0 : max(VERTEX.y, 0.0);
	float s = sin(TIME * 1.3 + root.x * 0.31 + root.z * 0.17) * 0.5 + sin(TIME * 2.9 + w.x * 0.6 + w.z * 0.5) * 0.28;
	VERTEX.xz += vec2(0.8, 0.6) * s * h * h * 0.0016 * sway;
	wpos = w;
	float r = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	tint = mix(vec3(0.80, 0.82, 0.78), vec3(1.14, 1.08, 0.98), r);
}

void fragment() {
	vec4 t = vec4(1.0);
	if (UV.x >= 0.0) t = texture(atlas, UV);
	else if (UV.x < -1.5) t.rgb = vec3(texture(rock_detail, opos.xy * 0.3 + opos.zy * 0.17).b * texture(rock_detail, opos.zy * 0.11).b * 4.0);
	ALBEDO = t.rgb * COLOR.rgb * tint * vec3(0.92, 0.84, 0.86);
	ALPHA = t.a;
	if (!IN_SHADOW_PASS && in_the_way(wpos, FRAGCOORD.xy)) ALPHA = 0.0;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.9;
	SPECULAR = 0.12;
	BACKLIGHT = UV.y < 0.5 && UV.x >= 0.0 ? ALBEDO * 0.45 : vec3(0.0);
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
