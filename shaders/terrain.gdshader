shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// Hoogte komt per hoekpunt uit de kaart, kleur uit het satellietbeeld, fijn detail uit twee texturen.

uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D normals : filter_linear_mipmap, repeat_disable, hint_normal;
uniform sampler2D colors : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D ground_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float half_size = 3584.0;
uniform float cell = 4.0;

varying vec3 wpos;

float h_at(vec2 xz) {
	ivec2 s = textureSize(heights, 0);
	ivec2 p = clamp(ivec2(round((xz + half_size) / cell)), ivec2(0), s - 1);
	return texelFetch(heights, p, 0).r;
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	w.y = h_at(w.xz) + VERTEX.y * size * 0.06;
	wpos = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 uv = (wpos.xz + half_size + cell * 0.5) / (2.0 * half_size + cell);
	vec3 n = texture(normals, uv).xyz * 2.0 - 1.0;
	n = normalize(vec3(n.x, max(n.z, 0.05), n.y));
	vec3 base = texture(colors, (wpos.xz + half_size) / (2.0 * half_size)).rgb;
	base = base * 0.62;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float steep = smoothstep(0.80, 0.62, n.y);
	float near = 1.0 - smoothstep(60.0, 420.0, dist);
	vec3 px = dFdx(wpos);
	vec3 py = dFdy(wpos);

	// Grof kleurverschil zodat het satellietbeeld van dichtbij niet wazig oogt.
	float big = texture(noise, wpos.xz * 0.011).r;
	vec3 g2 = texture(ground_detail, wpos.zx * 0.047 + 0.3).rgb;
	float mid = g2.b;
	vec3 col = base * mix(1.0, g2.b * 2.0, 0.55);
	vec2 bump = vec2(0.0);
	// Fijne korrel, steentjes en droge grond, alleen waar je het kunt zien.
	if (near > 0.0) {
		vec3 g1 = textureGrad(ground_detail, wpos.xz * 0.23, px.xz * 0.23, py.xz * 0.23).rgb;
		col *= mix(1.0, g1.b * 2.0, near * 0.85);
		bump = (g1.rg * 2.0 - 1.0) * 0.35 * near;
		if (dist < 45.0) {
			vec3 g0 = textureGrad(ground_detail, wpos.zx * 0.9, px.zx * 0.9, py.zx * 0.9).rgb;
			float close = 1.0 - smoothstep(12.0, 45.0, dist);
			col *= mix(1.0, g0.b * 2.0, close * 0.6);
			bump += (g0.rg * 2.0 - 1.0) * 0.4 * close;
		}
	}
	vec3 far_n = vec3(0.0);
	if (steep > 0.0) {
		float ax = abs(n.x) / (abs(n.x) + abs(n.z) + 0.001);
		vec2 s = vec2(0.075, 0.11);
		vec2 ruv = (ax > 0.5 ? wpos.zy : wpos.xy) * s;
		vec2 rdx = (ax > 0.5 ? px.zy : px.xy) * s;
		vec2 rdy = (ax > 0.5 ? py.zy : py.xy) * s;
		vec3 rk = textureGrad(rock_detail, ruv, rdx, rdy).rgb;
		vec3 far_rock = textureGrad(rock_detail, vec2(wpos.x + wpos.z, wpos.y * 1.6) * 0.017, vec2(px.x + px.z, px.y * 1.6) * 0.017, vec2(py.x + py.z, py.y * 1.6) * 0.017).rgb;
		// Gelaagde vulkanische wanden.
		float layer = sin(wpos.y * 0.85 + big * 7.0) * 0.5 + 0.5;
		vec3 rock_col = mix(base * vec3(0.95, 0.86, 0.80), vec3(0.30, 0.235, 0.19), 0.45) * mix(0.82, 1.12, layer);
		rock_col *= mix(1.0, rk.b * 2.0, near * 0.9) * mix(1.0, far_rock.b * 2.0, 0.6);
		col = mix(col, rock_col, steep);
		bump = mix(bump, (rk.rg * 2.0 - 1.0) * 0.7 * near, steep);
		far_n = vec3(far_rock.r - 0.5, 0.0, far_rock.g - 0.5) * steep * 0.9;
	}
	col *= mix(0.82, 1.16, big) * mix(0.92, 1.08, mid);
	// Nat zand aan de waterlijn.
	col *= mix(0.62, 1.0, smoothstep(0.1, 1.1, wpos.y));
	n = normalize(n + vec3(bump.x, 0.0, bump.y) + far_n);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = mix(0.95, 0.8, steep);
	SPECULAR = 0.25;
}
