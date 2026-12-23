class_name SkyDay
extends Node3D
## The sky over Aldmoor and the wild lands (port of dayTick, sky.js and the weather):
## a sky shader with a gradient, sun and moon with glow, twinkling stars and drifting clouds; a day-night
## clock (one day = 8 minutes, like the JS DAYLEN) that tints the fog, the ambient light and the sun; and
## weather by land: rain on the plains and in the forest, snow in Frostreach, ash in the Burning Wastes,
## dust in the desert. Under ground (the Depths) all of this is switched off.

const DAYLEN := 480.0

var g
var tod := 0.12            # time of day, 0..1 (0.25 noon, 0.75 midnight)
var on := false
var sky_mat: ShaderMaterial
var sky: Sky
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var weather := "clear"     # clear | rain | snow | ash | dust
var force_wx := ""         # the admin menu holds the weather here ("" = it changes on its own)
var wx_k := 0.0            # how strong the weather is right now (eases in and out)
var wx_t := 60.0           # time until the weather may change
var rain: CPUParticles3D
var snow: MultiMeshInstance3D
var ash: CPUParticles3D
var dust: CPUParticles3D
var embers: CPUParticles3D   # glowing embers with the ash (the pack's ember sprite)
var leaves: GPUParticles3D   # falling leaves in the leafy lands
var wind_k := -1.0           # the trees' wind strength last sent (Nature.set_wind)
var flash := 0.0           # lightning
var day := 1.0             # how light it is (0 night .. 1 day)
var dayn := 0              # the calendar: days since the world began (Part 49: day was used for both)
var tw := 0.0
var storm_k := 0.0         # a highstorm (scripts/roads.gd): 0 none, up to 1 in the thick of it
var indoor := false        # inside a kingdom's dungeon: dark, close fog, no weather
const SUN_FAR := 60.0      # how far off the sun's shadows are drawn (indoors, facing a wall, only as far as the room: Interiors.frame)
var under_roof := false    # under a walk-in house's roof (Interiors.frame): no rain, snow or ash falls on you, the light stays


func _ready() -> void:
	var sh := Shader.new()
	sh.code = """shader_type sky;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float day = 1.0;
uniform float tw = 0.0;
uniform float tod = 0.25;
uniform float cloud = 0.35;
uniform float dark = 0.0;
uniform vec3 fogc = vec3(0.84, 0.9, 0.96);
uniform sampler2D moon_tex : source_color, filter_linear_mipmap;
uniform bool has_moon = false;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 5; i++) { s += a * vn(p); p *= 2.03; a *= 0.5; } return s; }

void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, -1.0, 1.0);
	// the gradient: deep blue at the top, pale near the horizon; navy at night; orange at dawn and dusk
	vec3 top = mix(vec3(0.02, 0.03, 0.09), vec3(0.22, 0.45, 0.85), day);
	vec3 hor = mix(vec3(0.05, 0.08, 0.16), vec3(0.72, 0.84, 0.95), day);
	float sunside = max(0.0, dot(normalize(d.xz + vec2(0.0001)), normalize(sun_dir.xz + vec2(0.0001))));
	hor = mix(hor, vec3(1.0, 0.55, 0.32), tw * (0.35 + 0.65 * sunside));
	vec3 col = mix(hor, top, pow(max(up, 0.0), 0.55));
	col = mix(col, fogc, smoothstep(0.25, -0.05, up));
	// stars, only at night, slowly turning
	if (day < 0.9 && up > 0.0) {
		float a = tod * 6.2831 * 0.25;
		vec3 r = vec3(d.x * cos(a) - d.z * sin(a), d.y, d.x * sin(a) + d.z * cos(a));
		vec2 sp = r.xz / (r.y + 1.0) * 180.0;
		float s = h21(floor(sp));
		float tw2 = 0.6 + 0.4 * sin(TIME * 3.0 + s * 50.0);
		float star = step(0.993, s) * smoothstep(0.5, 0.0, length(fract(sp) - 0.5)) * tw2;
		col += vec3(star) * (1.0 - day) * (1.0 - cloud * 0.8);
	}
	// sun disc and glow; the moon on the other side
	float sd = dot(d, sun_dir);
	col += vec3(1.0, 0.85, 0.6) * pow(max(sd, 0.0), 300.0) * 3.0 * step(-0.1, sun_dir.y);
	col += vec3(1.0, 0.7, 0.4) * pow(max(sd, 0.0), 12.0) * 0.35 * (day + tw);
	float md = dot(d, -sun_dir);
	if (has_moon) {
		// the original's painted moon, facing you
		vec3 mdir = -sun_dir;
		vec3 mu = normalize(cross(mdir, abs(mdir.y) > 0.99 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
		vec3 mv = cross(mu, mdir);
		vec2 muv = vec2(dot(d, mu), dot(d, mv)) / 0.05 * 0.5 + 0.5;
		if (md > 0.0 && muv.x > 0.0 && muv.x < 1.0 && muv.y > 0.0 && muv.y < 1.0) {
			vec4 m = texture(moon_tex, muv);
			col = mix(col, m.rgb * 1.15, m.a * (1.0 - day * 0.85));
		}
	} else {
		col += vec3(0.85, 0.9, 1.0) * smoothstep(0.9993, 0.9996, md) * (1.0 - day);
	}
	col += vec3(0.4, 0.5, 0.8) * pow(max(md, 0.0), 40.0) * 0.25 * (1.0 - day);
	// clouds drifting over the top half
	if (up > 0.0) {
		vec2 cp = d.xz / (d.y + 0.15) * 1.6 + vec2(TIME * 0.008, TIME * 0.003);
		float c = smoothstep(1.0 - cloud * 1.2, 1.15 - cloud * 0.6, fbm(cp));
		vec3 cc = mix(vec3(0.12, 0.14, 0.2), vec3(1.0), day);
		cc = mix(cc, vec3(1.0, 0.7, 0.5), tw * 0.5);
		cc *= 1.0 - dark * 0.55;
		col = mix(col, cc, c * smoothstep(0.0, 0.15, up) * 0.9);
	}
	col *= 1.0 - dark * 0.45;
	COLOR = col;
}"""
	sky_mat = ShaderMaterial.new(); sky_mat.shader = sh
	# the art pack's sky (scripts/sky/sky_lemonade.gdshader): its palette, sun, Milky Way and clouds; the old one if they don't load
	var stars := WorldArt.tex("res://assets/textures/sky/stars.png"); var clouds := WorldArt.tex("res://assets/textures/sky/clouds.png")
	if stars != null and clouds != null and ResourceLoader.exists("res://scripts/sky/sky_lemonade.gdshader"):
		sky_mat.shader = load("res://scripts/sky/sky_lemonade.gdshader")
		sky_mat.set_shader_parameter("stars_tex", stars); sky_mat.set_shader_parameter("clouds_tex", clouds)
	var mt: Texture2D = load("res://assets/textures/sky/moon.png") if ResourceLoader.exists("res://assets/textures/sky/moon.png") else Art.tex("sky/moon")   # the texture pack's moon, else the original's
	if mt != null: sky_mat.set_shader_parameter("moon_tex", mt); sky_mat.set_shader_parameter("has_moon", true)
	sky = Sky.new(); sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sun = DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_max_distance = SUN_FAR; add_child(sun)
	moon = DirectionalLight3D.new(); moon.light_color = Color("#9ab0ff"); moon.light_energy = 0.18; add_child(moon)
	rain = _particles(Color(0.7, 0.8, 1.0, 0.55), Vector3(0.02, 0.5, 0.02), Vector3(0, -22, 0), 900, 1.1, "rain")
	snow = _snow(2400)
	ash = _particles(Color(0.42, 0.4, 0.38, 0.85), Vector3(0.06, 0.06, 0.06), Vector3(0.3, -0.6, 0.1), 300, 6.0, "ash")
	embers = _particles(Color(1.0, 0.5, 0.15, 1.0), Vector3(0.05, 0.05, 0.05), Vector3(0.3, 0.8, 0.1), 60, 6.0, "ember")
	dust = _particles(Color(0.85, 0.7, 0.5, 0.3), Vector3(0.6, 0.6, 0.6), Vector3(4.0, 0.2, 1.0), 120, 4.0, "dust")
	# falling leaves in the leafy lands (the pack's scripts/nature/falling_leaves.gd), not on the lowest quality
	if ResourceLoader.exists("res://scripts/nature/falling_leaves.gd"):
		leaves = load("res://scripts/nature/falling_leaves.gd").new(); add_child(leaves); leaves.emitting = false
	visible = false


## one kind of weather: the pack's sprite (assets/textures/weather) on a camera-facing quad, or the old tiny box
## if it doesn't load. How many follows the quality setting (Quality particle_amount).
func _particles(c: Color, sz: Vector3, grav: Vector3, n: int, life: float, sprite := "") -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var pm: StandardMaterial3D = WorldArt.weather_mat(sprite, c, sz.y > sz.x * 2.0, sprite == "ember") if sprite != "" else null
	var m: PrimitiveMesh
	if pm != null:
		var q := QuadMesh.new(); q.size = Vector2(maxf(sz.x * 2.5, 0.05), sz.y * 1.4) if sz.y > sz.x * 2.0 else Vector2(sz.x, sz.y) * 1.3; q.material = pm; m = q
		n = maxi(8, int(n * float(Quality.p("particle_amount"))))
	else:
		var bm := BoxMesh.new(); bm.size = sz
		var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = c; mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.material = mat; m = bm
	p.mesh = m; p.amount = n; p.lifetime = life; p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(18, 1, 18)
	p.gravity = grav; p.direction = Vector3(0, -1, 0); p.spread = 5.0
	p.initial_velocity_min = 0.0; p.initial_velocity_max = 0.5
	p.emitting = false; p.preprocess = 0.0
	add_child(p)
	return p


## falling snow: flakes in a box of air that goes with you (scripts/sky/snow.gdshader)
func _snow(n: int) -> MultiMeshInstance3D:
	var q := QuadMesh.new(); q.size = Vector2(0.1, 0.1)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = q
	mm.instance_count = maxi(60, int(n * float(Quality.p("particle_amount"))))
	var rng := RandomNumberGenerator.new(); rng.seed = 7   # its own dice: the shared ones build the dungeons
	for i in mm.instance_count: mm.set_instance_transform(i, Transform3D(Basis(), Vector3(rng.randf(), rng.randf(), rng.randf()) * 22.0))
	var m := ShaderMaterial.new(); m.shader = load("res://scripts/sky/snow.gdshader"); m.set_shader_parameter("tex", WorldArt.tex("res://assets/textures/weather/snow.png"))
	var s := MultiMeshInstance3D.new(); s.multimesh = mm; s.material_override = m; s.extra_cull_margin = 16384.0; s.visible = false
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(s)
	return s


## turn the open sky on (town or wild) or off (the Depths)
func enable(v: bool) -> void:
	on = v
	visible = v
	sun.visible = v; moon.visible = v
	var env: Environment = g.env
	if v:
		sky_mat.set_shader_parameter("high_quality", g.quality in ["full", "high"])   # second cloud layer, star twinkle
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.fog_sky_affect = 0.15
		env.fog_aerial_perspective = 1.0   # far things fade into the sky that is behind them: in one flat fog colour, tall ones stood as white cut-outs
	else:
		env.background_mode = Environment.BG_COLOR
		env.fog_sky_affect = 1.0
		env.fog_aerial_perspective = 0.0
		for p in [rain, ash, dust, embers]: p.emitting = false
		snow.visible = false
		if leaves: leaves.emitting = false
		weather = "clear"; wx_k = 0.0


## into a gate's halls or caves: no sky or sun in there (they shone in, and glossy walls mirrored the day as white lines
## along every edge); the weather outside goes on when you come out
func roofed() -> void:
	var w := [weather, wx_k]; enable(false); weather = w[0]; wx_k = w[1]


## what the weather can be in a land
func _choices(bk: String) -> Array:
	match bk:
		"frost": return ["clear", "snow", "snow"]
		"hell": return ["ash", "ash", "clear"]
		"desert": return ["clear", "clear", "dust"]
		"divine", "shattered", "hour", "unwritten": return ["clear", "clear", "clear"]
		"thunder": return ["rain", "rain", "clear"]
		"ashen": return ["ash", "ash", "ash", "clear"]
		"battle": return ["clear", "dust", "clear"]
		"drowned": return ["rain", "clear", "rain"]
		_: return ["clear", "clear", "rain"]


func tick(dt: float) -> void:
	if not on: return
	var t0 := tod
	tod = fmod(tod + dt / DAYLEN, 1.0)
	if tod < t0 - 0.5: dayn += 1   # past midnight's wrap (tod 0 is dawn)
	var a := tod * TAU; var sh := sin(a); var sx := cos(a)
	day = smoothstep(-0.18, 0.28, sh)
	tw = max(0.0, 1.0 - abs(sh) / 0.32) * (1.0 if (cos(a) < 0.2 or tod > 0.4) else 0.7)
	var p = g.player
	var bk := Wild.land_at(p.x, p.z) if g.in_wild else "plains"
	# weather comes and goes
	wx_t -= dt
	if wx_t <= 0.0:
		wx_t = 70.0 + randf() * 110.0
		var ch := _choices(bk)
		weather = ch.pick_random()
	if not weather in _choices(bk): weather = "clear" if not "clear" in _choices(bk) or randf() < 0.5 else _choices(bk)[0]
	if g.world2 and not g.world2.no_wx:   # seeded rain that comes and goes, the same for everyone (Part 49)
		var fw: String = g.world2.weather_for(bk)
		if fw != "": weather = fw
	if force_wx != "": weather = force_wx
	var want := 0.0 if weather == "clear" else 1.0
	wx_k = move_toward(wx_k, want, dt * 0.15)
	var dark := wx_k * (0.6 if weather == "rain" else (0.55 if weather == "snow" else (0.3 if weather == "ash" else 0.15)))
	dark = maxf(dark, storm_k * 0.85)
	var gloom := storm_k * storm_k * day   # under a riftstorm it is as dark as in the bank of cloud that brought it
	if indoor:
		for q2 in [rain, ash, dust, embers]: q2.emitting = false
		snow.visible = false
		if leaves: leaves.emitting = false
		sun.light_energy = 0.05; moon.light_energy = 0.0; sun.shadow_enabled = false
		g.env.fog_light_color = Color("#0c0a0e"); g.env.fog_depth_end = 24.0
		g.env.ambient_light_color = Color("#9a8ab0"); g.env.ambient_light_energy = 0.5
		g._view_fog()
		return
	rain.emitting = (weather == "rain" and wx_k > 0.15) or storm_k > 0.9
	if rain.emitting: ((rain.mesh as PrimitiveMesh).material as StandardMaterial3D).albedo_color = Color(Color(0.7, 0.8, 1.0) * lerpf(0.3, 1.0, day), 0.55)   # they are unlit: bright lines by night
	snow.visible = weather == "snow" and wx_k > 0.15 and not under_roof
	if snow.visible: snow.material_override.set_shader_parameter("col", Color(Color.WHITE * lerpf(0.3, 1.0, day), minf(0.95, wx_k * 1.5)))   # (as bright by night they read as stars)
	ash.emitting = weather == "ash" and wx_k > 0.15
	dust.emitting = weather == "dust" and wx_k > 0.15
	embers.emitting = ash.emitting
	if under_roof:
		for q3 in [rain, ash, dust, embers]: q3.emitting = false
	for q in [rain, ash, dust]: q.position = Vector3(p.x, p.position.y + 9.0, p.z)
	ash.position.y = p.position.y + 6.0
	embers.position = Vector3(p.x, p.position.y - 2.0, p.z)
	if leaves:
		leaves.emitting = g.in_wild and g.quality != "potato" and bk in ["plains", "forest", "verdant", "worldroot"] and day > 0.2
		leaves.global_position = Vector3(p.x, p.position.y + 8.0, p.z)
	# the trees sway harder in rain and storms (the pack's foliage wind: 0 calm, 1 storm, 2 highstorm)
	var wk := snappedf(maxf(lerpf(0.35, 0.8 if weather in ["rain", "dust"] else 0.5, wx_k), storm_k * 2.0), 0.05)
	if wk != wind_k:
		wind_k = wk
		RenderingServer.global_shader_parameter_set("wind_strength", wk)
	dust.position = Vector3(p.x - 10.0, p.position.y - 0.5, p.z)
	# lightning in heavy rain
	flash = max(0.0, flash - dt * 3.0)
	if weather == "rain" and wx_k > 0.8 and randf() < dt * 0.04:
		flash = 1.0; g.later(0.4 + randf() * 1.2, func(): Sfx.play("hit", 0.0, 0.25))
	# light: the sun by day, a pale moon at night (port of dayTick's colours)
	var sun_dir := Vector3(sx, sh, 0.3).normalized()
	sun.look_at_from_position(Vector3.ZERO, -sun_dir if sh > -0.05 else sun_dir * Vector3(-1, -1, 1), Vector3.UP if abs(sun_dir.y) < 0.99 else Vector3.RIGHT)
	sun.light_color = Color("#ffa060") if tw > 0.3 else Color("#fff0d0")
	sun.light_energy = (0.8 * day + 0.15 * tw) * (1.0 - dark * 0.6) * (1.0 - gloom * 0.55) + flash * 1.5
	sun.shadow_opacity = 1.0 - dark * 0.8   # soft shadows under a covered sky
	sun.shadow_enabled = day > 0.2 and g.quality != "potato"
	moon.look_at_from_position(Vector3.ZERO, sun_dir, Vector3.UP if abs(sun_dir.y) < 0.99 else Vector3.RIGHT)
	moon.light_energy = 0.2 * (1.0 - day)
	var env: Environment = g.env
	var fog := Color("#0b1226").lerp(Color("#d6e6f4"), day).lerp(Color("#e89a70"), tw * 0.55)
	if g.in_wild:
		var B: Dictionary = Wild.WBIO[bk if bk != "sea" else "plains"]
		fog = fog.lerp(Color(B.fog) * (0.25 + 0.75 * day), 0.45)
	fog = fog.lerp(Color("#6a7480") * (0.3 + 0.7 * day), dark) * (1.0 - gloom * 0.5)
	env.fog_light_color = fog
	env.ambient_light_color = Color("#4a5a98").lerp(Color("#dfeaff"), day).lerp(Color("#ffb890"), tw * 0.4)
	env.ambient_light_energy = (0.25 + 0.3 * day) * (1.0 - dark * 0.3) * (1.0 - gloom * 0.35)
	if g.in_wild:
		env.fog_depth_begin = 30.0; env.fog_depth_end = lerp(95.0, 40.0 if weather in ["rain", "snow", "dust"] else 70.0, wx_k)   # the begin too: the engine pulls it down to the end
		if storm_k > 0.0: env.fog_depth_end = minf(env.fog_depth_end, lerp(95.0, 34.0, storm_k))
		g._view_fog()   # after the lines above, every frame: they are only where it starts from. Before them, the far view stood behind a wall of haze at 95 m
	sky_mat.set_shader_parameter("sun_dir", sun_dir)
	sky_mat.set_shader_parameter("day", day)
	sky_mat.set_shader_parameter("tw", tw)
	sky_mat.set_shader_parameter("tod", tod)
	sky_mat.set_shader_parameter("cloud", 0.35 + maxf(wx_k * (0.9 if weather in ["rain", "snow"] else 0.45), storm_k * 0.9))   # no holes of bright blue while it rains, snows or storms
	sky_mat.set_shader_parameter("dark", dark + gloom * 0.5 - flash * 0.5)
	var fl := fog.srgb_to_linear()   # as the engine does with the fog itself: raw, the sky's edge was far brighter than the haze before it, a white band by day and by night
	sky_mat.set_shader_parameter("fogc", Vector3(fl.r, fl.g, fl.b))


## "Morning", "Noon"... for the HUD
func clock_name() -> String:
	var h := int(fmod(tod * 24.0 + 6.0, 24.0))
	var mm := int(fmod(tod * 24.0 * 60.0, 60.0))
	return "%02d:%02d" % [h, mm]
