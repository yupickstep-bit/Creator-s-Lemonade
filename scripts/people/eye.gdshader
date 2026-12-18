// Eyes: the eye meshes paint sclera / iris / pupil into vertex colour red (1 / 0.5 / 0).
shader_type spatial;
uniform vec3 iris_colour : source_color = vec3(0.32, 0.22, 0.12);
uniform vec3 sclera_colour : source_color = vec3(0.86, 0.82, 0.78);
uniform bool glowing = false;        // cultists, liches, possessed people
void fragment() {
	float r = COLOR.r;
	vec3 c = r > 0.75 ? sclera_colour : (r > 0.25 ? iris_colour : vec3(0.02));
	ALBEDO = c;
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
	if (glowing && r < 0.75) { EMISSION = iris_colour * 3.0; }
}
