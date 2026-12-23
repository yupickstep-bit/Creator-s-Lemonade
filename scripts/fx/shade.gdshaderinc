// what the shaders of a body made of smoke share (shade.gdshader, shade_haze.gdshader)
uniform sampler2D flow : repeat_enable, filter_linear_mipmap;   // R clouds
uniform vec3 core : source_color = vec3(0.03, 0.02, 0.05);      // what it is made of
uniform vec3 rim = vec3(0.4, 0.12, 0.8);                        // the light along its edges (over 1 it blooms)
uniform vec2 hide = vec2(0.96, 0.1);                            // how much it hides what is behind it: in its middle, at its edges
uniform vec2 thin = vec2(0.35, 1.0);                            // where between facing you (0) and turned away (1) that change lies
uniform float veins = 0.1;                                      // how much of that light drifts inside it
uniform float stir = 0.02;                                      // how far its outline stirs, in metres
uniform float wide = 0.0;                                       // how much wider than the body it is, in metres
uniform float lit = 1.0;                                        // how much lighter it is than that just now (by day it must hold against the sun)
uniform float feet = 0.0;                                       // it fades into nothing toward the ground: from how high up, in metres
uniform float day = 0.0;                                        // how much its upper sides are lighter than its lower
uniform sampler2D coat : source_color, repeat_enable, filter_linear_mipmap;   // an animal's own coat
uniform sampler2D hairs : repeat_enable, filter_linear_mipmap;                // ... and the lie of its hair (a normal map)
uniform float fur = 0.0;                                        // how much of them shows in it
instance uniform float there = 1.0;                             // 0 gone .. 1 here: it comes and goes like smoke
varying vec3 at;
varying float high;

void vertex() {
	float n = textureLod(flow, vec2(VERTEX.x + VERTEX.z, VERTEX.y * 0.7 - TIME * 0.24), 2.0).r - 0.45;
	VERTEX += NORMAL * (wide + n * stir * (1.0 + 4.0 * (1.0 - there)));
	VERTEX.y += wide * (1.0 + 4.0 * n);   // (the haze climbs)
	at = VERTEX; high = VERTEX.y - MODEL_MATRIX[3].y;
}

float clouds() {
	vec2 q = vec2(at.x + at.z * 0.83, at.y);
	return texture(flow, q * 0.6 - vec2(TIME * 0.02, TIME * 0.12)).r * 0.6 + texture(flow, q * 1.9 + vec2(TIME * 0.03, -TIME * 0.23)).r * 0.4;
}

// how much of it is there; off: how far from your eye (it is never a wall of smoke on it)
float here(float n, float off) { return smoothstep(0.0, 0.3, there * 1.3 - (1.0 - n)) * smoothstep(0.25, 0.7, off); }
float legs(float n) { return feet > 0.0 ? smoothstep(-0.1, 1.0, high / feet + n - 0.5) : 1.0; }
