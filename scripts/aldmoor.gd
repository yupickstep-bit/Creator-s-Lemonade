class_name Aldmoor
extends RefCounted
## Aldmoor in full (port of the original's v127 stage H "Aldmoor by district", the Royal Housing Office (RH,
## RPRICE, RFURN, rOffice, rAct), house interiors (rRoom), the Adventurers' Hall (RADV, RADVF), the castle,
## Well Rested (homeBed), Lower Aldmoor (ORQLOW) and the Outer Ward (inWard)):
## - Districts: the Plaza, Market Row, the Gate Ward, Castle Square and the South Ward, dressed with market
##   stalls, lamp posts and training dummies by the Hall (the graveyard by Lefisha's shrine was taken out: owner,
##   21 Dec 2026, "remove the graves in the middle of castle town").
## - Doors into Castle Aldmoor (the Great Hall: the throne, the court), the Adventurers' Hall (the guild's
##   tables, where its adventurers trade tips, and the Guild Master's board) and your own house. Each is a pair of
##   leaves in a real doorway (DoorKit): they open as you walk up and walking through takes you in or out, no key.
## - The Royal Housing Office: build a Cottage in the style you like or buy a Townhouse, grow it into a Manor
##   and a Great Keep, and furnish it: chests, your own forge, a garden plot, a fireplace, and things to look at.
##   Your house is where you wake up. Sleeping in your own bed leaves you Well Rested.
## - Outside the West Gate: the Outer Ward (no monsters come this close to the walls) and Lower Aldmoor, the
##   cheaper town along the road west, with the Gatehouse Rest, a carter and a roadside shrine.

const TIERS := [[0, 0], [8, 7], [12, 8], [18, 10], [26, 12]]
const TN := ["", "Cottage", "Townhouse", "Manor", "Great Keep"]
const CH_MAX := [0, 2, 3, 5, 6]
const STYLES := {"timber": {"n": "Timber", "wall": "#efe2c8", "floor": "#b08a60"}, "stone": {"n": "Stone", "wall": "#cfc6b8", "floor": "#a89a88"},
	"elven": {"n": "Elven", "wall": "#e4f0d8", "floor": "#8aa070"}, "dwarven": {"n": "Dwarven", "wall": "#c8b8a0", "floor": "#8a7a6a"}}
const PRICE := {"build": 1500, "buy": 4000, "up": [0, 0, 3000, 8000, 20000], "style": 500, "chest": 500, "forge": 2500, "garden": 900, "rack": 400, "trophy": 600,
	"rug": 150, "banner": 200, "plant": 120, "fire": 450, "shelf": 350}
const FURN := [["chest", "Storage chest", "Opens your Vault from home: it keeps your things even when you die."], ["forge", "Your own forge", "An anvil and a forge: work metal at home."],
	["garden", "Garden plot", "Grows materials while you are away (a harvest every 20 minutes)."], ["fire", "Fireplace", "A warm fire: resting by it gives +2 regen for 20 minutes."],
	["rack", "Weapon rack", "Shows off your weapons."], ["trophy", "Trophy wall", "Banners of the great beasts you have slain."], ["shelf", "Bookshelf", "Shelves of the books you have read."],
	["rug", "Rug", "A rug for the floor."], ["banner", "Aldmoor banners", "Blue and gold, by the door."], ["plant", "Potted plants", "A little green."]]
## the guild's adventurers in the Hall, with the tips they trade (RADVF)
const ADV := [["Sela the Red", "#c84a3a", ["Elders are slower than they look, and they always carry something good.", "When a floor's guardian roars, back into a corridor. They cannot surround you there.", "I sold three swords to buy one shield. Best trade I ever made."]],
	["Brother Okon", "#8a6a3a", ["Magic grows stronger the more you use it.", "Lefisha answers prayers at her shrine in the plaza. Feed your Faith.", "Pray if you like. Then sharpen your blade anyway."]],
	["Dagrun Ironfoot", "#6a6a72", ["A forged blade wears down. Mend it before it breaks, or it hits for half.", "Keep your best things in the Vault. Death takes the rest, for ten minutes.", "Master Brandt teaches the hammer. Listen to him; he is never wrong, which is annoying."]],
	["Mira Quickhand", "#3a6a5a", ["The guild board changes. Check it whenever you are back in town.", "Out past the gates, wild horses graze in herds. Ride one long enough and it is yours.", "I once saw a unicorn in the Celestial Heights. Nobody believes me. You will."]],
	["Old Harl", "#7a6a5a", ["Alpha monsters have red eyes and hit like a cart of stones. Their loot is worth it.", "Every monster might drop a material. The shiny ones are the rare ones.", "Every fifth floor of the Depths has a boss. Bring potions. Bring two more than that."]],
	["Wilda Thorncroft", "#3a4a8a", ["Dragons live in the burning lands. Taming one takes a steady hand and longer than you think.", "Buy a stable before you go hunting creatures, or they leave when you get down.", "A house in Aldmoor is where you wake. Furnish it well."]]]
## the doors in Aldmoor's walls: only the Old Kings' Hall's now (in the north wall, by Market Row; Part 39). The castle, the
## Adventurers' Hall, your house and the Gilded Lemon are real buildings in the streets (Town; task 59).
const DOORS := {"kings": {"n": "Old Kings' Hall", "x": 34.5, "z": 3.7, "face": Vector3(34.5, 1.3, 3.06), "yaw": PI}}
## the doors that stand in the town's own walls: [opening width, opening height, model (assets/models/props), a timber
## porch (true) or a stone passage]. Town cuts each out of its wall; `door` builds the passage and hangs the leaves.
const DOORW := {"kings": [1.8, 2.3, "hall_doors", false]}
const PASSAGE := 2.6   # how far a wall door's passage runs into the 3 m wall
## the way out of the Old Kings' Hall, seen from inside: [model, its scale, a timber porch (true) or stone]
const EXITS := {"kings": ["hall_doors", 1.0, false]}
## the models' own openings (tools/art_kit/scripts/props_v2.py wall_doors): [width, height]
const MODELW := {"hall_doors": [1.8, 2.3], "house_doors": [1.4, 2.1], "castle_doors": [2.4, 2.9]}
## Lower Aldmoor, along the road west of the gate (ORQLOW: offsets from the gate)
const LOW_HOUSES := [[-6, -11, 7, 6], [-18, -12, 6, 6], [-30, -11, 8, 6], [-43, -12, 6, 6], [-8, 6, 6, 6], [-20, 6, 8, 6], [-33, 6, 6, 6], [-45, 6, 7, 6], [-56, -11, 7, 6], [-57, 6, 6, 5]]
const LOW_FOLK := [["Old Maren", "who keeps the Gatehouse Rest", -8.5, -3.6, "#a87a5a", "f", ["Inside the walls they call this the mud end. We call it Lower Aldmoor, and the rent is a third.", "Coaches leave from the post by the gate. If you are going far, go on a full stomach."]],
	["Corwen the carter", "waiting on a load", -24.0, 3.4, "#7a6a3a", "m", ["There is new country east of the desert now, they say. Statues you can see from a day off.", "I would not take a wagon there. The lakes are the wrong shape."]],
	["Sister Pell", "of the roadside shrine", -40.0, -3.4, "#e8e0d0", "f", ["People stop here who are not ready to go in through the gate, or not ready to go home. Either is all right."]]]


static func rh(g) -> Dictionary:
	var R = g.prog.get("rh")
	if not (R is Dictionary): R = {"tier": 0, "style": "timber", "f": {}, "gT": 0.0}; g.prog.rh = R
	if not (R.get("f") is Dictionary): R.f = {}
	return R


static func district(x: float, z: float) -> String:
	return AldmoorMap.district(x, z)


# ---------------------------------------------------------------- the Royal Housing Office (rOffice, rAct)

static func pay(g, n: int) -> bool:
	if g.player.coins < n: return false
	g.player.coins -= n
	Sfx.play("coin")
	return true


static func act(g, a: String, arg := "") -> String:
	var R := rh(g)
	match a:
		"build":
			if int(R.tier) > 0: return ""
			if not pay(g, PRICE.build): return "Not enough coins."
			R.tier = 1; R.style = arg
			return "The masons get to work, and by evening your %s Cottage stands on its plot by the south wall. You will wake up here from now on." % STYLES[arg].n
		"buy":
			if int(R.tier) > 0: return ""
			if not pay(g, PRICE.buy): return "Not enough coins."
			R.tier = 2; R.style = "stone"
			return "You sign the deed: the Townhouse is yours. You will wake up here from now on."
		"up":
			if int(R.tier) <= 0 or int(R.tier) >= 4: return ""
			if not pay(g, PRICE.up[int(R.tier) + 1]): return "Not enough coins."
			R.tier = int(R.tier) + 1
			return "Your house grows into a %s." % TN[R.tier]
		"style":
			if int(R.tier) <= 0 or arg == R.style: return ""
			if not pay(g, PRICE.style): return "Not enough coins."
			R.style = arg
			return "Your house is restyled: %s." % STYLES[arg].n
		"furn":
			if int(R.tier) <= 0: return "Build or buy a house first."
			var mx: int = CH_MAX[int(R.tier)] if arg == "chest" else 1
			if int(R.f.get(arg, 0)) >= mx: return "You have as many as your house will hold."
			if not pay(g, PRICE[arg]): return "Not enough coins."
			R.f[arg] = int(R.f.get(arg, 0)) + 1
			for f in FURN:
				if f[0] == arg: return "%s delivered to your house." % f[1]
	return ""


# ---------------------------------------------------------------- Well Rested, the fireplace and the garden (homeBed)

## evening or night: whoever lies down now sleeps until morning
static func late(g) -> bool: return g.sky.tod > 0.5 or g.sky.tod < 0.02


## you can sleep a day away once you have been up a while (homes.json `rest`): wishes, prayers and builders count days, and
## two beds in a row would hand them out by the minute
static func tired(g) -> bool:
	var up: float = g.sky.dayn + g.sky.tod - float(g.life.get("slept", -1.0))
	return up < 0.0 or up >= float(Interiors.data().rest.up)


## what lying down in a bed of yours does now, as its prompt says it: by day you nap, and lying down again straight after
## you sleep until nightfall
static func bed_does(g) -> String:
	if late(g): return "sleep until morning"
	var Z: Dictionary = Interiors.data().rest
	return "sleep until nightfall" if tired(g) and float(g.people.buffs.get("rest", 0.0)) > float(Z.well_s) - float(Z.again_s) else "take a nap"


## on to morning, or by day to nightfall, when all that waits for the dark is out. Only the hour moves: gates, wars, gardens
## and the shops' stock go by the real clock
static func sleep_on(g) -> void:
	var Z: Dictionary = Interiors.data().rest
	if not late(g): g.sky.tod = float(Z.night)
	else:
		if g.sky.tod > 0.5: g.sky.dayn += 1   # (before 6:30 the new day has begun already)
		g.sky.tod = float(Z.morning)
	g.life.slept = g.sky.dayn + g.sky.tod


static func sleep(g) -> String:
	var p = g.player; var does := bed_does(g)
	p.hp = p.max_hp; p.burn = 0.0; p.pT = 0.0; p.stam = p.stam_max(); p.mana = p.mana_max()
	if does != "take a nap": sleep_on(g)
	g.people.buffs.rest = float(Interiors.data().rest.well_s)
	Sfx.play("chest")
	g.life.sleeps = int(g.life.get("sleeps", 0)) + 1
	return {"sleep until morning": "You sleep through the night", "sleep until nightfall": "You sleep until nightfall", "take a nap": "You nap"}[does] \
		+ " in your own bed and wake up Well Rested: +8% damage and +2 regen for 20 minutes." + (" Lie down again to sleep until nightfall." if bed_does(g) == "sleep until nightfall" else "")


static func warm(g) -> String:
	g.people.buffs.warm = 1200.0
	return "You sit by the fire until your bones stop aching. (+2 regen for 20 minutes)"


static func harvest(g) -> String:
	var R := rh(g)
	var now := Time.get_unix_time_from_system()
	var last: float = float(R.get("gT", 0.0))
	if last > 0.0 and now - last < 1200.0: return "Nothing is ready yet. Come back in %d minutes." % ceili((1200.0 - (now - last)) / 60.0)
	R.gT = now
	var pool: Array = g.craft.MATS.filter(func(m): return int(m.t) <= 1 and m.b in ["plains", "forest"] and m.line in ["herb", "wood", "moss", "wherb"])
	if pool.is_empty(): pool = g.craft.MATS.filter(func(m): return int(m.t) == 0)
	var got: Array = []
	for i in 2 + randi() % 3:
		var m: Dictionary = pool[randi() % pool.size()]
		g.player.mats[m.id] = int(g.player.mats.get(m.id, 0)) + 1
		got.append(m.n)
	return "You harvest your garden: " + ", ".join(got) + "."


# ---------------------------------------------------------------- the town's districts (twnDress)

static func dress(t) -> void:
	var g = t.g
	var wood: Material = t._surf("wood", Color.WHITE, 0.6)
	var dark: Material = t._surf("wood", Color("#b09880"), 0.6)
	# lamp posts on the kerbs of the Gate Road, the lanes and the plaza's corners
	for q: Vector2 in AldmoorMap.LAMPS:
		t._box(Vector3(0.1, 2.4, 0.1), Vector3(q.x, 1.2, q.y), dark)
		HouseKit.lantern(t, Vector3(q.x, 2.54, q.y))
	# Market Row: three stalls of produce
	for st in AldmoorMap.STALLS:
		t._box(Vector3(1.4, 0.12, 0.9), Vector3(st[0], 0.8, st[1]), wood)   # all on its one solid tile (task 43)
		for dx in [-0.62, 0.62]:
			for dz in [-0.4, 0.4]: t._box(Vector3(0.1, 1.9, 0.1), Vector3(st[0] + dx, 0.95, st[1] + dz), dark)
		var cv: MeshInstance3D = t._box(Vector3(1.45, 0.08, 1.1), Vector3(st[0], 1.95, st[1]), Art.cloth("linen", Color(st[2]))); cv.rotation.x = 0.12
		for i in 3: t._box(Vector3(0.28, 0.2, 0.28), Vector3(st[0] - 0.45 + i * 0.45, 0.96, st[1]), t._mat([Color("#c86a3a"), Color("#7a9a4a"), Color("#d8c070")][i]))
		g.dun.map[int(st[1]) * t.N + int(st[0])] = 1
	# training dummies in the Adventurers' Hall's yard, and the bailey's drill yard
	dress_yard(t, AldmoorMap.DUMMIES.map(func(q: Vector2): return ["dummy", q.x, q.y, 0.0]) + AldmoorMap.YARD)
	t._box(Vector3(AldmoorMap.SAND.size.x, 0.1, AldmoorMap.SAND.size.y), Vector3(AldmoorMap.SAND.get_center().x, -0.02, AldmoorMap.SAND.get_center().y), ArchKit.mat("world/sand", Color("#cbb892"))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var W: Rect2i = AldmoorMap.WAGON_TILES
	for j in range(W.position.y, W.end.y):
		for i in range(W.position.x, W.end.x): t.g.dun.map[j * t.N + i] = 1
	var wg := PropKit.make("wagon_v2")
	if wg != null: wg.position = Vector3(AldmoorMap.WAGON.x, 0.0, AldmoorMap.WAGON.y); wg.rotation.y = PI; t.add_child(wg)
	for x: float in [60.0, 65.2, 69.8, 75.0]: Town.banner(t, Vector3(x, 3.6, AldmoorMap.BAILEY_S - 0.05), PI, Vector2(1.1, 2.4))


## furniture out of doors: each piece on the ground, the tiles it stands over solid. L: [kind, x, z, yaw]
static func dress_yard(t, L: Array) -> void:
	var I: Dictionary = Interiors.data().items; var F: Array = []
	for q: Array in L:
		var s := Vector3(I[q[0]].size[0], I[q[0]].size[1], I[q[0]].size[2])
		F.append({"k": q[0], "size": s, "xf": Transform3D(Basis(Vector3.UP, float(q[3])), Vector3(q[1], -HomeKit.FLOOR, q[2]))})
		if q[0] in ["dummy", "barrel"]: t.g.dun.map[floori(q[2]) * t.N + floori(q[1])] = 1; continue
		var along: bool = absf(sin(float(q[3]))) < 0.5   # across the x tiles, or turned to the z ones
		for i in range(floori(q[1] - (s.x if along else 0.0) * 0.4), floori(q[1] + (s.x if along else 0.0) * 0.4) + 1):
			for j in range(floori(q[2] - (0.0 if along else s.x) * 0.4), floori(q[2] + (0.0 if along else s.x) * 0.4) + 1): t.g.dun.map[j * t.N + i] = 1
	Interiors.furniture(t, F, {"seed": 11})


## which of the town's walls a door stands in: "n", "s", "e" or "w"
static func wall_of(k: String) -> String:
	var f: Vector3 = DOORS[k].face
	var c := AldmoorMap.N / 2.0
	if absf(f.z - c) > absf(f.x - c): return "n" if f.z < c else "s"
	return "w" if f.x < c else "e"


## the middle of a wall door's opening on the wall's own face, at the ground (DOORS' face stands 6 cm proud of it)
static func wall_face(k: String) -> Vector3:
	var D: Dictionary = DOORS[k]
	var out := Vector3(0, 0, -1).rotated(Vector3.UP, D.yaw)
	return Vector3(D.face.x, 0.0, D.face.z) - out * 0.06


## a doorway with no door yet (your house before you build one): walled up flush, in the wall's own stone
static func plug(t, k: String) -> void:
	if not DOORW.has(k): return
	var S: Array = DOORW[k]
	var w: float = float(S[0]) + DoorKit.LINE * 2.0; var h: float = float(S[1]) + DoorKit.LINE
	var n := Node3D.new(); n.name = "Plug_" + k; n.position = wall_face(k); n.rotation.y = DOORS[k].yaw; t.add_child(n)
	t._box(Vector3(w, h, 3.0), Vector3(0, h / 2.0, 1.5), t._mat(Color("#b0a898"), Tex.wall(), true), n)
	ArchKit.wall_trim(n, Vector3(-1.3, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), [[0.0, 2.6]], ArchKit.style("aldmoor"), true, -1.0)   # the wall's base moulding carries on across it


## a door in the town wall (or the castle's), with its name over it: a real doorway (Town cut it out of the wall), a
## passage behind it, and double leaves that open as you walk up (Town._doors_tick)
static func door(t, k: String) -> void:
	var D: Dictionary = DOORS[k]
	var S: Array = DOORW[k]
	var w: float = S[0]; var h: float = S[1]
	var wf := wall_face(k)
	var out := Vector3(0, 0, -1).rotated(Vector3.UP, D.yaw)
	var old = t.get_node_or_null("Plug_" + k)
	if old: t.remove_child(old); old.queue_free()
	DoorKit.passage(t, wf, D.yaw, w, h, PASSAGE, {"wood": bool(S[3])})
	var M: Dictionary = DoorKit.model(t, str(S[2]), wf, D.yaw)
	var leaves: Array = M.get("leaves", [])
	if M.is_empty():   # no model: a plain pair of planked leaves in the doorway
		for sx: float in [-1.0, 1.0]:
			var hinge := Node3D.new(); hinge.position = wf + Vector3(sx * w / 2.0, 0, 0).rotated(Vector3.UP, D.yaw) + out * 0.05; hinge.rotation.y = D.yaw; t.add_child(hinge)
			t._box(Vector3(w / 2.0 - 0.02, h - 0.02, 0.08), Vector3(-sx * w / 4.0, h / 2.0, 0), t._surf("door", Color.WHITE, 0.8), hinge)
			leaves.append(hinge)
	t.doors.append(DoorKit.door(k, Vector2(D.x, D.z), D.yaw, w / 2.0 - 0.1, leaves))
	t.stations.append({"key": "door:" + k, "n": D.n, "x": D.x, "z": D.z, "node": null})
	if k == "castle":   # the grand entrance (props_v2.py): columns, a pointed arch, a pediment
		t.castle_doors = leaves
		var side := Vector3(0, 0, 1).rotated(Vector3.UP, D.yaw + PI / 2.0)
		for s in [-1.0, 1.0]:
			var l := OmniLight3D.new(); l.light_color = Color("#ffc070"); l.light_energy = 0.9; l.omni_range = 5.0
			l.position = wf + out * 0.96 + Vector3(0, 3.0, 0) + side * (s * 2.05); t.add_child(l)
		var pl := Label3D.new(); pl.text = "CASTLE ALDMOOR"; pl.font = UIFont.title(); pl.modulate = Color("#e8c878"); pl.outline_size = 4
		pl.outline_modulate = Color("#1a1008"); pl.font_size = 64; pl.pixel_size = 0.0045; pl.double_sided = false
		pl.position = wf + out * 0.81 + Vector3(0, 4.8, 0); pl.rotation.y = D.yaw - PI; t.add_child(pl)
		return
	# a plaque over the door, hung clear of the wall
	var by := 3.78 if not bool(S[3]) else h + 0.72
	var bd := Signs.board(t, D.n, wf + out * 0.14 + Vector3(0, by, 0), D.yaw, Color("#f6cf4e"), 1.7, 0.3)
	for sx: float in [-0.7, 0.7]:   # on two iron brackets
		var br := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.04, 0.04, 0.12); br.mesh = bm
		var im := StandardMaterial3D.new(); im.albedo_color = Color("#2a2420"); im.metallic = 0.5; im.roughness = 0.5; br.material_override = im
		br.position = Vector3(sx, 0, 0.08); bd.add_child(br)


# ---------------------------------------------------------------- inside: the castle, the Hall and your house (rRoom)

## the Old Kings' Hall: the one separate hall, built on a grid of its own (40 x 40) with you inside
static func build_inside(t, kind: String) -> void:
	var g = t.g
	var W := 30; var Dd := 34
	var wall := Color("#c8c0b0"); var floor_c := Color("#7a6a5a"); var H := 6.5
	var N := 40
	var x0 := 20 - W / 2; var z0 := 20 - Dd / 2
	g.dun.custom(N, Rect2i(x0, z0, W, Dd), [], Vector2i(-5, -5))
	g.dun.seen.fill(1)
	g.sky.enable(false)
	g.env.fog_depth_begin = 30.0; g.env.fog_depth_end = 80.0
	# the room: floor, walls, ceiling, warm light
	var fm: Material = t._surf("cfloor", floor_c, 0.5)
	var wm: Material = t._surf("castle", wall, 0.45)
	t._box(Vector3(W, 0.1, Dd), Vector3(x0 + W / 2.0, -0.05, z0 + Dd / 2.0), fm)
	t._box(Vector3(W, 0.1, Dd), Vector3(x0 + W / 2.0, H, z0 + Dd / 2.0), t._surf("dceil", wall.darkened(0.3), 0.5))
	for s in [[x0 + W / 2.0, z0 - 0.25, W + 1.0, 0.5], [x0 - 0.25, z0 + Dd / 2.0, 0.5, Dd], [x0 + W + 0.25, z0 + Dd / 2.0, 0.5, Dd]]:
		t._box(Vector3(s[2], H, s[3]), Vector3(s[0], H / 2.0, s[1]), wm)
	for z in range(z0 + 2, z0 + Dd, 5):
		var l := OmniLight3D.new(); l.light_color = Color("#ffc888"); l.light_energy = 1.1; l.omni_range = 9.0; l.position = Vector3(x0 + W / 2.0, H - 0.6, z); t.add_child(l)
	# the way out, in the south wall: a real doorway with a short passage behind it and daylight at its end; the leaves
	# swing away from you as you walk up and walking on through takes you out (Town._doors_tick; the key still works)
	var exit := Vector2(x0 + W / 2.0, z0 + Dd - 0.7)
	var E: Array = EXITS.get(kind, EXITS.kings)
	var esc: float = E[1]
	var ew: float = float(MODELW[E[0]][0]) * esc; var eh: float = float(MODELW[E[0]][1]) * esc
	DoorKit.wall_run(t, true, x0 - 0.5, x0 + W + 0.5, z0 + Dd, z0 + Dd + 0.5, H, [[exit.x, ew + DoorKit.LINE * 2.0, eh + DoorKit.LINE]], wm)
	var ef := Vector3(exit.x, 0.0, z0 + Dd)
	DoorKit.passage(t, ef, 0.0, ew, eh, 1.7 * esc, {"wood": bool(E[2]), "day": true, "tod": t._daylight()})
	var EM: Dictionary = DoorKit.model(t, str(E[0]), ef, 0.0, esc)
	t.doors.append(DoorKit.door("exit", exit, 0.0, ew / 2.0 - 0.1, EM.get("leaves", []), -1.45))
	t.stations.append({"key": "exit", "n": "the way out", "x": exit.x, "z": exit.y, "node": null})
	g.player.x = exit.x; g.player.z = exit.y - 1.2; g.player.yaw = 0.0; g.player.pitch = 0.0
	g.vast.build_hall(t, x0, z0, W, Dd, H)   # the Old Kings' Hall: a room for each of the Vast (Part 39)


## a big room's furniture (homes_aldmoor.json "rooms"; more: the same, picked by the room's own code): r its floor, H its
## ceiling, y0 how far its floor lies over (or under) a house's boards; turned: half round, for a room laid out with its door
## to the south whose real door is north. What stands on the floor is solid unless "pass" says the room's own tiles are.
static func furnish(t, room: String, r: Rect2, H: float, y0 := 0.0, turned := false, more: Array = []) -> void:
	var D: Dictionary = Interiors.data(); var L: Array = []
	for e: Array in (D.rooms[room] as Array) + more:
		var o: Dictionary = e[4] if e.size() > 4 else {}
		var A: Array = o.get("size", (D.items.get(e[0], {}) as Dictionary).get("size", [0.3, 0.2, 0.3]))
		var at := Vector2(e[1], e[2]); var yaw := float(e[3]) * PI / 2.0
		if turned: at = r.size - at; yaw += PI
		at += r.position
		var y: float = H - HomeKit.FLOOR if o.has("hang") else y0 + float(o.get("y", 0.0))
		L.append({"k": e[0], "size": Vector3(A[0], A[1], A[2]), "xf": Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * float(o.get("k", 1.0))), Vector3(at.x, y, at.y))}.merged(o))
		if float(A[1]) > 0.1 and not o.has("pass") and not o.has("hang"): Interiors.add_box(t.g.dun.thin, int(t.g.dun.N), Interiors.box_of(at, float(A[0]) * float(o.get("k", 1.0)) / 2.0, float(A[2]) * float(o.get("k", 1.0)) / 2.0, yaw))
	Interiors.furniture(t, L, {"seed": hash(room), "ceil": H, "wool": Color("#a02a24")})   # the carpet's red


## the castle's Great Hall (Town._keep built its walls, r is its floor, its doors in the south): the throne on a dais at
## the far end, a carpet to the doors, pillars, banners, and the court
static func dress_keep(t, r: Rect2, H: float) -> void:
	var g = t.g; var N: int = t.N
	var x0 := r.position.x; var z0 := r.position.y; var W := r.size.x; var Dd := r.size.y
	var cx := x0 + W / 2.0
	t._box(Vector3(W, 0.1, Dd), Vector3(cx, -0.01, z0 + Dd / 2.0), t._surf("cfloor", Color("#8a7a6a"), 0.5))   # flagstones, 4 cm over the ground
	# the carpet from the dais to the doors: woven, with a gold border (P1#16: it was a flat red sheet)
	t._box(Vector3(2.2, 0.02, Dd - 3.4), Vector3(cx, 0.05, z0 + 3.4 + (Dd - 3.4) / 2.0), Art.cloth("wool", Color("#8a2a26")))
	for sx in [-1.04, 1.04]: t._box(Vector3(0.1, 0.024, Dd - 3.4), Vector3(cx + sx, 0.052, z0 + 3.4 + (Dd - 3.4) / 2.0), Art.cloth("linen", Color("#c8a040")))
	furnish(t, "keep", r, H, -0.015)
	for z in range(int(z0) + 4, int(z0 + Dd) - 2, 5):   # the pillars
		for x in [int(x0) + 3, int(x0 + W) - 4]: g.dun.map[z * N + x] = 1
	for x in range(int(cx) - 2, int(cx) + 2):   # the dais and the throne on it: solid from the back wall to the dais's front
		for z in range(int(z0), int(z0) + 4): g.dun.map[z * N + x] = 1
	for x in [x0 + 0.06, x0 + W - 0.06]:
		for z in [z0 + 6.0, z0 + 14.0]: Town.banner(t, Vector3(x, 3.4, z), PI / 2.0 if x < cx else -PI / 2.0, Vector2(1.2, 2.4))
	# the court's notice leans on its easel beside the carpet (hall_kit "easel"; on the dais's own solid tiles)
	Signs.board(t, "The King holds court\nin the plaza today.", Vector3(cx + 1.72, 1.24, z0 + 3.75), 0.0, Color("#f6cf4e"), 1.2, 0.62).rotation.x = -0.154
	for v in [3.4, 7.0, 12.0, 17.0]:   # the chandeliers' light, and one before the throne: its canopy and the hangings take it
		var l := OmniLight3D.new(); l.light_color = Color("#ffc888"); l.light_energy = 1.1; l.omni_range = 9.0; l.position = Vector3(cx, H - 1.6, z0 + v); t.add_child(l)
	_person(t, "Captain Veyra", "knight", "#3a4a8a", cx - 3.0, z0 + 6.0, "the captain of the guard", [], r)
	_person(t, "Lady Seraphine", "noble", "#6a3a8a", cx + 3.0, z0 + 6.0, "a lady of the court", [], r)   # (the Steward keeps the Treasury: he stood here as well)


## the Adventurers' Hall (its doors in the north wall, r its floor): the guild's tables with its adventurers, the Guild
## Master's board at the far end
static func dress_hall(t, r: Rect2, H: float) -> void:
	var g = t.g; var N: int = t.N
	var x0 := r.position.x; var z0 := r.position.y; var W := r.size.x; var Dd := r.size.y
	var cx := x0 + W / 2.0; var z1 := z0 + Dd
	var tables: Array = []
	for i in ADV.size():
		var tx := x0 + 4.0 if i % 2 == 0 else x0 + W - 4.0; var tz := z0 + 5.5 + (i / 2) * 5.0   # in the middle of a tile row
		tables.append({"k": "longtable", "size": Vector3(1.1, 0.78, 2.4), "xf": Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(tx, 0.0, tz)), "top": ["meal", "map", "cards", "inn"][i % 4]})
		g.dun.map[int(tz) * N + int(tx)] = 1; g.dun.map[int(tz) * N + int(tx) - 1] = 1
		_person(t, ADV[i][0], "villager", ADV[i][1], tx + (1.6 if i % 2 == 0 else -1.6), tz, "an adventurer of the guild", ADV[i][2], r)
	Interiors.furniture(t, tables, {"seed": 3})
	t._box(Vector3(3.0, 2.0, 0.15), Vector3(cx, 1.6, z1 - 0.2), t._surf("wood", Color("#a07a50"), 0.6))
	for i in 6: t._box(Vector3(0.4, 0.5, 0.02), Vector3(cx - 1.1 + (i % 3) * 1.1, 1.3 + (i / 3) * 0.7, z1 - 0.3), Art.cloth("linen", Color("#f0e6c8")))
	t.stations.append({"key": "guild", "n": "the guild board", "x": cx, "z": z1 - 1.2, "node": null, "room": r})
	for x in [x0 + 0.06, x0 + W - 0.06]: Town.banner(t, Vector3(x, 3.4, z0 + 10.0), PI / 2.0 if x < cx else -PI / 2.0, Vector2(1.2, 2.4))
	for z in [z0 + 4.0, z0 + 10.0, z0 + 16.0]:
		var l := OmniLight3D.new(); l.light_color = Color("#ffc888"); l.light_energy = 1.0; l.omni_range = 8.0; l.position = Vector3(cx, H - 0.8, z); t.add_child(l)


## your house's furniture, laid out on its floor W x Dd with the door in the middle of the far side: [{k, size, at (metres
## from the bed's side wall, from the back wall), q (Interiors' quarters: 0 = facing the door), goods, top, st (its station
## key and name), spot}]. What it comes with (homes_aldmoor.json "house"), then what you have bought (R.f), each piece in
## the next of six places along the walls.
static func house_plan(W: float, Dd: float, tier: int, f: Dictionary) -> Array:
	var D: Dictionary = Interiors.data(); var I: Dictionary = D.items
	var L: Array = []
	var add := func(k: String, at: Vector2, q: int, o := {}) -> void:
		var s: Array = (I[k] as Dictionary).size
		L.append({"k": k, "size": Vector3(s[0], s[1], s[2]), "at": at, "q": q}.merged(o, true))
	add.call("bed", Vector2(1.3, 1.2), 1, {"size": Vector3(1.2, 0.55, 2.2), "st": ["hbed", "your bed"], "spot": Vector2(1.6, 2.2)})
	for e: Array in (D.get("house", {}) as Dictionary).get(str(tier), []): add.call(e[0], Vector2(e[1], e[2]), int(e[3]), e[4] if e.size() > 4 else {})
	var spots: Array = [[Vector2(W - 1.2, 1.2), 0], [Vector2(W - 1.2, Dd - 4.0), 3], [Vector2(1.2, Dd - 2.4), 1], [Vector2(W / 2.0, 1.0), 0], [Vector2(W - 1.2, Dd - 2.4), 3], [Vector2(1.2, Dd - 4.0), 1]]
	var si := 0
	for k in ["chest", "forge", "garden", "fire", "shelf", "rack"]:
		if int(f.get(k, 0)) <= 0: continue
		var sp: Vector2 = spots[si][0]; var q: int = spots[si][1]; si += 1
		var kind: String = {"garden": "planter", "fire": "hearth", "rack": "wrack"}.get(k, k)
		var dp: float = float((I[kind] as Dictionary).size[2]) / 2.0 + 0.04   # its back to the wall
		var at := Vector2(sp.x, dp) if q == 0 else Vector2(W - dp, sp.y) if q == 3 else Vector2(dp, sp.y)
		var nm: String = {"chest": "your chest", "forge": "your forge", "garden": "your garden", "fire": "your fireplace"}.get(k, "")
		var o := {"goods": "books"}
		if nm != "": o.merge({"st": ["h" + k, nm], "spot": sp})
		if k == "chest":   # side by side along the back wall from the corner
			for c in int(f.chest): add.call(kind, Vector2(W - 0.6 - c * 0.95, dp), 0, o if c == 0 else {})
			continue
		add.call(kind, at, q, o)
		if k == "forge": add.call("anvil", at + Vector2(-0.78, 0.0).rotated(-q * PI / 2.0), q)
	if int(f.get("plant", 0)):
		for u in [0.4, W - 0.4]: add.call("plant", Vector2(u, Dd - 0.4), 2)
	if int(f.get("rug", 0)): add.call("rug", Vector2(W / 2.0, Dd / 2.0), 0, {"size": Vector3(maxf(2.0, W - 4.0), 0.02, maxf(1.5, Dd - 4.0))})
	return L


## your house (its door in the north wall, r its floor): house_plan drawn, made solid, its stations and lights. Laid out
## as the old room was (door to the south) and turned half round onto the real house.
static func dress_house(t, n: Node3D, r: Rect2) -> void:
	var g = t.g
	var x0 := r.position.x; var z0 := r.position.y; var W := r.size.x; var Dd := r.size.y
	var F := func(v: Vector2) -> Vector2: return Vector2(x0 + W - v.x, z0 + Dd - v.y)
	var light := func(c: Color, e: float, rg: float, at: Vector3) -> void:
		var l := OmniLight3D.new(); l.light_color = c; l.light_energy = e; l.omni_range = rg; l.position = at
		l.set_meta("flicker", at.x); l.add_to_group("torch"); n.add_child(l)
	var R2 := rh(g); var f: Dictionary = R2.f
	var L: Array = []
	for it: Dictionary in house_plan(W, Dd, int(R2.tier), f):
		var q: Vector2 = F.call(it.at); var yaw: float = int(it.q) * PI / 2.0 + PI
		it.xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(q.x, 0.0, q.y)); L.append(it)
		if (it.size as Vector3).y > 0.35: Interiors.add_box(g.dun.thin, t.N, Interiors.box_of(q, (it.size as Vector3).x / 2.0, (it.size as Vector3).z / 2.0, yaw))
		if it.has("st"):
			var sq: Vector2 = F.call(it.spot); t.stations.append({"key": it.st[0], "n": it.st[1], "x": sq.x, "z": sq.y, "node": null, "room": r})
		match str(it.k):
			"forge": light.call(Color("#ff8a3a"), 1.2, 4.0, it.xf * Vector3(0, 1.4, 0.3))
			"hearth": light.call(Color("#ff9a4a"), 1.6, 5.0, it.xf * Vector3(0, 0.7, 0.7))
	Interiors.furniture(n, L, {"seed": hash("your house"), "ceil": 3.4})
	if int(f.get("banner", 0)):
		for dx in [-1.8, 1.8]:
			var q2: Vector2 = F.call(Vector2(W / 2.0 + dx, Dd - 0.06))
			Town.banner(n, Vector3(q2.x, 2.0, q2.y), 0.0, Vector2(0.7, 1.4))
	if int(f.get("trophy", 0)):
		var T2: Dictionary = g.prog.get("trophies", {})
		var k2 := 0
		for b in T2:
			if k2 >= 4: break
			var q3: Vector2 = F.call(Vector2(0.06, 2.0 + k2 * 1.4))
			Town.banner(n, Vector3(q3.x, 2.0, q3.y), -PI / 2.0, Vector2(0.7, 1.2)); k2 += 1


## someone to talk to inside (a Folk body, a station with a persona)
static func _person(t, nm: String, kind: String, col: String, x: float, z: float, job: String, lines := [], room = null) -> void:
	var f := Folk.make(kind, col, "", 1.0, hash(nm), nm); f.position = Vector3(x, 0, z); f.player_ref = t.g.player
	f.activity = "work"; f.work_hint = job; t.add_child(f)
	t.g.dun.map[int(z) * int(t.g.dun.N) + int(x)] = 1
	t.stations.append({"key": "person", "n": nm, "x": x, "z": z + 0.9, "node": f, "talk": {"key": "n:" + nm, "name": nm, "extra": {"job": job}}, "lines": lines})
	if room != null: t.stations[-1].room = room


# ---------------------------------------------------------------- outside the gate: the Outer Ward and Lower Aldmoor

static func in_ward(g, x: float, z: float) -> bool:
	var KX: float = Realms.KX; var KZ: float = Realms.KZ
	return x > KX - 44 and x < KX + 46 and z > KZ - 40 and z < KZ + 46


static func low_at(_g = null) -> Vector2:
	return low_origin()


## Lower Aldmoor's corner (its houses are offsets from it): 17.5 west of the West Gate (Wild.gate), on whole tiles. Static,
## so the world's layout can stamp the houses before any Wild exists.
static func low_origin() -> Vector2:
	return Vector2(float(Realms.KX) - 16.0, float(Realms.KZ) + 22.0)


## Lower Aldmoor walk-in (task 59, package B): the ten LOW_HOUSES as thin-walled Interiors houses, their plans laid once
## with the world (Realms._layout -> low_lay): floors and walls stamped into the wild, so trees clear, and you, monsters and
## animals all meet the walls and walk in through the doors. Data: data/homes_aldmoor.json "low".
static var low_plans: Array = []


static func _low_d() -> Dictionary:
	return Interiors.data().get("low", {})


## lay out and stamp the ten houses (Realms._layout, under its mutex; before the roads, so the road wins over the
## cleared doorsteps). The footprints never move: LOW_HOUSES and the doors (south for the row north of the road).
static func low_lay() -> void:
	var D := _low_d()
	var SE: Array = D.get("sets", [])
	var L := low_origin()
	var out: Array = []
	for i in LOW_HOUSES.size():
		var h: Array = LOW_HOUSES[i]
		var id := "low:%d" % i
		var o := {"t": float(D.get("wall_t", 0.3)), "gap": float(D.get("gap", 1.2)), "set": str(SE[i]) if i < SE.size() else "low_cottage",
			"seed": hash(id), "ceil": _low_h(i)}
		var P := Interiors.plan(id, L.x + float(h[0]), L.y + float(h[1]), float(h[2]), float(h[3]), "s" if int(h[1]) < 0 else "n", o)
		Interiors.stamp_wild(P)
		Roads._clear_front(P, int(D.get("clear_front", 2)))
		_low_level(P.rect, float(D.get("flat_r0", 3.0)), float(D.get("flat_r1", 12.0)))
		out.append(P)
	low_plans = out


## lay the ground flat under a house and round it (Realms.level_lat: the hills fade back in from r0 to r1 metres out),
## so its floor, doorstep and the ground inside agree (the walls are thin now: you walk on the ground indoors)
static func _low_level(r: Rect2, r0: float, r1: float) -> void:
	var LT: float = float(Wild.LAT)
	for iz in range(floori((r.position.y - r1) / LT), ceili((r.end.y + r1) / LT) + 1):
		for ix in range(floori((r.position.x - r1) / LT), ceili((r.end.x + r1) / LT) + 1):
			var q := Vector2(ix * LT, iz * LT)
			var dx := maxf(maxf(r.position.x - q.x, q.x - r.end.x), 0.0); var dz := maxf(maxf(r.position.y - q.y, q.y - r.end.y), 0.0)
			var k := Realms.ckey(ix, iz)
			Realms.level_lat[k] = minf(float(Realms.level_lat.get(k, 1.0)), smoothstep(r0, r1, Vector2(dx, dz).length()))


## a house's wall height (the poor end: no two alike)
static func _low_h(i: int) -> float:
	return 2.8 + (i % 3) * 0.3


## Lower Aldmoor's houses and people, built when you come near (orqLow). The houses are walk-in shells (owner "low" in
## Interiors: doors swing, dressing by distance); everyone who lives here is a resident of a house (H.res), so
## Interiors.talkers finds them. Returns {node, houses: [H], folk: [resident]}
static func low_build(g, par: Node3D) -> Dictionary:
	Realms.ensure()   # the plans are laid with the world (low_lay)
	var L := low_at(g)
	var n := Node3D.new(); n.name = "lower_aldmoor"; par.add_child(n)
	var Hs: Array = []
	for i in LOW_HOUSES.size():
		var P: Dictionary = low_plans[i]
		var c: Vector2 = (P.rect as Rect2).get_center()
		var y0 := Wild.gy(c.x, c.y)
		# the poor end of town: weathered plaster, patched roofs (thatch on every other house), no two quite alike
		var o := {"h": _low_h(i), "wall": Color("#c8bca4") if i % 2 == 0 else Color("#b8ae9a"), "lamp": i % 3 == 0}
		if i % 2 == 1: o.roof_key = "world/thatch"; o.roof_tint = Color("#b8a888")
		else: o.roof = Color("#8a3a22")
		var H := Interiors.shell(n, P, y0, o)
		Interiors.add("low", H)
		Hs.append(H)
	var D := _low_d()
	var P0: Dictionary = low_plans[int(D.get("maren", 0))]
	var bp: Vector2 = (P0.door as Vector2) + (P0.nv as Vector2) * (float(P0.t) / 2.0 + 0.55)
	Signs.board(n, "The Gatehouse Rest", Vector3(bp.x, (Hs[int(D.get("maren", 0))] as Dictionary).y0 + 2.45, bp.y), 0.0, Color("#e8c890"), 2.2, 0.42)
	Signs.posted(n, "Lower Aldmoor", Vector3(L.x + 2.0, Wild.gy(L.x + 2.0, L.y - 3.0), L.y - 3.0))
	# who lives where: Old Maren, Sister Pell, Corwen (by his cart by day), and seven households by their trade
	var folk: Array = []
	var who: Array = [[int(D.get("maren", 0)), LOW_FOLK[0]], [int(D.get("corwen", 5)), LOW_FOLK[1]], [int(D.get("pell", 3)), LOW_FOLK[2]]]
	for T: Array in D.get("titles", []): who.append([int(T[0]), T])
	var hr := fmod((g.sky.tod if g.sky else 0.25) * 24.0 + 6.0, 24.0)
	for w: Array in who:
		var hi: int = w[0]
		if hi < 0 or hi >= Hs.size(): continue
		var H: Dictionary = Hs[hi]
		var q: Array = w[1]
		var v: Dictionary
		if q.size() > 4:   # one of LOW_FOLK: [name, job, dx, dz, colour, g, lines]
			v = {"key": "n:" + str(q[0]), "name": str(q[0]), "extra": {"job": "someone " + str(q[1]), "g": str(q[5]), "who": {"lines": q[6]}},
				"look": str(q[4]), "kind": "robe" if str(q[0]) == "Sister Pell" else "villager", "seed": hash(q[0]), "fid": str(q[0])}
			if str(q[0]).begins_with("Corwen"): v.yard = Vector2(L.x + float(q[2]), L.y + float(q[3]))
		else:   # a household named by its trade: [house, title, g, colour]
			v = {"key": "low:%d" % hi, "name": str(q[1]), "extra": {"job": str(q[1]).replace("the ", "a ") + " of Lower Aldmoor", "g": str(q[2])},
				"look": str(q[3]), "kind": "villager", "seed": hash("low:%d" % hi), "fid": ""}
		v.merge({"x": 0.0, "z": 0.0, "ry": 0.0, "vis": true, "asleep": false, "hi": hi, "ri": 0, "path": [], "pose": "", "spot": Vector2.INF})
		if hi == int(D.get("maren", 0)):   # behind her bar
			for it: Dictionary in (H.P as Dictionary).items:
				if str(it.k) == "counter": var KS := Roads.keeper_spots(H.P); v.work = {"at": KS.keeper, "ry": KS.ry}
		var sp := _low_spot(v, H, hr)
		v.x = (sp.at as Vector2).x; v.z = (sp.at as Vector2).y; v.spot = sp.at
		var f := Folk.make(str(v.kind), str(v.look), "", 1.0, int(v.seed), str(v.fid))
		f.player_ref = g.player; n.add_child(f)
		v.node = f
		_low_pose(v, str(sp.clip), H)
		_low_place(v, H, float(sp.ry))
		(H.res as Array).append(v)
		folk.append(v)
	return {"node": n, "houses": Hs, "folk": folk}


## where a resident of Lower Aldmoor is at hour hr: Corwen by his cart by day; everyone else at home, at work inside by
## day (Maren behind her bar, Pell at her altar, the rest by their hearth), at table in the evening, in bed at night.
## {at, ry, clip}
static func _low_spot(v: Dictionary, H: Dictionary, hr: float) -> Dictionary:
	if v.has("yard") and not Interiors.home_time(hr):
		var y: Vector2 = v.yard
		var dv: Vector2 = Vector2((H.P as Dictionary).door) - y
		return {"at": y, "ry": atan2(dv.x, dv.y), "clip": ""}
	if not Interiors.home_time(hr):
		var w: Dictionary = v.get("work", Interiors.resident(H, int(v.ri)).work)
		return {"at": w.at, "ry": float(w.ry), "clip": "work"}
	return Interiors.night_spot(H, int(v.ri), hr)


## once a frame while Lower Aldmoor is built (Game.wild_tick): everyone heads for where the hour wants them, walking
## in and out through their door; folk indoors far from you are hidden
static func low_tick(g, dt: float) -> void:
	if g.low.is_empty(): return
	var D := _low_d()
	var hr := fmod((g.sky.tod if g.sky else 0.25) * 24.0 + 6.0, 24.0)
	var me := Vector2(g.player.x, g.player.z)
	var spd: float = float(D.get("walk_speed", 1.2))
	for v: Dictionary in g.low.folk:
		var f = v.node
		if not is_instance_valid(f): continue
		var H: Dictionary = g.low.houses[int(v.hi)]
		var P: Dictionary = H.P
		var sp := _low_spot(v, H, hr)
		var here := Vector2(float(v.x), float(v.z))
		if (sp.at as Vector2) != (v.spot as Vector2):   # the hour moved them on: a new way there
			v.spot = sp.at
			var inside_now: bool = Interiors.hit_point(P.room, here.x, here.y, 0.0)
			var inside_then: bool = Interiors.hit_point(P.room, (sp.at as Vector2).x, (sp.at as Vector2).y, 0.0)
			if inside_now == inside_then: v.path = Interiors.via(P, here, sp.at) + [sp.at]
			elif inside_then: v.path = Interiors.route(H, sp.at, true)
			else: v.path = Interiors.route(H, here, false).slice(1) + [sp.at]
			_low_pose(v, "")
		var ry: float = float(sp.ry)
		if not (v.path as Array).is_empty():
			Interiors.walk(v, dt, spd)
			ry = float(v.ry)
			if (v.path as Array).is_empty(): _low_pose(v, str(sp.clip), H); ry = float(sp.ry)
		elif str(v.pose) == "" and str(sp.clip) != "": _low_pose(v, str(sp.clip), H)
		v.ry = ry
		var indoors: bool = Interiors.hit_point(P.foot, float(v.x), float(v.z), 0.0)
		v.vis = not (indoors and me.distance_to(Vector2(float(v.x), float(v.z))) > float(D.get("indoor_hide", 40.0)))
		f.visible = v.vis
		_low_place(v, H, ry)


## a resident's pose (Folk.home_pose)
static func _low_pose(v: Dictionary, clip: String, H := {}) -> void:
	if str(v.get("pose", "")) == clip and clip != "": return
	v.pose = clip
	var f: Folk = v.node
	f.home_pose(clip, "" if H.is_empty() else str(H.id))
	v.asleep = clip == "sleep_bed"


## put a resident's body where they are: on the house's floor indoors (lying on their bed or pallet asleep), else on the ground
static func _low_place(v: Dictionary, H: Dictionary, ry: float) -> void:
	var f: Folk = v.node
	var P: Dictionary = H.P
	var y: float = float(H.y0) + 0.06 if Interiors.hit_point(P.foot, float(v.x), float(v.z), 0.0) else Wild.gy(float(v.x), float(v.z))
	if str(v.pose) == "sleep_bed":
		var bk := "bed"
		for it: Dictionary in P.items:
			if str(it.k) in Interiors.BEDS: bk = str(it.k); break
		f.lie(Vector3(float(v.x), float(H.y0) + HomeKit.MATTRESS[bk], float(v.z)), ry)
		return
	f.position = Vector3(float(v.x), y, float(v.z))
	f.rotation.y = ry
