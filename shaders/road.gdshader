shader_type spatial;
// UV: meters dwars en meters langs. UV2: halve breedte en soort (0 asfalt, 1 piste).
uniform sampler2D noise : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_detail : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float line(float x, float at, float w, float aa) {
	return 1.0 - smoothstep(w - aa, w + aa, abs(x - at));
}

void fragment() {
	float x = UV.x;
	float s = UV.y;
	float hw = UV2.x;
	float aa = clamp(fwidth(x), 0.01, 1.0);
	vec3 det = texture(ground_detail, wpos.xz * 0.6).rgb;
	float n1 = texture(noise, wpos.xz * 0.02).r;
	float n2 = texture(noise, vec2(x * 0.09, s * 0.013)).g;
	vec3 col = vec3(0.185, 0.180, 0.178) * mix(0.78, 1.3, n1) * mix(0.72, 1.25, det.b);
	// Rijsporen.
	float lane = hw > 5.6 ? hw * 0.5 : hw * 0.5;
	float track = exp(-pow((abs(abs(x) - lane) - 0.85) * 1.9, 2.0));
	col *= 1.0 - 0.22 * track;
	// Scheuren en teerstroken.
	float crack = smoothstep(0.035, 0.0, abs(texture(noise, wpos.xz * 0.045).b - 0.5)) * smoothstep(0.5, 0.75, n1);
	col = mix(col, vec3(0.06), crack * 0.6);
	float wear = smoothstep(0.25, 0.6, texture(noise, wpos.xz * 0.21).r + 0.12);
	float soft = clamp(0.35 / aa, 0.0, 1.0);
	float edge = line(abs(x), hw - 0.45, 0.075, aa) * soft;
	float mid = 0.0;
	if (hw > 5.6) {
		mid = line(abs(x), 0.16, 0.07, aa) + line(abs(x), hw * 0.5, 0.07, aa) * step(fract(s / 9.0), 0.42);
	} else {
		mid = line(x, 0.0, 0.065, aa) * step(fract(s / 7.0), 0.5);
	}
	float paint = clamp(edge + mid * soft, 0.0, 1.0) * wear;
	col = mix(col, vec3(0.74, 0.73, 0.68), paint);
	// Zand in de berm.
	float sand = smoothstep(hw - 0.7, hw + 0.5, abs(x) + (n2 - 0.5) * 1.1);
	vec3 dirt = vec3(0.36, 0.265, 0.19) * mix(0.55, 1.45, det.b) * mix(0.8, 1.15, n1);
	col = mix(col, dirt, max(sand, UV2.y));
	ALBEDO = col;
	ROUGHNESS = mix(0.82, 0.95, sand);
	NORMAL_MAP = vec3(det.rg, 1.0);
	NORMAL_MAP_DEPTH = 0.35;
	SPECULAR = 0.3;
}
