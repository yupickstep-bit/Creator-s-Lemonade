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
	["Brother Okon", "#8a6a3a", ["Gems taught to a wand grow stronger as you use them.", "Lefisha answers prayers at her shrine in the plaza. Feed your Faith.", "Pray if you like. Then sharpen your blade anyway."]],
	["Dagrun Ironfoot", "#6a6a72", ["A forged blade wears down. Mend it before it breaks, or it hits for half.", "Keep your best things in the Vault. Death takes the rest, for ten minutes.", "Master Brandt teaches the hammer. Listen to him; he is never wrong, which is annoying."]],
	["Mira Quickhand", "#3a6a5a", ["The guild board changes. Check it whenever you are back in town.", "Out past the gates, wild horses graze in herds. Ride one long enough and it is yours.", "I once saw a unicorn in the Hallowed Lands. Nobody believes me. You will."]],
	["Old Harl", "#7a6a5a", ["Alpha monsters have red eyes and hit like a cart of stones. Their loot is worth it.", "Every monster might drop a material. The shiny ones are the rare ones.", "Every fifth floor of the Depths has a boss. Bring potions. Bring two more than that."]],
	["Captain Veyra", "#3a4a8a", ["Dragons live in the burning lands. Taming one takes a steady hand and longer than you think.", "Buy a stable before you go hunting creatures, or they leave when you get down.", "A house in Aldmoor is where you wake. Furnish it well."]]]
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

static func sleep(g) -> String:
	var p = g.player
	p.hp = p.max_hp; p.burn = 0.0; p.pT = 0.0; p.stam = p.stam_max(); p.mana = p.mana_max()
	var night: bool = g.sky.tod > 0.5 or g.sky.tod < 0.02
	if night: g.sky.tod = 0.03; g.sky.dayn += 1
	g.people.buffs.rest = 1200.0
	Sfx.play("chest")
	g.life.sleeps = int(g.life.get("sleeps", 0)) + 1
	return ("You sleep through the night in your own bed" if night else "You nap in your own bed") + " and wake up Well Rested: +8% damage and +2 regen for 20 minutes."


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
	var lamp := StandardMaterial3D.new(); lamp.albedo_color = Color("#ffc878"); lamp.emission_enabled = true; lamp.emission = Color("#ffc878"); lamp.emission_energy_multiplier = 2.0
	# lamp posts on the kerbs of the Gate Road, the lanes and the plaza's corners
	for q: Vector2 in AldmoorMap.LAMPS:
		t._box(Vector3(0.1, 2.4, 0.1), Vector3(q.x, 1.2, q.y), dark)
		t._box(Vector3(0.24, 0.3, 0.24), Vector3(q.x, 2.5, q.y), lamp)
	# Market Row: three stalls of produce
	for st in AldmoorMap.STALLS:
		t._box(Vector3(1.4, 0.12, 0.9), Vector3(st[0], 0.8, st[1]), wood)   # all on its one solid tile (task 43)
		for dx in [-0.62, 0.62]:
			for dz in [-0.4, 0.4]: t._box(Vector3(0.1, 1.9, 0.1), Vector3(st[0] + dx, 0.95, st[1] + dz), dark)
		var cv: MeshInstance3D = t._box(Vector3(1.45, 0.08, 1.1), Vector3(st[0], 1.95, st[1]), t._mat(Color(st[2]))); cv.rotation.x = 0.12
		for i in 3: t._box(Vector3(0.28, 0.2, 0.28), Vector3(st[0] - 0.45 + i * 0.45, 0.96, st[1]), t._mat([Color("#c86a3a"), Color("#7a9a4a"), Color("#d8c070")][i]))
		g.dun.map[int(st[1]) * t.N + int(st[0])] = 1
	# training dummies in the Adventurers' Hall's yard
	for q: Vector2 in AldmoorMap.DUMMIES:
		t._box(Vector3(0.12, 1.5, 0.12), Vector3(q.x, 0.75, q.y), wood)
		t._box(Vector3(0.9, 0.12, 0.12), Vector3(q.x, 1.15, q.y), wood)
		t._box(Vector3(0.42, 0.6, 0.36), Vector3(q.x, 0.95, q.y), t._mat(Color("#c8b070")))
		g.dun.map[floori(q.y) * t.N + floori(q.x)] = 1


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


## the castle's Great Hall (Town._keep built its walls, r is its floor, its doors in the south): the throne on a dais at
## the far end, a carpet to the doors, pillars, banners, and the court
static func dress_keep(t, r: Rect2, H: float) -> void:
	var g = t.g; var N: int = t.N
	var x0 := r.position.x; var z0 := r.position.y; var W := r.size.x; var Dd := r.size.y
	var cx := x0 + W / 2.0
	var wm: Material = t._surf("castle", Color("#c8c0b0"), 0.45)
	var red: Material = t._mat(Color("#8a2a26"))
	t._box(Vector3(W, 0.1, Dd), Vector3(cx, -0.01, z0 + Dd / 2.0), t._surf("cfloor", Color("#8a7a6a"), 0.5))   # flagstones, 4 cm over the ground
	t._box(Vector3(2.2, 0.02, Dd - 3.4), Vector3(cx, 0.05, z0 + 3.4 + (Dd - 3.4) / 2.0), red)   # the carpet from the dais to the doors
	for z in range(int(z0) + 4, int(z0 + Dd) - 2, 5):
		for x in [int(x0) + 3, int(x0 + W) - 4]:
			t._box(Vector3(0.9, H, 0.9), Vector3(x + 0.5, H / 2.0, z + 0.5), wm); g.dun.map[z * N + x] = 1
	t._box(Vector3(4.0, 0.5, 2.6), Vector3(cx, 0.25, z0 + 2.0), t._surf("castle", Color("#d8d0c0"), 0.5))
	t._box(Vector3(1.4, 2.6, 0.3), Vector3(cx, 1.8, z0 + 1.0), t._mat(Color("#c8a040")))
	t._box(Vector3(1.2, 0.5, 1.0), Vector3(cx, 0.75, z0 + 1.8), red)
	for x in range(int(cx) - 2, int(cx) + 2):   # the dais and the throne on it: solid from the back wall to the dais's front
		for z in range(int(z0), int(z0) + 4): g.dun.map[z * N + x] = 1
	for x in [x0 + 0.06, x0 + W - 0.06]:
		for z in [z0 + 6.0, z0 + 14.0]: Town.banner(t, Vector3(x, 3.4, z), PI / 2.0 if x < cx else -PI / 2.0, Vector2(1.2, 2.4))
	var lab := Label3D.new(); lab.text = "The King holds court in the plaza today."; lab.modulate = Color("#f6cf4e"); lab.outline_size = 10; lab.font_size = 40; lab.pixel_size = 0.004
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lab.position = Vector3(cx, 3.8, z0 + 2.0); t.add_child(lab)
	for z in range(int(z0) + 2, int(z0 + Dd), 5):
		var l := OmniLight3D.new(); l.light_color = Color("#ffc888"); l.light_energy = 1.1; l.omni_range = 9.0; l.position = Vector3(cx, H - 0.6, z); t.add_child(l)
	_person(t, "Captain Veyra", "knight", "#3a4a8a", cx - 3.0, z0 + 6.0, "the captain of the guard", [], r)
	_person(t, "Lady Seraphine", "noble", "#6a3a8a", cx + 3.0, z0 + 6.0, "a lady of the court", [], r)
	_person(t, "the Royal Steward", "noble", "#3a3a6a", cx + 3.5, z0 + 12.0, "the Royal Steward", [], r)


## the Adventurers' Hall (its doors in the north wall, r its floor): the guild's tables with its adventurers, the Guild
## Master's board at the far end
static func dress_hall(t, r: Rect2, H: float) -> void:
	var g = t.g; var N: int = t.N
	var x0 := r.position.x; var z0 := r.position.y; var W := r.size.x; var Dd := r.size.y
	var cx := x0 + W / 2.0; var z1 := z0 + Dd
	for i in ADV.size():
		var tx := x0 + 4.0 if i % 2 == 0 else x0 + W - 4.0; var tz := z0 + 5.5 + (i / 2) * 5.0   # in the middle of a tile row
		t._box(Vector3(2.4, 0.1, 1.2), Vector3(tx, 0.8, tz), t._surf("wood", Color.WHITE, 0.6))
		for dx in [-1.0, 1.0]: t._box(Vector3(0.1, 0.8, 0.1), Vector3(tx + dx, 0.4, tz), t._surf("wood", Color.WHITE, 0.6))
		g.dun.map[int(tz) * N + int(tx)] = 1; g.dun.map[int(tz) * N + int(tx) - 1] = 1
		_person(t, ADV[i][0], "villager" if i != 5 else "knight", ADV[i][1], tx + (1.6 if i % 2 == 0 else -1.6), tz, "an adventurer of the guild", ADV[i][2], r)
	t._box(Vector3(3.0, 2.0, 0.15), Vector3(cx, 1.6, z1 - 0.2), t._surf("wood", Color("#a07a50"), 0.6))
	for i in 6: t._box(Vector3(0.4, 0.5, 0.02), Vector3(cx - 1.1 + (i % 3) * 1.1, 1.3 + (i / 3) * 0.7, z1 - 0.3), t._mat(Color("#f0e6c8")))
	t.stations.append({"key": "guild", "n": "the guild board", "x": cx, "z": z1 - 1.2, "node": null, "room": r})
	for x in [x0 + 0.06, x0 + W - 0.06]: Town.banner(t, Vector3(x, 3.4, z0 + 10.0), PI / 2.0 if x < cx else -PI / 2.0, Vector2(1.2, 2.4))
	for z in [z0 + 4.0, z0 + 10.0, z0 + 16.0]:
		var l := OmniLight3D.new(); l.light_color = Color("#ffc888"); l.light_energy = 1.0; l.omni_range = 8.0; l.position = Vector3(cx, H - 0.8, z); t.add_child(l)


## your house (its door in the north wall, r its floor): the bed at the back, and the furniture you've bought. Laid out
## as the old room was (door to the south) and turned half round onto the real house.
static func dress_house(t, n: Node3D, r: Rect2) -> void:
	var g = t.g; var N: int = t.N
	var x0 := r.position.x; var z0 := r.position.y; var W := r.size.x; var Dd := r.size.y
	var F := func(v: Vector2) -> Vector2: return Vector2(x0 + x0 + W - v.x, z0 + z0 + Dd - v.y)
	var solid := func(v: Vector2) -> void:
		var q: Vector2 = F.call(v); g.dun.map[floori(q.y) * N + floori(q.x)] = 1
	var bx := func(size: Vector3, at: Vector3, m: Material) -> void:
		var q: Vector2 = F.call(Vector2(at.x, at.z)); t._box(size, Vector3(q.x, at.y, q.y), m, n)
	var st := func(key: String, nm: String, at: Vector2) -> void:
		var q: Vector2 = F.call(at); t.stations.append({"key": key, "n": nm, "x": q.x, "z": q.y, "node": null, "room": r})
	var light := func(c: Color, e: float, rg: float, at: Vector3) -> void:
		var q: Vector2 = F.call(Vector2(at.x, at.z))
		var l := OmniLight3D.new(); l.light_color = c; l.light_energy = e; l.omni_range = rg; l.position = Vector3(q.x, at.y, q.y); n.add_child(l)
	var R2 := rh(g); var f: Dictionary = R2.f
	var red: Material = t._mat(Color("#8a2a26"))
	bx.call(Vector3(2.0, 0.45, 1.2), Vector3(x0 + 1.6, 0.22, z0 + 1.2), red)
	bx.call(Vector3(0.5, 0.2, 1.0), Vector3(x0 + 0.92, 0.5, z0 + 1.2), t._mat(Color("#f0e8d8")))   # the pillow, set in from the bed's end
	solid.call(Vector2(x0 + 0.5, z0 + 1.5)); solid.call(Vector2(x0 + 1.5, z0 + 1.5))
	st.call("hbed", "your bed", Vector2(x0 + 1.6, z0 + 2.2))
	var spots: Array = [Vector2(x0 + W - 1.2, z0 + 1.2), Vector2(x0 + W - 1.2, z0 + Dd / 2.0), Vector2(x0 + 1.2, z0 + Dd - 2.4), Vector2(x0 + W / 2.0, z0 + 1.0),
		Vector2(x0 + W - 1.2, z0 + Dd - 2.4), Vector2(x0 + 1.2, z0 + Dd / 2.0)]
	var si := 0
	for k in ["chest", "forge", "garden", "fire", "shelf", "rack"]:
		if int(f.get(k, 0)) <= 0 or si >= spots.size(): continue
		var q: Vector2 = spots[si]; si += 1
		match k:
			"chest":
				for c in int(f.chest): bx.call(Vector3(0.9, 0.6, 0.6), Vector3(q.x, 0.3 + c * 0.6, q.y), t._surf("wood", Color("#8a5a30"), 0.6))
				st.call("hchest", "your chest", q)
			"forge":
				bx.call(Vector3(1.0, 0.9, 0.7), Vector3(q.x, 0.45, q.y), t._surf("castle", Color("#5a5450"), 0.5))
				light.call(Color("#ff8a3a"), 1.2, 4.0, Vector3(q.x, 1.2, q.y))
				st.call("hforge", "your forge", q)
			"garden":
				bx.call(Vector3(1.6, 0.25, 1.0), Vector3(q.x, 0.12, q.y), t._mat(Color("#4a3a26")))
				for i in 5: bx.call(Vector3(0.12, 0.35, 0.12), Vector3(q.x - 0.6 + i * 0.3, 0.4, q.y), t._mat(Color("#5aa04a")))
				st.call("hgarden", "your garden", q)
			"fire":
				bx.call(Vector3(1.4, 1.2, 0.5), Vector3(q.x, 0.6, q.y), t._surf("castle", Color("#8a7a6a"), 0.5))
				light.call(Color("#ff9a4a"), 1.6, 5.0, Vector3(q.x, 0.8, q.y + 0.4))
				st.call("hfire", "your fireplace", q)
			"shelf": bx.call(Vector3(1.2, 1.8, 0.35), Vector3(q.x, 0.9, q.y), t._surf("wood", Color("#6a4428"), 0.6))
			"rack": bx.call(Vector3(1.2, 1.4, 0.2), Vector3(q.x, 0.7, q.y), t._surf("wood", Color("#6a4428"), 0.6))
		solid.call(q)
	if int(f.get("rug", 0)): bx.call(Vector3(maxf(2.0, W - 4.0), 0.02, maxf(1.5, Dd - 4.0)), Vector3(x0 + W / 2.0, 0.08, z0 + Dd / 2.0), t._mat(Color("#7a2a3a")))
	if int(f.get("banner", 0)):
		for dx in [-1.8, 1.8]:
			var q2: Vector2 = F.call(Vector2(x0 + W / 2.0 + dx, z0 + Dd - 0.06))
			Town.banner(n, Vector3(q2.x, 2.0, q2.y), 0.0, Vector2(0.7, 1.4))
	if int(f.get("plant", 0)):
		for q2 in [Vector2(x0 + 0.5, z0 + Dd - 0.5), Vector2(x0 + W - 0.5, z0 + Dd - 0.5)]:
			bx.call(Vector3(0.4, 0.4, 0.4), Vector3(q2.x, 0.2, q2.y), t._mat(Color("#8a5a3a")))
			bx.call(Vector3(0.5, 0.6, 0.5), Vector3(q2.x, 0.7, q2.y), t._mat(Color("#4a8a3a")))
	if int(f.get("trophy", 0)):
		var T2: Dictionary = g.prog.get("trophies", {})
		var k2 := 0
		for b in T2:
			if k2 >= 4: break
			var q3: Vector2 = F.call(Vector2(x0 + 0.06, z0 + 2.0 + k2 * 1.4))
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


static func low_at(g) -> Vector2:
	return Vector2(g.wild.gate.x - 17.5, g.wild.gate.y - 0.5)


## Lower Aldmoor's houses and people, built when you come near (orqLow)
static func low_build(g, par: Node3D) -> Dictionary:
	var L := low_at(g)
	var n := Node3D.new(); par.add_child(n)
	var boxes: Array = []
	for i in LOW_HOUSES.size():
		var h: Array = LOW_HOUSES[i]
		var ht := 2.8 + (i % 3) * 0.3
		var cx: float = L.x + h[0] + h[2] / 2.0; var cz: float = L.y + h[1] + h[3] / 2.0
		var gy := Wild.gy(cx, cz)
		# the poor end of town: weathered plaster, patched roofs (thatch on every other house), no two quite alike
		var o := {"h": ht, "door": "s" if h[1] < 0 else "n", "wall": Color("#c8bca4") if i % 2 == 0 else Color("#b8ae9a"), "lamp": i % 3 == 0}
		if i % 2 == 1: o.roof_key = "world/thatch"; o.roof_tint = Color("#b8a888")
		else: o.roof = Color("#8a3a22")
		HouseKit.build(n, L.x + h[0], L.y + h[1], h[2], h[3], gy, o)
		boxes.append(Rect2(L.x + h[0], L.y + h[1], h[2], h[3]))
	var lab := Label3D.new(); lab.text = "Lower Aldmoor"; lab.modulate = Color("#f6cf4e"); lab.outline_size = 12; lab.font_size = 64; lab.pixel_size = 0.005
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lab.position = Vector3(L.x + 2.0, Wild.gy(L.x, L.y) + 3.2, L.y - 3.0); n.add_child(lab)
	var folk: Array = []
	for q in LOW_FOLK:
		var x: float = L.x + q[2]; var z: float = L.y + q[3]
		var f := Folk.make("villager" if q[0] != "Sister Pell" else "robe", q[4], "", 1.0, hash(q[0]), q[0]); f.position = Vector3(x, Wild.gy(x, z), z); f.player_ref = g.player; n.add_child(f)
		folk.append({"x": x, "z": z, "key": "n:" + q[0], "name": q[0], "extra": {"job": "someone " + q[1], "g": q[5]}, "lines": q[6]})
	return {"node": n, "boxes": boxes, "folk": folk}


## the houses are solid (orqLowCollide)
static func low_collide(p, boxes: Array) -> void:
	if p.jy > 6.0: return
	for B in boxes:
		var x0: float = B.position.x - 0.35; var x1: float = B.end.x + 0.35; var z0: float = B.position.y - 0.35; var z1: float = B.end.y + 0.35
		if p.x > x0 and p.x < x1 and p.z > z0 and p.z < z1:
			var dl: float = p.x - x0; var dr: float = x1 - p.x; var du: float = p.z - z0; var dd: float = z1 - p.z
			var m := minf(minf(dl, dr), minf(du, dd))
			if m == dl: p.x = x0
			elif m == dr: p.x = x1
			elif m == du: p.z = z0
			else: p.z = z1
