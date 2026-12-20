extends Control
## Lefisha's Lounge (port of rLounge): where every life in Forgeborn starts. A marble hall of golden columns
## under a dusk sky with falling petals; Lefisha sits on light behind you. Choose a name, an age (16 to 100:
## three starting skill points a year to 24, then one a year to 60), a build, skin and hair, a beard, your
## starting skills, and Hardcore. Your new self turns in the light as you choose.

const LINES := ["Welcome to my lounge, little soul. I am Lefisha. Every life in Forgeborn starts here.",
	"Choose who you will be. A face, a frame, an age. I will remember all of it.",
	"You may come into the world at sixteen or at a hundred. For every year past sixteen I will give you gifts.",
	"If you choose Hardcore, death is the end. I will mourn you. I will not bring you back.",
	"When you are ready, step through the light. And come and visit me. I get lonely."]

var g
var font: Font
var buttons: Array = []
var hover := -1
var on_done := Callable()      # called with true when a character was made, false on cancel
var look := {"skin": "#c8906a", "hair": "#2a1a10", "build": "average", "beard": false, "hairOn": true, "sex": "m", "hstyle": "hair_short", "bstyle": "beard_short", "shape": {}}
var drag := ""                 # the slider being dragged
var age := 18
var pts := {}
var hard := false
var msg := ""
var name_box: LineEdit
var vp: SubViewport
var stage3d: Node3D
var body: Node3D = null
var lef: Node3D = null
var cam: Camera3D
var body_key := ""
var t := 0.0
var petals: Array = []


func _ready() -> void:
	font = UIFont.body()
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	name_box = LineEdit.new(); name_box.placeholder_text = "Your name"; name_box.max_length = 22
	name_box.position = Vector2(64, 132); name_box.size = Vector2(360, 34)
	name_box.text_changed.connect(func(_s): msg = "")
	add_child(name_box)
	_build_hall()


func _build_hall() -> void:
	vp = SubViewport.new(); vp.size = Vector2i(820, 760); vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("#1e1218")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("#fff0e4"); env.ambient_light_energy = 0.6
	env.fog_enabled = true; env.fog_light_color = Color("#24161e"); env.fog_density = 0.03
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	stage3d = Node3D.new(); vp.add_child(stage3d)
	var sun := DirectionalLight3D.new(); sun.light_color = Color("#ffd0a0"); sun.light_energy = 0.8; sun.rotation = Vector3(-0.9, 0.5, 0); stage3d.add_child(sun)
	for P in [[Vector3(1.6, 2.2, 2.2), Color("#ffc890"), 0.9], [Vector3(-2.2, 2.0, -1.2), Color("#ffb080"), 0.7]]:
		var l := OmniLight3D.new(); l.position = P[0]; l.light_color = P[1]; l.light_energy = P[2]; l.omni_range = 12.0; stage3d.add_child(l)
	var fl := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 14.0; cm.bottom_radius = 14.0; cm.height = 0.1; cm.radial_segments = 64; fl.mesh = cm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color("#4a3a42"); fm.roughness = 0.25; fm.metallic = 0.1; fl.material_override = fm; fl.position.y = -0.05; stage3d.add_child(fl)
	var gold := StandardMaterial3D.new(); gold.albedo_color = Color("#e8c060"); gold.metallic = 0.7; gold.roughness = 0.3
	var ring := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 1.6; tm.outer_radius = 1.9; ring.mesh = tm; ring.scale.y = 0.05
	var rm := StandardMaterial3D.new(); rm.albedo_color = Color("#f0c860"); rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; ring.material_override = rm; stage3d.add_child(ring)
	for i in 12:
		var a := i / 12.0 * TAU
		var col := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 0.35; cy.bottom_radius = 0.42; cy.height = 7.0; col.mesh = cy
		var cmat := StandardMaterial3D.new(); cmat.albedo_color = Color("#8a7a78"); cmat.roughness = 0.4; col.material_override = cmat
		col.position = Vector3(cos(a) * 12.0, 3.5, sin(a) * 12.0); stage3d.add_child(col)
		var capm := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1, 0.4, 1); capm.mesh = bm; capm.material_override = gold
		capm.position = Vector3(cos(a) * 12.0, 7.2, sin(a) * 12.0); stage3d.add_child(capm)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for i in 26:   # soft clouds beyond the columns
		var c := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = rng.randf_range(2.0, 5.0); sm.height = sm.radius * 0.9; c.mesh = sm
		var clm := StandardMaterial3D.new(); clm.albedo_color = Color(0.35, 0.29, 0.35, 0.75); clm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; c.material_override = clm
		var a2 := rng.randf() * TAU; var r := rng.randf_range(22.0, 38.0)
		c.position = Vector3(cos(a2) * r, rng.randf_range(-2.0, 8.0), sin(a2) * r); stage3d.add_child(c)
	var pm := StandardMaterial3D.new(); pm.albedo_color = Color("#ffb070"); pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 90:   # falling petals
		var p := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.08, 0.06); p.mesh = q; p.material_override = pm
		p.position = Vector3(rng.randf_range(-10, 10), rng.randf_range(0, 10), rng.randf_range(-10, 8)); stage3d.add_child(p); petals.append(p)
	# Lefisha, seated on light behind you
	lef = Folk.make_dressed({"skin": "#f6dcc8", "hair": "#f4d890", "torso": ["robe", "#fbf4ff"], "hairOn": true, "who": "lefisha"}, 3)
	lef.look = false
	lef.scale = Vector3.ONE * 1.25; lef.position = Vector3(0, 0, -6.5)
	stage3d.add_child(lef)
	var halo := OmniLight3D.new(); halo.light_color = Color("#fff4c0"); halo.light_energy = 2.0; halo.omni_range = 5.0; halo.position = Vector3(0, 2.8, -6.2); stage3d.add_child(halo)
	var hs := MeshInstance3D.new(); var hsm := SphereMesh.new(); hsm.radius = 0.5; hsm.height = 1.0; hs.mesh = hsm
	var hm := StandardMaterial3D.new(); hm.albedo_color = Color(1, 0.96, 0.75, 0.22); hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hs.material_override = hm; hs.position = Vector3(0, 2.15, -6.85); stage3d.add_child(hs)
	cam = Camera3D.new(); cam.fov = 42.0; stage3d.add_child(cam)


func open(done := Callable()) -> void:
	on_done = done
	look = {"skin": Chars.SKINS[3], "hair": Chars.HAIRS[1], "build": "average", "beard": false, "hairOn": true, "sex": "m", "hstyle": "hair_short", "bstyle": "beard_short", "shape": {}}
	drag = ""
	age = 18; pts = {}; hard = false; msg = ""; t = 0.0
	name_box.text = ""
	visible = true; mouse_filter = Control.MOUSE_FILTER_STOP
	vp.size = Vector2i(maxi(320, int(get_viewport_rect().size.x)), maxi(240, int(get_viewport_rect().size.y)))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	body_key = ""
	name_box.grab_focus()


func close(made: bool) -> void:
	visible = false; mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if on_done.is_valid(): on_done.call(made)


func used() -> int:
	var n := 0
	for k in pts: n += int(pts[k])
	return n


func _process(dt: float) -> void:
	if not visible: return
	t += dt
	# the camera sways gently in front of you; you stand right of the panel, Lefisha behind
	cam.position = Vector3(-0.35 + sin(t * 0.15) * 0.3, 1.55, 4.9)   # you stand between the two panels
	cam.look_at(Vector3(-0.3, 1.1, 0))
	for i in petals.size():
		var p: MeshInstance3D = petals[i]
		p.position.y -= dt * (0.4 + (i % 5) * 0.1); p.position.x += sin(t + i) * dt * 0.2; p.rotation.z += dt
		if p.position.y < 0.0: p.position.y = 10.0
	var L := look.duplicate()
	if Chars.stage(age) == "elder": L.hair = "#c8c8c8"
	if Chars.stage(age) == "teen": L.beard = false
	var k := JSON.stringify(L) + str(Chars.stage(age))
	if k != body_key:
		body_key = k
		if body != null: body.queue_free()
		body = Folk.make_dressed(L, 11); body.look = false
		if Chars.stage(age) == "teen": body.scale = Vector3(0.94, 0.92, 0.94)
		stage3d.add_child(body)
	if body: body.rotation.y = sin(t * 0.4) * 0.6
	if lef: lef.rotation.y = 0.0
	queue_redraw()


# ---------------------------------------------------------------- drawing

func _txt(p: Vector2, s: String, size: int, c: Color, center := false) -> void:
	if center: p.x -= UIFont.at(size).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	UIFont.text(self, p, s, size, c, 4, 0.7)


func _btn(r: Rect2, label: String, act: String, arg = null, on := true, hot := false, fill := Color(0, 0, 0, 0)) -> void:
	var i := buttons.size()
	buttons.append({"rect": r, "act": act, "arg": arg, "on": on})
	var base := (Color("#6a4a12") if hot else Color("#2a2230")) if on else Color("#1a1620")
	if fill.a > 0.0: base = fill
	draw_rect(r, base.lightened(0.15) if hover == i and on else base)
	draw_rect(r, Color("#ffcf6a") if hot else Color("#5a4f66"), false, 1.5 if not hot else 2.5)
	if label != "": _txt(r.get_center() + Vector2(0, 5), label, 13, Color.WHITE if on else Color("#6a6474"), true)


func _draw() -> void:
	if not visible: return
	buttons = []
	var V := size
	draw_texture_rect(vp.get_texture(), Rect2(Vector2.ZERO, V), false)
	var P := Rect2(40, 40, 440, V.y - 80)
	draw_rect(P, Color(0.16, 0.11, 0.13, 0.93)); draw_rect(P, Color("#c8a060"), false, 2.0)
	var x := P.position.x + 24; var y := P.position.y + 38
	_txt(Vector2(x, y), "Lefisha's Lounge", 26, Color("#ffcf6a"))
	_txt(Vector2(x, y + 24), "Make a new character (%d/%d)" % [Chars.list.size() + 1, Chars.MAX], 13, Color("#a8a2b4"))
	_txt(Vector2(x, y + 48), "Name", 14, Color("#efe6d6"))
	name_box.position = Vector2(x, y + 56); name_box.size = Vector2(380, 32)
	y += 116
	var P0 := Chars.age_pts(age)
	_txt(Vector2(x, y), "Age: %d · %s" % [age, Chars.STAGE[Chars.stage(age)]], 15, Color("#ffcf6a"))
	var bx := x + 196
	for d in [-10, -1, 1, 10]:
		_btn(Rect2(bx, y - 18, 44, 24), ("%+d" % d), "age", d); bx += 48
	y += 8
	var bar := Rect2(x, y, 380, 10)
	buttons.append({"rect": bar.grow(6), "act": "agebar", "arg": bar, "on": true})
	draw_rect(bar, Color("#120d09")); draw_rect(Rect2(bar.position, Vector2(bar.size.x * (age - 16) / 84.0, 10)), Color("#c8a060"))
	var desc := "A teen: young, with everything ahead." if age < 18 else ("A young adult in your prime." if age < 30 else ("A grown adult." if age < 60 else "An elder: lots of points, but age slows you a little."))
	_txt(Vector2(x, y + 28), desc, 12, Color("#c9b8a0"))
	_txt(Vector2(x, y + 44), "%d skill points (3 a year to 24, then 1 a year to 60)" % P0, 12, Color("#c9b8a0"))
	_txt(Vector2(x, y + 62), "Every life begins with nothing: a loincloth and bare fists.", 12, Color("#a8a2b4"))
	y += 86
	_txt(Vector2(x, y), "Build", 14, Color("#efe6d6"))
	bx = x + 56
	for b in Chars.BUILDS:
		_btn(Rect2(bx, y - 16, 76, 24), b, "build", b, true, look.build == b); bx += 80
	y += 32
	_txt(Vector2(x, y), "Skin", 14, Color("#efe6d6"))
	for i in Chars.SKINS.size():
		_btn(Rect2(x + 56 + i * 30, y - 16, 26, 24), "", "skin", Chars.SKINS[i], true, look.skin == Chars.SKINS[i], Color(Chars.SKINS[i]))
	y += 30
	_txt(Vector2(x, y), "Hair", 14, Color("#efe6d6"))
	for i in Chars.HAIRS.size():
		_btn(Rect2(x + 56 + i * 30, y - 16, 26, 24), "", "hair", Chars.HAIRS[i], true, look.hair == Chars.HAIRS[i], Color(Chars.HAIRS[i]))
	y += 30
	_btn(Rect2(x, y - 16, 110, 24), ("✓ " if look.hairOn else "") + "hair", "hairOn", null, true, look.hairOn)
	_btn(Rect2(x + 118, y - 16, 110, 24), ("✓ " if look.beard else "") + "beard", "beard", null, look.sex == "m", look.beard)
	y += 30
	_txt(Vector2(x, y), "Starting skills · %d of %d left" % [P0 - used(), P0], 14, Color("#efe6d6"))
	y += 8
	var k := 0
	for sk in Skills.RSK:
		if sk == "smith": continue
		var A: Dictionary = Skills.RSK[sk]
		var rx := x + (k % 2) * 196; var ry := y + (k / 2) * 26
		_txt(Vector2(rx, ry + 16), "%s %d" % [A.n, int(pts.get(sk, 0))], 12, Color(A.c))
		_btn(Rect2(rx + 110, ry, 24, 22), "-", "pt", [sk, -1])
		_btn(Rect2(rx + 136, ry, 24, 22), "+", "pt", [sk, 1])
		_btn(Rect2(rx + 162, ry, 28, 22), "+5", "pt", [sk, 5])
		k += 1
	y += ceili(k / 2.0) * 26 + 18
	_btn(Rect2(x, y - 16, 380, 26), ("✓ " if hard else "") + "Hardcore: when this character dies, they are gone forever", "hard", null, true, hard, Color("#4a1414") if hard else Color(0, 0, 0, 0))
	y += 24
	_btn(Rect2(x, y, 260, 36), "Step into the light", "go", null, true, true)
	_btn(Rect2(x + 270, y, 110, 36), "Cancel", "cancel")
	if msg != "": _txt(Vector2(x, y + 58), msg, 13, Color("#ff9a8a"))
	_draw_shape(V)
	# Lefisha speaks
	var li := mini(LINES.size() - 1, int(t / 6.0))
	_txt(Vector2(P.end.x + (V.x - P.end.x) / 2.0, V.y - 34), "Lefisha: " + LINES[li], 18, Color("#ffd8ee"), true)


## the panel on the right: who you are in the flesh. Body, hair and beard styles, and a slider for each part of
## your shape (Chars.SHAPE). It changes how you look, nothing else.
func _draw_shape(V: Vector2) -> void:
	var W := 320.0
	var P := Rect2(maxf(V.x - W - 40, 488.0), 40, W, 106.0 + 3 * 32.0 + Chars.SHAPE.size() * 34.0 + 48.0)
	draw_rect(P, Color(0.16, 0.11, 0.13, 0.93)); draw_rect(P, Color("#c8a060"), false, 2.0)
	var x := P.position.x + 20; var y := P.position.y + 34
	_txt(Vector2(x, y), "Your body", 22, Color("#ffcf6a"))
	_txt(Vector2(x, y + 20), "Looks only. It changes nothing about how you fight.", 12, Color("#a8a2b4"))
	y += 54
	_txt(Vector2(x, y), "Body", 14, Color("#efe6d6"))
	_btn(Rect2(x + 70, y - 17, 100, 24), "male", "sex", "m", true, look.sex == "m")
	_btn(Rect2(x + 176, y - 17, 100, 24), "female", "sex", "f", true, look.sex == "f")
	y += 32
	_txt(Vector2(x, y), "Hair", 14, Color("#efe6d6"))
	_btn(Rect2(x + 70, y - 17, 28, 24), "<", "hstyle", -1, look.hairOn)
	_txt(Vector2(x + 173, y), str(look.hstyle).trim_prefix("hair_") if look.hairOn else "none", 13, Color("#efe6d6"), true)
	_btn(Rect2(x + 248, y - 17, 28, 24), ">", "hstyle", 1, look.hairOn)
	y += 32
	var can_beard: bool = look.sex == "m" and look.beard and Chars.stage(age) != "teen"
	_txt(Vector2(x, y), "Beard", 14, Color("#efe6d6"))
	_btn(Rect2(x + 70, y - 17, 28, 24), "<", "bstyle", -1, can_beard)
	_txt(Vector2(x + 173, y), str(look.bstyle).trim_prefix("beard_") if can_beard else "none", 13, Color("#efe6d6") if can_beard else Color("#6a6474"), true)
	_btn(Rect2(x + 248, y - 17, 28, 24), ">", "bstyle", 1, can_beard)
	y += 30
	var SH := Chars.shape_of(look)
	for d in Chars.SHAPE:
		_txt(Vector2(x, y + 4), d[1], 14, Color("#efe6d6"))
		_txt(Vector2(x + 96, y - 10), d[2], 10, Color("#8a8494"))
		var bar := Rect2(x + 96, y - 4, 180, 8)
		buttons.append({"rect": bar.grow_individual(8, 9, 8, 9), "act": "shape", "arg": [d[0], bar], "on": true})
		draw_rect(bar, Color("#120d09")); draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(SH[d[0]]), 8)), Color("#c8a060"))
		var kx := bar.position.x + bar.size.x * float(SH[d[0]])
		draw_rect(Rect2(kx - 4, y - 9, 8, 18), Color("#ffe0a0") if drag == d[0] else Color("#e8c880")); draw_rect(Rect2(kx - 4, y - 9, 8, 18), Color("#3a2a14"), false, 1.0)
		y += 34
	_btn(Rect2(x, y - 6, 136, 28), "Reset shape", "shape0")
	_btn(Rect2(x + 144, y - 6, 132, 28), "Surprise me", "shapeR")


## set one slider from where the pointer is on its bar (in steps, so your body isn't rebuilt on every pixel)
func _slide(key: String, bar: Rect2, px: float) -> void:
	var v := snappedf(clampf((px - bar.position.x) / bar.size.x, 0.0, 1.0), 0.05)
	if not (look.get("shape") is Dictionary): look.shape = {}
	look.shape[key] = v


func _gui_input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT: drag = ""
	if e is InputEventMouseMotion and drag != "" and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		for b in buttons:
			if b.act == "shape" and b.arg[0] == drag: _slide(drag, b.arg[1], e.position.x)
		accept_event(); return
	if e is InputEventMouseMotion:
		hover = -1
		for i in buttons.size():
			if buttons[i].rect.has_point(e.position): hover = i
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for b in buttons:
			if b.rect.has_point(e.position) and b.on:
				if b.act == "shape": drag = b.arg[0]; _slide(drag, b.arg[1], e.position.x); accept_event(); return
				act(b.act, b.arg if b.act != "agebar" else e.position); accept_event(); return


func act(a: String, arg = null) -> void:
	match a:
		"age": set_age(age + int(arg))
		"agebar":
			var bar: Rect2 = buttons.filter(func(b): return b.act == "agebar")[0].arg
			set_age(16 + roundi(clampf((arg.x - bar.position.x) / bar.size.x, 0.0, 1.0) * 84.0))
		"build":
			look.build = arg
			if look.get("shape") is Dictionary: look.shape.erase("wt"); look.shape.erase("mus")   # a build is a preset for weight and muscle
		"sex":
			look.sex = arg
			if arg == "f": look.beard = false
		"hstyle": look.hstyle = Chars.HAIRSTYLES[posmod(Chars.HAIRSTYLES.find(str(look.hstyle)) + int(arg), Chars.HAIRSTYLES.size())]
		"bstyle": look.bstyle = Chars.BEARDS[posmod(Chars.BEARDS.find(str(look.bstyle)) + int(arg), Chars.BEARDS.size())]
		"shape": _slide(str(arg[0]), arg[1], float(arg[2]))   # (tests) [key, bar, pointer x]
		"shape0": look.shape = {}
		"shapeR":
			look.shape = {}
			for d in Chars.SHAPE: look.shape[d[0]] = snappedf(clampf(randfn(float(d[3]) if float(d[3]) > 0.0 else 0.25, 0.2), 0.0, 1.0), 0.05)
		"skin": look.skin = arg
		"hair": look.hair = arg
		"hairOn": look.hairOn = not look.hairOn
		"beard": look.beard = not look.beard and look.sex == "m"
		"hard": hard = not hard
		"pt":
			var sk: String = arg[0]; var n: int = arg[1]
			var left := Chars.age_pts(age) - used()
			var add := mini(n, mini(left, Skills.MAXSK - int(pts.get(sk, 0)))) if n > 0 else maxi(n, -int(pts.get(sk, 0)))
			if add != 0: pts[sk] = int(pts.get(sk, 0)) + add
		"go":
			var nm := name_box.text.strip_edges()
			if nm == "": msg = "Lefisha: \"Every soul needs a name.\""; return
			if Chars.list.size() >= Chars.MAX: msg = "You already have five characters."; return
			Chars.create(nm, age, look, pts, hard)
			close(true)
		"cancel": close(false)


func set_age(a: int) -> void:
	age = clampi(a, 16, 100)
	var P := Chars.age_pts(age)
	while used() > P:
		for k in pts.keys():
			if int(pts[k]) > 0: pts[k] = int(pts[k]) - 1; break
