extends Node
## Play-test round 1 (22 Dec 2026): a lord's volley is one blow, the first floors' lords are gentler, holy shots don't heal
## bosses and summons are capped, your deepest floor counts as you play, a sack puts your weapon back in your hand, a
## punch lands when the fist does, arrows and thrown weapons fly as themselves, nothing waits where you arrive.
## Run: -- --playfix2test
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func mon(body: String) -> Dictionary:
	for m in DB.MONS:
		if m.body == body and not m.get("boss", false) and not m.get("elder", false) and str(m.get("el", "")) == "": return m
	return {}


func wpn(pat: String) -> Dictionary:
	var w := DB.make_weapon(DB.WEAPONS.filter(func(x): return x.pat == pat)[0], 1, 0)
	w.traits = []; w.mod = ""; w.ench = []; w.elems = []
	return w


func clear_foes() -> void:
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	for q in g.pshots + g.eshots: q.mesh.queue_free()
	for h in g.hazards: h.mesh.queue_free()
	g.pshots.clear(); g.eshots.clear(); g.hazards.clear()


## an open round room round you on this Depths floor
func arena() -> void:
	var p = g.player; var D = g.dun; var c := int(D.N / 2)
	for j in range(c - 12, c + 13):
		for i in range(c - 12, c + 13):
			if Vector2(i - c, j - c).length() <= 12.0: D.map[j * D.N + i] = 0; D.door_at.erase(j * D.N + i)
	p.x = c + 0.5; p.z = c + 0.5


func still(e: Enemy) -> Enemy:
	e.dormant = false; e.cd = 1e6; e.hp = 1e6; e.max_hp = 1e6
	return e


func _ready() -> void:
	g = get_parent()
	await frames(1)
	Saves.delete_slot(5); g.new_game(5); g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	# ---- where you arrive, and your deepest floor as you play
	var near := 0
	for f in [1, 2, 1, 2]:
		g.floor_n = f; g.leave_town(f) if g.in_town else g.start_floor()
		await frames(1)
		near += g.enemies.filter(func(e): return not e.dormant and Vector2(e.x - p.x, e.z - p.z).length() < 8.0).size()
	check(near == 0, "no monster starts beside you on floors 1-2 (%d)" % near)
	g.floor_n = 6; g.start_floor(); await frames(2)
	check(int(g.prog.get("best", 0)) == 6, "your deepest floor counts at once, not after a reload (%d)" % int(g.prog.get("best", 0)))
	check(g.deep.cleared() == 5, "standing on floor 6 means five floors are behind you")
	g.deep.on_cleared(6)
	check(g.deep.cleared() == 6, "and its guardian's fall makes it six")
	# ---- lords: softer on the first floors, one volley one blow
	g.floor_n = 1; g.start_floor(); await frames(2)
	var lord_hp: float = g.guard.max_hp; var lord_dmg: float = g.guard.dmg
	check(lord_hp < 420.0 and lord_dmg < 8.0, "floor 1's lord has %.0f health and hits for %.1f (429 and 7.9 before)" % [lord_hp, lord_dmg])
	clear_foes(); arena(); await frames(1)
	var lord = still(g.spawn(DB.make_guardian(1), p.x + 3.0, p.z)); lord.m.el = ""; lord.dmg = 10.0
	var base: float = 10.0 * 100.0 / (100.0 + float(p.st.get("def", 0.0)))
	p.hp = p.max_hp; p.burn = 0.0; p.pT = 0.0; p.inv = 0.0; p.dash_t = -1.0
	var hp0: float = p.hp
	for i in 13: g.e_proj(lord, Vector3(p.x + 0.1, Player.EYE - 0.25, p.z), Vector3(-0.1, 0, 0), {"el": ""})
	g._tick_eshots(0.01)
	var lost: float = hp0 - p.hp
	check(g.eshots.is_empty() and lost > base * 0.9 and lost < base * 3.0, "13 shots of one volley landing together do %.0f, not 130" % lost)
	lord.vol_t = -9.0; p.hp = p.max_hp
	# ---- soft fire, not hard balls
	var q = g.e_proj(lord, Vector3(p.x + 4.0, 1.0, p.z), Vector3.ZERO, {"tx": "flame", "flame": true, "el": "fire"})
	check(q.mesh is MeshInstance3D and q.mesh.mesh is QuadMesh and q.mesh.material_override.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "a dragon's fire is soft and see-through")
	clear_foes()
	# ---- holy shots heal ordinary monsters near the shooter, never a boss; summons are capped; a troll lord doesn't mend
	lord = still(g.spawn(DB.make_guardian(1), p.x + 3.0, p.z)); lord.hp = 1000.0
	var rat = still(g.spawn(mon("rat"), p.x + 3.0, p.z + 0.5)); rat.hp = 1000.0
	p.hurt_by(1.0, "holy", rat)
	check(lord.hp <= 1000.0 and rat.hp > 1000.0, "a holy shot heals the rat, not the lord (%.0f, %.0f)" % [lord.hp, rat.hp])
	for i in 6: g.summon(lord, "skull", 4)
	check(lord.kids <= 6 and g.enemies.filter(func(e): return e.minion).size() == lord.kids and lord.kids > 0, "a boss keeps at most 6 of its summons (%d)" % lord.kids)
	for e in g.enemies.filter(func(e2): return e2.minion): g.enemies.erase(e); e.queue_free()
	await frames(2)
	check(lord.kids == 0, "and may call more once they fall")
	clear_foes()
	# ---- a punch lands as the fist gets there
	for i in 9: p.hot[i] = null
	p.lhand = null; p.sync_hands()
	var gob = still(g.spawn(mon("goblin"), p.x + 1.0, p.z))
	p.yaw = -PI / 2.0; p.pitch = -0.1; p.rotation = Vector3(p.pitch, p.yaw, 0.0)
	await frames(1)
	for hand_i in [0, 1]:
		p.wcd = [0.0, 0.0]; p.swing = 0.0; p.lswing = 0.0; p.stam = p.stam_max(); p.exh = false
		gob.x = p.x + 1.0; gob.z = p.z; gob.kb = Vector2.ZERO
		var h0: float = gob.hp; var t0: float = g.time
		p.try_fire(g, hand_i)
		check(gob.hp == h0, "a %s punch does nothing at the click itself" % ["right", "left"][hand_i])
		while gob.hp == h0 and g.time - t0 < 1.0: await frames(1)
		check(gob.hp < h0 and g.time - t0 > 0.05 and g.time - t0 < 0.2, "and lands %.2f s later" % (g.time - t0))
	var puff = null
	for f in g.fx:
		if f.kind == "punch": puff = f.node
	check(puff != null and Vector2(puff.position.x - gob.x, puff.position.z - gob.z).length() < gob.cr + 0.2, "its puff is on the foe")
	clear_foes()
	# ---- what you shoot
	for pat in ["bow", "spear", "boomerang", "shuriken", "bolt"]:
		g.player_fire(wpn(pat))
		var s: Node3D = g.pshots.back().mesh
		var soft: bool = s is MeshInstance3D and s.mesh is QuadMesh
		check(soft == (pat == "bolt"), "a %s's shot is %s" % [pat, "a soft glow" if soft else "a real thing"])
	clear_foes()
	# ---- your sack gives back what your hands held
	var sw: Dictionary = p.hot[0] if p.hot[0] is Dictionary else wpn("slash")
	p.hot[2] = sw; p.hot[0] = null; p.hsel = 2; p.sync_hands()
	p.bag = [wpn("bow")]
	var nm := str(sw.name)
	g.graves.make("on floor 1")
	check(p.fists(), "you fall: your hands are empty")
	var G: Dictionary = JSON.parse_string(JSON.stringify(g.graves.list().back()))   # as a save would bring it back
	g.graves._recover(G)
	check(p.hot[2] is Dictionary and str(p.hot[2].name) == nm and not p.fists() and p.bag.size() == 1, "the sack puts your %s back in slot 3, the rest in your bag" % nm)
	print("PLAYFIX2TEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(0 if fails == 0 else 1)
