extends Control
## The multiplayer menu (N) and chat line (Y) (port of mpUI and mpChat), and the chat log in the corner.

var g
var font: Font
var panel: PanelContainer
var name_in: LineEdit
var addr_in: LineEdit
var info: Label
var row: HBoxContainer
var chat_in: LineEdit
var open_ := false
var help: Label
var close_b: Button


func _ready() -> void:
	font = UIFont.body()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1a120c"); sb.border_color = Color("#6a4a2a"); sb.set_border_width_all(2)
	sb.set_content_margin_all(16)
	panel = PanelContainer.new(); panel.add_theme_stylebox_override("panel", Art.panel_box() if Art.panel_box() != null else sb)
	panel.custom_minimum_size = Vector2(540, 0)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.visible = false
	add_child(panel)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10); panel.add_child(v)
	var t := Label.new(); t.text = "Multiplayer"; t.add_theme_font_size_override("font_size", 26)
	t.add_theme_color_override("font_color", Color("#ffcf6a")); v.add_child(t)
	var nr := HBoxContainer.new(); v.add_child(nr)
	var nl := Label.new(); nl.text = "Your name:"; nr.add_child(nl)
	name_in = LineEdit.new(); name_in.max_length = 20; name_in.custom_minimum_size.x = 220; nr.add_child(name_in)
	info = Label.new(); info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; info.custom_minimum_size.x = 500
	info.add_theme_color_override("font_color", Color("#9ae8ff")); v.add_child(info)
	row = HBoxContainer.new(); row.add_theme_constant_override("separation", 8); v.add_child(row)
	help = Label.new(); help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; help.custom_minimum_size.x = 500
	help.add_theme_font_size_override("font_size", 13); help.add_theme_color_override("font_color", Color("#9a8468"))
	v.add_child(help)
	close_b = Button.new(); close_b.pressed.connect(close); v.add_child(close_b)
	chat_in = LineEdit.new(); chat_in.max_length = 140; chat_in.placeholder_text = "Say something (Enter to send, Esc to cancel)"
	chat_in.visible = false; chat_in.custom_minimum_size.x = 460
	chat_in.text_submitted.connect(_chat_sent)
	add_child(chat_in)


func busy() -> bool:
	return open_ or chat_in.visible


func open() -> void:
	open_ = true; panel.visible = true; mouse_filter = Control.MOUSE_FILTER_STOP
	name_in.text = g.net.my_name()
	help.text = "On the same Wi-Fi, use the address the host sees. Over the internet the host must forward UDP port %d on their router. Each player fights their own monsters; you see each other, chat with %s and travel together." % [Net.PORT, Final.key_name("chat")]
	close_b.text = "Close (%s)" % Final.key_name("net")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebuild()


func close() -> void:
	_keep_name()
	open_ = false; panel.visible = false; mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	g.save_now()


func _keep_name() -> void:
	if name_in.text.strip_edges() != "": g.net.set_name_to(name_in.text)


func _rebuild() -> void:
	for c in row.get_children(): c.queue_free()
	var N: Net = g.net
	addr_in = null
	if N.on():
		var names: Array = []
		for pid in N.peers:
			if N.peers[pid].name != "": names.append(N.peers[pid].name)
		info.text = ("You are hosting. " + _ips() if N.host else "Connected. ") + "Players: " + (", ".join(names) if not names.is_empty() else "nobody else yet")
		for pid in N.peers:
			var P: Dictionary = N.peers[pid]
			if P.name == "": continue
			var b := Button.new(); b.text = "Go to " + P.name
			b.pressed.connect(func():
				N.go_to({"fr": P.fr, "x": P.tx, "z": P.tz, "from": pid}); close())
			row.add_child(b)
		var lb := Button.new(); lb.text = "Leave"; lb.pressed.connect(func(): N.leave(); _rebuild()); row.add_child(lb)
	elif N.connecting():
		info.text = "Connecting..."
		var lb := Button.new(); lb.text = "Cancel"; lb.pressed.connect(func(): N.leave(true); _rebuild()); row.add_child(lb)
	else:
		info.text = "Host a game for friends, or type a host's address to join theirs."
		var hb := Button.new(); hb.text = "Host a game"
		hb.pressed.connect(func():
			_keep_name()
			if N.host_game(): _rebuild())
		row.add_child(hb)
		addr_in = LineEdit.new(); addr_in.placeholder_text = "host address, e.g. 192.168.1.20"; addr_in.custom_minimum_size.x = 240
		addr_in.text_submitted.connect(func(_t): _join())
		row.add_child(addr_in)
		var jb := Button.new(); jb.text = "Join"; jb.pressed.connect(_join); row.add_child(jb)


func _ips() -> String:
	var ips := Net.lan_ips()
	if ips.is_empty(): return "Friends join with your IP address. "
	return "Friends join with " + " or ".join(ips.map(func(i): return "%s:%d" % [i, g.net.port])) + ". "


func _join() -> void:
	_keep_name()
	if addr_in == null or addr_in.text.strip_edges() == "": g.net.say("Type the host's address first."); return
	if g.net.join(addr_in.text): close()


func chat() -> void:
	if not g.net.on(): g.say("Press {key:net} to host or join a multiplayer game first."); return
	chat_in.visible = true; chat_in.text = ""
	chat_in.position = Vector2(12, size.y - 130)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	chat_in.grab_focus()


func _chat_sent(t: String) -> void:
	g.net.chat(t)
	_chat_done()


func _chat_done() -> void:
	chat_in.visible = false; chat_in.release_focus()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo): return
	if chat_in.visible and e.physical_keycode == KEY_ESCAPE:
		_chat_done(); get_viewport().set_input_as_handled()
	elif open_ and e.physical_keycode == KEY_ESCAPE:
		close(); get_viewport().set_input_as_handled()
	elif open_ and e.physical_keycode == KEY_N and not (name_in.has_focus() or (addr_in != null and addr_in.has_focus())):
		close(); get_viewport().set_input_as_handled()


var _seen := -1.0

func _process(_dt: float) -> void:
	queue_redraw()
	if panel.visible: panel.position = ((size - panel.size) / 2.0).floor()
	if open_:   # keep the player list fresh
		var n := 0.0
		for pid in g.net.peers: n += 1.0 + (0.5 if g.net.peers[pid].name != "" else 0.0)
		n += 100.0 * int(g.net.on()) + 10.0 * int(g.net.connecting())
		if n != _seen: _seen = n; _rebuild()


func _draw() -> void:
	if g == null or g.in_title: return
	var y = size.y - 150.0 - 20.0 * (g.net.log_lines.size() - 1)
	for l in g.net.log_lines:
		var c: Color = l.col; c.a = clamp(l.life, 0.0, 1.0)
		draw_string_outline(font, Vector2(12, y), l.t, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.5, 15, 4, Color(0, 0, 0, 0.85 * c.a))
		draw_string(font, Vector2(12, y), l.t, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.5, 15, c)
		y += 20.0
