shader_type spatial;
// Rots voor losse monolieten: drie richtingen textuur, verweerde lagen en optioneel gloeiende aders.
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 vein : source_color = vec3(0.);
uniform float bands = 1.0;
varying vec3 w;
varying vec3 wn;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
vec3 tri(sampler2D t, vec3 p, vec3 b) { return texture(t, p.zy).rgb * b.x + texture(t, p.xz).rgb * b.y + texture(t, p.xy).rgb * b.z; }
void fragment() {
	vec3 b = pow(abs(wn), vec3(4.)); b /= b.x + b.y + b.z;
	vec3 d = tri(detail, w * .11, b) * .65 + tri(detail, w * .031, b) * .6;
	float big = texture(noise, vec2(w.x + w.z, w.y * 2.2) * .008).r;
	float band = texture(noise, vec2((w.x - w.z) * .004, w.y * .045)).r;
	vec3 c = COLOR.rgb * d * 1.75 * mix(.72, 1.3, big) * mix(1., mix(.7, 1.28, band), bands);
	c = mix(c, vec3(.13, .15, .05), smoothstep(.72, .95, wn.y) * .55 * big);
	ALBEDO = c;
	ROUGHNESS = .93;
	SPECULAR = .25;
	float v = tri(noise, w * .045, b).r;
	EMISSION = vein * (1. - smoothstep(.0, .035, abs(v - .5))) * (1.6 + .7 * sin(TIME * 1.6 + w.y * .3));
}
