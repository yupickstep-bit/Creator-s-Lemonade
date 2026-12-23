// Creator's Lemonade's sky with the art pack's look (scripts/sky/sky.gdshader): the pack's day/night palette,
// sun disc and halo, painted moon, the Milky Way star map and its cloud texture, driven by the game's own clock
// in scripts/sky.gd (uniforms, not LIGHT0/LIGHT1, because the game turns its lights at night).
shader_type sky;

uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float day = 1.0;                 // 0 night .. 1 day (sky.gd)
uniform float tw = 0.0;                  // dawn / dusk glow
uniform float tod = 0.25;
uniform float cloud = 0.35;              // cover, grows with the weather
uniform float dark = 0.0;                // storm darkening
uniform vec3 fogc = vec3(0.67, 0.79, 0.91);   // linear, as sky.gd sends it
uniform sampler2D moon_tex : source_color, filter_linear_mipmap;
uniform bool has_moon = false;
uniform sampler2D stars_tex : source_color, filter_linear;
uniform sampler2D clouds_tex : repeat_enable, filter_linear_mipmap;
uniform bool high_quality = true;        // second cloud layer and star twinkle
uniform vec3 day_top : source_color = vec3(0.26, 0.42, 0.68);
uniform vec3 day_horizon : source_color = vec3(0.68, 0.74, 0.8);
uniform vec3 dusk_horizon : source_color = vec3(0.95, 0.48, 0.22);
uniform vec3 night_top : source_color = vec3(0.008, 0.012, 0.03);
uniform vec3 night_horizon : source_color = vec3(0.03, 0.04, 0.07);
uniform vec3 sun_col : source_color = vec3(1.0, 0.9, 0.72);
uniform float sun_size = 0.02;
uniform float moon_size = 0.05;
uniform float star_brightness = 1.4;
uniform vec3 cloud_day : source_color = vec3(0.92, 0.9, 0.88);
uniform vec3 cloud_night : source_color = vec3(0.05, 0.06, 0.09);
uniform float cloud_speed = 0.004;

void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, -1.0, 1.0);
	float h = max(up, 0.0);
	vec3 top = mix(night_top, day_top, day);
	vec3 hor = mix(night_horizon, day_horizon, day);
	float toward_sun = pow(max(dot(normalize(vec3(d.x, 0.0, d.z) + 0.0001), normalize(vec3(sun_dir.x, 0.0, sun_dir.z) + 0.0001)), 0.0), 3.0);
	hor = mix(hor, dusk_horizon, tw * (0.35 + 0.65 * toward_sun));
	vec3 col = mix(hor, top, pow(h, 0.45));
	col = mix(col, fogc, smoothstep(0.25, -0.05, up));            // the land's fog at the horizon, as before
	// stars and the Milky Way, slowly turning with the night
	if (!AT_CUBEMAP_PASS && up > -0.05 && day < 0.95) {
		float a = tod * 6.2831 * 0.25;
		vec3 r = vec3(d.x * cos(a) - d.z * sin(a), d.y, d.x * sin(a) + d.z * cos(a));
		vec2 uv = vec2(atan(r.z, r.x) / 6.2831 + 0.5, acos(clamp(r.y, -1.0, 1.0)) / 3.1416);
		vec3 st = texture(stars_tex, uv).rgb;
		st = st * st * 1.8;                                       // sharper points, fainter haze
		float twk = high_quality ? 0.75 + 0.25 * sin(TIME * 3.0 + uv.x * 900.0 + uv.y * 700.0) : 1.0;
		twk = mix(1.0, twk, smoothstep(0.2, 0.6, st.r));          // only the stars twinkle: on the haze it drew stripes
		col += st * star_brightness * twk * (1.0 - day) * (1.0 - day) * smoothstep(-0.05, 0.15, up) * (1.0 - cloud * 0.8);
	}
	// sun disc and halo
	float sd = dot(d, sun_dir);
	float sun_up = step(-0.1, sun_dir.y);
	vec3 sc = mix(sun_col, vec3(1.0, 0.6, 0.32), tw);
	col += sc * sun_up * (smoothstep(1.0 - sun_size * 0.02, 1.0 - sun_size * 0.015, sd) * 6.0
		+ pow(max(sd, 0.0), 220.0) * 1.2 + pow(max(sd, 0.0), 12.0) * 0.25 * (0.5 + tw)) * (1.0 - dark * 0.7);
	// the painted moon, opposite the sun
	vec3 md = -sun_dir;
	if (has_moon) {
		vec3 right = normalize(cross(md, abs(md.y) > 0.99 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
		vec3 upv = cross(right, md);
		vec2 muv = vec2(dot(d, right), dot(d, upv)) / moon_size * 0.5 + 0.5;
		if (dot(d, md) > 0.0 && muv.x > 0.0 && muv.x < 1.0 && muv.y > 0.0 && muv.y < 1.0) {
			vec4 m = texture(moon_tex, muv);
			col = mix(col, m.rgb * 1.6, m.a * (1.0 - day * 0.8));
		}
	}
	col += vec3(0.6, 0.7, 0.9) * pow(max(dot(d, md), 0.0), 400.0) * 0.3 * (1.0 - day);
	// clouds on a high flat layer
	if (up > 0.01) {
		vec2 cp = d.xz / (d.y + 0.08) * 0.35 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4);
		float c = texture(clouds_tex, cp).r;
		if (high_quality) { c = c * 0.7 + texture(clouds_tex, cp * 3.1 + vec2(TIME * cloud_speed * 2.0)).g * 0.3; }
		float cov = smoothstep(1.0 - cloud, 1.0 - cloud + 0.25, c) * smoothstep(0.01, 0.2, up);
		vec3 cc = mix(cloud_night, cloud_day, day);
		cc = mix(cc, dusk_horizon * 1.1, tw * 0.5);
		cc += sc * pow(max(sd, 0.0), 8.0) * 0.4 * day;           // silver lining toward the sun
		cc *= 1.0 - dark * (0.7 - 0.3 * c);   // a covered sky keeps its heavier and lighter parts
		col = mix(col, cc, cov * 0.92);
	}
	col *= 1.0 - dark * 0.45;
	COLOR = col;
}
