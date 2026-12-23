class_name Pad
extends Node
## Game controllers (port of padTick / padPlay). While you play, the left stick moves (pressed: sprint), the right stick looks
## (pressed: your mount), RT attacks with your main hand and LT with the other, B rolls, the D-pad's left and right pick a hotbar
## slot, its down held makes A, B, X and Y your four powers, and the other buttons hold down the keys of what they do (PLAY), so a key you moved is followed. In a menu the left stick
## moves the real mouse pointer, A and X are its two buttons and the right stick its wheel, so every screen made for the mouse
## works as it is; in windows made of Godot's buttons, and on the title screen, the D-pad goes from button to button.

const DEAD := 0.18
const MINE := 77            # marks the events the pad makes: they don't mean you are back at the keyboard
## what a button holds down while you play: an action's key (Final.ACTIONS), or a key that can't be moved
const PLAY := {JOY_BUTTON_A: "jump", JOY_BUTTON_X: "potion", JOY_BUTTON_Y: "use", JOY_BUTTON_DPAD_UP: "talk", JOY_BUTTON_RIGHT_SHOULDER: "map", JOY_BUTTON_BACK: "inv",
	JOY_BUTTON_RIGHT_STICK: "mount", JOY_BUTTON_LEFT_SHOULDER: KEY_TAB, JOY_BUTTON_START: KEY_ESCAPE, JOY_BUTTON_DPAD_DOWN: "power"}
const POWERS := [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y]   # while the powers' key is held: slots 1 to 4
static var using := false   # you played with the controller last: the screen names its buttons (Final.key_name)
var used := false           # it was touched this frame

var g
var dev := -1
var prev := {}
var held := {}              # button -> the event that lets go of what it holds down
var menu0 := false          # a menu was open a frame ago
var stale := false          # this frame's presses belong to the menu that has just closed
var at := Vector2.ZERO      # the pointer (finer than a pixel, so a stick barely pushed still moves it)
var follow := false         # the pointer sits on what the D-pad picked
var wheel := 0.0
var warp_ms := -1000
var nav_t := 0.0
var told := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_conn)
	for a in ["ui_left", "ui_right", "ui_up", "ui_down"]:   # the stick moves the pointer, only the D-pad moves from button to button
		for e in InputMap.action_get_events(a):
			if e is InputEventJoypadMotion: InputMap.action_erase_event(a, e)


func _conn(id: int, on: bool) -> void:
	if on and dev < 0:
		dev = id
		if g != null and not g.in_title: g.say("Controller connected: %s." % Input.get_joy_name(id), Color("#9ae8ff"))
	elif not on and id == dev:
		for b in held.keys(): _let_go(b)
		dev = -1; prev = {}; using = false
		if g != null and g.player != null: _clear()
		if g != null and not g.in_title: g.say("Controller disconnected.", Color("#ff9a8a"))


func _clear() -> void:
	var p = g.player
	p.pad_move = Vector2.ZERO; p.pad_fire = false; p.pad_alt = false; p.pad_sprint = false


## the keyboard or the mouse is used again: the screen names their keys
func _input(e: InputEvent) -> void:
	if not using or e.device == MINE or e.has_meta("pad"): return
	if e is InputEventMouseMotion:
		if e.relative.length() > 3.0 and Time.get_ticks_msec() - warp_ms > 300: using = false   # (moving the pointer makes the mouse report too)
	elif (e is InputEventKey or e is InputEventMouseButton) and e.pressed: using = false


func axis(a: JoyAxis) -> float:
	var v := Input.get_joy_axis(dev, a)
	if abs(v) < DEAD: return 0.0
	return sign(v) * (abs(v) - DEAD) / (1.0 - DEAD)


func edge(b: JoyButton) -> bool:
	var on := Input.is_joy_button_pressed(dev, b)
	var was: bool = prev.get(b, false)
	prev[b] = on
	if on and not was: used = true
	return on and not was and not stale


# ---------------------------------------------------------------- what a button holds down

func _key(k: int, down: bool) -> InputEventKey:
	var e := InputEventKey.new(); e.physical_keycode = k as Key; e.keycode = k as Key; e.pressed = down; e.set_meta("pad", 1)   # (Godot's own menus only take keys from device 0)
	return e


func _click(b: MouseButton, down: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = down; e.factor = 1.0; e.device = MINE
	if down and b <= MOUSE_BUTTON_RIGHT: e.button_mask = b as MouseButtonMask   # (left 1 and right 2, both numbers and masks)
	_place(e); return e


## an event's place is in the window's pixels, the pointer's in the page's
func _place(e: InputEventMouse) -> void:
	e.position = get_viewport().get_final_transform() * at; e.global_position = e.position


func _hold(b: JoyButton, down: InputEvent, up: InputEvent) -> void:
	held[b] = up; Input.parse_input_event(down)


func _let_go(b: JoyButton) -> void:
	var e: InputEvent = held[b]; held.erase(b)
	if e is InputEventMouse: _place(e)
	Input.parse_input_event(e)


func _press(k: Key) -> void:
	for down in [true, false]: Input.parse_input_event(_key(k, down))


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	if g == null or g.player == null: return
	if dev < 0:
		for d in Input.get_connected_joypads():
			if not (g.split.on and d == g.split.dev): dev = d; break   # (Player 2's controller is only theirs)
		if dev < 0: return
	for b in held.keys():
		if not Input.is_joy_button_pressed(dev, b): _let_go(b)
	used = false; dt = minf(dt, 0.05)   # (a slow frame doesn't fling the view or the pointer)
	var menu: bool = g.in_title or g.paused()
	stale = not menu and (menu0 or g.dying >= 0.0)   # (as you go down your hands don't answer, but a page still closes)
	if menu != menu0:
		for b in held.keys(): _let_go(b)
		menu0 = menu; follow = using
	if menu: _menu(dt)
	else: _play(dt)
	if used: using = true


func _play(dt: float) -> void:
	var p = g.player
	p.pad_move = Vector2(-axis(JOY_AXIS_LEFT_Y), axis(JOY_AXIS_LEFT_X))
	var look := Vector2(axis(JOY_AXIS_RIGHT_X), axis(JOY_AXIS_RIGHT_Y))
	var k := float(Settings.val("sens"))
	p.yaw -= look.x * absf(look.x) * 3.0 * dt * k
	p.pitch = clampf(p.pitch - look.y * absf(look.y) * 2.0 * dt * k * (-1.0 if p.invert_y else 1.0), -1.25, 1.25)
	p.pad_fire = Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) > 0.4
	p.pad_alt = Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT) > 0.4
	if p.pad_fire or p.pad_alt or p.pad_move != Vector2.ZERO or look != Vector2.ZERO: used = true
	var pw := held.has(JOY_BUTTON_DPAD_DOWN)
	for b in PLAY:
		if edge(b):
			if pw and b in POWERS: g.powers.number(POWERS.find(b)); continue
			var key: int = Final.key_of(PLAY[b]) if PLAY[b] is String else PLAY[b]
			_hold(b, _key(key, true), _key(key, false))
	if edge(JOY_BUTTON_B):   # (Shift on the keyboard)
		if pw: g.powers.number(1)
		else: p.try_dash()
	if edge(JOY_BUTTON_LEFT_STICK): p.pad_sprint = not p.pad_sprint
	if p.pad_move == Vector2.ZERO: p.pad_sprint = false
	var step := int(edge(JOY_BUTTON_DPAD_RIGHT)) - int(edge(JOY_BUTTON_DPAD_LEFT))
	if step != 0: g._hot_pick(p.hsel + step)
	if used: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if used and not told:
		told = true
		g.say("Controller ready. RT attacks, B rolls, Y takes and opens, Start pauses. Settings lists every button.", Color("#9ae8ff"))


func _menu(dt: float) -> void:
	_clear()
	var V := get_viewport().get_visible_rect().size
	var mouse := get_viewport().get_mouse_position()
	if at.distance_to(mouse) > 3.0: at = mouse   # it was moved by hand
	var v := Vector2(axis(JOY_AXIS_LEFT_X), axis(JOY_AXIS_LEFT_Y))
	if v != Vector2.ZERO:
		used = true; follow = false
		_point((at + v * v.length() * V.y * 1.2 * dt).clamp(Vector2.ZERO, V - Vector2.ONE))
	var d := int(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN) or Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT)) \
		- int(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP) or Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT))
	if d != 0: used = true; follow = true
	var on = null   # what the D-pad has picked
	if g.title.visible and not g.settings_ui.busy() and not g.lounge.visible:
		nav_t = nav_t - dt if d != 0 else 0.0
		if d != 0 and nav_t <= 0.0: nav_t = 0.22; g.title.pad_move(d)
		if g.title.hover >= 0 and g.title.hover < g.title.buttons.size(): _pick(g.title.buttons[g.title.hover].rect)
	else:
		on = get_viewport().gui_get_focus_owner()
		if on is LineEdit or (on != null and not on.is_visible_in_tree()): on = null
		if on != null: _pick(on.get_global_rect())
	# a page that only waits for you to go on needs no pointer
	var go_on: bool = g.over or g.pages.on or (g.talk_ui.visible and g.talk_ui.intro_box.visible)
	var eA := edge(JOY_BUTTON_A); var start := edge(JOY_BUTTON_START)
	if (eA or start) and go_on: _press(KEY_ENTER)
	elif eA and follow and on != null: _press(KEY_ENTER)   # (a click in the middle of a slider would set it)
	elif eA: _hold(JOY_BUTTON_A, _click(MOUSE_BUTTON_LEFT, true), _click(MOUSE_BUTTON_LEFT, false))
	if edge(JOY_BUTTON_X): _hold(JOY_BUTTON_X, _click(MOUSE_BUTTON_RIGHT, true), _click(MOUSE_BUTTON_RIGHT, false))
	var list := not get_viewport().get_embedded_subwindows().is_empty()   # a drop-down list hangs open
	if (edge(JOY_BUTTON_B) or (start and not go_on)) and (list or not g.settings_ui.busy()): _press(KEY_ESCAPE)   # (settings_ui answers both itself)
	if edge(JOY_BUTTON_BACK) and g.inv.visible: _press(KEY_I)
	if edge(JOY_BUTTON_RIGHT_SHOULDER) and g.worldmap.visible: _press(KEY_M)
	var w := axis(JOY_AXIS_RIGHT_Y)
	wheel = wheel + w * 9.0 * dt if w != 0.0 else 0.0
	while absf(wheel) >= 1.0:
		for down in [true, false]: Input.parse_input_event(_click(MOUSE_BUTTON_WHEEL_DOWN if wheel > 0.0 else MOUSE_BUTTON_WHEEL_UP, down))
		wheel -= signf(wheel)


## the pointer goes to what the D-pad has picked
func _pick(r: Rect2) -> void:
	if follow and at.distance_to(r.get_center()) > 3.0: _point(r.get_center())


## move the pointer: the real one, so every screen sees the mouse move
func _point(to: Vector2) -> void:
	var real := DisplayServer.has_feature(DisplayServer.FEATURE_MOUSE)
	warp_ms = Time.get_ticks_msec()
	if real: get_viewport().warp_mouse(to)
	var by := Vector2.ZERO if real else to - at   # (the mouse's own report carries how far it went)
	at = to
	if real and not held.has(JOY_BUTTON_A): return
	var e := InputEventMouseMotion.new(); e.device = MINE; _place(e); e.relative = get_viewport().get_final_transform().basis_xform(by); e.screen_relative = e.relative
	if held.has(JOY_BUTTON_A): e.button_mask = MOUSE_BUTTON_MASK_LEFT   # that report doesn't know A is held: something is being dragged
	Input.parse_input_event(e)
