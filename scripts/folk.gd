class_name Folk
extends Node3D
## A townsperson, guard, ruler, soldier or keeper: a low-poly jointed body (in the spirit of the JS FDBody/FDRig
## skinned people), built from shared box meshes on a node rig (hips, spine, head, shoulders, elbows, hips, knees)
## and animated procedurally: idle breathing, walking when it moves, a wave when you come close, an attack swing.
## Meshes and materials are shared by everyone, so a crowd costs only draw calls.

const OUTFITS := {
	# kind: shirt, trousers, extra
	"villager": {"shirt": "#7a5a3a", "pants": "#4a3a2a", "hat": ""},
	"merchant": {"shirt": "#c9a24a", "pants": "#4a3a2a", "hat": "cap", "apron": true},
	"robe": {"shirt": "#4a2a6a", "pants": "#4a2a6a", "hat": "hood", "robe": true},
	"guard": {"shirt": "#8a8e98", "pants": "#3a3d45", "hat": "helm", "spear": true},
	"knight": {"shirt": "#a8acb4", "pants": "#4a4c52", "hat": "helm", "sword": true},
	"noble": {"shirt": "#6e1616", "pants": "#2a1a1a", "hat": "crown", "cape": true},
	"soldier": {"shirt": "#3a6ad0", "pants": "#2a2a30", "hat": "helm", "sword": true},
	"archer": {"shirt": "#3a6ad0", "pants": "#2a2a30", "hat": "hood", "bow": true},
}
const SKINS := ["#f0c8a0", "#d8a878", "#b07850", "#8a5a38", "#f4d4b8"]

static var _box_cache := {}
static var _mat_cache := {}

var parts := {}           # pivot name -> Node3D
var ph := 0.0
var walk := 0.0           # 0..1, how much it's walking
var wave_t := 0.0
var wave_cd := 0.0
var atk_t := 0.0
var _last := Vector3.INF
var player_ref = null     # something with x and z, to wave at and look toward
var look := true
var sit := false            # in the saddle (third person while riding)


static func _box(s: Vector3) -> BoxMesh:
	var k := "%.3f_%.3f_%.3f" % [s.x, s.y, s.z]
	if not _box_cache.has(k):
		var b := BoxMesh.new(); b.size = s; _box_cache[k] = b
	return _box_cache[k]


static func _mat(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if not _mat_cache.has(k):
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.9; _mat_cache[k] = m
	return _mat_cache[k]


## a new person. kind: one of OUTFITS; main/trim recolour the outfit (a prince's colours, a station's colours)
static func make(kind: String, main := "", trim := "", scale_k := 1.0, seed := 0) -> Folk:
	var f := Folk.new()
	f._build(kind, main, trim, scale_k, seed)
	return f


## surf: what it's made of (the original's cloth, leather and metal tiles: linen, wool, mail, plate, skin, hair...)
func _piece(par: Node3D, s: Vector3, p: Vector3, c: Color, surf := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = _box(s); mi.material_override = Art.cloth(surf, c) if surf != "" else _mat(c); mi.position = p; par.add_child(mi)
	return mi


func _pivot(par: Node3D, name: String, p: Vector3) -> Node3D:
	var n := Node3D.new(); n.name = name; n.position = p; par.add_child(n); parts[name] = n
	return n


func _build(kind: String, main: String, trim: String, k: float, seed: int) -> void:
	var O: Dictionary = OUTFITS.get(kind, OUTFITS.villager)
	var top: String = {"villager": "wool", "merchant": "linen", "robe": "wool", "guard": "mail", "knight": "plate", "noble": "wool", "soldier": "mail", "archer": "dleather"}.get(kind, "linen")
	var arm_s: String = {"knight": "plate", "guard": "mail", "soldier": "mail"}.get(kind, top)
	var rng := RandomNumberGenerator.new(); rng.seed = seed if seed != 0 else randi()
	var skin := Color(SKINS[rng.randi() % SKINS.size()])
	var shirt := Color(main) if main != "" else Color(O.shirt)
	var pants := Color(O.pants)
	var tr := Color(trim) if trim != "" else shirt.lightened(0.35)
	var hair = [Color("#2a1a10"), Color("#5a3a1a"), Color("#c8a060"), Color("#888888"), Color("#1a1a1a")][rng.randi() % 5]
	scale = Vector3(k, k, k)
	ph = rng.randf() * TAU
	var hips := _pivot(self, "hips", Vector3(0, 0.92, 0))
	_piece(hips, Vector3(0.36, 0.14, 0.2), Vector3(0, 0, 0), pants, "twill")
	var spine := _pivot(hips, "spine", Vector3(0, 0.07, 0))
	_piece(spine, Vector3(0.4, 0.5, 0.22), Vector3(0, 0.25, 0), shirt, top)
	_piece(spine, Vector3(0.42, 0.06, 0.24), Vector3(0, 0.02, 0), tr, "leather")            # belt
	if O.get("apron", false): _piece(spine, Vector3(0.3, 0.45, 0.02), Vector3(0, 0.12, 0.12), Color("#e8e0d0"), "linen")
	if O.get("robe", false): _piece(hips, Vector3(0.42, 0.62, 0.26), Vector3(0, -0.36, 0), shirt.darkened(0.1), "wool")
	if O.get("cape", false): _piece(spine, Vector3(0.44, 0.9, 0.04), Vector3(0, 0.02, -0.14), tr, "wool")
	var neck := _pivot(spine, "neck", Vector3(0, 0.52, 0))
	_piece(neck, Vector3(0.12, 0.08, 0.12), Vector3(0, 0.03, 0), skin, "skin")
	var head := _pivot(neck, "head", Vector3(0, 0.08, 0))
	_piece(head, Vector3(0.26, 0.28, 0.26), Vector3(0, 0.14, 0), skin, "skin")
	_piece(head, Vector3(0.05, 0.04, 0.02), Vector3(-0.06, 0.16, 0.13), Color("#1a1410"))   # eyes
	_piece(head, Vector3(0.05, 0.04, 0.02), Vector3(0.06, 0.16, 0.13), Color("#1a1410"))
	match O.hat:
		"helm":
			_piece(head, Vector3(0.3, 0.16, 0.3), Vector3(0, 0.27, 0), Color("#9aa0a8"), "plate")
			_piece(head, Vector3(0.3, 0.05, 0.06), Vector3(0, 0.2, 0.13), Color("#6a6e76"), "plate")
		"crown":
			_piece(head, Vector3(0.28, 0.08, 0.28), Vector3(0, 0.31, 0), hair, "hair")
			_piece(head, Vector3(0.3, 0.1, 0.3), Vector3(0, 0.34, 0), Color("#f6cf4e"), "gplate")
			for i in 4: _piece(head, Vector3(0.05, 0.08, 0.05), Vector3(-0.11 + i * 0.073, 0.42, 0.13), Color("#f6cf4e"), "gplate")
		"hood": _piece(head, Vector3(0.32, 0.32, 0.3), Vector3(0, 0.17, -0.03), shirt.darkened(0.2), "wool")
		"cap": _piece(head, Vector3(0.3, 0.08, 0.3), Vector3(0, 0.3, 0), tr, "wool")
		_: _piece(head, Vector3(0.28, 0.08, 0.28), Vector3(0, 0.31, 0), hair, "hair")
	for sd in [-1, 1]:
		var side := "l" if sd < 0 else "r"
		var sh := _pivot(spine, "sh_" + side, Vector3(sd * 0.27, 0.46, 0))
		_piece(sh, Vector3(0.12, 0.3, 0.12), Vector3(0, -0.15, 0), shirt, arm_s)
		var el := _pivot(sh, "el_" + side, Vector3(0, -0.3, 0))
		_piece(el, Vector3(0.1, 0.26, 0.1), Vector3(0, -0.13, 0), shirt.darkened(0.08), arm_s)
		_piece(el, Vector3(0.1, 0.09, 0.1), Vector3(0, -0.3, 0), skin, "skin")
		var hp := _pivot(hips, "hip_" + side, Vector3(sd * 0.1, -0.05, 0))
		_piece(hp, Vector3(0.14, 0.42, 0.14), Vector3(0, -0.21, 0), pants, "twill")
		var kn := _pivot(hp, "kn_" + side, Vector3(0, -0.42, 0))
		_piece(kn, Vector3(0.13, 0.4, 0.13), Vector3(0, -0.2, 0), pants.darkened(0.1), "twill")
		_piece(kn, Vector3(0.15, 0.07, 0.22), Vector3(0, -0.4, 0.04), Color("#2a1a10"), "dleather")
	# what they carry
	var hand: Node3D = parts.el_r
	if O.get("spear", false):
		_piece(hand, Vector3(0.04, 1.8, 0.04), Vector3(0, -0.2, 0.05), Color("#6a4a2a"))
		_piece(hand, Vector3(0.06, 0.2, 0.02), Vector3(0, 0.8, 0.05), Color("#c8ccd4"), "plate")
	elif O.get("sword", false):
		_piece(hand, Vector3(0.04, 0.1, 0.04), Vector3(0, -0.34, 0.04), Color("#4a3020"))
		_piece(hand, Vector3(0.03, 0.55, 0.07), Vector3(0, -0.34, 0.33), Color("#d8dce4"), "plate").rotation.x = PI / 2.0
	elif O.get("bow", false):
		_piece(parts.el_l, Vector3(0.03, 0.8, 0.03), Vector3(0, -0.3, 0.06), Color("#6a4a2a"))


## swing the weapon arm
func attack() -> void:
	atk_t = 0.5


func _process(dt: float) -> void:
	if not visible: return
	ph += dt
	# how fast am I moving? (whoever moves me just sets my position)
	var gp := global_position
	var sp := 0.0
	if _last != Vector3.INF: sp = Vector2(gp.x - _last.x, gp.z - _last.z).length() / max(dt, 0.001)
	_last = gp
	walk = lerp(walk, clamp(sp / 2.0, 0.0, 1.0), min(1.0, dt * 8.0))
	var w := walk
	var s := sin(ph * 8.0) * w
	parts.hip_l.rotation.x = s * 0.6; parts.hip_r.rotation.x = -s * 0.6
	parts.kn_l.rotation.x = max(0.0, -s) * 0.8 + 0.05; parts.kn_r.rotation.x = max(0.0, s) * 0.8 + 0.05
	parts.sh_l.rotation.x = -s * 0.5; parts.sh_r.rotation.x = s * 0.5
	parts.hips.position.y = 0.92 + abs(cos(ph * 8.0)) * 0.04 * w + sin(ph * 1.6) * 0.006
	parts.spine.rotation.x = 0.04 * w + sin(ph * 1.6) * 0.015      # breathing
	parts.head.rotation.y = sin(ph * 0.5) * 0.25 * (1.0 - w)
	parts.el_l.rotation.x = -0.15 - 0.25 * w; parts.el_r.rotation.x = -0.15 - 0.25 * w
	# a wave when you come close (port of the JS 'wave' clip)
	wave_t = max(0.0, wave_t - dt); wave_cd -= dt
	if player_ref != null and w < 0.2 and wave_cd <= 0.0:
		var d := Vector2(player_ref.x - gp.x, player_ref.z - gp.z).length()
		if d < 2.6: wave_t = 1.6; wave_cd = 8.0
	if wave_t > 0.0:
		var k: float = min(1.0, min(wave_t, 1.6 - wave_t) * 4.0)
		parts.sh_l.rotation.z = -2.6 * k; parts.sh_l.rotation.x = 0.0
		parts.el_l.rotation.z = -0.4 * k * sin(ph * 10.0)
	else:
		parts.sh_l.rotation.z = lerp(parts.sh_l.rotation.z, 0.0, min(1.0, dt * 6.0)); parts.el_l.rotation.z = 0.0
	# an attack swing of the right arm
	if atk_t > 0.0:
		atk_t -= dt
		var a: float = 1.0 - atk_t / 0.5
		parts.sh_r.rotation.x = -2.4 + a * 3.2 if a < 0.6 else -0.48 + (a - 0.6) * 1.2
		parts.spine.rotation.y = sin(a * PI) * 0.4
	else: parts.spine.rotation.y = 0.0
	# sitting in a saddle: thighs forward, shins down
	if sit:
		parts.hip_l.rotation.x = -1.35; parts.hip_r.rotation.x = -1.35
		parts.kn_l.rotation.x = 1.25; parts.kn_r.rotation.x = 1.25
		parts.hips.position.y = 0.55


# ---------------------------------------------------------------- dressed in what you wear (WORN GEAR: wrLookOf, wrDress)

## look: {skin, hair, hat: [kind, colour], torso: [kind, colour], legs: [kind, colour], feet: [kind, colour],
##        shield: [kind, colour], cloak, gloves, belt}. With nothing on: a loincloth and bare feet.
static func make_dressed(look: Dictionary, seed := 7) -> Folk:
	var f := Folk.new()
	f._build_look(look, seed)
	return f


func _build_look(L: Dictionary, seed: int) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed
	var skin := Color(L.get("skin", SKINS[rng.randi() % SKINS.size()]))
	var hair := Color(L.get("hair", "#3a2414"))
	ph = rng.randf() * TAU
	var T: Array = L.get("torso", []); var G: Array = L.get("legs", []); var F: Array = L.get("feet", []); var H: Array = L.get("hat", [])
	var tsurf := {"robe": "wool", "mail": "mail", "jerkin": "leather", "gambeson": "gamb", "cuirass": "plate"}
	var lsurf := {"cloth": "twill", "leather": "leather", "mail": "mail", "plate": "plate"}
	var hips := _pivot(self, "hips", Vector3(0, 0.92, 0))
	var bk: float = Chars.BUILDS.get(str(L.get("build", "average")), 1.0)   # your build from Lefisha's Lounge
	hips.scale = Vector3(bk, 1.0, 0.92 + bk * 0.08)
	if G.is_empty(): _piece(hips, Vector3(0.36, 0.14, 0.2), Vector3(0, 0, 0), Color("#6a5a44"), "burlap")     # the loincloth
	else: _piece(hips, Vector3(0.36, 0.14, 0.2), Vector3(0, 0, 0), Color(G[1]), lsurf.get(G[0], "twill"))
	var spine := _pivot(hips, "spine", Vector3(0, 0.07, 0))
	if T.is_empty():
		_piece(spine, Vector3(0.38, 0.5, 0.2), Vector3(0, 0.25, 0), skin, "skin")
		_piece(spine, Vector3(0.4, 0.05, 0.22), Vector3(0, 0.02, 0), Color("#3a2a18"), "leather")      # its strap
	else:
		_piece(spine, Vector3(0.4, 0.5, 0.22), Vector3(0, 0.25, 0), Color(T[1]), tsurf.get(T[0], "linen"))
		if T[0] == "cuirass":
			for sd in [-1, 1]: _piece(spine, Vector3(0.16, 0.1, 0.24), Vector3(sd * 0.25, 0.48, 0), Color(T[1]).lightened(0.1), "plate")   # pauldrons
		if T[0] == "robe": _piece(hips, Vector3(0.42, 0.62, 0.26), Vector3(0, -0.36, 0), Color(T[1]).darkened(0.1), "wool")
	if L.get("belt", false) or not T.is_empty(): _piece(spine, Vector3(0.42, 0.06, 0.24), Vector3(0, 0.02, 0), Color("#3a2a18"), "leather")
	if L.get("cloak", false): _piece(spine, Vector3(0.44, 0.9, 0.04), Vector3(0, 0.02, -0.14), Color("#2e2a24"), "wool")
	var neck := _pivot(spine, "neck", Vector3(0, 0.52, 0))
	_piece(neck, Vector3(0.12, 0.08, 0.12), Vector3(0, 0.03, 0), skin, "skin")
	var head := _pivot(neck, "head", Vector3(0, 0.08, 0))
	_piece(head, Vector3(0.26, 0.28, 0.26), Vector3(0, 0.14, 0), skin, "skin")
	_piece(head, Vector3(0.05, 0.04, 0.02), Vector3(-0.06, 0.16, 0.13), Color("#1a1410"))
	_piece(head, Vector3(0.05, 0.04, 0.02), Vector3(0.06, 0.16, 0.13), Color("#1a1410"))
	if L.get("beard", false): _piece(head, Vector3(0.22, 0.1, 0.06), Vector3(0, 0.03, 0.12), hair, "hair")
	if H.is_empty():
		if L.get("hairOn", true): _piece(head, Vector3(0.28, 0.08, 0.28), Vector3(0, 0.31, 0), hair, "hair")
	else:
		var hc := Color(H[1])
		match H[0]:
			"hood": _piece(head, Vector3(0.32, 0.32, 0.3), Vector3(0, 0.17, -0.03), hc, "wool")
			"cap": _piece(head, Vector3(0.3, 0.1, 0.3), Vector3(0, 0.3, 0), hc, "leather")
			"coif": _piece(head, Vector3(0.31, 0.3, 0.31), Vector3(0, 0.17, -0.01), hc, "mail")
			"crown":
				_piece(head, Vector3(0.28, 0.08, 0.28), Vector3(0, 0.31, 0), hair, "hair")
				_piece(head, Vector3(0.3, 0.08, 0.3), Vector3(0, 0.33, 0), hc, "gplate")
			"greathelm": _piece(head, Vector3(0.32, 0.36, 0.32), Vector3(0, 0.16, 0), hc, "plate")
			"nasal":
				_piece(head, Vector3(0.3, 0.16, 0.3), Vector3(0, 0.27, 0), hc, "plate")
				_piece(head, Vector3(0.04, 0.12, 0.03), Vector3(0, 0.16, 0.14), hc, "plate")
			_:   # kettle hat and plain helms: a brim
				_piece(head, Vector3(0.3, 0.14, 0.3), Vector3(0, 0.28, 0), hc, "plate")
				_piece(head, Vector3(0.42, 0.03, 0.42), Vector3(0, 0.22, 0), hc, "plate")
	var arm_c: Color = Color(T[1]) if not T.is_empty() else skin
	var arm_s: String = tsurf.get(T[0], "linen") if not T.is_empty() else "skin"
	for sd in [-1, 1]:
		var side := "l" if sd < 0 else "r"
		var sh := _pivot(spine, "sh_" + side, Vector3(sd * 0.27, 0.46, 0))
		_piece(sh, Vector3(0.12, 0.3, 0.12), Vector3(0, -0.15, 0), arm_c, arm_s)
		var el := _pivot(sh, "el_" + side, Vector3(0, -0.3, 0))
		_piece(el, Vector3(0.1, 0.26, 0.1), Vector3(0, -0.13, 0), arm_c.darkened(0.08), arm_s)
		_piece(el, Vector3(0.1, 0.09, 0.1), Vector3(0, -0.3, 0), Color("#4a3422") if L.get("gloves", false) else skin, "leather" if L.get("gloves", false) else "skin")
		var hp := _pivot(hips, "hip_" + side, Vector3(sd * 0.1, -0.05, 0))
		var lc: Color = Color(G[1]) if not G.is_empty() else skin
		var ls: String = lsurf.get(G[0], "twill") if not G.is_empty() else "skin"
		_piece(hp, Vector3(0.14, 0.42, 0.14), Vector3(0, -0.21, 0), lc, ls)
		var kn := _pivot(hp, "kn_" + side, Vector3(0, -0.42, 0))
		_piece(kn, Vector3(0.13, 0.4, 0.13), Vector3(0, -0.2, 0), lc.darkened(0.1), ls)
		if F.is_empty(): _piece(kn, Vector3(0.13, 0.06, 0.2), Vector3(0, -0.4, 0.03), skin, "skin")
		elif F[0] == "plate": _piece(kn, Vector3(0.15, 0.16, 0.22), Vector3(0, -0.36, 0.03), Color(F[1]), "plate")
		elif F[0] == "sandal": _piece(kn, Vector3(0.14, 0.04, 0.22), Vector3(0, -0.41, 0.04), Color("#5a3e26"), "leather")
		else: _piece(kn, Vector3(0.15, 0.14, 0.22), Vector3(0, -0.37, 0.04), Color(F[1]), "dleather")
	var S: Array = L.get("shield", [])
	if not S.is_empty():
		var big: bool = S[0] == "shield"
		_piece(parts.el_l, Vector3(0.05, 0.5 if big else 0.3, 0.36 if big else 0.3), Vector3(-0.07, -0.18, 0.04), Color(S[1]), "plate" if not big else "leather")
