class_name Folk
extends Node3D
## A townsperson, guard, ruler, soldier or keeper. Drawn with the art pack's rigged people (Batch 3, autoload
## PeopleKit: a body, clothes, hair and worn armour on one skeleton, data/looks.json) and animated with the body's
## own clips: idle, walk and run as it moves, a wave when you come close, talk when you stand by it, an attack, and
## the rider's clips in the saddle. Which look draws which kind of person: data/folk_looks.json.
## If the pack can't load, the old low-poly jointed box body (in the spirit of the JS FDBody/FDRig) stands in,
## animated procedurally; its meshes and materials are shared by everyone, so a crowd costs only draw calls.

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
const RAG := "#726a5c"    # what you wear with nothing on: undyed sackcloth, greyer than any skin (the old brown was three of the eight skins' own colour)
const ROPE := "#a9987a"
const BODY := "res://assets/models/people/body_male.glb"
const HELD := "res://assets/models/items/held/%s.glb"
const ANIM_LOD := preload("res://scripts/quality/distance_anim_lod.gd")
const LOOPED := ["idle", "walk", "run", "sneak", "talk", "rider_idle", "rider_gallop"]
const MAIN_WEAR := ["robe_divine", "robe", "dress", "gambeson", "tunic", "tunic_sleeveless", "jerkin", "shirt", "shirt_short"]
const SEAT := 0.31        # how high a chair's, stool's or bench's seat is over the floor (homes.json items, lowered by their hk)
const PILLOW := 0.71      # from a bed's middle to the middle of its pillow
const BED_FOOT := 0.88    # and to where the bed's own cover ends
const SLEEPS := ["sleep_back", "sleep_side", "sleep_curl"]
const TRIM_WEAR := ["cloak", "sash", "hood", "cap", "belt", "scarf"]
## forged armour (bases "f<arm>_<class>") -> its worn model, by blueprint id, else by its class
const FORGED := {"cap": "f_leathercap", "coif": "f_mailcoif", "phelm": "f_platehelm", "ghelm": "f_greathelm", "wardenhelm": "f_wardenhelm", "ashcrown": "f_burnedcrown",
	"jerkin": "f_jerkin", "hauberk": "f_hauberk", "breast": "f_breastplate", "fplate": "f_fullplate", "gothic": "f_gothic", "scalemail": "f_scalehauberk",
	"lleg": "f_leathlegs", "chausses": "f_mailchausses", "greaves": "f_plategreaves", "lboot": "f_leathboots", "mboot": "f_mailboots", "sabaton": "f_sabatons", "pathboots": "f_pathfinder",
	"buckler": "f_buckler", "rshield": "f_roundshield", "kite": "f_kiteshield", "tower": "f_towershield", "pavise": "f_pavise", "chimeaegis": "f_cathedral", "mirrorshield": "f_mirror",
	"fhelm_L": "f_leathercap", "fhelm_M": "f_mailcoif", "fhelm_H": "f_platehelm", "fchest_L": "f_jerkin", "fchest_M": "f_hauberk", "fchest_H": "f_breastplate",
	"flegs_L": "f_leathlegs", "flegs_M": "f_mailchausses", "flegs_H": "f_plategreaves", "fboots_L": "f_leathboots", "fboots_M": "f_mailboots", "fboots_H": "f_sabatons",
	"fshield_S": "f_buckler", "fshield_M": "f_roundshield", "fshield_T": "f_towershield"}

static var _box_cache := {}
static var _mat_cache := {}
static var use_pack := true       ## false: everyone gets the old box body (tests, or if the pack is missing)
static var _T := {}               ## data/folk_looks.json
static var _sleep_d := {}         ## data/folk_sleep.json: how a body lies in each sleeping clip
static var _covers := {}          ## clip + sex -> the blanket's mesh over that sleeper

var parts := {}           # pivot name -> Node3D (the old box body only)
var model: Node3D = null  # the art pack's person, or null while the box body stands in
var anim: AnimationPlayer = null
var still := false        # a statue: holds one pose and never animates
var ph := 0.0
var walk := 0.0           # 0..1, how much it's walking
var wave_t := 0.0
var wave_cd := 0.0
var atk_t := 0.0
var _last := Vector3.INF
var voice := ""             # whose voice: man, woman, oldman, oldwoman, guard (SoundBank)
var talk_cd := 0.0
var player_ref = null     # something with x and z, to wave at and look toward
var look := true
var sit := false            # in the saddle (third person while riding)
var rest := ""              # at home (home_pose): "", "work", "sit_chair", "sit_eat", "sleep_bed"
var abed: Node3D = null     # the sleeper in a nightshirt under a blanket, drawn instead of `model` while in bed
var sleeps := -1           # how they sleep: one of SLEEPS (-1: any)
var spear: Node3D = null    # a guard's spear, in the hand: carried upright by FolkLayers
var _clip := ""
var _atk_clip := "attack_slash"
# lively townsfolk (scripts/people/folk_motion.gd, data/folk_anims.json): anyone with someone to watch, not a statue,
# not your own body. The rest keep the plain clip code below.
var lively := false
var motion: FolkMotion = null
var kind := ""              # the old outfit kind it was made as
var job_id := ""            # its look id (a job like "weaponsmith", or "fishmonger_m")
var work_hint := ""         # a caller's words for its work ("the town crier"), matched against folk_anims.json work
var work_at := ""           # a caller's work spot (people.gd: smithy, market, chapel...)
var young := false
var elder := false
var female := false
var activity := ""          # "", "work", "chat": what a lively body does when it stands
var activity_t := 0.0       # seconds left of a chat (0: until changed)
var listening := false      # in a chat: listens rather than talks
var _dressed := false
var _watch_turn := false
var lively_ok := true       # false: this body keeps the plain clip code even with someone to watch
var fight_t := 0.0          # seconds since a swing still counted as fighting (folk_anims.json idle.fight_t)
var stance := ""            # how it stands between two blows ("" = folk_anims.json idle.fight_loop)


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


## a new person. kind: one of OUTFITS; main/trim recolour the outfit (a prince's colours, a station's colours).
## who (optional): a look id from data/looks.json, a name or id listed in data/folk_looks.json, a name like
## "Ada, the Weaver", a job ("innkeeper"), or just "m"/"f"; "<look>:m" / "<look>:f" keeps a person's sex when their look has the other.
## every townsperson's size on top of their own (data/stature.json folk_k): with it a typical adult's eye is about
## level with yours. Your own bodies (make_dressed) don't use it.
static func folk_k() -> float:
	return Player._stat("folk_k", 1.0)


static func make(kind: String, main := "", trim := "", scale_k := 1.0, seed := 0, who := "") -> Folk:
	var f := Folk.new()
	if not f._build_pack(kind, main, trim, scale_k, seed, who): f._build(kind, main, trim, scale_k, seed)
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
	scale = Vector3.ONE * k * folk_k()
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


## they go down and stay down (your own body as you die: Game._go_down)
var down := false
func fall() -> void:
	if down or anim == null or not anim.has_animation("death"): return
	down = true; anim.play("death", 0.15); anim.speed_scale = 1.0


## swing the weapon arm
func attack() -> void:
	atk_t = 0.5
	fight_t = FolkMotion.num("idle.fight_t", 6.0)   # a lively body stays in a fighting mood for a while
	if anim != null and anim.has_animation(_clip_for_attack()):
		var c := _clip_for_attack()
		atk_t = anim.get_animation(c).length
		if not lively:
			anim.play(c, 0.05); anim.seek(0.0, true); _clip = c
			return
		# lively: a quick blend in; only a swing already playing goes back to its start (a seek right after play cuts the blend)
		if anim.current_animation == c: anim.seek(0.0, false)
		else: anim.play(c, FolkMotion.num("blend.attack_in", 0.08))
		_clip = c
		if motion != null: motion.cur = c; motion.once = ""


## true (and set up) when this body animates with the lively code: someone to watch, not a statue, not your own body
func _live() -> bool:
	if motion != null: return true
	if _dressed or still or not lively_ok or player_ref == null or model == null or anim == null or not FolkMotion.on(): return false
	var sk := model.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty() or not FolkClips.attach(anim, sk[0], str(model.get_meta("sex", ""))): return false
	# deterministic blending: a bone a clip doesn't key (the body's own clips leave out unmoved bones) blends toward
	# its rest instead of jumping when the next clip does key it
	anim.deterministic = true
	motion = FolkMotion.new(self); lively = true
	return true


## keepers and guards watch you: the body turns only once you're well off to one side (folk_anims.json turn.dead),
## the head does the rest. Bodies without the lively code turn as they always did.
func watch(want: float, dt: float) -> void:
	if not _live():
		rotation.y = lerp_angle(rotation.y, want, minf(1.0, dt * 3.0)); return
	var d := absf(wrapf(want - rotation.y, -PI, PI))
	if d > FolkMotion.num("turn.dead", 1.05): _watch_turn = true
	if _watch_turn:
		rotation.y = lerp_angle(rotation.y, want, minf(1.0, dt * FolkMotion.num("turn.watch_k", 3.0)))
		if d < FolkMotion.num("turn.settle", 0.3): _watch_turn = false


## stand and talk with someone for a while (people.gd's townsfolk meeting): turn to them, talk or listen
func chat_with(other: Node3D, secs: float, listens := false) -> void:
	activity = "chat"; activity_t = secs; listening = listens
	if other != null: rotation.y = atan2(other.global_position.x - global_position.x, other.global_position.z - global_position.z)


func _clip_for_attack() -> String:
	return "rider_attack_r" if sit else _atk_clip


func _process(dt: float) -> void:
	if not visible or still: return
	ph += dt
	# how fast am I moving? (whoever moves me just sets my position)
	var gp := global_position
	var sp := 0.0
	if _last != Vector3.INF: sp = Vector2(gp.x - _last.x, gp.z - _last.z).length() / max(dt, 0.001)
	_last = gp
	walk = lerp(walk, clamp(sp / 2.0, 0.0, 1.0), min(1.0, dt * 8.0))
	if model != null:
		_animate(dt, sp, gp); return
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
	f._dressed = true   # your own body: it keeps the plain clip code
	if not (f._pack_ready() and f._put_model(f._dressed_look(look, seed), "")): f._build_look(look, seed)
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


# ---------------------------------------------------------------- the art pack's people (Batch 3, autoload PeopleKit)

func _ready() -> void:
	if anim == null: return
	anim.play("idle"); anim.seek(fmod(ph, anim.current_animation_length), true); _clip = "idle"
	if still:   # a statue: one pose, held
		anim.seek(0.0, true); anim.pause()
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for t in find_children("*", "AnimationTree", true, false): t.queue_free()
		set_process(false)   # nothing about a statue moves, not even breathing
		var lod := get_node_or_null("AnimLOD")
		if lod != null: lod.queue_free()


## true when the pack's people can be built (its autoload is up and the bodies are imported)
static func _pack_ready() -> bool:
	if not use_pack or not ResourceLoader.exists(BODY): return false
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or not tree.root.has_node("PeopleKit"): return false
	var looks = tree.root.get_node("PeopleKit").get("looks")
	return looks is Dictionary and not looks.is_empty()


static func _kit() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("PeopleKit")


static func _table() -> Dictionary:
	if _T.is_empty():
		var f := FileAccess.open("res://data/folk_looks.json", FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f != null else null
		_T = d if d is Dictionary else {"kinds": {"villager": ["shepherd"]}}
	return _T


## the worn model (a key of data/armour_items.json) for an armour item you carry, or ""
static func armour_id(it) -> String:
	if not (it is Dictionary) or it.get("bases", []).is_empty() or not _pack_ready(): return ""
	var b := str(it.bases[0])
	var fg = it.get("forged")
	if fg is Dictionary and FORGED.has(str(fg.get("bp", ""))): return FORGED[str(fg.bp)]
	if b.begins_with("f") and b.contains("_") and FORGED.has(b): return FORGED[b]
	return b if _kit().armour.has(b) else ""


func _build_pack(kind: String, main: String, trim: String, k: float, seed: int, who: String) -> bool:
	if not _pack_ready(): return false
	var T := _table()
	var rng := RandomNumberGenerator.new(); rng.seed = seed if seed != 0 else randi()
	self.kind = kind
	var L := _look_for(kind, who, rng, k)
	female = str(L.get("sex", "m")) == "f"
	voice = SoundBank.folk_voice(kind, L)
	talk_cd = rng.randf_range(2.0, 12.0)
	if L.is_empty(): return false
	var own: bool = L.get("_own", false)
	if not own:
		_vary(L, rng)                                      # no two passers-by alike
		if main != "" or trim != "": _dye(L, main, trim)   # a prince's colours, a station's colours
		var helm: String = T.get("helmet", {}).get(kind, "")
		var A: Dictionary = L.get("armour", {})
		if helm != "" and not A.has("head"): A.head = helm; L.armour = A
	scale = Vector3.ONE * k * folk_k()   # every townsperson a little smaller than the pack's life size, so you stand level
	ph = rng.randf() * TAU
	_atk_clip = T.get("attack", {}).get(kind, "attack_slash")
	var held: String = T.get("held", {}).get(kind, "")
	if own and kind == "knight": held = ""   # keepers in a knight's place (the treasury, the guild) carry no sword
	return _put_model(L, held)


## the look for a kind of person (a random one of its jobs) or for someone in particular (see make())
func _look_for(kind: String, who: String, rng: RandomNumberGenerator, k := 1.0) -> Dictionary:
	var kit: Node = _kit(); var T := _table()
	var id := ""; var job := ""; var sex := ""; var extra := {}
	var w := who
	if w.length() > 2 and w[w.length() - 2] == ":": sex = w.right(1); w = w.left(w.length() - 2)
	if w == "m" or w == "f": sex = w; w = ""
	if w != "":
		var al = T.get("alias", {}).get(w)
		if al is String: id = al
		elif al is Dictionary: extra = al; id = str(al.get("base", ""))
		elif kit.looks.has(w): id = w
		var low := w.to_lower()
		if id == "" and kit.looks.has(w + "_m"): job = w   # a job: "innkeeper"
		if id == "" and low.ends_with("steward"): id = "steward"
		if id == "" and low.contains(", the "):   # "Ada, the Weaver"
			job = low.get_slice(", the ", 1).strip_edges()
			job = T.get("jobs", {}).get(job, job)
			if not kit.looks.has(job + "_m"): job = ""
		if sex == "":
			for word in low.trim_prefix("the ").split(" ", false):
				sex = T.get("sex", {}).get(word.trim_suffix(","), "")
				break
	var own: bool = id != "" and kit.looks.has(id)
	if not own:
		if job == "":
			var pool: Array = T.get("kids", ["urchin"]) if k < 0.8 else T.kinds.get(kind, T.kinds.villager)
			job = str(pool[rng.randi() % pool.size()])
		if sex == "": sex = "m" if rng.randf() < 0.5 else "f"
		id = job + "_" + sex
	if not kit.looks.has(id): return {}
	job_id = id
	var L: Dictionary = kit.looks[id].duplicate(true)
	for e in extra:
		if e != "base": L[e] = extra[e]
	if sex != "" and str(L.get("sex", "m")) != sex: _fit_sex(L, sex)
	if k < 0.9 and not own or k < 0.86:   # the small ones are young
		young = true
		var K: Dictionary = L.get("keys", {}); K.age_teen = 0.8; L.keys = K
	L._own = own
	return L


## someone's look on the other body (the game knows them as a man or a woman; the pack's look was made for the other)
static func _fit_sex(L: Dictionary, sex: String) -> void:
	L.sex = sex
	var P: Array = []
	for p in L.get("parts", []):
		var n := str(p.part)
		if sex == "f" and (n.begins_with("beard") or n == "moustache"): continue
		if sex == "m" and n in ["dress", "skirt"]:
			P.append({"part": "tunic", "tint": p.get("tint", "#5a4a3a")})
			P.append({"part": "pants", "tint": "#" + Color(p.get("tint", "#5a4a3a")).darkened(0.3).to_html(false)})
			continue
		P.append(p)
	L.parts = P
	if sex == "f": L.stubble = 0.0; L.height = minf(float(L.get("height", 1.0)), 0.95)
	else: L.height = maxf(float(L.get("height", 1.0)), 0.97)


static func _q(c: Color) -> String:   # colours rounded, so a crowd shares a handful of materials
	return "#" + Color(snappedf(c.r, 1.0 / 24.0), snappedf(c.g, 1.0 / 24.0), snappedf(c.b, 1.0 / 24.0)).to_html(false)


## a little different from everyone else with the same job: skin, hair, face, build and how faded the dyes are
static func _vary(L: Dictionary, rng: RandomNumberGenerator) -> void:
	L.skin = _q(Color(L.get("skin", "#c8906a")) * rng.randf_range(0.9, 1.1))
	L.hair_colour = _q(Color(L.get("hair_colour", "#2a1a10")).lerp(Color(["#1a120c", "#4a3020", "#6a4020", "#8a7a6a"][rng.randi() % 4]), rng.randf_range(0.0, 0.5)))
	var K: Dictionary = L.get("keys", {})
	for key in ["face_broad", "face_narrow", "face_soft", "nose_big", "lips_full", "build_thin", "build_heavy"]:
		K[key] = clampf(float(K.get(key, 0.0)) + rng.randf_range(-0.2, 0.25), 0.0, 1.0)
	L.keys = K
	for p in L.get("parts", []):
		if str(p.part).begins_with("hair") or str(p.part).begins_with("beard") or p.part == "moustache": p.tint = L.hair_colour
		elif p.has("tint"): p.tint = _q(Color(p.tint) * rng.randf_range(0.85, 1.15))


## the caller's colours: main on the outer garment, trim on the cloak, sash or hood (muted to the pack's dyes)
static func _dye(L: Dictionary, main: String, trim: String) -> void:
	var D: Dictionary = _table().get("dye", {})
	var mix := float(D.get("mix", 0.75)); var dark := float(D.get("dark", 0.3))
	for pair in [[main, MAIN_WEAR], [trim, TRIM_WEAR]]:
		if str(pair[0]) == "": continue
		var done := false
		for want in pair[1]:
			for p in L.get("parts", []):
				if p.part == want:
					p.tint = _q(Color(p.get("tint", "#5a4a3a")).lerp(Color(pair[0]), mix).darkened(dark)); done = true; break
			if done: break


func _put_model(L: Dictionary, held: String) -> bool:
	if L.is_empty(): return false
	L.erase("_own")
	var m = _kit().build_look(L)
	if not (m is Node3D): return false
	model = m; model.name = "Model"; add_child(model)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim != null:
		for c in LOOPED:
			if anim.has_animation(c): anim.get_animation(c).loop_mode = Animation.LOOP_LINEAR
		# the townsfolk's own clips (FolkClips), added before anything plays: adding a library to a player that is
		# already playing leaves its next blended play() pointing at freed data (a crash in Godot 4.5.1)
		var sks := model.find_children("*", "Skeleton3D", true, false)
		if not sks.is_empty() and FolkMotion.on() and not _dressed: FolkClips.attach(anim, sks[0], str(model.get_meta("sex", "")))
		# far-off people animate less often on Low and Medium, and not at all off screen (Batch 1's DistanceAnimLOD)
		var vis := VisibleOnScreenNotifier3D.new(); vis.aabb = AABB(Vector3(-0.8, 0.0, -0.8), Vector3(1.6, 2.1, 1.6)); add_child(vis)
		var lod := ANIM_LOD.new(); lod.name = "AnimLOD"; lod.mixer = anim; lod.body = self; lod.on_screen = vis
		add_child(lod)
	if held != "": _hold(held)
	return true


## what a guard, a soldier or an archer carries, in the hand (assets/models/items/held)
func _hold(what: String) -> void:
	var path := HELD % what
	if not ResourceLoader.exists(path): return
	var sk := model.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty(): return
	var at := BoneAttachment3D.new(); at.name = "held"; at.bone_name = "hand.L" if what == "bow" else "hand.R"
	sk[0].add_child(at)
	var w: Node3D = load(path).instantiate()
	at.add_child(w)
	# the hand bone's +Y runs to the fingertips, the weapon's +Y to its tip: a sword hangs point-down at the side,
	# a spear is held upright with its butt by the feet (FolkLayers turns it in the hand of a body with the lively code)
	w.position = Vector3(0.0, 0.08, 0.02)
	if what == "spear": w.rotation_degrees = Vector3(180, 0, 0); spear = w


# ---------------------------------------------------------------- at home: seated at a table, or asleep in bed

## what a resident does at home: "" (standing, walking), "work", "sit_chair"/"sit_eat" (on a seat), "sleep_bed" (asleep:
## then place the body with lie(), not by its position). house: whose blanket it is (Interiors' id)
func home_pose(clip: String, house := "") -> void:
	if rest == clip: return
	if abed != null: abed.queue_free(); abed = null
	if model != null: model.visible = true
	if anim != null and rest == "sleep_bed": anim.play()
	rest = clip; still = false
	if motion != null: motion.base = ""
	activity = "work" if clip == "work" else ""
	rotation = Vector3(0.0, rotation.y, 0.0)
	sit = clip.begins_with("sit") and not _live()   # the plain clip code has only the rider's seat
	if clip == "sleep_bed":
		still = true
		if model != null: _to_bed(HomeKit.wool_of(hash(house)))


## lie on a mattress: `at` its middle, at the height of its top; ry turns from the bed's foot to its head
func lie(at: Vector3, ry: float) -> void:
	if abed != null or model != null: position = at; rotation = Vector3(0.0, ry + PI, 0.0); return
	var hd := Vector2(sin(ry), cos(ry)) * 0.86 * scale.y   # the old box body: laid flat on its back
	position = at + Vector3(-hd.x, 0.1, -hd.y); rotation = Vector3(-PI / 2.0, ry + PI, 0.0)


## the same person in a nightshirt, eyes shut, in one of the sleeping clips, under a blanket that fits how they lie
func _to_bed(wool: Color) -> void:
	if _sleep_d.is_empty():
		var fl := FileAccess.open("res://data/folk_sleep.json", FileAccess.READ)
		_sleep_d = JSON.parse_string(fl.get_as_text()) if fl != null else {"clips": {}}
	var sex := str(model.get_meta("sex", "male"))
	var clip: String = SLEEPS[(sleeps if sleeps >= 0 else hash(get_instance_id())) % SLEEPS.size()]
	var S: Dictionary = _sleep_d.clips.get(clip, {}).get(sex, {})
	if S.is_empty() or not FolkMotion.on(): return
	var L: Dictionary = (model.get_meta("look") as Dictionary).duplicate(true)
	L.parts = (L.get("parts", []) as Array).filter(func(p): return str(p.part).get_slice("_", 0) in ["hair", "beard", "moustache"])
	if not L.parts.any(func(p): return str(p.part).begins_with("hair")): L.parts.append({"part": "hair_short", "tint": str(L.get("hair_colour", "#2a1a10"))})   # they wore a hood or a cap
	L.parts.append({"part": "shirt", "tint": "#cfc6b0"})
	L.armour = {}; L.erase("aura")
	var m: Node3D = _kit().build_look(L)
	var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var sks := m.find_children("*", "Skeleton3D", true, false)
	if ap == null or sks.is_empty(): m.free(); return
	model.visible = false
	anim.pause()
	abed = Node3D.new(); abed.name = "Abed"; add_child(abed)
	var k := m.scale.y; var hd: Array = S.head
	# the standing body tipped back: its head to -Z and on the pillow, its back on the mattress (the node's own height)
	abed.position.z = -PILLOW / scale.y
	m.rotation.x = -PI / 2.0
	m.position = Vector3(-k * float(hd[0]), -k * float(S.under), k * float(hd[1]))
	abed.add_child(m)
	for key in ["blink_L", "blink_R"]: _kit().set_key(m, key, 1.0)
	for e: MeshInstance3D in m.find_children("eye*", "MeshInstance3D", true, false): e.material_override = _mat(Color(str(L.get("skin", "#c8906a"))))   # a lid never shuts quite to the edge
	FolkClips.attach(ap, sks[0], sex)
	ap.play("folk/" + clip)
	var vis := VisibleOnScreenNotifier3D.new(); vis.aabb = AABB(Vector3(-0.7, 0.0, -0.3), Vector3(1.4, 0.8, 2.4)); abed.add_child(vis)
	var lod := ANIM_LOD.new(); lod.mixer = ap; lod.body = self; lod.on_screen = vis; abed.add_child(lod)
	var c := MeshInstance3D.new(); c.name = "Blanket"; c.mesh = _cover(clip, sex, S, float(hd[1]), snappedf((BED_FOOT + PILLOW) / (scale.y * k), 0.03))
	c.set_surface_override_material(0, HomeKit.mat("wool", wool)); c.set_surface_override_material(1, HomeKit.mat("cloth", wool))
	c.position.y = 0.012; c.scale = Vector3.ONE * k; abed.add_child(c)
	var t := ap.get_animation("folk/" + clip).length / 2.0   # it rises and falls with the chest
	var fat := k * (1.0 + 0.25 * float((L.get("keys", {}) as Dictionary).get("build_heavy", 0.0)))
	c.scale.y = fat
	var tw := c.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "scale:y", fat * 1.05, t); tw.tween_property(c, "scale:y", fat, t)


## the blanket over a sleeping clip: the measured heights (folk_sleep.json) as a sheet, seen from both sides, and the
## linen turned down over its top edge
static func _cover(clip: String, sex: String, S: Dictionary, head_u: float, foot: float) -> ArrayMesh:
	var key := "%s%s%.2f" % [clip, sex, foot]
	if _covers.has(key): return _covers[key]
	var fit := maxf(0.05, (foot - head_u) / -float(_sleep_d.foot))   # past the soles it is drawn out, or in, to the bed's foot: a small sleeper's left a third of the bed bare
	var D := _sleep_d; var nx := int(D.nx); var nu := int(D.nu); var H: Array = S.h
	var out := ArrayMesh.new()
	for part: Array in [[0, nu - 1, 0.0], [0, 2, 0.007]]:   # rows, and how far over the blanket
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows: int = part[1] - part[0] + 1
		for side in 2:
			for i in rows:
				for j in nx:
					var v := Vector2(lerpf(-float(D.w), float(D.w), j / float(nx - 1)), head_u - lerpf(float(D.top), float(D.foot), i / float(nu - 1)))
					if v.y > head_u: v.y = head_u + (v.y - head_u) * fit
					st.set_color(Color.WHITE); st.set_uv(v); st.set_smooth_group(side)
					st.add_vertex(Vector3(v.x, float(H[i * nx + j]) + float(part[2]) * (1.0 if side == 0 else -1.6) - side * 0.008, v.y - (float(part[2]) if i == 0 else 0.0)))
			for i in rows - 1:
				for j in nx - 1:
					var a := side * rows * nx + i * nx + j
					for q: int in ([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx] if side == 0 else [a, a + nx, a + 1, a + 1, a + nx, a + nx + 1]): st.add_index(q)
		st.generate_normals(); st.generate_tangents(); st.commit(out)
	_covers[key] = out
	return out


## a wordless word or two, from where this person stands (SoundBank: greet, talk, laugh, think, bye, work)
func say(cat: String) -> void:
	if voice == "" or still or not is_inside_tree(): return
	var vol := float(SoundBank.tune("folk.greet_vol" if cat == "greet" else "folk.vol", -12.0))
	Sfx.play_at("folk", voice + "_" + cat, global_position + Vector3(0, 1.6 * scale.y, 0), vol, randf_range(0.96, 1.04), float(SoundBank.tune("folk.max_d", 16.0)))


## the pack body's clips, from how it moves, whether you're near, and what it's doing
func _animate(dt: float, sp: float, gp: Vector3) -> void:
	if anim == null or still or down: return
	atk_t = maxf(0.0, atk_t - dt); wave_t = maxf(0.0, wave_t - dt)
	var near := 99.0
	if player_ref != null: near = Vector2(player_ref.x - gp.x, player_ref.z - gp.z).length()
	if near > 3.5: wave_cd -= dt
	talk_cd -= dt
	if talk_cd <= 0.0:
		var R: Array = SoundBank.tune("folk.talk_every", [9.0, 20.0])
		talk_cd = randf_range(float(R[0]), float(R[1]))
		if near < float(SoundBank.tune("folk.range", 7.0)) and walk < 0.3 and randf() < float(SoundBank.tune("folk.talk_chance", 0.5)):
			say("laugh" if randf() < float(SoundBank.tune("folk.laugh_share", 0.2)) else "talk")   # one wave when you come up, another only after you've been away a while
	if _live():
		motion.tick(dt, sp, near); return
	if player_ref != null and walk < 0.2 and wave_cd <= 0.0 and near < 2.6 and not sit:
		wave_t = anim.get_animation("wave").length if anim.has_animation("wave") else 1.6; wave_cd = 8.0
		say("greet")
	var want := "idle"; var spd := 1.0
	if sit: want = "rider_gallop" if walk > 0.3 else "rider_idle"
	elif walk > 0.25:
		# a smaller body takes shorter steps, so its clip runs faster at the same ground speed
		var ks := maxf(0.3, scale.y)
		if sp > 3.0: want = "run"; spd = clampf(sp / 3.7 / ks, 0.7, 1.6 / ks)
		else: want = "walk"; spd = clampf(sp / 1.3 / ks, 0.6, 1.8 / ks)
	elif look and near < 2.2: want = "talk"
	if wave_t > 0.0: want = "wave"
	if atk_t > 0.0: want = _clip_for_attack()
	if not anim.has_animation(want): want = "idle"
	model.position.y = -0.36 * model.scale.y if sit else 0.0   # the rider's clips keep the hips at standing height; the saddle is lower
	if want != _clip:
		anim.play(want, 0.25); _clip = want
	anim.speed_scale = spd


## turn to stone (the Shrine of Lefisha's statue): every surface one stone, cloth folds kept
func to_stone(c: Color) -> void:
	var plain: StandardMaterial3D = Art.pack_material("lands/blank_stone", c, true, false)   # carved grey stone, grain and all
	if plain == null:
		plain = StandardMaterial3D.new(); plain.albedo_color = c; plain.roughness = 0.85
	plain.uv1_scale = Vector3(3.5, 3.5, 1.0); plain.normal_scale = 0.5   # at its own size the set's gravel is a heap of pebbles; this fine it is granite
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.get_surface_override_material_count(): mi.set_surface_override_material(s, null)
		mi.material_override = plain   # every surface, the people shader too: one carved stone, folds kept by the shape
	for l in find_children("*", "OmniLight3D", true, false): l.queue_free()   # no god's glow on a statue


## your body for third person, the worn-gear picture and the Lounge: gear_look() -> a pack look
func _dressed_look(look: Dictionary, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new(); rng.seed = seed
	ph = rng.randf() * TAU
	if look.has("who"):
		var W := _look_for("robe", str(look.who), rng)
		if not W.is_empty(): return W
	var hair := str(look.get("hair", "#3a2414"))
	var L := {"sex": str(look.get("sex", "m")), "skin": str(look.get("skin", SKINS[0])), "hair_colour": hair, "eye_colour": "#4a3020",
		"keys": {}, "parts": [], "armour": {}, "wear": 0.25, "stubble": 0.15 if str(look.get("sex", "m")) == "m" else 0.0}
	# your shape from the Lounge's sliders (Chars.SHAPE): the body's own shape keys, your height, and a few bones
	var SH := Chars.shape_of(look)
	var wt: float = SH.wt; var fw: float = SH.fw
	if wt < 0.5: L.keys.build_thin = (0.5 - wt) * 2.0
	elif wt > 0.5: L.keys.build_heavy = (wt - 0.5) * 2.0
	if SH.mus > 0.0: L.keys.build_muscular = SH.mus
	if fw < 0.5: L.keys.face_narrow = (0.5 - fw) * 2.0
	elif fw > 0.5: L.keys.face_broad = (fw - 0.5) * 2.0
	if SH.fs > 0.0: L.keys.face_soft = SH.fs
	if SH.nose > 0.0: L.keys.nose_big = SH.nose
	if SH.lips > 0.0: L.keys.lips_full = SH.lips
	# the middle of a slider is exactly "as the body was made", so a character from before the sliders is unchanged
	var mid := func(v: float, lo: float, hi: float) -> float: return lerpf(lo, 1.0, v * 2.0) if v < 0.5 else lerpf(1.0, hi, (v - 0.5) * 2.0)
	L.height = mid.call(SH.ht, 0.9, 1.1)
	# limbs: a modest range on purpose. A thicker bone passes its width on down the limb, and a bent elbow or knee
	# turns that a little into length, so the ends are kept close to 1.
	var ak: float = mid.call(SH.arm, 0.88, 1.15); var lk: float = mid.call(SH.leg, 0.9, 1.14); var hk: float = mid.call(SH.head, 0.92, 1.1); var sk: float = mid.call(SH.sho, 0.82, 1.22)
	L.bone_scale = {}; L.bone_reach = {}
	for s in ["L", "R"]:   # thicker or thinner limbs, with hands and feet kept their own size
		if not is_equal_approx(ak, 1.0): L.bone_scale["upper_arm." + s] = [ak, 1.0, ak]; L.bone_scale["hand." + s] = [1.0 / ak, 1.0, 1.0 / ak]
		if not is_equal_approx(lk, 1.0): L.bone_scale["thigh." + s] = [lk, 1.0, lk]; L.bone_scale["foot." + s] = [1.0 / lk, 1.0, 1.0 / lk]
		if not is_equal_approx(sk, 1.0): L.bone_reach["upper_arm." + s] = sk   # shoulders set further out or in
	if not is_equal_approx(hk, 1.0): L.bone_scale["head"] = [hk, hk, hk]
	# chest and rear: the body and everything worn over it are reshaped together (PeopleKit._reshape), -1..1 about the body as made
	if not is_equal_approx(SH.chest, 0.5): L.chest = (float(SH.chest) - 0.5) * 2.0
	if not is_equal_approx(SH.butt, 0.5): L.butt = (float(SH.butt) - 0.5) * 2.0
	var hs := str(look.get("hstyle", "hair_short"))
	if look.get("hairOn", true): L.parts.append({"part": hs if hs in Chars.HAIRSTYLES else "hair_short", "tint": hair})
	else: L.scalp_shadow = 0.5
	var bs := str(look.get("bstyle", "beard_short"))
	if look.get("beard", false) and L.sex == "m": L.parts.append({"part": bs if bs in Chars.BEARDS else "beard_short", "tint": hair}); L.stubble = 0.4
	# what you wear: the worn models of your own items (gear_look's "arm"), else the old look's kinds
	var A: Dictionary = look.get("arm", {})
	var kit: Node = _kit()
	for slot in ["head", "chest", "legs", "feet", "off"]:
		var id := str(A.get(slot, ""))
		if id != "" and kit.armour.has(id): L.armour["shield" if slot == "off" else slot] = id
	var T: Array = look.get("torso", []); var G: Array = look.get("legs", []); var F: Array = look.get("feet", []); var H: Array = look.get("hat", []); var S: Array = look.get("shield", [])
	if not H.is_empty() and not L.armour.has("head"): L.armour.head = {"kettle": "kettlehat", "hood": "rawhood", "cap": "leathcap", "coif": "mailcoif", "crown": "gildcrown", "greathelm": "greathelm", "nasal": "nasalhelm"}.get(str(H[0]), "kettlehat")
	if not T.is_empty():
		if T[0] == "gambeson": L.parts.append({"part": "gambeson", "tint": str(T[1])})
		else:
			L.parts.append({"part": "shirt", "tint": _q(Color(T[1]).darkened(0.4))})
			if not L.armour.has("chest"): L.armour.chest = {"robe": "robe", "mail": "chain", "jerkin": "leather", "cuirass": "plate"}.get(str(T[0]), "plate")
	if not G.is_empty() and not L.armour.has("legs"): L.armour.legs = {"cloth": "paddedhose", "leather": "leathbreech", "mail": "chausses", "plate": "cuisses"}.get(str(G[0]), "paddedhose")
	# with nothing on: a rough loincloth hung from a rope belt, or on a woman a rough sleeveless shift with the rope round it
	# (with trousers a short shirt tucked into them: the shift's skirt came out through plate). Under armour worn without
	# trousers the close-fitting loincloth goes instead: the hung one stands out through a cuirass.
	var bare: bool = T.is_empty() and not L.armour.has("chest"); var legs: bool = L.armour.has("legs"); var man: bool = L.sex == "m"
	if not legs: L.parts.append({"part": "loincloth_rough" if bare and man else "loincloth", "tint": RAG})
	if bare and not man: L.parts.append({"part": "shirt_short" if legs else "tunic_sleeveless", "tint": RAG})
	if bare and not legs and not look.get("belt", false): L.parts.append({"part": "rope_belt", "tint": ROPE, "set": "people/burlap"})
	if not F.is_empty() and not L.armour.has("feet"): L.armour.feet = {"sandal": "sandals", "plate": "ironboots"}.get(str(F[0]), "boots")
	if not S.is_empty() and not L.armour.has("shield"): L.armour.shield = "kshield" if S[0] == "shield" else "ironbuckler"
	if look.get("cloak", false): L.parts.append({"part": "cloak", "tint": "#2e2a24"})
	if look.get("gloves", false): L.parts.append({"part": "gloves", "tint": "#4a3422"})
	if look.get("belt", false): L.parts.append({"part": "belt", "tint": "#3a2a18"})
	return L
