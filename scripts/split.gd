extends Node
class_name Split
## Part 50: two players on one screen (port of the original's split-screen: p2Join, p2Leave, bringTo, tether,
## render2, p2Hud and the controller rules). Press Start on a second controller to join as Player 2; the screen
## splits side by side. Player 2 is a knight of their own with a sword, two potions and their own health: left stick
## moves, right stick looks, RT swings, A jumps, X drinks a potion, Start leaves. Coins are shared. If Player 2 falls,
## they get back up beside Player 1 after a few seconds; if they wander too far or Player 1 changes place, they're
## brought along. (The original swaps whole player states so Player 2 has a full kit; here Player 2 is lighter:
## no inventory, magic or skills of their own.)

const BODY_LAYER := 1 << 17
const HANDS_LAYER := 1 << 18

var g
var on := false
var dev := -1                 # Player 2's controller, or -1 (the tests drive them by hand)
var fake = null               # inputs set by a test: {mx, mz, lx, ly, atk, jump, pot}
var p2 := {}
var body: Node3D = null
var layer: CanvasLayer = null
var cam1: Camera3D = null
var cam2: Camera3D = null
var hud: Control = null
var prev := {}
var where := ""
var hint_t := 0.0


func _ready() -> void:
	process_priority = 1000   # after the player has moved, so Player 1's camera is where it should be


func _process(dt: float) -> void:
	if g == null or g.player == null or g.in_title:
		if on: leave("")
		return
	_watch_pads(dt)
	if not on: return
	_fit()
	_follow_cam1()
	if not g.paused(): step(dt)
	_cam2()
	if hud: hud.queue_redraw()


## a second controller pressing Start joins (the first controller belongs to Player 1)
func _watch_pads(dt: float) -> void:
	var pads := Input.get_connected_joypads()
	if on and dev >= 0 and not dev in pads: leave("Controller 2 was disconnected, so Player 2 left."); return
	if on: return
	for d in pads:
		if d == g.pad.dev: continue
		var st := Input.is_joy_button_pressed(d, JOY_BUTTON_START)
		if st and not prev.get("st%d" % d, false): join(d)
		prev["st%d" % d] = st
		if not st:
			hint_t -= dt
			if hint_t <= 0.0 and g.pad.dev >= 0: hint_t = 600.0; g.say("Press Start on the second controller to join as Player 2.", Color("#9ae8ff"))


func join(d: int) -> void:
	if on: return
	on = true; dev = d; prev["p2start"] = true   # (the press that joins isn't also the one that leaves)
	var p = g.player
	var L := int(Skills.sk(g).get("L", 1))
	p2 = {"x": p.x + 0.7, "z": p.z, "jy": 0.0, "vy": 0.0, "yaw": p.yaw, "pitch": 0.0, "hp": 100.0 + L * 6.0, "max": 100.0 + L * 6.0, "pot": 2, "cd": 0.0, "dead": 0.0, "hurt": 0.0, "kills": 0}
	# the two halves of the screen, both looking into the same world
	layer = CanvasLayer.new(); layer.layer = -5; add_child(layer)
	var halves: Array = []
	for i in 2:
		var c := SubViewportContainer.new(); c.stretch = true; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		c.anchor_left = 0.5 * i; c.anchor_right = 0.5 * (i + 1); c.anchor_top = 0.0; c.anchor_bottom = 1.0
		layer.add_child(c)
		var v := SubViewport.new(); v.world_3d = get_viewport().world_3d; v.handle_input_locally = false; v.audio_listener_enable_3d = i == 0
		c.add_child(v)
		var cm := Camera3D.new(); v.add_child(cm); cm.current = true
		halves.append(cm)
	cam1 = halves[0]; cam2 = halves[1]
	cam2.cull_mask = 0xFFFFF & ~BODY_LAYER & ~HANDS_LAYER & ~FPArms.LAYER
	cam1.cull_mask = 0xFFFFF
	get_viewport().disable_3d = true
	# Player 1's hands are only for Player 1's eyes
	if g.fp_arms: g.fp_arms.relayer(HANDS_LAYER)
	body = Folk.make("guard", "#2a6ad0", "#7fc8ff", 1.0, 2); body.player_ref = null
	body.scale = Vector3.ONE * Player._stat("body_k", 0.78)   # as tall as you are (its label is its child and scales along)
	add_child(body)
	var lab := Label3D.new(); lab.font = UIFont.body(); lab.text = "PLAYER 2"; lab.modulate = Color("#7fc8ff"); lab.outline_size = 8; lab.font_size = 40; lab.pixel_size = 0.005
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lab.position = Vector3(0, 2.1, 0); body.add_child(lab)
	_set_layer(body, BODY_LAYER)   # only Player 1 sees it: Player 2 stands inside it
	hud = Control.new(); hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hl := CanvasLayer.new(); hl.layer = 4; add_child(hl); hl.add_child(hud)
	hud.draw.connect(_draw_hud)
	_fit()
	where = _place()
	Sfx.play("level", -6.0)
	g.say("Player 2 joined! Left stick moves, right stick looks, RT swings, A jumps, X drinks a potion, Start leaves.", Color("#7fc8ff"))


func leave(msg := "Player 2 left.") -> void:
	if not on: return
	on = false
	get_viewport().disable_3d = false
	g.hud.scale = Vector2.ONE; g.hud.anchor_right = 1.0; g.hud.anchor_bottom = 1.0
	if g.fp_arms: g.fp_arms.relayer(0)
	for n in [layer, body, hud.get_parent() if hud else null]:
		if n != null and is_instance_valid(n): n.queue_free()
	layer = null; body = null; hud = null; cam1 = null; cam2 = null
	if msg != "": g.say(msg, Color("#9ae8ff"))


func _set_layer(n: Node, L: int) -> void:
	if n is VisualInstance3D: n.layers = L
	for c in n.get_children(): _set_layer(c, L)


## both views at the screen's own pixels, however big the page is drawn, and Player 1's messages, bars and map in the left
## half, small enough that a page 1024 wide fits there (they lay on each other)
func _fit() -> void:
	var f := get_window().content_scale_factor
	for c: SubViewportContainer in layer.get_children():
		c.scale = Vector2.ONE / f; c.anchor_right = c.anchor_left + 0.5 * f; c.anchor_bottom = f
	var k := minf(1.0, get_viewport().get_visible_rect().size.x / 2048.0)
	g.hud.scale = Vector2(k, k); g.hud.anchor_right = 0.5 / k; g.hud.anchor_bottom = 1.0 / k


func _follow_cam1() -> void:
	var c0: Camera3D = g.player.cam
	cam1.global_transform = c0.global_transform; cam1.fov = c0.fov; cam1.near = c0.near; cam1.far = c0.far
	cam1.h_offset = c0.h_offset; cam1.v_offset = c0.v_offset   # the screen shake (it isn't part of the transform)
	if cam2: cam2.fov = c0.fov; cam2.near = c0.near; cam2.far = c0.far


func _place() -> String:
	return ("town" if g.in_town else ("wild" if g.in_wild else "floor%d" % g.floor_n)) + ("c" if g.in_cave else "")


func _ground(x: float, z: float) -> float:
	return Wild.gy(x, z) if g.in_wild and not g.in_cave else 0.0


func _wall(x: float, z: float) -> bool:
	var W = g.wild if g.in_wild and not g.in_cave else g.dun
	return W.is_wall(x, z) or W.is_wall(x + 0.3, z) or W.is_wall(x - 0.3, z) or W.is_wall(x, z + 0.3) or W.is_wall(x, z - 0.3)


## bring Player 2 to Player 1 (bringTo)
func bring() -> void:
	var p = g.player
	var x: float = p.x + cos(p.yaw) * 0.8; var z: float = p.z - sin(p.yaw) * 0.8
	if _wall(x, z): x = p.x; z = p.z
	p2.x = x; p2.z = z; p2.yaw = p.yaw; p2.pitch = 0.0; p2.jy = 0.0; p2.vy = 0.0


func _inputs() -> Dictionary:
	if fake != null: return fake
	var ax := func(a: int) -> float:
		var v := Input.get_joy_axis(dev, a)
		return 0.0 if absf(v) < 0.18 else v
	var bt := func(b: int) -> bool: return Input.is_joy_button_pressed(dev, b)
	return {"mx": ax.call(JOY_AXIS_LEFT_X), "mz": ax.call(JOY_AXIS_LEFT_Y), "lx": ax.call(JOY_AXIS_RIGHT_X), "ly": ax.call(JOY_AXIS_RIGHT_Y),
		"atk": Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) > 0.4, "jump": bt.call(JOY_BUTTON_A), "pot": bt.call(JOY_BUTTON_X), "start": bt.call(JOY_BUTTON_START)}


func dmg() -> float:
	var L := float(Skills.sk(g).get("L", 1))
	return 16.0 * pow(1.0 + 0.12 * L, 1.2) * (1.0 + float(g.player.st.get("dmg", 0.0)) * 0.5)


func step(dt: float) -> void:
	var p = g.player
	var I := _inputs()
	var ed := func(k: String) -> bool:
		var v: bool = I.get(k, false); var was: bool = prev.get("p2" + k, false); prev["p2" + k] = v
		return v and not was
	if ed.call("start"): leave(); return
	# a new place, or too far apart: Player 2 comes along (tether)
	var w := _place()
	if w != where: where = w; bring()
	elif Vector2(p2.x - p.x, p2.z - p.z).length() > (40.0 if g.in_wild else 60.0): bring()
	# down: back up beside Player 1 after a few seconds
	if float(p2.dead) > 0.0:
		p2.dead = float(p2.dead) - dt
		if float(p2.dead) <= 0.0:
			bring(); p2.hp = float(p2.max) * 0.5
			g.say("Player 2 is back on their feet.", Color("#7fc8ff"))
		body.visible = false
		return
	body.visible = true
	p2.yaw = float(p2.yaw) - float(I.lx) * 2.6 * dt
	p2.pitch = clampf(float(p2.pitch) - float(I.ly) * 1.8 * dt, -1.3, 1.3)
	var f := Vector2(-sin(p2.yaw), -cos(p2.yaw)); var r := Vector2(-f.y, f.x)
	var mv := (f * -float(I.mz) + r * float(I.mx)) * 5.2 * dt
	if mv.length() > 0.0:
		if not _wall(p2.x + mv.x, p2.z): p2.x = float(p2.x) + mv.x
		if not _wall(p2.x, p2.z + mv.y): p2.z = float(p2.z) + mv.y
	if ed.call("jump") and float(p2.jy) <= 0.01: p2.vy = 6.5
	p2.vy = float(p2.vy) - 18.0 * dt; p2.jy = maxf(0.0, float(p2.jy) + float(p2.vy) * dt)
	if float(p2.jy) <= 0.0: p2.vy = 0.0
	# a potion
	if ed.call("pot"):
		if int(p2.pot) > 0 and float(p2.hp) < float(p2.max):
			p2.pot = int(p2.pot) - 1; p2.hp = minf(float(p2.max), float(p2.hp) + float(p2.max) * 0.4); Sfx.play("coin", -6.0, 0.5)
	# the sword
	p2.cd = float(p2.cd) - dt
	if I.get("atk", false) and float(p2.cd) <= 0.0:
		p2.cd = 0.45
		var d := dmg(); var hitn := 0
		var wpn := {"cat": "atk", "name": "Player 2's sword", "pat": "slash", "elems": [], "traits": [], "rar": 1, "dmg": d, "ench": [], "sock": [], "mod": ""}
		for e in g.enemies.duplicate():
			if not is_instance_valid(e) or e.dormant or e.hp <= 0.0 or e.under: continue
			var v := Vector2(e.x - p2.x, e.z - p2.z); var dd := v.length()
			if dd > 2.6 + e.m.s * 0.35: continue
			if dd > 0.8 and v.normalized().dot(f) < 0.45: continue
			e.aggro = true; g.powers.guest = true; g.hit(e, d, wpn); g.powers.guest = false; hitn += 1
			if is_instance_valid(e) and e.hp <= 0.0 and g.enemies.has(e): g.kill(e)
			if not g.enemies.has(e): p2.kills = int(p2.kills) + 1
		g.fx_ring(Vector3(p2.x + f.x * 1.3, _ground(p2.x, p2.z) + 0.1, p2.z + f.y * 1.3), 1.0, Color("#7fc8ff"))
		Sfx.play("slash", -10.0)
		if body.has_method("attack"): body.attack()
	# hurt by monsters up close
	p2.hurt = maxf(0.0, float(p2.hurt) - dt)
	for e in g.enemies:
		if not is_instance_valid(e) or e.dormant or e.hp <= 0.0 or not e.aggro: continue
		if Vector2(e.x - p2.x, e.z - p2.z).length() < 1.2 + e.m.s * 0.3:
			p2.hp = float(p2.hp) - e.dmg * 0.6 * dt * g.powers.time_k(e); p2.hurt = 0.3
	if float(p2.hp) <= 0.0:
		p2.hp = 0.0; p2.dead = 6.0
		g.say("Player 2 is down! They get back up beside you in a few seconds.", Color("#ff9a8a")); Sfx.play("hurt", -6.0)
	body.position = Vector3(p2.x, _ground(p2.x, p2.z) + float(p2.jy), p2.z)
	body.rotation.y = float(p2.yaw) + PI   # (the model looks along +Z)


func _cam2() -> void:
	if cam2 == null: return
	cam2.position = Vector3(p2.x, _ground(p2.x, p2.z) + Player.EYE + float(p2.jy), p2.z)
	cam2.rotation = Vector3(float(p2.pitch), float(p2.yaw), 0.0)


## Player 2's corner of the screen (p2Hud), the crosshair, and the line between the halves
func _draw_hud() -> void:
	var V := hud.size; var f := UIFont.body()
	if float(p2.hurt) > 0.0: g.feel.edges(hud, Vector2(V.x / 2.0, V.y), Color(0.62, 0.02, 0.02, 2.0 * float(p2.hurt)), Vector2.ZERO, Vector2(V.x / 2.0, 0.0))   # (under their health and words)
	hud.draw_rect(Rect2(V.x / 2.0 - 2.0, 0, 4, V.y), Color("#0c0a08"))
	var x := V.x / 2.0 + 14.0; var y := 14.0; var bw := minf(230.0, V.x * 0.2)
	hud.draw_rect(Rect2(x - 4, y - 4, bw + 8, 56), Color(0, 0, 0, 0.7))
	hud.draw_string(f, Vector2(x, y + 12), "PLAYER 2", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#7fc8ff"))
	hud.draw_string(f, Vector2(x + 80, y + 12), "%d / %d" % [ceili(p2.hp), roundi(p2.max)], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#efe6d6"))
	hud.draw_rect(Rect2(x, y + 18, bw, 12), Color("#4a0d12")); hud.draw_rect(Rect2(x, y + 18, bw * clampf(float(p2.hp) / float(p2.max), 0.0, 1.0), 12), Color("#e8414f"))
	hud.draw_string(f, Vector2(x, y + 46), "Potions %d · %d coins (shared)" % [int(p2.pot), g.player.coins], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#efe6d6"))
	var c := Vector2(V.x * 0.75, V.y / 2.0)
	hud.draw_line(c - Vector2(8, 0), c + Vector2(8, 0), Color(1, 1, 1, 0.8), 2.0); hud.draw_line(c - Vector2(0, 8), c + Vector2(0, 8), Color(1, 1, 1, 0.8), 2.0)
	if float(p2.dead) > 0.0:
		hud.draw_rect(Rect2(V.x / 2.0, 0, V.x / 2.0, V.y), Color(0, 0, 0, 0.55))
		hud.draw_string(f, Vector2(V.x * 0.75 - 120, V.y / 2.0), "Down! Back up in %d s" % ceili(p2.dead), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#ff9a8a"))
