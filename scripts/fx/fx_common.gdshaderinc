// Shared by every attack effect (scripts/attack_fx.gd): the element's colours, from its darkest glow to its hottest.
uniform vec3 hot0 = vec3(0.32, 0.03, 0.0);
uniform vec3 hot1 = vec3(1.5, 0.42, 0.05);
uniform vec3 hot2 = vec3(2.6, 1.9, 0.9);
uniform float glow = 1.0;

vec3 ramp(float h) {   // the same steps as ramp() in tools/art_kit/scripts/attack_fx_art.py
	vec3 a = hot0 * smoothstep(0.0, 0.35, h);
	return (a + (hot1 - a) * smoothstep(0.15, 0.6, h) + (hot2 - hot1) * smoothstep(0.55, 1.0, h)) * glow;
}

float hash1(float x) { return fract(sin(x * 91.3458) * 47453.5453); }
