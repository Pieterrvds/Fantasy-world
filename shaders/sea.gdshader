shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 shallow : source_color = vec3(0.09, 0.27, 0.29);
uniform vec3 deep : source_color = vec3(0.012, 0.055, 0.10);
uniform float glow = 0.0;
varying vec3 wpos;

float ground(vec2 xz) {
	vec2 g = (xz + 3584.0) / 4.0;
	ivec2 i = ivec2(floor(g));
	if (i.x < 0 || i.y < 0 || i.x > 1791 || i.y > 1791) return -42.0;
	vec2 f = fract(g);
	float a = texelFetch(heights, i, 0).r;
	float b = texelFetch(heights, i + ivec2(1, 0), 0).r;
	float c = texelFetch(heights, i + ivec2(0, 1), 0).r;
	float d = texelFetch(heights, i + ivec2(1, 1), 0).r;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 wave(vec2 p, vec2 dir, float scale) {
	float e = 0.014;
	vec2 q = p * scale + dir * TIME;
	float a = texture(noise, q).r;
	return vec2(texture(noise, q + vec2(e, 0.0)).r - a, texture(noise, q + vec2(0.0, e)).r - a) / e;
}

void fragment() {
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float depth = max(-ground(wpos.xz), 0.0);
	vec2 w = wave(wpos.xz, vec2(0.010, 0.006), 0.021) * 0.05 + wave(wpos.zx, vec2(-0.012, 0.009), 0.067) * 0.035
		+ wave(wpos.xz, vec2(0.004, -0.003), 0.0045) * 0.05;
	float calm = 1.6 / (1.0 + dist * 0.006);
	vec3 n = normalize(vec3(-w.x * calm, 1.0, -w.y * calm));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 col = mix(shallow, deep, 1.0 - exp(-depth * 0.3));
	// Branding: banden die naar het strand rollen.
	float foam_n = texture(noise, wpos.xz * 0.05 + vec2(TIME * 0.01, 0.0)).g;
	float band = sin(depth * 2.4 + TIME * 0.9 + foam_n * 5.0);
	float foam = smoothstep(2.6, 0.0, depth) * smoothstep(0.35, 0.95, band * 0.5 + foam_n * 0.9);
	foam = max(foam, smoothstep(0.32, 0.0, depth) * 0.9);
	col = mix(col, vec3(0.86, 0.9, 0.9), clamp(foam, 0.0, 1.0) * (1.0 - smoothstep(500.0, 1500.0, dist)));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	ALBEDO = col;
	EMISSION = vec3(0.1, 0.8, 0.75) * glow * smoothstep(3.0, 0.0, depth) * foam_n;
	ROUGHNESS = mix(0.13, 0.6, foam);
	SPECULAR = 0.6;
	METALLIC = 0.0;
	ALPHA = clamp(0.55 + depth * 0.35 + fres * 0.4 + foam, 0.0, 1.0);
}
