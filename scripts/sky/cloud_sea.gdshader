// The sea of clouds round Lefisha's hall (scripts/lef_lounge.gd): rolling banks raised from the pack's cloud noise, higher
// far out, lit from the sun's side and thinning away into the sky.
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform sampler2D clouds_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 lit : source_color = vec3(1.0, 0.86, 0.78);
uniform vec3 shade : source_color = vec3(0.6, 0.45, 0.55);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
varying vec2 w;

// heaped cloud: rounded tops with creases between them, from a blurred level of the noise so no sharp peaks stand up
float puff(vec2 uv, float lod, float o) {
	float n = textureLod(clouds_tex, uv + vec2(o, 0.0), lod).g + textureLod(clouds_tex, uv - vec2(o, 0.0), lod).g + textureLod(clouds_tex, uv + vec2(0.0, o), lod).g + textureLod(clouds_tex, uv - vec2(0.0, o), lod).g;
	float a = 1.0 - min(abs(n * 0.25 - 0.52) * 2.7, 1.0);
	return 1.0 - a * a * a;
}

float bank(vec2 p) {
	float t = TIME * 0.0011;
	return puff(p * 0.0032 + vec2(t, t * 0.4), 5.0, 0.016) * 0.7 + puff(p * 0.0105 - vec2(t * 1.6, 0.0), 4.5, 0.012) * 0.3;
}

void vertex() {
	w = VERTEX.xz;
	VERTEX.y += (bank(w) - 0.55) * mix(5.0, 17.0, smoothstep(30.0, 190.0, length(w)));
}

void fragment() {
	float e = 3.0;
	float h = bank(w);
	vec2 g = vec2(bank(w + vec2(e, 0.0)) - h, bank(w + vec2(0.0, e)) - h) * 13.0;
	float l = dot(normalize(vec3(-g.x, 1.0, -g.y)), normalize(sun_dir + vec3(0.0, 0.35, 0.0)));
	ALBEDO = mix(shade, lit, clamp(smoothstep(0.1, 0.95, l) * 0.7 + smoothstep(0.35, 0.75, h) * 0.45, 0.0, 1.0));
	ALPHA = 1.0 - smoothstep(120.0, 225.0, length(w));
}
