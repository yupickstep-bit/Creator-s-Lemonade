// Low: no screen or depth read, no swells; one ripple map, see-through shallows by alpha (water_common.gdshaderinc)
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
#define TIER 0
#include "res://scripts/water/water_common.gdshaderinc"
