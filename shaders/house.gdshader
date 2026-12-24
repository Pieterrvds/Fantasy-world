shader_type spatial;
// Een blok wordt een huis: gevel, ramen, deuren en licht komen uit maten en een willekeurig getal.
// INSTANCE_CUSTOM: verdiepingen, soort (0 huis, 1 flat, 2 hotel, 3 loods), toeval, -
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float night = 0.0;
varying vec3 lpos;
varying flat vec3 lnor;
varying flat vec3 size;
varying flat vec4 info;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lpos = VERTEX * size;
	lnor = round(NORMAL);
	info = INSTANCE_CUSTOM;
}

vec3 wall_color(float r, float kind) {
	if (kind > 2.5) return mix(vec3(0.52, 0.53, 0.53), vec3(0.60, 0.54, 0.45), r);
	if (kind > 0.5 && kind < 1.5) return r < 0.5 ? vec3(0.66, 0.63, 0.57) : (r < 0.7 ? vec3(0.62, 0.50, 0.36) : (r < 0.85 ? vec3(0.50, 0.53, 0.56) : vec3(0.62, 0.40, 0.31)));
	if (kind > 1.5) return mix(vec3(0.72, 0.70, 0.66), vec3(0.70, 0.60, 0.47), step(0.6, r));
	if (r < 0.46) return vec3(0.76, 0.74, 0.69);
	if (r < 0.58) return vec3(0.70, 0.55, 0.34);
	if (r < 0.68) return vec3(0.62, 0.33, 0.24);
	if (r < 0.76) return vec3(0.42, 0.55, 0.62);
	if (r < 0.84) return vec3(0.68, 0.60, 0.40);
	if (r < 0.92) return vec3(0.58, 0.42, 0.36);
	return vec3(0.45, 0.53, 0.44);
}

void fragment() {
	float kind = info.y;
	float seed = info.z;
	vec3 wc = wall_color(seed, kind);
	float base = 4.0; // zoveel steekt de fundering onder de grond
	float y = lpos.y - base;
	bool xside = abs(lnor.x) > 0.5;
	float u = xside ? lpos.z : lpos.x;
	float w = xside ? size.z : size.x;
	vec3 col = wc;
	float rough = 0.92;
	vec3 emit = vec3(0.0);
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dirt = texture(noise, vec2(u, lpos.y) * 0.05 + seed).r;
	if (abs(lnor.y) > 0.5) {
		col = mix(vec3(0.44, 0.33, 0.26), vec3(0.50, 0.49, 0.46), step(0.45, fract(seed * 7.0))) * mix(0.7, 1.15, texture(noise, wp.xz * 0.08).g);
	} else {
		col *= mix(0.78, 1.06, dirt);
		col *= mix(0.72, 1.0, smoothstep(0.0, 1.6, y + dirt));
		float fh = 3.0;
		float gap = kind > 2.5 ? 6.5 : (kind > 1.5 ? 3.6 : 3.1);
		float n = max(1.0, floor((w - 0.8) / gap));
		float cell = (w - 0.8) / n;
		float cx = (u + w * 0.5 - 0.4) / cell;
		vec2 id = vec2(floor(cx), floor(y / fh));
		vec2 q = vec2((fract(cx) - 0.5) * cell, fract(y / fh) * fh);
		float r = hash(vec3(id, floor(seed * 991.0) + (xside ? 7.0 : 0.0) + lnor.x + lnor.z * 3.0));
		bool inside = y > 0.0 && id.y < info.x && abs(u) < w * 0.5 - 0.4;
		vec2 half_w = kind > 1.5 && kind < 2.5 ? vec2(1.25, 1.1) : (kind > 2.5 ? vec2(1.8, 0.45) : vec2(0.58, 0.74));
		float cy = kind > 1.5 && kind < 2.5 ? 1.25 : (kind > 2.5 ? 2.2 : 1.65);
		bool door = id.y < 0.5 && r < 0.32 && kind < 2.5;
		if (door) { half_w = vec2(0.62, 1.1); cy = 1.1; }
		vec2 d = abs(q - vec2(0.0, cy)) - half_w;
		float box = max(d.x, d.y);
		float aa = clamp(fwidth(u) + fwidth(y), 0.005, 0.6);
		if (inside && (r > 0.12 || door)) {
			float frame = 1.0 - smoothstep(0.10, 0.10 + aa, box);
			vec3 trim = kind < 0.5 ? mix(vec3(0.30, 0.19, 0.11), vec3(0.16, 0.30, 0.38), step(0.6, fract(seed * 13.0))) : vec3(0.70, 0.69, 0.66);
			col = mix(col, trim, frame);
			float glass = 1.0 - smoothstep(-0.05 - aa, -0.05, box);
			float bars = step(0.05, abs(q.x)) * step(0.045, abs(q.y - cy - 0.25));
			glass *= bars;
			if (door) {
				col = mix(col, trim * 0.7, glass);
			} else {
				float lit = step(1.0 - 0.42 * night, hash(vec3(id * 1.7, seed * 77.0 + lnor.x)));
				col = mix(col, vec3(0.045, 0.06, 0.075), glass);
				rough = mix(rough, 0.12, glass);
				vec3 warm = mix(vec3(1.0, 0.60, 0.26), vec3(1.0, 0.82, 0.55), r);
				emit = warm * glass * lit * night * (0.9 + 0.7 * r) * smoothstep(-0.9, 0.9, cy + 0.4 - q.y + 0.5);
			}
			// Schaduw onder de dorpel.
			col *= 1.0 - 0.35 * smoothstep(0.0, -0.22, q.y - cy + half_w.y + 0.02) * step(abs(q.x), half_w.x + 0.1) * smoothstep(-0.5, -0.2, q.y - cy + half_w.y) * (door ? 0.0 : 1.0);
		}
		if (kind > 1.5 && kind < 2.5 && inside) {
			// Balkons van de hotels.
			float rail = step(q.y, 0.95) * step(0.1, q.y);
			col = mix(col, wc * 0.86, rail * 0.8);
			emit *= 1.0 - rail * 0.8;
		}
	}
	ALBEDO = col;
	EMISSION = emit;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
