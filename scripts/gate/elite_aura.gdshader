// Rim aura drawn over an elite monster (set as material_overlay by EliteMarks) and, stronger, over an enraged boss (BossEnrage).
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never;
uniform vec3 aura_colour : source_color = vec3(1.0, 0.5, 0.1);
uniform float strength = 1.0;
uniform float rim_power = 2.6;
uniform float pulse_speed = 2.2;
uniform float pulse_amount = 0.25;
uniform float grow = 0.0;          // metres the aura shell is pushed out along the normal (0 = sits on the surface)
void vertex() {
	VERTEX += NORMAL * grow;
}
void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	float pulse = 1.0 - pulse_amount + pulse_amount * sin(TIME * pulse_speed);
	ALBEDO = aura_colour * rim * strength * pulse;
}
