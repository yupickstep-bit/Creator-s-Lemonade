extends Control
## The pause menu (Esc) and the settings page (port of settingsUI): graphics quality, the sliders and the
## switches, reset, and the keys and controller buttons. Opens from the title screen too.

var g
var pause: PanelContainer
var setp: PanelContainer
var from_title := false
var rows := {}          # key -> {slider, label}
var checks := {}        # key -> CheckBox
var qual: OptionButton
var confirm_reset := false
var code_row: HBoxContainer
var code_box: LineEdit
var admin: PanelContainer   # the admin menu (scripts/admin.gd), opened by the code "admin"
var keys: Label
const PAUSE := [["Resume", "resume"], ["Settings", "settings"], ["Map of the lands ({key:map})", "map"], ["Multiplayer ({key:net})", "net"], ["Journal ({key:journal})", "journal"], ["Controls & save backups", "options"], ["Enter a code", "code"], ["Save & quit to title", "title"]]
const KEYS := """Keys: {key:walk} move · mouse look (arrow keys turn) · left click your main hand, right click the other · {key:jump} jump · {key:sprint} sprint (hold) · Shift roll · {key:inv} inventory · {key:use} take, open or use · {key:talk} talk · mouse wheel or 1–9 pick a hotbar slot (it goes in your right hand) · Tab swap which hand the left button swings · {key:char} character · {key:journal} journal · {key:map} map of the lands · {key:potion} potion · {key:mount} your mount · {key:build} build · {key:net} multiplayer · {key:chat} chat · F11 fullscreen · Esc pause.
Controller: left stick move (press it to sprint), right stick look (press it for your mount), RT attack, LT other hand, A jump, B roll, X potion, Y take, open or use, D-pad up talk, D-pad left and right pick a hotbar slot, D-pad down held and A, B, X or Y your powers, LB swap hands, RB map, Back inventory, Start pause. In menus the left stick moves the pointer and the D-pad goes from button to button, A clicks, X right-clicks, the right stick scrolls, B goes back."""


func _code_enter() -> void:
	var c := code_box.text.strip_edges().to_lower()
	code_row.visible = false; code_box.text = ""
	if c == "admin":
		admin.g = g; pause.visible = false; admin.open()
	else:
		g.say("Nothing happens.", Color("#a89a86"))


func _box(min_w: float) -> PanelContainer:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1a120c"); sb.border_color = Color("#6a4a2a"); sb.set_border_width_all(2); sb.set_content_margin_all(18)
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", Art.panel_box() if Art.panel_box() != null else sb)
	p.custom_minimum_size = Vector2(min_w, 0); p.visible = false
	add_child(p)
	return p


func _title(par: Control, t: String) -> void:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", Color("#ffcf6a")); par.add_child(l)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# the pause menu
	pause = _box(340)
	var pv := VBoxContainer.new(); pv.add_theme_constant_override("separation", 10); pause.add_child(pv)
	_title(pv, "Paused")
	for b in PAUSE:
		var bt := Button.new(); bt.text = Final.keys(b[0]); bt.custom_minimum_size.y = 40; bt.name = b[1]
		bt.pressed.connect(_pause_act.bind(b[1])); pv.add_child(bt)
	# the code box: only ever compared with known words, never run
	code_row = HBoxContainer.new(); code_row.visible = false; pv.add_child(code_row)
	code_box = LineEdit.new(); code_box.placeholder_text = "type a code"; code_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_box.max_length = 24; code_box.text_submitted.connect(func(_t): _code_enter()); code_row.add_child(code_box)
	var ok := Button.new(); ok.text = "Enter"; ok.pressed.connect(_code_enter); code_row.add_child(ok)
	admin = preload("res://scripts/admin.gd").new(); add_child(admin)
	# settings
	setp = _box(620)
	var outer := VBoxContainer.new(); outer.add_theme_constant_override("separation", 8); setp.add_child(outer)
	_title(outer, "Settings")
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(600, 480); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.follow_focus = true
	outer.add_child(sc)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(v)
	var ql := Label.new(); ql.text = "Graphics quality"; v.add_child(ql)
	qual = OptionButton.new()
	for q in Settings.QUALITY: qual.add_item(q[1])
	qual.item_selected.connect(func(i): set_opt("quality", Settings.QUALITY[i][0]))
	v.add_child(qual)
	for r in Settings.ROWS:
		var h := HBoxContainer.new(); v.add_child(h)
		var n := Label.new(); n.text = r[1]; n.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(n)
		var val := Label.new(); val.add_theme_color_override("font_color", Color("#ffd7a8")); h.add_child(val)
		var gap := Control.new(); gap.custom_minimum_size.x = 6; h.add_child(gap)   # clear of the scroll bar
		var s := HSlider.new(); s.min_value = r[2]; s.max_value = r[3]; s.step = r[4]; s.custom_minimum_size.y = 24
		s.value_changed.connect(func(x): set_opt(r[0], float(x)); val.text = Settings.fmt(r, x))
		v.add_child(s)
		rows[r[0]] = {"s": s, "l": val, "r": r}
	for c in Settings.CHECKS:
		var cb := CheckBox.new(); cb.text = c[1]; cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cb.toggled.connect(func(on): set_opt(c[0], on))
		v.add_child(cb); checks[c[0]] = cb
	keys = Label.new(); keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; keys.custom_minimum_size.x = 560
	keys.add_theme_font_size_override("font_size", 13); keys.add_theme_color_override("font_color", Color("#9a8468"))
	v.add_child(keys)
	var br := HBoxContainer.new(); br.add_theme_constant_override("separation", 8); outer.add_child(br)
	var rb := Button.new(); rb.text = "Reset settings"; rb.name = "reset"
	rb.pressed.connect(func():
		if confirm_reset:
			Settings.reset(); Settings.save_all(); Settings.apply(g); _fill(); confirm_reset = false; rb.text = "Reset settings"
		else:
			confirm_reset = true; rb.text = "Click again to reset")
	br.add_child(rb)
	var done := Button.new(); done.text = "Done"; done.custom_minimum_size.x = 140; done.pressed.connect(close_settings); br.add_child(done)


func busy() -> bool:
	return pause.visible or setp.visible or (admin != null and admin.visible)


func _process(_dt: float) -> void:
	for p in [pause, setp]:
		if p.visible: p.position = ((size - p.size) / 2.0).floor()
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): Settings.fit_ui(get_window())   # not while a slider is held: the page would slide from under it


func set_opt(k: String, v) -> void:
	Settings.S[k] = v
	Settings.apply(g)
	Settings.save_all()


func _fill() -> void:
	for k in rows:
		rows[k].s.set_value_no_signal(float(Settings.val(k)))
		rows[k].l.text = Settings.fmt(rows[k].r, float(Settings.val(k)))
	for k in checks: checks[k].set_pressed_no_signal(bool(Settings.val(k)))
	keys.text = Final.keys(KEYS)
	for i in Settings.QUALITY.size():
		if Settings.QUALITY[i][0] == Settings.val("quality"): qual.select(i)


# ---------------------------------------------------------------- pause

func open_pause() -> void:
	pause.visible = true; mouse_filter = Control.MOUSE_FILTER_STOP
	for b in PAUSE: (pause.find_child(b[1], true, false) as Button).text = Final.keys(b[0])   # (a key may have moved)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	g.save_now()
	(pause.find_child("resume", true, false) as Button).grab_focus()


func resume() -> void:
	pause.visible = false; setp.visible = false
	if admin != null: admin.visible = false
	if code_row != null: code_row.visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _pause_act(a: String) -> void:
	match a:
		"resume": resume()
		"settings": open_settings(false)
		"map": resume(); g.worldmap.open()
		"net": resume(); g.net_ui.open()
		"journal": resume(); g.book.open("journal")
		"options": g.final.open()
		"code": code_row.visible = true; code_box.text = ""; code_box.grab_focus()
		"title": pause.visible = false; mouse_filter = Control.MOUSE_FILTER_IGNORE; g.save_now(); g.to_title()


# ---------------------------------------------------------------- settings

func open_settings(title := false) -> void:
	from_title = title
	pause.visible = false; setp.visible = true; mouse_filter = Control.MOUSE_FILTER_STOP
	confirm_reset = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fill()
	qual.grab_focus()


func close_settings() -> void:
	setp.visible = false
	Settings.save_all()
	if from_title or g.in_title:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		open_pause()


func _input(e: InputEvent) -> void:
	if not busy(): return
	var back: bool = (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE) or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_B)
	var start: bool = e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_START
	if back or start:
		if setp.visible: close_settings()
		elif admin != null and admin.visible: admin.visible = false; open_pause()
		else: resume()
		get_viewport().set_input_as_handled()
