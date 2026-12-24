class_name Mounts
extends Node3D
## Mounts (port of the original's R0 / RSP / rhc system): horses and rare creatures roam the wild lands.
## Walk up to one and press G to leap on: it bucks, and you keep your balance with A and D until it trusts you.
## Tamed creatures go to your stables (the Stablemaster in Aldmoor builds them), and V calls your active mount
## out in the world (and gets you down again). Each creature has its own speed, jump and a gift: moonlit
## speed, sand running, water galloping, healing, shadow, pack hunting, flight and dragon breath.
## Riding grows your bond (up to 12% more speed). Flying mounts climb while you hold Space, on wing endurance
## that grows with the Flying mastery (scripts/move.gd).

const SP := {
	"horse": {"n": "Horse", "st": "horse", "lands": ["plains", "forest", "desert", "frost"], "w": 60.0, "spd": [1.45, 1.9], "jmp": [1.05, 1.35], "tame": 6.0, "shape": "horse", "ab": "",
		"coats": [["Bay", "#7a4a2a", "#2a1a12"], ["Chestnut", "#9a5a2e", "#6a3a1a"], ["Grey", "#b8b8b4", "#e8e8e4"], ["Black", "#2a2622", "#161210"], ["Palomino", "#d8b070", "#f4ead0"], ["Dun", "#b08a5a", "#3a2a1a"], ["Dapple", "#9a9890", "#3a3836"]]},
	"stag": {"n": "Moonhorn Stag", "st": "horse", "lands": ["forest", "frost"], "w": 8.0, "spd": [1.7, 2.05], "jmp": [1.4, 1.7], "tame": 8.0, "shape": "stag", "ab": "night", "coats": [["Pale", "#8a6a4a", "#e8e0d0"], ["Silver", "#b8b0a4", "#ffffff"]]},
	"strider": {"n": "Dune Strider", "st": "horse", "lands": ["desert"], "w": 14.0, "spd": [1.75, 2.15], "jmp": [1.1, 1.3], "tame": 8.0, "shape": "lizard", "ab": "sand", "coats": [["Sand", "#c89a5a", "#8a5a2a"], ["Rust", "#a8582a", "#5a2a1a"]]},
	"wolf": {"n": "Frost Wolf", "st": "beast", "lands": ["frost"], "w": 10.0, "spd": [1.85, 2.2], "jmp": [1.3, 1.5], "tame": 9.0, "shape": "wolf", "ab": "fang", "coats": [["Snow", "#d8e4ec", "#8aa4b8"], ["Ash", "#8a8a90", "#3a3a40"]]},
	"kelpie": {"n": "Kelpie", "st": "beast", "lands": ["plains", "forest", "frost"], "w": 3.0, "water": true, "spd": [1.8, 2.1], "jmp": [1.1, 1.3], "tame": 10.0, "shape": "horse", "ab": "water", "coats": [["Tidal", "#2a6a7a", "#3aa08a"], ["Deepwater", "#1a3a5a", "#2a8a9a"]]},
	"panther": {"n": "Shadow Panther", "st": "beast", "lands": ["forest", "hell"], "w": 3.0, "spd": [2.0, 2.35], "jmp": [1.5, 1.8], "tame": 10.0, "shape": "cat", "ab": "shadow", "coats": [["Night", "#1a1620", "#5a3a8a"], ["Void", "#141018", "#2a6a8a"]]},
	"unicorn": {"n": "Unicorn", "st": "beast", "lands": ["divine", "plains", "forest"], "w": 1.2, "spd": [2.0, 2.4], "jmp": [1.5, 1.8], "tame": 12.0, "shape": "horse", "ab": "heal", "horn": true, "coats": [["Pearl", "#f4f2ee", "#e8c8f8"], ["Starlight", "#e8eef8", "#a8c8ff"]]},
	"pegasus": {"n": "Pegasus", "st": "beast", "lands": ["divine", "plains"], "w": 1.5, "spd": [1.9, 2.2], "jmp": [1.2, 1.4], "tame": 12.0, "shape": "horse", "ab": "fly", "wings": "feather", "coats": [["Cloud", "#f0f0ec", "#d8d8e8"], ["Dusk", "#a89ab8", "#5a4a7a"]]},
	"griffin": {"n": "Griffin", "st": "beast", "lands": ["frost", "shattered", "desert"], "w": 1.2, "spd": [2.1, 2.5], "jmp": [1.3, 1.5], "tame": 13.0, "shape": "griffin", "ab": "fly", "wings": "feather", "coats": [["Golden", "#c8984a", "#f4f0e8"], ["Storm", "#7a7a80", "#e8e8ec"], ["Raven", "#2a2a30", "#9a9aaa"]]},
	"drake": {"n": "Frost Drake", "st": "beast", "lands": ["frost"], "w": 0.6, "spd": [2.1, 2.5], "jmp": [1.3, 1.6], "tame": 14.0, "shape": "dragon", "ab": "frost", "coats": [["Rime", "#8ab8d8", "#e8f4ff"]]},
	"dragon": {"n": "Ember Dragon", "st": "beast", "lands": ["hell"], "w": 0.4, "spd": [2.3, 2.8], "jmp": [1.3, 1.6], "tame": 16.0, "shape": "dragon", "ab": "fire", "wings": "bat",
		"coats": [["Crimson", "#8a2a1a", "#ffaa3a"], ["Obsidian", "#2a1a1a", "#ff5a2a"]]},
	# four flying families (v127)
	"roc": {"n": "Roc", "st": "beast", "lands": ["desert", "shattered", "frost"], "w": 0.8, "spd": [1.9, 2.2], "jmp": [1.1, 1.3], "tame": 14.0, "shape": "roc", "ab": "fly", "wings": "feather",
		"coats": [["Sandstorm", "#b8935a", "#f0e2c0"], ["Thunderhead", "#4a4e5a", "#c8ccd8"], ["Snowcrest", "#e4e8ee", "#8a9ab0"]]},
	"skyreaver": {"n": "Skyreaver", "st": "beast", "lands": ["hell", "shattered", "desert"], "w": 0.9, "spd": [2.2, 2.6], "jmp": [1.2, 1.5], "tame": 13.0, "shape": "reaver", "ab": "fly", "wings": "bat",
		"coats": [["Ashscale", "#5a5450", "#c86a3a"], ["Verdant", "#3a6a3a", "#b8d86a"], ["Cobalt", "#2a4a8a", "#7ad0f0"]]},
	"moonwing": {"n": "Moonwing", "st": "beast", "lands": ["forest", "plains", "frost"], "w": 1.0, "spd": [2.0, 2.4], "jmp": [1.3, 1.6], "tame": 12.0, "shape": "moonwing", "ab": "fly", "wings": "feather", "night": true,
		"coats": [["Duskmoth", "#5a4a6a", "#d8c8f0"], ["Silverveil", "#a8acb8", "#f4f4ff"], ["Nightbloom", "#2a2440", "#8a6ad8"]]},
	"aetherwing": {"n": "Aetherwing", "st": "beast", "lands": ["divine", "shattered"], "w": 0.35, "spd": [2.1, 2.5], "jmp": [1.4, 1.7], "tame": 16.0, "shape": "aether", "ab": "fly", "wings": "feather",
		"coats": [["Prism", "#d8e8f8", "#a0f0e0"], ["Dawnlight", "#f8e8c8", "#ffb0a0"], ["Voidglass", "#3a3a5a", "#b0a0ff"]]},
	# the one Great Beast of the Yornlands that can be tamed (YornBeasts): it lives in no land, so it is never met, bought or wished for as a kind
	"duskmane": {"n": "Duskmane", "st": "horse", "lands": [], "w": 0.1, "spd": [2.8, 2.8], "jmp": [1.6, 1.6], "tame": 14.0, "shape": "horse", "ab": "shadow", "coats": [["Dusk", "#120f17", "#7a5ac8"]]},
}
const AB := {"night": "Moonlit: 30% faster at night", "sand": "Sand runner: 25% faster in the desert", "fang": "Pack hunter: +15% damage while riding",
	"water": "Gallops through water at full speed", "shadow": "Shadow cloak: foes lose track of you while you ride",
	"heal": "Healing horn: restores 2% HP a second and cures burning and poison", "fly": "Flight: hold {key:jump} to climb, let go to glide",
	"frost": "Frost breath: every attack also breathes ice on foes in front of you", "fire": "Flight and fire breath: hold {key:jump} to climb; every attack breathes fire"}
const SH := {
	"horse": {"by": 1.25, "bl": 1.05, "br": 0.5, "leg": 0.95, "neck": 0.8, "na": 0.62, "head": 0.42, "tail": "hair", "ears": true, "scale": 0.5},
	"stag": {"by": 1.25, "bl": 0.95, "br": 0.44, "leg": 1.05, "neck": 0.8, "na": 0.7, "head": 0.36, "tail": "tuft", "ears": true, "antlers": true, "scale": 0.5},
	"lizard": {"by": 0.95, "bl": 1.0, "br": 0.36, "leg": 0.8, "neck": 0.55, "na": 0.25, "head": 0.45, "tail": "long", "ears": false, "scale": 0.55},
	"wolf": {"by": 1.0, "bl": 0.85, "br": 0.36, "leg": 0.85, "neck": 0.45, "na": 0.4, "head": 0.4, "tail": "bushy", "ears": true, "scale": 0.55},
	"cat": {"by": 0.95, "bl": 0.95, "br": 0.34, "leg": 0.8, "neck": 0.4, "na": 0.3, "head": 0.32, "tail": "long", "ears": true, "scale": 0.55},
	"griffin": {"by": 1.3, "bl": 0.9, "br": 0.42, "leg": 1.0, "neck": 0.6, "na": 0.8, "head": 0.32, "tail": "tuft", "ears": false, "beak": true, "scale": 0.55},
	"dragon": {"by": 1.35, "bl": 1.25, "br": 0.5, "leg": 1.0, "neck": 1.15, "na": 0.75, "head": 0.5, "tail": "spike", "ears": false, "horns": true, "scale": 0.62},
	"roc": {"by": 1.5, "bl": 1.0, "br": 0.55, "leg": 0.9, "neck": 0.5, "na": 0.9, "head": 0.34, "tail": "tuft", "ears": false, "beak": true, "scale": 0.8, "bird": true},
	"reaver": {"by": 1.0, "bl": 1.15, "br": 0.32, "leg": 0.7, "neck": 0.8, "na": 0.5, "head": 0.42, "tail": "long", "ears": false, "scale": 0.6},
	"moonwing": {"by": 1.1, "bl": 0.8, "br": 0.4, "leg": 0.8, "neck": 0.4, "na": 0.7, "head": 0.36, "tail": "bushy", "ears": true, "scale": 0.58, "bird": true},
	"aether": {"by": 1.3, "bl": 0.95, "br": 0.36, "leg": 1.0, "neck": 0.85, "na": 0.7, "head": 0.34, "tail": "tuft", "ears": true, "scale": 0.56, "hover": true},
}
const RAR_C := ["#c8c8c8", "#5fd35f", "#4aa3ff", "#c46bff", "#ffb347", "#ff5a5a", "#ff7ad8", "#ffe14a"]
const STAB := {"horse": {"n": "Horse Stable", "p": 3000, "d": "Horses, stags and striders."}, "beast": {"n": "Beast Stable", "p": 15000, "d": "Anything at all: unicorns, griffins, wolves, dragons."}}
const CAP := 10

var g
var list: Array = []          # wild (and your called) creatures near you: {c, R, x, z, yaw, mode, wt, tx, tz, flee, mine, ph}
var ride: Dictionary = {}     # what you're riding: {w, c, tame, b, v, trust, t, sp, lx, lz, br, bt, free}
var spawn_t := 3.0
var wing := 0.0               # flight endurance left (seconds)
var near_w = null
var conf := ""                # a Release waiting for its second press
var force_lean := 0.0         # tests: lean the taming balance without keys


static func rar(k: String) -> int:
	var w: float = SP[k].w
	return 0 if w >= 40.0 else (2 if w >= 8.0 else (3 if w >= 3.0 else (5 if w >= 1.0 else 7)))


static func roll(k: String, o := {}) -> Dictionary:
	var S0: Dictionary = SP[k]
	var co: Array = S0.coats[randi() % S0.coats.size()]
	var c := {"id": "c%d%d" % [Time.get_ticks_msec(), randi() % 1000000], "sp": k, "name": co[0] + " " + S0.n, "coat": co[1], "mane": co[2],
		"spd": snappedf(randf_range(S0.spd[0], S0.spd[1]), 0.01), "jmp": snappedf(randf_range(S0.jmp[0], S0.jmp[1]), 0.01), "size": snappedf(0.9 + randf() * 0.2, 0.01), "bond": 0.0}
	c.merge(o, true)
	return c


# ---------------------------------------------------------------- your creatures (saved in prog.rhc)

func rhc() -> Dictionary:
	var C = g.prog.get("rhc")
	if not (C is Dictionary): C = {}; g.prog.rhc = C
	for k in ["horse", "beast"]:
		if not (C.get(k) is Array): C[k] = []
	if not (C.get("stab") is Dictionary): C.stab = {}
	if not C.has("act"): C.act = null
	return C


func find_owned(id) -> Dictionary:
	if id == null: return {}
	var C := rhc()
	for k in ["horse", "beast"]:
		for i in C[k].size():
			if C[k][i].id == id: return {"k": k, "i": i, "c": C[k][i]}
	return {}


func room(k: String) -> bool:
	var C := rhc()
	return bool(C.stab.get(k, false)) and C[k].size() < CAP


## put a newly tamed creature in a stable with room; returns the stable's name, or ""
func store(c: Dictionary) -> String:
	var C := rhc()
	if SP[c.sp].st == "horse" and room("horse"): C.horse.append(c); return STAB.horse.n
	if room("beast"): C.beast.append(c); return STAB.beast.n
	return ""


func build_stable(k: String) -> String:
	var C := rhc(); var p = g.player
	if C.stab.get(k, false): return "You already have a %s." % STAB[k].n
	if k == "beast" and not C.stab.get("horse", false): return "Build the Horse Stable first."
	if p.coins < STAB[k].p: return "Not enough coins."
	p.coins -= STAB[k].p; C.stab[k] = true
	return "The %s is built. It holds %d creatures." % [STAB[k].n, CAP]


# ---------------------------------------------------------------- the model: a body, neck and head, four legs, tail and wings

static func _m(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.9
	return m


static func _ell(rx: float, ry: float, rz: float, m: Material, p: Vector3, par: Node3D) -> MeshInstance3D:
	var e := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 1.0; s.height = 2.0; s.radial_segments = 12; s.rings = 8
	e.mesh = s; e.material_override = m; e.scale = Vector3(rx, ry, rz); e.position = p; par.add_child(e)
	return e


static func _cyl(r0: float, r1: float, h: float, m: Material, p: Vector3, par: Node3D, seg := 9) -> MeshInstance3D:
	var e := MeshInstance3D.new(); var s := CylinderMesh.new(); s.bottom_radius = r0; s.top_radius = r1; s.height = h; s.radial_segments = seg; s.rings = 1
	e.mesh = s; e.material_override = m; e.position = p; par.add_child(e)
	return e


static func _wing_mesh(bat: bool, sd: float) -> ArrayMesh:
	var pts: PackedVector2Array
	if bat: pts = PackedVector2Array([Vector2(0, 0), Vector2(1.7, 0.5), Vector2(1.5, -0.25), Vector2(1.1, -0.05), Vector2(0.9, -0.55), Vector2(0.55, -0.2), Vector2(0.3, -0.6), Vector2(0, -0.35)])
	else: pts = PackedVector2Array([Vector2(0, 0), Vector2(0.6, 0.25), Vector2(1.3, 0.2), Vector2(1.6, -0.05), Vector2(1.2, -0.3), Vector2(0.8, -0.45), Vector2(0.3, -0.45), Vector2(0, -0.3)])
	var idx := Geometry2D.triangulate_polygon(pts)
	var v := PackedVector3Array(); var n := PackedVector3Array()
	for i in idx:
		v.append(Vector3(pts[i].x * sd, 0.0, -pts[i].y)); n.append(Vector3.UP)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## build a creature (port of rModel): returns {g, legs, kn, wings, neck, na, tail, tailS, big}
static func model(c: Dictionary, g = null) -> Dictionary:
	var S0: Dictionary = SP[c.sp]; var P: Dictionary = SH[S0.shape]
	var PR := _pack_model(c, g)
	if not PR.is_empty(): return PR
	var coat := Color(c.get("coat", S0.coats[0][1])); var mane := Color(c.get("mane", S0.coats[0][2]))
	var root := Node3D.new(); var gg := Node3D.new(); root.add_child(gg)
	var R := {"root": root, "g": gg, "legs": [], "kn": [], "wings": [], "tailS": [], "na": P.na, "big": S0.shape in ["dragon", "griffin"], "ph": randf() * 6.0}
	var M := _m(coat); var MD := _m(coat * 0.72); var MM := _m(mane); var MH := _m(Color("#1a1410"))
	var by: float = P.by; var bl: float = P.bl; var br: float = P.br
	_ell(br, br, bl, M, Vector3(0, by, 0), gg); _ell(br * 0.92, br * 1.02, br * 1.05, M, Vector3(0, by + 0.02, bl * 0.62), gg); _ell(br * 0.98, br * 1.02, br * 1.05, M, Vector3(0, by + 0.04, -bl * 0.6), gg)
	if S0.shape in ["dragon", "lizard"]:
		for i in 6: _cyl(0.07, 0.0, 0.22, MM, Vector3(0, by + br * 0.95, bl * 0.6 - i * bl * 0.25), gg, 4)
	# neck and head
	var nk := Node3D.new(); nk.position = Vector3(0, by + br * 0.35, bl * 0.78); gg.add_child(nk); R.neck = nk
	var nl: float = P.neck
	_cyl(br * 0.5, br * 0.34, nl, M, Vector3(0, nl / 2.0, 0), nk); nk.rotation.x = P.na
	if S0.shape in ["horse", "stag", "griffin"]:
		var mn := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.06, nl * 0.95, br * 0.5); mn.mesh = bm; mn.material_override = MM; mn.position = Vector3(0, nl / 2.0, -br * 0.36); nk.add_child(mn)
	var hd := Node3D.new(); hd.position = Vector3(0, nl, 0); nk.add_child(hd); hd.rotation.x = -P.na - 0.55; R.head = hd
	var hl: float = P.head
	if P.get("beak", false):
		_ell(0.2, 0.2, 0.22, _m(Color("#f4f0e8")), Vector3(0, 0, 0.05), hd)
		var bk := _cyl(0.07, 0.0, 0.25, _m(Color("#e0a020")), Vector3(0, -0.04, 0.3), hd, 6); bk.rotation.x = PI / 2.0
	else:
		_ell(br * 0.5, br * 0.55, hl * 0.55, M, Vector3(0, 0, hl * 0.25), hd); _ell(br * 0.38, br * 0.4, hl * 0.42, M, Vector3(0, -0.05, hl * 0.7), hd)
		_ell(0.05, 0.05, 0.05, MH, Vector3(br * 0.18, -0.06, hl * 1.08), hd); _ell(0.05, 0.05, 0.05, MH, Vector3(-br * 0.18, -0.06, hl * 1.08), hd)
	var em := _m(Color("#b06aff") if S0.ab == "shadow" else Color("#0e0a08"))
	if S0.ab == "shadow": em.emission_enabled = true; em.emission = Color("#b06aff"); em.emission_energy_multiplier = 1.5
	for s in [-1.0, 1.0]: _ell(0.035, 0.035, 0.035, em, Vector3(s * br * 0.42, 0.06, hl * 0.45), hd)
	if P.ears:
		for s in [-1.0, 1.0]:
			var e := _cyl(0.06, 0.0, 0.2, M, Vector3(s * br * 0.3, br * 0.55, hl * 0.1), hd, 5); e.rotation.z = -s * 0.25
	if S0.get("horn", false):
		var hm := _m(Color("#ffe8a0")); hm.emission_enabled = true; hm.emission = Color("#ffd060"); hm.emission_energy_multiplier = 0.8
		var hn := Node3D.new(); hn.position = Vector3(0, br * 0.5, hl * 0.45); hn.rotation.x = 0.9; hd.add_child(hn); R.horn = hn
		_cyl(0.045, 0.0, 0.55, hm, Vector3.ZERO, hn, 8)
	if P.get("antlers", false):
		var am := _m(Color("#e8e0d0"))
		for s in [-1.0, 1.0]:
			var a := _cyl(0.03, 0.02, 0.6, am, Vector3(s * 0.15, br * 0.75, 0), hd); a.rotation.z = -s * 0.5
			for k in 3:
				var t := _cyl(0.02, 0.012, 0.25, am, Vector3(s * (0.22 + k * 0.08), br * 0.85 + k * 0.15, 0.04), hd); t.rotation = Vector3(-0.4, 0, -s * 1.1)
	if P.get("horns", false):
		for s in [-1.0, 1.0]:
			var h2 := _cyl(0.06, 0.0, 0.45, _m(Color("#e8e0d0")), Vector3(s * 0.16, br * 0.5, -0.05), hd, 6); h2.rotation = Vector3(-1.0, 0, -s * 0.3)
	# legs
	var L1: float = P.leg
	for hp in [[br * 0.55, bl * 0.62], [-br * 0.55, bl * 0.62], [br * 0.55, -bl * 0.6], [-br * 0.55, -bl * 0.6]]:
		var lg := Node3D.new(); lg.position = Vector3(hp[0], by - br * 0.35, hp[1]); gg.add_child(lg)
		_cyl(br * 0.36, br * 0.24, L1 * 0.55, M, Vector3(0, -L1 * 0.27, 0), lg)
		var kn := Node3D.new(); kn.position = Vector3(0, -L1 * 0.55, 0); lg.add_child(kn)
		_cyl(br * 0.22, br * 0.18, L1 * 0.48, MD, Vector3(0, -L1 * 0.24, 0), kn)
		_cyl(br * 0.2, br * 0.17, 0.1, MH if S0.shape in ["horse", "stag"] else MD, Vector3(0, -L1 * 0.48 - 0.04, 0), kn, 8)
		R.legs.append(lg); R.kn.append(kn)
	# tail
	var tl := Node3D.new(); tl.position = Vector3(0, by + br * 0.3, -bl - 0.05); gg.add_child(tl); R.tail = tl
	match P.tail:
		"hair": _cyl(0.12, 0.05, 0.9, MM, Vector3(0, -0.42, 0), tl); tl.rotation.x = -0.35
		"tuft": _cyl(0.06, 0.03, 0.35, M, Vector3(0, -0.15, 0), tl); _ell(0.1, 0.14, 0.1, MM, Vector3(0, -0.35, 0), tl); tl.rotation.x = -0.4
		"bushy": _ell(0.14, 0.5, 0.16, MM, Vector3(0, -0.38, 0), tl); tl.rotation.x = -0.9
		_:
			var par: Node3D = tl
			for i in 6:
				var s2 := Node3D.new(); s2.position = Vector3(0, 0, -0.28 if i > 0 else 0.0); par.add_child(s2)
				var seg := _cyl(0.12 * (1.0 - i / 6.0) + 0.03, 0.1 * (1.0 - i / 6.0) + 0.02, 0.3, M, Vector3(0, 0, -0.14), s2); seg.rotation.x = PI / 2.0
				if P.tail == "spike" and i == 5:
					var sp := _cyl(0.12, 0.0, 0.3, MM, Vector3(0, 0, -0.3), s2, 4); sp.rotation.x = -PI / 2.0
				par = s2; R.tailS.append(s2)
			tl.rotation.x = 0.25
	# wings
	if S0.has("wings") or (S0.shape == "dragon"):
		var bat: bool = S0.get("wings", "bat") == "bat"
		var wm := _m(mane if bat else Color("#f8f8f4")); wm.cull_mode = BaseMaterial3D.CULL_DISABLED
		for s in [-1.0, 1.0]:
			var w := Node3D.new(); w.position = Vector3(s * br * 0.75, by + br * 0.6, bl * 0.2); gg.add_child(w)
			var wi := MeshInstance3D.new(); wi.mesh = _wing_mesh(bat, s); wi.material_override = wm; w.add_child(wi)
			w.set_meta("s", s); R.wings.append(w)
	var sc: float = P.scale * float(c.get("size", 1.0)) * bk()
	root.scale = Vector3(sc, sc, sc)
	R.sc = sc
	Breed.dress(g, R, c)   # coat pattern, eyes, wings, crest, glow, growing up: from its genes
	return R


## the art-pack model for this kind ("mount:<kind>" in data/animal_looks.json), with the same R keys the code-built
## one has (root, g, wings, horn, ph, sc) plus pk (the PackBeast). {} when there is none: the code-built model is used.
static func _pack_model(c: Dictionary, g = null) -> Dictionary:
	var S0: Dictionary = SP[c.sp]; var P: Dictionary = SH[S0.shape]
	var k := "mount:" + str(c.sp)
	if not PackBeast.has_kind(k): return {}
	var K: Dictionary = PackBeast.looks().kinds[k]
	var G = Breed.genes(c)
	var pk := PackBeast.make(k, str(c.get("coat", S0.coats[0][1])), str(G.get("glow", "")), false)
	if pk == null: return {}
	pk.auto = false
	var root := Node3D.new(); var gg := Node3D.new(); root.add_child(gg); gg.add_child(pk)
	var R := {"root": root, "g": gg, "pk": pk, "legs": [], "kn": [], "wings": [], "tailS": [], "na": P.na, "big": S0.shape in ["dragon", "griffin"], "ph": randf() * 6.0}
	# your own horses wear the saddle and bridle; wild ones are bare
	if K.get("tack_owned", false) and (c.has("tamed") or G.get("p") != null):
		pk.set_gear("tack_saddle", true); pk.set_gear("tack_bridle", true)
	var head := pk.bone_pos("head")
	if K.get("horn", false) and head != Vector3.INF:
		var hm := _m(Color("#ffe8a0")); hm.emission_enabled = true; hm.emission = Color("#ffd060"); hm.emission_energy_multiplier = 0.8
		var hn := Node3D.new()
		var cone := _cyl(0.05, 0.0, 0.62, hm, Vector3(0, 0.31, 0), hn, 8)
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if pk.attach("head", hn, Transform3D(Basis(Vector3.RIGHT, 0.95), head + Vector3(0, 0.16, 0.1))) != null: R.horn = hn
		else: hn.free()
	if K.has("wings"):
		var sp2 := pk.bone_pos(str(K.wings))
		var wm := _m(Color("#f8f8f4")); wm.cull_mode = BaseMaterial3D.CULL_DISABLED
		for s in [-1.0, 1.0]:
			if sp2 == Vector3.INF: break
			var w := Node3D.new()
			var wi := MeshInstance3D.new(); wi.mesh = _wing_mesh(S0.get("wings", "bat") == "bat", s); wi.material_override = wm; w.add_child(wi)
			var hold := pk.attach(str(K.wings), w, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.9), sp2 + Vector3(s * 0.22, 0.18, 0.1)))
			if hold == null: w.free(); continue
			w.set_meta("s", s); R.wings.append(w)
	var sc: float = float(K.get("scale", 0.55)) * float(c.get("size", 1.0)) * bk()
	root.scale = Vector3(sc, sc, sc)
	R.sc = sc
	Breed.dress(g, R, c)   # wings, horn, body width, glow, growing up: from its genes
	pk.parent_k = root.scale.x
	return R


## mounts and animals are drawn this much bigger than their old 0.55-of-life size (data/stature.json beast_k; looks only)
static func bk() -> float:
	return Player._stat("beast_k", 1.0)


## the rider's seat on a pack model, in the creature's root space scaled to the world; Vector3.INF for code-built ones
static func pack_seat(R: Dictionary) -> Vector3:
	if not R.has("pk") or not is_instance_valid(R.pk): return Vector3.INF
	return (R.pk as PackBeast).seat() * R.root.scale.x


## moving the parts (port of rAnim): walk, gallop, stand, graze, buck and fly
static func anim(R: Dictionary, dt: float, spd: float, mode: String, t: float, rid := false) -> void:
	if R.has("pk"):
		# a pack model: its clips do the walking, galloping, grazing, bucking and flying
		R.ph = float(R.ph) + dt * (2.0 + spd * 2.2)
		var pk: PackBeast = R.pk
		pk.parent_k = R.root.scale.x; pk.speed = spd
		pk.state = {"graze": "eat", "buck": "buck", "fly": "fly"}.get(mode, "")
		for w in R.wings:
			var s0: float = w.get_meta("s")
			w.rotation.z = s0 * sin(t * 7.0) * 0.7 if mode == "fly" else s0 * (0.18 + sin(t * 1.3) * 0.03)
			w.rotation.y = 0.0 if mode == "fly" else s0 * 1.3
		return
	var gk: float = min(1.0, spd / 4.0)
	R.ph = float(R.ph) + dt * (2.0 + spd * 2.2)
	var ph: float = R.ph
	var amp := 0.25 + gk * 0.55
	var off: Array = [0.0, 0.35, PI, PI + 0.35] if gk > 0.55 else [0.0, PI, PI, 0.0]
	for i in R.legs.size():
		R.legs[i].rotation.x = sin(ph + off[i]) * amp if spd > 0.15 else 0.0
		R.kn[i].rotation.x = max(0.0, -sin(ph + off[i] - 0.6)) * amp * 1.2 if spd > 0.15 else 0.0
	var na: float = R.na
	R.neck.rotation.x = (min(1.3, na + (0.6 if R.big else 0.45)) if rid else na) + (sin(ph * 2.0) * 0.06 * (0.5 + gk) if spd > 0.15 else (0.9 if mode == "graze" else sin(t * 0.7) * 0.03))
	R.tail.rotation.z = sin(t * 2.3 + ph * 0.1) * (0.15 if spd > 0.15 else 0.3)
	for i in R.tailS.size(): R.tailS[i].rotation.y = sin(t * 2.0 + i * 0.7) * 0.12
	var fly := mode == "fly"
	for w in R.wings:
		var s: float = w.get_meta("s")
		w.rotation.z = s * sin(t * 7.0) * 0.7 if fly else s * (0.18 + sin(t * 1.3) * 0.03)
		w.rotation.y = 0.0 if fly else s * 1.3
	R.g.rotation.x = sin(t * 9.0) * 0.35 if mode == "buck" else 0.0
	R.g.position.y = sin(t * 3.0) * 0.03 / max(0.01, float(R.sc)) if fly else 0.0
	if R.has("halo"): R.halo.rotation.y += dt * 1.5


# ---------------------------------------------------------------- the world's creatures

func night() -> bool:
	var td: float = g.sky.tod if g.sky else 0.25
	return td > 0.6 and td < 0.97


func open_here() -> bool:
	return g.in_wild and not g.in_cave and not Wild.deep and g.realm_world.in_dun == ""


func clear() -> void:
	if not ride.is_empty(): dismount(true)
	for w in list: w.R.root.queue_free()
	list = []; near_w = null


func add(c: Dictionary, x: float, z: float, mine := false) -> Dictionary:
	var R := model(c, g); add_child(R.root)
	var w := {"c": c, "R": R, "x": x, "z": z, "yaw": randf() * TAU, "mode": "idle", "wt": 0.0, "tx": null, "tz": null, "flee": 0.0, "mine": mine}
	R.root.position = Vector3(x, Wild.gy(x, z), z)
	list.append(w)
	return w


func _remove(w: Dictionary) -> void:
	list.erase(w)
	if is_instance_valid(w.R.root): w.R.root.queue_free()
	if near_w == w: near_w = null


func _near_water(x: float, z: float) -> bool:
	for k in 16:
		var b := k / 16.0 * TAU
		if g.wild.in_water(x + cos(b) * 8.0, z + sin(b) * 8.0): return true
	return false


func tick(dt: float) -> void:
	wind_tick(dt)
	grow_t += dt
	if grow_t >= 20.0: Breed.grow_tick(g, grow_t); grow_t = 0.0
	foe_t -= dt
	if foe_t <= 0.0:
		foe_t = 0.5; foe_near = false
		for e in g.enemies:
			if e.aggro and Vector2(e.x - g.player.x, e.z - g.player.z).length() < 10.0: foe_near = true; break
	if not open_here():
		if not list.is_empty() or not ride.is_empty(): clear()
		return
	var p = g.player
	spawn_t -= dt
	if spawn_t <= 0.0:
		spawn_t = 9.0
		for w in list.duplicate():
			if w != ride.get("w") and Vector2(w.x - p.x, w.z - p.z).length() > 130.0: _remove(w)
		if list.size() < 4: _spawn(p)
	var t: float = g.time
	near_w = null; var nd := 2.4
	for w in list.duplicate():
		if not ride.is_empty() and w == ride.w: continue
		var dx: float = w.x - p.x; var dz: float = w.z - p.z; var d := Vector2(dx, dz).length()
		var rare: bool = float(SP[w.c.sp].w) < 5.0
		var scary = d < (9.0 if rare else 5.0) and (not ride.is_empty() or p.dash_t > 0.0 or p.swing > 0.0 or p.lswing > 0.0)
		if scary: w.flee = 4.0
		var sp := 0.0
		var tx = w.tx; var tz = w.tz
		if w.flee > 0.0:
			w.flee -= dt; tx = w.x + dx / max(d, 0.01) * 10.0; tz = w.z + dz / max(d, 0.01) * 10.0; sp = float(w.c.spd) * 2.4
		else:
			w.wt -= dt
			if w.wt <= 0.0 or tx == null:
				w.wt = 4.0 + randf() * 7.0; w.mode = "graze" if randf() < 0.4 else "walk"
				w.tx = w.x + (randf() - 0.5) * 16.0; w.tz = w.z + (randf() - 0.5) * 16.0; tx = w.tx; tz = w.tz
			sp = 1.1 if w.mode == "walk" else 0.0
		if sp > 0.0:
			var ex: float = tx - w.x; var ez: float = tz - w.z; var el := Vector2(ex, ez).length()
			if el > 0.4:
				var nx: float = w.x + ex / el * sp * dt; var nz: float = w.z + ez / el * sp * dt
				if (not g.wild.is_wall(nx, nz) and not g.wild.in_water(nx, nz)) or SP[w.c.sp].ab == "water":
					w.x = nx; w.z = nz; w.yaw = atan2(ex, ez)
				else: w.wt = 0.0; w.tx = null
			else: sp = 0.0
		var R: Dictionary = w.R
		R.root.position = Vector3(w.x, Wild.gy(w.x, w.z), w.z)
		R.root.rotation.y = lerp_angle(R.root.rotation.y, w.yaw, min(1.0, dt * 4.0))
		anim(R, dt, sp, "walk" if sp > 0.0 else ("graze" if w.mode == "graze" else "idle"), t + float(R.ph))
		if ride.is_empty() and d < nd and not w.mine and not g.dun.seg_wall(p.x, p.z, w.x, w.z): nd = d; near_w = w
	_ride_tick(dt)


func _spawn(p) -> void:
	var a := randf() * TAU; var r := 35.0 + randf() * 45.0
	var x: float = p.x + cos(a) * r; var z: float = p.z + sin(a) * r
	var lk := Wild.land_at(x, z)
	if lk == "sea" or g.wild.is_wall(x, z) or g.wild.in_water(x, z): return
	var nw := _near_water(x, z)
	var opts: Array = []
	for k in SP:
		if lk in SP[k].lands and (not SP[k].get("water", false) or nw) and ((k != "panther" and not SP[k].get("night", false)) or night()): opts.append(k)
	if opts.is_empty(): return
	var T := 0.0
	for k in opts: T += float(SP[k].w)
	var q := randf() * T; var pick: String = opts[0]
	for k in opts:
		q -= float(SP[k].w)
		if q <= 0.0: pick = k; break
	var herd := 2 + randi() % 2 if pick == "horse" and randf() < 0.5 else 1
	for i in herd: add(roll(pick), x + i * 1.6, z + (i % 2) * 1.4)


## put one of the wild creatures right in front of you (tests and screenshots)
func spawn_near(k: String, d := 1.6) -> Dictionary:
	var p = g.player
	return add(roll(k), p.x - sin(p.yaw) * d, p.z - cos(p.yaw) * d)


# ---------------------------------------------------------------- riding

func riding() -> bool: return not ride.is_empty()
func taming() -> bool: return not ride.is_empty() and ride.tame


## the spot (dx, dz) from you, or your own when a wall is in the way (a house's is thinner than a step, and you'd be stuck in it)
func _spot(dx: float, dz: float) -> Vector2:
	var p = g.player
	if g.dun.seg_wall(p.x, p.z, p.x + dx, p.z + dz) or g.dun.collide(p.x + dx, p.z + dz, p.RADIUS): return Vector2(p.x, p.z)
	return Vector2(p.x + dx, p.z + dz)


func mount(w: Dictionary, tame: bool) -> void:
	if not ride.is_empty(): return
	if not g.in_wild: g.say("You can only ride out in the world."); return
	var p = g.player
	p.x = w.x; p.z = w.z; p.yaw = w.R.root.rotation.y + PI; p.jy = 0.0; p.vy = 0.0
	if p.mv: p.mv.cl = {}; p.mv.wr = {}; p.mv.gl = {}; p.mv.sl = 0.0
	ride = {"w": w, "c": w.c, "tame": tame, "b": 0.0, "v": 0.0, "trust": 0.0, "t": 0.0, "sp": 0.0, "lx": p.x, "lz": p.z, "br": 0.0, "bt": 0.0}
	near_w = null
	wing = wing_max()
	Sfx.play("dash", -10.0, 0.8)
	g.shake(0.3)
	if tame: g.say("You leap onto the %s! It bucks: keep your balance with {key:lean} until it trusts you." % SP[w.c.sp].n, Color("#ffd27a"))
	else:
		g.say("You ride the %s. Press {key:mount} to get down." % w.c.name, Color("#ffd27a"))
		if SP[w.c.sp].ab != "": g.say(AB[SP[w.c.sp].ab] + ".", Color("#7de0ff"))


func dismount(quiet := false) -> void:
	if ride.is_empty(): return
	var p = g.player
	if p.jy > 1.2 and not quiet: g.say("Land first."); return
	var w: Dictionary = ride.w
	ride = {}
	if w.mine:
		_remove(w)
		if not quiet: g.say("The %s trots home to the stable. Press {key:mount} to call it again." % w.c.name)
	else: w.flee = 5.0
	var at := _spot(cos(p.yaw) * 0.9, -sin(p.yaw) * 0.9)
	p.x = at.x; p.z = at.y


func tame_done() -> void:
	var c: Dictionary = ride.c
	ride.tame = false
	c.tamed = Time.get_unix_time_from_system()
	var where := store(c)
	g.say("Tamed! The " + c.name + (" joins your %s." % where if where != "" else " trusts you, but you have no stable with room. It will leave when you get down."), Color("#ffe8a0"))
	Sfx.play("stairs"); g.shake(0.5)
	g.fx_ring(Vector3(g.player.x, Wild.gy(g.player.x, g.player.z) + 0.1, g.player.z), 2.0, Color("#ffe8a0"))
	if where != "": ride.w.mine = true; rhc().act = c.id
	if ride.w.R.has("pk") and PackBeast.looks().kinds.get("mount:" + str(c.sp), {}).get("tack_owned", false):
		ride.w.R.pk.set_gear("tack_saddle", true); ride.w.R.pk.set_gear("tack_bridle", true)   # saddled now it's yours
	g.life.tames = int(g.life.get("tames", 0)) + 1
	if g.spec: g.spec.on_tame()
	Skills.give_xp(g, 20.0 * float(SP[c.sp].tame))


func throw_off() -> void:
	var p = g.player; var w: Dictionary = ride.w
	ride = {}
	p.hp -= p.max_hp * 0.06; g.shake(0.8); g.feel.on_hurt(p.max_hp * 0.06)
	Sfx.play("roar", -8.0)
	var at := _spot(cos(p.yaw) * 1.4, -sin(p.yaw) * 1.4)
	p.x = at.x; p.z = at.y
	w.flee = 6.0
	g.say("The %s throws you off! It runs, but it will calm down. Try again." % SP[w.c.sp].n, Color("#ff9a7a"))


## V: call your active mount out in the world, or get down
func call_mount() -> void:
	if not ride.is_empty(): dismount(); return
	var C := rhc()
	var a := find_owned(C.act)
	if a.is_empty():
		var any = C.horse[0] if not C.horse.is_empty() else (C.beast[0] if not C.beast.is_empty() else null)
		if any == null:
			g.say("Your stables are empty. Tame a creature out in the world: walk up to it and press {key:use}." if C.stab.get("horse", false) or C.stab.get("beast", false)
				else "Build a stable with the Stablemaster in Aldmoor, then tame a horse out in the world.")
			return
		C.act = any.id; a = find_owned(C.act)
	if not Breed.grown(g, a.c):
		var grownup = null
		for o in Breed.all(g):
			if Breed.grown(g, o.c): grownup = o.c; break
		if grownup == null: g.say("The %s is too young to ride." % a.c.name); return
		C.act = grownup.id; a = find_owned(C.act)
	if not open_here(): g.say("Call your mount out in the open world."); return
	var p = g.player
	var at := _spot(sin(p.yaw) * 1.5, cos(p.yaw) * 1.5)
	var w := add(a.c, at.x, at.y, true)
	w.R.root.rotation.y = p.yaw + PI
	Sfx.play("dash", -12.0, 0.6)
	g.dust(w.x, w.z, 10)
	mount(w, false)


func flyer() -> bool:
	return not ride.is_empty() and not ride.tame and SP[ride.c.sp].ab in ["fly", "fire"]


## flight endurance in seconds of climbing (brdFenMax, in the port's quarter scale): the creature's genes, the
## Flying mastery, gear and temperament
func wing_max() -> float:
	var L: int = g.player.mv.L("fly") if g.player.mv else 0
	var fen := 55.0
	var tmp := ""
	if not ride.is_empty():
		var G = Breed.genes(ride.c); fen = float(G.st.get("fen", 55)); tmp = G.tmp
	var sky := 1.15 if g.player.mv and g.player.mv.S().sec.has("sky") else 1.0   # Skybound (a ring course, Part 51)
	return (40.0 + fen * 1.2) * (g.player.mv.f("fend") if g.player.mv else 1.0) * (1.0 + 0.04 * L) * (1.1 if tmp == "independent" else 1.0) * sky / 4.0


## how riding changes speed (rSpd), gravity (rGrav) and the camera (rCam)
func spd() -> float:
	if ride.is_empty(): return 1.0
	if ride.tame: return 0.0
	var S0: Dictionary = SP[ride.c.sp]
	var o := find_owned(ride.c.id) if ride.w.mine else {}
	var v: float = float(ride.c.spd) * (1.0 + 0.12 * (float(o.c.get("bond", 0.0)) if not o.is_empty() else 0.0))
	v *= ride_k()   # riding is clearly faster than sprinting (data/mounts.json _ride)
	v *= 1.0 + Skills.skill(g, "tam") * 0.002
	if S0.ab == "night" and night(): v *= 1.3
	if S0.ab == "sand" and Wild.land_at(g.player.x, g.player.z) == "desert": v *= 1.25
	if S0.ab == "water" and g.player.swim: v *= 1.8
	var G = Breed.genes(ride.c)
	if G.tmp == "playful" and float(ride.c.get("bond", 0.0)) > 0.5: v *= 1.05
	if G.tmp == "nervous": v *= 1.06
	if G.tmp == "aggressive" and foe_near: v *= 1.08
	if S0.get("night", false) and night(): v *= 1.15
	if flyer() and g.player.jy > 0.5:
		var W := wind_at(g.player.x, g.player.z, g.player.jy)
		v *= (0.82 + float(G.st.fsp) / 100.0 * 0.45) * (1.0 + (W.x * -sin(g.player.yaw) + W.z * -cos(g.player.yaw)) * 0.06 * (1.0 - wind_res(ride.c)))
	else: v *= 0.95 + float(G.st.acc) / 100.0 * 0.1
	return v


## every mount's pace, times this (data/mounts.json _ride.speed_k; a tamed horse went 4.7 m/s against your 4.96 sprint)
static var _rk := -1.0
static func ride_k() -> float:
	if _rk < 0.0:
		var f := FileAccess.open("res://data/mounts.json", FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f != null else null
		_rk = float((d.get("_ride", {}) as Dictionary).get("speed_k", 1.0)) if d is Dictionary else 1.0
	return _rk


## a protective creature shields you a little
func hurt_mul() -> float:
	return 0.92 if not ride.is_empty() and not ride.tame and Breed.genes(ride.c).tmp == "protective" else 1.0


func grav() -> float:
	if ride.is_empty(): return 1.0
	if ride.tame: return 3.0
	if flyer(): return 0.0 if g.player.jy > 0.02 else 1.0
	return 1.0 / float(ride.c.jmp)


func cam_h() -> float:
	if ride.is_empty(): return 0.0
	var P: Dictionary = SH[SP[ride.c.sp].shape]
	var top: float = (P.by + P.br) * P.scale * float(ride.c.get("size", 1.0)) * bk()
	var ps := pack_seat(ride.w.R)
	if ps != Vector3.INF: top = ps.y - 0.075   # the pack model's own saddle height (socket_rider)
	# the rider's eye above the creature's back (higher over horns or a beak), never below your seated body's own eye
	var eye: float = top + Player._stat("ride_lift", 0.55) + (0.25 if P.get("horns", false) or P.get("beak", false) else 0.0)
	eye = maxf(eye, seat_h() + (1.667 - 0.916) * Player._stat("body_k", 0.78) + 0.1)
	var h: float = maxf(0.3, eye - Player.EYE)
	if ride.tame: h += abs(sin(ride.t * 9.0)) * 0.18
	else: h += abs(sin(float(ride.w.R.ph))) * 0.05 * min(1.0, ride.sp / 4.0)
	return h


func seat_h() -> float:
	if ride.is_empty(): return 0.0
	var ps := pack_seat(ride.w.R)
	if ps != Vector3.INF: return ps.y - Player._stat("seat_drop", 0.27)   # the rider's hips just under the pack model's socket_rider
	var P: Dictionary = SH[SP[ride.c.sp].shape]
	return (P.by + P.br * 0.7) * P.scale * float(ride.c.get("size", 1.0)) * bk() - 0.12


func cam_roll() -> float:
	if ride.is_empty() or not ride.tame: return 0.0
	return ride.b * 0.35 + sin(ride.t * 11.0) * 0.05


func dmg_mul() -> float:
	return 1.15 if not ride.is_empty() and not ride.tame and SP[ride.c.sp].ab == "fang" else 1.0


func _ride_tick(dt: float) -> void:
	if ride.is_empty(): return
	var p = g.player; var w: Dictionary = ride.w; var S0: Dictionary = SP[ride.c.sp]
	if p.swim and S0.ab != "water" and not flyer(): dismount(true); g.say("The water is too deep to ride through."); return
	ride.t += dt
	var mvd = Vector2(p.x - ride.lx, p.z - ride.lz).length() / max(dt, 0.001)
	ride.lx = p.x; ride.lz = p.z
	ride.sp += (min(12.0, mvd) - ride.sp) * min(1.0, dt * 6.0)
	if ride.tame:
		var tam: int = Skills.skill(g, "tam")
		var hard: float = S0.tame / 6.0 * max(0.4, 1.0 - tam * 0.004)
		ride.v += ((randf() - 0.5) * 4.5 * hard + sin(ride.t * 1.7) * 1.4 * hard) * dt
		ride.v *= pow(0.25, dt)
		var lean: float = force_lean + p.pad_move.y
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if p.key(KEY_A): lean -= 1.0
			if p.key(KEY_D): lean += 1.0
		ride.v += lean * 5.5 * dt
		ride.b += ride.v * dt
		ride.trust += dt / S0.tame * (1.25 if abs(ride.b) < 0.4 else 0.6)
		if abs(ride.b) >= 1.0: throw_off(); return
		if ride.trust >= 1.0: tame_done()
	else:
		if w.mine:
			var o := find_owned(ride.c.id)
			if not o.is_empty():
				var tk: float = {"loyal": 1.3, "curious": 1.15, "independent": 0.75}.get(Breed.genes(o.c).tmp, 1.0)
				o.c.bond = min(1.0, float(o.c.get("bond", 0.0)) + dt / 1800.0 * tk)
		if S0.ab == "heal":
			p.mend(p.max_hp * 0.02 * dt); p.burn = 0.0; p.pT = 0.0
		if S0.ab == "shadow":
			for e in g.enemies:
				if e.aggro and Vector2(e.x - p.x, e.z - p.z).length() > 5.0 and not e.m.get("boss", false): e.aggro = false
		ride.br -= dt
		if S0.ab in ["fire", "frost"] and p.swing >= 0.2499 and ride.br <= 0.0: ride.br = 0.5; breath(S0.ab)   # (try_fire sets swing to 0.25 this same frame: ">" never fired)
	# flight: hold Space to climb on wing endurance, let go to glide down
	if flyer():
		var up: bool = p.space_held or force_up
		var G = Breed.genes(ride.c)
		var P0: Dictionary = SH[S0.shape]
		var mx := wing_max()
		if p.jy > 0.02:
			var ceil_y := 70.0 if S0.shape == "roc" else 45.0   # a roc climbs higher
			var want := -2.2
			if up and wing > 0.0: want = 0.0 if p.jy > ceil_y else 6.0; wing = max(0.0, wing - dt)
			elif up:
				want = -1.4
				if g.time - tired_t > 6.0: tired_t = g.time; g.say("The %s is spent and can only glide. Land and let it rest." % ride.c.name, Color("#ff9a7a"))
			else: wing = min(mx, wing + 0.5 * dt)
			if P0.get("hover", false) and not up: want = maxf(want, -0.6)   # an aetherwing hangs in the air
			p.vy += (want - p.vy) * min(1.0, dt * 3.0)
			# wind pushes things in the air, less a steady flyer; warm air lifts
			var W := wind_at(p.x, p.z, p.jy)
			var k := (1.0 - wind_res(ride.c)) * (1.2 if G.tmp == "nervous" else 1.0)
			if k > 0.0: g.dun.move(p, W.x * k * 1.6 * dt, W.z * k * 1.6 * dt, p.RADIUS)
			if W.up != 0.0:
				p.vy += W.up * (k if W.up < 0.0 else 1.0) * dt * 2.2
				if W.up > 0.0 and p.mv and p.mv.L("fly") >= 6: wing = min(mx, wing + 2.0 * dt)
			# turning: a roc swings round slowly, a skyreaver on a pin
			var rate := (1.5 + float(G.st.turn) / 100.0 * 4.2) * (1.15 if p.mv and p.mv.L("fly") >= 3 else 1.0)
			if last_yaw != INF:
				var d := wrapf(p.yaw - last_yaw, -PI, PI)
				if absf(d) > rate * dt: p.yaw = last_yaw + signf(d) * rate * dt
			last_yaw = p.yaw
			if p.mv: p.mv.xp("fly", dt * 3.0)
		else: wing = min(mx, wing + dt * 8.0); last_yaw = INF
	# the creature under you
	var R: Dictionary = w.R
	w.x = p.x; w.z = p.z
	var P: Dictionary = SH[S0.shape]
	var fw: float = P.bl * P.scale * bk() * 0.35
	var ps := pack_seat(R)
	if ps != Vector3.INF: fw = ps.z   # the saddle right under you (the body is turned round, so its +z is your forward; -ps.z put the saddle twice its offset behind you)
	R.root.position = Vector3(p.x + sin(p.yaw) * fw, Wild.gy(p.x, p.z) + p.jy, p.z + cos(p.yaw) * fw)
	R.root.rotation.y = p.yaw + PI
	var fl = flyer() and p.jy > 0.5
	anim(R, dt, 0.0 if ride.tame else ride.sp, "buck" if ride.tame else ("fly" if fl else "walk"), g.time, true)
	if not ride.tame and ride.sp > 4.0:
		ride.bt -= dt
		if ride.bt <= 0.0: ride.bt = 0.25; g.dust(p.x, p.z, 2); Sfx.play("hit", -26.0, 0.5)


var force_up := false
var force_mut := ""          # tests: the next young one gets this mutation
var tired_t := -99.0
var last_yaw := INF
var foe_near := false
var foe_t := 0.0
var grow_t := 0.0
var wnd := {"x": 0.0, "z": 0.0, "tx": 0.4, "tz": 0.2, "t": 0.0, "storm": false}


# ---------------------------------------------------------------- wind (WNDV): one wind for the whole sky; it only touches things in the air

func wind_tick(dt: float) -> void:
	var W := wnd
	W.t -= dt
	if W.t <= 0.0:
		W.t = 30.0 + randf() * 25.0
		W.storm = g.sky != null and str(g.sky.weather) == "storm"
		var s := 1.5 + randf() * 0.9 if W.storm else 0.25 + randf() * 0.9
		var a := randf() * TAU
		W.tx = cos(a) * s; W.tz = sin(a) * s
	var k := minf(1.0, dt * 0.25)
	W.x += (W.tx - W.x) * k; W.z += (W.tz - W.z) * k


## the wind where you are: stronger up high, lifted over thermals, pulled down over water in a storm
func wind_at(x: float, z: float, y: float) -> Dictionary:
	var alt := 0.5 + minf(1.5, y / 30.0)
	var up := 0.0
	var mv = g.player.mv
	if mv:
		for C in mv.thermals:
			var d := Vector2(x - C.x, z - C.z).length()
			if d < C.r and y < C.top: up = C.lift * (1.0 - d / C.r * 0.5); break
	if up == 0.0 and wnd.storm and y > 2.0 and g.in_wild and g.wild.in_water(x, z): up = -1.6
	return {"x": wnd.x * alt, "z": wnd.z * alt, "up": up}


func wind_res(c: Dictionary) -> float:
	var G = Breed.genes(c)
	var r := float(G.st.get("wres", 0)) / 100.0
	if c.sp == "dragon": r += 0.1 if str(c.name).begins_with("Obsidian") else -0.08
	if G.tmp == "calm": r += 0.1
	if g.player.mv: r += 0.02 * g.player.mv.L("fly")
	return clampf(r, 0.0, 0.95)


func wind_name() -> String:
	var s := Vector2(wnd.x, wnd.z).length()
	var a := atan2(wnd.x, -wnd.z)
	var d: String = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][posmod(roundi(a / (PI / 4.0)), 8)]
	return ("light" if s < 0.5 else ("fresh" if s < 1.2 else ("strong" if s < 1.8 else "storm"))) + " wind to the " + d


## dragon breath: a cone of fire or ice in front of you
func breath(kind: String) -> void:
	var p = g.player
	var fx := -sin(p.yaw); var fz := -cos(p.yaw)
	var base := 20.0
	if not p.weapons.is_empty(): base = max(10.0, p.w_dmg(p.weapons[p.cur]) * 1.4)
	var W := {"name": "ability", "elems": [kind], "pat": "nova"}
	for e in g.enemies.duplicate():
		if e.hp <= 0.0 or e.dormant: continue
		var dx: float = e.x - p.x; var dz: float = e.z - p.z; var dd := Vector2(dx, dz).length()
		if dd > 7.5 or dd < 0.01: continue
		if (dx * fx + dz * fz) / dd < 0.72: continue
		e.set_meta("pw_hit", true); g.hit(e, base, W, true)   # (its breath is your doing)
	var col := Color("#ff7a2a") if kind == "fire" else Color("#9fe4ff")
	var y = Wild.gy(p.x, p.z) + p.jy + 0.7
	for i in range(1, 6): g.fx_ring(Vector3(p.x + fx * i * 1.3, y, p.z + fz * i * 1.3), 0.35 + i * 0.12, col)
	Sfx.play("roar" if kind == "fire" else "dash", -14.0, 1.3)


# ---------------------------------------------------------------- the HUD while riding

func hud_draw(h, V: Vector2) -> void:
	if ride.is_empty(): return
	var S0: Dictionary = SP[ride.c.sp]
	if ride.tame:
		var w := minf(420.0, V.x * 0.8); var x := V.x / 2.0 - w / 2.0; var y := V.y - 200.0
		h._txt(Vector2(V.x / 2.0, y), "Taming the %s  ·  trust %d%%" % [S0.n, roundi(ride.trust * 100.0)], 16, Color("#efe6d6"), HORIZONTAL_ALIGNMENT_CENTER, 0)
		h.draw_rect(Rect2(x, y + 8, w, 12), Color(0, 0, 0, 0.6)); h.draw_rect(Rect2(x + 2, y + 10, (w - 4) * min(1.0, ride.trust), 8), Color("#e8c050"))
		var by := y + 26.0
		for i in 5:
			var cc: Color = [Color("#c0302a"), Color("#3a3a30"), Color("#2a5a2a"), Color("#3a3a30"), Color("#c0302a")][i]
			h.draw_rect(Rect2(x + w * i / 5.0, by, w / 5.0, 16), cc)
		h.draw_rect(Rect2(x, by, w, 16), Color("#6a4a26"), false, 2.0)
		var nx: float = x + w * (0.5 + clampf(ride.b, -1.0, 1.0) * 0.5)
		h.draw_rect(Rect2(nx - 3, by - 4, 6, 24), Color.WHITE)
		h._txt(Vector2(V.x / 2.0, by + 34), Final.keys("Keep the needle in the green with {key:lean}"), 12, Color("#c8bca8"), HORIZONTAL_ALIGNMENT_CENTER, 0)
		return
	var line := "Riding %s  ·  %d%% speed  ·  %s to get down" % [ride.c.name, roundi(spd() * 100.0), Final.key_name("mount")]
	h._txt(Vector2(V.x / 2.0, V.y - (164.0 if flyer() else 140.0)), line, 14, Color("#ffe8c0"), HORIZONTAL_ALIGNMENT_CENTER, 0)
	if flyer():   # (all of it above the chosen slot's name and the EXP that floats up)
		var ww := 200.0; var x2 := V.x / 2.0 - ww / 2.0; var y2 := V.y - 156.0
		h.draw_rect(Rect2(x2, y2, ww, 6), Color(0, 0, 0, 0.6))
		h.draw_rect(Rect2(x2 + 1, y2 + 1, (ww - 2) * wing / wing_max(), 4), Color("#bfe8ff") if wing > 3.0 else Color("#ff9a7a"))
		h._txt(Vector2(V.x / 2.0, y2 + 20), "Endurance %d%%  ·  %d m up  ·  %s" % [roundi(wing / maxf(0.01, wing_max()) * 100.0), roundi(g.player.jy), wind_name()], 11, Color("#bfe8ff"), HORIZONTAL_ALIGNMENT_CENTER, 0)
