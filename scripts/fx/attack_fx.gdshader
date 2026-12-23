shader_type spatial;
// an attack effect's puff on Medium and up: its smoke is lit by the torches round it and fades out where it meets the floor
render_mode blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, specular_disabled;
#define FX_SOFT
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
#include "attack_fx.gdshaderinc"

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 0.2;   // smoke has no front or back
}
