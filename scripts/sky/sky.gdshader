// The sky: day/night gradient, sun with glow, moon, twinkling stars and the Milky Way, two cloud layers.
// Use: WorldEnvironment > Environment > Background: Sky > Sky Material: ShaderMaterial with this shader.
// The sun is the first DirectionalLight3D (LIGHT0); the moon is the second (LIGHT1), see day_night.gd.
shader_type sky;
render_mode use_quarter_res_pass;

uniform sampler2D stars_tex : source_color, filter_linear;       // assets/textures/sky/stars.png (equirect)
uniform sampler2D moon_tex : source_color, filter_linear;        // assets/textures/sky/moon.png
uniform sampler2D clouds_tex : repeat_enable, filter_linear_mipmap; // assets/textures/sky/clouds.png
uniform vec3 day_top : source_color = vec3(0.26, 0.42, 0.68);
uniform vec3 day_horizon : source_color = vec3(0.68, 0.74, 0.8);
uniform vec3 dusk_horizon : source_color = vec3(0.95, 0.48, 0.22);
uniform vec3 night_top : source_color = vec3(0.008, 0.012, 0.03);
uniform vec3 night_horizon : source_color = vec3(0.03, 0.04, 0.07);
uniform float sun_size = 0.02;
uniform float moon_size = 0.035;
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.45;
uniform float cloud_speed = 0.004;
uniform vec3 cloud_day : source_color = vec3(0.92, 0.9, 0.88);
uniform vec3 cloud_night : source_color = vec3(0.05, 0.06, 0.09);
uniform float star_brightness = 1.4;
uniform bool high_quality = true;                                 // Low/Medium: one cloud layer, no twinkle

void sky() {
	vec3 d = EYEDIR;
	vec3 sun = LIGHT0_DIRECTION;
	float day = smoothstep(-0.12, 0.25, sun.y);                  // 0 night .. 1 day
	float dusk = (1.0 - abs(sun.y * 3.0)) * step(-0.3, sun.y);
	dusk = clamp(dusk, 0.0, 1.0);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 top = mix(night_top, day_top, day);
	vec3 hor = mix(night_horizon, day_horizon, day);
	float toward_sun = pow(max(dot(normalize(vec3(d.x, 0.0, d.z)), normalize(vec3(sun.x, 0.0, sun.z))), 0.0), 3.0);
	hor = mix(hor, dusk_horizon, dusk * (0.35 + 0.65 * toward_sun));
	vec3 col = mix(hor, top, pow(h, 0.45));
	if (d.y < 0.0) { col = mix(hor, hor * 0.35, clamp(-d.y * 4.0, 0.0, 1.0)); }

	// stars and the Milky Way (only at night, fading in at dusk)
	if (AT_CUBEMAP_PASS == false && d.y > -0.05) {
		vec2 uv = vec2(atan(d.z, d.x) / 6.2831 + 0.5, acos(clamp(d.y, -1.0, 1.0)) / 3.1416);
		vec3 st = texture(stars_tex, uv).rgb;
		float tw = high_quality ? 0.75 + 0.25 * sin(TIME * 3.0 + uv.x * 900.0 + uv.y * 700.0) : 1.0;
		col += st * star_brightness * tw * (1.0 - day) * smoothstep(-0.05, 0.15, d.y);
	}
	// sun disc and glow
	float sd = dot(d, sun);
	col += LIGHT0_COLOR * LIGHT0_ENERGY * (smoothstep(1.0 - sun_size * 0.02, 1.0 - sun_size * 0.015, sd) * 6.0
		+ pow(max(sd, 0.0), 220.0) * 1.2 + pow(max(sd, 0.0), 12.0) * 0.25 * (0.5 + dusk));
	// moon (second directional light)
	if (LIGHT1_ENABLED) {
		vec3 md = LIGHT1_DIRECTION;
		vec3 right = normalize(cross(md, vec3(0.0, 1.0, 0.0)));
		vec3 up = cross(right, md);
		vec3 p = d - md * dot(d, md);
		vec2 muv = vec2(dot(p, right), dot(p, up)) / moon_size * 0.5 + 0.5;
		if (dot(d, md) > 0.0 && muv.x > 0.0 && muv.x < 1.0 && muv.y > 0.0 && muv.y < 1.0) {
			vec4 m = texture(moon_tex, muv);
			col = mix(col, m.rgb * 1.6, m.a * (1.0 - day * 0.7));
		}
		col += vec3(0.6, 0.7, 0.9) * pow(max(dot(d, md), 0.0), 400.0) * 0.3 * (1.0 - day);
	}
	// clouds: projected onto a high flat layer, moving with time
	if (d.y > 0.01) {
		vec2 cp = d.xz / (d.y + 0.08) * 0.35 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4);
		float c = texture(clouds_tex, cp).r;
		if (high_quality) { c = c * 0.7 + texture(clouds_tex, cp * 3.1 + vec2(TIME * cloud_speed * 2.0)).g * 0.3; }
		float cov = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.25, c) * smoothstep(0.01, 0.2, d.y);
		vec3 cc = mix(cloud_night, cloud_day, day);
		cc = mix(cc, dusk_horizon * 1.1, dusk * 0.5);
		cc += LIGHT0_COLOR * pow(max(sd, 0.0), 8.0) * 0.4 * day;    // silver lining toward the sun
		col = mix(col, cc, cov * 0.92);
	}
	COLOR = col;
}
