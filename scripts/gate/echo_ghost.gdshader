// Hidden master ("The Echo of ..."): a ghostly version of a theme's master. Keeps the model's own colour map as light and dark,
// washes it toward a spectral tint, and lets the body fade in drifting bands. Set by EchoMaster.
shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_back, unshaded;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D emission_tex : source_color, filter_linear_mipmap;
uniform bool has_emission = false;
uniform vec3 tint : source_color = vec3(0.55, 0.85, 1.0);
uniform float opacity = 0.62;
uniform float rim_power = 2.2;
uniform float glow = 1.6;
uniform float drift_speed = 0.35;
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float vnoise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	float lum = dot(base, vec3(0.299, 0.587, 0.114));
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	float mist = vnoise(wpos * vec3(1.3, 2.2, 1.3) + vec3(0.0, -TIME * drift_speed, 0.0));
	vec3 col = tint * (0.25 + lum * 1.6) + tint * rim * glow;
	if (has_emission) { col += tint * dot(texture(emission_tex, UV).rgb, vec3(0.34)) * glow * 1.5; }
	ALBEDO = col;
	ALPHA = clamp(opacity * (0.55 + 0.7 * mist) + rim * 0.5, 0.0, 1.0);
}
