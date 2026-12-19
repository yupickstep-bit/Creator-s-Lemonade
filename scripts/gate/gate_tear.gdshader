// Gate break tear: a jagged rip in the air leaking the rank's colour. Drawn on an upright quad that turns to face the camera.
// seal 0 = open, 1 = sealed shut (tween it when the break is quelled).
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 rank_colour : source_color = vec3(1.0, 0.19, 0.19);
uniform float seal : hint_range(0.0, 1.0) = 0.0;
uniform float intensity = 3.0;
uniform float width = 0.16;
void vertex() {
	// Y-billboard: stays upright, turns toward the camera
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], MODEL_MATRIX[1], vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, MODEL_MATRIX[1].xyz)), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;                       // -1..1, y down
	float t = TIME;
	// the rip's centre line wanders, and its edges are jagged (stepped noise gives hard zig-zags)
	float yj = floor(UV.y * 14.0) / 14.0;
	float zig = (texture(noise_tex, vec2(0.13, yj * 0.9 + 0.31)).r - 0.5) * 0.34;
	float zig2 = (texture(noise_tex, vec2(0.57, UV.y * 2.3 + t * 0.03)).r - 0.5) * 0.10;
	float cx = zig + zig2;
	float open = 1.0 - seal;
	float taper = pow(max(0.0, 1.0 - p.y * p.y), 0.75);
	float jag = 0.6 + 0.8 * texture(noise_tex, vec2(0.71, yj * 1.7 + 0.11)).r;
	float flick = 1.0 + 0.08 * sin(t * 9.0 + UV.y * 20.0);
	float w = width * taper * jag * open * flick;
	float d = abs(p.x - cx) - w;                   // < 0 inside the rip
	// void inside: near-black with slow drifting colour
	vec2 nuv = vec2(p.x * 0.6 + t * 0.02, UV.y * 0.8 - t * 0.05);
	float swirl = texture(noise_tex, nuv).r * texture(noise_tex, nuv * 1.9 + 0.4).r;
	vec3 inside = mix(vec3(0.01, 0.0, 0.02), rank_colour * 0.5, swirl * 1.4);
	// bright torn edge and the glow leaking outward in streaks
	float edge = smoothstep(0.035, 0.0, abs(d));
	float leak_n = texture(noise_tex, vec2(abs(p.x - cx) * 0.9 - t * 0.12, UV.y * 3.0)).r;
	float leak = exp(-max(d, 0.0) * 7.0) * (0.35 + 0.9 * leak_n) * taper * open;
	float in_mask = smoothstep(0.01, -0.01, d);
	// stitches of light while sealing
	float stitch = seal * (1.0 - seal) * 4.0 * step(0.75, fract(UV.y * 9.0 + t * 0.5)) * smoothstep(0.12, 0.0, abs(p.x - cx)) * taper;
	vec3 col = inside * in_mask + (rank_colour * intensity + vec3(0.6)) * edge * open + rank_colour * intensity * 0.6 * leak * (1.0 - in_mask) + (rank_colour + vec3(0.5)) * stitch * intensity;
	float a = clamp(in_mask + edge * open + leak * (1.0 - in_mask) * 0.9 + stitch, 0.0, 1.0);
	ALBEDO = col;
	ALPHA = a * smoothstep(1.0, 0.85, abs(p.y));
}
