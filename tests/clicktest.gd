extends Node
## the mouse buttons, pressed for real (Input.parse_input_event), by a brand-new character made through the title and the
## creator: the left one always swings your main weapon, or your fists, and the right one your other hand; after every
## menu, with anything in your hands, with a click shorter than a frame, after dying, on a controller and with Player 2
## in. And in all that time a new character earns no achievement for nothing. Without a window the mouse can't be held
## (Player.mouse_on), so whether the game took it back is only checked in one:
## xvfb-run -a godot --path . --rendering-driver opengl3 -- --clicktest. Run: -- --clicktest
var g
var fails := 0
var foe = null
var at := Vector2.ZERO       # the foe stands here, whatever it is up to
var swung: Array = []        # the names of the weapons that swung since they were last asked for
var _w := [0.0, 0.0]


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## after the game's own frame: a hand's cooldown that jumped up is a swing
func _process(_dt: float) -> void:
	if g == null or g.player == null: return
	for i in 2:
		if g.player.wcd[i] > _w[i] + 0.01 and g.player.hand(i) != null: swung.append(str(g.player.hand(i).name))
		_w[i] = g.player.wcd[i]
	if is_instance_valid(foe): foe.x = at.x; foe.z = at.y; foe.cd = 1e6; foe.dormant = false; foe.under = false


func mouse(b: int, down: bool, p := Vector2(640, 400)) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b as MouseButton; e.pressed = down; e.position = p; e.global_position = p
	Input.parse_input_event(e)


func key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = down
		Input.parse_input_event(e)
		await frames(2)


## a page's own button, clicked where it stands on the screen
func press(page, act: String) -> bool:
	await frames(3)
	for b in page.buttons:
		if b.act != act: continue
		var p: Vector2 = b.rect.get_center() * get_window().content_scale_factor
		mouse(1, true, p); await frames(2); mouse(1, false, p); await frames(4)
		return true
	return false


func fresh() -> void:
	var p = g.player
	p.wcd = [0.0, 0.0]; _w = [0.0, 0.0]; p.hp = p.max_hp; p.stam = p.stam_max(); p.exh = false; p.strike = {}; p.swing = 0.0; p.lswing = 0.0
	swung = []


## hold a button for one second of play: [the names that swung, how much it took off the foe]
func hold(b: int) -> Array:
	await frames(2); fresh()
	var h0: float = foe.hp if is_instance_valid(foe) else 0.0
	var t0: float = g.time; var r0 := Time.get_ticks_msec()
	mouse(b, true)
	while g.time - t0 < 1.0 and Time.get_ticks_msec() - r0 < 30000: await get_tree().process_frame
	mouse(b, false); await frames(2)
	return [swung.duplicate(), (h0 - foe.hp) if is_instance_valid(foe) else 0.0]


## a click over within one frame: down and up before the game looks
func tap(b: int) -> Array:
	await frames(2); fresh()
	mouse(b, true); mouse(b, false); await frames(3)
	return swung.duplicate()


## the left button swings `main` and nothing else, the right one `other` ("" = nothing), held and as the shortest click
func both(main: String, other: String, what: String) -> void:
	var held: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless"
	var L: Array = await hold(1); var l: Array = await tap(1)
	var R: Array = await hold(2); var r: Array = await tap(2)
	var only := func(a: Array, n: String) -> bool: return a.is_empty() if n == "" else not a.is_empty() and a.all(func(x): return x == n)
	check(held and only.call(L[0], main) and only.call(R[0], other), "%s: left swings %s, right %s%s" % [what, L[0], R[0], "" if held else " (AND THE GAME LOST THE MOUSE)"])
	check(only.call(l, main) and only.call(r, other), "%s: so do the shortest clicks (left %s, right %s)" % [what, l, r])
	if foe != null: check(L[1] > 0.0, "%s: the left button hurts the foe in front of you (%.0f)" % [what, L[1]])


func wpn(like: Callable, n: String) -> Dictionary:
	var w: Dictionary = DB.make_weapon(DB.WEAPONS.filter(like)[0], 1, 0)
	w.traits = []; w.mod = ""; w.ench = []; w.elems = []; w.name = n
	return w


## a foe an arm's length in front of you, that stays there
func set_foe() -> void:
	var p = g.player
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	for k in 16:
		p.yaw = k * TAU / 16.0
		at = Vector2(p.x - sin(p.yaw) * 1.2, p.z - cos(p.yaw) * 1.2)
		if not g.dun.collide(at.x, at.y, 0.5) and g.dun.los(p.x, p.z, at.x, at.y): break
	foe = g.spawn(DB.MONS.filter(func(m): return m.body == "goblin" and not m.get("boss", false) and not m.get("elder", false))[0], at.x, at.y)
	foe.hp = 1e6; foe.max_hp = 1e6; p.pitch = -0.1


func _ready() -> void:
	g = get_parent(); process_priority = 2000
	get_window().size = Vector2i(1280, 800)
	Strikes.D().tune.on = false   # (the foe only stands there: its blows would push you out of reach)
	await frames(4)
	var p = g.player
	# ---- a brand-new character, made as a player makes one
	check(g.in_title and await press(g.title, "new") and g.lounge.visible, "New game opens the creator")
	g.lounge.name_box.text = "Bram"
	check(await press(g.lounge, "go") and g.in_town and not g.in_title, "Step into the light: you stand in Aldmoor")
	var start: String = p.weapons[0].name; var born: float = g.time; var feats: int = g.quests.ach().size()
	await both(start, "Left fist", "straight after the creator")
	# ---- on floor 1, a foe in reach
	g.leave_town(1); await frames(3); set_foe()
	await both(start, "Left fist", "on floor 1")
	# ---- after every menu a new player opens, each closed with its own key
	for m in [["the bag", KEY_E, KEY_E], ["the map", KEY_M, KEY_ESCAPE], ["pause", KEY_ESCAPE, KEY_ESCAPE], ["the journal", KEY_J, KEY_ESCAPE], ["the Chronicle", KEY_L, KEY_ESCAPE], ["Storylines", KEY_O, KEY_ESCAPE]]:
		await key(m[1]); var shut: bool = g.hints.playing(); await key(m[2])
		var l := await tap(1)
		check(not shut and g.hints.playing() and l == [start], "the first click after %s swings (%s)" % [m[0], l])
	# ---- the hotbar and the hands
	await key(KEY_5); await both("Bare hands", "Left fist", "an empty hotbar slot")
	await key(KEY_1); await both(start, "Left fist", "back to the weapon's slot")
	p.hold_left(wpn(func(x): return x.pat == "dagger", "Dagger")); await both(start, "Dagger", "a weapon in each hand")
	await key(KEY_TAB); await both("Dagger", start, "Tab swaps the two")
	await key(KEY_TAB)
	mouse(MOUSE_BUTTON_WHEEL_DOWN, true); mouse(MOUSE_BUTTON_WHEEL_DOWN, false); await frames(2)
	check((await tap(1)) == ["Dagger"], "scrolled to an empty slot, the left hand's weapon is all you hold: the left button swings it")
	mouse(MOUSE_BUTTON_WHEEL_UP, true); mouse(MOUSE_BUTTON_WHEEL_UP, false); await frames(2)
	await both(start, "Dagger", "and back: the main weapon is the right hand's again")
	p.hold_left(null); p.bag.clear()
	p.hold(wpn(func(x): return x.name == "Greatsword", "Greatsword")); await both("Greatsword", "Greatsword", "a two-handed weapon")
	p.hold(wpn(func(x): return x.name == start, start))
	var sh: Dictionary = {}
	while DB.wr_slot(sh) != "off": sh = DB.make_item(1, 1, "arm")
	p.wear(sh); await both(start, "", "a shield on your arm")
	p._off_shield("the next check")
	# ---- a controller, then the mouse again
	g.pad.dev = 0
	for T in [[JOY_AXIS_TRIGGER_RIGHT, start], [JOY_AXIS_TRIGGER_LEFT, "Left fist"]]:
		await frames(2); fresh()
		for v in [1.0, 0.0]:
			var e := InputEventJoypadMotion.new(); e.axis = T[0]; e.axis_value = v; Input.parse_input_event(e)
			await frames(4)
		check(not swung.is_empty() and swung.all(func(x): return x == T[1]), "a controller's trigger %d swings %s" % [T[0], swung])
	g.pad.dev = -1; g.pad._clear()
	await both(start, "Left fist", "the mouse after the controller")
	# ---- Player 2 in: Player 1's buttons are still Player 1's, and RT is Player 2's sword
	var S: Split = g.split
	S.fake = {"mx": 0.0, "mz": 0.0, "lx": 0.0, "ly": 0.0, "atk": false, "jump": false, "pot": false, "start": false}
	S.join(-1); await frames(3)
	await both(start, "Left fist", "with Player 2 in")
	S.p2.x = p.x; S.p2.z = p.z; S.p2.yaw = p.yaw
	var h: float = foe.hp
	S.fake.atk = true; await frames(4); S.fake.atk = false
	check(foe.hp < h, "and Player 2's trigger swings Player 2's sword (%.0f)" % (h - foe.hp))
	S.leave(""); await frames(2)
	# ---- nothing you did so far is a feat (owner, 23 Dec 2026: a new character earned "Hoarder" at once)
	while g.time - born < 30.0: await frames(1)
	check(g.quests.ach().size() == feats, "%d seconds into a new life no achievement was unlocked (%s)" % [g.time - born, g.quests.ach().keys()])
	# ---- dead: your weapon is in the sack, so your fists swing
	foe = null
	CombatFeel.D().death.s = 0.0   # (no slow fall here: --feeltest walks through one)
	p.hp = 0.0; await frames(4)
	check(g.in_town and p.right() == null, "you died: back in Aldmoor, the weapon in the sack")
	await both("Bare hands", "Left fist", "after dying")
	print("CLICKTEST %s (%d failed)" % ["OK" if fails == 0 else "BROKEN", fails])
	get_tree().quit(1 if fails > 0 else 0)
