// One puff of an attack effect: a sheet of frames that always faces you, each frame melting into the next. The sheet holds
// no colour: R how much it covers, G the light on it, B its heat (both already times R), so one blast serves every element.
#include "fx_common.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;
uniform vec2 grid = vec2(4.0, 4.0);
uniform vec3 body : source_color = vec3(0.35, 0.33, 0.31);   // its smoke, dust or liquid
uniform float cover = 1.0;                                    // how much it hides what is behind it
uniform float upright = 0.0;                                  // 1: turns round its own upright only (flames that stand on the ground)
varying flat vec4 v_f;
varying flat float v_k;

void vertex() {
	float a = INSTANCE_CUSTOM.x;
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 r = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 u = mix(normalize(INV_VIEW_MATRIX[1].xyz), vec3(0.0, 1.0, 0.0), upright);
	vec3 x = r * cos(a) + u * sin(a);
	vec3 y = u * cos(a) - r * sin(a);
	vec2 s = VERTEX.xy * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(c, 1.0));
	VERTEX = x * s.x + y * s.y;
	NORMAL = normalize(INV_VIEW_MATRIX[2].xyz);
	float n = grid.x * grid.y;
	float f = clamp(INSTANCE_CUSTOM.z, 0.0, 1.0) * (n - 1.0);
	float f0 = floor(f); float f1 = min(f0 + 1.0, n - 1.0);
	v_f = vec4(mod(f0, grid.x), floor(f0 / grid.x), mod(f1, grid.x), floor(f1 / grid.x));
	v_k = f - f0;
}

void fragment() {
	vec2 uv = clamp(UV, 0.004, 0.996);
	vec3 t = mix(texture(sheet, (uv + v_f.xy) / grid).rgb, texture(sheet, (uv + v_f.zw) / grid).rgb, v_k);
	float a = COLOR.a * smoothstep(0.12, 0.7, -VERTEX.z);   // never a wall of smoke on your eye
#ifdef FX_SOFT
	float dz = texture(depth_tex, SCREEN_UV).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 p = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, dz) * 2.0 - 1.0, 1.0);
	#else
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
	#endif
	a *= clamp((VERTEX.z - p.z / p.w) / 0.22, 0.0, 1.0);    // no hard line where it meets the floor
#endif
	ALBEDO = body * COLOR.rgb * t.g * a * cover;
	EMISSION = ramp(t.b) * a;
	ALPHA = t.r * a * cover;
	ROUGHNESS = 1.0; SPECULAR = 0.0;   // (by day the sky shone on the whole square of it)
}
