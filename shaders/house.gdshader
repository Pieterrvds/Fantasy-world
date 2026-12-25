shader_type spatial;
// Een blok wordt een huis: gevel, ramen, deuren en licht komen uit maten en een willekeurig getal.
// INSTANCE_CUSTOM: verdiepingen, soort (0 huis, 1 flat, 2 hotel, 3 loods), toeval, -
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float night = 0.0;
#include "res://shaders/clear.gdshaderinc"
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
	if (clear_house > 0.05 && !IN_SHADOW_PASS && clear_house > fract(52.98 * fract(dot(floor(FRAGCOORD.xy), vec2(0.0671, 0.00584)))) * 0.9) {
		if (in_the_way((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy)) discard;
	}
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
		float fine = texture(noise, vec2(u, lpos.y) * 0.42 + seed * 3.0).g;
		col *= mix(0.80, 1.06, dirt) * mix(0.93, 1.05, fine);
		// Afgebladderde pleister en regenstrepen onder de dakrand.
		float peel = smoothstep(0.74, 0.77, dirt * 0.75 + fine * 0.32 + smoothstep(2.2, 0.0, y) * 0.10);
		col = mix(col, wc * vec3(0.66, 0.60, 0.53), peel * 0.75);
		float top = size.y - lpos.y;
		col *= 1.0 - 0.22 * smoothstep(3.5, 0.0, top) * texture(noise, vec2(u * 0.35, lpos.y * 0.02) + seed).b;
		float aa = clamp(fwidth(u) + fwidth(y), 0.005, 0.6);
		float far = smoothstep(0.35, 0.06, aa); // fijne details enkel van dichtbij
		// Hoekstenen en plint van donkere vulkaansteen, zoals op de Canarische Eilanden.
		float cornice = 1.0 - smoothstep(0.30 - aa, 0.30 + aa, abs(top - 0.35));
		col = mix(col, wc * 1.14, cornice * 0.7 * far);
		col *= 1.0 - 0.35 * far * smoothstep(0.30, 0.0, abs(top - 0.82)) * step(0.65, top);
		vec3 stone = vec3(0.235, 0.205, 0.185) * mix(0.72, 1.3, fine) * mix(0.75, 1.2, hash(vec3(floor(vec2(u * 1.25 + step(1.0, mod(lpos.y / 0.42, 2.0)) * 0.5, lpos.y / 0.42)), seed)));
		float joint = min(abs(fract(lpos.y / 0.42) - 0.5), 0.5) * 2.0;
		stone *= mix(1.0, 1.0 - 0.45 * smoothstep(0.86, 0.95, joint), far);
		float edge = w * 0.5 - abs(u);
		float quoin = step(edge, step(1.0, mod(lpos.y / 0.42, 2.0)) * 0.28 + 0.34) * step(kind, 0.5) * step(0.35, fract(seed * 5.3)) * step(0.9, top);
		col = mix(col, stone * (y < 0.55 ? 1.45 : 1.0), max(quoin * far, step(y, 0.55)));
		// Schaduw in de voet van de gevel.
		col *= mix(0.62, 1.0, smoothstep(0.0, 1.3, abs(y)));
		float fh = 3.0;
		float gap = kind > 2.5 ? 6.5 : (kind > 1.5 ? 3.6 : 3.1);
		float n = max(1.0, floor((w - 0.8) / gap));
		float cell = (w - 0.8) / n;
		float cx = (u + w * 0.5 - 0.4) / cell;
		vec2 id = vec2(floor(cx), floor(y / fh));
		vec2 q = vec2((fract(cx) - 0.5) * cell, fract(y / fh) * fh);
		float r = hash(vec3(id, floor(seed * 991.0) + (xside ? 7.0 : 0.0) + lnor.x + lnor.z * 3.0));
		bool inside = y > 0.0 && id.y < info.x && abs(u) < w * 0.5 - 0.4;
		bool hotel = kind > 1.5 && kind < 2.5;
		vec2 half_w = hotel ? vec2(1.25, 1.1) : (kind > 2.5 ? vec2(1.8, 0.45) : vec2(0.52, 0.72));
		float cy = hotel ? 1.25 : (kind > 2.5 ? 2.2 : 1.65);
		bool door = id.y < 0.5 && r < 0.32 && kind < 2.5;
		bool shop = id.y < 0.5 && !door && kind < 1.5 && fract(seed * 17.0) < 0.3;
		if (door) { half_w = vec2(0.62, 1.1); cy = 1.1; }
		if (shop) { half_w = vec2(cell * 0.5 - 0.35, 1.05); cy = 1.25; }
		vec2 d = abs(q - vec2(0.0, cy)) - half_w;
		float box = max(d.x, d.y);
		if (inside && (r > 0.12 || door)) {
			vec3 trim = kind < 0.5 ? (fract(seed * 13.0) < 0.35 ? vec3(0.26, 0.16, 0.09) : (fract(seed * 13.0) < 0.6 ? vec3(0.10, 0.25, 0.17) : (fract(seed * 13.0) < 0.8 ? vec3(0.12, 0.27, 0.38) : vec3(0.62, 0.61, 0.57)))) : vec3(0.62, 0.61, 0.58);
			// Luiken naast het raam.
			if (kind < 1.5 && !door && !shop && fract(seed * 23.0) > 0.4) {
				vec2 sd = vec2(abs(abs(q.x) - half_w.x - 0.34) - 0.26, abs(q.y - cy) - half_w.y);
				float lat = 0.78 + 0.22 * step(0.4, fract(q.y * 9.0));
				col = mix(col, trim * mix(0.92, lat, far), 1.0 - smoothstep(-aa, 0.0, max(sd.x, sd.y)));
			}
			// Slagschaduw van de dagkant op de gevel, dan het kozijn.
			col *= 1.0 - 0.28 * far * (1.0 - smoothstep(0.0, 0.32, max(abs(q.x) - half_w.x, abs(q.y - cy + 0.14) - half_w.y)));
			float frame = 1.0 - smoothstep(0.08, 0.08 + aa, box);
			col = mix(col, trim, frame);
			float glass = 1.0 - smoothstep(-0.05 - aa, -0.05, box);
			float bars = shop ? step(0.04, abs(fract(q.x / 1.1) - 0.5) * 1.1) : step(0.04, abs(q.x)) * step(0.035, abs(q.y - cy - 0.25));
			glass *= bars;
			// Het glas ligt dieper in de muur: de bovenkant en de zijkant vallen in de schaduw.
			vec3 ev = normalize(mat3(INV_VIEW_MATRIX) * -VIEW);
			float deep = smoothstep(half_w.y, half_w.y - 0.32, q.y - cy) * smoothstep(half_w.x, half_w.x - 0.16, abs(q.x));
			if (door) {
				float plank = 0.8 + 0.2 * step(0.08, fract(q.x * 4.0));
				col = mix(col, trim * 0.8 * plank * mix(0.55, 1.0, deep), glass);
			} else {
				float lit = step(1.0 - (shop ? 0.85 : 0.42) * night, hash(vec3(id * 1.7, seed * 77.0 + lnor.x)));
				// Gordijn of lucht in het glas, met wat verschil per raam.
				float cur = step(0.55, r) * smoothstep(half_w.x * 0.35, half_w.x * 0.45, abs(q.x));
				vec3 pane = mix(vec3(0.035, 0.05, 0.065), vec3(0.34, 0.32, 0.28), cur * 0.45) * mix(0.45, 1.0, deep);
				pane += vec3(0.10, 0.12, 0.14) * smoothstep(0.1, 0.7, texture(noise, vec2(u * 0.12 + ev.y, y * 0.12 + r)).r) * (1.0 - night);
				col = mix(col, pane, glass);
				rough = mix(rough, 0.10, glass);
				vec3 warm = mix(vec3(1.0, 0.60, 0.26), vec3(1.0, 0.82, 0.55), r);
				emit = warm * glass * lit * night * (0.9 + 0.7 * r) * mix(0.45, 1.0, deep) * (1.0 - cur * 0.45) * smoothstep(-0.9, 0.9, cy + 0.4 - q.y + 0.5);
			}
			// Vensterbank met schaduw eronder.
			if (!door && !shop) {
				float sill = step(abs(q.x), half_w.x + 0.16) * step(abs(q.y - cy + half_w.y + 0.12), 0.05);
				col = mix(col, wc * 1.18, sill * far);
				col *= 1.0 - 0.35 * smoothstep(0.0, -0.22, q.y - cy + half_w.y + 0.15) * step(abs(q.x), half_w.x + 0.1) * smoothstep(-0.5, -0.2, q.y - cy + half_w.y);
			}
		}
		if (shop && inside) {
			// Gestreepte luifel boven de winkel.
			float aw = step(2.32, q.y) * step(q.y, 2.78);
			vec3 cloth = mix(vec3(0.80, 0.77, 0.70), fract(seed * 31.0) < 0.5 ? vec3(0.62, 0.16, 0.10) : vec3(0.10, 0.36, 0.40), step(0.5, fract(u * 1.6)));
			col = mix(col, cloth * mix(0.75, 1.1, (q.y - 2.32) / 0.46), aw);
			col *= 1.0 - 0.45 * smoothstep(1.75, 2.32, q.y) * step(q.y, 2.32);
			emit *= 1.0 - aw;
		}
		if (hotel && inside) {
			// Balkons van de hotels.
			float rail = step(q.y, 0.95) * step(0.1, q.y);
			col = mix(col, wc * mix(0.70, 0.95, step(0.35, fract(u * 5.0)) * far + (1.0 - far) * 0.6), rail * 0.8);
			emit *= 1.0 - rail * 0.8;
			col *= mix(1.0, 0.7, smoothstep(2.5, 3.0, q.y));
		}
	}
	ALBEDO = col;
	EMISSION = emit;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
