shader_type spatial;
render_mode depth_draw_never;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(.05, .55, .62);
uniform float magic = 0.25;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; }
void fragment() {
	float a = texture(noise, w.xz * .06 + TIME * .012).r;
	float b = texture(noise, w.xz * .11 - TIME * .017).r;
	float c = 1. - smoothstep(.0, .09, abs(a - b));
	ALBEDO = tint * .5;
	EMISSION = tint * magic * (.35 + c * 1.6);
	ROUGHNESS = .06;
	METALLIC = .1;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((a - .5) * .25, 0., (b - .5) * .25, 0.)).xyz);
	ALPHA = .88 * (1. - smoothstep(.86, 1., length(UV * 2. - 1.)));
}
