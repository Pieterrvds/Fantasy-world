shader_type sky;
uniform vec3 top : source_color = vec3(0.1, 0.2, 0.4);
uniform vec3 horizon : source_color = vec3(0.9, 0.5, 0.3);
uniform vec3 sun_color : source_color = vec3(1.0, 0.6, 0.3);
uniform vec3 sun_dir = vec3(0.0, 0.2, -1.0);
uniform vec3 moon_dir = vec3(0.3, 0.6, 0.5);
uniform float night = 0.0;
uniform float cloud_shift = 0.0;
uniform float menace = 0.0;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 e = EYEDIR;
	float up = max(e.y, 0.0);
	float s = max(dot(e, sun_dir), 0.0);
	vec3 col = mix(horizon, top, pow(smoothstep(0.0, 0.62, up), 0.55));
	// Warme gloed rond de zon, breder aan de horizon.
	col += sun_color * pow(s, 6.0) * 0.32 * (1.0 - up) + sun_color * pow(s, 60.0) * 0.5;
	col += sun_color * smoothstep(0.99955, 0.9998, dot(e, sun_dir)) * 9.0 * (1.0 - night);
	if (night > 0.01) {
		vec3 g = e * 190.0;
		vec3 c = floor(g);
		float h = hash(c);
		float star = step(0.9965, h) * smoothstep(0.5, 0.1, length(fract(g) - 0.5));
		star *= 0.6 + 0.4 * sin(TIME * (1.0 + h * 40.0) + h * 900.0);
		float milky = texture(noise, vec2(atan(e.x, e.z) * 0.4, e.y * 0.7 + 0.2)).r;
		col += (vec3(0.8, 0.88, 1.0) * star * 1.5 + vec3(0.10, 0.11, 0.17) * pow(milky, 3.0) * 0.6) * night * smoothstep(0.02, 0.25, up);
		float m = dot(e, moon_dir);
		float disc = smoothstep(0.99930, 0.99945, m);
		vec2 mp = (e - moon_dir * m).xz * 26.0;
		col = mix(col, vec3(1.0, 0.97, 0.88) * (0.75 + 0.45 * texture(noise, mp * 0.35).r) * 1.5, disc * night);
		col += vec3(0.30, 0.36, 0.5) * pow(max(m, 0.0), 90.0) * 0.5 * night;
	}
	if (e.y > 0.015) {
		vec2 p = e.xz / (e.y + 0.12);
		float c1 = texture(noise, p * 0.055 + cloud_shift * vec2(0.6, 0.2)).r;
		float c2 = texture(noise, p * 0.19 - cloud_shift * vec2(0.3, 0.5)).g;
		float c3 = texture(noise, p * 0.55 + cloud_shift).b;
		float d = c1 * 0.6 + c2 * 0.3 + c3 * 0.13;
		float cover = smoothstep(0.50 - menace * 0.16, 0.72, d) * smoothstep(0.015, 0.16, e.y);
		vec3 lit = mix(top * 0.55 + horizon * 0.22, horizon * 1.05 + sun_color * (0.25 + pow(s, 3.0) * 0.9), smoothstep(0.75, 0.45, d));
		lit = mix(lit, vec3(0.055, 0.06, 0.085), night * 0.75);
		col = mix(col, lit, cover * 0.88);
	}
	if (e.y < 0.0) {
		col = mix(horizon * 0.75, top * 0.35, smoothstep(0.0, -0.3, e.y));
	}
	COLOR = col;
}
