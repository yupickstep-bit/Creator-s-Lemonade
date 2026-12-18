extends Control
## A ruler's audience (port of rulerUI, realmCard, realmList, rulerClick and dipUI): pledge your sword,
## donate, take and claim royal tasks, see how the five kingdoms grow, and follow their friendships,
## grudges, wars and news.

var g
var font: Font
var realm := ""
var buttons: Array = []
var hover := -1
var msg := ""


func _ready() -> void:
	font = ThemeDB.fallback_font
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func open(id: String) -> void:
	realm = id; msg = ""
	Realms.tick(g)
	visible = true; mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	visible = false; mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	g.save_now()


func _process(_dt: float) -> void:
	if visible: queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_ESCAPE, KEY_E, KEY_G]:
		close(); get_viewport().set_input_as_handled()


func _txt(p: Vector2, s: String, size: int, c: Color, center := false) -> void:
	if center: p.x -= font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.8))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


func _btn(r: Rect2, label: String, act: String, on := true, hot := false) -> void:
	var i := buttons.size()
	buttons.append({"rect": r, "act": act, "on": on})
	var base := (Color("#6a4a12") if hot else Color("#2a2230")) if on else Color("#1a1620")
	draw_rect(r, base.lightened(0.15) if hover == i and on else base)
	draw_rect(r, (Color("#f6cf4e") if hot else Color("#5a4f66")) if on else Color("#2e2836"), false, 1.5)
	_txt(r.get_center() + Vector2(0, 5), label, 13, Color.WHITE if on else Color("#6a6474"), true)


func donate_amount() -> int:
	return mini(g.player.coins, max(100, roundi(g.player.coins * 0.1)))


func _wrap(p: Vector2, s: String, w: float, size: int, c: Color) -> float:
	var line := ""
	for word in s.split(" "):
		var t := word if line == "" else line + " " + word
		if font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w and line != "":
			_txt(p, line, size, c); p.y += size + 4; line = word
		else: line = t
	if line != "": _txt(p, line, size, c); p.y += size + 4
	return p.y


func _draw() -> void:
	if not visible: return
	buttons = []
	var V := size
	draw_rect(Rect2(Vector2.ZERO, V), Color(0, 0, 0, 0.5))
	var R := Rect2(30, 30, V.x - 60, V.y - 60)
	draw_rect(R, Color(0.03, 0.02, 0.05, 0.99)); draw_rect(R, Color("#f6cf4e"), false, 1.5)
	var k: Dictionary = Realms.K[realm]
	var RD := Realms.rd(g); var D := Realms.rk(g, realm)
	var x := R.position.x + 20; var y := R.position.y + 34
	_txt(Vector2(x, y), k.ruler, 26, Color("#f6cf4e"))
	_txt(Vector2(R.end.x - 220, y), "%d coins" % g.player.coins, 16, Color("#f6cf4e"))
	y += 24
	_txt(Vector2(x, y), "Ruler of %s, in the %s." % [k.name, Wild.WNAME[k.bk]] + ("" if k.get("home", false) or not Realms.USE_LEGACY_DUNGEONS else " Their dungeon, %s, lies beyond the walls." % k.dun.n), 14, Color("#c9c4d4"))
	y += 22
	_txt(Vector2(x, y), "\"%s\"" % k.hello, 15, Color("#e8dcc0"))
	y += 30
	# this kingdom
	var pl: bool = RD.pledge == realm
	_txt(Vector2(x, y), "Kingdom of %s" % k.name, 18, Color(Realms.RCOL[realm]))
	y += 22
	_txt(Vector2(x, y), "Level %d · %s people · %s soldiers%s" % [D.l, _n(Realms.pop(D.l)), _n(Realms.army(D.l)), "  ·  your sword is pledged here" if pl else ""], 14, Color("#7aff9a") if pl else Color("#c9c4d4"))
	y += 10
	var need := Realms.rxp(D.l)
	draw_rect(Rect2(x, y, 420, 8), Color(0, 0, 0, 0.5)); draw_rect(Rect2(x, y, 420 * clamp(float(D.xp) / need, 0.0, 1.0), 8), Color("#f6cf4e"))
	y += 20
	if not pl: _btn(Rect2(x, y, 200, 30), "Move your pledge here" if RD.pledge != "" else "Pledge your sword", "pledge", true, true)
	_btn(Rect2(x + (210 if not pl else 0), y, 200, 30), "Donate %d coins" % (100 if g.player.coins < 100 else donate_amount()), "donate", g.player.coins >= 100)
	y += 46
	# the royal task
	_txt(Vector2(x, y), "Royal task", 16, Color("#f6cf4e")); y += 22
	var T: Dictionary = RD.task
	if not T.is_empty() and T.id == realm:
		var line: String = ("Slay %d monsters in the %s: %d/%d" % [T.need, Wild.WNAME[k.bk], mini(T.have, T.need), T.need]) if T.kind != "dun" else ("Clear %s and defeat %s: %s" % [k.dun.n, k.boss.name, "done" if T.get("done", false) else "not yet"])
		_txt(Vector2(x, y), line, 14, Color("#e8dcc0"))
		if T.get("done", false): _btn(Rect2(x + 520, y - 20, 140, 28), "Claim reward", "claim", true, true)
		else: _btn(Rect2(x + 520, y - 20, 140, 28), "Give up", "drop")
	elif not T.is_empty():
		_txt(Vector2(x, y), "You are already on a task for %s." % Realms.K[T.id].name, 14, Color("#a8a2b4"))
	else:
		_btn(Rect2(x, y - 18, 220, 28), "Ask for a royal task", "task")
	y += 34
	# the five kingdoms
	_txt(Vector2(x, y), "The kingdoms", 16, Color("#f6cf4e")); y += 6
	y = _wrap(Vector2(x, y + 16), "Every kingdom grows by itself, all the time, even while you are away. The one you pledge to grows faster and gets double from your tasks, donations and victories, and each of its levels after the first gives you +1% damage and +3 max health.", 560, 12, Color("#a8a2b4"))
	for id in Realms.K:
		var kk: Dictionary = Realms.K[id]
		_txt(Vector2(x, y + 12), "%s%s" % [kk.name, "  ★" if RD.pledge == id else ""], 14, Color(Realms.RCOL[id]))
		_txt(Vector2(x + 170, y + 12), kk.ruler, 13, Color("#c9c4d4"))
		_txt(Vector2(x + 400, y + 12), Wild.WNAME[kk.bk], 13, Color("#a8a2b4"))
		_txt(Vector2(x + 590, y + 12), "Lv %d" % Realms.rk(g, id).l, 14, Color.WHITE)
		y += 20
	# realm affairs, on the right
	var ax := R.position.x + R.size.x * 0.58; var ay := R.position.y + 110
	var DP := Realms.dip(g)
	_txt(Vector2(ax, ay), "Realm affairs", 18, Color("#f6cf4e")); ay += 24
	if DP.war.is_empty(): _txt(Vector2(ax, ay), "The kingdoms are at peace.", 13, Color("#a8a2b4")); ay += 20
	for kk2 in DP.war:
		var ab: PackedStringArray = kk2.split("|"); var W: Dictionary = DP.war[kk2]
		ay = _wrap(Vector2(ax, ay), "War: %s vs %s, because %s. Score %d–%d." % [Realms.K[ab[0]].name, Realms.K[ab[1]].name, W.why, int(W.sc.get(ab[0], 0)), int(W.sc.get(ab[1], 0))], R.end.x - ax - 20, 13, Color("#ff6a5a"))
	var ids: Array = Realms.K.keys()
	var cw := 64.0
	ay += 8
	for i in ids.size():
		_txt(Vector2(ax + 90 + i * cw, ay), String(Realms.K[ids[i]].name).substr(0, 6), 12, Color(Realms.RCOL[ids[i]]))
	ay += 18
	for a in ids:
		_txt(Vector2(ax, ay), String(Realms.K[a].name).substr(0, 10), 12, Color(Realms.RCOL[a]))
		for j in ids.size():
			var b: String = ids[j]
			if a == b: _txt(Vector2(ax + 90 + j * cw, ay), "·", 12, Color("#6a6474")); continue
			var key := Realms.pk(a, b); var v := float(DP.rel.get(key, 0.0))
			var col := Color("#7aff9a") if v >= 50 else (Color("#c8f0a0") if v >= 15 else (Color("#d8cfbf") if v > -15 else (Color("#ffb070") if v > -50 else Color("#ff5a5a"))))
			_txt(Vector2(ax + 90 + j * cw, ay), "WAR" if DP.war.has(key) else str(roundi(v)), 12, Color("#ff3a2a") if DP.war.has(key) else col)
		ay += 17
	ay += 12
	_txt(Vector2(ax, ay), "News", 14, Color("#f6cf4e")); ay += 18
	for i in mini(10, DP.log.size()):
		ay = _wrap(Vector2(ax, ay), "• " + String(DP.log[i]), R.end.x - ax - 20, 12, Color("#c9c4d4"))
		if ay > R.end.y - 40: break
	if DP.log.is_empty(): _txt(Vector2(ax, ay), "Nothing yet.", 12, Color("#8a8494"))
	if msg != "": _txt(Vector2(R.get_center().x, R.end.y - 14), msg, 15, Color("#ffcf8a"), true)
	_txt(Vector2(R.position.x + 20, R.end.y - 14), "Esc to leave", 12, Color(1, 1, 1, 0.4))


func _n(v: int) -> String:
	var s := str(v); var o := ""
	while s.length() > 3: o = "," + s.substr(s.length() - 3) + o; s = s.substr(0, s.length() - 3)
	return s + o


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		hover = -1
		for i in buttons.size():
			if buttons[i].rect.has_point(e.position): hover = i
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for b in buttons:
			if b.rect.has_point(e.position) and b.on: act(b.act); accept_event(); return


func act(a: String) -> void:
	var k: Dictionary = Realms.K[realm]
	var RD := Realms.rd(g)
	var p = g.player
	match a:
		"pledge":
			RD.pledge = realm; Sfx.play("stairs"); msg = "You pledge your sword to %s. %s will not forget it." % [k.name, k.ruler]; p.recompute()
		"donate":
			if p.coins < 100: return
			var amt := donate_amount(); p.coins -= amt
			Realms.gain(g, realm, amt / (12.0 * g.stations.shop_f())); Sfx.play("coin"); msg = "%s thanks you for %d coins." % [k.name, amt]
		"task":
			if not RD.task.is_empty(): return
			var L: int = int(Realms.rk(g, realm).l)
			RD.task = {"id": realm, "kind": "dun", "need": 1, "have": 0} if Realms.USE_LEGACY_DUNGEONS and not k.get("home", false) and randf() < 0.4 else {"id": realm, "kind": "slay", "need": 25 + L * 5, "have": 0}
			Sfx.play("coin"); msg = "A royal task: " + ("clear %s." % k.dun.n if RD.task.kind == "dun" else "slay %d monsters in the %s." % [RD.task.need, Wild.WNAME[k.bk]])
		"drop": RD.task = {}; msg = "You give up the task."
		"claim":
			var T: Dictionary = RD.task
			if T.is_empty() or not T.get("done", false) or T.id != realm: return
			var L2: int = int(Realms.rk(g, realm).l)
			var c := roundi(120.0 * g.stations.shop_f() * (1.0 + L2 * 0.15) * (2.5 if T.kind == "dun" else 1.0))
			p.coins += c; Realms.gain(g, realm, 90 if T.kind == "dun" else 50); RD.task = {}
			Sfx.play("stairs"); msg = "Royal reward: +%d coins." % c
