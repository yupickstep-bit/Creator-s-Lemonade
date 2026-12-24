extends Node
## a controller (Pad): the title, the settings, making a character, playing, hand-drawn screens, talking, pausing, what the screen
## calls the buttons, and split screen. The pad is pretend: its events go in where a real one's would.  Run: -- --padtest
var g
var P: Pad
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func btn(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = b; e.pressed = down; e.pressure = 1.0 if down else 0.0
	Input.parse_input_event(e); await frames(3)


func tap(b: JoyButton) -> void:
	await btn(b, true); await btn(b, false)


func axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = a; e.axis_value = v
	Input.parse_input_event(e); await frames(2)


func key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down
		Input.parse_input_event(e)
	await frames(3)


## push the stick until the pointer is on a spot of the page
func point(to: Vector2) -> bool:
	for i in 2000:
		var d: Vector2 = to - P.at
		if d.length() < 6.0: break
		var v := d.normalized() * clampf(d.length() / 100.0, 0.45, 1.0)
		axis(JOY_AXIS_LEFT_X, v.x); await axis(JOY_AXIS_LEFT_Y, v.y)
	axis(JOY_AXIS_LEFT_X, 0.0); await axis(JOY_AXIS_LEFT_Y, 0.0)
	return P.at.distance_to(to) < 12.0


## the title, its settings and the character creator
func title_part() -> void:
	var T = g.title; var S = g.settings_ui
	await tap(JOY_BUTTON_DPAD_DOWN); await tap(JOY_BUTTON_DPAD_DOWN)
	check(Pad.using and T.hover == 1 and T.buttons[1].rect.has_point(P.at), "title: the D-pad goes from button to button and the pointer with it")
	var si: int = T.buttons.map(func(b): return b.act).find("settings")
	while T.hover != si and T.hover >= 0: await tap(JOY_BUTTON_DPAD_UP)
	await tap(JOY_BUTTON_A)
	check(S.setp.visible, "A opens the settings")
	var fo: Control = get_viewport().gui_get_focus_owner()
	for i in 40:
		await tap(JOY_BUTTON_DPAD_DOWN); fo = get_viewport().gui_get_focus_owner()
		if fo is CheckBox: break
	await frames(2)
	check(fo is CheckBox and fo.get_global_rect().has_point(P.at) and Rect2(S.setp.global_position, S.setp.size).encloses(fo.get_global_rect()), "settings: the D-pad reaches the check boxes, scrolled into view, the pointer on the one picked")
	if fo is CheckBox:
		var was: bool = fo.button_pressed
		await tap(JOY_BUTTON_A)
		check(fo.button_pressed != was, "A ticks it")
		await tap(JOY_BUTTON_A)
	S.qual.grab_focus(); await frames(3)
	var q0: int = S.qual.selected
	await tap(JOY_BUTTON_A)
	check(S.qual.get_popup().visible, "A opens a drop-down list")
	await tap(JOY_BUTTON_B)
	check(not S.qual.get_popup().visible and S.setp.visible, "B closes the list, not the page")
	await tap(JOY_BUTTON_A); await tap(JOY_BUTTON_DPAD_DOWN); await tap(JOY_BUTTON_DPAD_DOWN); await tap(JOY_BUTTON_A)
	check(S.qual.selected != q0 and not S.qual.get_popup().visible, "the D-pad and A choose from it (%d, was %d)" % [S.qual.selected, q0])
	S.qual.select(q0); S.set_opt("quality", Settings.QUALITY[q0][0])
	await tap(JOY_BUTTON_B)
	check(not S.busy() and g.in_title, "B goes back to the title")
	# making a character
	var made := []
	g.lounge.open(func(m): made.append(m)); await frames(4)
	check(g.lounge.name_box.text.length() > 1, "the creator gives a name to start from: a pad can't type (%s)" % g.lounge.name_box.text)
	var go: Dictionary = g.lounge.buttons.filter(func(b): return b.act == "go")[0]
	check(await point(go.rect.get_center()), "the stick brings the pointer to \"Step into the light\"")
	await tap(JOY_BUTTON_A)
	check(made == [true] and not g.lounge.visible, "and A makes the character")


func _ready() -> void:
	g = get_parent()
	get_window().size = Vector2i(1280, 800)
	await frames(4)
	P = g.pad; P.dev = 0
	await title_part()
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(4)
	var p = g.player
	p.hp = 1e9; p.max_hp = 1e9
	# what the screen calls the buttons
	await axis(JOY_AXIS_RIGHT_X, 0.5); await axis(JOY_AXIS_RIGHT_X, 0.0)
	check(Final.key_name("use") == "Y" and Final.keys("{key:fwd}, {key:talk}") == "the stick up, D-pad up", "with the pad in hand the screen names its buttons")
	await key(KEY_F24)
	check(Final.key_name("use") == "G" and Final.key_name("walk") == "WASD", "and the keys again once you touch the keyboard")
	# a held button holds its key down
	await btn(JOY_BUTTON_A, true)
	check(Pad.using and Input.is_physical_key_pressed(KEY_SPACE) and p.jy > 0.0, "A jumps, and holding it holds Space (climbing, gliding, flying)")
	await btn(JOY_BUTTON_A, false)
	check(not Input.is_physical_key_pressed(KEY_SPACE), "let go, it lets go")
	for i in 90: if p.jy > 0.0: await frames(1)
	# the roll goes where the stick points, and pressing the stick sprints
	p.dash_cd = 0.0
	await axis(JOY_AXIS_LEFT_X, 1.0)
	await tap(JOY_BUTTON_LEFT_STICK)
	check(p.sprint, "pressing the left stick sprints")
	await tap(JOY_BUTTON_B)
	check(p.dash_dir.distance_to(Vector2(cos(p.yaw), -sin(p.yaw))) < 0.1, "B rolls where the stick points (%s)" % p.dash_dir)
	await axis(JOY_AXIS_LEFT_X, 0.0); await frames(2)
	check(not p.pad_sprint and not p.sprint, "the stick at rest ends the sprint")
	for i in 600: if p.dash_t > 0.0: await frames(1)   # (the roll is over before what comes next, however quick the frames are)
	# the hotbar
	var h0: int = p.hsel
	await tap(JOY_BUTTON_DPAD_RIGHT)
	check(p.hsel == posmod(h0 + 1, 9), "the D-pad picks the next hotbar slot")
	await tap(JOY_BUTTON_DPAD_LEFT)
	check(p.hsel == h0, "and the one before")
	var W: Powers = g.powers; W.S().own = {"guardian_shell": 1, "vanishing_smoke": 1}; W.S().eq = ["guardian_shell", "vanishing_smoke", null, null]; W.reset()
	await btn(JOY_BUTTON_DPAD_DOWN, true); await tap(JOY_BUTTON_A); await tap(JOY_BUTTON_B)
	check(W.on.has("guardian_shell") and g.spec.veil > g.spec.clock and p.jy <= 0.0 and p.dash_t <= 0.0, "the D-pad held down: A and B use your first two powers, and neither jump nor roll")
	check(Final.key_name("power") == "D-pad down" and W.ui._n(3) == "Y", "and the slots show their buttons")
	await btn(JOY_BUTTON_DPAD_DOWN, false); check(not W.hold, "let go, they are A and B again"); g.spec.veil = 0.0; W.S().own = {}; W.S().eq = [null, null, null, null]; W.reset()
	# a hand-drawn screen: the inventory, worked with the pointer. The button follows a key you moved
	var it: Dictionary = p.hot[p.hsel]
	g.final.bind("inv", KEY_F4)
	await tap(JOY_BUTTON_BACK)
	check(g.inv.visible and Pad.using, "Back opens the inventory, whatever key it is on")
	g.final.reset_keys()
	var slot: Dictionary = g.inv.slots.filter(func(s): return s.src == "hot" and s.i == p.hsel)[-1]
	check(await point(slot.rect.get_center()), "the pointer reaches a slot")
	await tap(JOY_BUTTON_A)
	check(g.inv.held != null and int(g.inv.held.i) == p.hsel, "A picks up what lies there")
	var free: int = range(9).filter(func(j): return p.hot[j] == null)[0]
	var slot2: Dictionary = g.inv.slots.filter(func(s): return s.src == "hot" and s.i == free)[-1]
	await point(slot2.rect.get_center()); await tap(JOY_BUTTON_A)
	check(p.hot[free] == it, "and puts it down in another slot")
	var d0: float = p.dash_cd; p.dash_t = -1.0
	await tap(JOY_BUTTON_B)
	check(not g.inv.visible and p.dash_t <= 0.0, "B closes it, and is not also a roll")
	# the world map: the right stick zooms
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	var zm: float = g.worldmap.zoom
	await axis(JOY_AXIS_RIGHT_Y, -1.0); await frames(30); await axis(JOY_AXIS_RIGHT_Y, 0.0)
	check(g.worldmap.visible and g.worldmap.zoom > zm, "RB opens the map and the right stick zooms it")
	var c0: Vector2 = g.worldmap.ctr
	await point(Vector2(640, 420))
	await btn(JOY_BUTTON_A, true); await point(Vector2(560, 420)); await btn(JOY_BUTTON_A, false)
	check(g.worldmap.ctr.x > c0.x and not g.worldmap.drag, "A held drags it")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(not g.worldmap.visible, "RB closes it")
	# pausing
	await tap(JOY_BUTTON_START)
	check(g.settings_ui.pause.visible, "Start pauses")
	await tap(JOY_BUTTON_START)
	check(not g.settings_ui.busy(), "and Start plays on")
	await tap(JOY_BUTTON_START); p.dash_cd = 0.0; p.dash_t = -1.0
	await tap(JOY_BUTTON_B)
	check(not g.settings_ui.busy() and p.dash_t <= 0.0, "so does B, without a roll")
	await tap(JOY_BUTTON_START); await tap(JOY_BUTTON_DPAD_DOWN); await tap(JOY_BUTTON_A)
	check(g.settings_ui.setp.visible, "the D-pad and A press the pause menu's rows")
	await tap(JOY_BUTTON_B); await tap(JOY_BUTTON_B)
	check(not g.settings_ui.busy(), "B goes back, and back again")
	# talking
	var who: Dictionary = g.town.stations.filter(func(s): return Talk.KIND.has(s.key))[0]
	p.x = who.x; p.z = who.z; await frames(1)
	await tap(JOY_BUTTON_DPAD_UP)
	check(g.talk_ui.visible, "D-pad up talks to who stands there")
	await frames(3)
	var said: String = g.talk_ui.chat.get_parsed_text()
	var ch: Button = g.talk_ui.chips.get_child(g.talk_ui.chips.get_child_count() - 1)
	await point(ch.get_global_rect().get_center()); await tap(JOY_BUTTON_A)
	check(g.talk_ui.chat.get_parsed_text().length() > said.length(), "the pointer picks what to say")
	var st0: float = p.stam; p.dash_t = -1.0
	await tap(JOY_BUTTON_B)
	check(not g.talk_ui.visible and p.dash_t <= 0.0 and p.stam >= st0, "B says goodbye, without a roll")
	g.talk_ui.pages("Two pages", ["One. {key:use}", "Two."], Callable()); await frames(2)
	await tap(JOY_BUTTON_A); await tap(JOY_BUTTON_A)
	check(not g.talk_ui.visible, "A turns the pages of a story wherever the pointer is")
	# out in the wild: gathering, and off the horse
	g.enter_wild(); await frames(20)
	var t := Vector2i(-1, -1)
	for d in range(4, 200, 3):
		for a in 24:
			var x := int(p.x + cos(a / 24.0 * TAU) * d); var z := int(p.z + sin(a / 24.0 * TAU) * d)
			if t.x < 0 and g.base.kind_at(x, z) == "tree" and not g.wild.is_wall(x, z + 1) and not g.wild.is_wall(x, z + 2): t = Vector2i(x, z)
	p.x = t.x + 0.5; p.z = t.y + 1.6; p.yaw = 0.0; p.pitch = 0.0; p.jy = 0.0
	await axis(JOY_AXIS_TRIGGER_RIGHT, 1.0); await frames(4)
	check(float(g.base.gat.get("p", 0.0)) > 0.0, "RT held fells a tree")
	await axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	var M: Mounts = g.mounts
	M.rhc().stab["horse"] = true
	M.mount(M.spawn_near("horse", 1.6), true)
	await axis(JOY_AXIS_LEFT_X, 1.0); await frames(8)
	check(M.taming() and M.ride.v > 0.0, "the stick keeps your balance on a wild horse")
	await axis(JOY_AXIS_LEFT_X, 0.0)
	M.tame_done(); await frames(2)
	check(M.riding(), "it is tamed")
	await tap(JOY_BUTTON_RIGHT_STICK)
	check(not M.riding(), "pressing the right stick gets you down")
	await split_part()
	await frames(4)
	print("PADTEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(0 if fails == 0 else 1)


## two players
func split_part() -> void:
	var S: Split = g.split; var p = g.player
	S.fake = {"mx": 0.0, "mz": 0.0, "lx": 0.0, "ly": 0.0, "atk": false, "jump": false, "pot": false, "start": true}
	S.join(-1); await frames(3)
	check(S.on, "the Start that joins Player 2 isn't also the one that leaves")
	var half := get_viewport().get_visible_rect().size.x / 2.0
	check(is_equal_approx(g.hud.size.x * g.hud.scale.x, half) and g.hud.size.x > 1023.0, "Player 1's messages, bars and map keep to the left half, with room for all of them (%s x %.2f)" % [g.hud.size, g.hud.scale.x])
	check((S.cam1.get_viewport() as SubViewport).size == get_window().size / Vector2i(2, 1), "each half is drawn at the screen's own pixels")
	var L: Array = S.body.find_children("*", "VisualInstance3D", true, false)
	check(L.size() > 0 and L.all(func(n): return n.layers & S.cam2.cull_mask == 0 and n.layers & S.cam1.cull_mask != 0), "Player 2's body is drawn for Player 1 only (%d pieces)" % L.size())
	check(S.body.global_basis.z.normalized().dot(-S.cam2.global_basis.z) > 0.9, "and faces where Player 2 looks")
	S.fake.start = false; S.fake.lx = 1.0; await frames(2)
	await tap(JOY_BUTTON_START)
	var y0: float = S.p2.yaw
	await frames(5)
	check(g.settings_ui.busy() and is_equal_approx(S.p2.yaw, y0), "while Player 1 pauses, Player 2 waits too")
	await tap(JOY_BUTTON_START)
	check(not is_equal_approx(S.p2.yaw, y0), "and goes on after")
	S.leave(); await frames(2)
	check(g.hud.size.is_equal_approx(get_viewport().get_visible_rect().size) and g.hud.scale == Vector2.ONE, "one player again: the whole screen")
