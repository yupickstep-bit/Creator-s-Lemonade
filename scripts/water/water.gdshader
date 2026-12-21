// Medium: two ripple maps, the bed seen through the surface with caustics, two swell terms (water_common.gdshaderinc)
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
#define TIER 1
#include "res://scripts/water/water_common.gdshaderinc"
