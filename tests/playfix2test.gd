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
	var near := 0; var hall := 99.0
	for f in [1, 2, 1, 2, 1, 2, 1, 2]:
		g.floor_n = f; g.leave_town(f) if g.in_town else g.start_floor()
		await frames(1)
		near += g.enemies.filter(func(e): return not e.dormant and Vector2(e.x - p.x, e.z - p.z).length() < 8.0).size()
		hall = minf(hall, Vector2(g.guard.x - p.x, g.guard.z - p.z).length())
	check(near == 0, "no monster starts beside you on floors 1-2 (%d)" % near)
	check(hall > 15.0, "nor is the lord's hall the next room: two steps, and its doors slammed behind you (its middle %.0f m off at the nearest)" % hall)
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
	g.gates.inside = {"theme": "ember_foundry"}
	check(g._summon_look(mon("skull")).name == "Ember Skull", "what is raised behind a gate belongs there")
	g.gates.inside = {}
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
	# ---- weapon pictures you can see in a small slot, drawn smoothly
	var faint: Array = []
	for w in DB.WEAPONS:
		var ic := ItemArt.icon(DB.make_weapon(w, 1))
		var im: Image = Image.load_from_file(ProjectSettings.globalize_path(ic.resource_path)) if ic != null else null
		if im == null: continue
		var n := 0
		for y in range(0, im.get_height(), 4):
			for xx in range(0, im.get_width(), 4):
				if im.get_pixel(xx, y).a > 0.4: n += 1
		if n < im.get_width() * im.get_height() / 16.0 * 0.05: faint.append(w.name)
	check(faint.is_empty(), "every weapon's picture fills enough of its slot (%s)" % [faint.slice(0, 5)])
	var big := ItemArt.icon(DB.make_weapon(DB.WEAPONS[0], 1))
	check(ItemArt.soft(big) is CanvasTexture and big.get_image().has_mipmaps(), "and is shrunk smoothly, not by dropping pixels")
	# ---- a Lemonade hunt says how strong its foe is
	g.enter_wild(); await frames(3)
	var hunts: Array = Lemonade.D.missions.filter(func(m): return m.goal is Dictionary and m.goal.t == "hunt" and g.lemon.danger(m) > 0)
	check(hunts.size() >= 5 and hunts.all(func(m): return g.lemon.danger_text(m).contains("Danger %d" % g.lemon.danger(m))), "hunts name their danger (%s)" % [hunts.map(func(m): return g.lemon.danger(m))])
	# ---- the pet wolf swims, it doesn't walk on the water
	var wt := Vector2.INF
	for d in range(10, 900, 6):
		for a2 in 24:
			var q2 := Vector2(p.x + cos(a2 / 24.0 * TAU) * d, p.z + sin(a2 / 24.0 * TAU) * d)
			if wt == Vector2.INF and g.wild.in_water(q2.x, q2.y) and g.wild.in_water(q2.x + 5, q2.y) and g.wild.in_water(q2.x, q2.y - 5): wt = q2
	if wt != Vector2.INF:
		g.prog.pet = {"kind": "wolf", "lv": 1, "xp": 0}
		p.x = wt.x; p.z = wt.y; g.pets.clear()
		for i in 60: g.pets.tick(0.05)
		check(g.pets.node != null and g.pets.node.position.y < Wild.gy(g.pets.px, g.pets.pz) - 0.2 if g.wild.in_water(g.pets.px, g.pets.pz) else true, "the pet wolf swims in the water, not on it")
		g.prog.erase("pet"); g.pets.clear()
	# ---- riding, your hands take the reins and let go of them to strike
	p.x = Wild.KX - 95.0; p.z = Wild.KZ + 24.0; p.hot[0] = wpn("slash"); p.hsel = 0; p.sync_hands()
	p.coins = 100000; g.mounts.build_stable("horse")
	var horse := Mounts.roll("horse"); g.mounts.rhc().horse.append(horse); g.mounts.rhc().act = horse.id
	g.mounts.call_mount(); await frames(3)
	for i in 20: g._update_view_model(0.05)
	var lift: float = maxf(g.vm_parts.rh.position.y, g.vm_parts.lh.position.y)
	check(g.mounts.riding() and g.rein_k == 1.0 and lift < -0.25 and g.vm_reins != null and g.vm_reins.straps.size() == 2, "riding, both hands rest low on the reins (%.2f)" % lift)
	var nobone := 0; var tack := 0; var hk: PackBeast = g.mounts.ride.w.R.pk
	hk.set_gear("tack_bridle", true)
	for m: MeshInstance3D in hk.skeleton.find_child("gear_tack_bridle", false, false).find_children("*", "MeshInstance3D", true, false):
		for b in m.skin.get_bind_count():
			tack += 1
			if m.skin.get_bind_name(b) != &"" and hk.skeleton.find_bone(m.skin.get_bind_name(b)) < 0: nobone += 1
	check(tack > 0 and nobone == 0, "the bridle asks for no bone the horse lacks (%d of %d)" % [nobone, tack])
	p.wcd = [0.0, 0.0]; p.stam = 100.0; p.try_fire(g, 0)
	for i in 4: g._update_view_model(0.03)
	check(g.rein_k < 0.5, "and come up to strike")
	g.mounts.dismount(true); await frames(2)
	for i in 20: g._update_view_model(0.05)
	check(g.rein_k == 0.0, "on foot again they are back in the guard")
	# ---- a road runs on across a chunk's border
	var cut := 0; var roads := 0
	var cj0 := int(Wild.KZ + 22) / Wild.CH; var ci0 := int(Wild.KX) / Wild.CH - 1
	for back in 4:
		var A0 := Wild.gen_data(ci0 - back, cj0); var B0 := Wild.gen_data(ci0 - back, cj0 + 1)
		Wild._shape(A0); Wild._shape(B0)
		for i in Wild.CH + 1:
			if A0.pm[Wild.CH * (Wild.CH + 1) + i] > 0.0: roads += 1
			if A0.pm[Wild.CH * (Wild.CH + 1) + i] != B0.pm[i]: cut += 1
	check(cut == 0 and roads > 0, "a road is the same from both sides of a chunk's border (%d corners)" % roads)
	# ---- town names are on boards, not floating
	var T: Dictionary = Realms.towns[0]
	g.roads.build_town(T)
	var boards: Array = g.roads.built[T.id].find_children("*", "Label3D", true, false).filter(func(l): return l.text.to_lower() == str(T.name).to_lower())
	check(not boards.is_empty() and boards.all(func(l): return l.billboard == BaseMaterial3D.BILLBOARD_DISABLED), "%s's name is on a sign over its lane" % T.name)
	print("PLAYFIX2TEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(0 if fails == 0 else 1)
