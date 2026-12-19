shader_type sky;
// The sky of a gate's "other dimension" landscape (original placeholder; see ART HANDOFF: gate landscape skies).
// Three colours: a = the deep, b = the mid bands, c = the bright ribbons. All around you, below as well as above.
uniform vec3 col_a : source_color = vec3(0.02, 0.01, 0.05);
uniform vec3 col_b : source_color = vec3(0.16, 0.07, 0.31);
uniform vec3 col_c : source_color = vec3(0.54, 0.29, 0.85);
uniform float stars = 0.5;
uniform float swirl = 0.6;

float hash(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float t = TIME * 0.02 * swirl;
	float n = noise(d * 2.2 + vec3(t, -t * 0.6, t * 0.3)) * 0.6 + noise(d * 5.0 - vec3(t * 1.4, 0.0, t)) * 0.4;
	vec3 col = mix(col_a, col_b, smoothstep(0.25, 0.75, n + d.y * 0.15));
	float ribbon = pow(max(0.0, 1.0 - abs(noise(d * 3.0 + vec3(0.0, t * 2.0, 4.0)) - 0.5) * 6.0), 3.0);
	col += col_c * ribbon * 0.6;
	vec3 g = floor(d * 140.0);
	float s = hash(g);
	col += vec3(1.0) * step(1.0 - 0.004 * stars, s) * (0.6 + 0.4 * sin(TIME * 2.0 + s * 90.0));
	COLOR = col;
}
