shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(.35, .85, 1.);
uniform float magic = 0.6;
uniform float speed = 0.55;
void fragment() {
	vec2 u = UV;
	float a = texture(noise, vec2(u.x * .7, u.y * .16 - TIME * speed * .42)).r;
	float b = texture(noise, vec2(u.x * 1.9 + .3, u.y * .34 - TIME * speed * .8)).r;
	float s = a * .62 + b * .55;
	float edge = smoothstep(0., .16, UV2.x) * smoothstep(0., .16, 1. - UV2.x);
	float foam = smoothstep(.45, .85, s + UV2.y * UV2.y * .35);
	ALBEDO = mix(tint * .45, vec3(.93, .98, 1.), foam);
	EMISSION = tint * magic * (.25 + foam * .75);
	ROUGHNESS = .2;
	ALPHA = clamp(edge * (.42 + foam * .75) * smoothstep(0., .03, UV2.y), 0., .96);
}
