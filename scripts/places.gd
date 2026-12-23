class_name Places
extends Node3D
## Caves, ruins and houses out in the wild lands (port of the cave mouths and caveWalk, the ruins' chests and
## guardians, and homeMesh/homeClaim/homeSign with the house's chest and bed).
## Walk into a cave's tunnel to go inside (the cave itself is built by Game.enter_cave). A ruin keeps a gold
## chest watched by guardians; it fills again after 30 minutes. A house can be claimed: its chest opens your
## Vault and its bed lets you sleep till morning or nightfall.

const RUINRESP := 30.0 * 60.0
const HROOF := {"plains": "#9a3a2a", "forest": "#3a5a2a", "frost": "#5a6a80", "hell": "#3a1a1a", "divine": "#d8c070", "desert": "#c8743a"}

var g
var built := {}          # "c:<id>" / "r:<id>" / "h:<id>" -> Node3D
var stations: Array = [] # {key, n, x, z, home}
var ruin_on := {}        # ruin id -> true while its chest and guardians are out
var _mats := {}


const SURFC := {"5a3a22": "wood", "6a4a2a": "wood"}

func _m(c: Color, emit := false, surf := "") -> StandardMaterial3D:
	if surf != "": return Art.surface(surf, Dungeon.tint(c), 0.45)
	if not emit and SURFC.has(c.to_html(false)): return Art.surface(SURFC[c.to_html(false)], Color.WHITE, 0.5)
	var key := c.to_html() + str(emit)
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new(); m.albedo_color = c
	if emit: m.emission_enabled = true; m.emission = c
	_mats[key] = m
	return m


func _box(par: Node3D, s: Vector3, p: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s; mi.mesh = bm; mi.material_override = m; mi.position = p; HouseKit.stand(mi); par.add_child(mi)
	return mi


func _label(par: Node3D, t: String, p: Vector3, c: Color, px := 0.005) -> Label3D:
	var l := Label3D.new(); l.font = UIFont.body(); l.text = t; l.modulate = c; l.outline_size = 12; l.font_size = 56; l.pixel_size = px
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.position = p; par.add_child(l)
	return l


func home_owned(id: String) -> bool:
	return g.prog.get("homes", {}).has(id)


func tick(dt: float) -> void:
	var p = g.player
	for c in Realms.caves:
		_near("c:" + c.id, Vector2(c.x, c.z), func(): _build_cave(c))
	for r in Realms.ruins:
		_near("r:" + r.id, Vector2(r.x, r.z), func(): _build_ruin(r))
		var d := Vector2(p.x - r.x, p.z - r.z).length()
		if d < g.far_off() and not ruin_on.has(r.id) and not Wild.deep: _ruin_start(r)
		elif d > 90.0 and ruin_on.has(r.id): _ruin_stop(r)
	for h in Realms.homes:
		_near("h:" + h.id, Vector2(h.x + 5, h.z + 5), func(): _build_home(h))
		if built.has("h:" + h.id) and g.time - float(h.get("dT", -99.0)) > 15.0 and Vector2(p.x - h.x - 5, p.z - h.z - 5).length() < 30.0: decor(h)
	for f in Realms.forges:
		_near("f:" + f.site, Vector2(f.x, f.z), func(): _build_forge(f))
		if Vector2(p.x - f.x, p.z - f.z).length() < 45.0 and not g.prog.get("forgeSites", {}).has(f.site):
			if not g.prog.has("forgeSites"): g.prog.forgeSites = {}
			g.prog.forgeSites[f.site] = true
			g.say("%s: you found one of the great forges of the world." % Forge.SITE[f.site].n, Color(Forge.SITE[f.site].col)); Sfx.play("stairs")
	for k in built:
		if k.begins_with("f:"):
			var gl = built[k].get_meta("glow")
			if gl: gl.scale = Vector3.ONE * (1.0 + sin(g.time * 6.0 + built[k].position.x) * 0.08)
	# walking into a cave's tunnel takes you inside (caveWalk); a coach or cart that rolls past its mouth takes you on
	if not Wild.deep and p.jy < 0.5 and not g.transport.busy():
		for c in Realms.caves:
			if abs(p.z - c.z) > 4.0 or abs(p.x - c.x - 0.5) > 3.0: continue
			if abs(p.x - (c.x + 0.5)) < 1.6 and p.z < c.z - 0.55 and p.z > c.z - 2.2:
				g.enter_cave(c); return


func _near(key: String, at: Vector2, make: Callable) -> void:
	var d := Vector2(g.player.x - at.x, g.player.z - at.y).length()
	if not built.has(key) and d < 150.0 and g.turn(): make.call()
	elif built.has(key) and d > 220.0:
		built[key].queue_free(); built.erase(key)
		Interiors.drop(key)
		stations = stations.filter(func(s): return s.get("bkey", "") != key)


func clear() -> void:
	for k in built:
		built[k].queue_free()
		Interiors.drop(k)
	built.clear(); stations.clear()
	for id in ruin_on.keys():
		for e in g.enemies.duplicate():
			if e.get_meta("ruin", "") == id: g.enemies.erase(e); e.queue_free()
	ruin_on.clear()


## the cave mouth: a rock lintel over the tunnel, torches, darkness inside and a signpost
func _build_cave(c: Dictionary) -> void:
	var n := Node3D.new(); n.position = Vector3(c.x + 0.5, Wild.gy(c.x, c.z + 4), c.z + 0.5); add_child(n); built["c:" + c.id] = n
	var B: Dictionary = Wild.WBIO[c.bk]
	var rock := _m(Color(B.rock).darkened(0.2), false, "rock")
	_box(n, Vector3(3.6, 1.2, 7.4), Vector3(0, 2.9, 1.2), rock)
	for sx in [-1.7, 1.7]: _box(n, Vector3(0.4, 2.6, 7.4), Vector3(sx, 1.3, 1.2), rock)
	_box(n, Vector3(3.0, 2.4, 0.2), Vector3(0, 1.2, -2.4), _m(Color("#050304")))
	for sx in [-1.3, 1.3]:
		var l := OmniLight3D.new(); l.light_color = Color("#ffa050"); l.light_energy = 1.2; l.omni_range = 6.0; l.position = Vector3(sx, 1.9, 4.6); n.add_child(l)
		_box(n, Vector3(0.07, 0.5, 0.07), Vector3(sx, 1.55, 4.7), HouseKit.mat("nature/bark_oak"))
		var fl := Dungeon.flame(); fl.position = Vector3(sx, 1.95, 4.7); n.add_child(fl)
	Signs.post(n, "Cave", Vector3(2.7, Wild.gy(c.x + 3.2, c.z + 6.1) - n.position.y, 5.6), 0.0, Color("#e8d8b0"), 1.0)


## a ruin: its chest and guardians come out when you're near
func _build_ruin(r: Dictionary) -> void:
	var n := Node3D.new(); n.position = Vector3(r.x + 0.5, 0, r.z + 0.5); add_child(n); built["r:" + r.id] = n


func _ruin_start(r: Dictionary) -> void:
	ruin_on[r.id] = true
	var opened := float(g.prog.get("ruins", {}).get(r.id, -1e12))
	if Time.get_unix_time_from_system() - opened < RUINRESP: return
	g.add_chest(r.x + 0.5, r.z + 0.5, 1)
	g.pickups[-1].ruin = r.id
	# two or three guardians of the land, stronger than the monsters around
	var lv: int = Wild.level_at(r.x, r.z) + 4
	var B: Dictionary = Wild.WBIO[r.bk]
	var pool: Array = DB.MONS.filter(func(m): return not m.get("boss", false) and m.get("elder", false) and int(m.get("minF", 1)) <= max(lv, 6) and m.body in B.bodies)
	if pool.is_empty(): pool = DB.MONS.filter(func(m): return not m.get("boss", false) and m.body in B.bodies)
	var f0: int = g.floor_n
	g.floor_n = lv
	for k in 2 + randi() % 2:
		var a := k * TAU / 3.0
		var ga := SafeZone.out(g, Vector2(r.x + 0.5 + cos(a) * 3.5, r.z + 0.5 + sin(a) * 3.5))   # a ruin beside a village: its guardians stand off
		var e = g.spawn(pool.pick_random(), ga.x, ga.y)
		e.set_meta("ruin", r.id); e.set_meta("lv", lv)
	g.floor_n = f0


func _ruin_stop(r: Dictionary) -> void:
	ruin_on.erase(r.id)
	for e in g.enemies.duplicate():
		if e.get_meta("ruin", "") == r.id: g.enemies.erase(e); e.queue_free()
	for c in g.pickups.duplicate():
		if c.get("ruin", "") == r.id: c.node.queue_free(); g.pickups.erase(c)


## a ruin's chest was opened: it fills again in 30 minutes
func ruin_opened(id: String) -> void:
	if not g.prog.has("ruins"): g.prog.ruins = {}
	g.prog.ruins[id] = Time.get_unix_time_from_system()


## a claimable house's walk-in plan (task 59, package C; Realms._home_ops under its mutex): thin walls round the old
## 8×8 room (inner faces where the old wall ring's were, so the chest, bed, table, trophies and rack keep their places)
## and a double door in the south wall's old two-tile gap. Kept here by "h:<id>", never on Realms.homes.
static var plans := {}


static func lay_home(id: String, x: int, z: int) -> void:
	var R: Dictionary = (Interiors.data().get("roads", {}) as Dictionary).get("home", {})
	var t: float = float((Interiors.data().get("roads", {}) as Dictionary).get("wall_t", 0.3))
	var e: float = float(R.get("inset", 0.7))   # 1.0 - t: the wall's inner face on the old ring's
	var P := Interiors.plan("h:" + id, x + e, z + e, 10.0 - 2.0 * e, 10.0 - 2.0 * e, "s", {"t": t, "gap": float(R.get("gap", 1.8)), "set": str(R.get("set", "bare")), "seed": hash(id)})
	Interiors.stamp_wild(P)
	plans["h:" + id] = P


## a house: its walk-in shell, bed, chest, table and its sign (homeMesh)
func _build_home(h: Dictionary) -> void:
	var key = "h:" + h.id
	var n := Node3D.new(); n.position = Vector3(h.x, 0, h.z); add_child(n); built[key] = n
	var P: Dictionary = plans.get(key, {})
	if not P.is_empty():   # the shell is drawn in world space under the house's node (which sits at the plot's corner)
		var sh := Node3D.new(); sh.name = "shell"; sh.position = Vector3(-h.x, 0, -h.z); n.add_child(sh)
		var H := Interiors.shell(sh, P, 0.0, {"roof": Color(HROOF.get(h.bk, "#9a3a2a")), "wall": Color("#d8cbb0"), "iron": true})
		Interiors.add(key, H)
	Interiors.furniture(n, [{"k": "chest", "size": Vector3(1.1, 0.55, 0.62), "xf": Transform3D(Basis(), Vector3(5, 0, 1.6))},
		{"k": "bed", "size": Vector3(1.2, 0.55, 2.2), "xf": Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(2.2, 0, 2.2))},
		{"k": "table", "size": Vector3(1.4, 0.78, 0.8), "xf": Transform3D(Basis(), Vector3(7.6, 0, 1.5)), "top": "candle"}], {"seed": hash(h.id)})
	_sign(h)
	stations.append({"key": "hclaim", "n": "", "x": h.x + 5.0, "z": h.z + 10.8, "home": h, "bkey": key})
	stations.append({"key": "hchest", "n": "", "x": h.x + 5.0, "z": h.z + 2.5, "home": h, "bkey": key})
	stations.append({"key": "hbed", "n": "", "x": h.x + 2.2, "z": h.z + 3.4, "home": h, "bkey": key})
	stations.append({"key": "hgard", "n": "", "x": h.x + 11.4, "z": h.z + 6.6, "home": h, "bkey": key})
	decor(h)


## a house you own shows your story (homeDecor): a trophy for every Titan you have killed along the back wall,
## the weapons in your Vault on a rack, your highprince's banner once you are his Sworn Shield, and a garden
func decor(h: Dictionary) -> void:
	var n = built.get("h:" + h.id)
	if n == null or not is_instance_valid(n): return
	var old = n.get_node_or_null("Decor")
	if old: n.remove_child(old); old.queue_free()
	h.dT = g.time
	if not home_owned(h.id): return
	var D := Node3D.new(); D.name = "Decor"; n.add_child(D)
	var wood := HouseKit.mat("world/old_timber", Color("#b09880"))
	var T: Array = []
	for t in Realms.TITANS:
		if Realms.titan_at(g, t.id) > -1e11: T.append(t)
	for i in mini(8, T.size()):
		var x := 1.6 + i * 0.95
		_box(D, Vector3(0.7, 0.55, 0.08), Vector3(x, 2.1, 1.06), HouseKit.mat("world/planks", Color("#e0c4a4")))
		var bs := MeshInstance3D.new(); var bm := SphereMesh.new(); bm.radius = 0.19; bm.height = 0.38; bm.radial_segments = 24; bm.rings = 12; bs.mesh = bm   # a boss of iron in the Titan's colour
		bs.material_override = HouseKit.mat("world/iron", Color(str(T[i].get("c", "#c0c0c0"))) * 1.7); bs.scale.z = 0.42; bs.position = Vector3(x, 2.17, 1.1); D.add_child(bs)
		if i < 4:   # on a small plate under the trophy
			var tl := _label(D, str(T[i].name).trim_prefix("The ").split(" ")[0].split(",")[0].to_upper(), Vector3(x, 1.93, 1.105), Color("#f6cf4e"), 0.0016)
			tl.billboard = BaseMaterial3D.BILLBOARD_DISABLED; tl.outline_size = 4
	# the weapon rack on the east wall: what you keep in your Vault
	for yy in [1.1, 2.0]: _box(D, Vector3(0.2, 0.12, 2.6), Vector3(8.7, yy, 4.6), wood)
	var ws: Array = g.vault.filter(func(it): return it is Dictionary and it.get("cat", "") == "atk").slice(0, 4)
	for i in ws.size():
		var pm := ItemArt.display_model(ws[i], 1.05)   # the art pack's model (Batch 5), standing in the rack
		if pm != null:
			pm.position = Vector3(8.5, 1.55, 3.6 + i * 0.66); D.add_child(pm); continue
		var kind := Art.weapon_kind(ws[i]); var mesh := Art.weapon_mesh(ws[i], kind)
		if mesh == null: continue
		var Dd := Art.weapon_data(kind); var sz: Vector3 = Dd.hi - Dd.lo
		var mi := MeshInstance3D.new(); mi.mesh = mesh
		var k := 1.05 / maxf(0.01, maxf(sz.x, maxf(sz.y, sz.z)))
		mi.scale = Vector3.ONE * k
		mi.position = Vector3(8.5, 1.0 - Dd.lo.y * k, 3.6 + i * 0.66)
		D.add_child(mi)
	# your highprince's banner
	for C in Realms.camps:
		if g.shattered and g.shattered.pr_tier(C.id) >= 4:
			Interiors.furniture(D, [{"k": "banner", "size": Vector3(1.24, 1.76, 0.1), "xf": Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(1.06, -0.35, 5.0))}], {"wool": Color(str(C.c))})
			break
	# the garden outside the east wall: dug earth in a timber edge, its plants tall when they are ripe
	_box(D, Vector3(2.2, 0.15, 3.0), Vector3(11.4, 0.08, 5.0), HouseKit.mat("world/dirt", Color(1.15, 1.0, 0.86)))
	for s in [-1.0, 1.0]:
		_box(D, Vector3(0.12, 0.26, 3.24), Vector3(11.4 + s * 1.16, 0.13, 5.0), wood)
		_box(D, Vector3(2.2, 0.26, 0.12), Vector3(11.4, 0.13, 5.0 + s * 1.56), wood)
	var crop := WorldArt.model("flax_stage3" if garden_n(h) > 0 else "flax_stage1")
	for i in 6:
		var pl := MeshInstance3D.new(); pl.mesh = crop; pl.rotation.y = i * 1.3; pl.scale = Vector3.ONE * 0.85
		pl.position = Vector3(10.85 + (i % 2) * 1.1, 0.15, 4.0 + (i / 2) * 1.0); D.add_child(pl)


## the garden ripens every 20 minutes, up to three harvests (homeGardenN)
func garden_n(h: Dictionary) -> int:
	var t: float = float(g.prog.get("hg", {}).get(h.id, 0.0))
	if t <= 0.0: return 1
	return mini(3, floori((Time.get_unix_time_from_system() - t) / 1200.0))


func _sign(h: Dictionary) -> void:
	var n = built.get("h:" + h.id)
	if n == null: return
	if n.has_node("Sign"): n.get_node("Sign").free()
	var own := home_owned(h.id)   # a signpost beside the door
	Signs.post(n, ("Your house: " + h.name) if own else (h.name + "  ·  free to claim"), Vector3(7.0, Wild.gy(h.x + 7.0, h.z + 10.9), 10.9), 0.0,
		Color("#8aff9a") if own else Color("#f6cf4e"), 2.2).name = "Sign"


## a great forge: a stone hearth under a broken arch, its crystal burning in the land's colour
func _build_forge(f: Dictionary) -> void:
	var st: Dictionary = Forge.SITE[f.site]
	var col := Color(st.col)
	var n := Node3D.new(); n.position = Vector3(f.x + 0.5, Wild.gy(f.x, f.z), f.z + 0.5); add_child(n); built["f:" + f.site] = n
	var stone := _m(col.darkened(0.6), false, "rock")
	_box(n, Vector3(7, 0.4, 6), Vector3(0, 0.2, 0), stone)
	_box(n, Vector3(3.0, 1.4, 2.0), Vector3(0, 1.1, -1.2), stone)          # the hearth
	_box(n, Vector3(1.0, 4.5, 1.0), Vector3(-2.6, 2.6, -1.8), stone)       # the arch's pillars
	_box(n, Vector3(1.0, 3.6, 1.0), Vector3(2.6, 2.2, -1.8), stone)
	_box(n, Vector3(6.2, 0.8, 1.0), Vector3(-0.4, 5.0, -1.8), stone)
	Interiors.furniture(n, [{"k": "anvil", "size": Vector3(0.63, 0.76, 0.4), "xf": Transform3D(Basis.from_scale(Vector3.ONE * 1.25), Vector3(1.0, 0.4 - HomeKit.FLOOR, 1.0))}])
	var gl := Node3D.new(); gl.position = Vector3(0, 1.8, -1.2); n.add_child(gl); n.set_meta("glow", gl)
	var cr := MeshInstance3D.new(); cr.mesh = WorldArt.base_mesh("crystal_cluster_a"); cr.material_override = WorldArt.crystal_mat(col, 3.0); cr.scale = Vector3.ONE * 1.3; gl.add_child(cr)
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = 2.0; l.omni_range = 12.0; l.position = Vector3(0, 2.6, -0.6); n.add_child(l)
	Signs.board(n, st.n, Vector3(-0.4, 5.0, -1.26), 0.0, col.lightened(0.3), 4.2, 0.6)   # on the arch's lintel
	stations.append({"key": "rforge", "n": st.n, "x": f.x + 0.5, "z": f.z + 2.4, "site": f.site, "bkey": "f:" + f.site, "home": {}})


func near_station():
	var best = null; var bd := 1.8
	for s in stations:
		var d := Vector2(s.x - g.player.x, s.z - g.player.z).length()
		if d < bd: bd = d; best = s
	return best


func prompt(s: Dictionary) -> String:
	if s.key == "rforge": return "forge at " + s.n
	var own := home_owned(s.home.id)
	match s.key:
		"hclaim": return ("enter " if own else "claim ") + s.home.name
		"hchest": return "open your chest (the Vault)" if own else "the chest is locked"
		"hgard": return ("harvest the garden" if garden_n(s.home) > 0 else "the garden isn't ripe yet") if own else "a garden plot (claim the house first)"
		_: return Aldmoor.bed_does(g) if own else "the bed isn't yours"


func use(s: Dictionary) -> void:
	if s.key == "rforge": g.forge_ui.open(s.site); return
	var h: Dictionary = s.home
	var own := home_owned(h.id)
	match s.key:
		"hclaim":
			if own: g.say("This is your house. Its chest opens your Vault, and its bed lets you sleep till morning or nightfall.", Color("#8aff9a")); return
			if not g.prog.has("homes"): g.prog.homes = {}
			g.prog.homes[h.id] = true
			_sign(h); decor(h); Sfx.play("stairs")
			g.say("%s is yours! Its chest opens your Vault, and its bed lets you sleep till morning or nightfall." % h.name, Color("#8aff9a"))
			g.save_now()
		"hchest":
			if not own: g.say("The chest is locked. Claim the house first.", Color("#ffb070")); return
			g.inv_vault = true; g.inv.open()
		"hbed":
			if not own: g.say("This isn't your bed. Claim the house first.", Color("#ffb070")); return
			g.say(Aldmoor.sleep(g), Color("#ffe8a0"))   # your own bed leaves you Well Rested (homeBed)
			g.save_now()
		"hgard":
			if not own: g.say("Claim this house first.", Color("#ffb070")); return
			var n := garden_n(h)
			if n <= 0:
				var t: float = float(g.prog.get("hg", {}).get(h.id, 0.0))
				g.say("Nothing is ripe yet. Come back in %d minutes." % maxi(1, ceili((1200.0 - (Time.get_unix_time_from_system() - t)) / 60.0)), Color("#cbb898")); return
			var got: Array = []
			for i in n * 2:
				var m: Dictionary = g.craft.roll_mat(float(Wild.level_at(h.x, h.z)), str(h.get("bk", "plains")))
				if not m.is_empty(): g.craft.add_mat(m.id); got.append(m.n)
			if not (g.prog.get("hg") is Dictionary): g.prog.hg = {}
			g.prog.hg[h.id] = Time.get_unix_time_from_system()
			decor(h); Sfx.play("coin")
			g.say("You harvest the garden: %s." % ", ".join(got), Color("#8ad070"))
