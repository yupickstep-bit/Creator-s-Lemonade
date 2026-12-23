// Falling snow (scripts/sky.gd): each flake keeps its place in a box of air that goes with your eye, and one that leaves it
// comes in again on the far side. Let go over your head as the rain is, slow flakes came down where you had been.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 col : source_color = vec4(1.0);
uniform vec3 box = vec3(22.0, 11.0, 22.0);
uniform vec3 fall = vec3(0.35, -1.5, 0.2);   // metres a second
varying float a;

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	vec3 mid = CAMERA_POSITION_WORLD + vec3(0.0, box.y * 0.3, 0.0);
	vec3 p = home + fall * TIME * (0.8 + 0.4 * fract(home.x * 7.0)) + 0.25 * vec3(sin(TIME * 0.9 + home.z * 5.0), 0.0, cos(TIME * 0.7 + home.x * 5.0));
	p = mod(p - mid + box * 0.5, box) - box * 0.5;
	vec4 v = VIEW_MATRIX * vec4(p + mid, 1.0);
	a = smoothstep(0.3, 1.2, -v.z) * (1.0 - smoothstep(box.x * 0.36, box.x * 0.5, length(p.xz)));   // none in your eye, none popping up at the edge
	v.xy += VERTEX.xy * (0.7 + 0.6 * fract(home.y * 3.0));
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec4 t = texture(tex, UV) * col;
	ALBEDO = t.rgb; ALPHA = t.a * a;
}
