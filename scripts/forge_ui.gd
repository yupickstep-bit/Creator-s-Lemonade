extends Control
## The forge window (port of rfgDraw): ten steps from choosing what to make to forging it, with Master Brandt's
## advice at each, plus a Repair page. The old Crafting Table is one click away.

const STEPS := ["What to make", "Blueprint", "Materials", "Preparation", "Shaping", "Reinforce", "Enchant", "Finish", "Inspect", "Forge"]

var g
var font: Font
var F := {}
var page := "forge"          # forge | repair
var buttons: Array = []
var hover := -1
var msg := ""
var msg_c := Color("#ffcf8a")
var look_mat := ""           # the material whose properties are shown
var name_box: LineEdit
var made = null
var M := {}                  # the anvil: heat, then five strikes
var sparks: Array = []


func _ready() -> void:
	font = UIFont.body()
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	name_box = LineEdit.new(); name_box.max_length = 24; name_box.placeholder_text = "Name it (or leave it to Brandt)"; name_box.visible = false
	name_box.text_changed.connect(func(t): F.name = t)
	add_child(name_box)


func open(site := "") -> void:
	if F.is_empty() or not F.has("step"): F = Forge.new_state()   # (Forge can set F.site before the forge was ever opened)
	F.site = site
	page = "forge"; msg = ""; made = null
	Forge.stat(g, "open", 1); Forge.examine(g)
	if site != "":
		if not g.prog.has("forgeSites"): g.prog.forgeSites = {}
		g.prog.forgeSites[site] = true
		say("%s: %s" % [Forge.SITE[site].n, Forge.SITE[site].fx], Color(Forge.SITE[site].col))
	elif Forge.spec_slots(g) > Forge.specs(g).size():
		say("You can choose a smithing specialization now (the Crafts page).", Color("#ffd860"))
	visible = true; mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	visible = false; mouse_filter = Control.MOUSE_FILTER_IGNORE; name_box.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	g.player.recompute(); g.save_now()


func say(t: String, c := Color("#ffcf8a")) -> void:
	msg = t; msg_c = c


func _process(dt: float) -> void:
	if not visible:
		if pv_box != null: pv_box.visible = false
		return
	_anvil_tick(dt)
	if pv_mi != null: pv_mi.get_parent().rotation.y += dt * 0.9
	if pv_box != null and not pv_seen: pv_box.visible = false
	pv_seen = false
	queue_redraw()


# ---------------------------------------------------------------- the 3D preview (Part 53: rfgPreview)

var pv_box: SubViewportContainer = null
var pv_mi: MeshInstance3D = null
var pv_pack: Node3D = null   # the art pack's model, when the blueprint has one (else pv_mi shows the original's)
var pv_key := ""
var pv_seen := false


## a turning model of what you're about to forge, in the colours of the materials you chose
func preview(r: Rect2, E: Dictionary, B: Dictionary) -> void:
	if B.has("arm") or E.is_empty() or not E.has("pat"):
		if pv_box: pv_box.visible = false
		return
	if pv_box == null:
		pv_box = SubViewportContainer.new(); pv_box.stretch = true; pv_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; pv_box.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR; add_child(pv_box)
		var vp := SubViewport.new(); vp.own_world_3d = true; vp.transparent_bg = true; pv_box.add_child(vp)
		var cam := Camera3D.new(); cam.position = Vector3(0, 0, 2.4); cam.fov = 35.0; vp.add_child(cam)
		var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.7, 0.5, 0); vp.add_child(sun)
		var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color("#a8a0b0"); env.environment.ambient_light_energy = 0.8; env.environment.background_mode = Environment.BG_CLEAR_COLOR; vp.add_child(env)
		var hold := Node3D.new(); vp.add_child(hold); pv_mi = MeshInstance3D.new(); hold.add_child(pv_mi)
	r = UIKit.to_screen(self, r)   # a real window, set where the page (drawn smaller on a small screen) leaves it room
	pv_box.position = r.position; pv_box.size = r.size; pv_box.visible = true; pv_seen = true
	var col := {}
	for k in F.sel:
		var mid: String = str(F.sel[k])
		if mid == "" or not g.craft.MATI.has(mid): continue
		var mc = g.craft.MATI[mid].get("c", "#c8c4bc")
		if mc is Array: mc = mc[0]
		var role := "grip" if k == "grip" else ("trim" if k in ["core", "rim", "bind", "lining"] else "blade")
		if not col.has(role): col[role] = str(mc)
	var it := {"name": str(B.n), "pat": E.pat, "rar": int(E.get("rar", 0)), "elems": [E.el] if str(E.get("el", "")) != "" else [], "forged": {"col": col}}
	var key := str(it)
	if key == pv_key: return
	pv_key = key
	if pv_pack != null: pv_pack.queue_free(); pv_pack = null
	var used := {}   # the art pack's model of this blueprint (Batch 5), styled by what it's made of (the blade counts most)
	for k in F.sel:
		if str(F.sel[k]) != "": used[str(F.sel[k])] = int(used.get(str(F.sel[k]), 0)) + (2 if k == "blade" else 1)
	var pm := ItemArt.display_model({"cat": "atk", "name": str(B.n), "pat": E.pat, "rar": it.rar, "elems": it.elems, "forged": {"bp": str(B.get("id", "")), "mats": used}}, 1.5)
	if pm != null: pv_mi.get_parent().add_child(pm); pv_pack = pm; pv_mi.mesh = null; return
	var kind := Art.weapon_kind(it)
	var mesh := Art.weapon_mesh(it, kind)
	if mesh == null: pv_mi.mesh = null; return
	var D := Art.weapon_data(kind); var sz: Vector3 = D.hi - D.lo; var ctr: Vector3 = (D.hi + D.lo) / 2.0
	var k2 := 1.5 / maxf(0.01, maxf(sz.x, maxf(sz.y, sz.z)))
	pv_mi.mesh = mesh; pv_mi.scale = Vector3.ONE * k2; pv_mi.position = -ctr * k2


# ---------------------------------------------------------------- drawing helpers

func _txt(p: Vector2, s: String, size: int, c: Color, center := false) -> void:
	if center: p.x -= UIFont.at(size).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	UIKit.note(self, p, s, size)
	UIFont.text(self, p, s, size, c, 4, 0.8)


func _wrap(p: Vector2, s: String, size: int, c: Color, w: float) -> float:
	var y := p.y
	for ln in UIKit.wrap_lines(s, w, size): _txt(Vector2(p.x, y), ln, size, c); y += size + 5
	return y


func _btn(r: Rect2, label: String, act: String, arg = null, on := true, hot := false, col := Color.WHITE) -> void:
	var i := buttons.size()
	buttons.append({"rect": UIKit.to_screen(self, r), "act": act, "arg": arg, "on": on})   # its click area where it really lands
	UIKit.button(self, r, label, on, hot, hover == i and on, 13, col if col != Color.WHITE else Color(0, 0, 0, 0))


func _bar(p: Vector2, w: float, v: float, c: Color) -> void:
	draw_rect(Rect2(p, Vector2(w, 7)), Color("#120d09"))
	draw_rect(Rect2(p, Vector2(w * clampf(v / 100.0, 0.0, 1.0), 7)), c)


func _draw() -> void:
	if not visible: return
	buttons = []
	name_box.visible = false
	var V := size
	draw_rect(Rect2(Vector2.ZERO, V), Color(0, 0, 0, 0.6))
	var R := Rect2(30, 30, V.x - 60, V.y - 60)
	UIKit.panel(self, R)
	var x := R.position.x + 20; var y := R.position.y + 34
	var p = g.player
	var site: String = F.get("site", "")
	_txt(Vector2(x, y), Forge.SITE[site].n if site != "" else "The Forge", 26, Color(Forge.SITE[site].col) if site != "" else Color("#ffb060"))
	_txt(Vector2(x, y + 20), "Smithing %d · %d coins%s" % [Forge.smith(g), p.coins, (" · " + ", ".join(Forge.specs(g).map(func(k): return Forge.SPEC[k][0]))) if not Forge.specs(g).is_empty() else ""], 13, Color("#d8a870"))
	var bx := R.end.x - 20
	for T in [["Old Crafting Table", "classic", ""], ["Brandt", "page", "lessons"], ["Crafts", "page", "specs"], ["Journal", "page", "journal"], ["Repair", "page", "repair"], ["Forge", "page", "forge"]]:
		var bw := 150.0 if T[0] == "Old Crafting Table" else 96.0
		bx -= bw + 6
		_btn(Rect2(bx, y - 22, bw, 30), T[0], T[1], T[2], true, T[1] == "page" and page == T[2])
	y += 40
	# a page too big for a small screen is drawn smaller, below the heading, to stay inside the panel; the forge's own page
	# always lays itself out as wide as it needs, or its parts lay on each other there
	var U := Rect2(R.position.x, y - 14, R.size.x, R.end.y - y + 14)
	UIKit.shrink_begin(self, U)
	match page:
		"repair": _draw_repair(R, x, y)
		"journal": _draw_journal(R, x, y)
		"specs": _draw_specs(R, x, y)
		"lessons": _draw_lessons(R, x, y)
		_: _draw_forge(Rect2(U.position, U.size / minf(1.0, U.size.x / UIKit.fit_least("forge"))), x, y)
	UIKit.shrink_end(self, U)
	if msg != "": _txt(Vector2(R.get_center().x, R.end.y - 14), msg, 15, msg_c, true)
	_txt(Vector2(R.position.x + 20, R.end.y - 14), Final.keys("{key:esc} to leave"), 12, Color(1, 1, 1, 0.4))


func _draw_forge(R: Rect2, x: float, y: float) -> void:
	# the steps down the left
	for i in STEPS.size():
		var st := i + 1
		var r := Rect2(x, y + i * 34, 170, 30)
		_btn(r, "%d. %s" % [st, STEPS[i]], "step", st, _reachable(st), int(F.step) == st)
	_wrap(Vector2(x, y + 360), Forge.TIPS.get(int(F.step), ""), 12, Color("#c9a878"), 170)
	var cx := x + 196; var cw := R.end.x - cx - 300
	var E := Forge.eval(g, F) if F.bp != "" else {}
	match int(F.step):
		1: _s_kind(cx, y, cw)
		2: _s_bp(cx, y, cw)
		3: _s_mats(cx, y, cw, E)
		4: _s_prep(cx, y, cw, E)
		5: _s_anvil(cx, y, cw)
		6: _s_reinf(cx, y, cw)
		7: _s_ench(cx, y, cw)
		8: _s_finish(cx, y, cw)
		9, 10: _s_inspect(cx, y, cw, E)
	# the right column: what it will be
	var SR := Rect2(R.end.x - 286, y, 266, R.end.y - y - 40)
	_summary(SR, E)
	if F.bp != "": preview(Rect2(SR.position.x + 8, SR.end.y - 178, SR.size.x - 16, 170), E, Forge.bp(F.bp))


func _reachable(st: int) -> bool:
	if st <= 1: return true
	if st == 2: return F.ty != ""
	if F.bp == "": return false
	return true


func _s_kind(x: float, y: float, w: float) -> void:
	_txt(Vector2(x, y + 4), "What will you make?", 18, Color("#ffd8a8"))
	var tys: Array = []
	for B in Forge.BP:
		if not B.ty in tys: tys.append(B.ty)
	var sk := Forge.smith(g)
	for i in tys.size():
		var ty: String = tys[i]
		var low := 99
		for B in Forge.BP:
			if B.ty == ty: low = mini(low, int(B.req))
		var r := Rect2(x + (i % 3) * (w / 3.0), y + 20 + (i / 3) * 42, w / 3.0 - 8, 36)
		low = 99
		for B in Forge.BP:
			if B.ty == ty and not B.has("spec"): low = mini(low, int(B.req))
		_btn(r, ty + ("" if low <= sk else "  (Smithing %d)" % low), "ty", ty, low <= sk, F.ty == ty)


func _s_bp(x: float, y: float, w: float) -> void:
	_txt(Vector2(x, y + 4), "Blueprints: %s" % F.ty, 18, Color("#ffd8a8"))
	var sk := Forge.smith(g); var k := 0
	for B in Forge.BP:
		if B.ty != F.ty: continue
		var r := Rect2(x, y + 20 + k * 58, w, 52)
		var ok: bool = int(B.req) <= sk and (not B.has("spec") or B.spec in Forge.specs(g)) and (not B.has("leg") or Lands.has_bp(g, B.leg))
		_btn(r, "", "bp", B.id, ok, F.bp == B.id)
		_txt(r.position + Vector2(12, 22), B.n, 16, Color("#ffd8a8") if ok else Color("#6a6474"))
		var info: String
		if B.has("arm"): info = "%s %s · needs Smithing %d" % [Forge.CLSN[B.cls], B.ty.to_lower(), B.req]
		else: info = "%s · damage ×%.2f · speed ×%.2f%s · needs Smithing %d" % [DB.PATS[B.pat].n, B.dmg, B.spd, " · two-handed" if B.get("two", false) else "", B.req]
		if B.has("spec"): info += " · " + Forge.SPEC[B.spec][0] + " only"
		var parts: Array = Forge.slots(B).map(func(S): return "%d %s" % [S[2], Forge.SLOTN[S[0]][0].to_lower()])
		_txt(r.position + Vector2(12, 42), info + " · parts: " + ", ".join(parts), 12, Color("#a8a2b4"))
		k += 1


func _mat_chip(r: Rect2, id: String, act: String, arg, sel: bool, n := -1) -> void:
	var m: Dictionary = g.craft.MATI[id]
	var P := Forge.prop(g, id)
	_btn(r, "", act, arg, true, sel)
	draw_texture_rect(g.craft.icon_tex(m), Rect2(r.position + Vector2(4, 4), Vector2(r.size.y - 8, r.size.y - 8)), false)
	_txt(r.position + Vector2(r.size.y + 2, 16), str(m.n), 12, ItemDraw.rc(int(m.rar)))
	_txt(r.position + Vector2(r.size.y + 2, 30), "%s · %d" % [Forge.CATN.get(P.cat, P.cat), Forge.owned(g, id) if n < 0 else n], 10, Color("#a8a2b4"))


func _s_mats(x: float, y: float, w: float, E: Dictionary) -> void:
	var B := Forge.bp(F.bp)
	var yy := y
	for S in Forge.slots(B):
		var k: String = S[0]
		var need: Dictionary = S[3]
		_txt(Vector2(x, yy + 4), "%s · %d needed%s" % [Forge.SLOTN[k][0], S[2], (" · at least " + ", ".join(need.keys().map(func(a): return "%s %d" % [a, need[a]]))) if not need.is_empty() else ""], 15, Color("#ffd8a8"))
		_txt(Vector2(x + 340, yy + 4), Forge.SLOTN[k][1], 11, Color("#a8a2b4"))
		var own: Array = g.player.mats.keys().filter(func(id): return g.craft.MATI.has(id) and Forge.prop(g, id).cat in S[1])
		own.sort_custom(func(a, b): return int(g.craft.MATI[a].rar) > int(g.craft.MATI[b].rar))
		yy += 12
		if own.is_empty(): _txt(Vector2(x, yy + 18), "You have nothing that will do (%s)." % ", ".join(S[1].slice(0, 5).map(func(c): return Forge.CATN.get(c, c).to_lower())), 12, Color("#8a8494")); yy += 30
		for i in mini(own.size(), 12):
			_mat_chip(Rect2(x + (i % 4) * (w / 4.0), yy + 4 + (i / 4) * 40, w / 4.0 - 6, 36), own[i], "sel", [k, own[i]], F.sel.get(k, "") == own[i])
		yy += ceili(mini(own.size(), 12) / 4.0) * 40 + 14


func _s_prep(x: float, y: float, w: float, E: Dictionary) -> void:
	_txt(Vector2(x, y + 4), "Prepare each material. It costs a few coins and makes the whole thing cleaner and steadier.", 13, Color("#c9c4d4"))
	var yy := y + 24
	for S in Forge.slots(Forge.bp(F.bp)):
		var k: String = S[0]
		var id: String = F.sel.get(k, "")
		if id == "": continue
		var P := Forge.prop(g, id)
		_txt(Vector2(x, yy + 14), "%s: %s" % [Forge.SLOTN[k][0], P.n], 14, Color("#ffd8a8")); yy += 22
		var bx := x
		_btn(Rect2(bx, yy, 110, 28), "As it is", "prep", [k, ""], true, F.prep.get(k, "") == ""); bx += 116
		for o in Forge.PREP.get(P.cat, []):
			var gain: Array = o[3].keys().map(func(a): return "%+d %s" % [o[3][a], a])
			_btn(Rect2(bx, yy, 240, 28), "%s (%s)" % [o[1], ", ".join(gain)], "prep", [k, o[0]], true, F.prep.get(k, "") == o[0]); bx += 246
		yy += 40


func _s_anvil(x: float, y: float, w: float) -> void:
	var r := Rect2(x, y + 10, minf(w, 640), 300)
	draw_rect(r, Color("#0a0606"))
	var o := r.position
	var heat: float = M.get("heat", 0.2)
	draw_colored_polygon(PackedVector2Array([o + Vector2(170, 210), o + Vector2(470, 210), o + Vector2(440, 240), o + Vector2(380, 240), o + Vector2(390, 290), o + Vector2(250, 290), o + Vector2(260, 240), o + Vector2(200, 240)]), Color("#2a2a30"))
	draw_rect(Rect2(o + Vector2(170, 200), Vector2(300, 12)), Color("#3a3a42"))
	var glow := Color.from_hsv((20.0 + heat * 30.0) / 360.0, 1.0, 0.35 + heat * 0.65)
	draw_rect(Rect2(o + Vector2(230, 186), Vector2(180, 14)), glow)
	var ph: String = M.get("phase", "")
	if ph == "":
		_txt(o + Vector2(320, 120), "The metal waits on the anvil.", 15, Color("#c8d4e8"), true)
		if F.construct.has("q"): _txt(o + Vector2(320, 150), "Last shaping: %d%%" % roundi(F.construct.q * 100), 15, Color("#7de07d"), true)
		_btn(Rect2(r.position.x, r.end.y + 10, 200, 34), "Start shaping", "anvil", null, true, true)
	elif ph == "heat":
		_txt(o + Vector2(320, 40), Final.keys("Keep it glowing: press {key:strike} to pump the bellows"), 15, Color.WHITE, true)
		draw_rect(Rect2(o + Vector2(560, 60), Vector2(30, 200)), Color("#222222"))
		draw_rect(Rect2(o + Vector2(560, 60 + 200 * 0.25), Vector2(30, 200 * 0.2)), Color("#d8a040"))
		draw_rect(Rect2(o + Vector2(565, 60 + 200 * (1.0 - heat)), Vector2(20, 6)), glow)
		_txt(o + Vector2(548, 285), "%.1fs / 3s" % M.tGood, 13, Color.WHITE)
	elif ph == "strike":
		_txt(o + Vector2(320, 40), "Strike %d of 5: %s when the mark is in the gold" % [M.strikes.size() + 1, Final.key_name("strike")], 15, Color.WHITE, true)
		draw_rect(Rect2(o + Vector2(120, 70), Vector2(400, 24)), Color("#222222"))
		draw_rect(Rect2(o + Vector2(320 - M.zone * 200, 70), Vector2(M.zone * 400, 24)), Color("#e8c050"))
		draw_rect(Rect2(o + Vector2(120 + M.mark * 400 - 2, 64), Vector2(4, 36)), Color.WHITE)
		var hy: float = 150.0 + M.swing * 40.0 if M.swing > 0.0 else 120.0
		draw_rect(Rect2(o + Vector2(300, hy - 80), Vector2(10, 90)), Color("#5a3a22"))
		draw_rect(Rect2(o + Vector2(282, hy), Vector2(46, 22)), Color("#555555"))
	elif ph == "done":
		_txt(o + Vector2(320, 120), "Shaped! %d%%" % roundi(M.q * 100), 22, Color("#7de07d"), true)
		_btn(Rect2(r.position.x, r.end.y + 10, 200, 34), "Shape it again", "anvil", null)
		_btn(Rect2(r.position.x + 210, r.end.y + 10, 160, 34), "Next", "step", 6, true, true)
	for s in sparks: draw_rect(Rect2(o + Vector2(s.x, s.y), Vector2(2, 2)), Color(1, randf_range(0.7, 0.95), 0.3, s.l))


func _s_reinf(x: float, y: float, w: float) -> void:
	_txt(Vector2(x, y + 4), "Bands and rivets (optional): a material with good reinforcement strength makes it last.", 13, Color("#c9c4d4"))
	_btn(Rect2(x, y + 16, 140, 30), "No reinforcement", "reinf", "", true, F.reinf == "")
	_btn(Rect2(x + 150, y + 16, 80, 30), "1 band", "reinfN", 1, true, int(F.reinfN) == 1)
	_btn(Rect2(x + 236, y + 16, 80, 30), "2 bands", "reinfN", 2, true, int(F.reinfN) == 2)
	var own: Array = g.player.mats.keys().filter(func(id): return g.craft.MATI.has(id) and Forge.prop(g, id).cat in Forge.REINF)
	own.sort_custom(func(a, b): return Forge.prop(g, a).reinf > Forge.prop(g, b).reinf)
	for i in mini(own.size(), 16):
		_mat_chip(Rect2(x + (i % 4) * (w / 4.0), y + 58 + (i / 4) * 40, w / 4.0 - 6, 36), own[i], "reinf", own[i], F.reinf == own[i])
	if own.is_empty(): _txt(Vector2(x, y + 76), "You have no metal, bone, stone or monster parts to reinforce with.", 12, Color("#8a8494"))


func _s_ench(x: float, y: float, w: float) -> void:
	_wrap(Vector2(x, y + 4), "Enchant it (optional): set a gemstone or an elemental material into it. It needs Smithing 6 or Intelligence 10. Never mix fire with frost, or holy with void.", 13, Color("#c9c4d4"), w)
	_btn(Rect2(x, y + 30, 140, 30), "No enchantment", "gem", {}, true, F.gem.is_empty())
	var i := 0
	for bi in g.player.bag.size():
		var it = g.player.bag[bi]
		if not (it is Dictionary) or it.cat != "shd": continue
		var r := Rect2(x + (i % 4) * (w / 4.0), y + 70 + (i / 4) * 40, w / 4.0 - 6, 36)
		_btn(r, "", "gem", {"t": "item", "i": bi}, true, F.gem.get("t", "") == "item" and int(F.gem.get("i", -1)) == bi)
		draw_texture_rect(ItemArt.soft(Wands.gem_icon(it)), Rect2(r.position + Vector2(4, 4), Vector2(28, 28)), false)
		_txt(r.position + Vector2(36, 16), it.name, 12, ItemDraw.rc(it.rar)); _txt(r.position + Vector2(36, 30), Forge.GEMEL.get(it.sk, ""), 10, Color(Forge.ELC.get(Forge.GEMEL.get(it.sk, ""), "#ffffff")))
		i += 1
	for id in g.player.mats:
		if not g.craft.MATI.has(id) or Forge.prop(g, id).el == "": continue
		_mat_chip(Rect2(x + (i % 4) * (w / 4.0), y + 70 + (i / 4) * 40, w / 4.0 - 6, 36), id, "gem", {"t": "mat", "id": id}, F.gem.get("id", "") == id)
		i += 1
		if i >= 20: break


func _s_finish(x: float, y: float, w: float) -> void:
	_txt(Vector2(x, y + 4), "Polish", 15, Color("#ffd8a8"))
	for i in 3: _btn(Rect2(x + 90 + i * 150, y - 14, 144, 28), ["Rough", "Polished (+15)", "Mirror (+60)"][i], "fin", ["polish", i], true, int(F.fin.polish) == i)
	_txt(Vector2(x, y + 44), "Decoration", 15, Color("#ffd8a8"))
	for i in 3: _btn(Rect2(x + 90 + i * 150, y + 26, 144, 28), ["Plain", "Engraved (+40)", "Inlaid (+120)"][i], "fin", ["deco", i], true, int(F.fin.deco) == i)
	_txt(Vector2(x, y + 84), "Wrap", 15, Color("#ffd8a8"))
	var WR := ["#4a2a1a", "#1a1a20", "#7a1a1a", "#1a3a6a", "#2a4a2a", "#d8c8a0"]
	for i in WR.size():
		_btn(Rect2(x + 90 + i * 36, y + 66, 30, 28), "", "fin", ["wrap", i], true, int(F.fin.wrap) == i)
		draw_rect(Rect2(x + 94 + i * 36, y + 70, 22, 20), Color(WR[i]))
	_txt(Vector2(x, y + 128), "Name", 15, Color("#ffd8a8"))
	var nr := UIKit.to_screen(self, Rect2(x + 90, y + 108, 320, 30))
	name_box.visible = true; name_box.position = nr.position; name_box.size = Vector2(320, 30); name_box.scale = nr.size / name_box.size
	if name_box.text != F.name: name_box.text = F.name


func _s_inspect(x: float, y: float, w: float, E: Dictionary) -> void:
	if made != null:
		_txt(Vector2(x, y + 10), "Forged: %s" % made.name, 22, ItemDraw.rc(made.rar))
		ItemDraw.icon(self, made, Rect2(x, y + 24, 96, 96))
		_txt(Vector2(x + 110, y + 60), "%s · %s" % [made.forged.grade, DB.RN[mini(9, made.rar)]], 16, Color("#ffd8a8"))
		_txt(Vector2(x + 110, y + 84), "It's in your pack. Durability %d." % made.durMax, 14, Color("#c9c4d4"))
		_btn(Rect2(x, y + 140, 220, 34), "Make another", "again", null, true, true)
		return
	if E.is_empty(): _txt(Vector2(x, y + 20), "Choose a blueprint first.", 15, Color("#c9c4d4")); return
	var yy := y + 6
	if E.why.is_empty() and E.has("grade"):
		yy = _wrap(Vector2(x, yy + 14), "Everything checks out: a %s %s %s. Look over the numbers on the right, then forge it." % [E.grade.to_lower(), DB.RN[mini(9, E.rar)], Forge.bp(F.bp).n], 14, Color("#7de07d"), w)
	for wy in E.why:
		yy = _wrap(Vector2(x, yy + 12), "• " + wy, 13, Color("#ff9a8a") if not wy.begins_with("Warning") else Color("#ffcf6a"), w)
	yy += 10
	_btn(Rect2(x, yy, 260, 40), "Forge it (%d coins)" % E.get("cost", 0), "forge", null, E.ok and g.player.coins >= E.get("cost", 0), true)


## what it will be: grade, rarity, the numbers, and the chosen material's properties
func _summary(r: Rect2, E: Dictionary) -> void:
	UIKit.card(self, r, Color(1, 1, 1, 0.03)); draw_rect(r, Color("#3e3124"), false, UIKit.hairline(self))
	var x := r.position.x + 12; var y := r.position.y + 22
	var B := Forge.bp(F.bp)
	if B.is_empty(): _txt(Vector2(x, y), "Nothing chosen yet.", 13, Color("#8a8494")); return
	_txt(Vector2(x, y), B.n, 17, Color("#ffd8a8")); y += 20
	if E.has("q"):
		_txt(Vector2(x, y), "%s · %s" % [E.grade, DB.RN[mini(9, E.rar)]], 14, ItemDraw.rc(E.rar)); y += 20
		if B.has("arm"):
			for k in E.s: _txt(Vector2(x, y), "%s %s" % [Player.STAT_NAMES.get(k, k), ("%+.1f" % E.s[k]) if not k in Player.PCT else ("%+.1f%%" % (E.s[k] * 100))], 13, Color("#c9c4d4")); y += 17
		else:
			_txt(Vector2(x, y), "%d damage · speed %+d%% · crit %.1f%%" % [E.dmg, roundi(E.spd * 100), E.crit * 100], 13, Color("#c9c4d4")); y += 17
		_txt(Vector2(x, y), "Durability %d · cost %d coins" % [E.durMax, E.cost], 13, Color("#c9c4d4")); y += 17
		if E.el != "": _txt(Vector2(x, y), "Element: " + ("fire and frost" if E.get("dual", false) else E.el), 13, Color(Forge.ELC.get(E.el, "#ffffff"))); y += 17
		for yid in E.get("syn", []):
			for Y in Forge.SYN:
				if Y[0] == yid: _txt(Vector2(x, y), "✦ " + Y[1] + ": " + Y[3], 11, Color("#ffd860")); y += 15
		if E.get("spec", "") != "": _txt(Vector2(x, y), "Your craft: " + Forge.SPEC[E.spec][0], 12, Color("#ffd860")); y += 16
		y += 6
		for k in ["hard", "wt", "flex", "cond", "pur", "stab"]:
			_txt(Vector2(x, y + 7), k, 11, Color("#a8a2b4")); _bar(Vector2(x + 44, y), 150, E[k], Color("#d8a870")); _txt(Vector2(x + 200, y + 8), str(roundi(E[k])), 11, Color("#c9c4d4")); y += 14
		if F.construct.has("q"): _txt(Vector2(x, y + 8), "Shaping: %d%%" % roundi(F.construct.q * 100), 12, Color("#7de07d")); y += 16
		y += 10
	if look_mat != "" and g.craft.MATI.has(look_mat):
		var P := Forge.prop(g, look_mat)
		_txt(Vector2(x, y), P.n, 14, ItemDraw.rc(P.rar)); y += 16
		_txt(Vector2(x, y), "%s%s" % [Forge.CATN.get(P.cat, P.cat), (" · " + P.el) if P.el != "" else ""], 11, Color("#a8a2b4")); y += 8
		for pk in Forge.PROPN:
			_txt(Vector2(x, y + 14), pk[1], 10, Color("#a8a2b4")); _bar(Vector2(x + 120, y + 7), 90, P[pk[0]], Color("#9ab0d8")); _txt(Vector2(x + 216, y + 15), str(P[pk[0]]), 10, Color("#c9c4d4")); y += 14


func _draw_repair(R: Rect2, x: float, y: float) -> void:
	_wrap(Vector2(x, y + 4), "Forged weapons wear when they strike; forged armor wears when you are hit. At zero they are broken and only half as good until repaired. A repair needs some of the item's main material, or another of the same kind that is at least as rare.", 13, Color("#c9c4d4"), R.size.x - 60)
	var L: Array = Forge.all_items(g.player).filter(func(it): return it.has("forged") and it.has("durMax"))
	L.sort_custom(func(a, b): return float(a.dur) / float(a.durMax) < float(b.dur) / float(b.durMax))
	if L.is_empty(): _txt(Vector2(x, y + 60), "Nothing to repair. What you forge here wears down as you use it, and comes back here to be mended.", 14, Color("#8a8494")); return
	for i in L.size():
		var it: Dictionary = L[i]
		var r := Rect2(x + (i % 3) * 400, y + 44 + (i / 3) * 90, 390, 82)
		draw_rect(r, Color(1, 1, 1, 0.04))
		ItemDraw.icon(self, it, Rect2(r.position + Vector2(6, 6), Vector2(48, 48)))
		_txt(r.position + Vector2(62, 18), DB.full_name(it), 14, ItemDraw.rc(it.rar))
		var pc: float = float(it.dur) / float(it.durMax) * 100.0
		_bar(r.position + Vector2(62, 26), 200, pc, Color("#ff5a4a") if pc <= 0.0 else (Color("#e8a040") if pc < 35.0 else Color("#7ad08a")))
		_txt(r.position + Vector2(270, 34), "%d/%d%s" % [roundi(it.dur), it.durMax, " broken" if float(it.dur) <= 0.0 else ""], 12, Color("#c9c4d4"))
		var C := Forge.repair_cost(g, it)
		if C.is_empty(): _txt(r.position + Vector2(62, 54), "In perfect condition.", 12, Color("#8a8494"))
		else:
			_txt(r.position + Vector2(62, 52), "%d× %s · %d coins" % [C.n, g.craft.MATI[C.opts[0]].n if not C.opts.is_empty() else (g.craft.MATI[C.main].n + " (none of that kind)" if C.main != "" else "?"), C.coins], 11, Color("#a8a2b4"))
			_btn(Rect2(r.position.x + 62, r.position.y + 56, 100, 22), "Repair", "repair", it, not C.opts.is_empty() and g.player.coins >= C.coins, true)


# ---------------------------------------------------------------- the anvil (rfgMiniStart)

func anvil_start() -> void:
	var sk := Forge.smith(g)
	M = {"phase": "heat", "heat": 0.25, "tGood": 0.0, "t": 0.0, "strikes": [], "mark": 0.0, "dir": 1.0, "zone": minf(0.34, 0.1 + sk / 220.0), "swing": 0.0, "speed": 0.75 + randf() * 0.1, "tooHot": false}


func anvil_act() -> void:
	if M.get("phase", "") == "heat":
		M.heat = minf(1.0, M.heat + 0.12); Sfx.play("dash", -18.0, 0.6)
	elif M.get("phase", "") == "strike":
		var acc := maxf(0.0, 1.0 - absf(M.mark - 0.5) / maxf(0.05, M.zone) * 0.5)
		M.strikes.append(minf(1.0, acc)); M.swing = 1.0
		for i in 24: sparks.append({"x": 320.0, "y": 190.0, "vx": randf_range(-120, 120), "vy": -randf() * 200.0, "l": 1.0})
		Sfx.play("hit", -8.0, 1.2)
		if M.strikes.size() >= 5:
			M.phase = "done"
			var hq: float = minf(1.0, M.tGood / 3.0) * (0.85 if M.tooHot else 1.0)
			var avg := 0.0
			for s in M.strikes: avg += s
			M.q = clampf(hq * 0.3 + avg / 5.0 * 0.7, 0.0, 1.0)
			F.construct = {"q": M.q, "heat": hq, "strikes": M.strikes.duplicate()}
			Forge.stat(g, "mini", M.q, true)


func _anvil_tick(dt: float) -> void:
	for s in sparks:
		s.x += s.vx * dt; s.y += s.vy * dt; s.vy += 400.0 * dt; s.l -= dt * 1.6
	sparks = sparks.filter(func(s): return s.l > 0.0)
	if M.is_empty(): return
	M.t += dt
	if M.phase == "heat":
		M.heat = maxf(0.0, M.heat - dt * 0.22)
		if M.heat >= 0.55 and M.heat <= 0.75: M.tGood += dt
		if M.heat > 0.92: M.tooHot = true
		if M.tGood >= 3.0 or M.t > 14.0: M.phase = "strike"; M.tGood = minf(3.0, M.tGood)
	elif M.phase == "strike":
		M.mark += M.dir * dt * M.speed
		if M.mark > 1.0: M.mark = 1.0; M.dir = -1.0
		if M.mark < 0.0: M.mark = 0.0; M.dir = 1.0
		M.swing = maxf(0.0, M.swing - dt * 4.0)


# ---------------------------------------------------------------- input

func _gui_input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventMouseMotion:
		hover = -1
		for i in buttons.size():
			if buttons[i].rect.has_point(e.position): hover = i
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for b in buttons:
			if b.rect.has_point(e.position):
				if b.on: act(b.act, b.arg)
				accept_event(); return
		if int(F.step) == 5 and M.get("phase", "") in ["heat", "strike"]: anvil_act()


func _input(e: InputEvent) -> void:
	if not visible or not (e is InputEventKey) or not e.pressed or e.echo: return
	if e.physical_keycode == KEY_ESCAPE: close(); get_viewport().set_input_as_handled()
	elif e.physical_keycode == KEY_SPACE and int(F.step) == 5 and M.get("phase", "") in ["heat", "strike"]:
		anvil_act(); get_viewport().set_input_as_handled()


func act(a: String, arg = null) -> void:
	msg = ""
	match a:
		"page": page = arg
		"classic": close(); g.craft.open("craft")
		"step": F.step = arg; made = null
		"ty": F.ty = arg; F.bp = ""; F.sel = {}; F.prep = {}; F.step = 2
		"bp":
			if F.bp != arg: F.sel = {}; F.prep = {}
			F.bp = arg; F.step = 3
		"sel":
			F.sel[arg[0]] = arg[1]; look_mat = arg[1]; F.prep.erase(arg[0])
			var done := true
			for S in Forge.slots(Forge.bp(F.bp)):
				if F.sel.get(S[0], "") == "": done = false
			if done: say("All parts chosen. Next: prepare them (step 4).", Color("#7de07d"))
		"prep": F.prep[arg[0]] = arg[1]
		"anvil": anvil_start()
		"reinf": F.reinf = arg; if arg != "": look_mat = arg
		"reinfN": F.reinfN = arg
		"gem": F.gem = arg; if arg.get("t", "") == "mat": look_mat = arg.id
		"fin": F.fin[arg[0]] = arg[1]
		"forge":
			var r := Forge.make(g, F)
			if r.has("why"): say(r.why, Color("#ff9a8a")); return
			made = r.it; F.step = 10
			say("You forged %s!" % made.name, ItemDraw.rc(made.rar)); Sfx.play("chest")
			g.save_now()
		"again":
			var keep := {"ty": F.ty, "bp": F.bp, "sel": F.sel.duplicate(), "prep": F.prep.duplicate()}
			F = Forge.new_state(); F.merge(keep, true); F.step = 3; made = null; M = {}; name_box.text = ""
		"repair":
			say(Forge.repair(g, arg), Color("#7de07d")); g.save_now()
		"spec":
			if Forge.specs(g).size() >= Forge.spec_slots(g): return
			if not g.prog.has("forgeSpec"): g.prog.forgeSpec = []
			g.prog.forgeSpec.append(arg); say("You are a %s now." % Forge.SPEC[arg][0], Color("#ffd860")); Sfx.play("stairs"); g.save_now()
		"respec":
			if g.player.coins < 500: say("It costs 500 coins.", Color("#ff9a8a")); return
			g.player.coins -= 500; g.prog.forgeSpec = []; say("You can choose your crafts again.", Color("#ffd860")); g.save_now()
		"lesson":
			var r2 := Forge.lesson_claim(g, arg)
			if r2 != "": say(r2, Color("#ffb060")); Sfx.play("stairs"); g.save_now()


# ---------------------------------------------------------------- the journal, crafts and Brandt's lessons

func _draw_journal(R: Rect2, x: float, y: float) -> void:
	var J: Dictionary = g.prog.get("forgeJ", {})
	var SY: Dictionary = g.prog.get("forgeSyn", {})
	var SE: Dictionary = g.prog.get("forgeSeen", {})
	var GR := ["Crude", "Common", "Good", "Fine", "Superb", "Masterwork"]
	var best := {}
	for k in J:
		var e: Dictionary = J[k]
		if not best.has(e.bp) or GR.find(e.grade) > GR.find(best[e.bp].grade): best[e.bp] = e
	var cw := (R.size.x - 60) / 3.0
	# designs
	_txt(Vector2(x, y + 4), "Designs forged: %d of %d" % [best.size(), Forge.BP.size()], 16, Color("#ffd8a8"))
	var yy := y + 24
	var tys: Array = []
	for B in Forge.BP:
		if not B.ty in tys: tys.append(B.ty)
	for ty in tys:
		var bits: Array = []
		for B in Forge.BP:
			if B.ty == ty: bits.append(B.n + ((" (" + best[B.id].grade + ")") if best.has(B.id) else ""))
		yy = _wrap(Vector2(x, yy + 12), ty + ": " + ", ".join(bits), 11, Color("#c9c4d4"), cw - 10)
	# synergies
	var sx := x + cw
	_txt(Vector2(sx, y + 4), "Synergies found: %d of %d" % [SY.size(), Forge.SYN.size()], 16, Color("#ffd8a8"))
	yy = y + 24
	for Y in Forge.SYN:
		if SY.has(Y[0]):
			_txt(Vector2(sx, yy + 12), Y[1] + " · " + Y[3], 11, Color("#ffd860")); yy += 16
			yy = _wrap(Vector2(sx + 8, yy + 8), Y[2], 10, Color("#a8a2b4"), cw - 20)
		else:
			yy = _wrap(Vector2(sx, yy + 12), "??? · hint: " + Y[2], 11, Color("#8a8494"), cw - 10)
	# materials and the great forges
	var mx := x + cw * 2
	_txt(Vector2(mx, y + 4), "Materials examined: %d of %d" % [SE.size(), g.craft.MATI.size()], 16, Color("#ffd8a8"))
	var cats := {}
	for id in SE:
		if g.craft.MATI.has(id):
			var c: String = Forge.prop(g, id).cat; cats[c] = int(cats.get(c, 0)) + 1
	yy = y + 24
	for c in Forge.CATN:
		_txt(Vector2(mx + (0 if yy < y + 24 + 9 * 15 else 0), yy + 12), "%s: %d" % [Forge.CATN[c], cats.get(c, 0)], 11, Color("#c9c4d4")); yy += 15
	yy += 12
	var FS: Dictionary = g.prog.get("forgeSites", {})
	var GK: Array = Forge.SITE.keys().filter(func(k): return not Forge.SITE[k].get("own", false))   # restored forges (Part 38) aren't great forges
	_txt(Vector2(mx, yy + 4), "The great forges: %d of %d" % [FS.keys().filter(func(k): return k in GK).size(), GK.size()], 16, Color("#ffd8a8")); yy += 10
	for k in GK:
		var st: Dictionary = Forge.SITE[k]
		if FS.has(k): yy = _wrap(Vector2(mx, yy + 14), st.n + ": " + st.fx, 11, Color(st.col), cw - 10)
		else: yy = _wrap(Vector2(mx, yy + 14), "??? · " + ("said to burn deep in the Depths, past the eighth floor." if st.get("dun", false) else "somewhere in " + Wild.WNAME.get(st.land, st.land).replace("The ", "the ") + "."), 11, Color("#8a8494"), cw - 10)


func _draw_specs(R: Rect2, x: float, y: float) -> void:
	var mine := Forge.specs(g); var sl := Forge.spec_slots(g)
	_wrap(Vector2(x, y + 4), "A smith can master a craft: the first at Smithing 10, a second at Smithing 25. You have chosen %d of %d (Smithing %d).%s" % [mine.size(), sl, Forge.smith(g), " You can change your mind for 500 coins." if not mine.is_empty() else ""], 14, Color("#c9c4d4"), R.size.x - 60)
	var k := 0
	for sk in Forge.SPEC:
		var cw := minf(390.0, (R.size.x - 60.0) / 3.0)   # three cards a row, narrower on a small screen
		var r := Rect2(x + (k % 3) * (cw + 10.0), y + 40 + (k / 3) * 150, cw, 140)
		var has: bool = sk in mine
		draw_rect(r, Color(1, 1, 1, 0.05)); draw_rect(r, Color("#ffd860") if has else Color("#3e3124"), false, 2.0 if has else 1.0)
		_txt(r.position + Vector2(12, 24), Forge.SPEC[sk][0], 18, Color("#ffd860") if has else Color("#efe6d6"))
		_wrap(r.position + Vector2(12, 46), Forge.SPEC[sk][1], 12, Color("#a8a2b4"), cw - 24)
		if has: _txt(r.position + Vector2(12, 128), "Your craft", 14, Color("#7de07d"))
		else: _btn(Rect2(r.position.x + 12, r.end.y - 36, 120, 28), "Choose", "spec", sk, mine.size() < sl, true)
		k += 1
	if not mine.is_empty(): _btn(Rect2(x, y + 360, 300, 30), "Forget my specializations (500 coins)", "respec", null)


func _draw_lessons(R: Rect2, x: float, y: float) -> void:
	var cur := Forge.lesson_cur(g)
	_txt(Vector2(x, y + 4), "Master Brandt's apprenticeship", 18, Color("#ffb060"))
	_wrap(Vector2(x, y + 24), "Brandt: \"%s\"" % ("There is nothing left I can teach you. Go and make things worth carrying, smith." if cur < 0 else Forge.LESSONS[cur][2]), 14, Color("#c9a878"), R.size.x - 60)
	var C: Dictionary = g.prog.get("forgeL", {})
	for i in Forge.LESSONS.size():
		var L: Array = Forge.LESSONS[i]
		var done := C.has(str(i)); var open := i == cur
		var r := Rect2(x + (i % 3) * 400, y + 60 + (i / 3) * 118, 390, 110)
		draw_rect(r, Color(1, 1, 1, 0.05 if open or done else 0.02)); draw_rect(r, Color("#ffb060") if open else Color("#3e3124"), false, 2.0 if open else 1.0)
		var col := Color("#efe6d6") if open or done else Color("#6a6474")
		_txt(r.position + Vector2(10, 20), "%d. %s%s" % [i + 1, L[0], "  ✓" if done else ""], 15, Color("#7de07d") if done else col)
		_wrap(r.position + Vector2(10, 40), L[1] if open or done else "Finish the lesson before this one first.", 11, Color("#a8a2b4") if open or done else Color("#5a5464"), 370)
		var rw: Array = []
		if int(L[4]) > 0: rw.append("%d smithing experience" % L[4])
		if int(L[5]) > 0: rw.append("%d coins" % L[5])
		if L[6] != "" and g.craft.MATI.has(L[6]): rw.append("%d× %s" % [L[7], g.craft.MATI[L[6]].n])
		_txt(r.position + Vector2(10, 88), "Reward: " + ", ".join(rw), 11, Color("#f6cf4e") if open else Color("#5a5464"))
		if open:
			if Forge.lesson_done(g, i): _btn(Rect2(r.end.x - 130, r.end.y - 32, 120, 26), "Show Brandt", "lesson", i, true, true)
			else: _txt(r.position + Vector2(300, 104), "Not yet.", 11, Color("#8a8494"))
