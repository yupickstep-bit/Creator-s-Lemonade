extends Control
## The title screen (port of titleHTML): pick one of 5 saves to continue, start a new game in an empty
## one, delete one (asks twice), import saves from the old Electron build, or quit.

var g
var font: Font
var buttons: Array = []     # {"rect", "act", "n"}
var hover := -1
var confirm := 0            # the slot waiting for a second click on Delete
var msg := ""
var picking := false        # the character list is open
var del_confirm := -1       # the character waiting for a second click on Delete


func _ready() -> void:
	font = ThemeDB.fallback_font


func open() -> void:
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	confirm = 0


func close() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_dt: float) -> void:
	if visible: queue_redraw()


func _txt(p: Vector2, s: String, size: int, c: Color, center := false) -> void:
	if center: p.x -= font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, 0.85))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


func _button(r: Rect2, label: String, act: String, n := 0, hot := false) -> void:
	var i := buttons.size()
	buttons.append({"rect": r, "act": act, "n": n})
	var base := Color("#6a4a12") if hot else Color("#2a2230")
	draw_rect(r, base.lightened(0.15) if hover == i else base)
	draw_rect(r, Color("#f6cf4e") if hot else Color("#5a4f66"), false, 1.5)
	_txt(r.get_center() + Vector2(0, 6), label, 16, Color.WHITE, true)


func _draw() -> void:
	if not visible: return
	buttons = []
	var V := size
	draw_rect(Rect2(Vector2.ZERO, V), Color(0, 0, 0, 0.45))
	_txt(Vector2(V.x / 2, 120), "Creator's", 56, Color("#f6cf4e"), true)
	_txt(Vector2(V.x / 2, 180), "Lemonade", 56, Color("#f6cf4e"), true)
	_txt(Vector2(V.x / 2, 218), "Into the Forgeborn Depths · Choose a save", 17, Color("#e8e2cf"), true)
	if g.lounge.visible: return
	if picking: _draw_chars(V); return
	# who are you playing as?
	var c := Chars.me()
	var who := "Playing as %s · age %d%s%s" % [c.name, floori(float(c.age)), " · Hardcore" if c.hard else "", " · fallen" if c.dead else ""]
	var ww := font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	_txt(Vector2(V.x / 2 - 90 - ww / 2, 250), who, 17, Color("#ffcf6a"))
	_button(Rect2(V.x / 2 - 80 + ww / 2, 230, 170, 30), "Characters (%d/%d)" % [Chars.list.size(), Chars.MAX], "chars")
	var w := 660.0; var x0 := V.x / 2 - w / 2; var y := 268.0
	for n in range(1, Saves.NSLOT + 1):
		var r := Rect2(x0, y, w, 58)
		draw_rect(r, Color(0.05, 0.04, 0.07, 0.88)); draw_rect(r, Color("#3a3046"), false, 1.0)
		var has: bool = Saves.load_run(n) != null
		_txt(Vector2(x0 + 18, y + 26), "Save %d" % n, 18, Color("#f6cf4e"))
		_txt(Vector2(x0 + 18, y + 47), Saves.describe(n), 14, Color("#c9c4d4") if has else Color("#7a7484"))
		if c.dead: pass
		elif has:
			_button(Rect2(x0 + w - 236, y + 12, 118, 34), "Continue", "cont", n, true)
			_button(Rect2(x0 + w - 108, y + 12, 96, 34), "Sure?" if confirm == n else "Delete", "del", n)
		else:
			_button(Rect2(x0 + w - 150, y + 12, 138, 34), "New game", "new", n, true)
		y += 66
	y += 10
	var bx := V.x / 2 - 160
	if FileAccess.file_exists("user://import.json"):
		_button(Rect2(bx - 170, y, 220, 38), "Import old saves", "import")
		_button(Rect2(bx + 70, y, 160, 38), "Settings", "settings")
		_button(Rect2(bx + 250, y, 160, 38), "Quit", "quit")
	else:
		_button(Rect2(bx - 20, y, 160, 38), "Settings", "settings")
		_button(Rect2(bx + 160, y, 160, 38), "Quit", "quit")
	if msg != "": _txt(Vector2(V.x / 2, y + 70), msg, 16, Color("#9fe4ff"), true)
	_txt(Vector2(V.x / 2, V.y - 24), "Old Electron saves: run tools/export_electron_save.js, then press Import here.", 13, Color(1, 1, 1, 0.4), true)


## your characters: play one, delete one (asks twice), or make a new one in Lefisha's Lounge
func _draw_chars(V: Vector2) -> void:
	var w := 640.0; var x0 := V.x / 2 - w / 2; var y := 250.0
	_txt(Vector2(V.x / 2, y + 6), "Your characters", 26, Color("#ffcf6a"), true)
	_txt(Vector2(V.x / 2, y + 30), "Up to five. Each has their own saves in every world; you play one at a time.", 14, Color("#c9c4d4"), true)
	y += 44
	for c in Chars.list:
		var r := Rect2(x0, y, w, 52)
		draw_rect(r, Color(0.05, 0.04, 0.07, 0.9)); draw_rect(r, Color("#ffcf6a") if int(c.id) == Chars.cur else Color("#3a3046"), false, 1.5)
		_txt(Vector2(x0 + 16, y + 24), c.name, 18, Color("#8a7a6a") if c.dead else Color("#ffcf6a"))
		var sub: String = ("fallen " + str(c.get("diedWhere", ""))) if c.dead else ("%s · age %d" % [Chars.STAGE[Chars.stage(float(c.age))], floori(float(c.age))])
		if c.hard: sub += " · Hardcore"
		if c.get("legacy", false): sub += " · your original knight"
		_txt(Vector2(x0 + 16, y + 44), sub, 13, Color("#a8a2b4"))
		if not c.dead: _button(Rect2(x0 + w - 230, y + 9, 100, 34), "Play", "play", int(c.id), true)
		_button(Rect2(x0 + w - 122, y + 9, 110, 34), "Sure?" if del_confirm == int(c.id) else "Delete", "cdel", int(c.id))
		y += 58
	if Chars.list.size() < Chars.MAX:
		_button(Rect2(x0, y + 6, w, 40), "+ Make a new character in Lefisha's Lounge", "lounge", 0, true); y += 50
	_button(Rect2(x0, y + 6, w, 36), "Back", "back")


## a controller: the D-pad moves between the buttons, A presses the one picked
func pad_move(d: int) -> void:
	if buttons.is_empty(): return
	hover = (maxi(hover, 0) + d + buttons.size()) % buttons.size() if hover >= 0 else 0


func pad_press() -> void:
	if g.settings_ui.busy(): return
	if hover < 0 or hover >= buttons.size(): hover = 0; return
	_act(buttons[hover].act, buttons[hover].n)


func _gui_input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventMouseMotion:
		hover = -1
		for i in buttons.size():
			if buttons[i].rect.has_point(e.position): hover = i
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for b in buttons:
			if b.rect.has_point(e.position): _act(b.act, b.n); accept_event(); return
		confirm = 0


func _act(act: String, n: int) -> void:
	match act:
		"cont": confirm = 0; g.continue_game(n)
		"new":
			confirm = 0
			# a brand-new player (only the original knight, never chosen) makes their character first
			var c := Chars.me()
			if Chars.list.size() == 1 and c.get("legacy", false) and not c.get("chosen", false):
				msg = "First, make your character."
				g.lounge.open(func(made): if made: g.new_game(n); g.town.go_inside("castle"); g.cine.play())
			else: g.new_game(n); g.town.go_inside("castle"); g.cine.play()   # a new game starts inside the castle (Part 43)   # a new world: the opening cutscene (Part 42)
		"chars": picking = true; del_confirm = -1
		"back": picking = false
		"lounge": picking = false; g.lounge.open(func(made): if made: msg = "Now choose a world for %s: they have their own saves in every one." % Chars.me().name)
		"play": Chars.pick(n); picking = false
		"cdel":
			if del_confirm == n:
				Chars.remove(n); del_confirm = -1
			else: del_confirm = n
		"del":
			if confirm == n:
				Saves.delete_slot(n); confirm = 0; msg = "Save %d deleted." % n
			else:
				confirm = n
		"import": msg = Saves.import_electron(); g.reload_meta()
		"settings": g.settings_ui.open_settings(true)
		"quit": get_tree().quit()
