extends Control
## The inventory (port of the BATCH 1 inventory page and WORN GEAR's gridUI): your two hands, the hotbar,
## worn gear round a picture of you
## (everything you wear counts toward your stats), your 54-slot pack, and the Vault when you're at it.
##
## Click an item to pick it up, click a slot to put it there (swapping if it's taken).
## Right-click: quick move (pack to sack or hand, equipped to pack, gem into your main weapon).
## X over an item drops it on the floor. Esc or I closes.

var g
var font: Font
var held = null          # {"src": String, "i": int}
var hover = null         # {"src": String, "i": int, "rect": Rect2}
var slots: Array = []    # rebuilt every draw: {"src", "i", "rect"}
var msg := ""
var _dx := 0.0
var _dy := 0.0
var msg_t := 0.0

const C_BG := Color(0.03, 0.02, 0.05, 0.94)
const C_GOLD := Color("#f6cf4e")


func _ready() -> void:
	font = UIFont.body()
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func open() -> void:
	visible = true
	held = null
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	visible = false
	held = null
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.inv_vault = false
	g.player.recompute()


func _process(dt: float) -> void:
	if not visible: return
	msg_t -= dt
	queue_redraw()


func note(t: String) -> void:
	msg = t; msg_t = 3.0


# ---------------------------------------------------------------- where items live
## hot: the 9-slot hotbar (the chosen slot is your right hand) · lh: your left hand · worn: one of the 10 gear slots
## bag: your 54-slot pack · vault: the Vault when you're at it

const WSL := ["head", "chest", "legs", "feet", "off", "ring:0", "ring:1", "trk:0", "trk:1", "trk:2"]

func _wslot(i: int) -> Array:
	var p: PackedStringArray = WSL[i].split(":")
	return [p[0], int(p[1]) if p.size() > 1 else 0]


func _item_at(src: String, i: int):
	var p = g.player
	match src:
		"hot": p.ensure_hot(); return p.hot[i] if i < 9 else null
		"lh": return p.lhand
		"worn": var w := _wslot(i); return p.worn_item(w[0], w[1])
		"bag": return p.bag[i] if i < p.bag.size() else null
		"vault": return g.vault[i] if i < g.vault.size() else null
	return null


## take an item out of a place (leaves a hole in the hotbar, hands and gear; shrinks lists)
func _take(src: String, i: int) -> void:
	var p = g.player
	match src:
		"hot": p.hot[i] = null
		"lh": p.lhand = null
		"worn":
			var it = _item_at("worn", i)
			for k in p.sack.size():
				if p.sack[k].it == it: p.sack.remove_at(k); break
		"bag": p.bag.remove_at(i)
		"vault": g.vault.remove_at(i)
	p.sync_hands()


func _can_put(it: Dictionary, src: String, i := 0) -> bool:
	match src:
		"lh": return it.cat == "atk" and not DB.is_two(it)
		"worn": return DB.wr_slot(it) == _wslot(i)[0] and not (_wslot(i)[0] == "off" and g.player.two_handed())
	return true


## put an item into a place (the place is free)
func _put(it: Dictionary, src: String, i: int) -> void:
	var p = g.player
	match src:
		"hot": p.hot[i] = it
		"lh":
			p.lhand = it
			if p.shield() != null: _to_pack(p.shield(), "the shield")
		"worn": p.wear(it)
		"bag": p.bag.insert(mini(i, p.bag.size()), it)
		"vault": g.vault.insert(mini(i, g.vault.size()), it)
	if src == "hot" and i == p.hsel and p.two_handed() and p.shield() != null: _to_pack(p.shield(), "a two-handed weapon")
	p.sync_hands()


func _to_pack(it: Dictionary, why: String) -> void:
	var p = g.player
	for k in p.sack.size():
		if p.sack[k].it == it: p.sack.remove_at(k); break
	if p.lhand == it: p.lhand = null
	p.bag.append(it)
	note("%s went to your pack (%s)." % [DB.full_name(it), why])


func _room(src: String) -> bool:
	match src:
		"bag": return g.player.bag.size() < g.player.BAGMAX
		"vault": return g.vault.size() < g.VAULTMAX
	return true


## move the held item onto a slot, swapping with what's there
func _drop_on(dst: String, di: int) -> void:
	var a = _item_at(held.src, held.i)
	if a == null: held = null; return
	var b = _item_at(dst, di)
	# gems no longer go into weapons: only wands, and only at the magic anvil (BATCH 4)
	if a.cat == "shd" and b != null and b.cat == "atk":
		held = null
		note("Set gems into wands at the magic anvil in the Wand Shop (Aldmoor)." if Wands.is_wand(b) else "Gems no longer go into weapons. Set them into a wand at the magic anvil in the Wand Shop (Aldmoor).")
		return
	if held.src == dst and held.i == di: held = null; return
	if not _can_put(a, dst, di): note(_why(a, dst, di)); return
	if b == null and dst != held.src and not _room(dst): note("That's full."); return
	var src: String = held.src; var si: int = held.i
	if b != null and not _can_put(b, src, si): src = "bag"; si = g.player.bag.size()   # what was there goes to your pack instead
	if b != null and src == "bag" and held.src != "bag" and not _room("bag"): note("Your pack is full."); return
	if b != null and held.src == dst and (dst == "bag" or dst == "vault"):
		var L: Array = g.player.bag if dst == "bag" else g.vault
		L[si] = b; L[di] = a
	else:
		_take(held.src, held.i)
		if b != null: _take(dst, di if not (dst == held.src and (dst == "bag" or dst == "vault") and di > held.i) else di - 1)
		_put(a, dst, di)
		if b != null: _put(b, src, si)
	held = null
	g.player.recompute()
	Sfx.play("coin", -14.0, 1.6)


func _why(it: Dictionary, dst: String, i := 0) -> String:
	if dst == "lh":
		if DB.is_two(it): return "%s takes both hands: put it in your hotbar." % DB.full_name(it)
		return "Only weapons go in your hands."
	if dst == "worn":
		var s: String = _wslot(i)[0]
		if s == "off" and g.player.two_handed(): return "Your two-handed weapon needs both hands. Put it away to hold a shield."
		var ws := DB.wr_slot(it)
		if ws == "": return "You can't wear that." if it.cat != "atk" else "Weapons go in your hands and hotbar."
		return "%s is worn in the %s slot, not %s." % [DB.full_name(it), DB.WRNM[ws].to_lower(), DB.WRNM[s].to_lower()]
	return "It doesn't go there."


## right-click: the obvious move for this item
func _quick(src: String, i: int) -> void:
	var it = _item_at(src, i)
	if it == null: return
	var p = g.player
	if src in ["bag", "vault", "hot"] and it.cat != "atk" and it.cat != "potion":
		if it.cat == "shd": _drop_on_any_weapon(src, i); return
		if not p.wear(it) and DB.wr_slot(it) != "": note(_why(it, "worn", WSL.find(DB.wr_slot(it)) if DB.WRCAP[DB.wr_slot(it)] == 1 else WSL.find(DB.wr_slot(it) + ":0"))); return
		if src == "bag": p.bag.erase(it)
		elif src == "vault": g.vault.erase(it)
		else: p.hot[i] = null
		note("%s is on." % DB.full_name(it))
	elif src in ["bag", "vault"] and it.cat == "atk":
		var k: int = p.hot.find(null)
		if k < 0: k = p.hsel
		var old = p.hot[k]
		_take(src, i); p.hot[k] = it
		if old != null: p.bag.append(old)
		note("%s is in hotbar slot %d." % [DB.full_name(it), k + 1])
	elif g.inv_vault and src != "vault":
		if not _room("vault"): note("The Vault is full."); return
		_take(src, i); g.vault.append(it)
	else:
		if not _room("bag"): note("Your pack is full."); return
		_take(src, i); p.bag.append(it)
	p.sync_hands(); p.recompute()
	Sfx.play("coin", -14.0, 1.6)


func _drop_on_any_weapon(src: String, i: int) -> void:
	for k in g.player.weapons.size():
		var w: Dictionary = g.player.weapons[k]
		if w.get("fist", false): continue
		var _u := [src, i]
	note("Gems go into wands at the magic anvil in the Wand Shop (Aldmoor). Each teaches a spell.")


# ---------------------------------------------------------------- input

var lv_btn := Rect2()
var mv_btn := Rect2()
var pp_btn := Rect2()
var pw_btn := Rect2()


func _gui_input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventMouseMotion:
		hover = null
		for s in slots:
			if s.rect.has_point(e.position): hover = s; break
	if e is InputEventMouseButton and e.pressed and lv_btn.has_point(e.position):
		close(); g.stations.open("grace"); accept_event(); return
	if e is InputEventMouseButton and e.pressed and pw_btn.has_point(e.position):
		close(); g.stations.open("powers"); accept_event(); return
	if e is InputEventMouseButton and e.pressed and pp_btn.has_point(e.position):
		close(); g.stations.open("people"); accept_event(); return
	if e is InputEventMouseButton and e.pressed and mv_btn.has_point(e.position):
		close(); g.stations.open("move"); accept_event(); return
	if e is InputEventMouseButton and e.pressed:
		var s = null
		for c in slots:
			if c.rect.has_point(e.position): s = c; break
		if s == null:
			held = null; return
		if e.button_index == MOUSE_BUTTON_RIGHT:
			held = null; _quick(s.src, s.i)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if held == null:
				if _item_at(s.src, s.i) != null: held = {"src": s.src, "i": s.i}
			else:
				_drop_on(s.src, s.i)
		g.player.recompute()
		accept_event()


func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not (e is InputEventKey) or not e.pressed: return
	if e.physical_keycode == KEY_X and hover != null:
		var it = _item_at(hover.src, hover.i)
		if it == null: return
		_take(hover.src, hover.i); held = null
		g.drop_on_floor(it); g.player.recompute()
		note("Dropped " + DB.full_name(it) + ".")
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- drawing

func _txt(p: Vector2, s: String, size: int, c: Color, center := false) -> void:
	if center: p.x -= UIFont.at(size).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	UIKit.note(self, p, s, size)
	UIFont.text(self, p, s, size, c, 4, 0.8)


func _rc(r: int) -> Color:
	return Color(DB.RC[mini(r, DB.RC.size() - 1)])


func _icon(it: Dictionary, r: Rect2) -> void:
	ItemDraw.icon(self, it, r)


func _slot(src: String, i: int, r: Rect2, label := "") -> void:
	slots.append({"src": src, "i": i, "rect": UIKit.to_screen(self, r)})   # its click area where it really lands
	var it = _item_at(src, i)
	var is_held: bool = held != null and held.src == src and held.i == i
	UIKit.well(self, r, 0.95)
	if it != null:
		draw_rect(r.grow(-2), _rc(it.rar).darkened(0.72))
		_icon(it, r)
		draw_rect(r, _rc(it.rar), false, 2.0)
	else:
		draw_rect(r, Color(1, 1, 1, 0.12), false, UIKit.hairline(self))
		if label != "": _txt(r.get_center() + Vector2(0, 5), label, 11, Color(1, 1, 1, 0.25), true)
	if is_held: draw_rect(r.grow(2), Color.WHITE, false, 2.5)
	if hover != null and hover.src == src and hover.i == i: draw_rect(r, Color(1, 1, 1, 0.12))


func _draw() -> void:
	if not visible or g == null: return
	slots = []
	var p = g.player
	var V := size
	draw_rect(Rect2(Vector2.ZERO, V), Color(0, 0, 0, 0.55))
	var R := Rect2(40, 40, V.x - 80, V.y - 80)
	UIKit.panel(self, R)
	var x0 := R.position.x + 24; var y0 := R.position.y + 36
	_txt(Vector2(x0, y0), "Inventory", 24, C_GOLD)
	# the Level Up page (the original's E menu tab)
	var K := Skills.sk(g)
	lv_btn = Rect2(R.end.x - 206, R.position.y + 10, 186, 34)
	UIKit.button(self, lv_btn, "Level Up · Lv %d%s" % [K.L, (" · %d pts" % K.pts) if int(K.pts) > 0 else ""], true, int(K.pts) > 0, false, 15, Color("#7de07d") if int(K.pts) > 0 else C_GOLD)
	pw_btn = Rect2(lv_btn.position.x - 120, lv_btn.position.y, 110, 34)
	UIKit.button(self, pw_btn, "Powers", true, g.powers.ui.invites(), false, 15, C_GOLD)
	mv_btn = Rect2(pw_btn.position.x - 120, lv_btn.position.y, 110, 34)
	UIKit.button(self, mv_btn, "Movement", true, false, false, 15, Color("#a8d8ff"))
	pp_btn = Rect2(mv_btn.position.x - 110, mv_btn.position.y, 100, 34)
	UIKit.button(self, pp_btn, "People", true, false, false, 15, Color("#ff9ad8"))
	# the help sits after the heading and before the buttons: the longest one there is room for
	var hx := x0 + UIKit.measure("Inventory", 24) + 16
	for h in (["A picks up and places · X wears, holds or puts away · B closes", "X wears or holds"] if Pad.using else [Final.keys("Click to pick up and place · right-click to wear, hold or put away · {key:slide} drops · {key:inv} or Esc closes"), Final.keys("Right-click wears or holds · {key:slide} drops")]):
		if UIKit.measure(h, 13) <= pp_btn.position.x - hx - 12: _txt(Vector2(hx, y0), h, 13, Color("#a8a2b4")); break
	p.ensure_hot()
	var under := Rect2(R.position.x, y0 + 10, R.size.x, R.end.y - y0 - 10)   # below the heading's line, which keeps its size
	UIKit.shrink_begin(self, under)   # on a small screen the page is drawn smaller so it stays inside the panel
	# hands: the right holds the chosen hotbar slot, the left a second weapon (or your shield)
	var hy := y0 + 30
	_txt(Vector2(x0, hy), "Hands", 17, C_GOLD)
	_slot("hot", p.hsel, Rect2(x0, hy + 10, 58, 58), "right")
	_txt(Vector2(x0 + 29, hy + 84), "Right", 11, Color("#a8a2b4"), true)
	var lr := Rect2(x0 + 70, hy + 10, 58, 58)
	if p.lhand == null and p.shield() != null:
		ItemDraw.slot(self, p.shield(), lr); _txt(Vector2(x0 + 99, hy + 84), "Shield", 11, Color("#a8a2b4"), true)
	else:
		_slot("lh", 0, lr, "" if p.two_handed() else "left"); _txt(Vector2(x0 + 99, hy + 84), "Left", 11, Color("#a8a2b4"), true)
	if p.two_handed(): draw_rect(lr, Color(0, 0, 0, 0.6)); _txt(lr.get_center() + Vector2(0, 4), "both hands", 10, Color("#ffcf8a"), true)
	if p.fists(): _txt(Vector2(x0 + 140, hy + 44), "Bare hands: you punch.", 13, Color("#c9c4d4"))
	# the hotbar
	var hb := hy + 100
	_txt(Vector2(x0, hb), "Hotbar  (mouse wheel or 1–9)", 15, C_GOLD)
	for i in 9:
		_slot("hot", i, Rect2(x0 + i * 44, hb + 8, 40, 40), str(i + 1))
		if i == p.hsel: draw_rect(Rect2(x0 + i * 44, hb + 8, 40, 40).grow(2), Color("#ffd27a"), false, 2.0)
	# worn gear, round a picture of you
	var wy := hb + 72
	_txt(Vector2(x0, wy), "Worn gear", 17, C_GOLD)
	var c := 54.0; var gp := 6.0
	var cell := func(col: int, row: int) -> Rect2: return Rect2(x0 + col * (c + gp), wy + 10 + row * (c + gp), c, c)
	_slot("worn", 5, cell.call(0, 0), "ring"); _slot("worn", 0, cell.call(1, 0), "head"); _slot("worn", 6, cell.call(3, 0), "ring")
	_slot("worn", 4, cell.call(0, 1), "shield"); _slot("worn", 1, cell.call(1, 1), "chest")
	_slot("worn", 2, cell.call(1, 2), "legs"); _slot("worn", 3, cell.call(1, 3), "feet")
	var fr := Rect2(x0 + 2 * (c + gp), wy + 10, c, 4 * c + 3 * gp)
	draw_rect(fr, Color(0.06, 0.045, 0.035, 0.95)); draw_rect(fr, Color("#2e251a"), false, UIKit.hairline(self))
	if g.figure != null and g.figure.tex() != null: draw_texture_rect(g.figure.tex(), fr.grow(-2), false)
	_txt(Vector2(x0, wy + 26 + 4 * (c + gp)), "Trinkets", 13, Color("#a8a2b4"))
	for k in 3: _slot("worn", 7 + k, Rect2(x0 + k * (c + gp), wy + 32 + 4 * (c + gp), c, c), "trinket")
	var sy := wy + 32 + 5 * (c + gp)
	# the Pouch: materials for the Crafting Table
	var py: float = sy + 6
	_txt(Vector2(x0, py), "Pouch  %d/%d" % [g.craft.pouch_used(), g.craft.POUCHMAX], 15, C_GOLD)
	var k2 := 0
	for id in p.mats:
		var m: Dictionary = g.craft.MATI[id]
		var mr := Rect2(x0 + (k2 % 12) * 32, py + 8 + (k2 / 12) * 32, 28, 28)
		UIKit.well(self, mr, 0.95); draw_texture_rect(g.craft.icon_tex(m), mr.grow(-2), false); draw_rect(mr, _rc(m.rar), false, 1.5)
		_txt(mr.end - Vector2(14, 2), str(p.mats[id]), 10, Color.WHITE)
		if mr.has_point(UIKit.unscale(self, get_local_mouse_position())): _txt(Vector2(x0, py + 82), "%s (%s %s)" % [m.n, DB.RN[mini(m.rar, 9)], m.role], 12, _rc(m.rar))
		k2 += 1
		if k2 >= 24: break
	if p.mats.is_empty(): _txt(Vector2(x0, py + 22), "Empty. Materials drop from monsters and chests.", 12, Color("#8a8494"))
	# pack
	var bx := x0 + 450.0; var by := y0 + 30
	var bc := 40.0; var cols := 9
	_txt(Vector2(bx, by), "Pack  %d/%d" % [p.bag.size(), p.BAGMAX], 17, C_GOLD)
	var rows: int = 6 if not g.inv_vault else 4
	for k in mini(p.BAGMAX, cols * rows) if not g.inv_vault else cols * rows:
		_slot("bag", k, Rect2(bx + (k % cols) * (bc + 4), by + 12 + (k / cols) * (bc + 4), bc, bc))
	if p.bag.size() > cols * rows and g.inv_vault:
		_txt(Vector2(bx, by + 24 + rows * (bc + 4)), "+%d more in your pack" % (p.bag.size() - cols * rows), 12, Color("#8a8494"))
	# vault
	if g.inv_vault:
		var vy := by + 48 + rows * (bc + 4)
		_txt(Vector2(bx, vy), "The Vault  %d/%d  · safe even when you die" % [g.vault.size(), g.VAULTMAX], 17, Color("#9fd8ff"))
		for k in g.VAULTMAX:
			_slot("vault", k, Rect2(bx + (k % 10) * (bc - 6 + 4), vy + 12 + (k / 10) * (bc - 6 + 4), bc - 6, bc - 6))   # no wider than the pack: the details stand to the right
	# details of the hovered (or held) item
	var show = hover if hover != null and _item_at(hover.src, hover.i) != null else held
	var dx := maxf(R.end.x - 300, bx + cols * (bc + 4) + 20); var dy := y0 + 34   # right of the slots, even on a narrow screen
	UIKit.panel(self, Rect2(dx - 12, dy - 20, DETAIL_STRIP, R.size.y - 100), "inset", false, 0.7)   # the detail strip: a sunken well
	if show != null:
		var it = _item_at(show.src, show.i)
		if it != null: _details(it, dx, dy)
	UIKit.shrink_end(self, under)
	if held != null:
		var it2 = _item_at(held.src, held.i)
		if it2 != null:
			var mp := get_local_mouse_position()
			var hr := Rect2(mp - Vector2(22, 22), Vector2(44, 44))
			draw_rect(hr, Color(0, 0, 0, 0.6)); _icon(it2, hr); draw_rect(hr, _rc(it2.rar), false, 2.0)
	if msg_t > 0.0: _txt(Vector2(R.get_center().x, R.end.y - 18), msg, 16, Color("#ffcf8a"), true)


const DETAIL_STRIP := 296.0   # the detail strip's width; its text starts 12 in from its left edge
const DETAIL_W := DETAIL_STRIP - 28.0   # the width item details wrap to: 12 in on the left, 16 clear on the right

func _details(it: Dictionary, x: float, y: float) -> void:
	var p = g.player
	_txt(Vector2(x, y), DB.full_name(it), 17, _rc(it.rar)); y += 20
	var kind: String = {"atk": "Weapon", "arm": "Armor", "trk": "Trinket", "shd": "Gemstone"}[it.cat]
	_txt(Vector2(x, y), "%s %s" % [DB.RN[mini(it.rar, DB.RN.size() - 1)], kind], 13, Color("#a8a2b4")); y += 22
	_dx = x; _dy = y
	var line := Callable(self, "_line")
	if it.has("myth") or it.has("sb"): line.call(Blades.desc(it) if it.has("sb") else str(it.get("desc", "")), Color("#40f0ff"))   # Mythical items (Part 45)
	match it.cat:
		"atk":
			line.call("%s · %d damage · %.2fs" % [ItemArt.kind_name(it), roundi(p.w_dmg(it)), p.w_cd(it)])
			for el in it.elems: line.call(DB.EL[el].n + ": " + DB.EL[el].d, Color(DB.EL[el].c))
			for t in it.traits: line.call(DB.IT.TR[t], Color("#cfc0a0"))
			var M := DB.mod_of(it)
			if not M.is_empty():
				var bits: Array = []
				for k in ["dmg", "spd", "area", "crit"]:
					if M.has(k): bits.append("%+d%% %s" % [roundi(float(M[k]) * 100), {"dmg": "damage", "spd": "attack speed", "area": "area", "crit": "crit"}[k]])
				line.call(M.n + ": " + ", ".join(bits), Color("#7de07d") if not M.n in ["Broken", "Dull", "Clumsy"] else Color("#ff7070"))
			if it.get("crafted", false): line.call("Crafted%s" % (" wand" if it.get("wand", false) else ""), Color("#e8c070"))
			for fl in ["homing", "bounce", "split", "orbit"]:
				if it.get(fl, false) is bool and it.get(fl, false): line.call(String(g.craft.MODS[fl]), Color("#cfc0a0"))
			var CS: Dictionary = it.get("cs", {})
			for ck in CS:
				if ck in g.craft.CSTAT and float(CS[ck]) > 0.0: line.call("+%.1f%% %s" % [float(CS[ck]) * 100.0, g.craft.CSTAT[ck].n.to_lower()], Color(g.craft.CSTAT[ck].c))
			for k in it.ench: line.call("Enchant: " + DB.FXD[k].n + " (" + DB.FXD[k].d + ")", Color(DB.FXD[k].c))
			if Wands.is_wand(it):
				line.call("Spells %d/%d · hold it and press 1 to %d" % [it.sock.size(), Wands.slots(it), Wands.slots(it)], Color("#c890ff"))
				for k2 in it.sock.size(): line.call("  %d: %s (%s)" % [k2 + 1, Wands.spell_of(it.sock[k2])[0], it.sock[k2].name], Color(Wands.RGEM[it.sock[k2].sk][1]))
		"arm", "trk":
			var B: Dictionary = DB.IT.ARMS if it.cat == "arm" else DB.IT.TRKS
			for k in it.s:
				var v: float = it.s[k]
				line.call(("%+d%% " % roundi(v * 100) if k in p.PCT else "%+.1f " % v) + p.STAT_NAMES[k])
			var ab: String = B[it.bases[0]].get("ab", "")
			if ab != "": line.call("Ability: " + DB.IT.ABIL[ab].n, Color("#c9a3ff"))
			if DB.IT.TPR.has(it.bases[0]):
				var tp: Array = DB.IT.TPR[it.bases[0]]
				line.call("%d%% chance per hit: %s" % [roundi(float(tp[1]) * (1.0 + it.rar * 0.25) * 100), DB.PROC[tp[0]].n], Color(DB.PROC[tp[0]].c))
			var M2 := DB.mod_of(it)
			if not M2.is_empty(): line.call("%s: %+d%% to all stats" % [M2.n, roundi(float(M2.p) * 100)], Color("#7de07d") if float(M2.p) > 0 else Color("#ff7070"))
		"shd":
			var sp: Array = Wands.spell_of(it)
			line.call("Teaches %s when set into a wand" % sp[0], Color(Wands.RGEM.get(it.sk, ["", "#c890ff"])[1]))
			line.call("%s · %d mana · %.1f s between casts" % ["heals you" if sp[1] == "heal" else "%s, %d%% of the wand's damage" % [DB.PATS[sp[1]].n, roundi(float(sp[3]) * (1.0 + it.rar * 0.25) * 100)], roundi(Wands.mana_cost(g, it)), float(sp[5])], Color("#c9c4d4"))
			line.call("Set it at the magic anvil in the Wand Shop (Aldmoor).", Color("#a8a2b4"))
	if it.has("forged") and it.has("durMax"):
		line.call("Forged · %s · durability %d/%d%s" % [it.forged.get("grade", ""), roundi(float(it.dur)), int(it.durMax), " · BROKEN: half strength until repaired at the forge" if float(it.dur) <= 0.0 else ""], Color("#ff9a5a") if float(it.dur) <= 0.0 else Color("#d8a870"))
	_dy += 6
	var tr := DB.tribe_of(it)
	if it.cat != "shd": line.call("Tribe: " + DB.IT.TRIBES[tr].n + " · " + DB.IT.TRIBES[tr].d, Color(DB.IT.TRIBES[tr].c))


func _line(t: String, c := Color("#e8e2cf")) -> void:
	for ln in UIKit.wrap_lines(t, DETAIL_W, 13): _txt(Vector2(_dx, _dy), ln, 13, c); _dy += 18
