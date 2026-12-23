extends Node
## Pictures of every attack as it is thrown: a monster stands before you and makes one move, and a few moments of it are
## photographed. Only the moments wanted are drawn, so a whole sheet takes minutes, not hours.
##   SHOTS_DIR=/tmp/fx FX_ONLY=goblin,troll:slam xvfb-run -a -s "-screen 0 640x400x24" godot --path . --rendering-driver vulkan \
##     --resolution 640x400 --fixed-fps 30 -- --attackfxshots
## FX_ONLY picks cases by a part of their name (body:attack or body:attack:element); FX_WHERE=wild takes them outside by day
## (FX_TOD sets the hour, 0.25 = noon); FX_LIST=1 only prints the names. SHOTS_QUALITY as elsewhere.
const FPS := 30.0
## the moments of a move, in seconds after it lands (the warning before it is -1: half way through)
const T := [-1.0, 0.07, 0.24, 0.5, 0.9]
const T_LONG := [-1.0, 0.1, 0.4, 0.8, 1.2, 1.7]
var g
var out := ""


## name, how far off it stands, and which moments: every kit move of every body, then the bosses', then the elements
func cases() -> Array:
	var L: Array = []
	for b in ["slime", "bat", "shroom", "skull", "eye", "wisp", "ghost", "spider", "imp", "worm", "cultist", "golem", "knight", "gnome", "kobold", "rat", "beetle"]:
		for k in DB.KIT[b]: L.append({"n": "%s:%s" % [b, k], "body": b, "k": k, "d": 2.6 if k in ["pounce", "charge", "roll"] else 4.6})
	for gear in ["sword", "archer", "bomb", "shaman"]: L.append({"n": "goblin:" + gear, "body": "goblin", "k": "dagger", "gear": gear, "d": 1.9 if gear == "sword" else 4.6})
	for b in ["dragon", "orc", "minotaur", "lich", "troll", "spiderq", "dknight", "demon", "tyrant"]:
		var seen := {}
		for k in (DB.KIT[b] as Array) + ["special"]:
			if not seen.has(k): seen[k] = 1; L.append({"n": "%s:%s" % [b, k], "body": b, "k": k, "d": 5.5, "boss": true})
	for el in ["fire", "frost", "poison", "shock", "void", "holy"]:
		L.append({"n": "cultist:spread:" + el, "body": "cultist", "k": "spread", "el": el, "d": 4.6})
		L.append({"n": "knight:slash:" + el, "body": "knight", "k": "slash", "el": el, "d": 4.6})
	return L


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	var only: PackedStringArray = OS.get_environment("FX_ONLY").split(",", false)
	var L: Array = cases().filter(func(c): return only.is_empty() or Array(only).any(func(o): return o in c.n))
	if OS.get_environment("FX_LIST") != "":
		for c in L: print(c.n)
		get_tree().quit(); return
	var q := OS.get_environment("SHOTS_QUALITY")
	if q != "": Settings.S["quality"] = q; Settings.apply(g)
	Settings.S["hitstop"] = false; Settings.S["musicVol"] = 0.0
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4); g.talk_ui.no_intros = true
	await _wait(8)
	RenderingServer.render_loop_enabled = false   # (drawn only when a picture is taken)
	g.leave_town(1)
	await _wait(12)
	var p = g.player
	if OS.get_environment("FX_WHERE") == "wild":
		g.enter_wild(); await _wait(30)
		g.sky.tod = float(OS.get_environment("FX_TOD")) if OS.get_environment("FX_TOD") != "" else 0.25
		g.sky.force_wx = "clear"
		p.x -= 60.0; await _wait(60)
	else:   # the middle of the floor's biggest room
		var big = null
		for r in g.dun.rooms:
			if big == null or r.w * r.h > big.w * big.h: big = r
		if big != null: p.x = big.x + big.w * 0.5; p.z = big.z + big.h * 0.5
	if g.hud: g.hud.visible = false
	var home := Vector2(p.x, p.z)
	for c in L:
		await _one(c, home)
	RenderingServer.render_loop_enabled = true
	Saves.delete_slot(4)
	print("SHOTS DONE ", out)
	get_tree().quit()


## the way with the most open floor from here
func _open_dir(from: Vector2, want: float) -> Vector2:
	var best := Vector2.RIGHT; var bl := -1.0
	for i in 32:
		var d := Vector2.from_angle(i * TAU / 32.0); var l := 0.0
		while l < want and not g.dun.collide(from.x + d.x * (l + 0.3), from.y + d.y * (l + 0.3), 0.55): l += 0.3
		if l > bl: bl = l; best = d
	return best


func _one(c: Dictionary, home: Vector2) -> void:
	var p = g.player
	_clear()
	p.x = home.x; p.z = home.y; p.hp = p.max_hp; p.slow_t = 0.0; p.hot[0] = null; p.sync_hands()
	var dir := _open_dir(home, float(c.d) + 1.0)
	p.x -= dir.x * 1.2; p.z -= dir.y * 1.2
	if g.dun.collide(p.x, p.z, 0.4): p.x = home.x; p.z = home.y
	p.yaw = atan2(-dir.x, -dir.y); p.pitch = -0.1
	var m := _mon(str(c.body), str(c.get("el", "")), bool(c.get("boss", false)))
	var e = g.spawn(m, p.x + dir.x * float(c.d), p.z + dir.y * float(c.d))
	e.dormant = false; e.aggro = true; e.aware_t = 9.0; e.hp = 1e6; e.max_hp = 1e6; e.cd = 99.0; e.spd = 0.0; e.dmg = 0.01
	if c.has("gear"): _regear(e, str(c.gear))
	e.yaw = atan2(p.x - e.x, p.z - e.z)
	await _wait(14)
	e.cd = 99.0
	var w: float = g.feel.tell_for(e, str(c.k)) if g.feel else 0.0
	if e.look: e.look.attack(str(c.k))
	var t := 0.0
	var tt: Array = T_LONG if c.get("boss", false) or str(c.k) in ["runes", "fissure", "laser", "acid", "spores", "mine", "sling"] else T
	if w > 0.0:
		g.feel.warn(e, "tell", w)
		while t < w * 0.5: t += 1.0 / FPS; await _wait(1)
		await _shot("%s_0" % _safe(c.n))
		while t < w: t += 1.0 / FPS; await _wait(1)
	g.attack(e, str(c.k))
	t = 0.0
	for i in range(1, tt.size()):
		while t < float(tt[i]): t += 1.0 / FPS; await _wait(1); e.cd = 99.0; p.hp = p.max_hp
		await _shot("%s_%d" % [_safe(c.n), i])
	_clear()
	await _wait(2)


func _clear() -> void:
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	for q in g.eshots: q.mesh.queue_free()
	g.eshots.clear()
	for h in g.hazards: h.mesh.queue_free()
	g.hazards.clear(); g.timers.clear(); g.msgs = []


func _regear(e, kind: String) -> void:
	e.gear = kind
	if e.look == null or e.look.model == null: return
	var old = e.look.model.find_child("gear", true, false)
	if old: old.free()
	MonsterGear.hold(e.look.model, "goblin", kind, e.look.box_h)


func _mon(body: String, el: String, boss: bool) -> Dictionary:
	for m in (DB.BOSSES if boss else DB.MONS):
		if m.get("body", "") == body and (boss or str(m.get("el", "")) == el) and not m.get("elder", false): return m
	for m in DB.MONS + DB.BOSSES:
		if m.get("body", "") == body: return m
	return DB.MONS[0]


func _safe(s: String) -> String: return s.replace(":", "_")


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _shot(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	await _wait(2)   # (the picture is of the last whole frame)
	var img := get_viewport().get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	img.save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
