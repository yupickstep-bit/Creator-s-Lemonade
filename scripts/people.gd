class_name People
extends Node3D
## Aldmoor's townsfolk and what goes with them (port of the original's RFOLKD, rFolkPlan, rFolkTick, RGOALT,
## rFolkChat, the shrine and Church of Lefisha, rLefVisit, rCeremony, t5wedding and rTrackTick):
## - Fourteen townsfolk who live their days: home at night, morning at the fountain, work from eight till six
##   with lunch at noon, evenings out with friends, and now and then something unexpected. They walk the
##   streets on real paths and stop if you're in their way.
## - Goals that last for days (Jory travels to play in another kingdom, Aldo repairs the Guild's stonework,
##   Rosa brews a new batch...): their plans follow them, and they tell you about it.
## - When two of them meet and you're close, you overhear them.
## - The Shrine of Lefisha in the plaza: take the vow of her Church and pray (twelve prayers, by your Faith).
## - Weddings (with a ring, or a Ring of Starlight for a goddess), married life, and Lefisha's Lounge.
## - Tracking someone: a marker over their head.

const FOLK := [
	{"fid": "hilde", "name": "Hilde", "k": "villager", "c": "#8a6a8a", "g": "f", "who": {"job": "the washerwoman", "age": "adult"}, "work": "fountain", "eve": ["tavern", "fountain"]},
	{"fid": "bram", "name": "Bram", "k": "villager", "c": "#7a6a3a", "g": "m", "who": {"job": "a farmhand", "age": "adult", "sty": "folksy"}, "work": "market", "eve": ["tavern", "gate"]},
	{"fid": "odo", "name": "Odo", "k": "merchant", "c": "#c84a3a", "g": "m", "who": {"job": "the town crier", "age": "adult", "sty": "merry", "like": ["king", "festival", "music"]}, "work": "castle", "eve": ["tavern", "fountain"]},
	{"fid": "wren", "name": "Wren", "k": "villager", "c": "#5a6a8a", "g": "m", "teen": true, "who": {"job": "an apprentice at the forge", "age": "teen", "sty": "nervous", "like": ["weapon", "hero"]}, "work": "smithy", "eve": ["hall", "fountain"]},
	{"fid": "greta", "name": "Greta", "k": "robe", "c": "#4a7a4a", "g": "f", "who": {"job": "a herbalist", "age": "adult", "sty": "dreamy", "like": ["flower", "magic", "forest"]}, "work": "chapel", "eve": ["fountain", "chapel"]},
	{"fid": "corwin", "name": "Corwin", "k": "guard", "c": "", "g": "m", "who": {"job": "a town guard", "age": "adult", "sty": "gruff", "like": ["war", "king", "weapon"]}, "work": "patrol", "eve": ["tavern", "castle"]},
	{"fid": "isolde", "name": "Isolde", "k": "noble", "c": "#6a3a8a", "g": "f", "who": {"job": "a seamstress", "age": "adult", "sty": "courtly", "like": ["festival", "flower", "music"]}, "work": "market", "eve": ["fountain", "tower"]},
	{"fid": "fenn", "name": "Fenn", "k": "villager", "c": "#4a5a6a", "g": "m", "who": {"job": "an old fisherman", "age": "elder", "sty": "gruff", "like": ["sea", "drink", "weather"]}, "work": "gate", "eve": ["tavern"]},
	{"fid": "rosa", "name": "Rosa", "k": "merchant", "c": "#c86a4a", "g": "f", "who": {"job": "the tavern keeper", "age": "adult", "sty": "merry", "like": ["drink", "food", "music"]}, "work": "tavern", "eve": ["tavern"]},
	{"fid": "aldo", "name": "Aldo", "k": "villager", "c": "#8a8a7a", "g": "m", "who": {"job": "a stonemason", "age": "adult", "sty": "plain", "like": ["work", "king", "home"]}, "work": "hall", "eve": ["tavern", "fountain"]},
	{"fid": "maelis", "name": "Sister Maelis", "k": "robe", "c": "#e8e0d0", "g": "f", "who": {"job": "a sister of the chapel", "age": "adult", "sty": "pious", "like": ["faith", "lefisha", "flower"], "noRom": true}, "work": "chapel", "eve": ["chapel", "fountain"]},
	{"fid": "jory", "name": "Jory", "k": "merchant", "c": "#3a8a8a", "g": "m", "who": {"job": "a wandering minstrel", "age": "adult", "sty": "dreamy", "like": ["music", "travel", "love"]}, "work": "fountain", "eve": ["tavern"]},
	{"fid": "nell", "name": "Old Nell", "k": "villager", "c": "#a87a9a", "g": "f", "who": {"job": "a grandmother who feeds the birds", "age": "elder", "sty": "folksy", "like": ["animal", "family", "food"]}, "work": "fountain", "eve": ["chapel"]},
	{"fid": "garrick", "name": "Garrick", "k": "merchant", "c": "#6a5a3a", "g": "m", "who": {"job": "a porter for the market", "age": "adult", "sty": "sly", "like": ["money", "drink", "travel"]}, "work": "store", "eve": ["tavern", "gate"]},
]
## where the townsfolk go (AldmoorMap.PEOPLE: outside the shops, in the plaza, inside Rosa's tavern)
const SPOT := AldmoorMap.PEOPLE
const SPOTN := {"fountain": "by the well", "market": "at the market", "castle": "by the castle", "smithy": "at the smithy", "chapel": "at Lefisha's shrine",
	"tavern": "at Rosa's tavern", "tower": "by the Enchanter's", "hall": "by the Adventurers' Guild", "gate": "by the West Gate", "store": "by the Merchant's shop",
	"wand": "by the Wand Shop", "trader": "by the material trader", "office": "by the Housing Office", "home": "at home", "patrol": "walking the walls"}
## goals that last: what each person is working towards (RGOALT)
const GOALS := {
	"jory": [{"k": "travel", "days": 2, "away": [7, 23], "txt": "travelling to play in another kingdom", "why": "A minstrel who stays in one town runs out of songs."}],
	"fenn": [{"k": "fish", "days": 1, "at": "gate", "txt": "fishing all day down by the old gate", "why": "The fish bite best after rain, and my knees like the quiet."}],
	"greta": [{"k": "herbs", "days": 1, "away": [8, 17], "txt": "out past the gates gathering herbs", "why": "Feverfew only grows in the wild grass, and the shrine needs it."}],
	"garrick": [{"k": "supply", "days": 2, "away": [6, 20], "txt": "on a supply run with the market carts", "why": "The storeroom is nearly empty, and coins do not grow on trees."}],
	"corwin": [{"k": "patrol", "days": 2, "at": "gate", "txt": "walking the long patrol: gate, walls, castle", "why": "The captain wants the walls checked twice a day since the Depths opened."}],
	"aldo": [{"k": "build", "days": 3, "at": "hall", "txt": "repairing the stonework of the Adventurers' Guild", "why": "A crack in the arch. If I leave it, the whole front comes down by winter."}],
	"wren": [{"k": "ore", "days": 1, "at": "market", "txt": "fetching ore for the forge", "why": "Master Brandt says an apprentice who cannot carry ore cannot carry a hammer."}],
	"isolde": [{"k": "cloth", "days": 1, "at": "market", "txt": "choosing cloth for a wedding dress", "why": "A commission from a lady at the castle. Very particular, she is."}],
	"nell": [{"k": "visit", "days": 1, "at": "chapel", "txt": "praying for my sister at Lefisha's shrine", "why": "It was her birthday. Somebody has to bring the flowers."}],
	"bram": [{"k": "field", "days": 1, "away": [6, 12], "txt": "working the fields outside the walls in the morning", "why": "The barley does not care that there are monsters about."}],
	"maelis": [{"k": "vigil", "days": 1, "at": "chapel", "txt": "keeping a vigil at the shrine", "why": "Someone must pray for the delvers who went down and did not come back."}],
	"hilde": [{"k": "laundry", "days": 1, "at": "fountain", "txt": "doing the castle's laundry at the well", "why": "The castle sends down three baskets every week. Every week!"}],
	"rosa": [{"k": "brew", "days": 2, "at": "tavern", "txt": "brewing a new batch of ale", "why": "The last batch went sour. Never again."}],
	"odo": [{"k": "cry", "days": 1, "at": "fountain", "txt": "crying the news by the well", "why": "It is my job to tell the town what happens. Somebody should."}],
}
## the Church of Lefisha: ranks by Faith, and twelve prayers (STYCR, STYPR)
const RANKS := [[0, "Seeker"], [15, "Acolyte"], [40, "Deacon"], [75, "Priest"], [110, "High Priest"], [150, "Voice of Lefisha"]]
const PRAYERS := [[1, "Morning Prayer", "Heal a third of your health."], [5, "Blessing of Bread", "Receive a healing potion."],
	[10, "Light of Lefisha", "+10% damage for ten minutes."], [20, "Guidance", "Hidden places nearby are named to you (out in the world)."],
	[30, "Mercy", "The next blow that would kill you leaves you standing."], [45, "Blessing of the Road", "Move 10% faster for ten minutes."],
	[60, "Soul's Rest", "Stamina and mana are restored in full."], [75, "Sanctuary", "Carried home to Aldmoor (from the open world)."],
	[90, "Lefisha's Favour", "+15% EXP for twenty minutes."], [110, "Miracle", "Fully healed, and your stamina, mana and potions' wait are restored."],
	[130, "Remembrance", "Lefisha tells you what was cut out of the Chronicle."], [150, "The Open Door", "Enter Lefisha's Lounge, as only the most faithful may."]]
const PAGES := ["\"You want to know what they cut out. I will tell you, little soul, because I was there, and because I am tired of being the only one who remembers.\"",
	"\"We made you, and then we could not agree what you were for. Dravok and Vaelthor said you should be ruled. Othryx said you should be left to end. Xaltherion said it did not matter. And my husband said you should be free, and that he would stand in front of anyone who said otherwise.\"",
	"\"There was a war. I will not describe it. At the end of it something we had locked away, long before, began to come loose, because we were not watching it. Harishmal went to hold the door. He held it. That is how he died: not fighting us, but doing our work while we fought.\"",
	"\"The other ten of us were so ashamed that we sealed ourselves away, each alone. That was a second cowardice, and it is the one I regret. The people who watched it happen wrote it down, and then made themselves forgotten, so that the thing behind the door could never learn from them where the locks are.\"",
	"\"There. Now two of us remember.\""]
const RING := 5000
const STAR := 150000

var g
var list: Array = []        # the townsfolk: {fid, name, d, node, x, z, home, plan, path, vis, spd, hr, idle, asleep}
var grid := PackedByteArray()
var shrine: Vector2 = AldmoorMap.SPOT.shrine
var shrine_node: Node3D = null
var chat_t := 6.0
var chat_last := ""
var buffs := {}             # prayer blessings: k -> seconds left ("dmg", "spd", "xp")
var lounge: Control = null


func hour() -> float:
	return fmod((g.sky.tod if g.sky else 0.25) * 24.0 + 6.0, 24.0)


func day() -> int: return int(g.sky.dayn) if g.sky else 0


func persona_of(d: Dictionary) -> Dictionary:
	var who: Dictionary = d.who.duplicate(); who.g = d.g
	return Talk.persona("folk:" + d.fid, d.name, {"who": who, "g": d.g, "age": who.age, "job": who.job})


# ---------------------------------------------------------------- the town's people (rFolkSpawn, rFolkTick)

func clear() -> void:
	for f in list:
		if is_instance_valid(f.node): f.node.queue_free()
	list = []
	if is_instance_valid(shrine_node): shrine_node.queue_free()
	shrine_node = null


## called when Aldmoor is built
func spawn() -> void:
	clear()
	Talk.setup()
	regrid()
	_build_shrine()
	for i in FOLK.size():
		var d: Dictionary = FOLK[i]
		var elder: bool = d.who.age == "elder"
		var k: float = 0.85 if d.get("teen", false) else (0.95 if elder else 1.0)
		var node := Folk.make(d.k, d.c, "", k, hash(d.fid), d.fid + ":" + d.g)
		node.player_ref = g.player
		node.work_hint = str(d.who.get("job", "")); node.work_at = str(d.work); node.elder = elder   # what a lively body does at work (folk_anims.json)
		g.town.add_child(node)
		var f := {"fid": d.fid, "name": d.name, "d": d, "node": node, "home": home_of(d.fid), "plan": {}, "path": [], "vis": true, "spd": 1.05 if elder else 1.45,
			"hr": -1, "idle": 0.0, "x": 0.0, "z": 0.0, "asleep": false}
		var p := plan(f, day(), hour())
		f.plan = p
		node.position = Vector3(0, 0, 0)
		list.append(f)
		settle(f)
		f.hr = floori(hour())


## where someone lives (AldmoorMap.HOMES; Wren on his cot in the Weaponsmith's): {id, out, door, in, bed: {at, ry}, room}
## or {} if the house isn't built
func home_of(fid: String) -> Dictionary:
	var id := AldmoorMap.home_of(fid)
	if id == "" or g.town == null: return {}
	var H: Dictionary = {}
	for h: Dictionary in Interiors.houses.get(Town.OWNER, []):
		if str(h.id) == ("wsmith" if id == "wsmith" else "home:" + id): H = h; break
	if H.is_empty(): return {}
	var P: Dictionary = H.P
	var bed := {}
	if id == "wsmith": bed = {"at": AldmoorMap.WREN_COT, "ry": PI}
	else:
		var who: Array = AldmoorMap.HOMES[id].who
		var beds: Array = P.beds
		if not beds.is_empty(): bed = beds[maxi(0, who.find(fid)) % beds.size()]
		else: bed = {"at": P["in"], "ry": float(P.yaw) + PI}
	return {"id": str(H.id), "out": P.out, "door": P.door, "in": P["in"], "bed": bed, "foot": P.foot}


## put someone straight where their plan has them (when the town is built): in bed, out of town, or at their spot
func settle(f: Dictionary) -> void:
	var p: Dictionary = f.plan
	f.path = []; f.seat = _place(f)
	if f.asleep: _wake(f)
	if p.k == "away":
		var gq: Vector2 = SPOT.gate
		f.x = gq.x; f.z = gq.y; _show(f, false)
	elif p.k == "home" and not (f.home as Dictionary).is_empty():
		_show(f, true)
		var b: Vector2 = f.home.bed.at
		f.x = b.x; f.z = b.y
		if bed_time(hour()): _sleep(f)
	else:
		var at: Vector2 = f.seat.at
		f.x = at.x + randf_range(-1.5, 1.5); f.z = at.y + randf_range(-1.5, 1.5)
		if not _open(f.x, f.z) or _bld_at(Vector2(f.x, f.z)) != _bld_at(at): f.x = at.x; f.z = at.y
		_show(f, true)
	if not f.asleep: f.node.position = Vector3(f.x, 0, f.z)


## their own place at the spot they are off to. In Rosa's tavern she stands behind the bar and everybody else has a seat to
## themselves: a whole evening's company stood in one another on one point, and nobody could talk to her
func _place(f: Dictionary) -> Dictionary:
	var at: Vector2 = SPOT.get(f.plan.get("at", ""), SPOT.fountain)
	var B := _bld_at(at)
	if B.is_empty(): return {"at": at}
	if f.d.work == f.plan.at: return B.work[0]
	for s: Dictionary in B.seats:
		if not list.any(func(o): return not is_same(o, f) and is_same(o.get("seat"), s)): return s
	return {"at": at}


## is it time to be asleep? (homes.json schedule: bed .. wake)
static func bed_time(hr: float) -> bool:
	var S: Dictionary = Interiors.data().get("schedule", {})
	return hr >= float(S.get("bed", 21.5)) or hr < float(S.get("wake", 6.5))


## lie down in bed: on the mattress, head on the pillow, under the blanket (Folk.home_pose, Folk.lie)
func _sleep(f: Dictionary) -> void:
	if (f.home as Dictionary).is_empty(): return
	f.asleep = true
	var b: Dictionary = f.home.bed
	var ry: float = float(b.ry)
	f.x = (b.at as Vector2).x; f.z = (b.at as Vector2).y
	var n: Folk = f.node
	n.home_pose("sleep_bed", str(f.home.id))
	n.lie(Vector3(f.x, HomeKit.MATTRESS.bed, f.z), ry)


## get up: stand beside the bed
func _wake(f: Dictionary) -> void:
	f.asleep = false
	var n: Folk = f.node
	n.home_pose("")
	if not (f.home as Dictionary).is_empty():
		var b: Dictionary = f.home.bed
		var ry: float = float(b.ry)
		var side := Vector2(cos(ry), -sin(ry))
		var q: Vector2 = (b.at as Vector2) + side * 0.85
		if g.dun.collide(q.x, q.y, 0.2): q = (b.at as Vector2) - side * 0.85
		f.x = q.x; f.z = q.y
	n.position = Vector3(f.x, 0, f.z)


## the town's walking grid: open tiles, with every building's footprint blocked (people go in and out by its doorway:
## _way). Again whenever a building changes (your house).
func regrid() -> void:
	var N: int = g.dun.N
	grid.resize(N * N)
	for z in N:
		for x in N: grid[z * N + x] = 0 if g.dun.is_wall(x + 0.5, z + 0.5) else 1
	for H: Dictionary in Interiors.houses.get(Town.OWNER, []):
		var fb: PackedFloat32Array = (H.P as Dictionary).foot
		for z in range(floori(fb[1] - fb[3]), floori(fb[1] + fb[3]) + 1):
			for x in range(floori(fb[0] - fb[2]), floori(fb[0] + fb[2]) + 1):
				if x >= 0 and z >= 0 and x < N and z < N and Interiors.hit_point(fb, x + 0.5, z + 0.5, 0.0): grid[z * N + x] = 0
	for f in list:
		f.home = home_of(f.fid)


## the building (its plan) whose footprint holds q, or {}
func _bld_at(q: Vector2) -> Dictionary:
	for H: Dictionary in Interiors.houses.get(Town.OWNER, []):
		if Interiors.hit_point((H.P as Dictionary).foot, q.x, q.y, 0.0): return H.P
	return {}


## the way from a to b through the streets, out of the building a is in by its doorway and into the one b is in
func _way(a: Vector2, b: Vector2) -> Array:
	var A := _bld_at(a); var B := _bld_at(b)
	if not A.is_empty() and not B.is_empty() and A.id == B.id: return Interiors.via(A, a, b) + [b]
	var L: Array = []
	var from := a
	if not A.is_empty():
		L.append_array(Interiors.via(A, a, A["in"]) + [A["in"], A.door, A.out]); from = A.out
	var to := b if B.is_empty() else (B.out as Vector2)
	var mid := path(from, to)
	if mid.is_empty(): mid = [to]
	L.append_array(mid)
	if not B.is_empty(): L.append_array([B.door, B["in"]] + Interiors.via(B, B["in"], b) + [b])
	return L


func _open(x: float, z: float) -> bool:
	var N: int = g.dun.N
	var i := floori(x); var j := floori(z)
	return i >= 0 and j >= 0 and i < N and j < N and grid[j * N + i] == 1


func _show(f: Dictionary, on: bool) -> void:
	f.vis = on
	f.node.visible = on


## a goal that lasts for days, the same in every game (rgoalFor)
func goal_for(fid: String, d: int):
	if not (g.prog.get("rgoal") is Dictionary): g.prog.rgoal = {}
	var G: Dictionary = g.prog.rgoal
	var gl = G.get(fid)
	if gl is Dictionary and d >= int(gl.start) and d < int(gl.end): return gl
	var T: Array = GOALS.get(fid, [])
	if T.is_empty(): return null
	if gl is Dictionary and d < int(gl.end) + 1: return null
	var h := Talk.h32(fid + ":g:" + str(d))
	if h % 100 >= 38: return null
	var t: Dictionary = T[h % T.size()]
	var ng := {"k": t.k, "start": d, "end": d + int(t.days), "fid": fid}
	G[fid] = ng
	return ng


func goal_def(fid: String, gl):
	if not (gl is Dictionary): return null
	for t in GOALS.get(fid, []):
		if t.k == gl.k: return t
	return null


## what someone wants to be doing at this hour (rFolkPlan): the same plan all hour, but each hour can surprise
func plan(f: Dictionary, d: int, hr: float) -> Dictionary:
	var R := RandomNumberGenerator.new(); R.seed = Talk.h32(f.fid + ":" + str(d) + ":" + str(floori(hr)))
	var r := R.randf()
	var D: Dictionary = f.d
	var p := {}
	if hr >= 22 or hr < 6: return {"k": "home", "at": "home"}
	if r < 0.12: p = {"k": "errand", "at": SPOT.keys()[R.randi() % SPOT.size()]}
	elif r < 0.2 and hr >= 17:
		for o in list:
			if o != f and Talk.pair(persona_of(D), persona_of(o.d)) == "friend": p = {"k": "friend", "at": "", "with": o.fid}; break
	if p.is_empty():
		if hr < 8: p = {"k": "morning", "at": "fountain" if R.randf() < 0.5 else ("gate" if D.work == "patrol" else D.work)}
		elif hr >= 12 and hr < 13: p = {"k": "lunch", "at": "tavern" if R.randf() < 0.5 else "market"}
		elif hr < 18: p = {"k": "work", "at": (("gate" if floori(hr) % 2 else "castle") if D.work == "patrol" else D.work)}
		else: p = {"k": "evening", "at": D.eve[R.randi() % D.eve.size()]}
	# goals that last for days
	var gl = goal_for(f.fid, d); var T = goal_def(f.fid, gl)
	if T != null:
		if T.has("away") and hr >= T.away[0] and hr < T.away[1]: p = {"k": "away", "at": "gate", "g": T}
		elif T.has("at") and p.k != "lunch" and hr >= 8 and hr < 18: p = {"k": "goal", "at": T.at, "g": T}
	if g.world2: p = g.world2.plan_hook(f, p)   # rain sends people under a roof (Part 49)
	return p


func tick(dt: float) -> void:
	for b in buffs.keys():
		buffs[b] -= dt
		if buffs[b] <= 0.0: buffs.erase(b)
	if not g.in_town or list.is_empty() or g.town.inside != "": return
	var hr := hour(); var d := day(); var p = g.player
	for f in list:
		var H := floori(hr)
		if f.hr != H:
			f.hr = H
			var np := plan(f, d, hr)
			if np.k != f.plan.get("k") or np.get("at") != f.plan.get("at") or np.get("with") != f.plan.get("with"): f.plan = np; f.path = []; f.seat = _place(f)
		if f.get("hold", false): continue
		var pl: Dictionary = f.plan
		var homing: bool = pl.k == "home" and not (f.home as Dictionary).is_empty()
		if f.asleep:
			if homing and bed_time(hr): continue   # asleep in bed: talk to them and they wake grumbling (Talk.woke)
			_wake(f)
		var goal: Vector2
		if pl.k == "friend":
			var w = list.filter(func(o): return o.fid == pl.with)
			goal = Vector2(w[0].x + 0.9, w[0].z) if not w.is_empty() else SPOT.fountain
		elif homing: goal = f.home.bed.at
		elif pl.k in ["home", "away"]: goal = SPOT.gate
		else: goal = f.seat.at
		if pl.k == "away" and not f.vis: continue
		if pl.k != "away" and not f.vis:   # back into town through the West Gate
			var gq: Vector2 = SPOT.gate
			f.x = gq.x; f.z = gq.y; _show(f, true); f.path = []
		var dg := Vector2(goal.x - f.x, goal.y - f.z).length()
		if f.node.activity_t <= 0.0: f.node.activity = "work" if pl.k == "work" and f.path.is_empty() and dg < 1.6 else ""
		if f.path.is_empty():
			if homing:
				if dg < 0.35:
					if bed_time(hr): _sleep(f); continue
				else: f.path = _way(Vector2(f.x, f.z), goal)
			elif pl.k in ["home", "away"]:
				if dg < 1.2: _show(f, false)
				else: f.path = _way(Vector2(f.x, f.z), goal)
			elif f.seat.has("ry") and dg < 0.05:   # there: behind the bar, or seated at the table
				if f.seat.has("face"): f.node.home_pose("sit_eat" if pl.k in ["lunch", "evening"] else "sit_chair")
				f.node.rotation.y = f.seat.ry
			elif dg < 1.6:
				f.idle -= dt
				if f.idle <= 0.0:
					f.idle = 4.0 + randf() * 9.0
					if randf() < 0.45:
						var a := randf() * TAU; var rr := 0.8 + randf() * 1.8
						var tx := goal.x + cos(a) * rr; var tz := goal.y + sin(a) * rr
						if _open(tx, tz) and _bld_at(Vector2(tx, tz)).is_empty() and _bld_at(goal).is_empty(): f.path = [Vector2(tx, tz)]
			elif dg >= 0.4:
				f.path = _way(Vector2(f.x, f.z), goal)
		if not f.path.is_empty():
			if f.node.rest != "": f.node.home_pose("")
			var t: Vector2 = f.path[0]
			var dx: float = t.x - f.x; var dz: float = t.y - f.z; var dd := Vector2(dx, dz).length()
			var st: float = f.spd * dt
			# stop politely if you're standing in their way
			var pd := Vector2(p.x - f.x, p.z - f.z).length()
			var wait = pd < 0.9 and ((p.x - f.x) * dx + (p.z - f.z) * dz) > 0
			if not wait:
				if dd <= st:
					f.x = t.x; f.z = t.y; f.path.pop_front()
				else:
					f.x += dx / dd * st; f.z += dz / dd * st
					f.node.rotation.y = lerp_angle(f.node.rotation.y, atan2(dx, dz), minf(1.0, dt * 8.0))
		f.node.position = Vector3(f.x, 0, f.z)
	_overheard(dt)


## the way there on the town's grid (rFolkPath): breadth-first, then smoothed
func path(a: Vector2, b: Vector2) -> Array:
	var N: int = g.dun.N
	var s := floori(a.y) * N + floori(a.x); var t := floori(b.y) * N + floori(b.x)
	if s < 0 or t < 0 or s >= N * N or t >= N * N or grid[t] == 0: return []
	var prev := PackedInt32Array(); prev.resize(N * N); prev.fill(-1)
	var q := [s]; prev[s] = s; var h := 0
	while h < q.size():
		var c: int = q[h]; h += 1
		if c == t: break
		var cx := c % N; var cz := c / N
		for dd in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var X: int = cx + dd[0]; var Z: int = cz + dd[1]
			if X < 0 or Z < 0 or X >= N or Z >= N: continue
			var k := Z * N + X
			if grid[k] == 1 and prev[k] < 0: prev[k] = c; q.append(k)
	if prev[t] < 0: return []
	var P: Array = []
	var c2 := t
	while c2 != s: P.push_front(Vector2(c2 % N + 0.5, c2 / N + 0.5)); c2 = prev[c2]
	# skip points that can be seen in a straight line
	var out: Array = []; var i := 0; var cur := a
	while i < P.size():
		var j := P.size() - 1
		while j > i and not _clear(cur, P[j]): j -= 1
		out.append(P[j]); cur = P[j]; i = j + 1
	return out


func _clear(p: Vector2, q: Vector2) -> bool:
	var n := ceili(p.distance_to(q) * 3.0)
	for k in range(1, n):
		var x := p.x + (q.x - p.x) * k / n; var z := p.y + (q.y - p.y) * k / n
		for o in [Vector2.ZERO, Vector2(0.32, 0), Vector2(-0.32, 0), Vector2(0, 0.32), Vector2(0, -0.32)]:
			if not _open(x + o.x, z + o.y): return false
	return true


## two townsfolk meeting, when you're close enough to overhear (rFolkChat)
func _overheard(dt: float) -> void:
	chat_t -= dt
	if chat_t > 0.0 or g.talk_ui.visible: return
	chat_t = 7.0 + randf() * 6.0
	var p = g.player
	var L: Array = list.filter(func(f): return f.vis and not f.get("asleep", false) and f.path.is_empty() and Vector2(f.x - p.x, f.z - p.z).length() < 7.0)
	for a in L:
		for b in L:
			if a == b or Vector2(a.x - b.x, a.z - b.z).length() > 3.0: continue
			var rel := Talk.pair(persona_of(a.d), persona_of(b.d))
			var ga = a.plan.get("g")
			var line := ""
			if g.world2 and g.world2.raining() and randf() < 0.5: line = Talk.p(["Some weather, eh?", "I'm soaked through.", "Rain, rain, rain."])
			elif ga != null and randf() < 0.5: line = "I've been %s." % ga.txt
			elif rel == "friend": line = Talk.p(["Good to see you!", "Coming to the tavern later?", "How is the family?"])
			elif rel == "rival": line = Talk.p(["Oh. It's you.", "Still here, are you?"])
			else: line = Talk.p(["Morning.", "Busy day?", "Fine weather for it.", "Heard the King's in a mood."])
			if line != chat_last:
				chat_last = line
				g.say("%s (to %s): \"%s\"" % [a.name.split(" ")[-1], b.name.split(" ")[-1], line], Color("#d8c8a8"))
				a.node.chat_with(b.node, 6.0); b.node.chat_with(a.node, 6.0, true)   # they turn to each other: one talks, one listens
				return


## where someone is right now, in words (rFolkWhere)
func where(key: String) -> String:
	if key == "n:Lefisha": return "at her shrine in the plaza, or in her lounge above the world"
	if not key.begins_with("folk:"): return {"n:King Aldric": "on his dais in the plaza", "n:the Merchant": "at his shop on the north side of the plaza", "n:the Gambler": "at the gambling house",
		"n:the Enchanter": "at her house on the north side of the plaza", "n:the Royal Steward": "in the Royal Treasury", "n:the Guild Master": "at the Adventurers' Guild"}.get(key, "around town")
	var fid := key.substr(5)
	for f in list:
		if f.fid == fid:
			var p: Dictionary = f.plan
			match p.get("k", ""):
				"home": return "at home, asleep by now" if bool(f.get("asleep", false)) else "at home"
				"away": return "out of town today"
				"friend": return "visiting a friend"
			return SPOTN.get(p.get("at", ""), "around town")
	for d in FOLK:
		if d.fid == fid: return SPOTN.get(d.work, "around town") + " during the day"
	return "around town"


## what they say they're doing today, and why (rFolkSched with goals)
func sched(key: String) -> String:
	if not key.begins_with("folk:"): return ""
	var fid := key.substr(5)
	var f = null
	for o in list:
		if o.fid == fid: f = o
	var D: Dictionary = {}
	for d in FOLK:
		if d.fid == fid: D = d
	if D.is_empty(): return ""
	var wk: String = SPOTN.get("gate" if D.work == "patrol" else D.work, "around town")
	var p: Dictionary = f.plan if f != null else {}
	var now := ""
	match p.get("k", ""):
		"work": now = "I'm working %s." % wk
		"lunch": now = "Lunch! Off to %s." % SPOTN.get(p.at, "eat")
		"evening": now = "Done for the day. Heading %s." % SPOTN.get(p.at, "out")
		"friend": now = "Going to see a friend."
		"errand": now = "Running an errand, %s." % SPOTN.get(p.at, "in town")
		"morning": now = "Just up. Getting started %s." % SPOTN.get(p.at, "")
		"goal": now = "Today I'm %s. %s" % [p.g.txt, p.g.why]
		"shelter": now = Talk.p(["Keeping out of the rain!", "Waiting for this rain to pass."])
	var eve: Array = D.eve.map(func(e): return SPOTN.get(e, e))
	return now + " {Most days I'm %s from eight till six, with lunch at noon.|I work %s most of the day. Evenings, %s.|Up at six, %s all day, home by ten.} {Sometimes I do something different, mind.|Unless something comes up.|}" % [wk, wk, " or ".join(eve), wk]


# ---------------------------------------------------------------- the Shrine of Lefisha

func _build_shrine() -> void:
	var n := Node3D.new(); n.position = Vector3(shrine.x, 0, shrine.y)
	var M: StandardMaterial3D = Art.pack_material("lands/blank_stone", Color("#a8a6a2"), true, false)
	if M == null: M = StandardMaterial3D.new(); M.albedo_color = Color("#8a8884"); M.roughness = 0.9
	var ped := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.55; cm.bottom_radius = 0.65; cm.height = 0.5; ped.mesh = cm; ped.material_override = M; ped.position.y = 0.25; n.add_child(ped)
	var lef := Folk.make("robe", "#fbf4ff", "#f0d8f8", 0.9, 77, "lefisha"); lef.look = false
	lef.scale = Vector3.ONE * 0.9   # a statue keeps its carved size
	lef.still = true; lef.position.y = 0.5
	lef.to_stone(Color("#b4b2ae"))   # grey stone (owner: a real statue, grey and still)
	n.add_child(lef)
	var l := OmniLight3D.new(); l.light_color = Color("#fff0c0"); l.light_energy = 1.4; l.omni_range = 5.0; l.position.y = 2.4; n.add_child(l)
	Signs.tag(n, "Shrine of Lefisha", Vector3(0, 2.6, 0), Color("#f6cfe8"))
	g.town.add_child(n)
	shrine_node = n
	g.town.stations.append({"key": "shrine", "n": "Shrine of Lefisha", "x": shrine.x, "z": shrine.y + 0.9, "node": n})


func church() -> Dictionary:
	if not (g.prog.get("church") is Dictionary): g.prog.church = {"m": false, "n": 0, "pr": {}, "mercy": false}
	return g.prog.church


func rank() -> int:
	var f := maxi(1, Skills.skill(g, "fth")); var r := 0
	for i in RANKS.size():
		if f >= RANKS[i][0]: r = i
	return r


func vow() -> String:
	var C := church()
	if C.m: return ""
	C.m = true; C.n = 0; C.pr = {}
	Sfx.play("stairs")
	return "\"Welcome, little soul. I heard that.\""


## pray one of the twelve prayers (once a day each); returns what happens
func pray(i: int) -> String:
	var C := church(); var P: Array = PRAYERS[i]; var p = g.player
	if not C.m: return "Take the vow first."
	if maxi(1, Skills.skill(g, "fth")) < int(P[0]): return "Your Faith is not yet strong enough (%d needed)." % P[0]
	if int(C.pr.get(str(i), -1)) == day(): return "You have already prayed that today."
	match i:
		0: p.mend(p.max_hp * 0.34)
		1: p.potions += 1
		2: buffs.dmg = 600.0
		3:
			if not g.in_wild: return "Pray this one out in the open world."
			var L: Array = []
			if p.mv:
				for A in p.mv.spires: L.append("a stone spire %d paces %s" % [roundi(Vector2(A.x - p.x, A.z - p.z).length()), Transport.dir_name(A.x - p.x, A.z - p.z)])
				for Cc in p.mv.caches: L.append("something sunken %d paces %s" % [roundi(Vector2(Cc.x - p.x, Cc.z - p.z).length()), Transport.dir_name(Cc.x - p.x, Cc.z - p.z)])
			for Q in Realms.ruins: if Vector2(Q.x - p.x, Q.z - p.z).length() < 320: L.append("old stones %d paces %s" % [roundi(Vector2(Q.x - p.x, Q.z - p.z).length()), Transport.dir_name(Q.x - p.x, Q.z - p.z)])
			C.pr[str(i)] = day(); C.n = int(C.n) + 1
			return "Lefisha shows you: " + (", ".join(L.slice(0, 5)) if not L.is_empty() else "nothing hidden near here. Walk on.") + "."
		4: C.mercy = true
		5: buffs.spd = 600.0
		6: p.stam = p.stam_max(); p.mana = p.mana_max(); p.exh = false
		7:
			if not g.in_wild: return "Pray this one out in the open world."
			C.pr[str(i)] = day(); C.n = int(C.n) + 1
			g.stations.close(); g.enter_town(false, true)
			return "Sanctuary."
		8: buffs.xp = 1200.0
		9: p.hp = p.max_hp; p.stam = p.stam_max(); p.mana = p.mana_max(); p.pot_cd = 0.0; p.burn = 0.0; p.pT = 0.0
		10:
			C.pr[str(i)] = day(); C.n = int(C.n) + 1
			g.stations.close(); g.talk_ui.pages("The Missing Pages", PAGES, Callable())
			return "Remembrance."
		11:
			C.pr[str(i)] = day(); C.n = int(C.n) + 1
			g.stations.close(); open_lounge()
			return "The Open Door."
	C.pr[str(i)] = day(); C.n = int(C.n) + 1
	g.life.prayers = int(g.life.get("prayers", 0)) + 1
	Sfx.play("potion", -6.0, 1.2)
	g.fx_ring(Vector3(p.x, 0.05, p.z), 1.6, Color("#fff0b0"))
	return "Your prayer is answered: %s." % P[1]


## Mercy: the blow that would have killed you doesn't
func mercy() -> bool:
	var C := church()
	if not C.get("mercy", false): return false
	C.mercy = false
	g.player.hp = maxf(1.0, g.player.max_hp * 0.3)
	g.say("Mercy: Lefisha holds you up.", Color("#fff0b0"))
	g.fx_ring(Vector3(g.player.x, 0.05, g.player.z), 2.0, Color("#fff0b0"))
	return true


func dmg_mul() -> float: return (1.1 if buffs.has("dmg") else 1.0) * (1.08 if buffs.has("rest") else 1.0)   # Well Rested: +8%
func regen_add() -> float: return (2.0 if buffs.has("rest") else 0.0) + (2.0 if buffs.has("warm") else 0.0)
func spd_mul() -> float: return 1.1 if buffs.has("spd") else 1.0
func xp_mul() -> float: return 1.15 if buffs.has("xp") else 1.0


# ---------------------------------------------------------------- rings, weddings, married life

func buy_ring(star: bool) -> String:
	var S5 := Talk.st(g); var p = g.player
	var cost := STAR if star else RING
	if p.coins < cost: return "Not enough coins."
	p.coins -= cost
	if star: S5.star = int(S5.star) + 1; return "A Ring of Starlight. It hums like a held breath."
	S5.rings = int(S5.rings) + 1
	return "You bought a wedding ring. Propose to someone you are courting."


func engaged_key():
	for k in Talk.st(g).r:
		if Talk.st(g).r[k].st == "engaged": return k
	return null


func lover_key():
	for k in Talk.st(g).r:
		if Talk.st(g).r[k].st in ["dating", "engaged"]: return k
	return null


func name_of(key: String) -> String:
	for C in Realms.camps:
		if Shattered.talk_key(C) == key: return C.name   # their keys keep an older title
	if key.begins_with("n:"): return key.substr(2)
	if key.begins_with("folk:"):
		for d in FOLK:
			if d.fid == key.substr(5): return d.name
	return Talk.CACHE.get(key, {}).get("name", key)


## the wedding (t5wedding, rCeremony)
func wedding(key: String) -> String:
	var S5 := Talk.st(g); var M := Talk.rel(g, key)
	if M.st != "engaged": return "You are not engaged."
	if S5.get("wed") != null and S5.wed != key: return "You are already married."
	M.st = "married"; S5.wed = key
	M.a = minf(100.0, float(M.a) + 10.0); M.r = minf(100.0, float(M.r) + 10.0)
	var nm := name_of(key)
	var vows: Array
	if key == "n:Lefisha":
		vows = ["Lefisha takes your hands. Light pours from her fingers into yours.", "\"I have watched a thousand thousand souls. You are the one I chose to keep.\"",
			"\"From this day, my lounge is your home, and my light goes with you into the Depths.\"", "You are married to Lefisha, goddess of souls."]
	else:
		vows = ["Sister Maelis raises her hands over the two of you at Lefisha's shrine.", "\"Before Lefisha and all of Aldmoor, do you take one another, in light and in dark?\"",
			"%s: \"%s\"" % [nm, Talk.p(["I do. I always will.", "I do. Gods, I do.", "Yes. Yes, I do.", "I do, and I would again."])], "You: \"I do.\"", "You are married to %s. The whole town cheers." % nm]
	g.life.weddings = int(g.life.get("weddings", 0)) + 1
	g.player.recompute()
	g.talk_ui.pages("💍 A wedding", vows, Callable(self, "open_lounge") if key == "n:Lefisha" else Callable())
	Sfx.play("stairs")
	return "You are married to %s." % nm


func break_up() -> String:
	var k = lover_key()
	if k == null: return ""
	var M := Talk.rel(g, k); M.st = "ex"; M.a = float(M.a) - 30.0; M.r = maxf(0.0, float(M.r) - 50.0)
	return "You ended it."


func divorce() -> String:
	var S5 := Talk.st(g)
	if S5.get("wed") == null: return ""
	var M := Talk.rel(g, S5.wed); M.st = "ex"; M.a = float(M.a) - 40.0; M.r = 0.0; S5.wed = null
	g.player.recompute()
	return "You are divorced."


## married: a little stronger for having someone to come home to
func hp_mul() -> float:
	var S5 = g.prog.get("rel")
	if not (S5 is Dictionary) or S5.get("wed") == null: return 1.0
	return 1.1 if S5.wed == "n:Lefisha" else 1.05


## a husband, wife or goddess looks after you, once a day (t5spouseGift)
func spouse_gift(key: String) -> String:
	var S5 := Talk.st(g); var M := Talk.rel(g, key); var p = g.player
	if S5.get("wed") != key or int(M.get("gday", -1)) == day(): return ""
	M.gday = day()
	if key == "n:Lefisha":
		p.hp = p.max_hp; p.potions += 1
		return "*kisses your brow; warm light fills you* (Fully healed, +1 healing potion)"
	var r := randf()
	if r < 0.4:
		var v := 80 + Talk.deep(g) * 40; p.coins += v
		return "I put a little aside for you. (+%d coins)" % v
	if r < 0.75: p.potions += 1; return "I made you something for the road. (+1 healing potion)"
	p.hp = p.max_hp
	return "Sit, eat. I made %s. (Fully healed)" % Talk.persona(key, name_of(key)).food


# ---------------------------------------------------------------- Lefisha's Lounge, for the one she married (or the most faithful)

func open_lounge() -> void:
	if lounge != null and is_instance_valid(lounge): lounge.queue_free()
	lounge = LefLounge.new(); lounge.g = g; lounge.people = self
	g.talk_ui.get_parent().add_child(lounge)


func rest() -> String:
	var M := Talk.rel(g, "n:Lefisha"); var p = g.player
	if int(M.get("rest", -1)) == day(): return "You already rested here today. \"Greedy little soul,\" she laughs."
	M.rest = day(); p.hp = p.max_hp; p.potions += 2
	Sfx.play("potion")
	return "You rest with your head in her lap while petals fall. (Full health, +2 healing potions)"


# ---------------------------------------------------------------- following someone you're looking for

func track_pos():
	var k = Talk.st(g).get("track")
	if k == null or not g.in_town: return null
	if str(k).begins_with("folk:"):
		for f in list:
			if f.fid == str(k).substr(5) and f.vis: return Vector3(f.x, 2.3, f.z)
		return null
	if k == "n:Lefisha": return Vector3(shrine.x, 2.6, shrine.y)
	for s in g.town.stations:
		if Talk.KIND.has(s.key) and "n:" + Talk.KIND[s.key] == k: return Vector3(s.x, 2.6, s.z)
	return null
