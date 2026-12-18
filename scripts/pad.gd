class_name Pad
extends Node
## Game controllers (port of padTick / padPlay): the left stick moves, the right stick looks, RT attacks
## with your main hand and LT with the other. The buttons press the same keys the keyboard does, so every
## screen that answers a key answers the controller too:
##   A jump (Space) · B dash (Shift), or back (Esc) in a menu · X potion (H) · Y take, open, talk (G)
##   LB swap hands (Tab) · RB map (M) · Back inventory (I) · Start pause (Esc)
## Menus made of Godot controls also move with the D-pad / left stick and press with A on their own.

const DEAD := 0.18
var g
var dev := -1
var prev := {}
var told := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_conn)


func _conn(id: int, on: bool) -> void:
	if on and dev < 0:
		dev = id
		if g != null and not g.in_title: g.say("Controller connected: %s." % Input.get_joy_name(id), Color("#9ae8ff"))
	elif not on and id == dev:
		dev = -1; prev = {}
		if g != null and g.player != null: _clear()
		if g != null and not g.in_title: g.say("Controller disconnected.", Color("#ff9a8a"))


func _clear() -> void:
	var p = g.player
	p.pad_move = Vector2.ZERO; p.pad_fire = false; p.pad_alt = false


func axis(a: JoyAxis) -> float:
	var v := Input.get_joy_axis(dev, a)
	if abs(v) < DEAD: return 0.0
	return sign(v) * (abs(v) - DEAD) / (1.0 - DEAD)


func _press(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down
		Input.parse_input_event(e)


func edge(b: JoyButton) -> bool:
	var on := Input.is_joy_button_pressed(dev, b)
	var was: bool = prev.get(b, false)
	prev[b] = on
	return on and not was


func in_menu() -> bool:
	return g.in_title or g.over or g.inv.visible or g.stations.visible or g.elev_ui.visible or g.craft.visible or g.forge_ui.visible or g.realm_ui.visible \
		or g.book.visible or g.net_ui.busy() or g.settings_ui.busy() or g.worldmap.visible


func _process(dt: float) -> void:
	if g == null or g.player == null: return
	if dev < 0:
		var pads := Input.get_connected_joypads()
		if pads.is_empty(): return
		dev = pads[0]
	var p = g.player
	var menu := in_menu()
	var eA := edge(JOY_BUTTON_A); var eB := edge(JOY_BUTTON_B); var eX := edge(JOY_BUTTON_X); var eY := edge(JOY_BUTTON_Y)
	var eLB := edge(JOY_BUTTON_LEFT_SHOULDER); var eRB := edge(JOY_BUTTON_RIGHT_SHOULDER)
	var eBack := edge(JOY_BUTTON_BACK); var eStart := edge(JOY_BUTTON_START)
	if menu:
		_clear()
		# a custom-drawn screen closes with B like Esc (Godot controls handle their own B through settings_ui)
		if g.in_title:
			if eA or eStart: g.title.pad_press()
			if edge_dir(): pass
			return
		if g.over:
			if eA or eStart: _press(KEY_ENTER)
			return
		if eB and not g.settings_ui.busy(): _press(KEY_ESCAPE)
		if eBack and g.inv.visible: _press(KEY_I)
		if eRB and g.worldmap.visible: _press(KEY_M)
		return
	# playing
	p.pad_move = Vector2(-axis(JOY_AXIS_LEFT_Y), axis(JOY_AXIS_LEFT_X))
	var lx := axis(JOY_AXIS_RIGHT_X); var ly := axis(JOY_AXIS_RIGHT_Y)
	if lx != 0.0 or ly != 0.0:
		var k := float(Settings.val("sens"))
		p.yaw -= lx * abs(lx) * 3.0 * dt * k
		p.pitch = clamp(p.pitch - ly * abs(ly) * 2.0 * dt * k * (-1.0 if p.invert_y else 1.0), -1.25, 1.25)
	p.pad_fire = Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) > 0.4
	p.pad_alt = Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT) > 0.4
	if p.pad_fire or p.pad_alt or p.pad_move != Vector2.ZERO: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if eA: _press(KEY_SPACE)
	if eB: p.try_dash()   # B rolls (Shift on the keyboard: tap to roll, hold to sprint)
	if eX: _press(KEY_H)
	if eY: _press(KEY_G)
	if eLB: _press(KEY_TAB)
	if eRB: _press(KEY_M)
	if eBack: _press(KEY_E)
	if eStart: _press(KEY_ESCAPE)
	if not told:
		told = true
		g.say("Controller ready: RT attacks, A jumps, Start pauses.", Color("#9ae8ff"))


## the title screen's buttons, moved through with the D-pad or the left stick
var nav_t := 0.0

func edge_dir() -> bool:
	nav_t -= get_process_delta_time()
	var d := 0
	if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN) or Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y) > 0.6: d = 1
	elif Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP) or Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y) < -0.6: d = -1
	elif Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT) or Input.get_joy_axis(dev, JOY_AXIS_LEFT_X) > 0.6: d = 1
	elif Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT) or Input.get_joy_axis(dev, JOY_AXIS_LEFT_X) < -0.6: d = -1
	if d == 0: nav_t = 0.0; return false
	if nav_t > 0.0: return false
	nav_t = 0.22
	g.title.pad_move(d)
	return true
