class_name AldmoorMap
extends RefCounted
## Aldmoor's name table (task 59, package A: "every building gets doors that open and a walk-in interior"). The town
## is an 80x80 grid (playable tiles 3..76; the outer three are the town wall), and every place in it is named here:
## Town, Aldmoor, People, Lemonade, Vast, World2, Expeditions and the tests look positions up by name instead of
## carrying their own numbers. Footprints are [x, z, w, d] in tiles; doors are the side the doorway is in.
## Stone buildings (the castle keep, the Adventurers' Hall, your house, the Gilded Lemon, the Royal Treasury and the
## Stair-Keep) keep walls a tile thick on the grid; the timber shops and homes have 0.3 m walls (Interiors' thin walls).
## The Old Kings' Hall is the one room you cannot see into: a separate hall behind doors in the north wall.

const N := 80
const PLAY := Rect2i(3, 3, 74, 74)
const WALL_T := 0.3   # the timber buildings' walls (Interiors)

## the shops with a keeper (Town.STATIONS keys): footprint, door, wall thickness (1.0: stone, a tile thick)
const SHOPS := {
	"shop": {"r": [30, 22, 9, 8], "door": "s", "t": 0.3},
	"enchant": {"r": [41, 22, 9, 8], "door": "s", "t": 0.3},
	"gamble": {"r": [30, 11, 9, 8], "door": "s", "t": 0.3},
	"bank": {"r": [30, 51, 9, 8], "door": "n", "t": 1.0},
	"trophies": {"r": [7, 11, 9, 8], "door": "s", "t": 0.3},
	"stairs": {"r": [41, 51, 9, 8], "door": "n", "t": 1.0},
}
## the keepers who had stalls, each in a building of their own (Town.WORKS keys)
const WORKS := {
	"wsmith": {"r": [7, 30, 10, 8], "door": "s"},
	"armorer": {"r": [18, 30, 10, 8], "door": "s"},
	"stable": {"r": [7, 43, 10, 8], "door": "n"},
	"wshop": {"r": [18, 43, 9, 8], "door": "n"},
	"guild": {"r": [18, 11, 9, 8], "door": "s"},
	"cart": {"r": [41, 8, 9, 6], "door": "n"},
}
## the homes (homes_aldmoor.json sets): footprint, door, the set, how many beds, who lives there (People fids), its name.
## Every door has 2.2 m of open street in front of it (P1#15: the chapel house's opened on the Enchanter's back wall, so it
## faces the east lane; Odo's is a metre narrower so his door has the lane by the Adventurers' Hall)
const HOMES := {
	"fenn": {"r": [7, 22, 6, 7], "door": "n", "set": "cottage", "beds": 1, "who": ["fenn"], "n": "Fenn's cottage"},
	"bram": {"r": [14, 22, 7, 7], "door": "n", "set": "shared", "beds": 2, "who": ["bram", "garrick"], "n": "Bram and Garrick's house"},
	"isolde": {"r": [22, 22, 6, 7], "door": "n", "set": "seamstress", "beds": 1, "who": ["isolde"], "n": "Isolde's house"},
	"tavern": {"r": [7, 52, 12, 8], "door": "s", "set": "tavern", "beds": 3, "who": ["rosa", "jory"], "n": "Rosa's tavern"},
	"hilde": {"r": [20, 52, 8, 8], "door": "s", "set": "shared", "beds": 2, "who": ["hilde", "nell"], "n": "Hilde and Old Nell's house"},
	"chapel": {"r": [41, 15, 9, 5], "door": "e", "set": "chapel", "beds": 2, "who": ["maelis", "greta"], "n": "the chapel house"},
	"aldo": {"r": [48, 62, 6, 7], "door": "n", "set": "mason", "beds": 1, "who": ["aldo"], "n": "Aldo's house"},
	"odo": {"r": [48, 70, 5, 7], "door": "e", "set": "cottage", "beds": 1, "who": ["odo"], "n": "Odo's house"},
	"guard": {"r": [3, 30, 3, 5], "door": "s", "set": "guard", "beds": 1, "who": ["corwin"], "n": "the guard post"},
}
## Wren, the apprentice, sleeps on a cot in the Weaponsmith's (its centre, and which way his head lies)
const WREN_COT := Vector2(7.85, 35.4)
const WREN_SCREEN := Vector2(8.45, 35.4)   # the partition before it (2 m, along the cot)

## the castle: the keep (a stone mass with the Great Hall inside), its bailey behind a curtain wall with an arch onto
## the Gate Road, the forecourt in front of the keep's doors
const KEEP := Rect2i(53, 3, 24, 27)          # the whole keep, solid but for the hall and its doorway
const KEEP_HALL := Rect2i(56, 5, 18, 23)     # the Great Hall (ceiling KEEP_CEIL)
const KEEP_DOOR := Rect2i(63, 28, 4, 2)      # the doorway's tiles (thin jambs narrow it to the doors' 2.4 m)
const KEEP_DOOR_W := 2.4
const KEEP_CEIL := 6.5
const KEEP_H := 9.5
const CURTAIN_X := 53                        # the curtain wall, z 30..49, its arch at z 39..41
const CURTAIN_ARCH := [39, 41]
const BAILEY_S := 50                         # the bailey's south wall, x 53..76
const FORECOURT := Rect2(57.0, 30.0, 16.0, 7.0)
const BRAZIERS := [Vector2(61.5, 31.5), Vector2(68.5, 31.5)]
## the bailey's south yard, where the castle guard drills (Aldmoor.dress_yard): a patch of sand with dummies and archery
## butts, arms along the south wall, and by the curtain wall a wagon being loaded. [furniture kind, x, z, yaw (0: its front
## to the south)]; every piece's own tiles are solid, clear of the ways from the arch to the keep's doors
const SAND := Rect2(64.0, 43.0, 12.96, 5.6)
const YARD := [["dummy", 66.5, 46.5, PI], ["dummy", 69.5, 46.5, PI], ["dummy", 72.5, 46.5, PI], ["butt", 76.3, 43.9, -PI / 2.0], ["butt", 76.3, 45.6, -PI / 2.0],
	["wrack", 67.0, 49.75, PI], ["armstand", 68.45, 49.6, PI], ["bench", 71.0, 49.72, PI], ["wrack", 74.0, 49.75, PI], ["barrel", 75.5, 49.55, 0.4],
	["hay", 57.0, 49.55, PI], ["hay", 57.95, 49.6, 0.1], ["barrel", 58.8, 49.6, 0.0], ["barrel", 59.45, 49.6, 1.1], ["crates", 60.4, 49.65, PI], ["sacks", 61.5, 49.65, PI]]
const WAGON := Vector2(55.0, 47.3)           # its pole to the north
const WAGON_TILES := Rect2i(54, 44, 2, 6)    # the wagon, its pole and the corner behind it
## the Adventurers' Hall: a stone hall, its door north onto its yard
const HALL := {"r": [56, 54, 18, 22], "door": "n", "ceil": 6.0}
## your house: the plot (the house grows from the doorway in the middle of its north side), tiers in Aldmoor.TIERS
const PLOT := Rect2i(7, 63, 28, 14)
const PLOT_DOOR_X := 21.0
const LEMON := {"r": [35, 62, 12, 13], "door": "n", "h": 3.4}

## every named spot (tile coordinates)
const SPOT := {
	"gate": Vector2(4.0, 40.5),          # the West Gate (Town.gate_at)
	"spawn": Vector2(40.5, 45.5),        # where a town save puts you (the plaza)
	"start": Vector2(65.0, 22.0),        # a new game: in the castle's Great Hall
	"king": Vector2(47.5, 36.5),
	"vault": Vector2(51.5, 45.5),        # against the curtain wall, its door to the plaza
	"shrine": Vector2(35.5, 42.5),
	"well": Vector2(28.5, 60.5),
	"craft": Vector2(29.5, 35.5),
	"mtrade": Vector2(38.5, 4.9),
	"housing": Vector2(8.5, 61.5),
	"brannoch": Vector2(5.5, 57.5),
	"ysolde": Vector2(38.5, 36.5),
	"cart": Vector2(45.5, 10.5),         # inside Ilsabet's map room (Expeditions.CART)
	"kings": Vector2(34.5, 3.7),         # in front of the Old Kings' Hall doors, in the north wall
}
const STALLS := [[12.5, 4.6, "#a8483c"], [20.5, 4.6, "#3c6a8a"], [28.5, 4.6, "#b89a3c"]]
const DUMMIES := [Vector2(59.5, 52.0), Vector2(70.5, 52.0)]   # in the Hall's yard, either side of its door
const LAMPS := [Vector2(6.6, 38.3), Vector2(17.0, 38.3), Vector2(28.4, 38.3), Vector2(17.0, 42.7), Vector2(28.4, 42.7), Vector2(29.3, 30.3),
	Vector2(52.6, 30.3), Vector2(29.3, 49.6), Vector2(52.6, 37.6), Vector2(10.5, 19.3), Vector2(28.6, 19.3), Vector2(39.5, 20.7),
	Vector2(20.5, 59.3), Vector2(33.6, 59.3), Vector2(46.6, 59.3), Vector2(50.6, 8.5), Vector2(50.6, 20.5), Vector2(56.4, 52.5)]
## where the townsfolk go (People.SPOT): outside the shops, in the plaza, inside Rosa's tavern; the guards' "gate" to one
## side of the West Gate, not in its way (P3#20: Corwin stood in the passage)
const PEOPLE := {"fountain": Vector2(30.2, 60.5), "market": Vector2(20.5, 6.5), "castle": Vector2(58.5, 40.5), "smithy": Vector2(11.5, 38.9),
	"chapel": Vector2(35.5, 44.4), "tavern": Vector2(13.0, 54.5), "tower": Vector2(45.5, 30.9), "hall": Vector2(22.5, 19.9), "gate": Vector2(6.5, 44.0),
	"store": Vector2(34.5, 30.9), "wand": Vector2(22.5, 42.1), "trader": Vector2(38.5, 6.6), "office": Vector2(12.0, 62.25)}
## the town's animals' haunts (World2.animals_spawn): open street, 2 m clear of every house (P1#14: three stood on a
## house wall or by the tavern's door, and the goats and deer wandered indoors)
const ANIMALS := [Vector2(24.5, 8.5), Vector2(45.5, 47.5), Vector2(60.5, 43.5), Vector2(25.5, 40.5), Vector2(52.5, 57.0), Vector2(70.5, 40.5)]
## the big round towers on the town wall's corners (ArchKit.aldmoor): centre, radius, height. Every tile they stand over
## is solid (tower_cells), so nothing walks into one.
const TOWER_R := 3.2
const TOWER_H := 13.0


static func tower_at() -> Array:
	return [Vector2(2.5, 2.5), Vector2(N - 2.5, 2.5), Vector2(2.5, N - 2.5), Vector2(N - 2.5, N - 2.5)]


## the tiles under the corner towers: the whole square round each flared foot, so nothing stands or walks in its corners
static func tower_cells() -> Array:
	var out: Array = []
	var rr := TOWER_R * 1.08   # the foot's flare: the square it stands in
	for c: Vector2 in tower_at():
		for j in range(floori(c.y - rr), floori(c.y + rr) + 1):
			for i in range(floori(c.x - rr), floori(c.x + rr) + 1):
				if i < 0 or j < 0 or i >= N or j >= N: continue
				out.append(Vector2i(i, j))   # the whole square round the tower: nothing stands or walks in its corners
	return out


## the castle's solid tiles: the keep (all but its hall and doorway), the curtain wall (but its arch), the bailey's south wall
static func castle_cells() -> Array:
	var out: Array = []
	for j in range(KEEP.position.y, KEEP.end.y):
		for i in range(KEEP.position.x, KEEP.end.x):
			if KEEP_HALL.has_point(Vector2i(i, j)) or KEEP_DOOR.has_point(Vector2i(i, j)): continue
			out.append(Vector2i(i, j))
	for j in range(KEEP.end.y, BAILEY_S):
		if j >= CURTAIN_ARCH[0] and j <= CURTAIN_ARCH[1]: continue
		out.append(Vector2i(CURTAIN_X, j))
	for i in range(CURTAIN_X, PLAY.end.x): out.append(Vector2i(i, BAILEY_S))
	return out


## every building's footprint as a Rect2i, by id (shops by station key, homes as "home:<id>", plus "keep", "hall",
## "house" (the whole plot), "lemon")
static func footprints() -> Dictionary:
	var F := {}
	for k in SHOPS: F[k] = _ri(SHOPS[k].r)
	for k in WORKS: F[k] = _ri(WORKS[k].r)
	for k in HOMES: F["home:" + k] = _ri(HOMES[k].r)
	F.keep = KEEP
	F.hall = _ri(HALL.r)
	F.house = PLOT
	F.lemon = _ri(LEMON.r)
	return F


static func _ri(r: Array) -> Rect2i:
	return Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))


## your house's footprint for a tier (Aldmoor.TIERS gives the room inside; the walls are a tile thick round it)
static func house_rect(tier: int) -> Rect2i:
	var T: Array = Aldmoor.TIERS[clampi(tier, 1, Aldmoor.TIERS.size() - 1)]
	var w: int = mini(int(T[0]) + 2, PLOT.size.x - 2); var d: int = mini(int(T[1]) + 2, PLOT.size.y)   # a tile clear of the Lemon
	return Rect2i(int(PLOT_DOOR_X) - w / 2, PLOT.position.y, w, d)


## the district a spot is in (Aldmoor.district)
static func district(x: float, z: float) -> String:
	if z < 21.0 and x < 52.0: return "Market Row"
	if z > 58.0: return "the South Ward"
	if x < 29.0: return "the Gate Ward"
	if x > 52.0: return "Castle Square"
	return "the Plaza"


## which home a townsperson lives in (People): a HOMES id, or "wsmith" for Wren's cot
static func home_of(fid: String) -> String:
	if fid == "wren": return "wsmith"
	for k in HOMES:
		if fid in HOMES[k].who: return k
	return ""
