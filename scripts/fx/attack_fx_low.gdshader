shader_type spatial;
// an attack effect's puff on Low: lit at its corners only, and it doesn't look at what is behind it
render_mode blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, specular_disabled, diffuse_lambert_wrap, vertex_lighting;
#include "attack_fx.gdshaderinc"
