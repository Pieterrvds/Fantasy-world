shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled;
uniform float power = 1.0;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	float rim = pow(1. - abs(dot(NORMAL, VIEW)), 2.4);
	float wave = .5 + .5 * sin(p.y * 26. - TIME * 9. + sin(p.x * 9. + p.z * 7.) * 1.6);
	ALBEDO = mix(vec3(.10, .55, 1.), vec3(.65, .95, 1.), rim) * (rim * 1.1 + wave * .10) * power;
}
