// The hit flash and status tint drawn over a monster's pack model (scripts/creatures/enemy_look.gd).
// Set as material_overlay only while it shows; per-monster values come in as instance uniforms.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float flash = 0.0;

void fragment() {
	float tk = clamp(length(vec3(1.0) - tint.rgb) * 1.2, 0.0, 0.5);
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.9, 0.76), flash);
	ALPHA = max(flash * 0.26, tk * 0.55);   // a warm blink: at 0.6 the whole monster was a white cut-out
}
