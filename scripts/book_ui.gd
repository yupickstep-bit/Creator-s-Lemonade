extends Control
## The book (J): the Adventurers' Guild (at a Guild Master), the Journal, Achievements and the Bestiary
## (port of guildUI, journalUI, achUI and beastsUI).

const AIDESC := {"chase": "chases you down", "hop": "hops toward you", "swoop": "swoops in from the air", "skitter": "skitters fast and erratically",
	"scurry": "scurries in quick bursts", "juke": "jukes side to side", "hover": "hovers and keeps its distance", "kite": "keeps away and shoots",
	"creep": "creeps slowly", "charger": "charges in straight lines", "brute": "lumbers forward and smashes", "phase": "fades in and out",
	"turret": "stays put and shoots", "roll": "rolls at you", "burrow": "burrows and pops up", "leap": "leaps at you"}

var g
var font: Font
var tab := "journal"
var at_guild := false     # opened at a Guild Master: you can take and turn in quests
var buttons: Array = []
var hover := -1
var msg := ""
var scroll := 0.0
var bsel := -1
var _h := 0.0


func _ready() -> void:
	font = ThemeDB.fallback_font
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func open(t: String, guild := false) -> void:
	tab = t; at_guild = guild; msg = ""; scroll = 0.0
	visible = true; mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	visible = false; mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	g.save_now()


func _process(_dt: float) -> void:
	if visible: queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_ESCAPE, KEY_J, KEY_E, KEY_G]:
		close(); get_viewport().set_input_as_handled()


func _txt(p: Vector2, s: String, size: int, c: Color, center := false) -> void:
	if center: p.x -= font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.8))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


func _wrap(p: Vector2, s: String, w: float, size: int, c: Color) -> float:
	var line := ""
	for word in s.split(" "):
		var t := word if line == "" else line + " " + word
		if font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w and line != "":
			_txt(p, line, size, c); p.y += size + 4; line = word
		else: line = t
	if line != "": _txt(p, line, size, c); p.y += size + 4
	return p.y


func _btn(r: Rect2, label: String, act: String, arg = null, on := true, hot := false) -> void:
	var i := buttons.size()
	buttons.append({"rect": r, "act": act, "arg": arg, "on": on})
	var base := (Color("#6a4a12") if hot else Color("#2a2230")) if on else Color("#1a1620")
	draw_rect(r, base.lightened(0.15) if hover == i and on else base)
	draw_rect(r, (Color("#f6cf4e") if hot else Color("#5a4f66")) if on else Color("#2e2836"), false, 1.5)
	if label != "": _txt(r.get_center() + Vector2(0, 5), label, 13, Color.WHITE if on else Color("#6a6474"), true)


func _draw() -> void:
	if not visible: return
	buttons = []
	var V := size
	draw_rect(Rect2(Vector2.ZERO, V), Color(0, 0, 0, 0.5))
	var R := Rect2(30, 30, V.x - 60, V.y - 60)
	draw_rect(R, Color(0.03, 0.02, 0.05, 0.99)); draw_rect(R, Color("#f6cf4e"), false, 1.5)
	var x := R.position.x + 20; var y := R.position.y + 20
	var tabs := [["guild", "Adventurers' Guild"], ["journal", "Journal"], ["ach", "Achievements"], ["beasts", "Bestiary"], ["gates", "Gates"]]
	var tw: float = minf(190.0, (R.size.x - 240.0) / tabs.size())   # five tabs still leave room for your coins on a narrow screen
	for i in tabs.size(): _btn(Rect2(x + i * tw, y, tw - 8.0, 30), tabs[i][1], "tab", tabs[i][0], true, tab == tabs[i][0])
	_txt(Vector2(R.end.x - 200, y + 20), "%d coins" % g.player.coins, 15, Color("#f6cf4e"))
	y += 50
	var clip := Rect2(R.position.x, y - 10, R.size.x, R.end.y - y - 20)
	match tab:
		"guild": _draw_guild(x, y, R)
		"journal": _draw_journal(x, y - scroll, R, clip)
		"ach": _draw_ach(x, y - scroll, R, clip)
		"beasts": _draw_beasts(x, y, R)
		"gates": _h = g.gates.draw_list(self, x, y - scroll, R, clip)
	if msg != "": _txt(Vector2(R.get_center().x, R.end.y - 12), msg, 15, Color("#ffcf8a"), true)
	_txt(Vector2(R.position.x + 20, R.end.y - 12), "J or Esc to close · wheel scrolls", 12, Color(1, 1, 1, 0.4))


func _draw_guild(x: float, y: float, R: Rect2) -> void:
	var Q = g.quests
	var G: Dictionary = Q.gd(); var r: int = Q.rank()
	draw_rect(Rect2(x, y, 60, 60), Color(0, 0, 0, 0.4))
	_txt(Vector2(x + 30, y + 46), Q.GR[r], 44, Color(Q.GRC[r]), true)
	_txt(Vector2(x + 76, y + 18), "Rank %s · %d guild points · %d quests done" % [Q.GR[r], G.pts, G.get("done", 0)], 16, Color.WHITE)
	var nx: int = Q.GRP[r + 1] if r < 6 else 0
	draw_rect(Rect2(x + 76, y + 28, 400, 8), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(x + 76, y + 28, 400 * (clamp(float(G.pts - Q.GRP[r]) / max(1, nx - Q.GRP[r]), 0.0, 1.0) if r < 6 else 1.0), 8), Color(Q.GRC[r]))
	_txt(Vector2(x + 76, y + 54), ("%d points to rank %s" % [nx - G.pts, Q.GR[r + 1]] if r < 6 else "The highest rank. Bards sing about you.") + " · Rank perks: +%d%% damage, +%d%% coin gain" % [r * 3, r * 5], 13, Color("#a8a2b4"))
	y += 80
	_txt(Vector2(x, y + 14), "Your quests  %d/3" % G.q.size(), 17, Color("#f6cf4e")); y += 22
	if G.q.is_empty(): _txt(Vector2(x, y + 14), "None yet. Take one from the board at a Guild Master.", 13, Color("#8a8494")); y += 22
	for i in G.q.size(): y = _qrow(G.q[i], i, "a", x, y, R)
	y += 10
	if not at_guild:
		_txt(Vector2(x, y + 14), "The quest board is at every Guild Master: in Aldmoor's plaza and in each kingdom.", 13, Color("#a8a2b4")); return
	_txt(Vector2(x, y + 14), "Quest board · new quests every 15 minutes", 17, Color("#f6cf4e"))
	_btn(Rect2(x + 420, y - 4, 220, 26), "Refresh now (%d coins)" % Q.refresh_cost(), "refresh", null, g.player.coins >= Q.refresh_cost())
	_btn(Rect2(x + 650, y - 4, 200, 26), "Hire a companion", "hire", null, true, true)
	y += 28
	var B: Array = Q.board()
	for i in B.size(): y = _qrow(B[i], i, "b", x, y, R)


func _qrow(q: Dictionary, i: int, act: String, x: float, y: float, R: Rect2) -> float:
	var Q = g.quests
	var w := R.size.x - 60
	draw_rect(Rect2(x, y, w, 44), Color(1, 1, 1, 0.04))
	_txt(Vector2(x + 18, y + 31), Q.GR[q.r], 22, Color(Q.GRC[q.r]), true)
	_txt(Vector2(x + 40, y + 18), "%s: %s" % [Q.GQT[q.t], q.txt], 14, Color.WHITE)
	var sub := "%d coins · %d guild points%s" % [q.coins, q.pts, (" · a %s item" % DB.RN[q.item]) if int(q.item) >= 0 else ""]
	if act == "a": sub += " · progress %d/%d" % [mini(q.have, q.n), q.n] if q.t != "gather" else " · you have %d" % g.player.mats.get(q.mat, 0)
	_txt(Vector2(x + 40, y + 36), sub, 12, Color("#a8a2b4"))
	var br := Rect2(x + w - 120, y + 8, 110, 28)
	if act == "b": _btn(br, ("Rank " + Q.GR[q.r]) if q.r > Q.rank() + 1 else "Accept", "accept", i, Q.gd().q.size() < 3 and q.r <= Q.rank() + 1, true)
	elif at_guild and (q.have >= q.n or (q.t == "gather" and g.player.mats.get(q.mat, 0) >= q.n)): _btn(br, "Turn in", "turnin", i, true, true)
	else: _btn(br, "Drop", "drop", i)
	return y + 50


func _draw_journal(x: float, y: float, R: Rect2, clip: Rect2) -> void:
	var Q = g.quests
	var J: Dictionary = Q.jr()
	var cats := {}
	for id in Q.JR:
		if not cats.has(Q.JR[id][0]): cats[Q.JR[id][0]] = []
		cats[Q.JR[id][0]].append(id)
	var got: int = J.keys().filter(func(k): return Q.JR.has(k)).size()
	var y0 := y
	if y > clip.position.y: _txt(Vector2(x, y + 10), "Journal · %d of %d entries" % [got, Q.JR.size()], 18, Color("#f6cf4e"))
	y += 24
	if y > clip.position.y: y = _wrap(Vector2(x, y + 12), "What you have seen and learned. Explore the lands, visit the kingdoms, open ruin chests for torn pages, and face what lives on the Shattered Plains.", R.size.x - 60, 13, Color("#a8a2b4"))
	else: y += 34
	for c in cats:
		var ids: Array = cats[c]
		y += 10
		if y > clip.position.y and y < clip.end.y: _txt(Vector2(x, y + 12), "%s  %d/%d" % [c, ids.filter(func(i): return J.has(i)).size(), ids.size()], 16, Color("#e8c070"))
		y += 22
		for id in ids:
			if not J.has(id): continue
			if y > clip.position.y and y < clip.end.y - 30:
				_txt(Vector2(x + 10, y + 12), Q.JR[id][1], 14, Color("#f6cf4e"))
				y = _wrap(Vector2(x + 10, y + 30), Q.JR[id][2], R.size.x - 80, 13, Color("#d8d0c0")) + 4
			else: y += 50
		var miss: int = ids.filter(func(i): return not J.has(i)).size()
		if miss > 0:
			if y > clip.position.y and y < clip.end.y: _txt(Vector2(x + 10, y + 12), "%d more to discover" % miss, 12, Color("#8a8494"))
			y += 20
	_h = y - y0


func _draw_ach(x: float, y: float, R: Rect2, clip: Rect2) -> void:
	var Q = g.quests
	var A: Dictionary = Q.ach()
	var y0 := y
	if y > clip.position.y: _txt(Vector2(x, y + 10), "Achievements · %d of %d" % [A.size(), Q.ACH.size()], 18, Color("#f6cf4e"))
	y += 28
	for a in Q.ACH:
		var done := A.has(a[0])
		if y > clip.position.y and y < clip.end.y - 30:
			draw_rect(Rect2(x, y, R.size.x - 60, 36), Color(0.3, 0.6, 0.3, 0.15) if done else Color(1, 1, 1, 0.04))
			_txt(Vector2(x + 10, y + 16), a[1], 15, Color("#7de07d") if done else Color("#c9c4d4"))
			_txt(Vector2(x + 10, y + 32), a[2], 12, Color("#a8a2b4"))
			var have: int = int(g.life.get(a[3], 0))
			_txt(Vector2(R.end.x - 220, y + 24), "done" if done else "%d / %d" % [mini(have, a[4]), a[4]], 14, Color("#7de07d") if done else Color("#8a8494"))
		y += 40
	_h = y - y0


func _draw_beasts(x: float, y: float, R: Rect2) -> void:
	var M: Array = DB.MONS
	var cx: Dictionary = g.codex
	_txt(Vector2(x, y + 10), "Bestiary · %d of %d found" % [cx.size(), M.size()], 18, Color("#f6cf4e"))
	y += 24
	var cs := 40.0; var cols := maxi(4, int((R.size.x * 0.55) / (cs + 4)))
	var y0 := y - scroll
	for i in M.size():
		var m: Dictionary = M[i]
		var r := Rect2(x + (i % cols) * (cs + 4), y0 + (i / cols) * (cs + 4), cs, cs)
		if r.position.y < y - 4 or r.end.y > R.end.y - 24: continue
		var known: bool = cx.has(int(m.no))
		draw_rect(r, Color(0.09, 0.07, 0.06, 0.95))
		draw_texture_rect(Tex.monster(m), r.grow(-3), false, Color.WHITE if known else Color(0, 0, 0, 0.5))
		draw_rect(r, Color("#f6cf4e") if bsel == i else Color(1, 1, 1, 0.15), false, 2.0 if bsel == i else 1.0)
		buttons.append({"rect": r, "act": "beast", "arg": i, "on": true})
	_h = (M.size() / cols + 1) * (cs + 4)
	# the chosen creature
	var dx := x + cols * (cs + 4) + 20; var dy := y + 10
	if bsel < 0: _txt(Vector2(dx, dy + 10), "Pick a creature.", 14, Color("#8a8494")); return
	var b: Dictionary = M[bsel]
	if not cx.has(int(b.no)):
		_txt(Vector2(dx, dy + 10), "Unknown #%d" % b.no, 18, Color("#8a8494"))
		_txt(Vector2(dx, dy + 34), "You haven't met this one yet.", 13, Color("#8a8494")); return
	draw_texture_rect(Tex.monster(b), Rect2(dx, dy, 128, 128), false)
	dy += 150
	_txt(Vector2(dx, dy), "#%d %s" % [b.no, b.name], 18, Color("#f6cf4e")); dy += 22
	_txt(Vector2(dx, dy), "A boss of the Depths" if b.get("boss", false) else "Appears from floor %d of the Depths" % b.get("minF", 1), 13, Color("#a8a2b4")); dy += 24
	var ai: Array = DB.AI.get(b.body, ["chase", 2.0])
	for line in ["Moves: " + String(AIDESC.get(ai[0], ai[0])), "%d base health" % roundi(float(b.hp)), ("Element: " + DB.EL[b.el].n) if b.get("el", "") != "" and DB.EL.has(b.el) else "No element",
			"Elder: tougher, and drops its gear more often" if b.get("elder", false) else "", "Kit: " + ", ".join(DB.KIT.get(b.body, [b.get("shot", "single")]))]:
		if line != "": dy = _wrap(Vector2(dx, dy), "• " + line, R.end.x - dx - 20, 13, Color("#d8d0c0"))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		hover = -1
		for i in buttons.size():
			if buttons[i].rect.has_point(e.position): hover = i
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			scroll = clamp(scroll + (60.0 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -60.0), 0.0, max(0.0, _h - 400.0)); accept_event(); return
		if e.button_index == MOUSE_BUTTON_LEFT:
			for b in buttons:
				if b.rect.has_point(e.position) and b.on: act(b.act, b.arg); accept_event(); return


func act(a: String, arg) -> void:
	var Q = g.quests
	match a:
		"tab": tab = arg; scroll = 0.0
		"beast": bsel = arg
		"accept": msg = Q.accept(arg)
		"drop": msg = Q.drop(arg)
		"turnin": msg = Q.turn_in(arg)
		"hire": close(); g.stations.open("hire"); return
		"refresh":
			if g.player.coins < Q.refresh_cost(): return
			g.player.coins -= Q.refresh_cost(); Q.board(true); msg = "The Guild Master pins up fresh quests."
