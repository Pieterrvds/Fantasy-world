shader_type spatial;
render_mode cull_disabled;
// Verre bomen: twee gekruiste foto's, tegel in INSTANCE_CUSTOM.x.
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 tint;

void vertex() {
	UV.x = (UV.x + INSTANCE_CUSTOM.x) / 8.0;
	vec3 root = MODEL_MATRIX[3].xyz;
	float r = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	tint = mix(vec3(0.80, 0.82, 0.78), vec3(1.14, 1.08, 0.98), r);
	NORMAL = normalize(vec3(VERTEX.x * 0.8, 0.75, VERTEX.z * 0.8));
}

void fragment() {
	vec4 t = texture(atlas, UV);
	ALBEDO = t.rgb * tint;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
