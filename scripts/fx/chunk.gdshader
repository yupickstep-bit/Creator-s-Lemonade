shader_type spatial;
// broken stone, ice or bone flung up by a blow: each piece tumbles on its own axis, lies still once it is down, and shrinks away
render_mode cull_back, diffuse_burley, specular_disabled;
uniform vec3 body : source_color = vec3(0.32, 0.3, 0.27);
uniform vec3 burn = vec3(0.0);     // an element's light in its cracks
uniform sampler2D flow : repeat_enable, filter_linear_mipmap;
uniform float spin = 9.0;
varying vec3 v_o;

mat3 turn(vec3 k, float a) {
	float c = cos(a); float s = sin(a); float o = 1.0 - c;
	return mat3(vec3(c + k.x * k.x * o, k.y * k.x * o + k.z * s, k.z * k.x * o - k.y * s),
		vec3(k.x * k.y * o - k.z * s, c + k.y * k.y * o, k.z * k.y * o + k.x * s),
		vec3(k.x * k.z * o + k.y * s, k.y * k.z * o - k.x * s, c + k.z * k.z * o));
}

void vertex() {
	float id = float(INSTANCE_ID) + INSTANCE_CUSTOM.x * 3.1;
	vec3 k = normalize(vec3(fract(id * 0.754) - 0.5, fract(id * 0.569) - 0.45, fract(id * 0.329) - 0.5) + 0.001);
	float down = MODEL_MATRIX[3].y - NODE_POSITION_WORLD.y;
	float s = length(MODEL_MATRIX[0].xyz);
	float a = id + INSTANCE_CUSTOM.y * spin * (down > 0.0 ? 1.0 : 0.0);
	mat3 M = turn(k, a);
	v_o = VERTEX + id;
	vec3 v = M * VERTEX * s; NORMAL = normalize(M * NORMAL);
	vec3 c = MODEL_MATRIX[3].xyz; c.y = max(c.y, NODE_POSITION_WORLD.y + s * 0.05);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(c, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX);
	VERTEX = v;
}

void fragment() {
	float n = texture(flow, v_o.xy * 1.7 + v_o.z).r * 0.6 + texture(flow, v_o.zy * 3.1).b * 0.4;
	ALBEDO = body * COLOR.rgb * (0.55 + 0.9 * n);
	EMISSION = burn * smoothstep(0.62, 0.9, texture(flow, v_o.xz * 1.3).g);
	ROUGHNESS = 0.95;
}
