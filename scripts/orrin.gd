extends Node3D
class_name Orrin
## Orrin's Silence (port of STAGE I and STAGE I part 2, v127): a country two land-squares across, east of the
## Wyrmreach and the Shattered Plains, where everything is built for something a hundred times your size.
## - Four grounds: the Footfall Plain, the Standing Court, the Ribfields and the Leaning Sea (scripts/wild.gd)
## - Eight wonders, drawn from far off and fading into the haze: sixteen figures of the Standing Court (one
##   fallen), the Hollow Stair, the Ribfields and the skull at their end, the Unfinished Wall, the towers of the
##   Leaning Sea, the Helm and (hidden) the Lowered Hand. You can't walk through them; you can fly over.
## - A line of giant footprints (lakes) across the plain, walking toward the Court
## - Striders, Skywhales, Stonebacks you can climb, and Burrowers that come up under people on the plain
## - The Measurers' camp at the Helm: Surveyor-Prime Halewyn, Chainman Orrel (his errands), Quartermaster Bede
## - Three dungeons entered from the wonders themselves; the Burrower Queen, the Warden of the Wall and the Ninth
## - The storyline "The Ninth Name" with three endings (Lower Aldmoor, the rest of stage I part 2, came in Part 34)

const X0 := Wild.ORR_X0
const Z0 := Wild.ORR_Z0
const S := Wild.ORR_S
const NEAR := 1800.0          # past this a wonder is drawn nearer and smaller (same size on screen)
const FAR := 2600.0

## what each wonder says the first time you come near (ORRSAY)
const SAY := {"statue": ["The Standing Court", "They are taller the closer you get, which should not be possible. Each one is looking at the one across from it."],
	"stair": ["The Hollow Stair", "Each step is higher than a house. Whoever climbed this did it without hurrying."],
	"rib": ["The Ribfields", "You are walking under a ribcage. The spine runs east for longer than you can see."],
	"skull": ["The end of the Ribfields", "It lay down facing the Wall."],
	"wall": ["The Unfinished Wall", "It runs out of sight north and south. The scaffolding is still up. Something is still working on it."],
	"tower": ["The Leaning Sea", "Every tower fell the same way: away from the Wall."],
	"hand": ["The Lowered Hand", "A hand, palm down, as if something had knelt here and steadied itself. The wrist goes into the ground."],
	"helm": ["The Helm", "An upturned helmet the size of a hill. There is smoke from a chimney in its rim: people live in it."]}

## the three dungeons, entered from the wonders (ORQD)
const OD := {"orrd_statue": {"n": "Inside the Fallen One", "lv": 78, "th": ["#b8b2a2", "#8a8476", "#6a665a", "#0a0908", "#c8c0a8", true, "hollow"], "bodies": ["golem", "eye", "bat", "wisp", "knight", "gnome"],
		"j": "You went in at the broken neck. The inside is not solid: there are rooms, and they are the wrong shape for rooms.", "at": "st11", "lab": "THE BROKEN NECK", "foes": ["Hollow Tenant", "Dust Warden", "Plinth Crawler"]},
	"orrd_under": {"n": "The Undercity of the Stair", "lv": 90, "th": ["#c8c4b4", "#9a968a", "#7a766a", "#0c0b0a", "#d8d0b8", true, "books"], "bodies": ["golem", "knight", "dknight", "eye", "minotaur", "wisp"],
		"j": "Under the Stair is a city. The doors are forty feet high and the door handles are above your reach. You use the gaps under the doors.", "at": "stair", "lab": "A GAP UNDER THE FIRST STEP", "foes": ["Doorkeeper", "Stair Sentinel", "Lamp Carrier"]},
	"orrd_wall": {"n": "Within the Unfinished Wall", "lv": 96, "th": ["#8a8880", "#6a6860", "#4a4840", "#080808", "#a8a8a0", true, "hollow"], "bodies": ["golem", "dknight", "knight", "eye", "minotaur", "bat"],
		"j": "The Wall is hollow, and the galleries inside it go on as far as the Wall does. Somewhere ahead, something is laying stone.", "at": "wl10", "lab": "A MASON'S DOOR IN THE WALL", "foes": ["Mortar Thing", "Hod Bearer", "Gallery Watch"]}}
const ODLORE := ["Everything in here was made for hands much larger than yours.", "There are nine niches along this wall. Eight hold a carved figure."]

## the people (ORQP)
const PEOPLE := {"halewyn": ["Surveyor-Prime Halewyn", "of the Measurers", "robe"], "orrel": ["Chainman Orrel", "who paces things out", "merchant"],
	"quart": ["Quartermaster Bede", "stores and gear", "merchant"], "ysolde": ["Ysolde", "keeper of the Lowered Hand", "robe"]}

## the storyline: The Ninth Name (ORQST)
const STEPS := [["Find someone who studies Orrin's Silence", "The Measurers live in the upturned Helm on the Footfall Plain."],
	["Find five wonders of Orrin's Silence", "Halewyn wants the count checked."],
	["Reach the heart of the Fallen One", "Go in at the broken neck of the fallen statue in the Standing Court, two floors down."],
	["Kill the Burrower Queen", "Her nest is in the north of the Footfall Plain. She is eating the footprints."],
	["Stop the Warden of the Wall", "Go in at the mason's door in the Wall's middle gate, two floors in."],
	["Find the ninth room under the Stair", "There is a gap under the first step of the Hollow Stair."],
	["Find the Lowered Hand", "North-east, past the Wall and across the Leaning Sea. It is not on any map."],
	["Decide what to do with the name", "Ysolde is waiting at the Lowered Hand."]]
const TALK := [["You came in past the Court. Then you have counted them. Sixteen figures, in pairs. Eight pairs.", "The Chronicle of the Old Kings names eight of the Vast. Everyone knows that. Eight rooms in the Old Kings' Hall.", "There are nine plinths in the Court. I have measured it eleven times. The ninth pair was never raised, or it was taken down.", "I will not put that in a report on one person's count. Go and see more of this place. Then tell me what you counted."],
	["Five. Good. Then you have seen that everything here points the same way: the footprints, the ribs, the way the towers fell.", "Something walked in from the west, and everything else either got out of its way or did not.", "One of the Court has fallen. You can get inside at the neck. Our people will not go: the rooms in there are wrong. You might."],
	["A second law. Struck out. Give me the rubbing.", "\"What is larger than you and will not sleep, you do not speak of.\"", "Orrin's first law is cut over the gate of Aldmoor. This one he cut, and then cut out. He made the Accord of Sleep with eight. The ninth would not sleep.", "There is a trouble nearer to hand. The burrowers have a queen, and she is digging up the footprints one by one. They are the only record of which way it went. Stop her."],
	["Then the trail is safe. It ends at the Wall. Of course it does.", "We always took the Wall for a ruin. It is not a ruin. It is not finished. Listen at night and you can hear the stone going on.", "Whatever is building it has been building since Orrin's day. Go in by the middle gate and find out what it is keeping in. Or out."],
	["It spoke? It said \"not back.\" Then the Wall is not to keep the ninth in. It is to stop it coming back the way it came.", "Which means it is east of the Wall. Which means it is still there.", "Under the Stair there is a gap a person can crawl through. If there is a room for the ninth anywhere, the builders of the Stair would have made it. Go and look."],
	["Lead. They filled the name with lead.", "You do not do that to a name you want forgotten. You do that to a name you are afraid someone will read aloud.", "There is a woman who comes here once a year for salt and lamp oil, and will not say where she lives. North-east, she goes. Past the Wall, over the water. Find her."],
	["Then you have seen the Hand. And you know what it is attached to.", "I have spent forty years measuring this country and I do not want to know its name. Ysolde does. That is her whole work.", "Whatever you decide out there, come and tell me after. I would like to finish my map."]]
const ENDS := {"silent": ["Keeper of the Silence", "You left the Ninth asleep and its name unsaid, as Orrin did."],
	"written": ["The Ninth Chronicler", "The ninth name is written down. The world is larger than it was, and knows it."],
	"wake": ["The One Who Finished It", "The Ninth of the Vast walked for the last time. Orrin's Silence is only a place now."]}
## the Measurers' own errands (ORQJOB)
const JOBS := [["stair", "Stand on the top of the Hollow Stair", "You will need wings, or a glider and somewhere high to start from.", 3000],
	["towers", "Touch four towers of the Leaning Sea", "Swim or sail out to four different towers.", 2500],
	["back", "Climb onto a Stoneback", "They look like hills. Climb one to the top.", 2000]]
const ACH := [["orr_1", "Something Larger", "Find your first wonder of Orrin's Silence", "orrfound", 1], ["orr_8", "Mice in the Walls", "Find all eight wonders of Orrin's Silence", "orrfound", 8],
	["orr_q", "The Queen Is Dead", "Kill the Burrower Queen", "orrqueen", 1], ["orr_b3", "Larger Things", "Defeat all three great foes of Orrin's Silence", "orrboss", 3],
	["orr_end", "The Ninth Name", "Finish the story of Orrin's Silence", "orrend", 1]]

static var _marks: Array = []
static var _backs: Array = []

var g
var act := {}                 # mark id -> {node, mat, col, m}
var near: Array = []          # marks close enough to bump into
var t := 0.0
var ht := 0.0
var lp := Vector2.INF
var people := {}              # id -> {node, x, z}
var doors := {}               # dungeon key -> {node, x, z}
var nest_n = null
var camp_n = null
var cr := {}                  # creatures: {str: [], wh: [], backs: {}}
var bur = null                # a Burrower that came up under you
var bur_t := 70.0
var warn := 0.0
var bosses := {}              # tag -> Enemy


# ---------------------------------------------------------------- the places (deterministic)

static func H(a: int, b: int) -> float:
	var v := sin(a * 127.1 + b * 311.7 + 911.0) * 43758.5453
	return v - floorf(v)

static func X(u: float) -> float: return X0 + u * S
static func Z(v: float) -> float: return Z0 + v * S
static func is_in(x: float, z: float) -> bool: return x >= X0 and z >= Z0 and x < X0 + S and z < Z0 + S


static func marks() -> Array:
	if not _marks.is_empty(): return _marks
	var M: Array = []
	# the Standing Court: two rows of eight
	for i in 8:
		for r in [0, 1]:
			var k: int = i * 2 + r; var fallen := k == 11
			M.append({"k": "statue", "id": "st%d" % k, "x": X(0.385 + i * 0.047), "z": Z(0.335 if r else 0.205), "yaw": PI if r else 0.0, "h": 150.0 + H(k, 1) * 60.0,
				"head": not (k == 3 or k == 8 or k == 14), "fallen": fallen})
	M.append({"k": "stair", "id": "stair", "x": X(0.55), "z": Z(0.5)})
	for i in 13: M.append({"k": "rib", "id": "rb%d" % i, "x": X(0.385 + i * 0.027), "z": Z(0.82), "r": 90.0 + sin(i / 12.0 * PI) * 45.0})
	M.append({"k": "skull", "id": "skull", "x": X(0.75), "z": Z(0.82)})
	for i in 21: M.append({"k": "wall", "id": "wl%d" % i, "x": X(0.755), "z": Z(0.024 + i * 0.0476), "gap": i == 4 or i == 10 or i == 16})
	for i in 11: M.append({"k": "tower", "id": "tw%d" % i, "x": X(0.80 + H(i, 2) * 0.17), "z": Z(0.12 + i * 0.075 + H(i, 3) * 0.03), "lean": 0.9 + H(i, 4) * 0.45, "len": 120.0 + H(i, 5) * 110.0})
	M.append({"k": "hand", "id": "hand", "x": X(0.94), "z": Z(0.055), "hidden": true})
	M.append({"k": "helm", "id": "helm", "x": X(0.24), "z": Z(0.52)})
	_marks = M
	return M


static func mk(id: String) -> Dictionary:
	for m in marks():
		if m.id == id: return m
	return {}


## the footprints cross the plain in one long walk toward the Court, then stop (orrPrints)
static func foot_prints() -> Array:
	var L: Array = []
	var x := X0 + 60.0; var z := Z0 + S * 0.56; var yaw := 0.05
	for i in 26:
		var left := i % 2 == 0; var sd := 1.0 if left else -1.0
		L.append([x - sin(yaw) * 34.0 * sd, z + cos(yaw) * 34.0 * sd, yaw, left])
		x += cos(yaw) * 56.0; z += sin(yaw) * 56.0; yaw += (H(i, 7) - 0.5) * 0.16
	return L


static func backs() -> Array:
	if not _backs.is_empty(): return _backs
	for i in 5: _backs.append({"id": "sb%d" % i, "x": X0 + S * (0.08 + H(i, 3) * 0.24), "z": Z0 + S * (0.08 + i * 0.19), "yaw": H(i, 5) * TAU})
	return _backs


static func nest() -> Vector2: return Vector2(X0 + S * 0.2, Z0 + S * 0.22)


static func _ellipse(cx: float, cz: float, rx: float, rz: float, yaw: float, v: int) -> void:
	var c := cos(yaw); var s := sin(yaw); var R := int(maxf(rx, rz)) + 1
	for dz in range(-R, R + 1):
		for dx in range(-R, R + 1):
			var a := dx * c + dz * s; var b := -dx * s + dz * c
			if a * a / (rx * rx) + b * b / (rz * rz) <= 1.0: Realms._op(int(cx) + dx, int(cz) + dz, v)


static func _foot(cx: float, cz: float, yaw: float, left: bool) -> void:
	var c := cos(yaw); var s := sin(yaw)
	var P := func(a: float, b: float) -> Vector2: return Vector2(cx + a * c - b * s, cz + a * s + b * c)
	_ellipse(cx, cz, 30, 13, yaw, Wild.T_WATER)
	var h: Vector2 = P.call(-26.0, 0.0); _ellipse(h.x, h.y, 11, 10, yaw, Wild.T_WATER)
	for t2 in 5:
		var q: Vector2 = P.call(36.0 - absf(t2 - 2) * 3.0, (t2 - 2) * 6.0 * (1.0 if left else -1.0))
		_ellipse(q.x, q.y, 5 - (1 if t2 > 2 else 0), 3, yaw, Wild.T_WATER)


## while the world is laid out (orrPois): lakes for the footprints, clear flat ground under every wonder
static func layout() -> void:
	_marks = []; _backs = []
	for f in foot_prints(): _foot(f[0], f[1], f[2], f[3])
	for m in marks():
		var rad: int = {"statue": 30, "stair": 120, "skull": 60, "hand": 50, "helm": 60, "tower": 8, "rib": 12}.get(m.k, 0)
		if rad > 0: Realms._clear(int(m.x), int(m.z), rad)
		if m.k == "wall":
			for d in range(-100, 101):
				for w in range(-10, 11): Realms._op(int(m.x) + w, int(m.z) + d, Wild.T_GRASS)
		var fl: float = {"statue": 60.0, "stair": 260.0, "skull": 80.0, "hand": 70.0, "helm": 80.0, "wall": 30.0}.get(m.k, 0.0)
		if fl > 0.0: Realms.spots.append([m.x, m.z, fl * 0.6, fl * 1.4])
	var N := nest(); Realms._clear(int(N.x), int(N.y), 22)
	for b in backs(): Realms._clear(int(b.x), int(b.z), 34); Realms.spots.append([b.x, b.z, 30.0, 60.0])
	var Hm := mk("helm"); Realms._clear(int(Hm.x + 68), int(Hm.z), 40)
	lay_camp()


## the Measurers' camp beside the Helm (task 59, package D): Halewyn's tent is an open-fronted pavilion you walk into,
## the other three are solid tents with a flap open on a bedroll (data/homes_kingdoms.json "camps"."orrin")
static var camp_plan := {}


static func lay_camp() -> void:
	var Hm := mk("helm")
	if Hm.is_empty(): return
	var D: Dictionary = Interiors.data().get("camps", {})
	var O: Dictionary = D.get("orrin", {})
	var pv: Array = O.get("pavilion", [72.5, 11.0, 7.0, 6.0, "n"])
	camp_plan = Shattered.lay_pavilion("c:halewyn", float(Hm.x) + float(pv[0]), float(Hm.z) + float(pv[1]), float(pv[2]), float(pv[3]), str(pv[4]), float(D.get("tent_t", 0.2)))
	var tr: float = float(O.get("tent_r", 2.6))
	for q: Array in O.get("tents", []):
		for b in Interiors.ring(Vector2(float(Hm.x) + float(q[0]), float(Hm.z) + float(q[1])), tr - 0.3, 0.6): Interiors.add_box(Interiors.wild, Wild.WSIZE, b)


# ---------------------------------------------------------------- saved state (the world's: shared by its characters)

func O() -> Dictionary:
	if not g.prog.has("orr") or not (g.prog.orr is Dictionary): g.prog.orr = {}
	var o: Dictionary = g.prog.orr
	for k in ["f", "b", "dn", "m"]:
		if not o.has(k) or not (o[k] is Dictionary): o[k] = {}
	if not o.has("q") or not (o.q is Dictionary): o.q = {"i": 0}
	return o


func _ready() -> void:
	setup_ach()


func setup_ach() -> void:
	if g == null or g.quests == null: return
	for a in ACH:
		if not g.quests.ACH.any(func(x): return x[0] == a[0]): g.quests.ACH.append(a)


# ---------------------------------------------------------------- building the wonders (orrBuild)

static func mx(x: float, y: float, z: float, rx := 0.0, ry := 0.0, rz := 0.0, sx := 1.0, sy := -1.0, sz := -1.0) -> Transform3D:
	if sy < 0.0: sy = sx
	if sz < 0.0: sz = sx
	return Transform3D(Basis.from_euler(Vector3(rx, ry, rz), EULER_ORDER_XYZ) * Basis.from_scale(Vector3(sx, sy, sz)), Vector3(x, y, z))

static func B(w: float, h: float, d: float) -> BoxMesh:
	var m := BoxMesh.new(); m.size = Vector3(w, h, d); return m

static func C(r0: float, r1: float, h: float, s := 10) -> CylinderMesh:
	var m := CylinderMesh.new(); m.top_radius = r1; m.bottom_radius = r0; m.height = h; m.radial_segments = s; m.rings = 1; return m

static func Sp(r: float, seg := 10) -> SphereMesh:
	var m := SphereMesh.new(); m.radius = r; m.height = r * 2.0; m.radial_segments = seg; m.rings = maxi(4, seg - 2); return m

## a bar from a to b (for the ribs' arches)
static func bar(P: Array, a: Vector3, b: Vector3, r: float) -> void:
	var d := b - a; var L := d.length()
	if L < 0.001: return
	var bs := Basis(Quaternion(Vector3.UP, d / L))
	P.append([C(r, r, L, 6), Transform3D(bs, (a + b) * 0.5)])


static func parts(m: Dictionary) -> Array:
	var P: Array = []
	match m.k:
		"statue":
			var h: float = m.h; var s := h / 180.0
			if m.fallen:
				P.append([C(13 * s, 11 * s, h * 0.55), mx(0, 12 * s, h * 0.2, PI / 2 - 0.06)]); P.append([B(44 * s, 30 * s, 60 * s), mx(0, 16 * s, -h * 0.12, -0.05)])
				P.append([Sp(17 * s), mx(26 * s, 14 * s, -h * 0.4)]); P.append([C(9 * s, 7 * s, 70 * s, 8), mx(-34 * s, 8 * s, -h * 0.05, PI / 2, 0, 0.5)])
				P.append([C(12 * s, 12 * s, 24 * s), mx(0, 12 * s, 6 * s)])
			else:
				for sd in [-1.0, 1.0]:
					P.append([C(11 * s, 9 * s, 78 * s), mx(sd * 14 * s, 39 * s, 0)]); P.append([C(7 * s, 6 * s, 62 * s, 8), mx(sd * 30 * s, 108 * s, 2 * s, 0, 0, sd * 0.07)])
				P.append([B(50 * s, 62 * s, 26 * s), mx(0, 108 * s, 0)]); P.append([B(58 * s, 10 * s, 30 * s), mx(0, 142 * s, 0)]); P.append([C(8 * s, 8 * s, 10 * s, 8), mx(0, 150 * s, 0)])
				if m.head: P.append([Sp(16 * s), mx(0, 166 * s, 0, 0, 0, 0, 1, 1.15, 1)])
				P.append([B(70 * s, 6 * s, 46 * s), mx(0, 3 * s, 0)])
		"stair":
			for i in 14: P.append([B(56, 22 * (i + 1), 300), mx(-364 + i * 56, 11 * (i + 1), 0)])
			P.append([B(240, 308, 340), mx(540, 154, 0)])
			for sd in [-1.0, 1.0]: P.append([B(40, 250, 40), mx(560, 308 + 125, sd * 110)])
			P.append([B(40, 40, 260), mx(560, 308 + 250, 0)])
		"rib":
			var r: float = m.r
			for k in 14:
				var a0 := k / 14.0 * PI; var a1 := (k + 1) / 14.0 * PI
				bar(P, Vector3(0, r * sin(a0), r * cos(a0)), Vector3(0, r * sin(a1), r * cos(a1)), 7.0)
			P.append([C(9, 9, 60, 8), mx(0, r * 0.98, 0, 0, 0, PI / 2)])
		"skull":
			P.append([Sp(62), mx(0, 52, 0, 0, 0, 0, 1.25, 1, 1)]); P.append([B(70, 30, 80), mx(70, 18, 0)])
			P.append([C(16, 10, 60, 8), mx(-20, 116, 34, 0.4)]); P.append([C(16, 10, 60, 8), mx(-20, 116, -34, -0.4)])
		"wall":
			if not m.gap: P.append([B(34, 130, 200), mx(0, 65, 0)])
			else: P.append([B(34, 130, 60), mx(0, 65, -70)]); P.append([B(34, 130, 60), mx(0, 65, 70)]); P.append([B(34, 30, 80), mx(0, 115, 0)])
			for z in [-80.0, 80.0]: P.append([B(46, 150, 22), mx(0, 75, z)])
			if not m.gap:
				for i in 3: P.append([B(3, 150 + i * 12, 3), mx(-24, 75 + i * 6, -60 + i * 60)]); P.append([B(3, 3, 60), mx(-24, 60 + i * 40, -30 + i * 20)])
		"tower":
			var L: float = m.len; var ln: float = m.lean
			P.append([C(15, 11, L), mx(sin(ln) * L / 2, cos(ln) * L / 2 - 3, 0, 0, 0, -ln)]); P.append([C(19, 19, 10), mx(0, 2, 0)])
			P.append([B(34, 8, 34), mx(sin(ln) * L, cos(ln) * L - 3, 0, 0, 0, -ln)])
		"hand":
			P.append([B(60, 14, 50), mx(0, 7, 0)])
			for i in 4: P.append([C(6, 5, 44, 8), mx(50, 6, -19 + i * 12.5, 0, 0, PI / 2 - 0.05)]); P.append([C(5, 4, 26, 8), mx(82, 5, -19 + i * 12.5, 0, 0, PI / 2 + 0.12)])
			P.append([C(7, 6, 38, 8), mx(8, 7, 38, PI / 2 - 0.4, 0, 0.3)]); P.append([C(14, 16, 90), mx(-72, 22, 0, 0, 0, PI / 2 - 0.28)])
		"helm":
			var d := SphereMesh.new(); d.radius = 52; d.height = 52; d.is_hemisphere = true; d.radial_segments = 14; d.rings = 6
			P.append([d, mx(0, 0, 0, 0, 0, 0, 1, 1.1, 1.15)]); P.append([B(8, 40, 60), mx(50, 20, 0)]); P.append([C(5, 2, 60, 6), mx(0, 76, 0)])
	return P


static func col_of(k: String) -> Color:
	return Color({"rib": "#e4dfce", "skull": "#e4dfce", "tower": "#8f9a96", "helm": "#7a7870"}.get(k, "#b4b0a2"))


static func merge(P: Array) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in P: st.append_from(p[0], 0, p[1])
	return st.commit()


## the ground's height anywhere, even where the land isn't loaded yet
static func hgt(x: float, z: float) -> float:
	var h := Wild.gy(x, z)
	if Wild.active != null and Wild.active.data.has(Wild.active.chunk_key(floori(x) / Wild.CH, floori(z) / Wild.CH)): return h
	var v := Wild.lat_raw(roundi(x / Wild.LAT), roundi(z / Wild.LAT))
	return v.x + v.y


func _build(m: Dictionary) -> Dictionary:
	var mg := _mega_build(m)
	if not mg.is_empty(): return mg
	var mi := MeshInstance3D.new(); mi.mesh = merge(parts(m))
	var mat := StandardMaterial3D.new(); mat.albedo_color = col_of(m.k); mat.roughness = 0.95; mat.disable_fog = true
	mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var n := Node3D.new(); n.add_child(mi); add_child(n)
	return {"node": n, "mat": mat, "col": col_of(m.k), "m": m, "y": hgt(m.x, m.z) - 1.0}


## the carved wonders (MegaArt orr_*, each at the place and size of its old block build); {} keeps the block build
const MEGA_MAIN := {"statue": "stone", "stair": "stone", "rib": "bone", "skull": "bone", "wall": "stone", "tower": "stone", "hand": "stone", "helm": "iron"}
func _mega_build(m: Dictionary) -> Dictionary:
	var id: String = "orr_fallen" if m.k == "statue" and m.fallen else ("orr_wall_gap" if m.k == "wall" and m.gap else "orr_" + str(m.k))
	var sc := MegaArt.scene(id)
	if sc == null: return {}
	var main: String = MEGA_MAIN.get(m.k, "stone")
	var mat := MegaArt.own(main, id, Color(col_of(m.k)).lightened(0.35))
	var own := {main: mat}   # its other parts out of the haze too: the wall's scaffolding stood pure white in it
	for slot: String in MegaArt.dress(sc, id, own):
		if slot != main: own[slot] = MegaArt.own(slot, id)
	MegaArt.dress(sc, id, own)
	var more: Array = own.values().filter(func(o): return o != mat).map(func(o): return [o, o.albedo_color])
	var n := Node3D.new(); n.add_child(sc); add_child(n)
	match m.k:
		"statue":
			sc.scale = Vector3.ONE * float(m.h) / 180.0
			if not m.fallen and not m.head: MegaArt.part(sc, "head").queue_free()
		"rib": sc.scale = Vector3.ONE * float(m.r) / 112.0
		"tower":
			var sh := MegaArt.part(sc, "shaft")
			sh.position = Vector3(0, -3.0, 0); sh.rotation.z = -float(m.lean); sh.scale = Vector3(1, float(m.len) / 160.0, 1)
	return {"node": n, "mat": mat, "col": mat.albedo_color, "more": more, "m": m, "y": hgt(m.x, m.z) - 1.0}


## the carved panels round a statue's foot (MegaArt.foot), put up when you come near it
func _foot_of(A: Dictionary) -> void:
	A.foot = 0
	var sc: Node3D = null
	for c in A.node.get_children(): if c.has_meta("mega"): sc = c
	if sc == null: return
	var at := Transform3D(Basis(Vector3.UP, float(A.m.get("yaw", 0.0))), Vector3(A.m.x, A.y, A.m.z))
	var ft := Node3D.new(); ft.transform = at.affine_inverse(); A.node.add_child(ft)
	A.foot = MegaArt.foot(ft, sc, str(sc.get_meta("mega")), at * sc.transform, func(x: float, z: float) -> float: return hgt(x, z), A.col)


func _place(A: Dictionary) -> float:
	var m: Dictionary = A.m
	var cam: Vector3 = g.player.cam.global_position if g.player.cam.is_inside_tree() else Vector3(g.player.x, 1.6, g.player.z)
	var dv := Vector3(m.x, A.y, m.z) - cam
	var d := Vector2(dv.x, dv.z).length()
	var f := 1.0 if d < NEAR else NEAR / d
	A.node.position = cam + dv * f; A.node.scale = Vector3.ONE * f
	A.node.rotation.y = m.get("yaw", 0.0)
	return d


func far_need() -> float:
	return FAR + 100.0 if not act.is_empty() else 0.0


func clear() -> void:
	clear_region()


func clear_region() -> void:
	for k in act: act[k].node.queue_free()
	act = {}; near = []
	for k in people: if is_instance_valid(people[k].node): people[k].node.queue_free()
	people = {}
	for k in doors: if is_instance_valid(doors[k].node): doors[k].node.queue_free()
	doors = {}
	if nest_n != null and is_instance_valid(nest_n.node): nest_n.node.queue_free()
	nest_n = null
	if camp_n != null and is_instance_valid(camp_n): camp_n.queue_free()
	camp_n = null
	Interiors.drop("c:halewyn")
	for k in ["str", "wh"]:
		for c in cr.get(k, []): if is_instance_valid(c.node): c.node.queue_free()
	for k in cr.get("backs", {}): if is_instance_valid(cr.backs[k].node): cr.backs[k].node.queue_free()
	cr = {}


# ---------------------------------------------------------------- every frame

func region_near(p) -> bool:
	return p.x > X0 - 3000.0 and p.z > Z0 - 2600.0 and p.z < Z0 + S + 2600.0


func tick(dt: float) -> void:
	if not g.in_wild or g.in_cave or Wild.deep or g.in_town:
		if not act.is_empty() or not people.is_empty() or not cr.is_empty(): clear()
		return
	var p = g.player
	if not region_near(p):
		if not act.is_empty() or not cr.is_empty() or not people.is_empty(): clear_region()
		return
	if not near.is_empty() and p.jy < 320.0: _collide(p)
	_creatures(dt, p)
	_burrow(dt, p)
	for k in act: _place(act[k])
	t -= dt
	if t > 0.0: return
	t = 0.5
	var o := O()
	near = []
	var fogc: Color = g.env.fog_light_color
	for m in marks():
		var d := Vector2(m.x - p.x, m.z - p.z).length()
		var far: float = 420.0 if m.get("hidden", false) else (1500.0 if m.k in ["rib", "tower"] else FAR)
		var A = act.get(m.id)
		if A == null and d < far: A = _build(m); act[m.id] = A; _place(A)
		elif A != null and d > far + 300.0: A.node.queue_free(); act.erase(m.id); A = null
		if A != null:
			for o2 in [[A.mat, A.col]] + A.get("more", []): o2[0].albedo_color = (o2[1] as Color).lerp(fogc, clampf(d / 3000.0, 0.0, 0.8))
		if A != null and A.m.k == "statue" and d < 200.0 and not A.has("foot"): _foot_of(A)
		if d < 340.0: near.append(m)
		var fd: float = {"stair": 420.0, "statue": 150.0, "wall": 140.0, "helm": 160.0, "hand": 120.0}.get(m.k, 170.0)
		if d < fd and not o.f.has(m.k): _found(m.k)
	_sites(p)


func _found(k: String) -> void:
	var o := O(); o.f[k] = 1
	var T: Array = SAY[k]
	g.say("%s: %s" % [T[0], T[1]], Color("#e8e4d8"))
	g.exped.write("Orrin's Silence: " + T[0], T[1])
	g.quests.life_add("orrfound")
	Sfx.play("stairs", -6.0)
	g.save_now()


## you cannot walk through a statue's legs, the Wall or the Stair (you can fly over anything) (orrCollide)
func _collide(p) -> void:
	for m in near:
		var dx: float = p.x - m.x; var dz: float = p.z - m.z; var y: float = p.jy
		match m.k:
			"statue":
				if m.fallen or y > m.h * 0.72: continue
				var d := Vector2(dx, dz).length(); var r: float = (0.2 if y < m.h * 0.09 else 0.125) * m.h + 0.4
				if d < r and d > 0.001: p.x = m.x + dx / d * r; p.z = m.z + dz / d * r
			"wall":
				if y > 131.0: continue
				var gap: bool = m.gap and absf(dz) < 40.0 and y < 100.0
				if not gap and absf(dx) < 17.4 and absf(dz) <= 100.0: p.x = m.x + (17.4 if dx >= 0.0 else -17.4)
			"tower":
				if y > 12.0: continue
				var d2 := Vector2(dx, dz).length()
				if d2 < 19.4 and d2 > 0.001: p.x = m.x + dx / d2 * 19.4; p.z = m.z + dz / d2 * 19.4
			"helm":
				if y > 55.0: continue
				var ex := dx / 52.4; var ez := dz / 60.4; var d3 := Vector2(ex, ez).length()
				if d3 < 1.0 and d3 > 0.001: p.x = m.x + ex / d3 * 52.4; p.z = m.z + ez / d3 * 60.4
			"skull":
				if y > 110.0: continue
				var d4 := Vector2(dx / 1.25, dz).length()
				if d4 < 62.0 and d4 > 0.001 and dx < 40.0: var k4 := 62.4 / d4; p.x = m.x + dx * k4; p.z = m.z + dz * k4
			"stair":
				if absf(dz) > 150.4 or dx < -392.4 or dx > 660.4: continue
				var i := floori((dx + 392.0) / 56.0)
				var top: float = 308.0 if dx > 420.0 else clampi(i + 1, 1, 14) * 22.0
				if y >= top - 0.6:
					if y < top + 0.5 and p.vy <= 0.0: p.jy = top; p.vy = 0.0
				elif lp != Vector2.INF: p.x = lp.x; p.z = lp.y
				else: p.x = m.x - 392.6
	lp = Vector2(p.x, p.z)


# ---------------------------------------------------------------- creatures (orqStrider, orqWhale, Stonebacks, Burrowers)

func _m(c: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color(c); m.roughness = 0.95; m.disable_fog = true; return m


func _strider(i: int) -> Dictionary:
	var sm := MegaArt.scene("strider")
	if sm != null:   # the carved Strider: same body height and leg pivots as before
		add_child(sm); MegaArt.dress(sm, "strider", {"hide": MegaArt.own("hide", "strider", Color("#d8d2bc"))})
		var lg: Array = []
		for k in 4: lg.append(MegaArt.part(sm, "leg_%d" % k))
		return {"node": sm, "legs": lg, "cx": X0 + S * (0.17 + i * 0.14), "cz": Z0 + S * (0.3 + i * 0.2), "r": 330.0 + i * 70.0, "a": i * 2.1, "dir": 1.0 if i % 2 else -1.0}
	var n := Node3D.new(); add_child(n); var M := _m("#9a9684")
	var body := MeshInstance3D.new(); body.mesh = Sp(1.0); body.material_override = M; body.scale = Vector3(16, 9, 30); body.position.y = 96; n.add_child(body)
	var neck := MeshInstance3D.new(); neck.mesh = C(3.4, 2.4, 30, 7); neck.material_override = M; neck.position = Vector3(0, 112, 30); neck.rotation.x = 0.7; n.add_child(neck)
	var head := MeshInstance3D.new(); head.mesh = Sp(1.0, 8); head.material_override = M; head.scale = Vector3(4.5, 4, 8); head.position = Vector3(0, 124, 42); n.add_child(head)
	var legs: Array = []
	for q in [Vector2(10, 18), Vector2(-10, 18), Vector2(10, -18), Vector2(-10, -18)]:
		var L := Node3D.new(); L.position = Vector3(q.x, 92, q.y); n.add_child(L)
		var lm := MeshInstance3D.new(); lm.mesh = C(1.1, 1.5, 94, 6); lm.material_override = M; lm.position.y = -47; L.add_child(lm); legs.append(L)
	return {"node": n, "legs": legs, "cx": X0 + S * (0.17 + i * 0.14), "cz": Z0 + S * (0.3 + i * 0.2), "r": 330.0 + i * 70.0, "a": i * 2.1, "dir": 1.0 if i % 2 else -1.0}


func _whale(i: int) -> Dictionary:
	var wm := MegaArt.scene("whale")
	if wm != null:   # the sky whale shares Lumeth's carved body, 70 times over
		var wn := Node3D.new(); add_child(wn); wm.scale = Vector3.ONE * 70.0; wn.add_child(wm)
		MegaArt.dress(wm, "whale", {"hide": MegaArt.own("hide", "whale", Color("#b8c4d4")), "belly": MegaArt.own("belly", "whale")})
		return {"node": wn, "x": X0 + S * (0.1 + i * 0.22), "z": Z0 + S * (0.2 + ((i * 37) % 60) / 100.0), "y": 250.0 + i * 34.0, "v": 3.0 + i * 0.6}
	var n := Node3D.new(); add_child(n); var M := _m("#8a96a4")
	var b := MeshInstance3D.new(); b.mesh = Sp(1.0, 12); b.material_override = M; b.scale = Vector3(22, 16, 70); n.add_child(b)
	var tl := MeshInstance3D.new(); tl.mesh = C(12, 0, 40, 4); tl.material_override = M; tl.rotation.x = -PI / 2; tl.position.z = -88; tl.scale = Vector3(1, 1, 0.25); n.add_child(tl)
	for s in [-1.0, 1.0]:
		var f := MeshInstance3D.new(); f.mesh = Sp(1.0, 6); f.material_override = M; f.scale = Vector3(26, 2, 10); f.position = Vector3(s * 32, -4, 14); f.rotation.z = s * -0.25; n.add_child(f)
	return {"node": n, "x": X0 + S * (0.1 + i * 0.22), "z": Z0 + S * (0.2 + ((i * 37) % 60) / 100.0), "y": 250.0 + i * 34.0, "v": 3.0 + i * 0.6}


func _back_mesh(b: Dictionary) -> Node3D:
	var bk := MegaArt.scene("stoneback")
	if bk != null:
		MegaArt.dress(bk, "stoneback", {"stone": MegaArt.own("stone", "stoneback", Color("#b8bca8")), "moss": MegaArt.own("moss", "stoneback")})
		bk.position = Vector3(b.x, hgt(b.x, b.z) - 1.0, b.z); bk.rotation.y = b.yaw; add_child(bk)
		return bk
	var P: Array = []
	var d := SphereMesh.new(); d.radius = 1; d.height = 1; d.is_hemisphere = true; d.radial_segments = 12; d.rings = 6
	P.append([d, mx(0, 0, 0, 0, 0, 0, 28, 20, 28)]); P.append([Sp(1.0, 8), mx(0, 6, 33, 0, 0, 0, 7, 6, 10)])
	for q in [Vector2(21, 17), Vector2(-21, 17), Vector2(21, -17), Vector2(-21, -17)]: P.append([C(7, 6, 10, 7), mx(q.x, 3, q.y)])
	var mi := MeshInstance3D.new(); mi.mesh = merge(P); mi.material_override = _m("#7e8470")
	mi.position = Vector3(b.x, hgt(b.x, b.z) - 1.0, b.z); mi.rotation.y = b.yaw; add_child(mi)
	return mi


func _creatures(dt: float, p) -> void:
	if cr.is_empty():
		cr = {"str": [], "wh": [], "backs": {}}
		for i in 3: cr.str.append(_strider(i))
		for i in 4: cr.wh.append(_whale(i))
	var o := O()
	for s in cr.str:
		s.a += s.dir * dt * 5.5 / s.r
		var x: float = s.cx + cos(s.a) * s.r; var z: float = s.cz + sin(s.a) * s.r
		s.node.position = Vector3(x, hgt(x, z), z); s.node.rotation.y = atan2(-sin(s.a) * s.dir, cos(s.a) * s.dir)
		for k in s.legs.size(): s.legs[k].rotation.x = sin(g.time * 0.55 + k * 1.57) * 0.2
		if Vector2(x - p.x, z - p.z).length() < 40.0 and not o.m.has("strider"):
			o.m.strider = 1
			g.say("A Strider passes over you. It does not look down. Its legs come down a hundred paces apart, and it is gone before you have finished looking up.", Color("#e8e4d8"))
			g.exped.write("Striders", "Tall grazers of the Footfall Plain. They eat something off the tops of the statues. They have never once been seen to notice a person.")
	for w in cr.wh:
		w.x += w.v * dt
		if w.x > X0 + S + 600.0: w.x = X0 - 600.0
		w.node.position = Vector3(w.x, w.y + sin(g.time * 0.2 + w.y) * 6.0, w.z); w.node.rotation.y = PI / 2
	# Stonebacks: hills you can climb (they join the movement's spires while you're near)
	for b in backs():
		var d := Vector2(b.x - p.x, b.z - p.z).length()
		var A = cr.backs.get(b.id)
		if A == null and d < 1800.0: A = {"node": _back_mesh(b)}; cr.backs[b.id] = A
		elif A != null and d > 2100.0: A.node.queue_free(); cr.backs.erase(b.id); A = null
		if A == null: continue
		var mv = p.mv
		if mv != null and d < 120.0 and not mv.spires.any(func(q): return q.get("key", "") == "stoneback:" + b.id):
			var dn := Node3D.new(); add_child(dn)
			mv.spires.append({"key": "stoneback:" + b.id, "x": b.x, "z": b.z, "r": 28.0, "h": 19.0, "ledges": [], "node": dn})
		if d < 26.0 and p.jy >= 18.0 and not o.m.has("back"):
			o.m.back = 1
			g.say("You are standing on a Stoneback. It breathes about once a minute.", Color("#e8e4d8")); g.save_now()


## Burrowers come up under people who stay on the ground of the Footfall Plain (orqBurrow)
func _burrow(dt: float, p) -> void:
	if bur != null and (not is_instance_valid(bur) or bur.hp <= 0.0): bur = null
	if Wild.land_at(p.x, p.z) != "orr_plain" or p.jy > 3.0 or bur != null or g.mounts.riding() or not g.transport.boat.is_empty(): return
	var o := O()
	if warn > 0.0:
		warn -= dt
		if warn <= 0.0:
			var a := randf() * TAU; var x: float = p.x + cos(a) * 4.0; var z: float = p.z + sin(a) * 4.0
			if g.wild.is_wall(x, z): x = p.x; z = p.z + 2.0
			var lv := Wild.level_at(p.x, p.z)
			var f0: int = g.floor_n; g.floor_n = lv
			bur = g.spawn({"no": 7300, "name": "Burrower", "body": "troll", "boss": false, "s": 3.6, "hp": 260.0, "dmg": 16.0, "c": "#8a7a60", "acc": "#c8b890", "el": "",
				"shot": "spread", "rate": 2.2, "kit": ["slam", "quake"], "minF": 1, "fly": false, "elder": false}, x, z)
			g.floor_n = f0
			bur.set_meta("lv", lv); bur.aggro = true
			g.shake(0.8); Sfx.play("rumble", -4.0); g.fx_ring(Vector3(x, 0.05, z), 2.4, Color("#b0a890"))
		return
	bur_t -= dt * (0.45 if o.b.has("queen") else 1.0)
	if bur_t <= 0.0:
		bur_t = 55.0 + randf() * 50.0; warn = 2.6
		g.shake(0.35); g.say("The ground shivers under your feet.", Color("#d8c8a0"))


# ---------------------------------------------------------------- people, doors and small things near you (orqSites)

func _person(id: String, x: float, z: float) -> void:
	var P: Array = PEOPLE[id]
	var f := Folk.make(P[2], "", "", 1.0, hash(id), {"halewyn": "measurer", "ysolde": "hand_keeper"}.get(id, ""))
	f.position = Vector3(x, Wild.gy(x, z), z); f.player_ref = g.player; add_child(f)
	Signs.tag(f, P[0], Vector3(0, 2.1, 0))
	people[id] = {"node": f, "x": x, "z": z}


func _sites(p) -> void:
	var o := O()
	var Hm := mk("helm"); var Hd := mk("hand")
	var nh := Vector2(Hm.x - p.x, Hm.z - p.z).length() < 220.0
	var want := {}
	if nh: want.halewyn = Vector2(Hm.x + 66, Hm.z + 6); want.orrel = Vector2(Hm.x + 70, Hm.z - 10); want.quart = Vector2(Hm.x + 62, Hm.z + 18)
	if Vector2(Hd.x - p.x, Hd.z - p.z).length() < 160.0: want.ysolde = Vector2(Hd.x - 8, Hd.z + 44)
	for id in want: if not people.has(id): _person(id, want[id].x, want[id].y)
	for id in people.keys():
		if not want.has(id): people[id].node.queue_free(); people.erase(id)
	# the Measurers' camp beside the Helm
	if nh and camp_n == null:
		var n := Node3D.new(); add_child(n); n.position = Vector3(Hm.x, Wild.gy(Hm.x + 66, Hm.z), Hm.z); camp_n = n
		var cv := Art.cloth("linen", Color("#c8bca0")); var wd := HouseKit.mat("world/old_timber", Color(0.95, 0.85, 0.72)); var fl := Art.cloth("linen", Color("#b04a3a"))
		var OC: Dictionary = (Interiors.data().get("camps", {}) as Dictionary).get("orrin", {})
		var dark := _m("#1a1410"); var roll: Material = Art.cloth("burlap", Color("#6a4a3a"))
		for q: Array in OC.get("tents", []):   # solid now, each with its flap open on a bedroll toward the fire
			var tn := MeshInstance3D.new(); tn.mesh = C(3.2, 0, 3.6, 6); tn.material_override = cv; tn.position = Vector3(float(q[0]), 1.8, float(q[1])); n.add_child(tn)
			Shattered.tent_flap(n, Vector3(float(q[0]), 0.0, float(q[1])), 3.2, 3.6, 6, 0.0, (Vector2(68, 4) - Vector2(float(q[0]), float(q[1]))).normalized(), dark, roll)
		if not camp_plan.is_empty():   # Halewyn's tent: an open-fronted pavilion you walk into
			var H := Shattered.draw_pavilion(n, camp_plan, n.position.y, Art.cloth("linen", Color("#c8bca0")), wd, false, fl)
			Interiors.add("c:halewyn", H)
		Interiors.furniture(n, [{"k": "campfire", "size": Vector3(1.29, 0.59, 1.27), "xf": Transform3D(Basis(), Vector3(68, -HomeKit.FLOOR, 4))}])
		var lt := OmniLight3D.new(); lt.light_color = Color("#ff9a30"); lt.light_energy = 1.4; lt.omni_range = 8.0; lt.position = Vector3(68, 1, 4); n.add_child(lt)
		for i in 5:
			var st := MeshInstance3D.new(); st.mesh = B(0.1, 2.4, 0.1); st.material_override = wd; st.position = Vector3(58 + i * 4, 1.2, -30); n.add_child(st)
			var fg := MeshInstance3D.new(); fg.mesh = B(0.9, 0.5, 0.05); fg.material_override = fl; fg.position = Vector3(58.5 + i * 4, 2.1, -30); n.add_child(fg)
	elif camp_n != null and Vector2(Hm.x - p.x, Hm.z - p.z).length() > 320.0: camp_n.queue_free(); camp_n = null; Interiors.drop("c:halewyn")
	# doors into the dungeons
	for key in OD:
		var at := door_at(key)
		var d := Vector2(at.x - p.x, at.y - p.z).length()
		if d < 200.0 and not doors.has(key):
			var n2 := Node3D.new(); n2.position = Vector3(at.x, Wild.gy(at.x, at.y), at.y); add_child(n2)
			var a := MeshInstance3D.new(); a.mesh = B(1.6, 2.4, 0.5); var am := StandardMaterial3D.new(); am.albedo_color = Color("#0a0806"); a.material_override = am; a.position.y = 1.2; n2.add_child(a)
			var lm := MeshInstance3D.new(); lm.mesh = Sp(0.16, 6); var lmm := StandardMaterial3D.new(); lmm.albedo_color = Color("#ffc060"); lmm.emission_enabled = true; lmm.emission = Color("#ffa030"); lm.material_override = lmm; lm.position = Vector3(1.1, 2, 0); n2.add_child(lm)
			Signs.board(n2, OD[key].lab, Vector3(0, 2.62, 0), 0.0, Color("#ffe0a0"), 2.4, 0.42)   # over the door
			doors[key] = {"node": n2, "x": at.x, "z": at.y}
		elif doors.has(key) and d > 260.0: doors[key].node.queue_free(); doors.erase(key)
	# the Burrower Queen's nest
	var N := nest(); var dn := Vector2(N.x - p.x, N.y - p.z).length()
	if dn < 220.0 and nest_n == null:
		var n3 := Node3D.new(); n3.position = Vector3(N.x, Wild.gy(N.x, N.y), N.y); add_child(n3)
		var ring := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 6.6; tm.outer_radius = 11.4; ring.position.y = 0.6; n3.add_child(ring)
		# the bank of thrown-up earth, uneven, with torn-out rocks in it, round the dark of the hole
		tm.rings = 72; tm.ring_segments = 18; var A3 := tm.get_mesh_arrays(); var fn := FastNoiseLite.new(); fn.seed = 9; fn.frequency = 0.16
		for i in A3[Mesh.ARRAY_VERTEX].size(): A3[Mesh.ARRAY_VERTEX][i] += A3[Mesh.ARRAY_NORMAL][i] * fn.get_noise_3dv(A3[Mesh.ARRAY_VERTEX][i]) * 1.5
		var am3 := ArrayMesh.new(); am3.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A3); var rs := SurfaceTool.new(); rs.create_from(am3, 0); rs.generate_normals(); ring.mesh = rs.commit()
		ring.material_override = HouseKit.mat("world/dirt", Color(1.55, 1.36, 1.12))
		var pit := MeshInstance3D.new(); pit.mesh = C(7.4, 7.4, 0.1, 28); var pm := StandardMaterial3D.new(); pm.albedo_color = Color("#080605"); pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; pit.material_override = pm; pit.position.y = 0.03; n3.add_child(pit)
		for i in 16:
			var bo := MeshInstance3D.new(); bo.mesh = WorldArt.base_mesh("boulder_a" if i % 2 == 0 else "rock_a"); bo.material_override = HouseKit.mat("lands/frozen_rock", Color(1.0, 0.92, 0.8))
			var ba := i * 2.4; bo.position = Vector3(cos(ba), 0, sin(ba)) * (7.2 + (i % 5) * 1.0) + Vector3(0, 2.4 - absf((i % 5) - 1.8) * 0.75, 0); bo.rotation = Vector3(i * 0.7, i * 1.9, 0); bo.scale = Vector3.ONE * (0.7 + (i % 3) * 0.35); n3.add_child(bo)
		Signs.post(n3, "A collapsed burrow", Vector3(12.6, Wild.gy(N.x + 12.6, N.y) - n3.position.y, 0), PI / 2.0, Color("#d8c8a0"), 2.0)
		nest_n = {"node": n3, "x": N.x + 10, "z": N.y}
	elif nest_n != null and dn > 280.0: nest_n.node.queue_free(); nest_n = null
	# Orrel's figures: the top of the Stair, four towers from the water
	var st2 := mk("stair")
	if not o.m.has("stair") and absf(p.x - st2.x - 540.0) < 120.0 and absf(p.z - st2.z) < 170.0 and p.jy >= 300.0:
		o.m.stair = 1; g.say("You are standing on top of the Hollow Stair. Orrel will want to know how high.", Color("#e8e4d8")); g.save_now()
	if p.swim or not g.transport.boat.is_empty():
		for m in near:
			if m.k == "tower" and Vector2(m.x - p.x, m.z - p.z).length() < 26.0:
				if not o.m.has("tw") or not (o.m.tw is Dictionary): o.m.tw = {}
				if not o.m.tw.has(m.id): o.m.tw[m.id] = 1; g.say("You lay a hand on the tower. %d touched." % o.m.tw.size(), Color("#c8e0e0")); g.save_now()


static func door_at(key: String) -> Vector2:
	var m := mk(OD[key].at)
	match key:
		"orrd_statue": return Vector2(m.x + m.h * 0.02, m.z - m.h * 0.84)
		"orrd_under": return Vector2(m.x - 398, m.z + 20)
	return Vector2(m.x - 19.5, m.z + 62)


func near_station():
	if not g.in_wild or g.in_cave: return null
	var p = g.player
	for id in people:
		var q: Dictionary = people[id]
		if Vector2(q.x - p.x, q.z - p.z).length() < 2.4: return {"key": "orr:" + id, "n": "talk to " + PEOPLE[id][0]}
	for key in doors:
		var q2: Dictionary = doors[key]
		if Vector2(q2.x - p.x, q2.z - p.z).length() < 2.6: return {"key": "orrdoor", "realm": key, "n": "go in: " + OD[key].n}
	if nest_n != null and Vector2(nest_n.x - p.x, nest_n.z - p.z).length() < 4.0: return {"key": "orrnest", "n": "look into the burrow"}
	return null


func use(s: Dictionary) -> void:
	match s.key:
		"orr:halewyn": halewyn()
		"orr:ysolde": ysolde()
		"orr:orrel": orrel()
		"orr:quart":
			g.stations.tshop = {"sk": "alch", "bk": "orr_plain", "k": Realms.K.keys()[0], "id": "orr_bede", "name": "Quartermaster Bede"}
			g.stations.open("tshop")
		"orrdoor":
			var D: Dictionary = OD[s.realm]
			dlg(D.n, [D.j, "Foes inside are about level %d." % int(D.lv)], [["Go in", func(): g.story.close_dlg(); g.structs.enter_realm(s.realm, Vector2(g.player.x, g.player.z + 3.0))], ["Not now", func(): g.story.close_dlg()]])
		"orrnest": nest_use()


## a conversation on the story page (the same page as the storylines' people)
func dlg(who: String, lines: Array, opts: Array) -> void:
	if opts.is_empty(): opts = [["Goodbye", func(): g.story.close_dlg()]]
	g.story.dlg = {"key": "orr", "who": who, "lines": lines, "opts": opts}
	g.stations.open("story")


func _bye() -> Array: return [["Goodbye", func(): g.story.close_dlg()]]


# ---------------------------------------------------------------- the dungeons (orqFloor)

static func is_od(realm: String) -> bool: return OD.has(realm)
static func RL(realm: String) -> Dictionary:
	var D: Dictionary = OD[realm]
	return {"n": D.n, "lv": D.lv, "mus": ["fast_scary_1_the_chase", "explore_3_mountain_pass"], "j": D.j}
static func th(realm: String) -> Array: return OD[realm].th
static func bodies(realm: String) -> Array: return OD[realm].bodies
static func lore(realm: String) -> String: return ([OD[realm].j] + ODLORE).pick_random()


func on_floor() -> void:
	var c: Dictionary = g.cave
	if not is_od(c.get("realm", "")): return
	var o := O(); var d: int = int(c.depth); var D: Dictionary = OD[c.realm]
	for e in g.enemies:
		if not e.has_meta("orrB"): e.m = e.m.duplicate(); e.m.name = D.foes.pick_random()
	if d < 2: return
	# the bottom: no further in
	for q in g.structs.inside.duplicate():
		if q.key == "deeper": q.node.queue_free(); g.structs.inside.erase(q)
	var rooms: Array = g.dun.rooms; var r0: Dictionary = rooms[0]
	var rest: Array = rooms.slice(1)
	rest.sort_custom(func(a, b): return Vector2(a.cx - r0.cx, a.cz - r0.cz).length() > Vector2(b.cx - r0.cx, b.cz - r0.cz).length())
	var far: Dictionary = rest[0] if not rest.is_empty() else r0
	var at: Vector2 = g.dun.random_cell(far)
	match c.realm:
		"orrd_statue":
			if not o.dn.has("statue"): g.div._thing("orqheart", at, Color("#e8dcb0"), "touch the Hollow Heart")
			g.add_chest(at.x + 1.5, at.y, 1)
		"orrd_under":
			if not o.dn.has("under"): g.div._thing("orqroom", at, Color("#c8c0ff"), "look at the Ninth Plinth")
			g.add_chest(at.x + 1.5, at.y, 1)
		"orrd_wall":
			if not o.b.has("warden"):
				boss("warden", far.cx + 0.5, far.cz + 0.5, int(D.lv) + 6)
				g.say("Something very large stops working, and turns round.", Color("#ffb070"))
			else: g.add_chest(at.x, at.y, 1)


func block_deeper() -> bool:
	return is_od(g.cave.get("realm", "")) and int(g.cave.get("depth", 0)) >= 2


func use_inside(s: Dictionary) -> void:
	var o := O()
	if s.key == "orqheart":
		if not o.dn.has("statue"):
			o.dn.statue = 1; Skills.give_xp(g, 1500.0)
			g.exped.write("The Hollow Heart", "Where a heart would be there is a chamber, and in it a stone tablet as tall as a door. Most of it is one law, in the oldest letters there are. A second law has been cut underneath and then struck through, hard, by a different hand.")
			g.save_now()
		dlg("The Hollow Heart", ["A chamber where a heart would be. On the far wall, a tablet as tall as a door.", "The first law you know: what is larger than you is not your enemy until you make it one.", "Under it is a second law. Someone has struck it through so hard the chisel went into the wall behind. You take a rubbing anyway."], [])
	elif s.key == "orqroom":
		if not o.dn.has("under"):
			o.dn.under = 1; Skills.give_xp(g, 2500.0)
			g.exped.write("The Ninth Plinth", "Under the Stair there is a hall like the Old Kings' Hall in Aldmoor, built for people a hundred times the size. Eight plinths have names. The ninth has a name too, but it has been filled in with lead.")
			g.save_now()
		dlg("The Ninth Plinth", ["It is the Old Kings' Hall. The same hall, the same order, eight rooms. Only this one was built first, and built huge.", "There is a ninth room. The plinth is empty. The name on it has been filled with poured lead.", "Whoever did that wanted the name gone, and could not bring themselves to break the stone."], [])


# ---------------------------------------------------------------- the great foes (orqBoss, orqKill)

const BOSS := {"queen": {"name": "The Burrower Queen", "body": "spiderq", "s": 3.2, "hp": 900.0, "dmg": 26.0, "c": "#8a7a5a", "acc": "#e0c890", "kit": ["quake", "charge", "slam"], "floor": 90.0},
	"warden": {"name": "The Warden of the Wall", "body": "golem", "s": 3.0, "hp": 1200.0, "dmg": 30.0, "c": "#8a8880", "acc": "#c8c4b4", "kit": ["boulder", "quake", "slam", "fissure"], "floor": 110.0},
	"ninth": {"name": "The Ninth of the Vast", "body": "golem", "s": 6.0, "hp": 3000.0, "dmg": 40.0, "c": "#b4b0a2", "acc": "#fff0c0", "kit": ["boulder", "quake", "charge", "slam", "fissure"], "floor": 160.0}}

func boss(tag: String, x: float, z: float, lv: int, mul := 1.0):
	var Bd: Dictionary = BOSS[tag]
	var f0: int = g.floor_n; g.floor_n = lv
	var e = g.spawn({"no": 7310 + BOSS.keys().find(tag), "name": Bd.name, "body": Bd.body, "boss": true, "s": Bd.s * (1.15 if mul > 1.2 else 1.0), "hp": Bd.hp * mul, "dmg": Bd.dmg * mul,
		"c": Bd.c, "acc": Bd.acc, "el": "", "shot": "boss", "rate": 1.2, "kit": Bd.kit, "minF": 1, "fly": false, "elder": false}, x, z)
	g.floor_n = f0
	e.set_meta("orrB", tag); e.set_meta("lv", lv); e.aggro = true
	g.wyrm.boss_floor(e, Bd.floor * mul)
	bosses[tag] = e
	return e


func nest_use() -> void:
	var o := O()
	if o.b.has("queen"): g.say("The nest is empty. The tunnels are already falling in.", Color("#d8c8a0")); return
	var q = bosses.get("queen")
	if q != null and is_instance_valid(q) and q.hp > 0.0: g.say("She is already up.", Color("#ff9a7a")); return
	dlg("A collapsed burrow", ["A pit you could lose a house in. The sides are scored in rings. Something below it is breathing."],
		[["Stamp on the edge", func():
			g.story.close_dlg(); g.shake(1.0); Sfx.play("rumble", 0.0)
			var N := nest(); boss("queen", N.x + 6, N.y + 6, 72); g.say("The ground lifts.", Color("#ff9a7a"))], ["Back away", func(): g.story.close_dlg()]])


func on_kill(e) -> void:
	if not e.has_meta("orrB"): return
	var tag: String = e.get_meta("orrB"); var o := O()
	if o.b.has(tag): return
	o.b[tag] = 1
	g.quests.life_add("orrboss")
	match tag:
		"queen":
			g.quests.life_add("orrqueen")
			g.player.coins += 6000; Skills.give_xp(g, 5000.0)
			g.say("The Burrower Queen is dead. The plain stops trembling. The footprints will keep. (+6000 coins)", Color("#ffd860"))
		"warden":
			g.player.coins += 9000; Skills.give_xp(g, 8000.0)
			g.say("The Warden of the Wall is still. It says two words as it stops: \"Not back.\" Then the sound of stone on stone ends, for the first time in a thousand years. (+9000 coins)", Color("#ffd860"))
			g.exped.write("The Warden's last words", "\"Not back.\" It was not keeping anything in. It was stopping something from returning the way it came.")
		"ninth":
			o.q.end = "written" if o.q.get("wake", "") == "written" else "wake"
			finish(o.q.end)
	g.save_now()


# ---------------------------------------------------------------- the storyline: The Ninth Name (orqGoal, orqHalewyn, orqYsolde)

func step_ok(i: int) -> bool:
	var o := O()
	match i:
		1: return o.f.size() >= 5
		2: return o.dn.has("statue")
		3: return o.b.has("queen")
		4: return o.b.has("warden")
		5: return o.dn.has("under")
		6: return o.f.has("hand")
	return false


func goal() -> String:
	if g.prog.get("orr") == null: return ""
	var o := O(); var q: Dictionary = o.q
	if q.has("end") or o.f.is_empty(): return ""
	if q.has("wake") and not o.b.has("ninth"): return "Face the Ninth of the Vast at the Lowered Hand"
	var i: int = int(q.i)
	if i >= STEPS.size(): return ""
	return "Go back to Halewyn at the Helm" if step_ok(i) else STEPS[i][0]


func tracker_on() -> bool:
	return goal() != "" and (is_in(g.player.x, g.player.z) or int(O().q.i) > 0)


func advance() -> void:
	var o := O(); o.q.i = int(o.q.i) + 1
	Sfx.play("stairs", -4.0); Skills.give_xp(g, 800.0 * int(o.q.i))
	if int(o.q.i) < STEPS.size(): g.say("The Ninth Name: %s. %s" % STEPS[int(o.q.i)], Color("#d8d4c4"))
	g.save_now()


func halewyn() -> void:
	var o := O(); var q: Dictionary = o.q; var i: int = int(q.i); var who: String = PEOPLE.halewyn[0] + " " + PEOPLE.halewyn[1]
	if q.has("end"):
		dlg(who, [{"written": "It is written down. Nine names. The Guild has a copy, and the King, and the monks. It cannot be un-known now. I think that was right. I am not certain.",
			"silent": "You will not tell me. Good. I can see that you could. I will leave the ninth plinth off the map, and draw the Wall as a ruin."}.get(q.end, "I felt it from here. Every lamp in the Helm went out. My map is finished, and the last thing on it is a grave.")], []); return
	if i == 0: dlg(who, TALK[0], [["I will look", func(): advance(); g.story.close_dlg()]]); return
	if i >= 7: dlg(who, ["Ysolde is waiting for you at the Hand. So am I, in my way."], []); return
	if step_ok(i): dlg(who, TALK[i], [["Go on", func(): advance(); g.story.close_dlg()]]); return
	dlg(who, ["Not yet. %s. %s" % STEPS[i]], [])


func ysolde() -> void:
	var o := O(); var q: Dictionary = o.q; var who: String = PEOPLE.ysolde[0] + ", " + PEOPLE.ysolde[1]
	if q.has("end"):
		dlg(who, [{"silent": "Still sleeping. Still here. So am I. Thank you for leaving it that way.", "written": "They will come now, the curious ones, with their notebooks. I will be here to tell them to speak quietly."}.get(q.end,
			"I kept watch over it for thirty years, and my mother before me. I do not know what I am now. I think I will go and see the sea.")], []); return
	if q.has("wake") and not o.b.has("ninth"): dlg(who, ["It is awake. Do not stand there talking to me."], []); return
	if int(q.i) < 6: dlg(who, ["You should not have found this place. Since you have: do not shout, do not dig, and do not ask me its name.", "If the Measurers sent you, go back and finish what they asked first."], []); return
	if int(q.i) == 6: q.i = 7; g.save_now()
	dlg(who, ["So Halewyn worked it out. I thought she would, in the end.", "Orrin made the Accord of Sleep with eight of the Vast. The ninth would not agree to sleep. It did not want anything. It only would not stop walking.",
		"It walked here. The others stood in its way, and you have seen what is left of the ones that did. In the end Orrin came himself, alone, and spoke to it. Nobody knows what he said. It knelt, and put one hand on the ground, and has not moved since.",
		"Orrin never spoke of it again. That is the silence this country is named for. He thought that if its name were ever said aloud where it could hear, it would remember it was going somewhere.",
		"I know the name. It is the only thing my family has ever owned. What do you want done with it?"],
		[["Say it. End this.", func(): g.story.close_dlg(); choose("wake")], ["Keep the silence.", func(): g.story.close_dlg(); choose("silent")],
		["Write it down for everyone.", func(): g.story.close_dlg(); choose("written")], ["Not yet", func(): g.story.close_dlg()]])


func choose(k: String) -> void:
	var o := O(); var q: Dictionary = o.q; q.ch = k
	if k == "silent": q.end = "silent"; finish("silent"); return
	q.wake = k; g.save_now()
	g.shake(1.2); Sfx.play("rumble", 0.0)
	g.say("Ysolde says one word. The hand on the ground closes." if k == "wake" else "You write the name in your book. The ink is not dry before the ground moves: it heard the pen.", Color("#fff0c0"))
	var Hd := mk("hand")
	boss("ninth", Hd.x + 26, Hd.z + 30, 104, 1.4 if k == "wake" else 1.0)


func finish(k: String) -> void:
	var T: Array = ENDS[k]; var o := O(); o.q.end = k
	g.say("The Ninth Name: %s. %s" % T, Color("#fff0c0"))
	g.exped.write("The Ninth Name: " + T[0], T[1])
	Skills.give_xp(g, 12000.0 if k == "silent" else 20000.0)
	g.player.coins += 15000 if k == "silent" else 25000
	var it: Dictionary = DB.make_item(5 if k == "silent" else 6, maxi(g.floor_n, 100), "trk" if k == "silent" else "atk")
	it.name = {"silent": "Orrin's Unspoken Word", "written": "The Ninth Page", "wake": "Kneeler's Knuckle"}[k]
	g.add_pickup("item", g.player.x + 1.0, g.player.z, {"it": it})
	g.quests.life_add("orrend")
	if not g.prog.has("titles") or not (g.prog.titles is Array): g.prog.titles = []
	if not T[0] in g.prog.titles: g.prog.titles.append(T[0])
	Sfx.play("stairs"); g.save_now()


## the Measurers' own errands (orqOrrel)
func job_ok(id: String) -> bool:
	var o := O()
	match id:
		"stair": return o.m.has("stair")
		"towers": return o.m.get("tw", {}).size() >= 4
		"back": return o.m.has("back")
	return false


func orrel() -> void:
	var o := O(); var L: Array = ["I pace things out. Some things I cannot reach. If you can, I pay for the figures."]
	var due: Array = []
	for J in JOBS:
		if o.m.has("p_" + J[0]): L.append("Paid: " + J[1])
		elif job_ok(J[0]): L.append("Done: " + J[1]); due.append(J)
		else: L.append("%s. %s (%d coins)" % [J[1], J[2], J[3]])
	if due.is_empty(): dlg(PEOPLE.orrel[0] + " " + PEOPLE.orrel[1], L, []); return
	dlg(PEOPLE.orrel[0] + " " + PEOPLE.orrel[1], L, [["Hand over the figures", func():
		var s := 0
		for J in due: o.m["p_" + J[0]] = 1; s += int(J[3])
		g.player.coins += s; Skills.give_xp(g, s / 2.0); Sfx.play("chest", -6.0)
		g.story.close_dlg(); g.say("Orrel pays you %d coins and writes very fast." % s, Color("#ffd860")); g.save_now()], ["Later", func(): g.story.close_dlg()]])
