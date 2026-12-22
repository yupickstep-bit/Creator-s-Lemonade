shader_type spatial;
// A crystal you look into: cracked ice under its faces (seen twice, the second time deeper in), each face a little lighter
// or darker than the next, light gathering toward the tips and along the edges. It was one flat pale colour.
render_mode cull_back;

uniform vec3 col : source_color = vec3(0.66, 0.88, 1.0);
uniform sampler2D ice : source_color, filter_linear_mipmap, repeat_enable;
uniform float glow = 1.0;
uniform float tiles = 0.9;   // of the ice a metre of the model

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

vec2 face_uv(vec3 p) {   // each face takes the ice along its own steepest side
	vec3 a = abs(normalize(ln));
	return a.x > a.y && a.x > a.z ? p.zy : (a.y > a.z ? p.xz : p.xy);
}

void fragment() {
	vec3 fn = floor(normalize(ln) * 6.0 + 0.5);
	float face = fract(sin(dot(fn, vec3(12.99, 78.23, 37.72))) * 43758.5);
	vec3 into = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz;
	float top = texture(ice, face_uv(lp) * tiles).g;
	float deep = texture(ice, (face_uv(lp) + face_uv(into) * 0.22) * tiles * 1.7 + 0.37).g;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float tip = smoothstep(-0.1, 1.3, lp.y);
	float vein = smoothstep(0.42, 0.8, deep);
	ALBEDO = col * mix(0.16, 0.62, top * 0.6 + face * 0.4);
	EMISSION = col * glow * (0.05 + 0.34 * vein * (0.35 + tip) + 0.16 * tip * face + 0.45 * rim);
	ROUGHNESS = mix(0.32, 0.1, top);
	SPECULAR = 0.65;
}
