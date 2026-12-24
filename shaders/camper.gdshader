shader_type spatial;
// Lak, ramen, naden en stof van de camper, getekend in modelruimte zodat elke rand scherp blijft.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 top_color : source_color = vec3(.86, .81, .70);
uniform vec3 low_color : source_color = vec3(.075, .33, .36);
uniform vec3 stripe : source_color = vec3(.86, .40, .13);
uniform float dirt = 0.45;
uniform float damage = 0.0;
uniform float night = 0.0;
varying vec3 p;
varying vec3 n;

void vertex() { p = vec3(VERTEX.x, VERTEX.y, -VERTEX.z); n = vec3(NORMAL.x, NORMAL.y, -NORMAL.z); }

float box(vec2 q, vec2 a, vec2 b, float r) {
	vec2 d = abs(q - (a + b) * .5) - (b - a) * .5 + r;
	return length(max(d, 0.)) + min(max(d.x, d.y), 0.) - r;
}

void fragment() {
	float rel = UV.x / max(UV.y, .02);
	float side = step(.45, abs(n.x));
	float d = 9.;
	if (side > .5 && p.z > -2.05) {
		vec2 q = vec2(p.z, rel);
		vec2 k = vec2(1., .92);
		// Voorste zijraam loopt schuin mee met de voorruit.
		float f = box(q * k, vec2(-1.62, .13) * k, vec2(-1.00, .78) * k, .07);
		f = max(f, (-(q.x + 1.66) + rel * .52) * .86);
		d = min(d, f);
		d = min(d, box(q * k, vec2(-.72, .13) * k, vec2(.46, .78) * k, .07));
		d = min(d, box(q * k, vec2(.60, .13) * k, vec2(1.48, .78) * k, .07));
		d = min(d, box(q * k, vec2(1.62, .13) * k, vec2(2.40, .78) * k, .07));
	}
	if (n.z < -.25 && p.z < -1.35 && n.y < .97) {
		float w = .84 - .10 * (p.y - 1.2);
		d = min(d, box(vec2(p.x / w, p.y), vec2(-.98, 1.235), vec2(.98, 1.93), .09));
	}
	if (p.z > 2.5 && side < .5) d = min(d, box(p.xy, vec2(-.62, 1.24), vec2(.62, 1.74), .09));
	float aa = max(fwidth(d), .002);
	float glass = 1. - smoothstep(-aa, aa, d);
	float rubber = 1. - smoothstep(-aa, aa, abs(d - .012) - .018);
	float h = UV.x;
	float e = max(fwidth(h), .002);
	vec3 c = mix(low_color, top_color, smoothstep(-e, e, h + .055));
	float st = 1. - smoothstep(-e, e, abs(h + .055) - .032);
	float st2 = 1. - smoothstep(-e, e, abs(h + .125) - .008);
	c = mix(c, stripe, max(st, st2 * .9));
	c = mix(vec3(.025), c, smoothstep(.49, .50, p.y));
	// Naden van deuren en motorkap.
	float seam = 1.;
	if (side > .5) {
		for (int i = 0; i < 4; i++) {
			float x = i == 0 ? -1.70 : i == 1 ? -.86 : i == 2 ? .53 : 2.52;
			seam = min(seam, smoothstep(.0, .011, abs(p.z - x) - .003 + step(rel, -3.) + step(.9, rel)));
		}
		seam = min(seam, smoothstep(0., .012, abs(rel - .04) - .004 + step(p.z, .5)));
	} else if (p.z < -2.) seam = min(seam, smoothstep(0., .011, abs(abs(p.x) - .70) - .003 + step(1.2, p.y) + step(p.y, .86)));
	else if (p.z > 2.5) seam = min(seam, smoothstep(0., .011, abs(abs(p.x) - .72) - .003));
	c *= mix(.22, 1., seam);
	float a = texture(noise, p.zy * .55 + p.x * .2).r;
	float b = texture(noise, p.zy * 2.3 + p.x).r;
	float low = clamp(1.25 - p.y * .95, 0., 1.);
	float dust = clamp(dirt * (low * 1.3 + .15) * (a * .9 + b * .7) , 0., .85);
	c = mix(c, vec3(.30, .20, .125), dust);
	float burn = smoothstep(1. - damage * .75, 1.15 - damage * .6, a * .7 + b * .45);
	c = mix(c, vec3(.03, .026, .024), burn * .9);
	ROUGHNESS = mix(mix(.24, .85, dust), .9, burn);
	SPECULAR = .6;
	CLEARCOAT = .5 * (1. - dust) * (1. - burn);
	CLEARCOAT_ROUGHNESS = .08;
	c = mix(c, vec3(.012), rubber);
	ROUGHNESS = mix(ROUGHNESS, .8, rubber);
	vec3 g = vec3(.016, .022, .026) + vec3(.10, .055, .02) * night * smoothstep(-.02, -.2, d);
	c = mix(c, g, glass * (1. - rubber));
	ROUGHNESS = mix(ROUGHNESS, .05 + dust * .25, glass * (1. - rubber));
	EMISSION = vec3(1., .62, .28) * night * glass * (1. - rubber) * .10;
	ALBEDO = c;
}
