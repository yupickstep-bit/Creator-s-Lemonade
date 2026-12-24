class_name Wild
extends Dungeon
## The open world outside Aldmoor (port of the JS game's WORLD: landOfBlock, genRows/genTile, chunkBuild,
## chunksTick, hillN, the mountains, water and swimming).
## Nothing is stored for the whole world: every tile comes from deterministic noise, so the world costs the
## same however far you walk. Chunks of 32×32 tiles are built on worker threads around you (ground as one
## mesh, trees and rocks as MultiMeshes) and dropped when you walk away.
## Gameplay stays on the flat tile grid like the rest of the game; hills and mountains only lift what you
## see (Wild.gy gives the ground height under any point), and mountains are solid where they get steep.

# the world's layout, same numbers as the JS game: lands of 2100 tiles in a 4×4 grid, Aldmoor in the middle
const WB := 2100
const WSIZE := 12800
const WC := 3200
const LOFS := 50
const GB := 4
const BED := -0.6   # under lava (lakes and the sea have sloping beds now: the shore field, data/water.json)
const KX := WC - 24        # Aldmoor's 80×80 walled block
const KZ := WC - 22
const CH := 32             # chunk size in tiles
const LAT := 4             # height lattice spacing in tiles
const RADIUS := 3          # chunks kept around you
const LANDK := ["sea", "plains", "forest", "frost", "hell", "divine", "desert", "shattered", "wyrm",
	"thunder", "hour", "verdant", "ashen", "battle", "unwritten", "drowned", "hollow", "worldroot", "archive", "dream",   # the eleven new lands (scripts/lands.gd)
	"orr_plain", "orr_court", "orr_ribs", "orr_sea"]   # Orrin's Silence (scripts/orrin.gd)
## sea blocks (z * 4 + x) shared by two new lands, west half and east half (0 stays sea)
const SPLIT := {0: [9, 10], 8: [11, 12], 13: [13, 14], 12: [0, 15]}
## where each new land's centre is, and its danger range (rLandLv)
const NEWC := {"thunder": [0, 0, 0], "hour": [0, 0, 1], "verdant": [0, 2, 0], "ashen": [0, 2, 1], "battle": [1, 3, 0], "unwritten": [1, 3, 1], "drowned": [0, 3, 1]}
const LGRID := [[0, 3, 5, 8], [2, 1, 6, 8], [0, 4, 7, 7], [0, 0, 7, 7]]
const ORR_X0 := LOFS + 4 * WB   # Orrin's Silence (scripts/orrin.gd)
const ORR_Z0 := LOFS + WB
const ORR_S := 2 * WB
# tile kinds (the JS V_* numbers)
const T_GRASS := 0
const T_TREE := 1
const T_ROCK := 2
const T_WATER := 3
const T_PATH := 4
const T_FLOWER := 5
const T_CLIFF := 6
const T_LAVA := 11
const T_KING := 15
const T_KOPEN := 16
const T_WALL := 7
const T_BRIDGE := 8
const T_PLAZA := 9
const T_DWALL := 13
const T_DFLOOR := 14
const T_HOUSE := 17
const T_RUIN := 10
const T_CHASM := 19
const T_MOUND := 20        # a cave's rocky mound
const T_HWALL := 21        # a house wall
const T_HFLOOR := 22       # a house floor
const CD := 6.0            # how deep the Shattered Plains' chasms are
const SPCB := 15           # chasm cell size, in 4×4 blocks
const HOT := ["hell", "desert", "wyrm", "ashen"]   # no snow on these lands' mountains
const SOLID := [T_TREE, T_ROCK, T_CLIFF, T_LAVA, T_KING, T_WALL, T_DWALL, T_HOUSE, T_RUIN, T_MOUND, T_HWALL]

const WBIO := {
	"plains": {"seed": 4417, "grass": ["#4f9a36", "#5aa83c", "#468e30", "#62b042"], "path": "#a8885a", "water": "#3a7ad0", "flower": ["#e8d040", "#f080b0", "#ffffff", "#c070e0"], "fog": "#cfe2f0", "tree": "oak", "trees": 1.0, "tuft": 1, "wet": 0.27, "rock": "#8a857c", "cliff": "#7a756c",
		"bodies": ["slime", "goblin", "rat", "bat", "shroom", "spider", "gnome", "kobold", "beetle", "imp", "skull", "worm", "eye", "golem"], "noel": ["void", "holy"]},
	"forest": {"seed": 5121, "grass": ["#2f7a2a", "#37862e", "#2a6e26", "#3f9034"], "path": "#7a5a3a", "water": "#2f6a8a", "flower": ["#d0e070", "#ff9ad0", "#ffffff", "#b0e0ff"], "fog": "#a8d0a0", "tree": "bigoak", "trees": 2.3, "tuft": 1, "wet": 0.25, "rock": "#6a6a5a", "cliff": "#5a5a4c",
		"bodies": ["shroom", "spider", "worm", "slime", "wisp", "beetle", "goblin", "rat", "bat"], "noel": ["void", "holy", "fire", "frost"]},
	"frost": {"seed": 6203, "grass": ["#e8eef4", "#dfe8f0", "#f2f6fa", "#d6e0ec"], "path": "#a8b4c0", "water": "#8ac0e8", "flower": ["#ffffff", "#c8e8ff", "#a0d0ff", "#e0f0ff"], "fog": "#e4eefa", "tree": "pine", "trees": 0.9, "wet": 0.25, "rock": "#9aa4b0", "cliff": "#8a94a0",
		"bodies": ["skull", "ghost", "golem", "wisp", "bat", "kobold", "gnome", "eye", "knight"], "noel": ["fire", "poison", "holy"]},
	"hell": {"seed": 7019, "grass": ["#5a2a22", "#4a221c", "#64302a", "#3e1c18"], "path": "#2a2020", "water": "#ff5a10", "flower": ["#ff6a20", "#ffaa30", "#ff3010", "#ffd040"], "fog": "#7a3420", "tree": "dead", "trees": 0.45, "wet": 0.26, "lava": true, "rock": "#4a3a36", "cliff": "#3a2a26",
		"bodies": ["imp", "cultist", "skull", "worm", "golem", "eye", "bat", "knight"], "noel": ["frost", "holy", "poison"]},
	"divine": {"seed": 8111, "grass": ["#f0e8c0", "#e8dcae", "#f6f0d0", "#e0d4a0"], "path": "#d8d0b8", "water": "#a0e0ff", "flower": ["#ffffff", "#fff0a0", "#ffd0f0", "#c0f0ff"], "fog": "#fff6e0", "tree": "crystal", "trees": 0.7, "wet": 0.22, "rock": "#e8e4f0", "cliff": "#d0ccdc",
		"bodies": ["wisp", "eye", "knight", "golem", "ghost", "gnome", "cultist"], "noel": ["fire", "void", "poison", "frost"]},
	"desert": {"seed": 9133, "grass": ["#e8d08a", "#e2c67e", "#efda9c", "#dcc074"], "path": "#c8a464", "water": "#38b4c4", "flower": ["#ff7a40", "#ffd040", "#e05a8a", "#ffffff"], "fog": "#f6e4b8", "tree": "cactus", "trees": 0.5, "wet": 0.15, "rock": "#c8986a", "cliff": "#b88a58",
		"bodies": ["worm", "beetle", "spider", "skull", "golem", "imp", "kobold", "rat", "eye", "cultist"], "noel": ["frost", "holy", "shock"]},
	"shattered": {"seed": 9901, "grass": ["#9a8e78", "#8e836e", "#a69a82", "#847a66"], "path": "#7a6e5a", "water": "#3a6a8a", "flower": ["#c8a0ff", "#a0c0ff", "#ffffff", "#e0d0a0"], "fog": "#c8c4b8", "tree": "dead", "trees": 0.12, "wet": -1.0, "rock": "#7a7266", "cliff": "#5a544c",
		"bodies": ["knight", "golem", "skull", "spider", "worm", "eye", "cultist", "ghost", "beetle"], "noel": ["holy", "frost"]},
	"wyrm": {"seed": 7717, "grass": ["#6a5a48", "#5e5040", "#76644e", "#544638"], "path": "#4a3a30", "water": "#3a5a6a", "flower": ["#ff6a2a", "#ffb040", "#e0d0b0", "#c83a2a"], "fog": "#b8988a", "tree": "dead", "trees": 0.18, "wet": 0.12, "rock": "#4a3e3a", "cliff": "#3a302c",
		"bodies": ["dragon", "golem", "knight", "skull", "wisp", "cultist", "ghost"], "noel": ["poison"]},
	# the eleven new lands (port of RLAND's bio): seven on the uncharted sea, four below or beyond
	"thunder": {"seed": 3311, "grass": ["#4a5a5a", "#526262", "#425050", "#5a6a68"], "path": "#5a5a5a", "water": "#3a5a7a", "flower": ["#c8e0ff", "#fff27a", "#ffffff", "#8aa0c8"], "fog": "#8a96a8", "tree": "pine", "trees": 0.6, "tuft": 1, "wet": 0.2, "rock": "#5a6068", "cliff": "#4a5058", "bodies": ["golem", "eye", "knight", "wisp", "bat", "kobold", "gnome", "minotaur"], "noel": ["fire", "poison"]},
	"hour": {"seed": 3412, "grass": ["#7a6a8a", "#706080", "#846e92", "#665676"], "path": "#8a7a5a", "water": "#6a5aa0", "flower": ["#ffd860", "#9fd0ff", "#ffffff", "#c8a0ff"], "fog": "#a090b8", "tree": "crystal", "trees": 0.3, "tuft": 0, "wet": 0.1, "rock": "#6a6278", "cliff": "#5a5268", "bodies": ["golem", "eye", "ghost", "wisp", "knight", "lich"], "noel": ["poison"]},
	"verdant": {"seed": 3513, "grass": ["#2a9a3a", "#34a844", "#24883a", "#3cb84a"], "path": "#6a5a32", "water": "#2a8a7a", "flower": ["#ff5a8a", "#ffe040", "#ffffff", "#a070ff"], "fog": "#9ad8a0", "tree": "bigoak", "trees": 2.6, "tuft": 1, "wet": 0.3, "rock": "#5a6a4a", "cliff": "#4a5a3a", "bodies": ["shroom", "spider", "slime", "wisp", "beetle", "worm", "troll", "goblin"], "noel": ["frost", "void"]},
	"ashen": {"seed": 3614, "grass": ["#5a5652", "#4e4a46", "#66625c", "#46423e"], "path": "#3a3532", "water": "#7a6a60", "flower": ["#ff7a3a", "#c8c0b8", "#8a8078", "#ffb060"], "fog": "#6a625a", "tree": "dead", "trees": 0.5, "tuft": 0, "wet": 0.12, "rock": "#4a4644", "cliff": "#3a3634", "bodies": ["skull", "ghost", "imp", "cultist", "worm", "golem", "bat", "knight"], "noel": ["frost", "holy"]},
	"battle": {"seed": 3715, "grass": ["#6a6248", "#5e5640", "#746a4e", "#56503a"], "path": "#4a4032", "water": "#5a4a3a", "flower": ["#c83a2a", "#a02a2a", "#e0d0a0", "#8a7a5a"], "fog": "#9a8a78", "tree": "dead", "trees": 0.2, "tuft": 1, "wet": 0.1, "rock": "#6a6258", "cliff": "#5a5248", "bodies": ["skull", "knight", "dknight", "ghost", "orc", "troll", "golem", "minotaur"], "noel": ["holy"]},
	"unwritten": {"seed": 3816, "grass": ["#e8e4d8", "#dcd8cc", "#f0ece2", "#d4d0c4"], "path": "#2a2a2a", "water": "#1a1a2a", "flower": ["#2a2a2a", "#5a5a6a", "#ffffff", "#c8a060"], "fog": "#f4f0e8", "tree": "crystal", "trees": 0.25, "tuft": 0, "wet": 0.12, "rock": "#c8c4b8", "cliff": "#a8a498", "bodies": ["eye", "wisp", "ghost", "lich", "golem", "cultist"], "noel": []},
	"drowned": {"seed": 3917, "grass": ["#3a6a5a", "#346050", "#42745e", "#2e5a4a"], "path": "#5a6a5a", "water": "#1a5a6a", "flower": ["#a0e0d0", "#ffffff", "#6ac0b0", "#d0e0a0"], "fog": "#7aa0a0", "tree": "dead", "trees": 0.35, "tuft": 1, "wet": 0.45, "rock": "#4a5a58", "cliff": "#3a4a48", "bodies": ["slime", "ghost", "skull", "worm", "spider", "shroom", "eye"], "noel": ["fire", "shock"]},
	"hollow": {"seed": 4018, "grass": ["#4f9a36", "#5aa83c", "#468e30", "#62b042"], "path": "#a8885a", "water": "#3a7ad0", "flower": ["#e8d040", "#f080b0", "#ffffff", "#c070e0"], "fog": "#cfe2f0", "tree": "oak", "trees": 1.0, "tuft": 1, "wet": 0.27, "rock": "#8a857c", "cliff": "#7a756c", "bodies": ["worm", "golem", "spider", "kobold", "gnome", "beetle", "troll"], "noel": []},
	"worldroot": {"seed": 4119, "grass": ["#4f9a36", "#5aa83c", "#468e30", "#62b042"], "path": "#a8885a", "water": "#3a7ad0", "flower": ["#e8d040", "#f080b0", "#ffffff", "#c070e0"], "fog": "#cfe2f0", "tree": "oak", "trees": 1.0, "tuft": 1, "wet": 0.27, "rock": "#8a857c", "cliff": "#7a756c", "bodies": ["shroom", "spider", "worm", "wisp", "troll", "beetle", "slime"], "noel": []},
	"archive": {"seed": 4220, "grass": ["#4f9a36", "#5aa83c", "#468e30", "#62b042"], "path": "#a8885a", "water": "#3a7ad0", "flower": ["#e8d040", "#f080b0", "#ffffff", "#c070e0"], "fog": "#cfe2f0", "tree": "oak", "trees": 1.0, "tuft": 1, "wet": 0.27, "rock": "#8a857c", "cliff": "#7a756c", "bodies": ["eye", "ghost", "lich", "cultist", "wisp", "golem"], "noel": []},
	# Orrin's Silence, east of the Desert and the Shattered Plains (port of ORR's RLAND bios)
	"orr_plain": {"seed": 5101, "grass": ["#8a9478", "#929c80", "#7e8a70", "#98a286"], "path": "#b0a890", "water": "#5a7a8a", "flower": ["#e8e4d0", "#c8c0a0", "#ffffff", "#a8b0c0"], "fog": "#c8ccc4", "tree": "oak", "trees": 0.04, "tuft": 1, "wet": 0.12, "rock": "#a8a498", "cliff": "#98948a", "bodies": ["golem", "eye", "wisp", "bat", "knight", "minotaur", "gnome", "kobold"], "noel": ["fire"]},
	"orr_court": {"seed": 5102, "grass": ["#a8a69a", "#b0aea2", "#9e9c90", "#b6b4a8"], "path": "#c4c0b0", "water": "#6a8088", "flower": ["#e8e4d0", "#ffffff", "#d8d0b8", "#b8c0c8"], "fog": "#d0d0c8", "tree": "pine", "trees": 0.02, "tuft": 0, "wet": 0.06, "rock": "#b8b4a8", "cliff": "#a8a498", "bodies": ["golem", "knight", "dknight", "eye", "wisp", "gnome", "minotaur", "bat"], "noel": ["fire", "poison"]},
	"orr_ribs": {"seed": 5103, "grass": ["#c8c2b0", "#d0cab8", "#beb8a6", "#d6d0be"], "path": "#a89a84", "water": "#7a8a80", "flower": ["#ffffff", "#e8dcc0", "#d8d0b8", "#f0e8d0"], "fog": "#d8d4c8", "tree": "pine", "trees": 0.03, "tuft": 1, "wet": 0.08, "rock": "#e0dccc", "cliff": "#c8c4b4", "bodies": ["bat", "golem", "eye", "wisp", "knight", "minotaur", "kobold", "gnome"], "noel": ["fire"]},
	"orr_sea": {"seed": 5104, "grass": ["#6a8480", "#728c88", "#607a76", "#789290"], "path": "#8a9490", "water": "#2a5a6a", "flower": ["#c8e0e0", "#ffffff", "#a0c8c8", "#e0f0f0"], "fog": "#b0c0c0", "tree": "pine", "trees": 0.02, "tuft": 1, "wet": 0.58, "rock": "#8a9894", "cliff": "#7a8884", "bodies": ["eye", "wisp", "golem", "bat", "knight", "dknight", "minotaur", "gnome"], "noel": ["fire"]},
	"dream": {"seed": 4321, "grass": ["#4f9a36", "#5aa83c", "#468e30", "#62b042"], "path": "#a8885a", "water": "#3a7ad0", "flower": ["#e8d040", "#f080b0", "#ffffff", "#c070e0"], "fog": "#cfe2f0", "tree": "oak", "trees": 1.0, "tuft": 1, "wet": 0.27, "rock": "#8a857c", "cliff": "#7a756c", "bodies": ["wisp", "ghost", "eye", "slime", "imp", "gnome"], "noel": []},
}
const WLV := {"sea": 6, "plains": 6, "forest": 22, "frost": 38, "hell": 58, "divine": 78, "desert": 52, "shattered": 64, "wyrm": 88,
	"thunder": 56, "hour": 96, "verdant": 34, "ashen": 68, "battle": 82, "unwritten": 110, "drowned": 62, "hollow": 74, "worldroot": 90, "archive": 100, "dream": 105, "orr_plain": 62, "orr_court": 74, "orr_ribs": 82, "orr_sea": 92}
const WNAME := {"sea": "The Open Sea", "plains": "Grassy Plains", "forest": "Whispering Forest", "frost": "Frostreach", "hell": "The Burning Wastes", "divine": "Celestial Heights", "desert": "Sunscorch Desert", "shattered": "The Yornlands", "wyrm": "The Wyrmreach",
	"thunder": "Thunderreach", "hour": "The Shattered Hour", "verdant": "The Verdant Expanse", "ashen": "Ashenfall", "battle": "The Eternal Battlefield", "unwritten": "The Unwritten Expanse", "drowned": "The Drowned Kingdom", "hollow": "The Hollow Below", "worldroot": "The Worldroot Depths", "archive": "The Infinite Archive", "dream": "The Dreaming Lands",
	"orr_plain": "Orrin's Silence: the Footfall Plain", "orr_court": "Orrin's Silence: the Standing Court", "orr_ribs": "Orrin's Silence: the Ribfields", "orr_sea": "Orrin's Silence: the Leaning Sea"}

static var active: Wild = null
## the shore and the swimmer's numbers (data/water.json), read once on the main thread when the class loads,
## before any worker thread builds a chunk
static var WT: Dictionary = _wt_read()
## the swells out on open water (data/water.json "wave"): each land's strength, each term [dir x, dir z, wave number,
## share, speed], and their clock (Wild._process; the shader reads it as the global water_time)
static var LWAVE: PackedFloat32Array = _lwave()
static var WTERMS: Array = _wterms()
static var wtime := 0.0
## tiles of chunks around the one being shaped (the shore field looks a few tiles past its own edge); shared by
## the worker threads, so behind a lock
static var _tcache := {}
static var _tc_order: Array = []
static var _tc_mtx := Mutex.new()
static var deep := false   # the player is down in a chasm (the Shattered Plains' second level)

var g
var data := {}             # chunk key -> {tiles, lh, lm, land}   (the ground's facts)
var built := {}            # chunk key -> Node3D                   (what you see)
var jobs := {}             # chunk key -> worker task id
var done_q: Array = []     # finished builds waiting for the main thread
var mtx := Mutex.new()
var epoch := 0
var old_jobs: Array = []
var bare := {}             # tiles without tufts or pebbles (keep_bare)
var repl := {}             # chunk keys rebuilt in place (gathering, regrowth)
var gate := Vector2(KX + 1.5, KZ + 22.5)
var gate_leaves: Array = []
var mats := {}
var tree_meshes := {}
var rock_mesh: Mesh
var nature_meshes := {}
## the art pack's nature (scripts/world_art.gd, data/land_art.json): instance key -> dressed Mesh, and per land
## index the variants each tree tile / prop may grow ([key, weight, scale, coloured]). Empty = the old boxes.
var pack_meshes := {}
var tree_vars: Array = []
var prop_vars: Array = []
var land_base: Array = []      # per land index: its average old grass colour (linear), for the terrain shader
var pack_ground := false       # the land ground uses the pack's terrain shader
var tuft_k := 1.0              # share of grass tufts drawn (Quality foliage_density)
var look_tier := ""
var wall_mesh: Mesh
var ladder_mesh: Mesh
var castle: Node3D
var mini_img: Image
var mini_tex: ImageTexture
var mini_at := Vector2(-999, -999)
var mini_t := 0.0


func _init() -> void:
	N = WSIZE
	WH = 60.0
	stairs = {"cx": -999, "cz": -999}
	rooms = []


# ---------------------------------------------------------------- noise (the JS wh2/vnoise/fbm, 32-bit exact)

static func wh2(x: int, y: int, s: int) -> float:
	var h: int = (x * 374761393 + y * 668265263 + s * 1442695041) & 0xFFFFFFFF
	h = h ^ (h >> 13)
	h = (h * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return h / 4294967296.0


static func vnoise(x: float, y: float, s: int) -> float:
	var xi := floori(x); var yi := floori(y)
	var xf := x - xi; var yf := y - yi
	var u := xf * xf * (3.0 - 2.0 * xf); var v := yf * yf * (3.0 - 2.0 * yf)
	var a := wh2(xi, yi, s); var b := wh2(xi + 1, yi, s); var c := wh2(xi, yi + 1, s); var d := wh2(xi + 1, yi + 1, s)
	return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v


static func fbm(x: float, y: float, s: int) -> float:
	return vnoise(x, y, s) * 0.55 + vnoise(x * 2.1, y * 2.1, s + 7) * 0.3 + vnoise(x * 4.3, y * 4.3, s + 13) * 0.15


# ---------------------------------------------------------------- the land

## which land a 4×4 block is in (the borders wander, like the JS)
static func land_of_block(bi: int, bj: int) -> int:
	var x := bi * GB + 2.0; var z := bj * GB + 2.0
	var wx := x + (fbm(x / 300.0, z / 300.0, 71) - 0.5) * 180.0
	var wz := z + (fbm(x / 300.0, z / 300.0, 73) - 0.5) * 180.0
	var rx := floori((wx - LOFS) / WB); var rz := floori((wz - LOFS) / WB)
	# Orrin's Silence: two land-squares east of the Desert and the Shattered Plains
	if wx >= ORR_X0 and wz >= ORR_Z0 and wx < ORR_X0 + ORR_S and wz < ORR_Z0 + ORR_S:
		var u := (wx - ORR_X0) / ORR_S + (fbm(wx / 260.0, wz / 260.0, 81) - 0.5) * 0.05
		var w := (wz - ORR_Z0) / ORR_S + (fbm(wx / 260.0, wz / 260.0, 83) - 0.5) * 0.05
		return 23 if u > 0.755 else (20 if u < 0.34 else (21 if w < 0.62 else 22))
	if rx < 0 or rz < 0 or rx > 3 or rz > 3: return 0
	var v: int = LGRID[rz][rx]
	if v != 0: return v
	# the new lands take half of each uncharted sea block; the south-west keeps its open sea (RLSPLIT)
	var sp = SPLIT.get(rz * 4 + rx)
	if sp == null: return 0
	var fx := (wx - LOFS - rx * WB) / WB + (fbm(wx / 200.0, wz / 200.0, 77) - 0.5) * 0.12
	var k: int = sp[0] if fx < 0.5 else sp[1]
	if k == 0: return 0
	if k == 15 and fx < 0.62 and fbm(wx / 90.0, wz / 90.0, 79) > 0.5 + (fx - 0.5) * 3.0: return 0   # a ragged coast
	return k


static func land_at(x: float, z: float) -> String:
	return LANDK[land_of_block(floori(x) >> 2, floori(z) >> 2)]


## how strong monsters are here: the land's level, rising slowly with the distance from Aldmoor
static func level_at(x: float, z: float) -> int:
	var bk := land_at(x, z)
	if bk.begins_with("orr_"): return 60 + int(clampf((x - ORR_X0) / ORR_S, 0.0, 1.0) * 44.0)
	if NEWC.has(bk):
		var c: Array = NEWC[bk]
		var cx = LOFS + (c[0] + 0.25 + c[2] * 0.5) * WB; var cz = LOFS + (c[1] + 0.5) * WB
		return WLV[bk] + int(minf(1.0, Vector2(x - cx, z - cz).length() / 1100.0) * 14.0)
	return StartArea.level(bk, x, z, WLV[bk] + mini(15, int(Vector2(x - WC, z - WC).length() / 150.0)))   # gentle near Aldmoor


## raw height at a lattice point: rolling hills (hillN) and ridged mountains, flattened by water, the road and Aldmoor
static func lat_raw(ix: int, iz: int, near: Array = Realms.spots) -> Vector2:
	var x := float(ix * LAT); var z := float(iz * LAT)
	var bi := (ix * LAT) >> 2; var bj := (iz * LAT) >> 2
	var li := land_of_block(bi, bj)
	if li == 0: return Vector2.ZERO
	if li == 7: return Vector2.ZERO   # the Shattered Plains are flat plateaus cut by chasms
	var B: Dictionary = WBIO[LANDK[li]]
	var w := fbm(bi / 22.0, bj / 22.0, B.seed)
	var shore: float = 1.0 if B.wet < 0.0 else clamp((w - B.wet) * 9.0, 0.0, 1.0)
	# hills (port of hillN with a soft mask)
	var n := 0.45 * sin(x * 0.071 + 1.3) * sin(z * 0.063 + 0.7) + 0.3 * sin((x * 0.8 + z * 0.6) * 0.093 + 2.1) + 0.2 * sin((-x * 0.5 + z * 0.87) * 0.121 + 0.4) * sin((x * 0.9 + z * 0.3) * 0.104) + 0.1 * sin(x * 0.19 + z * 0.05) * sin(z * 0.17 - x * 0.04)
	var R := 0.45 + 0.55 * (0.5 + 0.5 * sin(x * 0.0097 + 0.3) * sin(z * 0.0083 + 1.1))
	var hh: float = clamp(n * 0.72 + 0.5, 0.0, 1.0)
	var mask := smoothstep(0.42, 0.62, fbm(x / 160.0, z / 160.0, 91))
	var hill := 7.5 * R * hh * sqrt(hh) * mask
	# mountains: ridges of a slow noise, only in some regions
	var rn := fbm(x / 110.0, z / 110.0, 1234)
	var ridge: float = 1.0 - abs(2.0 * rn - 1.0)
	var mt := smoothstep(0.8, 0.97, ridge) * smoothstep(0.5, 0.62, fbm(x / 420.0, z / 420.0, 1241)) * 16.0
	# keep Aldmoor and its road flat
	var dk := Vector2(x - (KX + 40), z - (KZ + 40)).length()
	var safe: float = min(smoothstep(60.0, 110.0, dk), Realms.flat(x, z, ix, iz, near))
	return Vector2(hill * shore * safe, mt * shore * safe)


# ---------------------------------------------------------------- the Shattered Plains' chasms (port of spCell/spF)

static func sp_cell(gx: int, gz: int) -> Array:
	return [gx, gz, (gx + 0.2 + wh2(gx, gz, 911) * 0.6) * SPCB, (gz + 0.2 + wh2(gx, gz, 912) * 0.6) * SPCB]


## a 4×4 block of the Shattered Plains: plateau (0), chasm (1) or bridge (2). Plateaus are the cells of a jittered
## grid, chasms run along their borders, and most neighbouring plateaus are joined by a bridge
static func sp_f(bi: int, bj: int) -> int:
	var cx := floori(bi / float(SPCB)); var cz := floori(bj / float(SPCB))
	var x := bi + 0.5; var z := bj + 0.5
	var d1 := 1e9; var d2 := 1e9; var A: Array = []; var Bc: Array = []
	for oz in range(-1, 2):
		for ox in range(-1, 2):
			var c := sp_cell(cx + ox, cz + oz)
			var d := Vector2(x - c[2], z - c[3]).length()
			if d < d1: d2 = d1; Bc = A; d1 = d; A = c
			elif d < d2: d2 = d; Bc = c
	if wh2(A[0], A[1], 913) < 0.06: return 1
	var ab: float = max(0.001, Vector2(Bc[2] - A[2], Bc[3] - A[3]).length())
	var e := (d2 * d2 - d1 * d1) / (2.0 * ab)
	var ka: int = A[0] * 1013 + A[1]; var kb: int = Bc[0] * 1013 + Bc[1]
	var lo := mini(ka, kb); var hi := maxi(ka, kb)
	var w := 0.8 + wh2(lo, hi, 914) * 0.85
	if e > w: return 0
	if wh2(Bc[0], Bc[1], 913) < 0.06 or wh2(lo, hi, 915) > 0.82: return 1
	var vx: float = Bc[2] - A[2]; var vz: float = Bc[3] - A[3]
	var t: float = clamp(((x - A[2]) * vx + (z - A[3]) * vz) / (ab * ab), 0.0, 1.0)
	var px: float = A[2] + vx * t; var pz: float = A[3] + vz * t
	return 2 if Vector2(x - px, z - pz).length() < 0.72 else 1


## a ladder down into the chasm here? (port of ladderAt) Returns the direction toward the plateau, or Vector2i.ZERO
func ladder_at(x: int, z: int) -> Vector2i:
	if tile(x, z) != T_CHASM: return Vector2i.ZERO
	var h := ((x * 73856093) ^ (z * 19349663)) & 0xFFFFFFFF
	if h % 17 != 0: return Vector2i.ZERO
	for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		var t1 := tile(x + d.x, z + d.y); var t2 := tile(x + d.x * 2, z + d.y * 2)
		if t1 != T_CHASM and t1 != T_BRIDGE and not t1 in SOLID and not t2 in SOLID and t2 != T_CHASM: return d
	return Vector2i.ZERO


# ---------------------------------------------------------------- chunk facts

static func chunk_key(ci: int, cj: int) -> int: return ci * 100000 + cj


## the facts of one chunk: its tiles, its height lattice and its lands. Pure, so worker threads can make it.
static func gen_data(ci: int, cj: int) -> Dictionary:
	Realms.ensure()
	var x0 := ci * CH; var z0 := cj * CH
	var LN := CH / LAT + 1
	var lh := PackedFloat32Array(); lh.resize(LN * LN)
	var lm := PackedFloat32Array(); lm.resize(LN * LN)
	for j in LN:
		for i in LN:
			var v := lat_raw(x0 / LAT + i, z0 / LAT + j)
			lh[j * LN + i] = v.x + v.y; lm[j * LN + i] = v.y
	var tiles := PackedByteArray(); tiles.resize(CH * CH)
	var land := PackedByteArray(); land.resize((CH / GB) * (CH / GB))
	var NBc := CH / GB
	for bj in NBc:
		for bi in NBc:
			var BI := x0 / GB + bi; var BJ := z0 / GB + bj
			var li := land_of_block(BI, BJ)
			land[bj * NBc + bi] = li
			var fill := func(v: int) -> void:
				for z in GB:
					for x in GB: tiles[(bj * GB + z) * CH + bi * GB + x] = v
			if li == 0: fill.call(T_WATER); continue
			if li == 7:
				var sf := sp_f(BI, BJ)
				if sf == 1: fill.call(T_CHASM); continue
				if sf == 2: fill.call(T_BRIDGE); continue
			var B: Dictionary = WBIO[LANDK[li]]
			var sd: int = B.seed
			var w := fbm(BI / 22.0, BJ / 22.0, sd)
			var lava: bool = B.get("lava", false)
			if w < B.wet and not (lava and Realms.dry.has(Realms.ckey(BI, BJ))): fill.call(T_LAVA if lava else T_WATER); continue
			fill.call(T_GRASS)
			var t := fbm(BI / 11.0 + 40.0, BJ / 11.0, sd + 1); var r := fbm(BI / 15.0, BJ / 15.0 + 70.0, sd + 2); var f := vnoise(BI / 6.0, BJ / 6.0, sd + 3)
			if f > 0.74:
				for q in 6:
					var fx := int(wh2(BI * 7 + q, BJ, sd + 9) * GB); var fz := int(wh2(BI, BJ * 7 + q, sd + 9) * GB)
					tiles[(bj * GB + fz) * CH + bi * GB + fx] = T_FLOWER
			var td: float = min(0.95, (0.04 if t < 0.5 else min(0.95, (t - 0.5) * 3.2)) * B.trees + (0.06 if B.trees > 1.0 else 0.0))
			var nt := 0
			if wh2(BI, BJ, sd + 5) < td: nt = 3 if td > 0.7 else (2 if td > 0.4 else 1)
			for q in nt:
				var tx := int(wh2(BI * 3 + q, BJ, sd + 11) * GB); var tz := int(wh2(BI, BJ * 3 + q, sd + 12) * GB)
				tiles[(bj * GB + tz) * CH + bi * GB + tx] = T_TREE
			if wh2(BI, BJ, sd + 6) < (0.45 if r > 0.66 else 0.012):
				var rx := int(wh2(BI, BJ, sd + 14) * GB); var rz := int(wh2(BI, BJ, sd + 15) * GB)
				tiles[(bj * GB + rz) * CH + bi * GB + rx] = T_ROCK
				if r > 0.74 and rx + 1 < GB: tiles[(bj * GB + rz) * CH + bi * GB + rx + 1] = T_ROCK
	# mountains are solid where they rise high; then the road and Aldmoor's walls
	for z in CH:
		for x in CH:
			var wx := x0 + x; var wz := z0 + z
			var i := z * CH + x
			if tiles[i] != T_WATER and tiles[i] != T_LAVA and _lat_at(lm, LN, x + 0.5, z + 0.5) > 3.2: tiles[i] = T_CLIFF
	# the kingdoms, their dungeons and the roads
	Realms.stamp(ci, cj, tiles)
	for z in CH:
		for x in CH:
			var wx := x0 + x; var wz := z0 + z
			var i := z * CH + x
			if wx >= KX and wx < KX + 80 and wz >= KZ and wz < KZ + 80:
				var lx := wx - KX; var lz := wz - KZ
				tiles[i] = T_KOPEN if (lx <= 2 and lz >= 21 and lz <= 23) else T_KING
			if wx < 4 or wz < 4 or wx >= WSIZE - 4 or wz >= WSIZE - 4: tiles[i] = T_CLIFF
	Transport.clear_track(ci, cj, tiles)
	# felled trees and broken rocks stay gone until they grow back (Part 44: scripts/base.gd)
	var HV: Dictionary = Base.harv
	for hk in HV:
		var hx: int = hk % WSIZE; var hz: int = hk / WSIZE
		if hx >= x0 and hx < x0 + CH and hz >= z0 and hz < z0 + CH: tiles[(hz - z0) * CH + hx - x0] = T_GRASS
	return {"tiles": tiles, "lh": lh, "lm": lm, "land": land, "ci": ci, "cj": cj}


## is the tile at (x, z) part of a chasm? (for the edges of a chunk: asked of the next one's tiles, because a stronghold's
## ground or a capital's fills chasms the noise knows nothing of)
static func _pit_guess(x: int, z: int) -> int:
	if land_of_block(x >> 2, z >> 2) != 7: return 0
	var t: int = _tiles_of(x / CH, z / CH).tiles[(z % CH) * CH + x % CH]
	return t if t == T_CHASM or t == T_BRIDGE else 0


static func _lat_at(L: PackedFloat32Array, LN: int, lx: float, lz: float) -> float:
	var fx := lx / LAT; var fz := lz / LAT
	var ix := clampi(floori(fx), 0, LN - 2); var iz := clampi(floori(fz), 0, LN - 2)
	var tx := fx - ix; var tz := fz - iz
	var a := L[iz * LN + ix]; var b := L[iz * LN + ix + 1]; var c := L[(iz + 1) * LN + ix]; var d := L[(iz + 1) * LN + ix + 1]
	return lerp(lerp(a, b, tx), lerp(c, d, tx), tz)


# ---------------------------------------------------------------- shores: sloped banks, lake beds and the wet band

static func _wt_read() -> Dictionary:
	var f := FileAccess.open("res://data/water.json", FileAccess.READ)
	var j = JSON.parse_string(f.get_as_text()) if f != null else null
	return j if j is Dictionary else {"_": 0}


## a number from data/water.json
static func wt(k: String, d := 0.0) -> float:
	return float(WT.get(k, d))


## a number from data/water.json's "wave" or "look" block
static func wt2(block: String, k: String, d := 0.0) -> float:
	var B = WT.get(block)
	return float(B.get(k, d)) if B is Dictionary else d


static func _lwave() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(LANDK.size())
	var W = WT.get("wave", {})
	var L = W.get("lands", {}) if W is Dictionary else {}
	for i in LANDK.size(): out[i] = float(L.get(LANDK[i], 0.0)) if L is Dictionary else 0.0
	return out


## each swell term: direction, wave number, share of the height and a speed rounded so the clock can wrap at "period"
static func _wterms() -> Array:
	var out: Array = []
	var W = WT.get("wave", {})
	if not W is Dictionary: return out
	var per: float = float(W.get("period", 240.0))
	for tm in W.get("terms", []):
		var dv := Vector2(float(tm[0]), float(tm[1])).normalized()
		var kk: float = TAU / maxf(0.1, float(tm[2]))
		var w: float = TAU * maxf(1.0, roundf(per * 0.75 * sqrt(9.8 * kk) / TAU)) / per
		out.append([dv.x, dv.y, kk, float(tm[3]), w])
	return out


## the swell's height sum (the first n terms, before amp and the open-water factor), as the water shader works it out
static func wave_sum(x: float, z: float, n := 2) -> float:
	var h := 0.0
	for i in mini(n, WTERMS.size()):
		var T: Array = WTERMS[i]
		h += float(T[3]) * sin(float(T[2]) * (float(T[0]) * x + float(T[1]) * z) - float(T[4]) * wtime)
	return h


## a chunk's tiles and lands for the shore field (its neighbours' too); made once and kept for a while
static func _tiles_of(ci: int, cj: int) -> Dictionary:
	var k := chunk_key(ci, cj)
	# on the main thread (height() shaping a chunk lazily) take a neighbour already in data instead of making it
	# again (only the main thread touches data; its tiles are gen_data's, never edited after)
	if active != null and OS.get_thread_caller_id() == OS.get_main_thread_id():
		var A = active.data.get(k)
		if A != null: return A
	_tc_mtx.lock()
	var D = _tcache.get(k)
	_tc_mtx.unlock()
	if D != null: return D
	var G := gen_data(ci, cj)
	D = {"tiles": G.tiles, "land": G.land}
	_tc_mtx.lock()
	if not _tcache.has(k):
		_tcache[k] = D; _tc_order.append(k)
		if _tc_order.size() > 400: _tcache.erase(_tc_order.pop_front())
	_tc_mtx.unlock()
	return D


## is a T_BRIDGE tile of this land a road bridge over a lake (water under it), not a chasm's or lava's?
static func _lake_bridge(li: int) -> bool:
	return li == 0 or (li != 7 and not WBIO[LANDK[li]].get("lava", false))


## what the shore field makes of a tile: 0 water, 1 natural ground (its banks slope down to the water),
## 2 something that keeps its height (cliffs, walls, plazas, houses, lava...), 3 a road bridge over a lake
## (water under it for the depth, but the road keeps its height where it meets the deck)
static func _wclass(t: int, li: int) -> int:
	if t == T_WATER: return 0
	if t == T_BRIDGE: return 3 if _lake_bridge(li) else 2
	if t == T_GRASS or t == T_FLOWER or t == T_TREE or t == T_ROCK or t == T_PATH: return 1
	return 2


## the shore field of one chunk (pure: worker threads call it, and height() lazily on the main thread):
##   wd  signed distance in tiles from the waterline at each corner (+ into the water, - onto the land)
##   gh  the ground's corner heights (banks slope down to the water's edge; walls, cliffs, plazas keep theirs)
##   bh  the lake or sea bed under each corner (deeper going out, the sea deeper than lakes)
##   dk  a lake bridge's deck heights, wc the tile classes one tile round the chunk (for the skirts)
static func _shape(D: Dictionary) -> void:
	if D.has("gh"): return
	var ci: int = D.ci; var cj: int = D.cj
	var P := int(wt("pad", 8.0))
	var W := CH + 2 * P
	var cls := PackedByteArray(); cls.resize(W * W)
	var sea := PackedByteArray(); sea.resize(W * W)
	var lw := PackedFloat32Array(); lw.resize(W * W)
	var road := PackedByteArray(); road.resize(W * W)
	var near := {}
	for j in W:
		for i in W:
			var gx := ci * CH - P + i; var gz := cj * CH - P + j
			var c := T_CLIFF; var li := 1
			if gx >= 0 and gz >= 0 and gx < WSIZE and gz < WSIZE:
				var ni := gx / CH; var nj := gz / CH
				var ND
				if ni == ci and nj == cj: ND = D
				else:
					var nk := chunk_key(ni, nj)
					ND = near.get(nk)
					if ND == null: ND = _tiles_of(ni, nj); near[nk] = ND
				var lx := gx - ni * CH; var lz := gz - nj * CH
				c = ND.tiles[lz * CH + lx]; li = ND.land[(lz / GB) * (CH / GB) + lx / GB]
			cls[j * W + i] = _wclass(c, li)
			road[j * W + i] = 1 if c == T_PATH or c == T_KOPEN or c == T_BRIDGE or _trodden(c, gx, gz) else 0
			sea[j * W + i] = 1 if li == 0 else 0
			lw[j * W + i] = LWAVE[li] if li < LWAVE.size() else 0.0
	# how much road touches each corner, the next chunks' tiles counted too (a road used to be cut off square at a border)
	var pm := PackedFloat32Array(); pm.resize((CH + 1) * (CH + 1))
	for j in CH + 1:
		for i in CH + 1:
			var q0 := (j + P) * W + i + P
			pm[j * (CH + 1) + i] = minf(1.0, float(road[q0] + road[q0 - 1] + road[q0 - W] + road[q0 - W - 1]) * 0.5)
	D.pm = pm
	# the waterline: corners with water on one side and ground on the other; then a two-pass chamfer distance
	var C := W + 1
	var dist := PackedFloat32Array(); dist.resize(C * C)
	var kind := PackedByteArray(); kind.resize(C * C)   # 0 land, 1 seam, 2 water
	var BIG := 1e6
	for j in C:
		for i in C:
			var nw := 0; var nn := 0
			for q in 4:
				var tx := i - 1 + (q & 1); var tz := j - 1 + (q >> 1)
				if tx < 0 or tz < 0 or tx >= W or tz >= W: continue
				var cc := cls[tz * W + tx]
				if cc == 0 or cc == 3: nw += 1
				else: nn += 1
			var kd := 1 if nw > 0 and nn > 0 else (2 if nw > 0 else 0)
			kind[j * C + i] = kd
			dist[j * C + i] = 0.0 if kd == 1 else BIG
	var S2 := 1.41421356
	for j in C:
		for i in C:
			var k := j * C + i
			var v := dist[k]
			if i > 0: v = minf(v, dist[k - 1] + 1.0)
			if j > 0:
				v = minf(v, dist[k - C] + 1.0)
				if i > 0: v = minf(v, dist[k - C - 1] + S2)
				if i < C - 1: v = minf(v, dist[k - C + 1] + S2)
			dist[k] = v
	for j in range(C - 1, -1, -1):
		for i in range(C - 1, -1, -1):
			var k := j * C + i
			var v := dist[k]
			if i < C - 1: v = minf(v, dist[k + 1] + 1.0)
			if j < C - 1:
				v = minf(v, dist[k + C] + 1.0)
				if i < C - 1: v = minf(v, dist[k + C + 1] + S2)
				if i > 0: v = minf(v, dist[k + C - 1] + S2)
			dist[k] = v
	# the chunk's own corners
	var LN := CH / LAT + 1
	var WY := wt("surface_y", -0.08); var lip := wt("lip", 0.03)
	var lake := wt("lake_depth", 1.3); var deep_sea := wt("sea_depth", 2.6); var slope := wt("bed_slope", 0.32); var sea_sl := wt("sea_slope", 0.45)
	var bank_w := wt("bank_w", 3.0); var bank_s := wt("bank_slope", 1.5); var deck := wt("deck_lift", 0.12)
	var N1 := CH + 1
	var wd := PackedFloat32Array(); wd.resize(N1 * N1)
	var gh := PackedFloat32Array(); gh.resize(N1 * N1)
	var bh := PackedFloat32Array(); bh.resize(N1 * N1)
	var dk := PackedFloat32Array(); dk.resize(N1 * N1)
	var wk := PackedFloat32Array(); wk.resize(N1 * N1)
	var in0 := wt2("wave", "in0", 2.0); var in1 := wt2("wave", "in1", 7.0)
	for j in N1:
		for i in N1:
			var wi := i + P; var wj := j + P
			var ck := wj * C + wi
			var d := minf(dist[ck], float(P))
			if kind[ck] == 0: d = -d
			elif kind[ck] == 1: d = 0.0
			var keep := false; var sk := false; var lwv := 0.0
			for q in 4:
				var tk := (wj - 1 + (q >> 1)) * W + wi - 1 + (q & 1)
				if cls[tk] >= 2: keep = true
				if sea[tk] == 1: sk = true
				lwv = maxf(lwv, lw[tk])
			var h := _lat_at(D.lh, LN, i, j)
			var md := deep_sea if sk else lake
			var b := WY + lip - md * (1.0 - exp(-maxf(d, 0.0) * (sea_sl if sk else slope) / md))
			var k := j * N1 + i
			wd[k] = d; bh[k] = b; dk[k] = maxf(h, WY + deck)
			wk[k] = smoothstep(in0, in1, d) * lwv if d > 0.0 else 0.0   # the swell: none at the shore, full well out
			if keep: gh[k] = h   # cliffs, walls, plazas, houses and bridge heads keep their height (a skirt meets the water)
			elif d >= 0.0: gh[k] = b   # the waterline: ground and bed share the corner exactly
			else:
				var bw := clampf(h / bank_s, bank_w, float(P))
				gh[k] = lerpf(WY + lip, h, smoothstep(0.0, bw, -d))
	# tile classes one tile round the chunk, for the skirts at the edges
	var wc := PackedByteArray(); wc.resize((CH + 2) * (CH + 2))
	for j in CH + 2:
		for i in CH + 2: wc[j * (CH + 2) + i] = cls[(j + P - 1) * W + i + P - 1]
	D.wd = wd; D.bh = bh; D.dk = dk; D.wc = wc; D.wk = wk
	D.gh = gh   # last: its presence says the field is ready


## bilinear lookup in a chunk's corner array ((CH+1)², local tile coordinates)
static func _corner_at(A: PackedFloat32Array, lx: float, lz: float) -> float:
	var N1 := CH + 1
	var ix := clampi(floori(lx), 0, CH - 1); var iz := clampi(floori(lz), 0, CH - 1)
	var tx := clampf(lx - ix, 0.0, 1.0); var tz := clampf(lz - iz, 0.0, 1.0)
	var a := A[iz * N1 + ix]; var b := A[iz * N1 + ix + 1]; var c := A[(iz + 1) * N1 + ix]; var d := A[(iz + 1) * N1 + ix + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


## a smooth normal at a corner from a corner height array
static func _corner_n(A: PackedFloat32Array, cx: int, cz: int) -> Vector3:
	var N1 := CH + 1
	var xa: int = maxi(cx - 1, 0); var xb: int = mini(cx + 1, CH); var za: int = maxi(cz - 1, 0); var zb: int = mini(cz + 1, CH)
	return Vector3((A[cz * N1 + xa] - A[cz * N1 + xb]) / float(xb - xa), 1.0, (A[za * N1 + cx] - A[zb * N1 + cx]) / float(zb - za)).normalized()


func get_data(ci: int, cj: int) -> Dictionary:
	var k := chunk_key(ci, cj)
	var D = data.get(k)
	if D == null:
		D = gen_data(ci, cj); data[k] = D
	return D


var ground_q: Array = []   # [key, chunk data, epoch] made for has_ground, waiting to join `data` (stream)
var ground_jobs := {}      # chunk key -> its worker task
## is the land from (x0, z0) to (x1, z1) known? What isn't is made on a worker thread and known a moment later; tile() and
## is_wall() would make it here and now, up to 70 ms a chunk, which was felt as a stutter all the way across country.
## Two at a time: what you see (stream) comes first.
func has_ground(x0: float, z0: float, x1: float, z1: float, most := 2) -> bool:
	var ok := true
	for cj in range(maxi(0, floori(z0) / CH), mini(WSIZE - 1, floori(z1)) / CH + 1):
		for ci in range(maxi(0, floori(x0) / CH), mini(WSIZE - 1, floori(x1)) / CH + 1):
			var k := chunk_key(ci, cj)
			if data.has(k): continue
			ok = false
			if not jobs.has(k) and not ground_jobs.has(k) and ground_jobs.size() < most: ground_jobs[k] = WorkerThreadPool.add_task(_ground_job.bind(ci, cj, epoch))
	return ok


func _ground_job(ci: int, cj: int, ep: int) -> void:
	var D := gen_data(ci, cj); _shape(D)
	mtx.lock(); ground_q.append([chunk_key(ci, cj), D, ep]); mtx.unlock()


func tile(x: int, z: int) -> int:
	if x < 0 or z < 0 or x >= WSIZE or z >= WSIZE: return T_CLIFF
	var D := get_data(x / CH, z / CH)
	return D.tiles[(z % CH) * CH + (x % CH)]


## the ground's height under a point (0 if its chunk isn't known yet)
func height(x: float, z: float, rim := false) -> float:
	var ci := floori(x) / CH; var cj := floori(z) / CH
	var D = data.get(chunk_key(ci, cj))
	if D == null: return 0.0
	var lx := clampi(floori(x) - ci * CH, 0, CH - 1); var lz := clampi(floori(z) - cj * CH, 0, CH - 1)
	var t: int = D.tiles[lz * CH + lx]
	if not rim and (t == T_CHASM or (deep and t == T_BRIDGE)): return -CD
	if t == T_WATER: return wt("surface_y", -0.08)   # the water's surface: boats, fish, sea monsters and swimmers ride it
	_shape(D)
	if t == T_BRIDGE and _lake_bridge(D.land[(lz / GB) * (CH / GB) + lx / GB]): return _corner_at(D.dk, x - ci * CH, z - cj * CH)
	return _corner_at(D.gh, x - ci * CH, z - cj * CH)


static func gy(x: float, z: float) -> float:
	return active.height(x, z) if active != null else 0.0


## the same, but a chasm of the Yornlands counts as level with its rim: for what goes straight across one (the Old Line, on its trestle)
static func rim(x: float, z: float) -> float:
	return active.height(x, z, true) if active != null else 0.0


## how deep the water is over the bed here (0 off the water; can be a hair below 0 right at the waterline)
func water_depth(x: float, z: float) -> float:
	var ci := floori(x) / CH; var cj := floori(z) / CH
	var D = data.get(chunk_key(ci, cj))
	if D == null: D = get_data(ci, cj)
	if D.tiles[clampi(floori(z) - cj * CH, 0, CH - 1) * CH + clampi(floori(x) - ci * CH, 0, CH - 1)] != T_WATER: return 0.0
	_shape(D)
	return wt("surface_y", -0.08) - _corner_at(D.bh, x - ci * CH, z - cj * CH)


## where your feet are while you wade: on the bed, but never more than swim_sink under the surface
func foot_y(x: float, z: float) -> float:
	if not in_water(x, z): return height(x, z)
	return wt("surface_y", -0.08) - minf(water_depth(x, z), wt("swim_sink", 0.35))


## the lake or sea bed under a point (the ground off the water)
func bed_y(x: float, z: float) -> float:
	if not in_water(x, z): return height(x, z)
	return wt("surface_y", -0.08) - water_depth(x, z)


## how wet the ground is here: 1 at and under the waterline, fading to 0 wet_w tiles up the bank
func wet_at(x: float, z: float) -> float:
	var ci := floori(x) / CH; var cj := floori(z) / CH
	var D = data.get(chunk_key(ci, cj))
	if D == null: return 0.0
	_shape(D)
	return clampf(1.0 + _corner_at(D.wd, x - ci * CH, z - cj * CH) / wt("wet_w", 2.5), 0.0, 1.0)


## the swell's height over the still surface here (what the water shader draws; 0 near shores, on Low, off the water)
func wave_at(x: float, z: float) -> float:
	if look_tier == "low" or WTERMS.is_empty(): return 0.0
	var ci := floori(x) / CH; var cj := floori(z) / CH
	var D = data.get(chunk_key(ci, cj))
	if D == null: return 0.0
	if D.tiles[clampi(floori(z) - cj * CH, 0, CH - 1) * CH + clampi(floori(x) - ci * CH, 0, CH - 1)] != T_WATER: return 0.0
	_shape(D)
	var f := _corner_at(D.wk, x - ci * CH, z - cj * CH)
	if f <= 0.0: return 0.0
	return wt2("wave", "amp", 0.08) * f * wave_sum(x, z, 2)


static func wave_y(x: float, z: float) -> float:
	return active.wave_at(x, z) if active != null else 0.0


static func depth(x: float, z: float) -> float:
	return active.water_depth(x, z) if active != null else 0.0


static func foot(x: float, z: float) -> float:
	return active.foot_y(x, z) if active != null else 0.0


static func bed(x: float, z: float) -> float:
	return active.bed_y(x, z) if active != null else BED


# ---------------------------------------------------------------- collision (the Dungeon interface, on the endless grid)

func tile_wall(i: int, j: int) -> bool:
	if not Base.solid.is_empty() and not deep and Base.solid.has(j * WSIZE + i): return true   # your base's walls (Part 44)
	var t := tile(i, j)
	if deep: return t != T_CHASM and t != T_BRIDGE
	return t in SOLID or t == T_CHASM


## thin walls and furniture stamped in the wild (Interiors.stamp_wild, laid out once with the world)
func thin_at(i: int, j: int) -> PackedFloat32Array:
	if deep or Interiors.wild.is_empty(): return NO_BOXES
	return Interiors.wild.get(j * WSIZE + i, NO_BOXES)


func has_thin() -> bool:
	return not deep and not Interiors.wild.is_empty()


func ceil_at(x: float, z: float) -> float:
	return Interiors.ceil_wild(x, z)


func wall_raw(x: int, z: int) -> bool:
	return tile_wall(x, z)


func in_water(x: float, z: float) -> bool:
	return tile(floori(x), floori(z)) == T_WATER


# ---------------------------------------------------------------- what you see

func _mat_vc() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	return m


func setup_look() -> void:
	if not mats.is_empty() and look_tier != WorldArt.tier():
		mats = {}; tree_meshes = {}; nature_meshes = {}   # the quality changed: dress the world again
	if mats.is_empty():
		look_tier = WorldArt.tier()
		_setup_pack()
		mats.ground = Art.surface_vc("lawnd", 0.3, 1.15)   # the original's Blender ground over each land's colours
		mats.deck = Art.surface_vc("door", 0.5, 2.4)
		mats.trees = _mat_vc()
		var wsh := Shader.new()
		wsh.code = """shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform vec4 c1 : source_color = vec4(0.23, 0.48, 0.82, 1.0);
uniform bool lava = false;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float w = sin(wp.x * 1.7 + TIME * 1.3) * sin(wp.z * 1.3 - TIME * 1.1) * 0.5 + 0.5;
	float s = smoothstep(0.82, 0.98, sin(wp.x * 0.9 + wp.z * 1.4 + TIME * 2.0) * 0.5 + 0.5);
	vec3 col = c1.rgb * (0.82 + 0.25 * w) + vec3(s * 0.06);
	ALBEDO = col;
	ROUGHNESS = lava ? 0.9 : 0.15;
	METALLIC = 0.0;
	if (lava) { EMISSION = col * (0.9 + 0.4 * w); }
}"""
		if not mats.has("water"): mats.water = ShaderMaterial.new(); mats.water.shader = wsh
		mats.lava = ShaderMaterial.new(); mats.lava.shader = wsh
		mats.lava.set_shader_parameter("lava", true); mats.lava.set_shader_parameter("c1", Color("#ff6a20"))
		for k in ["oak", "bigoak", "pine", "dead", "crystal", "cactus"]: tree_meshes[k] = _tree_mesh(k)
		rock_mesh = _rock_mesh()
		nature_meshes = _nature_meshes()
		var bm := BoxMesh.new(); bm.size = Vector3.ONE
		var st2 := SurfaceTool.new(); st2.create_from(bm, 0)
		wall_mesh = st2.commit()
		var st3 := SurfaceTool.new(); st3.begin(Mesh.PRIMITIVE_TRIANGLES)
		for sx in [-0.3, 0.3]: _box(st3, Vector3(0.08, CD + 0.4, 0.08), Vector3(sx, 0, 0), Color.WHITE)
		for r in int(CD * 2.5): _box(st3, Vector3(0.6, 0.06, 0.06), Vector3(0, -CD / 2.0 + 0.2 + r * 0.4, 0), Color(0.85, 0.85, 0.85))
		st3.generate_normals(); ladder_mesh = st3.commit()
		mats.walls = Art.surface_vc("castle", 0.4, 1.25)


## the art pack's trees, bushes, rocks, pebbles, logs and grass for every land, and its ground and water
## (scripts/world_art.gd). Anything that fails to load keeps the old look.
func _setup_pack() -> void:
	pack_meshes = {}
	var tv: Array = []; var pv: Array = []; var lb: Array = []
	for li in LANDK.size():
		var id: String = LANDK[li]
		var B: Dictionary = WBIO.get(id if id != "sea" else "plains", WBIO.plains)
		var LA := WorldArt.land(id)
		var leaves: String = str(LA.get("leaves", "summer"))
		tv.append(_pack_vars(WorldArt.variants(str(LA.get("trees", B.get("tree", "oak"))), leaves), leaves, true))
		var P := {}
		for k in ["bush", "rock", "peb", "log", "tuft"]: P[k] = _pack_vars(WorldArt.variants(k, leaves, true), leaves)
		pv.append(P)
		var c := Color(0, 0, 0)
		for gc in B.grass: c += Color(gc).srgb_to_linear()
		lb.append(c / float(B.grass.size()))
	tree_vars = tv; prop_vars = pv; land_base = lb
	tuft_k = float(Quality.p("foliage_density")) if Engine.get_main_loop().root.has_node("Quality") else 1.0
	pack_ground = WorldArt.terrain("plains", lb[1]) != null
	var wm := WorldArt.water()
	if wm != null: mats.water = wm


func _pack_vars(vs: Array, leaves: String, tree := false) -> Array:
	var out: Array = []
	for v in vs:
		var key := "p|%s|%s" % [v[0], leaves]
		pack_meshes[key] = _near_faded(WorldArt.model(v[0], leaves)) if tree else WorldArt.model(v[0], leaves)
		out.append([key, v[1], v[2], WorldArt.coloured(v[0])])
	return out


## a tree whose leaves thin out near the camera (P2#6: canopies hang at eye height, higher on a horse, and filled the
## first-person view); its own copy of the leaf material, since grass tufts share the pack's
var _faded := {}
func _near_faded(m: Mesh) -> Mesh:
	if m == null: return null
	var o: ArrayMesh = m.duplicate()
	for i in o.get_surface_count():
		var sm := o.surface_get_material(i)
		if not (sm is ShaderMaterial and (sm as ShaderMaterial).get_shader_parameter("is_leaf") == true): continue
		if not _faded.has(sm):
			var fm: ShaderMaterial = sm.duplicate()
			fm.set_shader_parameter("near_fade", float(WorldArt.cfg().get("leaf_near_m", 2.4)))
			_faded[sm] = fm
		o.surface_set_material(i, _faded[sm])
	return o


## one merged tree per kind: blocky trunks and leaves with vertex colours (port of treeGeo)
const BARKC := ["5a3a20", "4a2e18", "2a1a16"]

## trunks get the original's bark, leaves its leaf surface; crystals and cacti their own
func _tree_mesh(k: String) -> Mesh:
	var raw := _tree_raw(k)
	var bark := SurfaceTool.new(); bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf := SurfaceTool.new(); leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nb := 0; var nl := 0
	for b in raw:
		if k in ["crystal", "cactus"] or b[2].to_html(false) in BARKC: _box(bark, b[0], b[1], b[2]); nb += 1
		else: _box(leaf, b[0], b[1], b[2]); nl += 1
	var mesh := ArrayMesh.new()
	if nb > 0:
		bark.generate_normals(); bark.commit(mesh)
		var key: String = {"crystal": "nature/crystal", "cactus": "nature/cactus"}.get(k, "nature/bark")
		var bm: StandardMaterial3D = Art.surface(key, Color(0.72, 0.56, 0.42), 1.2) if key == "nature/bark" else Art.surface_vc(key, 0.8, 1.2)
		mesh.surface_set_material(mesh.get_surface_count() - 1, bm)
	if nl > 0:
		leaf.generate_normals(); leaf.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Art.surface_vc("leaf", 0.9, 1.5))
	return mesh


## the boxes of a tree: [size, centre, colour]
func _tree_raw(k: String) -> Array:
	var out: Array = []
	var st := out
	var trunk := Color("#5a3a20")
	match k:
		"oak":
			_tb(st, Vector3(0.22, 1.2, 0.22), Vector3(0, 0.6, 0), trunk)
			_tb(st, Vector3(1.3, 0.9, 1.3), Vector3(0, 1.55, 0), Color("#3e8a2c"))
			_tb(st, Vector3(0.8, 0.5, 0.8), Vector3(0.1, 2.15, -0.05), Color("#4a9a34"))
		"bigoak":
			_tb(st, Vector3(0.36, 2.0, 0.36), Vector3(0, 1.0, 0), Color("#4a2e18"))
			_tb(st, Vector3(2.1, 1.3, 2.1), Vector3(0, 2.4, 0), Color("#2a6e22"))
			_tb(st, Vector3(1.4, 0.9, 1.4), Vector3(-0.2, 3.3, 0.1), Color("#34802a"))
			_tb(st, Vector3(0.8, 0.5, 0.8), Vector3(0.3, 3.9, -0.2), Color("#3e8a30"))
		"pine":
			_tb(st, Vector3(0.2, 0.9, 0.2), Vector3(0, 0.45, 0), trunk)
			for i in 4:
				var s := 1.5 - i * 0.33
				_tb(st, Vector3(s, 0.55, s), Vector3(0, 0.9 + i * 0.5, 0), Color("#2e5a46").lerp(Color("#e8f0f4"), 0.15 + i * 0.12))
		"dead":
			_tb(st, Vector3(0.2, 1.8, 0.2), Vector3(0, 0.9, 0), Color("#2a1a16"))
			_tb(st, Vector3(0.7, 0.12, 0.12), Vector3(0.3, 1.3, 0), Color("#2a1a16"))
			_tb(st, Vector3(0.12, 0.12, 0.6), Vector3(0, 1.6, -0.25), Color("#2a1a16"))
		"crystal":
			_tb(st, Vector3(0.3, 1.6, 0.3), Vector3(0, 0.8, 0), Color("#a8e8ff"))
			_tb(st, Vector3(0.2, 1.0, 0.2), Vector3(0.3, 0.5, 0.1), Color("#c8f0ff"))
			_tb(st, Vector3(0.18, 0.8, 0.18), Vector3(-0.25, 0.4, -0.15), Color("#fff0c0"))
		"cactus":
			_tb(st, Vector3(0.32, 1.6, 0.32), Vector3(0, 0.8, 0), Color("#4a8a3a"))
			_tb(st, Vector3(0.5, 0.2, 0.2), Vector3(0.3, 0.8, 0), Color("#4a8a3a"))
			_tb(st, Vector3(0.2, 0.5, 0.2), Vector3(0.5, 1.05, 0), Color("#4a8a3a"))
			_tb(st, Vector3(0.2, 0.4, 0.2), Vector3(-0.35, 1.1, 0), Color("#4a8a3a"))
	return out


static func _tb(out: Array, s: Vector3, c: Vector3, col: Color) -> void:
	out.append([s, c, col])


## grass tufts, bushes, pebbles and fallen logs (port of the JS chunk's tuft/bush/peb/log), white so each instance takes its colour
func _nature_meshes() -> Dictionary:
	var M := {}
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in [[-0.12, 0.0, 0.5, 0.15], [0.05, 0.08, 0.38, -0.2], [0.12, -0.06, 0.45, 0.3], [-0.04, -0.12, 0.3, 0.0]]:
		_box(st, Vector3(0.05, b[2], 0.05), Vector3(b[0], b[2] / 2.0, b[1]), Color.WHITE)
	st.generate_normals(); M.tuft = st.commit()
	st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0.9, 0.55, 0.8), Vector3(0, 0.28, 0), Color.WHITE)
	_box(st, Vector3(0.6, 0.4, 0.6), Vector3(0.15, 0.62, 0.05), Color(1.1, 1.1, 1.1))
	_box(st, Vector3(0.5, 0.35, 0.5), Vector3(-0.25, 0.5, -0.15), Color(0.9, 0.9, 0.9))
	st.generate_normals(); M.bush = st.commit(); M.bush.surface_set_material(0, Art.surface_vc("leaf", 1.2, 1.4))
	st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0.22, 0.1, 0.18), Vector3(0, 0.05, 0), Color.WHITE)
	_box(st, Vector3(0.14, 0.08, 0.14), Vector3(0.2, 0.04, 0.1), Color(0.85, 0.85, 0.85))
	_box(st, Vector3(0.12, 0.07, 0.1), Vector3(-0.15, 0.035, 0.12), Color(1.1, 1.1, 1.1))
	st.generate_normals(); M.peb = st.commit(); M.peb.surface_set_material(0, Art.surface_vc("rock", 1.5, 1.1))
	st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(1.3, 0.3, 0.3), Vector3(0, 0.15, 0), Color.WHITE)
	_box(st, Vector3(0.06, 0.26, 0.26), Vector3(0.66, 0.15, 0), Color(1.4, 1.3, 1.0))
	st.generate_normals(); M.log = st.commit(); M.log.surface_set_material(0, Art.surface_vc("nature/bark", 1.4, 1.5))
	st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0.16, 0.16, 0.16), Vector3.ZERO, Color.WHITE)
	st.generate_normals(); M.fleck = st.commit()
	var fm := StandardMaterial3D.new(); fm.vertex_color_use_as_albedo = true; fm.emission_enabled = true; fm.emission = Color(0.07, 0.07, 0.07); M.fleck.surface_set_material(0, fm)
	return M


func _rock_mesh() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0.9, 0.55, 0.8), Vector3(0, 0.27, 0), Color.WHITE)
	_box(st, Vector3(0.55, 0.35, 0.5), Vector3(0.15, 0.6, -0.05), Color(0.9, 0.9, 0.9))
	st.generate_normals()
	var m := st.commit()
	m.surface_set_material(0, Art.surface_vc("rock", 0.7, 1.15))
	return m


static func _box(st: SurfaceTool, s: Vector3, c: Vector3, col: Color) -> void:
	var h := s / 2.0
	var P := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var F := [[4, 5, 6, 7, 1.0], [1, 0, 3, 2, 0.9], [5, 1, 2, 6, 0.85], [0, 4, 7, 3, 0.85], [7, 6, 2, 3, 1.1], [0, 1, 5, 4, 0.6]]
	for f in F:
		var cc: Color = (col * f[4]).srgb_to_linear(); cc.a = 1.0
		st.set_color(cc)
		for idx in [f[0], f[1], f[2], f[0], f[2], f[3]]: st.add_vertex(P[idx] + c)


## build one chunk's meshes from its facts (runs on a worker thread)
func _build_job(ci: int, cj: int, ep: int) -> void:
	mtx.lock(); var no_tuft := bare; mtx.unlock()
	var D := gen_data(ci, cj)
	_shape(D)   # banks, beds and the wet band (scripts/wild.gd: the shore field)
	var x0 := ci * CH; var z0 := cj * CH
	var LN := CH / LAT + 1
	var NBc := CH / GB
	var gv := PackedVector3Array(); var gc := PackedColorArray()
	var dv := PackedVector3Array(); var dc := PackedColorArray()   # bridges: planks and beams
	var deck_c := _tone("deck"); var kerb_c := _tone("deck_kerb"); var under_c := _tone("deck_under")
	var wv := PackedVector3Array(); var lv := PackedVector3Array(); var wcl := PackedColorArray()
	var wuv := PackedVector2Array()   # the water's UV: x its depth (m), y how much swell (data/water.json "wave")
	var inst := {}
	var H: PackedFloat32Array = D.gh
	var WK: PackedFloat32Array = D.wk
	var BH: PackedFloat32Array = D.bh; var WD: PackedFloat32Array = D.wd; var DK: PackedFloat32Array = D.dk; var WC: PackedByteArray = D.wc
	var WY := wt("surface_y", -0.08); var wet_w := wt("wet_w", 2.5); var skirt_min := wt("skirt_min", 0.02)
	# the pack's ground: per land, the natural tiles with their masks (path, rock, snow) at each corner
	var TV: Array = tree_vars; var PV: Array = prop_vars
	var pg := pack_ground
	var lg := {}
	var PM := PackedFloat32Array(); var RM := PackedFloat32Array(); var SM := PackedFloat32Array()
	if pg:
		PM = D.pm; RM.resize(PM.size()); SM.resize(PM.size())
		for j in CH + 1:
			for i in CH + 1:
				RM[j * (CH + 1) + i] = clampf((_lat_at(D.lm, LN, i, j) - 1.2) / 2.5, 0.0, 1.0)
				SM[j * (CH + 1) + i] = clampf((H[j * (CH + 1) + i] - 10.0) / 2.0, 0.0, 1.0) if RM[j * (CH + 1) + i] > 0.0 and not LANDK[D.land[mini(j, CH - 1) / GB * NBc + mini(i, CH - 1) / GB]] in HOT else 0.0
	for z in CH:
		for x in CH:
			var t: int = D.tiles[z * CH + x]
			var wx := x0 + x; var wz := z0 + z
			var li: int = D.land[(z / GB) * NBc + x / GB]
			var bk: String = LANDK[li] if li > 0 else "plains"
			var B: Dictionary = WBIO[bk]
			var h := wh2(wx, wz, 77)
			var k0 := z * (CH + 1) + x
			var a := H[k0]; var b := H[k0 + 1]; var c := H[k0 + CH + 1]; var d := H[k0 + CH + 2]
			var lbr := t == T_BRIDGE and li != 7 and _lake_bridge(li)   # a road bridge over a lake: water under the deck
			if t == T_WATER or t == T_LAVA or lbr:
				var y := WY if t != T_LAVA else 0.02
				var arr := wv if t != T_LAVA else lv
				for p in [Vector3(wx, y, wz), Vector3(wx + 1, y, wz), Vector3(wx, y, wz + 1), Vector3(wx + 1, y, wz), Vector3(wx + 1, y, wz + 1), Vector3(wx, y, wz + 1)]: arr.append(p)
				if t != T_LAVA:   # each land's water colour; alpha = how near the waterline this corner is (foam), from the shore field so it runs on across chunks
					var wcol := Color(B.water).srgb_to_linear()
					for ci3: int in [0, 1, 2, 1, 3, 2]:
						var kq: int = k0 + (ci3 & 1) + (ci3 >> 1) * (CH + 1)
						wcol.a = clampf(1.0 - WD[kq], 0.0, 1.0)
						wcl.append(wcol)
						wuv.append(Vector2(WY - BH[kq], WK[kq]))
				if t == T_LAVA: a = BED; b = BED; c = BED; d = BED
				else:   # the bed under the water, sloping down from the shore
					a = BH[k0]; b = BH[k0 + 1]; c = BH[k0 + CH + 1]; d = BH[k0 + CH + 2]
					# skirts: where the ground keeps its height at the water (cliffs, plazas, walls, bridge heads),
					# a bank face runs from its edge down to the bed, so no step or slit shows
					for dd in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
						var ncl: int = WC[(z + 1 + dd.y) * (CH + 2) + x + 1 + dd.x]
						if ncl == 0 or ncl == 3: continue
						var e0: Vector2i; var e1: Vector2i
						match dd:
							Vector2i(0, -1): e0 = Vector2i(x, z); e1 = Vector2i(x + 1, z)
							Vector2i(1, 0): e0 = Vector2i(x + 1, z); e1 = Vector2i(x + 1, z + 1)
							Vector2i(0, 1): e0 = Vector2i(x + 1, z + 1); e1 = Vector2i(x, z + 1)
							_: e0 = Vector2i(x, z + 1); e1 = Vector2i(x, z)
						var q0 := e0.y * (CH + 1) + e0.x; var q1 := e1.y * (CH + 1) + e1.x
						if maxf(H[q0] - BH[q0], H[q1] - BH[q1]) <= skirt_min: continue
						var t0 := Vector3(x0 + e0.x, H[q0], z0 + e0.y); var t1 := Vector3(x0 + e1.x, H[q1], z0 + e1.y)
						var b0 := Vector3(t0.x, BH[q0], t0.z); var b1 := Vector3(t1.x, BH[q1], t1.z)
						var scol := (Color(B.cliff) * (0.8 + h * 0.2)).srgb_to_linear(); scol.a = 1.0
						var tris := [t0, t1, b0, t1, b1, b0, t0, b0, t1, t1, b0, b1]
						if pg: _sheer(lg, li, tris, scol, 1.0)
						else:
							for q in tris: gv.append(q); gc.append(scol)
			# a chasm: a dark floor far below and sheer walls; a bridge has both the deck and the depth under it
			if t == T_CHASM or (t == T_BRIDGE and li == 7):
				var fy := -CD
				var fc := (Color("#1a141e") if h < 0.5 else Color("#141018")).srgb_to_linear()
				for q in [Vector3(wx, fy, wz), Vector3(wx + 1, fy, wz), Vector3(wx, fy, wz + 1), Vector3(wx + 1, fy, wz), Vector3(wx + 1, fy, wz + 1), Vector3(wx, fy, wz + 1)]: gv.append(q); gc.append(fc)
				var wcol := (Color(B.cliff) * (0.85 if pg else 0.75 + h * 0.2)).srgb_to_linear()
				for dd in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
					var nx = x + dd.x; var nz = z + dd.y
					var npit: int   # T_CHASM, T_BRIDGE over it, or 0: solid ground
					if nx >= 0 and nz >= 0 and nx < CH and nz < CH:
						npit = D.tiles[nz * CH + nx]
						if npit != T_CHASM and (npit != T_BRIDGE or D.land[(nz / GB) * NBc + nx / GB] != 7): npit = 0
					else: npit = _pit_guess(wx + dd.x, wz + dd.y)
					# the edge this side, from the rim down to the floor (both faces, so winding doesn't matter)
					var e0: Vector3; var e1: Vector3
					match dd:
						Vector2i(0, -1): e0 = Vector3(wx, 0, wz); e1 = Vector3(wx + 1, 0, wz)
						Vector2i(1, 0): e0 = Vector3(wx + 1, 0, wz); e1 = Vector3(wx + 1, 0, wz + 1)
						Vector2i(0, 1): e0 = Vector3(wx + 1, 0, wz + 1); e1 = Vector3(wx, 0, wz + 1)
						_: e0 = Vector3(wx, 0, wz + 1); e1 = Vector3(wx, 0, wz)
					if t == T_BRIDGE and npit == T_CHASM:   # the deck's open side: a kerb beam, as thick as the deck
						var inw := Vector3(-dd.x * 0.1, -0.34, -dd.y * 0.1)
						_beam(dv, dc, e0 + inw, e1 + inw, 0.2, 0.48, kerb_c)
					if npit: continue
					var b0 := e0 + Vector3(0, fy, 0); var b1 := e1 + Vector3(0, fy, 0)
					var face := [e0, e1, b0, e1, b1, b0, e0, b0, e1, e1, b0, b1]
					if pg: _sheer(lg, li, face, wcol, 0.0)
					else:
						for q in face: gv.append(q); gc.append(wcol)
				var ld := Vector2i.ZERO
				if t == T_CHASM:
					var hsh := ((wx * 73856093) ^ (wz * 19349663)) & 0xFFFFFFFF
					if hsh % 17 == 0:
						for dd2 in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
							var nx2 = x + dd2.x; var nz2 = z + dd2.y
							if nx2 >= 0 and nz2 >= 0 and nx2 < CH and nz2 < CH:
								var t1: int = D.tiles[nz2 * CH + nx2]
								if t1 != T_CHASM and t1 != T_BRIDGE and not t1 in SOLID: ld = dd2; break
				if ld != Vector2i.ZERO:
					if not inst.has("ladder"): inst["ladder"] = []
					inst["ladder"].append([Transform3D(Basis(Vector3.UP, atan2(ld.x, ld.y)), Vector3(wx + 0.5 + ld.x * 0.45, fy / 2.0 + 0.2, wz + 0.5 + ld.y * 0.45)), Color("#8a6a40").srgb_to_linear()])
				if t == T_CHASM: continue
				# the bridge deck, seen from below too
				for q in [Vector3(wx, -0.3, wz), Vector3(wx, -0.3, wz + 1), Vector3(wx + 1, -0.3, wz), Vector3(wx + 1, -0.3, wz), Vector3(wx, -0.3, wz + 1), Vector3(wx + 1, -0.3, wz + 1)]: dv.append(q); dc.append(under_c)
			var col: Color
			var trod := _trodden(t, wx, wz)
			var mt := _lat_at(D.lm, LN, x + 0.5, z + 0.5)
			match t:
				T_WATER, T_LAVA: col = Color(B.path).darkened(0.25)
				T_PATH, T_KOPEN: col = Color(B.path)
				T_FLOWER: col = Color(B.grass[int(h * 4.0) % 4]).lerp(Color(B.flower[int(h * 4.0)]), 0.3)   # a hint of flowers in the grass
				T_CLIFF: col = Color(B.cliff)
				T_KING: col = Color("#8a8478")
				T_PLAZA, T_HOUSE, T_WALL: col = Color(B.path).lerp(Color("#8a8070"), 0.6)   # beside the paving: any lighter and it was white at noon
				T_DFLOOR, T_DWALL: col = Color("#3e363c") if h < 0.5 else Color("#342e34")
				T_HFLOOR, T_HWALL: col = Color("#8a6440") if (wx + wz) % 2 else Color("#7a5836")
				T_MOUND: col = Color(B.rock)
				_:
					var n: int = B.grass.size() - 1
					var tt: float = clamp(vnoise(wx * 0.09, wz * 0.09, B.seed) * 1.2 - 0.1 + (h - 0.5) * 0.06, 0.0, 0.999) * n
					var gi := int(tt)
					col = Color(B.grass[gi]).lerp(Color(B.grass[mini(n, gi + 1)]), tt - gi)
			if trod: col = Color(B.path)
			# mountains go to rock and then snow as they rise
			if mt > 1.2 and t != T_WATER and t != T_LAVA:
				var hh: float = (a + b + c + d) / 4.0
				col = col.lerp(Color(B.cliff).lerp(Color(B.rock), h), clamp((mt - 1.2) / 2.5, 0.0, 1.0))
				if hh > 10.0 and not bk in HOT: col = col.lerp(Color("#f4f6fa"), clamp((hh - 10.0) / 2.0, 0.0, 1.0))
			col = (col * (0.95 + h * 0.1)).srgb_to_linear(); col.a = 1.0
			if lbr:   # the lake bed under a road bridge, then the deck on its own corners above the water
				var bcol := (Color(B.path).darkened(0.25) * (0.95 + h * 0.1)).srgb_to_linear(); bcol.a = 1.0
				var BQ := [Vector3(wx, a, wz), Vector3(wx + 1, b, wz), Vector3(wx, c, wz + 1), Vector3(wx + 1, d, wz + 1)]
				if pg:
					if not lg.has(li): lg[li] = [PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedVector2Array(), PackedVector3Array()]
					var GB2: Array = lg[li]
					for ci2: int in [0, 1, 2, 1, 3, 2]:
						GB2[0].append(BQ[ci2]); GB2[1].append(bcol); GB2[2].append(Vector2(0.0, 1.0)); GB2[3].append(Vector2(0.0, 0.0))
						GB2[4].append(_corner_n(BH, x + (ci2 & 1), z + (ci2 >> 1)))
				else:
					for p in [BQ[0], BQ[1], BQ[2], BQ[1], BQ[3], BQ[2]]: gv.append(p); gc.append(bcol)
				a = DK[k0]; b = DK[k0 + 1]; c = DK[k0 + CH + 1]; d = DK[k0 + CH + 2]
				# the deck's underside and edges, so it reads as planks over the water
				var th := wt("deck_th", 0.14)
				var U := [Vector3(wx, a - th, wz), Vector3(wx + 1, b - th, wz), Vector3(wx, c - th, wz + 1), Vector3(wx + 1, d - th, wz + 1)]
				for p in [U[0], U[2], U[1], U[1], U[2], U[3]]: dv.append(p); dc.append(under_c)
				for dd in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
					var ncl: int = WC[(z + 1 + dd.y) * (CH + 2) + x + 1 + dd.x]
					if ncl == 3: continue
					var ia: int; var ib: int
					match dd:
						Vector2i(0, -1): ia = 0; ib = 1
						Vector2i(1, 0): ia = 1; ib = 3
						Vector2i(0, 1): ia = 3; ib = 2
						_: ia = 2; ib = 0
					var TT := [Vector3(wx, a, wz), Vector3(wx + 1, b, wz), Vector3(wx, c, wz + 1), Vector3(wx + 1, d, wz + 1)]
					for p in [TT[ia], TT[ib], U[ia], TT[ib], U[ib], U[ia], TT[ia], U[ia], TT[ib], TT[ib], U[ia], U[ib]]: dv.append(p); dc.append(under_c)
					if ncl != 0: continue
					# a kerb beam along the open side and a post in the water every few metres: from the bank it was a flat brown strip
					var outw := Vector3(dd.x, 0, dd.y)
					_beam(dv, dc, TT[ia] - outw * 0.1, TT[ib] - outw * 0.1, 0.14, 0.18, kerb_c)
					if posmod(wx + wz, 4) == 0:
						var pm: Vector3 = (TT[ia] + TT[ib]) / 2.0 + outw * 0.12; var pd: Vector3 = (TT[ib] - TT[ia]).normalized() * 0.1; pm.y -= 2.5
						_beam(dv, dc, pm - pd, pm + pd, 0.2, 3.3, kerb_c)
			var P0 := Vector3(wx, a, wz); var P1 := Vector3(wx + 1, b, wz); var P2 := Vector3(wx, c, wz + 1); var P3 := Vector3(wx + 1, d, wz + 1)
			if pg and (trod or not t in [T_KING, T_PLAZA, T_HOUSE, T_WALL, T_DFLOOR, T_DWALL, T_BRIDGE, T_HFLOOR, T_HWALL]):
				# natural ground: the land's own surfaces (scripts/world/land_terrain.gdshader), masks per corner
				if not lg.has(li): lg[li] = [PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedVector2Array(), PackedVector3Array()]
				var G: Array = lg[li]
				var rk := 1.0 if t == T_CLIFF else (0.7 if t == T_MOUND else -1.0)
				var wet_t := t == T_WATER
				for ci2: int in [0, 1, 2, 1, 3, 2]:
					var cx: int = x + (ci2 & 1); var cz: int = z + (ci2 >> 1)
					var ck: int = cz * (CH + 1) + cx
					G[0].append([P0, P1, P2, P3][ci2]); G[1].append(col)
					# UV.y: the wet band (1 at and under the waterline, fading up the bank): wet sand or mud at the shore
					G[2].append(Vector2(SM[ck], 1.0 if wet_t else clampf(1.0 + WD[ck] / wet_w, 0.0, 1.0)))
					G[3].append(Vector2(PM[ck] if t != T_WATER and t != T_LAVA else 0.0, maxf(RM[ck], rk)))
					# smooth normals from the height lattice (the bed's own for water), so textured hills don't show their facets
					if t == T_LAVA: G[4].append(Vector3.UP)
					else: G[4].append(_corner_n(BH if wet_t else H, cx, cz))
			elif not pg and (t == T_WATER or t in [T_GRASS, T_FLOWER, T_TREE, T_ROCK, T_PATH, T_CLIFF]):
				# the old vertex-coloured ground: the wet band darkens toward the land's path colour
				var PP := [P0, P1, P2, P3]
				for ci2: int in [0, 1, 2, 1, 3, 2]:
					var ck2: int = (z + (ci2 >> 1)) * (CH + 1) + x + (ci2 & 1)
					var wk: float = 1.0 if t == T_WATER else clampf(1.0 + WD[ck2] / wet_w, 0.0, 1.0)
					var cc := col.lerp(Color(B.path).darkened(0.3).srgb_to_linear(), wk * 0.6); cc.a = 1.0
					gv.append(PP[ci2]); gc.append(cc)
			elif t == T_BRIDGE:
				for p in [P0, P1, P2, P1, P3, P2]: dv.append(p); dc.append(deck_c)
			else:
				for p in [P0, P1, P2, P1, P3, P2]: gv.append(p); gc.append(col)
			var gyv := (a + b + c + d) / 4.0
			if t == T_TREE:
				var k: String = B.tree
				var s0 := 0.8 + h * 0.45
				var tvs: Array = TV[li] if li < TV.size() else []
				if not tvs.is_empty():   # the pack's tree for this land, the same one on this tile every time
					var v: Array = WorldArt.pick(tvs, wh2(wx, wz, 97)); k = v[0]; s0 *= float(v[2])
				if not inst.has(k): inst[k] = []
				inst[k].append(Transform3D(Basis(Vector3.UP, h * 6.0).scaled(Vector3(s0, s0 * (0.86 + wh2(wx, wz, 91) * 0.3), s0)), Vector3(wx + 0.5, gyv, wz + 0.5)))
			elif t == T_GRASS:
				var h3 := wh2(wx, wz, 313)
				var kind := ""; var ncol: Color
				if B.has("tuft") and h < 0.1: kind = "tuft"; ncol = Color(B.grass[3]).lightened(0.08)
				elif h3 < 0.009: kind = "bush"; ncol = Color(B.grass[2]) * 0.72
				elif h3 < 0.014: kind = "peb"; ncol = Color(B.rock)
				elif h3 < 0.0165 and not B.get("lava", false): kind = "log"; ncol = Color("#8a6a48")
				if kind in ["bush", "peb", "log"] and Base.noprop.has(wz * WSIZE + wx): kind = ""   # gathered (Part 44)
				if kind in ["tuft", "peb"] and (no_tuft.has(wz * WSIZE + wx) or Transport.on_track(ci, cj, Vector2(wx + 0.5, wz + 0.5), 1.3)): kind = ""   # nor between the rails
				if kind != "":
					var s2 := 0.8 + h * (0.7 if kind != "tuft" else 0.5)
					var off := Vector2(0.5, 0.5) if kind != "tuft" and kind != "peb" else Vector2(0.2 + fmod(h * 6.0, 0.6), 0.2 + fmod(h * 9.0, 0.6))
					ncol.a = 1.0
					var key := kind; var colr := true
					var pvs: Array = PV[li][kind] if li < PV.size() else []
					if not pvs.is_empty():   # the pack's bush, pebbles, log or grass
						var v: Array = WorldArt.pick(pvs, wh2(wx, wz, 317)); key = v[0]; s2 *= float(v[2]); colr = v[3]
						if kind == "tuft" and wh2(wx, wz, 331) > tuft_k: key = ""   # fewer tufts on lower quality
						if kind == "peb": ncol = Color(B.rock).lightened(0.15)
					if key != "":
						if not inst.has(key): inst[key] = []
						var tr := Transform3D(Basis(Vector3.UP, h * 6.0).scaled(Vector3(s2, s2, s2)), Vector3(wx + off.x, _corner_at(H, x + off.x, z + off.y), wz + off.y))
						inst[key].append([tr, ncol.srgb_to_linear()] if colr else tr)
			elif t == T_MOUND:
				if not inst.has("wall"): inst["wall"] = []
				var mcol: Color = (Color(B.rock).lerp(Color(B.cliff), h) * (0.85 + h * 0.25)).srgb_to_linear(); mcol.a = 1.0
				var mh := Realms.mound_h(wx + 0.5, wz + 0.5) * (0.85 + h * 0.3)
				inst["wall"].append([Transform3D(Basis(Vector3.UP, h).scaled(Vector3(1.05, mh, 1.05)), Vector3(wx + 0.5, gyv + mh / 2.0 - 0.2, wz + 0.5)), mcol])
			elif t == T_HWALL:
				# your own house's walls are these blocks; a shop's counter is the same solid tile, but it is a counter
				# (WorkRooms draws it): a 3 m block there walled the keeper in (found with the real renderer, 21 Dec 2026)
				if not Realms.counters.has(Vector2i(wx, wz)):
					if not inst.has("wall"): inst["wall"] = []
					var hcol := Color("#c8b898").srgb_to_linear(); hcol.a = 1.0
					inst["wall"].append([Transform3D(Basis().scaled(Vector3(1.0, 3.2, 1.0)), Vector3(wx + 0.5, gyv + 1.6, wz + 0.5)), hcol])
			elif t == T_RUIN:
				if not inst.has("wall"): inst["wall"] = []
				if pg and wh2(wx, wz, 321) < 0.4: _decal(inst, "scorch" if bk in ["hell", "ashen", "wyrm", "battle"] else "moss", Vector3(wx + 0.5, gyv, wz + 0.5), 2.0, h)
				var rcol: Color = (Color(B.cliff).lerp(Color(B.rock), h) * (0.9 + h * 0.2)).srgb_to_linear(); rcol.a = 1.0
				var rh := 2.4 + h * 1.6
				inst["wall"].append([Transform3D(Basis(Vector3.UP, h * 0.6).scaled(Vector3(0.9, rh, 0.9)), Vector3(wx + 0.5, gyv + rh / 2.0, wz + 0.5)), rcol])
			elif t == T_WALL or t == T_DWALL:
				var wk := "wall" if t == T_WALL else "dwall"
				if not inst.has(wk): inst[wk] = []
				var wc: Color = Color("#c8c0b0") if t == T_WALL else Color("#4a3e4a")
				if t == T_WALL and li > 0:
					var KD = Realms.K.get({"forest": "thornwood", "frost": "frosthelm", "hell": "cindergate", "divine": "lumenspire", "desert": "sandhaven"}.get(bk, ""), null)
					if KD != null: wc = Color(KD.wall)
				wc = (wc * (0.9 + h * 0.2)).srgb_to_linear(); wc.a = 1.0
				var hh2 := 4.0 if t == T_WALL else 3.4
				inst[wk].append([Transform3D(Basis().scaled(Vector3(1.0, hh2, 1.0)), Vector3(wx + 0.5, gyv + hh2 / 2.0, wz + 0.5)), wc])
			elif t == T_ROCK:
				var rkey := "rock"; var rs := 1.0
				var rvs: Array = PV[li]["rock"] if li < PV.size() else []
				if not rvs.is_empty():
					var v: Array = WorldArt.pick(rvs, wh2(wx, wz, 319)); rkey = v[0]; rs = float(v[2])
				if not inst.has(rkey): inst[rkey] = []
				var s1 := 0.7 + h * 0.6
				inst[rkey].append([Transform3D(Basis(Vector3.UP, h * 6.0).scaled(Vector3(s1 * rs, min(1.3, s1) * rs * (1.5 if rkey != "rock" else 1.0), s1 * rs)), Vector3(wx + 0.5, gyv - 0.05, wz + 0.5)), Color(B.rock).lightened(0.15).srgb_to_linear()])
				if pg and wh2(wx, wz, 323) < 0.3: _decal(inst, "moss" if not bk in ["hell", "ashen", "wyrm", "desert"] else "dirt", Vector3(wx + 0.5, gyv, wz + 0.5), 1.4, h)
				# ore veins: coloured flecks on the rocks that carry ore (Part 44)
				var ore := Base.ore(wx, wz)
				if ore != "":
					if not inst.has("fleck"): inst["fleck"] = []
					var oc: Color = Color(Base.ORECOL[ore]).srgb_to_linear(); oc.a = 1.0
					for fk in 4:
						var fa := wh2(wx, wz, 600 + fk) * TAU; var fr := 0.22 + wh2(wx, wz, 610 + fk) * 0.18
						inst["fleck"].append([Transform3D(Basis(Vector3(0.3, 1, 0.2).normalized(), fk), Vector3(wx + 0.5 + cos(fa) * fr, gyv + 0.25 + wh2(wx, wz, 620 + fk) * 0.45, wz + 0.5 + sin(fa) * fr)), oc])
	# flat normals, one per triangle, so the hills read (worked out here, off the main thread)
	var gn := _flat(gv)
	var decals: Array = inst.get("decal", []); inst.erase("decal")
	# the MultiMesh buffers: 12 floats of transform and 4 of colour per instance
	var bufs := {}
	for k in inst:
		var L: Array = inst[k]
		var coloured: bool = k == "rock" or k == "wall" or k == "dwall" or k == "ladder" or nature_meshes.has(k) or (not L.is_empty() and L[0] is Array)
		var stride := 16 if coloured else 12
		var buf := PackedFloat32Array(); buf.resize(L.size() * stride)
		for i in L.size():
			var tr: Transform3D = L[i][0] if coloured else L[i]
			var o := i * stride
			buf[o] = tr.basis.x.x; buf[o + 1] = tr.basis.y.x; buf[o + 2] = tr.basis.z.x; buf[o + 3] = tr.origin.x
			buf[o + 4] = tr.basis.x.y; buf[o + 5] = tr.basis.y.y; buf[o + 6] = tr.basis.z.y; buf[o + 7] = tr.origin.y
			buf[o + 8] = tr.basis.x.z; buf[o + 9] = tr.basis.y.z; buf[o + 10] = tr.basis.z.z; buf[o + 11] = tr.origin.z
			if coloured:
				var c: Color = L[i][1]
				buf[o + 12] = c.r; buf[o + 13] = c.g; buf[o + 14] = c.b; buf[o + 15] = 1.0
		bufs[k] = [buf, L.size(), coloured]
	var R := {"ci": ci, "cj": cj, "gv": gv, "gc": gc, "gn": gn, "dv": dv, "dc": dc, "dn": _flat(dv), "wv": wv, "lv": lv, "wcl": wcl, "wuv": wuv, "bufs": bufs, "lg": lg, "decals": decals}
	mtx.lock()
	done_q.append([chunk_key(ci, cj), D, R, ep])
	mtx.unlock()


## a weathering decal from the pack (moss at the foot of rocks and ruins, scorch in the burned lands), made on
## the main thread with the chunk; skipped on the lowest quality
static func _decal(inst: Dictionary, kind: String, at: Vector3, size: float, h: float) -> void:
	if not inst.has("decal"): inst["decal"] = []
	inst["decal"].append([kind, at, size, h])


## turn a chunk's arrays into what you see (main thread only: making meshes on worker threads can deadlock the renderer)
func _make_node(R: Dictionary) -> Node3D:
	var node := Node3D.new()
	node.name = "chunk_%d_%d" % [R.ci, R.cj]
	var am := ArrayMesh.new()
	for S in [[R.gv, R.gc, R.gn, mats.ground], [R.dv, R.dc, R.dn, mats.deck]]:
		if S[0].is_empty(): continue
		var arrs := []; arrs.resize(Mesh.ARRAY_MAX)
		arrs[Mesh.ARRAY_VERTEX] = S[0]; arrs[Mesh.ARRAY_COLOR] = S[1]; arrs[Mesh.ARRAY_NORMAL] = S[2]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
		am.surface_set_material(am.get_surface_count() - 1, S[3])
	# each land's own ground (the pack's terrain shader); the old look if its textures don't load
	for li in R.lg:
		var G: Array = R.lg[li]
		var la := []; la.resize(Mesh.ARRAY_MAX)
		la[Mesh.ARRAY_VERTEX] = G[0]; la[Mesh.ARRAY_COLOR] = G[1]; la[Mesh.ARRAY_TEX_UV] = G[2]; la[Mesh.ARRAY_TEX_UV2] = G[3]; la[Mesh.ARRAY_NORMAL] = G[4]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, la)
		var tm: Material = WorldArt.terrain(LANDK[li], land_base[li]) if li < land_base.size() else null
		am.surface_set_material(am.get_surface_count() - 1, tm if tm != null else mats.ground)
	var gmi := MeshInstance3D.new(); gmi.mesh = am; node.add_child(gmi)
	for pair in [[R.wv, mats.water], [R.lv, mats.lava]]:
		if pair[0].is_empty(): continue
		var wa := []; wa.resize(Mesh.ARRAY_MAX); wa[Mesh.ARRAY_VERTEX] = pair[0]
		var nn := PackedVector3Array(); nn.resize(pair[0].size()); nn.fill(Vector3.UP); wa[Mesh.ARRAY_NORMAL] = nn
		if pair[0] == R.wv and R.wcl.size() == pair[0].size(): wa[Mesh.ARRAY_COLOR] = R.wcl
		if pair[0] == R.wv and R.get("wuv", PackedVector2Array()).size() == pair[0].size(): wa[Mesh.ARRAY_TEX_UV] = R.wuv
		var wm := ArrayMesh.new(); wm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, wa)
		var wmi := MeshInstance3D.new(); wmi.mesh = wm; wmi.material_override = pair[1]; wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(wmi)
	for k in R.bufs:
		var B: Array = R.bufs[k]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = B[2]
		var pk: Mesh = pack_meshes.get(k)
		if pk != null: mm.mesh = pk
		else: mm.mesh = ladder_mesh if k == "ladder" else rock_mesh if k == "rock" else (wall_mesh if k == "wall" or k == "dwall" else (nature_meshes[k] if nature_meshes.has(k) else tree_meshes[k]))
		mm.instance_count = B[1]
		mm.buffer = B[0]
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = mats.walls if k == "wall" or k == "dwall" else (Art.surface("ladder", Color(0.9, 0.8, 0.7), 1.0) if k == "ladder" else null if (pk != null or tree_meshes.has(k) or k in ["rock", "bush", "peb", "log", "fleck"]) else mats.trees)
		var model: String = k.get_slice("|", 1) if pk != null else k
		mmi.set_meta("model", model)
		if k in ["tuft", "peb"] or model.begins_with("grass") or model == "pebbles":
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = float(WorldArt.cfg().get("tufts", {}).get(look_tier, 60.0))
		node.add_child(mmi)
	if look_tier != "low":
		for dc in R.decals:
			var tx: Array = WorldArt.decal_tex(dc[0])
			if tx[0] == null: continue
			var de := Decal.new(); de.texture_albedo = tx[0]; de.texture_normal = tx[1]
			de.size = Vector3(dc[2], 1.2, dc[2]); de.position = dc[1] + Vector3(0, 0.3, 0); de.rotation.y = float(dc[3]) * TAU
			de.cull_mask = 1; de.distance_fade_enabled = true; de.distance_fade_begin = 40.0; de.distance_fade_length = 15.0
			node.add_child(de)
	return node


## rebuild one chunk now (after gathering changed its tiles); the old one stays until the new one is ready
func rebuild(x: int, z: int) -> void:
	var ci := x / CH; var cj := z / CH; var k := chunk_key(ci, cj)
	data.erase(k)
	if not built.has(k): return
	if jobs.has(k): WorkerThreadPool.wait_for_task_completion(jobs[k]); jobs.erase(k)
	repl[k] = true
	_build_job(ci, cj, epoch)


## no grass tufts or pebbles within r of (x, z): a gate's stone base stands there. A piece already up is made again on a worker
func keep_bare(x: float, z: float, r: float) -> void:
	var b := bare.duplicate(); var cs := {}
	for j in range(floori(z - r), floori(z + r) + 1):
		for i in range(floori(x - r), floori(x + r) + 1):
			if Vector2(i + 0.5 - x, j + 0.5 - z).length() > r or b.has(j * WSIZE + i): continue
			b[j * WSIZE + i] = true; cs[Vector2i(i / CH, j / CH)] = true
	mtx.lock(); bare = b; mtx.unlock()   # a new list each time: the workers read the one they started with
	for c: Vector2i in cs:
		var k := chunk_key(c.x, c.y)
		if built.has(k) and not jobs.has(k): repl[k] = true; jobs[k] = WorkerThreadPool.add_task(_build_job.bind(c.x, c.y, epoch))


## the chunks to build next round (ci0, cj0), nearest first
func _wanted(ci0: int, cj0: int) -> Array:
	var want: Array = []
	for dj in range(-RADIUS, RADIUS + 1):
		for di in range(-RADIUS, RADIUS + 1):
			var k2 := chunk_key(ci0 + di, cj0 + dj)
			if not built.has(k2) and not jobs.has(k2): want.append([di * di + dj * dj, ci0 + di, cj0 + dj])
	want.sort_custom(func(a, b): return a[0] < b[0])
	return want


## you're walking up to the gate at `at`: build what lies outside it on the worker threads now, three chunks at a time
## (called every frame), so stepping out doesn't stop the game for seconds. stream() takes them up; leave() drops them.
func warm(at: Vector2) -> void:
	var want := _wanted(floori(at.x) / CH, floori(at.y) / CH)
	if active != null or want.is_empty(): return
	setup_look()
	if jobs.values().filter(func(t: int) -> bool: return not WorkerThreadPool.is_task_completed(t)).size() >= 3: return
	jobs[chunk_key(want[0][1], want[0][2])] = WorkerThreadPool.add_task(_build_job.bind(want[0][1], want[0][2], epoch))


## keep the chunks around (wx, wz) built and drop the far ones (port of chunksTick)
func stream(wx: float, wz: float, sync := false) -> void:
	var ci0 := floori(wx) / CH; var cj0 := floori(wz) / CH
	# finished builds join the scene, one or two a frame
	mtx.lock()
	var q := done_q.duplicate(); done_q.clear()
	var gq := ground_q.duplicate(); ground_q.clear()
	mtx.unlock()
	for r in gq:
		if r[2] != epoch: continue
		WorkerThreadPool.wait_for_task_completion(ground_jobs[r[0]]); ground_jobs.erase(r[0])
		if not data.has(r[0]): data[r[0]] = r[1]
	for r in q:
		var k: int = r[0]
		if r[3] != epoch: continue
		if jobs.has(k): WorkerThreadPool.wait_for_task_completion(jobs[k]); jobs.erase(k)
		if repl.has(k):   # rebuilt after you gathered or regrew something: swap it in
			repl.erase(k); data[k] = r[1]
			if built.has(k): built[k].queue_free(); built.erase(k)
		if not data.has(k): data[k] = r[1]
		elif not data[k].has("gh") and r[1].has("gh"):   # the main thread's copy gets the worker's shore field
			for f in ["wd", "bh", "dk", "wc", "wk", "gh"]: data[k][f] = r[1][f]
		var ci: int = r[1].ci; var cj: int = r[1].cj
		if abs(ci - ci0) > RADIUS + 1 or abs(cj - cj0) > RADIUS + 1 or built.has(k): continue
		var nd := _make_node(r[2]); add_child(nd); built[k] = nd
	var want := _wanted(ci0, cj0)
	if sync and not want.is_empty():   # all at once, one on each worker: done here one after another it froze the game for 2-4 s
		var ep := epoch
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void: _build_job(want[i][1], want[i][2], ep), want.size(), -1, true))
	for w in want:
		if not sync and jobs.size() < 3:
			var kk := chunk_key(w[1], w[2])
			jobs[kk] = WorkerThreadPool.add_task(_build_job.bind(w[1], w[2], epoch))
	if sync: stream(wx, wz, false); return
	# drop what's far
	for k3 in built.keys():
		var ci3 := int(round(k3 / 100000.0)); var cj3: int = k3 - ci3 * 100000
		if abs(ci3 - ci0) > RADIUS + 1 or abs(cj3 - cj0) > RADIUS + 1:
			built[k3].queue_free(); built.erase(k3)
	if data.size() > 400:
		for k4 in data.keys():
			var ci4 := int(round(k4 / 100000.0)); var cj4: int = k4 - ci4 * 100000
			if abs(ci4 - ci0) > RADIUS + 3 or abs(cj4 - cj0) > RADIUS + 3: data.erase(k4)


## a bridge's wood (data/water.json), times the planks' own colour
static func _tone(k: String) -> Color: return Color(str(WT.get(k, "#d8cdbd"))).srgb_to_linear()


## flat normals, one a triangle
static func _flat(v: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array(); out.resize(v.size())
	for i in range(0, v.size(), 3):
		var n := (v[i + 2] - v[i]).cross(v[i + 1] - v[i]).normalized()
		out[i] = n; out[i + 1] = n; out[i + 2] = n
	return out


## a sheer face (loose triangles) in a land's own rock: darker the deeper it goes; wet = 1 at the waterline
static func _sheer(lg: Dictionary, li: int, tris: Array, col: Color, wet: float) -> void:
	if not lg.has(li): lg[li] = [PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedVector2Array(), PackedVector3Array()]
	var G: Array = lg[li]; var n := _flat(PackedVector3Array(tris))
	for i in tris.size():
		var deep := col.lerp(Color.BLACK, clampf(-tris[i].y / CD, 0.0, 1.0)); deep.a = 1.0
		G[0].append(tris[i]); G[1].append(deep); G[2].append(Vector2(0.0, wet)); G[3].append(Vector2(0.0, 1.0)); G[4].append(n[i])


## the sides and top of a beam lying from a to b, w wide and h high above them (a short one is a post)
static func _beam(gv: PackedVector3Array, gc: PackedColorArray, a: Vector3, b: Vector3, w: float, h: float, c: Color) -> void:
	var s := (b - a).cross(Vector3.UP).normalized() * w * 0.5; var u := Vector3(0, h, 0)
	var q := [a - s, a + s, b + s, b - s]
	for i in 4:
		var p: Vector3 = q[i]; var r: Vector3 = q[(i + 1) % 4]
		for v: Vector3 in [p, p + u, r, r, p + u, r + u]: gv.append(v); gc.append(c)
	for i in [0, 2, 1, 0, 3, 2]: gv.append(q[i] + u); gc.append(c)


## a village's square and the ground under its houses and under a ruin's rooms: trodden earth, soft at its edges like a road.
## As flat pale and wood-brown squares it stuck out round every wall that isn't square to the map. A kingdom keeps its stone
static func _trodden(t: int, x: int, z: int) -> bool:
	if t != T_PLAZA and t != T_HFLOOR and t != T_HOUSE and t != T_HWALL: return false
	for id in Realms.K:
		var k: Dictionary = Realms.K[id]
		if k.has("x0") and x >= k.x0 and z >= k.z0 and x < k.x0 + 44 and z < k.z0 + 44: return false
	return true


## Aldmoor seen from outside: its walls, towers and the main gate on the west side
func _build_castle() -> void:
	castle = Node3D.new(); add_child(castle)
	var wm := Art.surface("castle", Color("#e0dad0"), 0.4)
	var H := 7.0
	var add := func(s: Vector3, p: Vector3, m: Material) -> void:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s; mi.mesh = bm; mi.material_override = m; mi.position = p; castle.add_child(mi)
	# the four walls (west wall split by the gate)
	add.call(Vector3(80, H, 2), Vector3(KX + 40, H / 2, KZ + 1), wm)
	add.call(Vector3(80, H, 2), Vector3(KX + 40, H / 2, KZ + 79), wm)
	add.call(Vector3(2, H, 80), Vector3(KX + 79, H / 2, KZ + 40), wm)
	add.call(Vector3(4, H, 21), Vector3(KX + 2, H / 2, KZ + 10.5), wm)
	add.call(Vector3(4, H, 56), Vector3(KX + 2, H / 2, KZ + 52), wm)
	# the gate: a recess with a wooden door, towers either side, banners
	add.call(Vector3(1, H, 3), Vector3(KX + 3.5, H / 2, KZ + 22.5), wm)
	var door: StandardMaterial3D = Art.surface("door", Color.WHITE, 0.25)
	# two leaves hinged at the sides that swing outward as you walk up (Part 49: SWING, addGate)
	gate_leaves = []
	for sd in [-1.0, 1.0]:
		var hinge := Node3D.new(); hinge.position = Vector3(KX + 2.95, 0, KZ + 22.5 + sd * 1.3); castle.add_child(hinge)
		var lf := MeshInstance3D.new(); var lb := BoxMesh.new(); lb.size = Vector3(0.2, 3.2, 1.3); lf.mesh = lb; lf.material_override = door
		lf.position = Vector3(0, 1.6, -sd * 0.65); hinge.add_child(lf); gate_leaves.append(hinge)
	add.call(Vector3(4, 1.6, 3.2), Vector3(KX + 1.5, H - 0.8, KZ + 22.5), wm)
	for tz in [KZ + 19.0, KZ + 26.0]:
		add.call(Vector3(4.4, H + 3.0, 4.4), Vector3(KX + 1.5, (H + 3.0) / 2, tz), wm)
		var ban: Material = Art.cloth("linen", Color("#8a2a26"))   # worn cloth, not a flat red slab
		add.call(Vector3(0.1, 3.0, 1.6), Vector3(KX - 0.75, 5.0, tz), ban)
	# the round corner towers and the keep behind the walls, as they stand in the town (Town._keep)
	var st := ArchKit.style("aldmoor"); var o := Vector3(KX, 0, KZ)
	for c: Vector2 in AldmoorMap.tower_at(): ArchKit.tower(castle, o + Vector3(c.x, 0, c.y), AldmoorMap.TOWER_R, AldmoorMap.TOWER_H, st)
	var K := Rect2(AldmoorMap.KEEP); var kh := AldmoorMap.KEEP_H; var ke := K.end
	add.call(Vector3(K.size.x, kh, K.size.y), o + Vector3(K.get_center().x, kh / 2.0, K.get_center().y), Art.surface("castle", Color("#b8b0a0"), 0.4))
	for x in range(int(K.position.x), int(ke.x), 2): add.call(Vector3(0.9, 0.8, 0.6), o + Vector3(x + 0.5, kh + 0.4, ke.y - 0.3), wm)
	for z in range(int(K.position.y) + 1, int(ke.y) - 1, 2): add.call(Vector3(0.6, 0.8, 0.9), o + Vector3(K.position.x + 0.3, kh + 0.4, z + 0.5), wm)
	for c in [Vector2(K.position.x + 1.6, K.position.y + 1.8), Vector2(K.position.x + 1.6, ke.y - 1.6), ke - Vector2(1.6, 1.6)]: ArchKit.tower(castle, o + Vector3(c.x, kh, c.y), 1.4, 4.2, st)
	for tz2 in [KZ + 20.5, KZ + 24.5]:
		var l := OmniLight3D.new(); l.light_color = Color("#ffc070"); l.light_energy = 1.0; l.omni_range = 6.0; l.position = Vector3(KX - 0.6, 3.2, tz2); castle.add_child(l)
	Signs.board(castle, "Aldmoor", Vector3(KX - 0.57, 6.15, KZ + 22.5), -PI / 2.0, Color("#f6cf4e"), 2.4, 1.0)   # over the gate, between its towers


## when the game closes, let running builds finish before this node goes (they only make arrays now, so waiting is safe)
func _exit_tree() -> void:
	for k in jobs: WorkerThreadPool.wait_for_task_completion(jobs[k])
	for k in ground_jobs: WorkerThreadPool.wait_for_task_completion(ground_jobs[k])
	for t in old_jobs: WorkerThreadPool.wait_for_task_completion(t)
	jobs.clear(); ground_jobs.clear(); old_jobs.clear()


## builds left over from a trip that ended: reap them once they're done, and drop what they made
func _process(_dt: float) -> void:
	if active == self:
		wtime = fmod(wtime + _dt, wt2("wave", "period", 240.0))
		RenderingServer.global_shader_parameter_set("water_time", wtime)
		var p = g.player if g != null else null
		if p != null:
			var stir: float = 1.0 if p.swim else (p.wade if p.wading else 0.0)
			RenderingServer.global_shader_parameter_set("water_player", Vector4(p.x, wt("surface_y", -0.08), p.z, stir))
	for t in old_jobs.duplicate():
		if WorkerThreadPool.is_task_completed(t): WorkerThreadPool.wait_for_task_completion(t); old_jobs.erase(t)
	if active == null and jobs.is_empty() and not done_q.is_empty():
		mtx.lock()
		done_q.clear(); mtx.unlock()


func enter(at: Vector2) -> void:
	active = self
	setup_look()
	if castle == null: _build_castle()
	visible = true
	stream(at.x, at.y, true)


func leave() -> void:
	active = null
	visible = false
	# builds still running finish on their own (waiting for them here can deadlock with the renderer);
	# their results are thrown away when they land
	epoch += 1
	for k in jobs: old_jobs.append(jobs[k])
	for k in ground_jobs: old_jobs.append(ground_jobs[k])
	jobs.clear(); ground_jobs.clear()
	mtx.lock()
	done_q.clear(); ground_q.clear()
	mtx.unlock()
	for k in built: built[k].queue_free()
	built.clear()


# ---------------------------------------------------------------- the minimap

func minimap(px: float, pz: float, dt: float) -> ImageTexture:
	mini_t -= dt
	if mini_tex != null and (mini_t > 0.0 or Vector2(px, pz).distance_to(mini_at) < 1.0): return mini_tex
	mini_t = 0.25; mini_at = Vector2(px, pz)
	var S := 64
	if mini_img == null: mini_img = Image.create(S, S, false, Image.FORMAT_RGB8)
	var x0 := floori(px) - S / 2; var z0 := floori(pz) - S / 2
	for j in S:
		for i in S:
			var t := tile(x0 + i, z0 + j)
			var bk := land_at(x0 + i, z0 + j) if (i % 8 == 0 and j % 8 == 0) else ""
			var c: Color
			match t:
				T_WATER: c = Color("#2a5a9a")
				T_LAVA: c = Color("#ff5a10")
				T_TREE: c = Color("#1e4a1a")
				T_ROCK, T_CLIFF: c = Color("#6a645c")
				T_PATH, T_KOPEN, T_BRIDGE: c = Color("#a8885a")
				T_KING, T_WALL, T_HOUSE: c = Color("#c8c0b0")
				T_RUIN: c = Color("#7a7266")
				T_PLAZA: c = Color("#8a8070")
				T_DWALL: c = Color("#2a2430")
				T_DFLOOR: c = Color("#4a3a52")
				T_CHASM: c = Color("#0c0a10")
				_: c = Color("#3e7a2e")
			mini_img.set_pixel(i, j, c)
			var _u := bk
	if mini_tex == null: mini_tex = ImageTexture.create_from_image(mini_img)
	else: mini_tex.update(mini_img)
	return mini_tex
