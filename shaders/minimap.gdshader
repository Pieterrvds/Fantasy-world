shader_type canvas_item;
uniform vec2 center = vec2(.5);
uniform float angle = 0.;
uniform float zoom = .09;
void fragment() {
	vec2 p = UV * 2. - 1.;
	float r = length(p);
	float s = sin(angle), c = cos(angle);
	vec2 q = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	vec2 u = center + q * zoom;
	vec4 t = texture(TEXTURE, u);
	float g = dot(t.rgb, vec3(.33));
	vec3 col = mix(vec3(g), t.rgb, .75) * vec3(1.02, .95, .86);
	if (u.x < 0. || u.y < 0. || u.x > 1. || u.y > 1.) col = vec3(.03, .06, .09);
	col *= 1. - .45 * smoothstep(.6, 1., r);
	COLOR = vec4(col, (1. - smoothstep(.985, 1., r)) * .94);
}
