extends Node
## Pictures for the play-through fixes (batch 1), in the game's own renderer: a Depths fight with bare fists (the
## heart pickup's model, a damage number beside the foe, the fainter reach arc), a scatter gun (no nocked arrow), a
## bow (its arrow), and the swimming stroke (open hands, weapon put away).
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --fightfixshots
var g
var out := ""


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	await _wait(20)
	if g.tp.on: g.tp.toggle()
	var p = g.player
	# bare fists in town by day: the owner saw them pale and see-through here
	p.hot[0] = null; p.sync_hands()
	await _wait(12)
	await _shot("pf_0_town_fists")
	g.leave_town(1)
	await _wait(20)
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	g.msgs = []
	# the middle of the floor's biggest room (the lift you arrive by stands in the way at the start), a goblin 2.4 m
	# ahead on open floor, a heart between you
	var big = null
	for r in g.dun.rooms:
		if big == null or r.w * r.h > big.w * big.h: big = r
	if big != null: p.x = big.x + big.w * 0.5; p.z = big.z + big.h * 0.5
	var at := Vector2(p.x, p.z); var dir := Vector2.ZERO
	for k in 16:
		var a := k * TAU / 16.0
		var d := Vector2(cos(a), sin(a))
		if not g.dun.collide(p.x + d.x * 2.6, p.z + d.y * 2.6, 0.6) and g.dun.los(p.x, p.z, p.x + d.x * 2.6, p.z + d.y * 2.6): dir = d; break
	if dir == Vector2.ZERO: dir = Vector2(1, 0)
	var m: Dictionary = DB.MONS.filter(func(x): return x.body == "goblin" and not x.get("elder", false) and str(x.get("el", "")) == "")[0]
	var gob = g.spawn(m, at.x + dir.x * 2.4, at.y + dir.y * 2.4)
	gob.dormant = false; gob.aggro = true; gob.cd = 99.0; gob.spd = 0.0; gob.hp = 1e6; gob.max_hp = 1e6
	g.add_pickup("heart", at.x + dir.x * 1.9 - dir.y * 0.45, at.y + dir.y * 1.9 + dir.x * 0.45, {})
	p.yaw = atan2(-dir.x, -dir.y); p.pitch = -0.12
	p.hot[0] = null; p.sync_hands()
	p.swing = 0.3   # (the reach arc shows after a swing too)
	await _wait(30)
	g.hit(gob, 30.0, p.weapons[0])
	await _wait(4)
	await _shot("pf_1_depths_fists_heart_number")
	# a scatter gun: a gun, so no nocked arrow and a gripping right hand
	p.hot[0] = _weapon("scatter"); p.sync_hands()
	await _wait(12)
	await _shot("pf_2_scatter_gun")
	p.hot[0] = _weapon("bow"); p.sync_hands()
	await _wait(12)
	await _shot("pf_3_bow")
	# a staff: the left hand open to cast (the owner saw these look like skin while the fists looked flat)
	p.hot[0] = _weapon("bolt"); p.sync_hands()
	await _wait(12)
	await _shot("pf_5_staff")
	# swimming: open hands sweep, the weapon is put away
	p.hot[0] = _weapon("slash"); p.sync_hands()
	gob.dormant = true
	p.swim = true
	for i in 30:
		p.bobt += 0.35
		await _wait(1)
	await _shot("pf_4_swim_stroke")
	for i in 7:
		p.bobt += 0.5
		await _wait(1)
	await _shot("pf_4b_swim_reach")
	p.swim = false
	get_tree().quit()


func _weapon(pat: String) -> Dictionary:
	var L: Array = DB.WEAPONS.filter(func(w): return w.pat == pat)
	return DB.make_weapon(L[0], 3, int(L[0].rar)) if not L.is_empty() else {}


func _wait(n: int) -> void:
	for i in n:
		g.player.hp = g.player.max_hp
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot " + name)
