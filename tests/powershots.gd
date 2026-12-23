extends Node
## Pictures of the powers (scripts/power_looks.gd, power_moves.gd) as you see them: each one is used for real with foes
## before you, and a few moments of it are photographed and tiled into contact sheets, a row each. Only those moments are drawn.
##   POWERS=skyfall,worldpunch WHEN=.1,.3,.6 SHOTS_DIR=/tmp/pw xvfb-run -a -s "-screen 0 800x500x24" godot --path . \
##     --rendering-driver vulkan --resolution 800x500 --fixed-fps 30 -- --powershots
## POWERS=all, ids, or "fists" (your hands at glow 0, .3, .7 and 1 in each colour; FISTS=<ids> only those). WHEN: seconds after
## its use, "e.2" = .2 s after a timed one ended. VIEW=fp,tp,front,back,down (your eyes, F3, from before or behind you, your eyes
## turned down), FOES=how many, HAND=sword, WORN=<ids> worn beside it, WHERE=wild (outside by day), SHOTS_QUALITY=potato|light|full|high,
## ROWS a sheet, TILE its width, NAME of the sheets. PUNCH=1: you strike all the while. COST=1: no pictures,
## what its first use and its second cost the main thread, in ms.
const Looks := preload("res://tests/powers_looks.gd")
const FPS := 30.0
const WHEN := {"thunder_dash": [0.07, 0.17, 0.3, 0.55], "shockwave_punch": [0.15, 0.27, 0.42, 0.8], "blink_strike": [0.03, 0.13, 0.3, 0.6], "skyfall": [0.1, 0.23, 0.4, 0.8],
	"worldpunch": [0.2, 0.33, 0.5, 0.9], "rocket_punch": [0.15, 0.3, 0.45, 0.7], "sky_uppercut": [0.2, 0.33, 0.6, 1.0], "bone_slam": [0.3, 0.57, 0.7, 1.0],
	"meteor_drop": [0.4, 0.8, 0.95, 1.2, 1.6], "frozen_fangs": [0.1, 0.27, 0.5, 0.9], "tidal_wave": [0.1, 0.33, 0.6, 1.0], "black_sun": [0.3, 1.5, 3.0, 3.6, 3.8],
	"dragons_breath": [0.13, 0.4, 0.9, 1.4], "flame_roar": [0.13, 0.3, 0.5, 0.8], "blinding_dawn": [0.07, 0.2, 0.4, 0.8], "shadow_daggers": [0.1, 0.27, 0.45, 0.8]}
const TIMED := [0.13, 0.5, 2.1, 4.0, "e.1", "e.5"]
var g
var p
var P
var out := ""
var cam: Camera3D = null


func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d


func _ready() -> void:
	var home: Vector2 = await _open()
	await _take(home)
	RenderingServer.render_loop_enabled = true
	Saves.delete_slot(4)
	print("SHOTS DONE ", out)
	get_tree().quit()


## a new game, down on the first floor (or outside), in the middle of its biggest room
func _open() -> Vector2:
	g = get_parent()
	out = _env("SHOTS_DIR", ProjectSettings.globalize_path("user://shots"))
	DirAccess.make_dir_recursive_absolute(out)
	Settings.S["quality"] = _env("SHOTS_QUALITY", "full"); Settings.apply(g)
	Settings.S["hitstop"] = false; Settings.S["musicVol"] = 0.0; Settings.S["dmgNums"] = false; Settings.S["hints"] = false
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4); g.talk_ui.no_intros = true
	await _wait(8)
	RenderingServer.render_loop_enabled = false   # (drawn only when a picture is taken)
	g.leave_town(1)
	await _wait(12)
	p = g.player; P = g.powers
	if _env("WHERE", "") == "wild":
		g.enter_wild(); await _wait(30)
		g.sky.tod = float(_env("TOD", "0.25")); g.sky.force_wx = "clear"
		p.x -= 60.0; await _wait(60)
	else:
		var big = null
		for r in g.dun.rooms:
			if big == null or r.w * r.h > big.w * big.h: big = r
		if big != null: p.x = big.x + big.w * 0.5; p.z = big.z + big.h * 0.5
	if g.hud: g.hud.visible = false
	return Vector2(p.x, p.z)


func _take(home: Vector2) -> void:
	var ids: Array = Array(_env("POWERS", "all").split(",", false))
	if ids == ["all"]: ids = Array(Powers.IDS).filter(func(i): return Powers.R[i].ty == "a")
	if _env("COST", "") != "":
		for id in ids: await _cost(id, home)
	elif ids == ["fists"]: await _fists(home)
	else: await _all(ids, home)


func _all(ids: Array, home: Vector2) -> void:
	var rows: Array = []
	for id in ids:
		for v in _env("VIEW", "fp").split(","):
			rows.append(await _one(id, v, home))
			if rows.size() == int(_env("ROWS", "4")): _sheet(rows)
	_sheet(rows)


## a hall's middle, foes before you, this power (and WORN) in your slots, nothing on its way
func _stage(id, home: Vector2, foes: int) -> void:
	_clear()
	P.S().eq = [null, null, null, null]; P.S().own = {}; P.reset()
	p.hp = p.max_hp; p.slow_t = 0.0; p.jy = 0.0; p.vy = 0.0
	p.hot.fill(null); p.lhand = null; p.hsel = 0
	if _env("HAND", "") != "": p.hot[0] = _weapon(_env("HAND", ""))
	p.sync_hands(); p.recompute()
	var w: Array = Array(_env("WORN", "").split(",", false))
	if id != null: w.push_front(id)
	for i in mini(4, w.size()): P.S().own[w[i]] = 5; P.S().eq[i] = w[i]
	P.touched()
	var dir := _open_dir(home, 9.0)
	var at := home
	while at.distance_to(home) < 3.0 and not g.dun.collide(at.x - dir.x * 0.4, at.y - dir.y * 0.4, 0.5): at -= dir * 0.3
	p.x = at.x; p.z = at.y; p.yaw = atan2(-dir.x, -dir.y); p.pitch = -0.1
	var rt := Vector2(-dir.y, dir.x)
	var spots := [[1.75, 0.0], [3.6, -1.1], [4.4, 1.2], [6.2, -0.4], [6.6, 1.9], [2.6, 1.9], [7.6, -2.0]]
	var body := ["goblin", "knight", "goblin", "cultist", "goblin", "goblin", "knight"]
	for i in mini(foes, spots.size()):
		var s: Vector2 = at + dir * float(spots[i][0]) + rt * float(spots[i][1])
		if g.dun.is_wall(s.x, s.y): continue
		var m: Array = DB.MONS.filter(func(x): return x.get("body", "") == body[i] and not x.get("elder", false) and str(x.get("el", "")) == "")
		var e = g.spawn(m[0], s.x, s.y)
		e.dormant = false; e.aggro = true; e.aware_t = 9.0; e.hp = 1e9; e.max_hp = 1e9; e.cd = 99.0; e.spd = 0.0; e.dmg = 0.01
		e.yaw = atan2(p.x - e.x, p.z - e.z)


func _one(id: String, view: String, home: Vector2) -> Array:
	await _stage(id, home, int(_env("FOES", "5")))
	_view(view)
	await _wait(20)   # (what it needs is built and warmed when it is put in its slot)
	var timed: bool = (Powers.R[id].do as Array).any(func(q): return q.k in ["on", "veil"])
	var tt: Array = TIMED if timed else WHEN.get(id, [0.1, 0.25, 0.45, 0.8])
	if _env("WHEN", "") != "": tt = Array(_env("WHEN", "").split(","))
	var row: Array = []; var t := 0.0
	if not P.use(0): print("NOT USED ", id)
	for w in tt:
		var over: bool = str(w).begins_with("e")
		var to := float(str(w).trim_prefix("e"))
		if over and (P.on.has(id) or g.spec.veil > g.spec.clock):
			if P.on.has(id): P.on[id].t = P.clock
			g.spec.veil = 0.0; t = 0.0
		while t < to - 0.001: t += 1.0 / FPS; await _wait(1); _keep()
		row.append(await _grab("%s %s %s" % [id, view, w]))
	_clear()
	await _wait(2)
	return row


func _keep() -> void:
	p.hp = p.max_hp
	if _env("PUNCH", "") == "1": p.stam = 1e6; p.try_fire(g, 0)
	for e in g.enemies: e.cd = 99.0


func _view(v: String) -> void:
	g.tp.on = v in ["tp", "front", "back"]
	if cam != null: cam.queue_free(); cam = null
	p.cam.make_current()
	if v == "down": p.pitch = -0.75
	if not v in ["front", "back"]: return
	cam = Camera3D.new(); cam.fov = 50.0; g.add_child(cam)
	var f := Vector3(-sin(p.yaw), 0, -cos(p.yaw)) * (1.0 if v == "front" else -1.0); var y := Wild.gy(p.x, p.z)
	cam.position = Vector3(p.x, y + 1.35, p.z) + f * 2.3 + Vector3(f.z, 0, -f.x) * 0.7
	cam.look_at(Vector3(p.x, y + 0.95, p.z)); cam.make_current()


## your hands: a row for each colour, at glow 0, .3, .7 and 1, then a punch at full glow
func _fists(home: Vector2) -> void:
	var rows: Array = []
	for w in _env("FISTS", "none,burning_knuckles,frost_knuckles,venom_touch,static_skin,golden_fist,stonebreaker").split(","):
		for v in _env("VIEW", "fp").split(","):
			await _stage(null if w == "none" else w, home, int(_env("FOES", "1")))
			_view(v)
			var row: Array = []
			for k in Array(_env("GLOW", "0,.3,.7,1").split(",")):
				P.looks.glow_test = float(k); P.chg = float(k) * P.charge_max()
				await _wait(24)
				row.append(await _grab("%s %s glow %s" % [w, v, k]))
			if _env("PUNCH", "1") == "1":
				for i in 2:
					p.wcd[0] = 0.0; p.stam = 1e6; p.try_fire(g, 0)
					await _wait([4, 9][i])
					row.append(await _grab("%s %s punch" % [w, v]))
					await _wait(14)
			P.looks.glow_test = -1.0
			rows.append(row)
			if rows.size() == int(_env("ROWS", "4")): _sheet(rows)
	_sheet(rows)


## what the first use of a power costs against its second, in ms: the call itself, the worst of the powers' own ticks, and (drawn by
## the real renderer) the worst whole frame
func _cost(id: String, home: Vector2) -> void:
	RenderingServer.render_loop_enabled = true
	await _stage(id, home, int(_env("FOES", "5")))
	await _wait(2)
	while not P.looks._warm.is_empty(): await _wait(1)   # (it is drawn once, tiny, while the power waits in its slot)
	p.stam = 1e6; p.try_fire(g, 0); await _wait(20)      # (an ordinary blow first: what a blow draws is not the power's cost)
	var s := "COST %-16s" % id
	for n in 2:
		var idle := 0.0
		for i in 6: idle += await _frame() / 6.0
		var t0 := Looks.us()
		P.cd.clear(); P.use(0)
		var call_ms := (Looks.us() - t0) / 1000.0
		var worst := 0.0
		for i in 24: worst = maxf(worst, await _frame()); _keep()
		s += "  %s use %5.2f  worst frame +%6.1f" % ["first" if n == 0 else "second", call_ms, worst - idle]
		if P.on.has(id): P.on[id].t = P.clock
		g.spec.veil = 0.0
		await _wait(20)
	print(s)
	RenderingServer.render_loop_enabled = false
	_clear()


func _frame() -> float:
	var t := Looks.us()
	await get_tree().process_frame
	return (Looks.us() - t) / 1000.0


func _weapon(part: String) -> Dictionary:
	var id := str({"sword": "Iron Sword"}.get(part, part))
	return DB.make_weapon(DB.weapon_by_name(id), 1, 0)


## the way with the most open floor from here
func _open_dir(from: Vector2, want: float) -> Vector2:
	var best := Vector2.RIGHT; var bl := -1.0
	for i in 32:
		var d := Vector2.from_angle(i * TAU / 32.0); var l := 0.0
		while l < want and not g.dun.collide(from.x + d.x * (l + 0.3), from.y + d.y * (l + 0.3), 0.55): l += 0.3
		if l > bl: bl = l; best = d
	return best


func _clear() -> void:
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	for q in g.eshots + g.pshots: q.mesh.queue_free()
	g.eshots.clear(); g.pshots.clear(); g.timers.clear(); g.msgs = []
	for f in g.fx: f.node.queue_free()
	g.fx.clear()
	P.on_clear()


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _grab(words: String) -> Image:
	RenderingServer.render_loop_enabled = true
	await _wait(2)   # (the picture is of the last whole frame)
	var im := get_viewport().get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	var w := int(_env("TILE", "520"))
	im.convert(Image.FORMAT_RGB8); im.resize(w, w * im.get_height() / im.get_width(), Image.INTERPOLATE_LANCZOS)
	print("SHOT ", words)
	return im


var _n := 0
## a sheet of these rows, then the list is empty again
func _sheet(rows: Array) -> void:
	if rows.is_empty(): return
	var cols := 0
	for r in rows: cols = maxi(cols, r.size())
	var s: Vector2i = rows[0][0].get_size()
	var im := Image.create(cols * s.x, rows.size() * s.y, false, Image.FORMAT_RGB8)
	for j in rows.size():
		for i in rows[j].size(): im.blit_rect(rows[j][i], Rect2i(Vector2i.ZERO, s), Vector2i(i * s.x, j * s.y))
	var f := out.path_join("%s_%d.png" % [_env("NAME", "powers"), _n]); _n += 1
	im.save_png(f); print("SHEET ", f)
	rows.clear()
