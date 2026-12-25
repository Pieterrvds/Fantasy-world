shader_type canvas_item;
void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.0, 0.9);
	COLOR = vec4(0.03, 0.02, 0.05, smoothstep(0.16, 0.62, dot(d, d) * 1.35) * 0.62);
}
