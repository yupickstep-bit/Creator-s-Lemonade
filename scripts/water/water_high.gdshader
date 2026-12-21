// High: three ripple maps, four swell terms, foam round things in the water, rings round you (water_common.gdshaderinc)
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
#define TIER 2
#include "res://scripts/water/water_common.gdshaderinc"
