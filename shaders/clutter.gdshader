shader_type spatial;
render_mode cull_disabled;
// Grasjes en steentjes rond de speler. Elke instantie schuift in het rond mee met de camera; de processor doet niets.
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D clear_map : filter_linear, repeat_disable;
uniform sampler2D colors : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 eye;
uniform float area = 96.0;
uniform float stone = 0.0;
varying vec3 tint;
#include "res://shaders/clear.gdshaderinc"
varying vec3 wpos;

float ground(vec2 xz) {
	vec2 g = clamp((xz + 3584.0) / 4.0, vec2(0.0), vec2(1791.0));
	ivec2 i = ivec2(floor(g));
	vec2 f = fract(g);
	float a = texelFetch(heights, i, 0).r;
	float b = texelFetch(heights, i + ivec2(1, 0), 0).r;
	float c = texelFetch(heights, i + ivec2(0, 1), 0).r;
	float d = texelFetch(heights, i + ivec2(1, 1), 0).r;
	// Zelfde driehoeken als het terrein.
	return f.x + f.y < 1.0 ? a + (b - a) * f.x + (c - a) * f.y : d + (c - d) * (1.0 - f.x) + (b - d) * (1.0 - f.y);
}

void vertex() {
	vec2 home = INSTANCE_CUSTOM.xy * area;
	vec2 at = eye.xz + mod(home - eye.xz, vec2(area)) - area * 0.5;
	// Buiten het vlak telt het vakje mee, zodat het patroon zich niet zichtbaar herhaalt.
	float r = fract(sin(dot(floor((at - home) / area + 0.5) + INSTANCE_CUSTOM.xy, vec2(12.9898, 78.233))) * 43758.5453);
	float h = ground(at);
	float slope = abs(ground(at + vec2(2.0, 0.0)) - h) + abs(ground(at + vec2(0.0, 2.0)) - h);
	float road = textureLod(clear_map, (at + 3584.0 + 2.0) / 7172.0, 0.0).r * 25.5 - 12.7;
	vec3 base = textureLod(colors, (at + 3584.0) / 7168.0, 0.0).rgb;
	float green = clamp((base.g - base.r * 0.86) * 9.0 + 0.45, 0.12, 1.0);
	float size = INSTANCE_CUSTOM.z * mix(0.7, 1.35, r);
	size *= 1.0 - smoothstep(area * 0.33, area * 0.49, distance(at, eye.xz));
	size *= step(0.9 + r, road) * step(0.9, h) * step(slope, stone > 0.5 ? 3.2 : 1.9);
	if (stone < 0.5) size *= step(r, green);
	vec3 p = VERTEX * size;
	if (stone < 0.5) p.xz += vec2(0.8, 0.5) * p.y * p.y * (sin(TIME * 2.1 + at.x * 0.35 + at.y * 0.2) * 0.35 + 0.12);
	float a = INSTANCE_CUSTOM.w * 6.283;
	mat2 turn = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	p.xz = turn * p.xz;
	wpos = vec3(at.x, h, at.y) + p;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wpos, 1.0)).xyz;
	if (stone < 0.5) {
		NORMAL = vec3(0.0, 1.0, 0.0);
		tint = mix(vec3(1.05, 0.92, 0.62), vec3(0.72, 0.92, 0.5), green) * mix(0.75, 1.15, r) * mix(0.55, 1.1, clamp(VERTEX.y - h, 0.0, 1.0));
	} else {
		NORMAL.xz = turn * NORMAL.xz;
		tint = mix(base, vec3(0.42, 0.36, 0.31), 0.5) * mix(0.75, 1.25, r) * mix(0.6, 1.15, clamp((wpos.y - h) / max(size * 0.2, 0.001), 0.0, 1.0));
	}
}

void fragment() {
	if (stone > 0.5) {
		// Vlakke kantjes: de normaal komt uit de driehoek zelf en wijst altijd naar de kijker.
		vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		NORMAL = dot(n, VIEW) < 0.0 ? -n : n;
		ALBEDO = tint * 0.62;
	} else {
		vec4 t = texture(atlas, UV);
		ALBEDO = t.rgb * tint;
		ALPHA = t.a;
		if (in_the_way(wpos, FRAGCOORD.xy)) ALPHA = 0.0;
		ALPHA_SCISSOR_THRESHOLD = 0.4;
		BACKLIGHT = ALBEDO * 0.4;
		if (!FRONT_FACING) NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
