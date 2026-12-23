// The riftstorm you see coming (scripts/roads.gd): one bank of heaped cloud boiling over the land, ragged along its top, dust
// at its foot, its ends lost in the air, lit from inside where lightning runs in it.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D clouds_tex : repeat_enable, filter_linear_mipmap;
uniform float day = 1.0;
uniform float show = 1.0;
uniform vec3 bolt = vec3(0.0);           // where the lightning is, along and up, and how bright
varying vec3 w;

float heap(vec2 p) { return textureLod(clouds_tex, p * 0.0028, 2.0).b * 0.65 + textureLod(clouds_tex, p * 0.0085, 1.5).g * 0.35; }

void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = vec2(w.z + TIME * 7.0, w.y - TIME * 2.0);
	float h = heap(p);
	float lit = clamp(0.45 + (h - heap(p + vec2(3.0, 8.0))) * 2.6, 0.0, 1.0);   // the light from above on each heap
	float top = 46.0 + 34.0 * textureLod(clouds_tex, vec2(w.z * 0.0013 + TIME * 0.002, 0.37), 3.0).r;
	float foot = smoothstep(-4.0, 16.0, w.y + (h - 0.5) * 26.0);
	vec3 c = mix(vec3(0.020, 0.018, 0.028), vec3(0.150, 0.150, 0.185), lit * smoothstep(-6.0, 60.0, w.y));
	c = mix(vec3(0.085, 0.074, 0.068), c, foot) * mix(0.12, 1.0, day);
	vec2 b = (vec2(w.z, w.y) - bolt.xy) * vec2(0.018, 0.03);
	c += vec3(0.42, 0.50, 0.85) * bolt.z * exp(-dot(b, b)) * (0.25 + h);
	ALBEDO = c;
	ALPHA = smoothstep(top, top - 24.0, w.y - (h - 0.5) * 46.0) * mix(0.62, 0.98, foot) * (1.0 - smoothstep(0.6, 1.0, abs(UV.x - 0.5) * 2.0)) * show;
}
