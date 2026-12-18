class_name Cine
extends Node3D
## The opening cutscene (port of the JS game's rCine, Part 42): on a new world, a narrated flight over a model of
## the whole world (at 1/20 scale), with captions: the Forge under the world, the seven lands, Aldmoor and its
## dungeon, the giants, the Chained King, the dragons, and you. Esc, Enter or Skip ends it.

const LINES := ["Before the kingdoms, before the roads, there was only the Forge: the fire under the world.",
	"From its sparks came the seven lands. Green plains. Old forests. The frozen north.",
	"The burning south. The bright, holy heights. The endless desert. And the Shattered Plains, broken by storms.",
	"In the middle of it all stands Aldmoor, the last free city, and the dungeon beneath it: one hundred floors deep.",
	"Giants walk the far horizon. Some are bones. Some are stone. Some are still awake.",
	"In the mountains there sits a king in chains, taller than the clouds, who wished to live forever.",
	"And past the edge of every map, the dragons wait. Four of them are older than the world's first word.",
	"You are a knight of Aldmoor. You have a sword, an oath, and nothing else.",
	"Clear the floors beneath the city. When the tenth falls, the gates will open.",
	"Then the world is yours: its houses, its beasts, its giants and its gods.",
	"Go down, Sir Knight. The Forge is waiting."]
const RCS := 1.0 / 20.0
const OFF := Vector3(0, -3000, 0)   # the model is built well away from everything else
const LC := {"sea": "#2a5a9a", "plains": "#4f8f30", "forest": "#25561f", "frost": "#b8c8d4", "hell": "#6a2410", "divine": "#c8bc90", "desert": "#c8a860", "shattered": "#7a705c", "wyrm": "#4e4234"}
const HM := {"sea": 0.0, "plains": 1.0, "forest": 1.6, "frost": 4.5, "hell": 2.2, "divine": 3.0, "desert": 1.4, "shattered": 0.6, "wyrm": 6.0}

var g
var on := false
var shot := 0
var t := 0.0
var dur := 6.0
var cam: Camera3D
var root: Node3D
var cap: Label
var skip_btn: Button
var fade: ColorRect
var layer: CanvasLayer
var shots: Array = []
var forge: Node3D
var flyers: Array = []
var saved := {}
var ending := 0.0


func _ready() -> void:
	layer = CanvasLayer.new(); layer.layer = 20; add_child(layer); layer.visible = false
	fade = ColorRect.new(); fade.color = Color(0, 0, 0, 1); fade.set_anchors_preset(Control.PRESET_FULL_RECT); fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(fade)
	cap = Label.new(); cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.add_theme_font_size_override("font_size", 26); cap.add_theme_color_override("font_color", Color("#f6e8c8"))
	cap.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9)); cap.add_theme_constant_override("outline_size", 8)
	cap.anchor_left = 0.12; cap.anchor_right = 0.88; cap.anchor_top = 0.78; cap.anchor_bottom = 0.95
	layer.add_child(cap)
	skip_btn = Button.new(); skip_btn.text = "Skip ▶"; skip_btn.anchor_left = 1.0; skip_btn.anchor_right = 1.0; skip_btn.anchor_top = 1.0; skip_btn.anchor_bottom = 1.0
	skip_btn.offset_left = -110; skip_btn.offset_top = -52; skip_btn.offset_right = -18; skip_btn.offset_bottom = -18; skip_btn.pressed.connect(stop)
	layer.add_child(skip_btn)


func w(x: float, z: float, y := 0.0) -> Vector3: return OFF + Vector3(x * RCS, y, z * RCS)


## the world at 1/20 scale: a coloured height grid by land, the castle, the Forge far below, giants and dragons
func _build() -> void:
	root = Node3D.new(); add_child(root)
	var N := 160; var L: float = Wild.WSIZE * RCS; var step := L / N
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var H := []; var C := []
	for j in N + 1:
		for i in N + 1:
			var x := i * step / RCS; var z := j * step / RCS
			var k := Wild.land_at(x, z) if x > 0 and z > 0 and x < Wild.WSIZE and z < Wild.WSIZE else "sea"
			var hm: float = HM.get(k, 2.0)
			var h := -0.6 if k == "sea" else (sin(x * 0.004) * cos(z * 0.0035) + sin(x * 0.011 + z * 0.007) * 0.5 + sin(x * 0.023 - z * 0.019) * 0.25 + 0.4) * hm
			var ch := k == "shattered" and sin(x * 0.05) * sin(z * 0.05) > 0.55
			if ch: h = -0.2
			h = maxf(-0.8, h) if k == "sea" else maxf(0.15, h)   # land stays above the model's sea
			var col := Color(LC.get(k, "#3a6a3a"))
			if not LC.has(k) and Wild.WBIO.has(k): col = Color(Wild.WBIO[k].grass[0])
			if k != "sea": col = col * (0.8 + maxf(-0.2, h) * 0.05)
			if ch: col = Color("#2a2622")
			if k in ["frost", "wyrm", "divine"] and h > 3.2: col = col.lerp(Color("#f4f8ff"), 0.55)
			if k == "hell" and sin(x * 0.03 + z * 0.02) > 0.8: col = Color("#ff6a20")
			H.append(h); C.append(Color(col.r, col.g, col.b, 1))
	for j in N:
		for i in N:
			var a := j * (N + 1) + i; var b := a + 1; var c := a + N + 1; var d := c + 1
			for q in [a, b, c, b, d, c]:
				var qi: int = q
				st.set_color(C[qi]); st.add_vertex(OFF + Vector3((qi % (N + 1)) * step, H[qi], (qi / (N + 1)) * step))
	st.generate_normals()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit()
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.95; mi.material_override = m; root.add_child(mi)
	var sea := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(2000, 2000); sea.mesh = pm
	var sm := StandardMaterial3D.new(); sm.albedo_color = Color("#2a5a9a"); sea.material_override = sm; sea.position = OFF + Vector3(L / 2.0, -0.5, L / 2.0); root.add_child(sea)
	# Aldmoor: walls, towers with blue roofs and a gold flag on the keep
	var cx: float = Wild.WC * RCS; var cz: float = Wild.WC * RCS
	var cas := Node3D.new(); cas.position = OFF + Vector3(cx, 0.5, cz); root.add_child(cas)
	var stn := StandardMaterial3D.new(); stn.albedo_color = Color("#b8b0a4"); var rf := StandardMaterial3D.new(); rf.albedo_color = Color("#2a4aa8")
	var bm := BoxMesh.new(); bm.size = Vector3(3.4, 0.9, 3.4); var wl := MeshInstance3D.new(); wl.mesh = bm; wl.material_override = stn; wl.position.y = 0.45; cas.add_child(wl)
	for q in [[-1.7, -1.7], [1.7, -1.7], [-1.7, 1.7], [1.7, 1.7], [0, 0]]:
		var big: bool = q[0] == 0
		var tw := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 0.55 if big else 0.32; cy.bottom_radius = 0.6 if big else 0.36; cy.height = 2.6 if big else 1.5; tw.mesh = cy; tw.material_override = stn
		tw.position = Vector3(q[0], cy.height / 2.0, q[1]); cas.add_child(tw)
		var rr := MeshInstance3D.new(); var cn := CylinderMesh.new(); cn.top_radius = 0.0; cn.bottom_radius = 0.7 if big else 0.42; cn.height = 1.0 if big else 0.6; rr.mesh = cn; rr.material_override = rf
		rr.position = Vector3(q[0], cy.height + cn.height / 2.0, q[1]); cas.add_child(rr)
	var pit := MeshInstance3D.new(); var pc := CylinderMesh.new(); pc.top_radius = 0.6; pc.bottom_radius = 0.6; pc.height = 0.02; pit.mesh = pc
	var pmm := StandardMaterial3D.new(); pmm.albedo_color = Color("#ff5a1a"); pmm.emission_enabled = true; pmm.emission = Color("#ff5a1a"); pit.material_override = pmm; pit.position = Vector3(2.6, 0.05, 1.2); cas.add_child(pit)
	# the Forge: a red glow far below the world
	forge = Node3D.new(); forge.position = OFF + Vector3(cx, -60, cz); root.add_child(forge)
	var core := MeshInstance3D.new(); var cs := SphereMesh.new(); cs.radius = 2.4; cs.height = 4.8; core.mesh = cs
	var cm := StandardMaterial3D.new(); cm.albedo_color = Color("#ffd27a"); cm.emission_enabled = true; cm.emission = Color("#ff8a2a"); cm.emission_energy_multiplier = 4.0; core.material_override = cm; forge.add_child(core)
	var fl := OmniLight3D.new(); fl.light_color = Color("#ff6a1a"); fl.light_energy = 8.0; fl.omni_range = 70.0; forge.add_child(fl)
	for i in 60:
		var e := MeshInstance3D.new(); var es := SphereMesh.new(); es.radius = 0.15; es.height = 0.3; e.mesh = es; e.material_override = cm
		e.position = Vector3(randf_range(-30, 30), randf_range(0, 60), randf_range(-30, 30)); e.set_meta("ember", true); forge.add_child(e)
	# the giants and the king, from the Vast's own models
	var V = g.vast
	for q2 in [["walkers", 7300.0, 3200.0, 0.0, 125.0], ["sword", 3350.0, 1560.0, 0.4, 70.0], ["ribs", 3830.0, 3330.0, 1.35, 70.0]]:
		var md: Node3D = V.model(q2[0], false); md.position = w(q2[1], q2[2]); md.rotation.y = q2[3]; md.scale = Vector3.ONE * q2[4] * RCS; root.add_child(md)
	if not King.K.is_empty():
		var km: Node3D = g.king._king_model(); km.position = w(King.K.x, King.K.z); km.rotation.y = King.K.yaw; km.scale = Vector3.ONE * King.RKSC * RCS; root.add_child(km)
	# dragons circling over the Wyrmreach
	flyers = []
	for i in 4:
		var dm: Node3D = V.model("whale", false)
		var bmat := StandardMaterial3D.new(); bmat.albedo_color = Color(["#c8401a", "#2a3a7a", "#a8d8f0", "#e8b030"][i])
		for ch in dm.get_children(): if ch is MeshInstance3D: ch.material_override = bmat
		dm.scale = Vector3.ONE * 1.2; root.add_child(dm)
		flyers.append({"n": dm, "a": i / 7.0 * TAU, "r": 18.0 + i * 4.0, "y": 9.0 + (i % 3) * 3.0, "cx": 7300.0 * RCS, "cz": 900.0 * RCS, "sp": 0.18 + i * 0.02})
	# a knight at the gate
	var kn := Folk.make("knight", "#3a4a8a", "#c8c8d0", 1.0, 5); kn.position = OFF + Vector3(cx, 0.5, cz + 3.2); kn.rotation.y = PI; root.add_child(kn)
	var sun := DirectionalLight3D.new(); sun.light_color = Color("#fff0d8"); sun.light_energy = 1.1; sun.rotation = Vector3(-0.8, -0.6, 0); root.add_child(sun)
	cam = Camera3D.new(); cam.fov = 50.0; cam.near = 0.05; cam.far = 2000.0; root.add_child(cam)
	var v := func(x: float, y: float, z: float) -> Vector3: return OFF + Vector3(x, y, z)
	var K: Dictionary = King.K if not King.K.is_empty() else {"x": 7050.0, "z": 2750.0}
	var kx: float = K.x * RCS; var kz: float = K.z * RCS
	shots = [[v.call(cx, -10, cz + 60), v.call(cx, -40, cz + 34), v.call(cx, -60, cz), v.call(cx, -60, cz), Color("#000000")],
		[v.call(L * 0.3, 30, L * 0.62), v.call(L * 0.3, 34, L * 0.32), v.call(L * 0.34, 0, L * 0.42), v.call(L * 0.3, 2, L * 0.1), Color("#9ab8d8")],
		[v.call(L * 0.45, 32, L * 0.8), v.call(L * 0.8, 36, L * 0.6), v.call(L * 0.4, 0, L * 0.6), v.call(L * 0.85, 0, L * 0.45), Color("#c8b8a0")],
		[v.call(cx - 14, 9, cz + 18), v.call(cx + 6, 5, cz + 9), v.call(cx, 1, cz), v.call(cx, 1, cz), Color("#d8a878")],
		[v.call(7300 * RCS - 60, 12, 3200 * RCS + 40), v.call(3830 * RCS + 30, 10, 3330 * RCS - 30), v.call(7300 * RCS, 6, 3200 * RCS), v.call(3830 * RCS, 2, 3330 * RCS), Color("#b8c8d8")],
		[v.call(kx + 28, 3, kz + 28), v.call(kx + 16, 4, kz + 16), v.call(kx, 7, kz), v.call(kx, 9, kz), Color("#e8c890")],
		[v.call(6800 * RCS - 20, 22, 1600 * RCS), v.call(7600 * RCS, 30, 700 * RCS), v.call(7300 * RCS, 10, 900 * RCS), v.call(7800 * RCS, 4, 300 * RCS), Color("#8a5a4a")],
		[v.call(cx + 0.5, 1.6, cz + 5.4), v.call(cx + 0.2, 1.4, cz + 4.4), v.call(cx, 1.5, cz + 3.2), v.call(cx, 1.4, cz + 3.2), Color("#e0a070")],
		[v.call(cx + 2.6, 3, cz + 3), v.call(cx + 2.6, 0.4, cz + 1.3), v.call(cx + 2.6, 0, cz + 1.2), v.call(cx + 2.6, -1, cz + 1.2), Color("#403028")],
		[v.call(cx + 14, 4, cz + 20), v.call(cx + 2, 30, cz + 40), v.call(cx + 8, 0.5, cz + 12), v.call(cx, 0, cz - 40), Color("#d8c8b0")],
		[v.call(cx + 2.6, 5, cz + 1.2), v.call(cx + 2.6, 0.15, cz + 1.2), v.call(cx + 2.6, 0, cz + 1.2), v.call(cx + 2.6, -2, cz + 1.2), Color("#200808")]]


func play() -> void:
	if on: return
	on = true
	var env: Environment = g.env
	saved = {"fe": env.fog_depth_end, "fb": env.fog_depth_begin, "bg": env.background_color, "fc": env.fog_light_color, "mode": env.background_mode, "sky": g.sky.visible if "visible" in g.sky else true}
	_build()
	cam.make_current()
	layer.visible = true; fade.color.a = 1.0
	g.hud.visible = false   # the game's own HUD stays out of the film
	shot = 0; t = 0.0; ending = 0.0
	_start_shot()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _start_shot() -> void:
	t = 0.0
	dur = maxf(4.5, LINES[shot].split(" ").size() / 2.6 + 1.6)
	cap.text = LINES[shot]


func stop() -> void:
	if not on or ending > 0.0: return
	ending = 1.0


func _finish() -> void:
	on = false
	layer.visible = false
	g.hud.visible = true
	var env: Environment = g.env
	env.fog_depth_end = saved.get("fe", 80.0); env.fog_depth_begin = saved.get("fb", 30.0); env.background_color = saved.get("bg", Color.BLACK); env.fog_light_color = saved.get("fc", Color.BLACK)
	env.background_mode = saved.get("mode", env.background_mode)
	if root: root.queue_free(); root = null
	g.player.cam.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	g.say("Your quest begins. Press L at any time to read the Chronicle of Forgeborn.", Color("#f6cf4e"))
	if g.pages and not g.prog.has("pages_intro"):
		g.prog.pages_intro = 1   # the story pages follow the flight, once per character
		g.pages.show_story("intro", func(): g.say("You stand in the great hall of Castle Aldmoor. Go out through its doors: the King holds court in the plaza.", Color("#f6cf4e")))


func _unhandled_input(e: InputEvent) -> void:
	if on and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_ESCAPE, KEY_ENTER]:
		stop(); get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if not on: return
	dt = minf(dt, 0.05)
	if ending > 0.0:
		ending -= dt; fade.color.a = minf(1.0, fade.color.a + dt * 1.5)
		if ending <= 0.0: _finish()
		return
	fade.color.a = maxf(0.0, fade.color.a - dt * 0.8)
	t += dt
	var S0: Array = shots[shot]
	var k := minf(1.0, t / dur); var e := k * k * (3.0 - 2.0 * k)
	cam.position = (S0[0] as Vector3).lerp(S0[1], e)
	var lk: Vector3 = (S0[2] as Vector3).lerp(S0[3], e)
	if not cam.position.is_equal_approx(lk): cam.look_at(lk, Vector3.UP)
	var env: Environment = g.env
	env.background_mode = Environment.BG_COLOR
	env.background_color = env.background_color.lerp(S0[4], minf(1.0, dt * 2.0)); env.fog_light_color = env.background_color
	env.fog_depth_begin = 5.0 if shot == 0 else 60.0; env.fog_depth_end = 200.0 if shot == 0 else (80.0 if shot == 7 else 420.0)
	for em in forge.get_children():
		if em.has_meta("ember"): em.position.y = fposmod(em.position.y + dt * 4.0, 60.0)
	for f in flyers:
		f.a += dt * f.sp
		f.n.position = OFF + Vector3(f.cx + cos(f.a) * f.r, f.y + sin(f.a * 3.0) * 0.6, f.cz + sin(f.a) * f.r); f.n.rotation.y = -f.a
	if t >= dur:
		shot += 1
		if shot >= LINES.size(): stop()
		else: _start_shot()
