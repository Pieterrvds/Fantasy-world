// Vrij zicht: wat tussen de camera en het doel staat, lost op in een fijn stippenpatroon.
global uniform vec3 clear_from;
global uniform vec3 clear_to;
global uniform float clear_house; // 1: ook gevels, omdat er een wezen achter zit
global uniform float clear_wide; // straal van het kijkgat bij het doel

bool in_the_way(vec3 w, vec2 px) {
	vec3 d = clear_to - clear_from;
	float len = length(d);
	d /= max(len, 0.01);
	vec3 q = w - clear_from;
	float t = dot(q, d);
	float near = 1.0 - smoothstep(1.2, 2.6, length(q));
	float r = length(q - d * t);
	float wide = mix(min(1.1, clear_wide), clear_wide, clamp(t / 22.0, 0.0, 1.0));
	float hole = (1.0 - smoothstep(wide * 0.6, wide, r)) * step(0.0, t) * (1.0 - smoothstep(len - 3.0, len - 1.5, t));
	float hide = max(near, hole * 0.93);
	return hide > fract(52.9829189 * fract(dot(floor(px), vec2(0.06711056, 0.00583715)))) && hide > 0.02;
}
