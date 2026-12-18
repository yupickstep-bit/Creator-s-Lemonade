// Wisps: living flame on the shared wisp mesh. Vertex colour: R part (1 core, 0.5 tongue, 0 smoke tail),
// G position along the tongue/tail (0 root .. 1 tip), B random phase. Kinds differ only in these colours.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform vec3 core_colour : source_color = vec3(1.0);
uniform vec3 flame_colour : source_color = vec3(0.5, 0.88, 1.0);
uniform vec3 edge_colour : source_color = vec3(0.16, 0.5, 0.82);
uniform vec3 smoke_colour : source_color = vec3(0.11, 0.23, 0.29);
uniform float intensity = 2.5;
uniform float dark_flame = 0.0;     // 1 for black flames (void): drawn as a dark mix, see wisp.gd
uniform float flicker_speed = 6.0;
uniform float fade = 1.0;           // 0..1, used by blink and death
uniform bool low_quality = false;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float part = COLOR.r, along = COLOR.g, ph = COLOR.b;
	float fres = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	float n = low_quality ? 0.5 : vnoise(vec2(along * 6.0 - TIME * flicker_speed, ph * 17.0 + UV.x * 3.0));
	vec3 c; float a;
	if (part > 0.75) {               // core: white heart, coloured rim
		c = mix(core_colour, flame_colour, fres * 0.8) * (1.4 + 0.3 * sin(TIME * 5.0));
		a = 1.0;
	} else if (part > 0.25) {        // tongues: hot at the root, edge colour and transparent at the tip
		c = mix(mix(core_colour, flame_colour, smoothstep(0.0, 0.35, along)), edge_colour, smoothstep(0.45, 1.0, along));
		a = (1.0 - smoothstep(0.55, 1.0, along + (n - 0.5) * 0.5)) * (0.35 + 0.65 * fres + 0.4 * (1.0 - along));
	} else {                         // smoke tail
		c = mix(flame_colour * 0.6, smoke_colour, along);
		a = (1.0 - along) * 0.5 * (0.6 + 0.4 * n);
	}
	c = mix(c, c * 0.15, dark_flame * step(part, 0.75));
	ALBEDO = c * intensity * a * fade;
	ALPHA = clamp(a * fade, 0.0, 1.0);
}
