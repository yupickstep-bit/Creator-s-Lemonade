class_name Vast
extends Node3D
## The Vast: the giants of the first age (port of the JS game's GIANTS / GVX / GOUT / GHALL, Part 39).
## Eight of them, drawn here from Godot meshes because the port has no rigged creature models:
##  · the Wanderers, Orm, Hesk and Vael: walking mountains on slow circles, in real time
##  · the Bones of Kaul-Vorath (you can walk inside the ribs), Oathcleaver the sword in the hill,
##    Ommorak the face in the hill whose eyes open when you stand before it
##  · Lumeth the sky whale at night, Thalassor's shadow under the open sea while you swim,
##    the Rift-Eye in the Shattered Plains' chasms, and the Sleeper's pit on some dungeon floors.
## Standing before one is an encounter: good or bad, decided when you arrive (timed effects, GFXD).
## The people who remember them, the books (pages open as you find and meet them), the Journal of
## the Vast (in the Discovery Journal, K), the Old Kings' Hall in Aldmoor, the Chronicle of the Old
## Kings, the Chronicle of Forgeborn (L) and the sounds of the Vast.

static var D := {}            # data/vast.json: GIANTS, GNPCS, GCHRON, RLORE, GTIPS
var g
var walk: Array = [null, null, null]   # the three Wanderers' bodies
var stat := {}                # ribs / sword / face -> {node, ...}
var whale = null              # Lumeth, while she is passing
var deep = null               # Thalassor's shadow
var eye = null                # the Rift-Eye
var sl = null                 # the Sleeper's pit on this floor
var npcs := {}                # site id -> {node, x, z, gk}
var fx := {}                  # effect -> seconds left
var cd := {}                  # encounter cooldowns (unix seconds)
var inside := {}              # last time you were in each giant's zone
var armed := {}
var next := {}                # when Lumeth / Thalassor next come
var _wt := 0.0; var _ws := 0.0; var _dh := 0.0; var _st := 0.0
var _mats: Array = []         # giant materials with their base colour, for the distance haze
var vig: TextureRect          # the blinded / pulled-down / dream vignette
var last := ""                # the last encounter's line, for tests

const NEAR := 1800.0          # past this a giant is drawn nearer and smaller (same size on screen)
const GWALK := [{"n": "Orm", "cx": 3200.0, "cz": 3150.0, "r": 720.0, "dir": 1.0, "ph": 0.0}, {"n": "Hesk", "cx": 7300.0, "cz": 3200.0, "r": 650.0, "dir": -1.0, "ph": 2.1},
	{"n": "Vael", "cx": 3250.0, "cz": 1150.0, "r": 640.0, "dir": 1.0, "ph": 4.2}]
const GWSC := 125.0
const GWTS := 0.045
const GWSP := GWSC * GWTS / 1.4 * 1.1     # tiles per second
const GSITE := {"ribs": {"x": 3830.0, "z": 3330.0, "yaw": 1.35, "sc": 70.0, "npc": "hask"}, "sword": {"x": 3350.0, "z": 1560.0, "yaw": 0.4, "sc": 70.0, "npc": "edda"},
	"face": {"x": 1780.0, "z": 3240.0, "yaw": -PI / 2.0, "sc": 60.0, "npc": "tomm"}}
const GFXD := {"lowgrav": ["Low Gravity", "#c9e8ff"], "abyss": ["Abyssal Blessing", "#7affd8"], "drag": ["Pulled Down", "#3a7aa0"], "might": ["Echo of the Oath", "#9ae8ff"],
	"blind": ["Blinded", "#8a7a5a"], "farsight": ["Watcher's Sight", "#ffcf40"], "starlit": ["Starlit", "#e8f4ff"], "dazed": ["Whalesong", "#8aa8d8"], "rift": ["Rift-Gaze", "#c9a3ff"],
	"hunger": ["The Eye Hungers", "#8a3aff"], "whisper": ["Whispered Ward", "#e0d4b8"], "dream": ["Sleeper's Dream", "#d08aff"], "knock": ["Knocked Flat", "#d88a5a"]}
## the Old Kings' crowns in the Hall's treasury
const CROWNS := ["Orrin, who would not wear his", "Maren the Drowned", "Ilsabeth the Star-Rider", "Corwen the Listener", "Theodric Who Watched", "Aldwen the Quiet", "Haldren the Last (cracked)"]
## the town folk who remember them
const TOWNNPC := {"brannoch": AldmoorMap.SPOT.brannoch, "ysolde": AldmoorMap.SPOT.ysolde}


static func setup() -> void:
	if not D.is_empty(): return
	var f := FileAccess.open("res://data/vast.json", FileAccess.READ)
	if f: D = JSON.parse_string(f.get_as_text())
	_sounds()


static func giants() -> Array: return D.get("GIANTS", [])
static func giant(id: String) -> Dictionary:
	for G in giants():
		if G.id == id: return G
	return {}


func _ready() -> void:
	setup()
	vig = TextureRect.new()
	var gt := GradientTexture2D.new(); gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.55); gt.fill_to = Vector2(1.0, 0.55)
	var gr := Gradient.new(); gr.set_color(0, Color(0, 0, 0, 0)); gr.set_color(1, Color(0, 0, 0, 0.94)); gt.gradient = gr; gt.width = 256; gt.height = 256
	vig.texture = gt; vig.stretch_mode = TextureRect.STRETCH_SCALE; vig.set_anchors_preset(Control.PRESET_FULL_RECT); vig.mouse_filter = Control.MOUSE_FILTER_IGNORE; vig.visible = false
	var cl := CanvasLayer.new(); cl.layer = 1; add_child(cl); cl.add_child(vig)


# ---------------------------------------------------------------- saved state (world-wide, like the original's wstate().gi)

func st() -> Dictionary:
	if not g.prog.has("vast") or not (g.prog.vast is Dictionary): g.prog.vast = {}
	var s: Dictionary = g.prog.vast
	for k in ["found", "meet", "chest", "pos", "talk"]:
		if not s.has(k) or not (s[k] is Dictionary): s[k] = {}
	return s


func found(id: String) -> bool: return st().found.has(id)
func meets(id: String) -> int: return int(st().meet.get(id, 0))
func n_found() -> int: return st().found.size()


## where a still giant lies: moved away from kingdoms and towns the first time
func site(id: String) -> Vector2:
	var s := st()
	if s.pos.has(id): return Vector2(float(s.pos[id].x), float(s.pos[id].z))
	var S0: Dictionary = GSITE[id]
	var x: float = S0.x; var z: float = S0.z
	for t in 40:
		var bad := false
		for k in Realms.K:
			var K = Realms.K[k]
			if K is Dictionary and K.has("x") and Vector2(float(K.x) - x, float(K.z) - z).length() < 190.0: bad = true
		for T in Realms.towns:
			if Vector2(float(T.x) - x, float(T.z) - z).length() < 150.0: bad = true
		for L in Realms.lairs:
			if Vector2(float(L.x) - x, float(L.z) - z).length() < 150.0: bad = true
		if Vector2(x - (Wild.KX + 40), z - (Wild.KZ + 40)).length() < 260.0: bad = true
		if not bad: break
		var a := t * 2.39
		x = S0.x + cos(a) * (90.0 + t * 25.0); z = S0.z + sin(a) * (90.0 + t * 25.0)
	s.pos[id] = {"x": roundi(x), "z": roundi(z)}
	return Vector2(roundi(x), roundi(z))


func find(id: String) -> void:
	var s := st()
	if s.found.has(id): return
	s.found[id] = int(Time.get_unix_time_from_system())
	var G := giant(id)
	if G.is_empty(): return
	_tell("One of the Vast: " + G.name, G.ep + ". A room in the Old Kings' Hall in Aldmoor has opened its veil.", "chest")
	g.quests.life_add("giants")
	g.save_now()


func meet(id: String) -> void:
	var s := st(); s.meet[id] = int(s.meet.get(id, 0)) + 1


## a toast plus a line (gTell)
func _tell(t: String, d: String, snd := "") -> void:
	last = t
	g.say(t, Color("#ffcf9a")); g.say(d, Color("#efe6d6"))
	if snd != "": Sfx.play(snd, -4.0)


# ---------------------------------------------------------------- effects (GFXD)

func fx_on(k: String) -> bool: return float(fx.get(k, 0.0)) > 0.0
func give_fx(k: String, t: float) -> void: fx[k] = maxf(t, float(fx.get(k, 0.0)))
func grav() -> float: return 0.28 if fx_on("lowgrav") else 1.0
func spd_mul() -> float:
	if fx_on("knock"): return 0.04
	var v := 1.0
	if fx_on("drag"): v *= 0.45
	if fx_on("hunger"): v *= 0.55
	if fx_on("dazed"): v *= 0.65
	if fx_on("abyss") and g.player.swim: v *= 1.8
	if fx_on("starlit"): v *= 1.2
	return v
func dmg_mul() -> float: return (1.5 if fx_on("might") else 1.0) * (1.3 if fx_on("rift") else 1.0) * (1.25 if fx_on("dream") else 1.0)
func fog_mul() -> float: return 1.7 if fx_on("farsight") else (0.35 if fx_on("blind") else 1.0)
## how far the camera must see while a giant is up
func far_need() -> float:
	if not g.in_wild or g.in_cave: return 0.0
	for w in walk:
		if w != null: return NEAR + 800.0
	if whale != null or not stat.is_empty(): return NEAR + 800.0
	if g.king and g.king.body != null: return NEAR + 800.0   # the Chained King
	return 0.0


func _fx_tick(dt: float) -> void:
	for k in fx.keys():
		fx[k] = float(fx[k]) - dt
		if fx[k] <= 0.0: fx.erase(k)
	var p = g.player
	if fx_on("abyss") or fx_on("whisper") or fx_on("starlit") or fx_on("dream"): p.hp = minf(p.max_hp, p.hp + p.max_hp * 0.015 * dt)
	if fx_on("drag") or fx_on("hunger"): p.hp = maxf(1.0, p.hp - p.max_hp * 0.03 * dt)
	if fx_on("hunger") and eye != null:
		var v := Vector2(eye.x - p.x, eye.z - p.z)
		if v.length() > 3.0: v = v.normalized() * 2.2 * dt; if not g.wild.is_wall(p.x + v.x, p.z + v.y): p.x += v.x; p.z += v.y
	# the vignette: blinded, pulled down, hungered, dreaming
	var c := Color(0, 0, 0, 0)
	if fx_on("blind"): c = Color(0, 0, 0, 1)
	elif fx_on("drag"): c = Color(0.0, 0.25, 0.5, 0.9)
	elif fx_on("hunger"): c = Color(0.55, 0.0, 0.9, 0.85)
	elif fx_on("dream"): c = Color(1.0, 0.45, 1.0, 0.4)
	vig.visible = c.a > 0.0 and not g.in_title
	if vig.visible: vig.modulate = c


## the effect badges under the health bar
func badges() -> Array:
	var out: Array = []
	for k in fx:
		if GFXD.has(k): out.append([GFXD[k][0] + " %ds" % ceili(fx[k]), Color(GFXD[k][1])])
	return out


# ---------------------------------------------------------------- encounters (GOUT)

## a zone with hysteresis: fires when you come in, and again only after you have left and some time has passed
func zone(id: String) -> void:
	var now := Time.get_unix_time_from_system()
	inside[id] = now
	if not armed.has(id): armed[id] = 1; encounter(id)


func encounter(id: String, roll := -1.0) -> bool:
	var now := Time.get_unix_time_from_system()
	if cd.has(id) and now < float(cd[id]) and roll < 0.0: return false
	cd[id] = now + 150.0
	find(id); meet(id)
	var r := randf() if roll < 0.0 else roll
	var p = g.player
	match id:
		"walkers":
			if r < 0.36:
				var n := 600 + randi() % 900
				p.coins += n; g.craft.add_mat("shattered.chasmstone.4", 2)
				_tell("A shard falls from the Wanderer", "A slab of ancient stone breaks from its body and crashes beside you. Inside: %d coins and Heartstone." % n, "coin")
			elif r < 0.7:
				give_fx("lowgrav", 60.0)
				_tell("The ground forgets you", "Near the Wanderer, gravity loosens its grip. For a minute every jump carries you high into the air.", "dash")
			else:
				give_fx("knock", 1.8); g.shake(1.4); p.hp = maxf(1.0, p.hp - p.max_hp * 0.18); Sfx.play("rumble", 0.0)
				_tell("Tremor", "The Wanderer's foot comes down and the shockwave throws you flat.", "hurt")
		"ribs":
			if r < 0.55:
				give_fx("whisper", 150.0); p.hp = p.max_hp
				_tell("The bones are kind", "A voice at your ear says your name, softly, the way a parent would. Your wounds close.", "magic")
			else:
				_rise_bones()
				_tell("The dead answer", "The whispering turns to a scream inside your skull, and the dead of the plains climb out of the grass.", "kill")
			Sfx.play("whisper", -2.0)
		"sword":
			if r < 0.55:
				give_fx("might", 180.0)
				_tell("The oath answers you", "A hum climbs from the blade into your arm and stays there. Your blows land like a falling giant (+50% damage).", "magic")
			else:
				g.shake(1.0); p.hp = maxf(1.0, p.hp - p.max_hp * 0.3); give_fx("knock", 1.2)
				g.fx_ring(Vector3(p.x, 0.1, p.z), 2.4, Color("#bfe8ff"))
				_tell("The sky notices you", "Lightning finds Oathcleaver, and you were standing too close.", "hurt")
		"face":
			if r < 0.55:
				give_fx("farsight", 180.0)
				_tell("Ommorak favours you", "The great eyes open and look into you. Your sight reaches farther than it ever has.", "magic")
			else:
				give_fx("blind", 35.0)
				_tell("Ommorak judges you", "The great eyes open, and the world shrinks to a few steps of light around you.", "hurt")
			Sfx.play("grind", 0.0)
		"whale":
			if r < 0.6:
				give_fx("starlit", 150.0); p.hp = p.max_hp
				_tell("Starlight", "Light falls from Lumeth's fins. Your wounds close and you feel light on your feet.", "magic")
			else:
				give_fx("dazed", 14.0); g.shake(0.8)
				_tell("Whalesong", "Lumeth's song shakes the air out from under you.", "hurt")
			Sfx.play("drone", -2.0, 0.8)
		"deep":
			if r < 0.55:
				give_fx("abyss", 180.0); p.hp = p.max_hp
				_tell("The Undertow is calm", "The sea carries you. You swim like a seal, and your wounds close.", "magic")
			else:
				give_fx("drag", 7.0); g.shake(0.7)
				_tell("The Undertow pulls", "The water goes cold and drags downward. Fight your way back to the light!", "hurt")
			Sfx.play("drone", 0.0, 0.7)
		"eye":
			if r < 0.5:
				give_fx("rift", 180.0); g.craft.add_mat("shattered.voidash.3", 1); g.craft.add_mat("shattered.gemheart.3", 1)
				_tell("The Rift-Eye approves", "A little of its sight enters you: your blows find every weak place (+30% damage). Shards of its world come loose in your hands.", "magic")
			else:
				give_fx("hunger", 7.0); _rise_void()
				_tell("The Rift-Eye hungers", "It pulls at you, and the void-things climb out of the dark to help it.", "kill")
			Sfx.play("drone", 0.0, 0.6)
		"sleeper":
			if r < 0.55:
				give_fx("dream", 150.0); p.hp = p.max_hp; g.dun.seen.fill(1)
				_tell("The Sleeper's dream is kind", "For a moment you see the whole floor at once, every room, and your wounds close.", "magic")
			else:
				g.shake(1.6); p.hp = maxf(1.0, p.hp - p.max_hp * 0.2); Sfx.play("rumble", 0.0)
				for e in g.enemies:
					if e.hp > 0 and not e.m.get("boss", false): e.dormant = false; e.aggro = true
				_tell("It stirs", "The floor heaves. Every nightmare on this floor wakes up and comes looking for you.", "kill")
			Sfx.play("grind", 0.0)
	g.save_now()
	return true


func _zone_tick() -> void:
	var now := Time.get_unix_time_from_system()
	for id in armed.keys():
		if now - float(inside.get(id, 0.0)) > 8.0: armed.erase(id)


## the risen dead of Kaul-Vorath
func _rise_bones() -> void:
	var p = g.player
	var base: Dictionary = DB.MONS[0]
	for m in DB.MONS:
		if m.body == "knight" and not m.get("boss", false) and m.get("el", "") == "": base = m; break
	var M: Dictionary = base.duplicate()
	M.merge({"name": "Risen Bone", "c": "#d8ceb4", "el": "", "no": 9101, "minF": 1, "elder": false, "boss": false}, true)
	var lv: int = (Wild.level_at(p.x, p.z) if g.in_wild else g.floor_n) + 3
	for i in 5:
		var a := i / 5.0 * TAU + randf(); var r := 4.0 + randf() * 3.0
		var x: float = p.x + cos(a) * r; var z: float = p.z + sin(a) * r
		if g.in_wild and (g.wild.is_wall(x, z) or SafeZone.near(g, x, z)): continue
		var f0: int = g.floor_n; g.floor_n = maxi(1, lv)
		var e = g.spawn(M, x, z)
		g.floor_n = f0
		e.set_meta("wild", true); e.set_meta("lv", lv); e.aggro = true


func _rise_void() -> void:
	var p = g.player
	if g.shattered == null or g.shattered.VOID.is_empty(): return
	var lv: int = Wild.level_at(p.x, p.z) + 2
	for k in ["soldier", "wraith", "crawler"]:
		var a := randf() * TAU
		var e = g.shattered.vb_spawn(k, p.x + cos(a) * 5.0, p.z + sin(a) * 5.0, lv)
		if e: e.aggro = true


# ---------------------------------------------------------------- sounds of the Vast (made like the rest of the game's sounds)

static func _sounds() -> void:
	var S = Engine.get_main_loop().root.get_node_or_null("Sfx") if Engine.get_main_loop() else null
	if S == null or S._snd.has("rumble"): return
	# a deep rumble that falls away: footfalls of the Wanderers, the Sleeper stirring
	var lp := [0.0]
	S._snd["rumble"] = S._make(2.6, func(t, u):
		lp[0] = lp[0] * 0.96 + S._noise() * 0.04
		return (lp[0] * 3.0 + sin(TAU * (42.0 - 18.0 * u) * t) * 0.6) * minf(1.0, u * 30.0) * pow(1.0 - u, 2.0))
	# a long, slow drone with overtones: Lumeth, Thalassor, the Rift-Eye
	S._snd["drone"] = S._make(6.0, func(t, u):
		var f: float = 46.0 * (1.0 - 0.28 * u)
		var w := sin(TAU * f * t + sin(TAU * 0.35 * t) * 2.0) + 0.35 * sin(TAU * f * 2.0 * t) + 0.15 * sin(TAU * f * 3.01 * t)
		return w * 0.45 * minf(1.0, u / 0.3) * minf(1.0, (1.0 - u) / 0.5))
	# stone grinding on stone: eyelids the size of houses
	var bp := [0.0, 0.0]
	S._snd["grind"] = S._make(2.6, func(t, u):
		var n: float = S._noise()
		bp[0] = bp[0] * 0.9 + n * 0.1; bp[1] = bp[1] * 0.75 + (n - bp[0]) * 0.25
		return (bp[0] * 1.6 + bp[1] * 0.8) * (1.0 + 0.5 * sin(TAU * 7.0 * t)) * minf(1.0, u / 0.2) * minf(1.0, (1.0 - u) / 0.2))
	# whispers: breathy syllables made from noise
	var hp := [0.0]
	S._snd["whisper"] = S._make(1.8, func(t, u):
		var n: float = S._noise(); var h: float = n - hp[0]; hp[0] = hp[0] * 0.7 + n * 0.3
		var syl := maxf(0.0, sin(TAU * (3.2 + sin(t * 2.0)) * t))
		return h * 0.35 * syl * minf(1.0, (1.0 - u) / 0.3))


# ---------------------------------------------------------------- the models (unit scale: multiply by the giant's size)

func _gm(c: Color, emis := Color(0, 0, 0), e := 0.0, haze := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.95
	if e > 0.0: m.emission_enabled = true; m.emission = emis; m.emission_energy_multiplier = e
	if haze: m.disable_fog = true; _mats.append([m, c])
	return m


static func _bx(par: Node3D, s: Vector3, p: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s; mi.mesh = bm; mi.material_override = m
	mi.position = p; mi.rotation = rot; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; par.add_child(mi); return mi


static func _sp(par: Node3D, r: float, p: Vector3, m: Material, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = r; sm.height = r * 2.0; sm.radial_segments = 16; sm.rings = 8; mi.mesh = sm
	mi.material_override = m; mi.position = p; mi.scale = sc; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; par.add_child(mi); return mi


## build one giant's body; haze=false for the Hall's statues (they stand in a lit room)
func model(id: String, haze := true) -> Node3D:
	var mg := _mega(id, haze)
	if mg != null: return mg
	var n := Node3D.new()
	var G := giant(id)
	var col := Color(G.get("col", "#a09080"))
	match id:
		"walkers":
			var stone := _gm(Color("#9a8a70"), Color(), 0.0, haze); var dark := _gm(Color("#6e6250"), Color(), 0.0, haze); var moss := _gm(Color("#5a6a3a"), Color(), 0.0, haze)
			var glow := _gm(Color("#ffb060"), Color("#ff9a3a"), 3.0, haze)
			_bx(n, Vector3(0.62, 0.3, 0.4), Vector3(0, 1.02, 0), dark)
			_bx(n, Vector3(0.74, 0.86, 0.48), Vector3(0, 1.48, 0), stone)
			_bx(n, Vector3(0.5, 0.3, 0.52), Vector3(0.05, 1.72, -0.02), dark, Vector3(0.1, 0, 0.08))
			_bx(n, Vector3(0.36, 0.36, 0.36), Vector3(0, 2.06, 0.03), stone)
			for sx in [-0.08, 0.08]: _bx(n, Vector3(0.07, 0.05, 0.04), Vector3(sx, 2.08, 0.22), glow)
			for sx in [-0.3, 0.3]: _sp(n, 0.14, Vector3(sx, 1.93, 0), moss, Vector3(1.3, 0.6, 1.2))
			var legs: Array = []; var arms: Array = []
			for sx in [-0.2, 0.2]:
				var pv := Node3D.new(); pv.position = Vector3(sx, 1.0, 0); n.add_child(pv)
				_bx(pv, Vector3(0.27, 1.0, 0.31), Vector3(0, -0.5, 0), dark)
				_bx(pv, Vector3(0.34, 0.12, 0.46), Vector3(0, -0.96, 0.08), stone)
				legs.append(pv)
				var av := Node3D.new(); av.position = Vector3(sx * 2.35, 1.82, 0); n.add_child(av)
				_bx(av, Vector3(0.22, 0.95, 0.26), Vector3(0, -0.47, 0), stone)
				_bx(av, Vector3(0.26, 0.22, 0.3), Vector3(0, -1.02, 0.02), dark)
				arms.append(av)
			n.set_meta("legs", legs); n.set_meta("arms", arms)
			var l := OmniLight3D.new(); l.light_color = Color("#ff9a3a"); l.light_energy = 0.0 if haze else 0.4; l.omni_range = 0.9; l.position = Vector3(0, 2.08, 0.3); n.add_child(l)
		"ribs":
			var bone := _gm(Color("#e6dcc4"), Color(), 0.0, haze); var bone2 := _gm(Color("#cfc2a2"), Color(), 0.0, haze)
			var z := -1.6
			while z <= 1.7:
				_bx(n, Vector3(0.18, 0.2, 0.12), Vector3(-0.62, 0.1, z), bone2); z += 0.18
			for i in 11:
				var rz := -1.35 + i * 0.235
				var segs := 3 if i % 4 == 3 else 7
				var prev := Vector2(-0.62, 0.1)
				for k in range(1, segs + 1):
					var t := PI * k / 7.0
					var q := Vector2(-0.01 - 0.61 * cos(t), 0.1 + 0.85 * sin(t))
					var mid := (prev + q) / 2.0; var dv := q - prev
					_bx(n, Vector3(dv.length() + 0.03, 0.07, 0.07), Vector3(mid.x, mid.y, rz), bone, Vector3(0, 0, atan2(dv.y, dv.x)))
					prev = q
			_bx(n, Vector3(0.62, 0.5, 0.66), Vector3(-0.05, 0.25, 2.05), bone)
			_bx(n, Vector3(0.5, 0.12, 0.4), Vector3(-0.05, 0.02, 2.3), bone2, Vector3(0.25, 0, 0))
			var hole := _gm(Color("#1a1610"), Color(), 0.0, haze)
			for sx in [-0.2, 0.1]: _bx(n, Vector3(0.14, 0.12, 0.04), Vector3(sx, 0.34, 2.38), hole)
		"sword":
			var earth := _gm(Color("#6a5a48"), Color(), 0.0, haze); var steel := _gm(Color("#b8c8d0"), Color("#9ae8ff"), 0.25, haze)
			var gold := _gm(Color("#c8a040"), Color(), 0.0, haze); var grip := _gm(Color("#4a3a2a"), Color(), 0.0, haze)
			var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.4; cm.bottom_radius = 0.62; cm.height = 0.16; mi.mesh = cm; mi.material_override = earth
			mi.position = Vector3(0, 0.02, 0); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(mi)
			_bx(n, Vector3(0.28, 2.0, 0.06), Vector3(0, 0.7, 0), steel, Vector3(0, 0, 0.04))
			_bx(n, Vector3(0.06, 1.9, 0.07), Vector3(0, 0.7, 0), _gm(Color("#d8f0ff"), Color("#bfeaff"), 0.8, haze), Vector3(0, 0, 0.04))
			_bx(n, Vector3(1.0, 0.12, 0.16), Vector3(0.07, 1.76, 0), gold, Vector3(0, 0, 0.04))
			_bx(n, Vector3(0.09, 0.5, 0.09), Vector3(0.09, 2.07, 0), grip, Vector3(0, 0, 0.04))
			_bx(n, Vector3(0.18, 0.18, 0.18), Vector3(0.1, 2.38, 0), gold)
		"face", "sleeper":
			var sc := _gm(Color("#8a8478") if id == "face" else Color("#8a6aa8"), Color(), 0.0, haze); var dk := _gm(Color("#2a2420"), Color(), 0.0, haze)
			var ir := _gm(Color("#ffcf40") if id == "face" else Color("#e0a0ff"), Color("#ffb020") if id == "face" else Color("#c070ff"), 2.0, haze)
			_sp(n, 1.0, Vector3(0, -0.1, 0), sc, Vector3(1.5, 1.0, 0.8))
			_bx(n, Vector3(1.6, 0.18, 0.3), Vector3(0, 0.66, 0.6), sc)
			for sx in [-0.5, 0.5]:
				_sp(n, 0.25, Vector3(sx, 0.42, 0.6), dk)
				_sp(n, 0.14, Vector3(sx, 0.42, 0.72), ir)
			_bx(n, Vector3(0.3, 0.45, 0.35), Vector3(0, 0.16, 0.84), sc)
			_bx(n, Vector3(0.72, 0.08, 0.1), Vector3(0, -0.2, 0.76), dk)
			if id == "face": _sp(n, 0.9, Vector3(0, 0.72, -0.1), _gm(Color("#5a6a3a"), Color(), 0.0, haze), Vector3(1.4, 0.25, 0.9))
			var lids: Array = []
			for sx in [-0.5, 0.5]:
				var pv := Node3D.new(); pv.position = Vector3(sx, 0.68, 0.66); n.add_child(pv)
				_bx(pv, Vector3(0.62, 0.52, 0.14), Vector3(0, -0.26, 0.12), sc)
				lids.append(pv)
			n.set_meta("lids", lids)
		"whale", "deep":
			var body := _gm(Color("#2a3c78") if id == "whale" else Color("#0a1420"), Color("#2a4a9a"), 0.9 if id == "whale" else 0.0, haze)
			var belly := _gm(Color("#5a6a9a") if id == "whale" else Color("#1a2430"), Color(), 0.0, haze)
			_sp(n, 1.0, Vector3.ZERO, body, Vector3(0.32, 0.26, 1.0))
			_sp(n, 1.0, Vector3(0, -0.06, 0.1), belly, Vector3(0.26, 0.2, 0.8))
			_bx(n, Vector3(0.72, 0.04, 0.26), Vector3(0, 0.02, -1.08), body)
			for s in [-1.0, 1.0]: _bx(n, Vector3(0.5, 0.03, 0.2), Vector3(s * 0.42, -0.08, 0.25), body, Vector3(0, s * -0.4, s * -0.3))
			if id == "whale":
				var star := StandardMaterial3D.new(); star.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; star.albedo_color = Color("#e8f4ff"); star.disable_fog = true
				var rng := RandomNumberGenerator.new(); rng.seed = 77
				for i in 70:
					var a := rng.randf_range(-1.2, 1.2); var zz := rng.randf_range(-0.9, 0.9)
					var k := sqrt(maxf(0.0, 1.0 - zz * zz))
					_bx(n, Vector3.ONE * 0.012, Vector3(sin(a) * 0.32 * k, cos(a) * 0.26 * k + 0.004, zz), star)
		"eye":
			var mi2 := MeshInstance3D.new(); var cm2 := CylinderMesh.new(); cm2.top_radius = 1.0; cm2.bottom_radius = 1.0; cm2.height = 0.02; cm2.radial_segments = 40; mi2.mesh = cm2
			var em := StandardMaterial3D.new(); em.albedo_texture = eye_tex(); em.emission_enabled = true; em.emission_texture = eye_tex(); em.emission_energy_multiplier = 0.55
			mi2.material_override = em; n.add_child(mi2)
			var pu := _sp(n, 0.17, Vector3(0, 0.02, 0), _gm(Color("#050008"), Color(), 0.0, false), Vector3(0.45, 0.05, 1.0)); n.set_meta("pupil", pu)
	return n


## the new carved and painted models (MegaArt, data/mega.json); null keeps the old block build above
const MEGA_OF := {"walkers": "walker", "ribs": "ribs", "sword": "sword", "face": "face", "sleeper": "face", "whale": "whale", "deep": "whale"}
const MEGA_LOOK := {"face": {"glow": "#ffcf40"}, "sleeper": {"stone": "#b49ad0", "moss": "#8a7aa0", "glow": "#e0a0ff"}, "walkers": {"glow": "#ffb060"},
	"sword": {"glow": "#bfeaff"}, "whale": {"hide": "#4a6ab8", "belly": "#8a9ac8", "e": "#2a4a9a"}, "deep": {"hide": "#1a2838", "belly": "#2a3440"}}
func _mega(id: String, haze: bool) -> Node3D:
	if not MEGA_OF.has(id): return null
	var n := MegaArt.scene(MEGA_OF[id])
	if n == null: return null
	var L: Dictionary = MEGA_LOOK.get(id, {})
	var over := {}
	for slot in ["stone", "moss", "hole", "glow", "bone", "steel", "gold", "grip", "earth", "hide", "belly"]:
		var m: StandardMaterial3D = MegaArt.slot_mat(slot, MEGA_OF[id]).duplicate()
		if L.has(slot):
			if slot == "glow": m.albedo_color = Color(L[slot]); m.emission = Color(L[slot])
			else: m.albedo_color = Color(L[slot])
		if slot == "hide" and L.has("e"): m.emission_enabled = true; m.emission = Color(L.e); m.emission_energy_multiplier = 0.5
		if haze: m.disable_fog = true; _mats.append([m, m.albedo_color])
		over[slot] = m
	MegaArt.dress(n, MEGA_OF[id], over)
	match id:
		"walkers":
			n.set_meta("legs", [MegaArt.part(n, "leg_n"), MegaArt.part(n, "leg_p")]); n.set_meta("arms", [MegaArt.part(n, "arm_n"), MegaArt.part(n, "arm_p")])
			var l := OmniLight3D.new(); l.light_color = Color("#ff9a3a"); l.light_energy = 0.0 if haze else 0.4; l.omni_range = 0.9; l.position = Vector3(0, 2.08, 0.3); n.add_child(l)
		"face", "sleeper":
			n.set_meta("lids", [MegaArt.part(n, "lid_n"), MegaArt.part(n, "lid_p")])
		"whale":
			var star := StandardMaterial3D.new(); star.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; star.albedo_color = Color("#e8f4ff"); star.disable_fog = true
			var rng := RandomNumberGenerator.new(); rng.seed = 77
			for i in 70:
				var a := rng.randf_range(-1.2, 1.2); var zz := rng.randf_range(-0.9, 0.9)
				var k := sqrt(maxf(0.0, 1.0 - zz * zz))
				_bx(n, Vector3.ONE * 0.012, Vector3(sin(a) * 0.33 * k, cos(a) * 0.27 * k + 0.004, zz), star)
	return n


## the Rift-Eye's face, painted once
static var _eyet: ImageTexture
static func eye_tex() -> ImageTexture:
	if _eyet: return _eyet
	var W := 128
	var im := Image.create(W, W, false, Image.FORMAT_RGBA8)
	var c := W / 2.0
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for y in W:
		for x in W:
			var d := Vector2(x - c, y - c).length() / c
			var col := Color("#d8cdbb")
			if d < 0.4: col = Color("#2a0a3a").lerp(Color("#9a5ab8"), clampf(d / 0.4, 0, 1))
			elif d > 0.85: col = col.lerp(Color("#3a1a20"), (d - 0.85) / 0.15 * 0.6)
			im.set_pixel(x, y, col)
	for i in 60:
		var a := rng.randf() * TAU; var r := c * 0.98
		for k in 30:
			r -= c * 0.02; var b := a + rng.randf_range(-0.2, 0.2)
			var px := int(c + cos(b) * r); var py := int(c + sin(b) * r)
			if r > c * 0.42 and px >= 0 and py >= 0 and px < W and py < W: im.set_pixel(px, py, Color("#8c1e28"))
	_eyet = ImageTexture.create_from_image(im)
	return _eyet


## Thalassor's shadow on the water, painted once
static var _deept: ImageTexture
static func deep_tex() -> ImageTexture:
	if _deept: return _deept
	var w := 256; var h := 64
	var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var u := float(x) / w; var v := float(y) / h
			var a := 0.0
			var e := pow((u - 0.5) / 0.44, 2) + pow((v - 0.5) / 0.22, 2)
			if e < 1.0: a = 1.0 - e * 0.6
			var e2 := pow((u - 0.9) / 0.08, 2) + pow((v - 0.5) / 0.16, 2)
			if e2 < 1.0: a = maxf(a, 1.0 - e2 * 0.6)
			if absf(v - 0.5) < (0.48 * (1.0 - absf(u - 0.6) / 0.1)) and absf(u - 0.6) < 0.1: a = maxf(a, 0.7)
			if u < 0.08 and absf(v - 0.5) < 0.3 * (1.0 - u / 0.08) + 0.05: a = maxf(a, 0.7)
			im.set_pixel(x, y, Color(0, 0.03, 0.08, a))
	_deept = ImageTexture.create_from_image(im)
	return _deept


# ---------------------------------------------------------------- the world tick

## place a giant: past NEAR it is drawn nearer and smaller along the same line, so it looks the same
func _place(n: Node3D, wx: float, wy: float, wz: float, yaw: float, k: float) -> float:
	var cam: Vector3 = g.player.cam.global_position if g.player.cam.is_inside_tree() else Vector3(g.player.x, 1.6, g.player.z)
	var dv := Vector3(wx, wy, wz) - cam
	var d := Vector2(dv.x, dv.z).length()
	var f := 1.0 if d < NEAR else NEAR / d
	n.position = cam + dv * f
	n.scale = Vector3.ONE * k * f
	n.rotation.y = yaw
	return d


func walk_pos(i: int, t: float) -> Dictionary:
	var W: Dictionary = GWALK[i]
	var a: float = W.ph + W.dir * t * GWSP / W.r
	return {"x": W.cx + cos(a) * W.r, "z": W.cz + sin(a) * W.r, "yaw": atan2(-sin(a) * W.dir, cos(a) * W.dir)}


func tick(dt: float) -> void:
	_fx_tick(dt)
	_zone_tick()
	if sl != null and not g.in_wild and not g.in_town: _sleeper_tick(dt)
	var out: bool = not g.in_wild or g.in_cave or g.in_town
	visible = not out
	if out: _npc_tick(true); return
	var p = g.player
	var fogc: Color = g.env.fog_light_color
	for m in _mats:
		if is_instance_valid(m[0]): pass
	_walk_tick(dt, p)
	_stat_tick(dt, p)
	_whale_tick(dt, p)
	_deep_tick(dt, p)
	_eye_tick(dt, p)
	_npc_tick(false)
	# the distance haze (giants don't take the fog, or they'd vanish; they fade to its colour instead)
	_haze(fogc)


var _haze_t := 0.0
func _haze(fogc: Color) -> void:
	_haze_t -= 0.016
	if _haze_t > 0.0: return
	_haze_t = 0.5
	var p = g.player
	_mats = _mats.filter(func(m): return is_instance_valid(m[0]) and m[0].get_reference_count() > 1)
	for m in _mats:
		m[0].albedo_color = (m[1] as Color).lerp(fogc, 0.35)


func _walk_tick(dt: float, p) -> void:
	var t := Time.get_unix_time_from_system()
	for i in 3:
		var q := walk_pos(i, t)
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		var I = walk[i]
		if I == null:
			if d > 4200.0: continue
			I = {"node": model("walkers"), "ph": 0.0}; add_child(I.node); walk[i] = I
		if d > 4600.0: I.node.queue_free(); walk[i] = null; continue
		var gy: float = Wild.gy(q.x, q.z) - 1.0
		_place(I.node, q.x, gy, q.z, q.yaw, GWSC)
		var ph := fposmod(t * GWTS / 1.4, 1.0)
		var sw := sin(ph * TAU) * 0.32
		var legs: Array = I.node.get_meta("legs"); var arms: Array = I.node.get_meta("arms")
		legs[0].rotation.x = sw; legs[1].rotation.x = -sw; arms[0].rotation.x = -sw * 0.7; arms[1].rotation.x = sw * 0.7
		for s in [0.06, 0.56]:
			if (I.ph < s and ph >= s) or (I.ph > ph and s < ph):
				var v := maxf(0.0, 1.0 - d / 1600.0)
				if v > 0.0: Sfx.play("rumble", linear_to_db(v * 1.1) - 2.0); g.shake(v * 0.9)
		I.ph = ph
		if d < 520.0: find("walkers")
		# underfoot: the feet are pillars you can't walk through
		if not Wild.deep:
			for k in 2:
				var foot: Vector3 = Vector3(q.x, gy, q.z) + Basis(Vector3.UP, q.yaw) * (Vector3(-0.2 + 0.4 * k, 1.0, 0) + Basis(Vector3.RIGHT, legs[k].rotation.x) * Vector3(0, -1.0, 0.08)) * GWSC
				var fd := Vector2(p.x - foot.x, p.z - foot.z)
				if fd.length() < 9.0 and foot.y - gy < 12.0:
					var push := fd.normalized() * (9.0 - fd.length())
					p.x += push.x; p.z += push.y
				if fd.length() < 70.0: zone("walkers")


func _stat_tick(dt: float, p) -> void:
	for id in GSITE:
		var S0: Dictionary = GSITE[id]
		var near_any: bool = st().pos.has(id) or Vector2(S0.x - p.x, S0.z - p.z).length() < 4000.0
		if not near_any: continue
		var pos := site(id)
		var d := Vector2(pos.x - p.x, pos.y - p.z).length()
		var I = stat.get(id)
		if I == null:
			if d > 3800.0: continue
			I = {"node": model(id), "lid": 0.0, "open": false}; add_child(I.node); stat[id] = I
			if id == "sword":
				var l := OmniLight3D.new(); l.light_color = Color("#9ae8ff"); l.light_energy = 1.4; l.omni_range = 0.9; l.position = Vector3(0, 1.7, 0); I.node.add_child(l); I.light = l
		if d > 4200.0: I.node.queue_free(); stat.erase(id); continue
		var gy: float = Wild.gy(pos.x, pos.y) - (1.5 if id == "ribs" else (3.0 if id == "sword" else 2.0))
		_place(I.node, pos.x, gy, pos.y, S0.yaw, S0.sc)
		if d < (700.0 if id == "face" else (260.0 if id == "ribs" else 600.0)): find(id)
		# to the giant's own coordinates
		var c := cos(S0.yaw); var sn := sin(S0.yaw)
		var lx: float = (p.x - pos.x) * c - (p.z - pos.y) * sn
		var lz: float = (p.x - pos.x) * sn + (p.z - pos.y) * c
		var k: float = S0.sc
		var near: bool = not Wild.deep
		var now := Time.get_unix_time_from_system()
		match id:
			"ribs":
				var ins: bool = absf(lx) < 0.62 * k and lz > -1.45 * k and lz < 1.2 * k
				if near and ins:
					zone("ribs")
					if now > _wt: _wt = now + 2.5 + randf() * 4.0; Sfx.play("whisper", -4.0)
				elif near and d < 260.0 and now > _wt: _wt = now + 7.0 + randf() * 7.0; Sfx.play("whisper", -14.0)
				if near:
					var pushf := func(cx: float, cz: float, r: float) -> void:
						var dx: float = lx - cx; var dz: float = lz - cz; var dd := sqrt(dx * dx + dz * dz)
						if dd < r:
							var m: float = (r - dd) / maxf(dd, 0.001); var gx: float = dx * m; var gz: float = dz * m
							p.x += gx * c + gz * sn; p.z += -gx * sn + gz * c
							lx += gx; lz += gz
					var zz := -1.6
					while zz <= 1.7: pushf.call(-0.62 * k, zz * k, 0.1 * k); zz += 0.18
					for i in 11:
						if i % 4 == 3: continue
						pushf.call(0.6 * k, (-1.35 + i * 0.235) * k, 0.055 * k)
					pushf.call(-0.05 * k, 2.05 * k, 0.34 * k)
			"sword":
				if near and d < 46.0: zone("sword")
				if near and d < 42.0:
					var m2 := (42.0 - d) / maxf(d, 0.001); p.x += (p.x - pos.x) * m2; p.z += (p.z - pos.y) * m2
				if I.has("light"): I.light.light_energy = 1.2 + sin(now * 2.3) * 0.4
			"face":
				var front: bool = lz > 0.3 * k and lz < 3.2 * k and absf(lx) < 1.6 * k
				var want := 1.0 if near and front and d < 200.0 else 0.0
				I.lid += (want - I.lid) * minf(1.0, dt * 1.3)
				for L in I.node.get_meta("lids"): L.rotation.x = -I.lid * 1.25
				if want > 0.0 and I.lid > 0.45: zone("face")
				if want > 0.0 and not I.open: I.open = true; Sfx.play("grind", -2.0)
				if want == 0.0: I.open = false
				if near and d < 70.0:
					var m3 := (70.0 - d) / maxf(d, 0.001); p.x += (p.x - pos.x) * m3; p.z += (p.z - pos.y) * m3


func _night() -> bool: return g.sky.tod > 0.55 or g.sky.tod < 0.02


func _whale_tick(dt: float, p) -> void:
	var now := Time.get_unix_time_from_system()
	if whale == null:
		if not _night() or Wild.deep: next.erase("whale"); return
		if not next.has("whale"): next.whale = now + (150.0 + randf() * 240.0 if found("whale") else 45.0 + randf() * 60.0); return
		if now < float(next.whale): return
		spawn_whale()
		return
	var W = whale
	W.x += W.dx * 42.0 * dt; W.z += W.dz * 42.0 * dt
	var d := _place(W.node, W.x, W.y + sin(now * 0.15) * 8.0, W.z, atan2(W.dx, W.dz), 170.0)
	if d < 2200.0: find("whale")
	if now > _ws and d < 2400.0: _ws = now + 9.0 + randf() * 6.0; Sfx.play("drone", linear_to_db(maxf(0.01, 1.0 - d / 2400.0) * 0.8), 0.95 + randf() * 0.2)
	if d < 170.0: zone("whale")
	var ahead: float = (p.x - W.x) * W.dx + (p.z - W.z) * W.dz
	if ahead < -3000.0 or (not _night() and ahead < -600.0): W.node.queue_free(); whale = null; next.erase("whale")


## Lumeth comes swimming across the night sky
func spawn_whale(dist := 2600.0) -> void:
	var p = g.player
	var a := randf() * TAU; var off := (randf() - 0.5) * 80.0
	var dx := cos(a); var dz := sin(a)
	whale = {"node": model("whale"), "dx": dx, "dz": dz, "x": p.x - dx * dist - dz * off, "z": p.z - dz * dist + dx * off, "y": 200.0 + randf() * 60.0}
	add_child(whale.node); next.erase("whale")


func _deep_tick(dt: float, p) -> void:
	var now := Time.get_unix_time_from_system()
	var sea: bool = not Wild.deep and p.swim and Wild.land_at(p.x, p.z) == "sea"
	if deep == null:
		if not sea: next.erase("deep"); return
		if not next.has("deep"): next.deep = now + (120.0 + randf() * 200.0 if found("deep") else 20.0 + randf() * 25.0)
		if now < float(next.deep): return
		spawn_deep()
		return
	var D0 = deep
	D0.x += D0.dx * 16.0 * dt; D0.z += D0.dz * 16.0 * dt
	var along: float = (p.x - D0.x) * D0.dx + (p.z - D0.z) * D0.dz
	var side: float = absf((p.x - D0.x) * D0.dz - (p.z - D0.z) * D0.dx)
	var d := Vector2(p.x - D0.x, p.z - D0.z).length()
	D0.node.position = Vector3(D0.x, Wild.gy(p.x, p.z) + 0.12, D0.z); D0.node.rotation.y = atan2(D0.dx, D0.dz) + PI / 2.0
	D0.mat.albedo_color.a = minf(0.72, maxf(0.0, 1.0 - d / 900.0) * 1.1)
	if now > _dh and d < 900.0: _dh = now + 5.0; Sfx.play("drone", linear_to_db(maxf(0.01, 1.0 - d / 900.0) * 0.9), 0.75); g.shake(0.15)
	if sea and absf(along) < 220.0 and side < 55.0: zone("deep")
	if d < 500.0: find("deep")
	if along < -900.0: D0.node.queue_free(); deep = null


func spawn_deep() -> void:
	var p = g.player
	var a := randf() * TAU
	var mi := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(520, 130); mi.mesh = pm
	var m := StandardMaterial3D.new(); m.albedo_texture = deep_tex(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 1, 1, 0); m.disable_fog = true; m.no_depth_test = false; m.render_priority = 2
	mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	deep = {"node": mi, "mat": m, "dx": cos(a), "dz": sin(a), "x": p.x - cos(a) * 800.0, "z": p.z - sin(a) * 800.0}
	next.erase("deep")


func _eye_tick(dt: float, p) -> void:
	var s := st()
	if not s.pos.has("eye"):
		if not (Wild.deep and Wild.land_at(p.x, p.z) == "shattered"): return
		# the first time you go down into a chasm, the Eye is waiting a little way along it
		var best = null
		for t in 400:
			var a := randf() * TAU; var r := 30.0 + randf() * 90.0
			var x := int(p.x + cos(a) * r); var z := int(p.z + sin(a) * r)
			if g.wild.tile(x, z) == Wild.T_CHASM and g.wild.tile(x + 2, z) == Wild.T_CHASM and g.wild.tile(x, z + 2) == Wild.T_CHASM: best = {"x": x, "z": z}; break
		if best == null: return
		s.pos.eye = best
	var E: Dictionary = s.pos.eye
	var ex: float = float(E.x) + 0.5; var ez: float = float(E.z) + 0.5
	var d := Vector2(ex - p.x, ez - p.z).length()
	if eye == null:
		if d > 900.0: return
		var n := Node3D.new(); add_child(n)
		var body := model("eye", false); body.scale = Vector3(14, 1, 14); n.add_child(body)
		var lids: Array = []
		var lm := StandardMaterial3D.new(); lm.albedo_color = Color("#4a4048"); lm.emission_enabled = true; lm.emission = Color("#140e14")
		if MegaArt.on(): lm = MegaArt.mat("stone", 0.25, Color("#8a7a88")).duplicate(); lm.emission_enabled = true; lm.emission = Color("#140e14")
		for sgn in [-1.0, 1.0]:
			var lid := _bx(n, Vector3(29.0, 0.1, 14.5), Vector3(0, 0.08, sgn * 7.25), lm); lids.append(lid)
		eye = {"node": n, "body": body, "lids": lids, "x": ex, "z": ez, "open": 0.0, "s": false}
	eye.node.visible = Wild.deep
	eye.node.position = Vector3(ex, -Wild.CD + 0.05, ez)
	if d > 1100.0: eye.node.queue_free(); eye = null; return
	var on: bool = Wild.deep and d < 30.0
	var want := 1.0 if on else (0.35 if Wild.deep and d < 60.0 else 0.0)
	eye.open += (want - eye.open) * minf(1.0, dt * 1.3)
	for i in 2: eye.lids[i].position.z = (1.0 if i else -1.0) * (7.25 + eye.open * 14.0)
	var a2 := atan2(p.z - ez, p.x - ex); var off := minf(0.6, d * 0.02)
	var pu: Node3D = eye.body.get_meta("pupil"); pu.position = Vector3(cos(a2) * off, 0.02, sin(a2) * off); pu.rotation.y = -a2 + PI / 2.0
	if d < 150.0 and Wild.deep: find("eye")
	if on and eye.open > 0.45: zone("eye")
	if on and not eye.s: eye.s = true; Sfx.play("grind", -3.0)
	if not on: eye.s = false


# ---------------------------------------------------------------- the Sleeper Below: a pit on some dungeon floors

## called when a normal dungeon floor is built
func on_floor() -> void:
	if sl != null and is_instance_valid(sl.node): sl.node.queue_free()
	sl = null
	if g.in_title or g.in_wild or g.in_cave or g.floor_n < 3: return
	var h: int = (g.floor_n * 2654435761 ^ (g.slot * 97)) & 0x7fffffff
	if h % 100 >= 22: return
	place_sleeper(h)


func place_sleeper(h := 0) -> bool:
	var dun = g.dun; var p = g.player
	var cand: Array = dun.rooms.filter(func(r): return r.w >= 7 and r.h >= 7 and Vector2(r.cx - p.x, r.cz - p.z).length() > 6.0 \
		and not (not dun.stairs.is_empty() and absf(dun.stairs.cx - r.cx) < 4 and absf(dun.stairs.cz - r.cz) < 4) and r != g.extras.boss_room)
	if cand.is_empty(): return false
	var r: Dictionary = cand[h % cand.size()]
	var cx: float = r.x + floori(r.w / 2.0) + 0.5; var cz: float = r.z + floori(r.h / 2.0) + 0.5
	var RP := 2.4
	for z in range(floori(cz - RP), floori(cz + RP) + 1):
		for x in range(floori(cx - RP), floori(cx + RP) + 1):
			if Vector2(x + 0.5 - cx, z + 0.5 - cz).length() < RP: dun.map[z * dun.N + x] = 1
	var n := Node3D.new(); n.position = Vector3(cx, 0, cz); add_child(n)
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = RP; cm.bottom_radius = RP; cm.height = 0.02; cm.radial_segments = 28; mi.mesh = cm
	var bm := StandardMaterial3D.new(); bm.albedo_color = Color("#030204"); bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mi.material_override = bm; mi.position.y = 0.015; n.add_child(mi)
	var rim := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = RP - 0.05; tm.outer_radius = RP + 0.45; rim.mesh = tm; rim.scale = Vector3(1, 0.25, 1)
	var rm := StandardMaterial3D.new(); rm.albedo_color = Color("#3a322a")
	if MegaArt.on(): rm = MegaArt.mat("stone", 1.5, Color("#6a5a4a"))
	rim.material_override = rm; rim.position.y = 0.03; n.add_child(rim)
	var eyes: Array = []
	for sx in [-0.55, 0.55]:
		var e := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.28; sm.height = 0.56; e.mesh = sm; e.scale = Vector3(1, 0.05, 0.55)
		var em := StandardMaterial3D.new(); em.albedo_color = Color("#2a1038"); em.emission_enabled = true; em.emission = Color("#c070ff"); em.emission_energy_multiplier = 0.0
		e.material_override = em; e.position = Vector3(sx, 0.03, -0.2); n.add_child(e); eyes.append(em)
	var l := OmniLight3D.new(); l.light_color = Color("#b070ff"); l.light_energy = 0.0; l.omni_range = 4.0; l.position.y = 0.5; n.add_child(l)
	sl = {"node": n, "x": cx, "z": cz, "R": RP, "lid": 0.0, "eyes": eyes, "light": l, "s": false}
	return true


func _sleeper_tick(dt: float) -> void:
	if not is_instance_valid(sl.node): sl = null; return
	var p = g.player
	var d := Vector2(p.x - sl.x, p.z - sl.z).length()
	var want := 1.0 if d < sl.R + 1.6 else 0.0
	sl.lid += (want - sl.lid) * minf(1.0, dt * 1.3)
	for em in sl.eyes: em.emission_energy_multiplier = sl.lid * 3.0
	sl.light.light_energy = sl.lid * 1.5
	if d < 14.0: find("sleeper")
	if d < sl.R + 1.4 and sl.lid > 0.4: zone("sleeper")
	if want > 0.0 and not sl.s: sl.s = true; Sfx.play("grind", -2.0)
	if want == 0.0: sl.s = false
	var now := Time.get_unix_time_from_system()
	if d < 10.0 and now > _st: _st = now + 6.0 + randf() * 6.0; Sfx.play("whisper", -10.0)


func clear_floor() -> void:
	if sl != null and is_instance_valid(sl.node): sl.node.queue_free()
	sl = null


# ---------------------------------------------------------------- people who remember the Vast

func _npc_tick(off: bool) -> void:
	var p = g.player
	for id in GSITE:
		var n = npcs.get(id)
		if off or Wild.deep:
			if n != null: n.node.queue_free(); npcs.erase(id)
			continue
		if not st().pos.has(id): continue
		var S0: Dictionary = GSITE[id]; var pos := site(id)
		var r := 95.0 if id == "ribs" else (110.0 if id == "face" else 60.0)
		var nx: float = pos.x + sin(S0.yaw + 0.6) * r; var nz: float = pos.y + cos(S0.yaw + 0.6) * r
		var d := Vector2(nx - p.x, nz - p.z).length()
		if n == null and d < 160.0:
			var N: Dictionary = D.GNPCS[S0.npc]
			var f := Folk.make(_folk_kind(N.folk), "", "", 1.0, hash(S0.npc), S0.npc); f.position = Vector3(nx, Wild.gy(nx, nz), nz); f.player_ref = g.player
			add_child(f); npcs[id] = {"node": f, "x": nx, "z": nz, "gk": S0.npc}
		elif n != null and d > 240.0: n.node.queue_free(); npcs.erase(id)


static func _folk_kind(f: String) -> String:
	return {"sage": "robe", "monk": "robe", "noble": "noble", "farmer": "villager", "lad": "villager"}.get(f, "villager")


func near_station():
	if not g.in_wild or Wild.deep: return null
	var p = g.player
	for id in npcs:
		var n: Dictionary = npcs[id]
		if Vector2(n.x - p.x, n.z - p.z).length() < 2.2: return {"key": "gnpc", "n": "listen to " + D.GNPCS[n.gk].name, "gk": n.gk}
	return null


## one line from someone who remembers (gTalk); G again for the next
func talk(gk: String) -> String:
	var N: Dictionary = D.GNPCS[gk]
	var s := st(); var i := int(s.talk.get(gk, 0)); s.talk[gk] = i + 1
	var line: String = N.lines[mini(i, N.lines.size() - 1)]
	g.say(N.name + ": " + line, Color("#ffcf9a"))
	if i + 1 >= N.lines.size(): g.say("They have told you all they know.", Color("#a89a86"))
	Sfx.play("magic", -18.0, 0.6)
	return line


# ---------------------------------------------------------------- the books

func pages_open(gid: String) -> int:
	if gid == "chron": return D.GCHRON.pages.size()
	return 1 + (1 if found(gid) else 0) + (1 if meets(gid) >= 1 else 0) + (1 if meets(gid) >= 3 else 0)


func unlock_text(G: Dictionary, i: int) -> String:
	if i == 1: return "Find %s to fill this page. %s" % [G.name, G.hint]
	if i == 2: return "Stand before %s and live through it to fill this page." % G.name
	return "Stand before %s three times to fill this page." % G.name


# ---------------------------------------------------------------- the Chronicle of Forgeborn (L)

func lore_ok(c: Dictionary) -> bool:
	return not c.get("lock", false) or g.prog.get("rlore", {}).has(c.id)


## open a locked chapter (later parts: the God Dragons, the Chained King, Yusoshi)
func lore_open(id: String) -> void:
	if not g.prog.has("rlore") or not (g.prog.rlore is Dictionary): g.prog.rlore = {}
	if g.prog.rlore.has(id): return
	g.prog.rlore[id] = 1
	for c in D.RLORE:
		if c.id == id: g.say("New chapter in the Chronicle: " + c.t + " (press L to read)", Color("#ffcf9a"))


# ---------------------------------------------------------------- the pages (drawn in the stations window)

var bk := ""     # the book open: a giant's id, "chron" or "forge"
var bp := 0      # its page


func open_book(id: String, page := 0) -> void:
	bk = id; bp = page
	g.stations.open("vbook")


func draw_book(s, R: Rect2, x: float, y: float) -> void:
	var W := minf(1080.0, R.size.x - 60)   # the page's full width (it used to keep to the left half)
	if (bk == "forge" or bk == "mine") and g.chron:   # two tabs: the history of the world, and your own; the title goes under them
		s._btn(Rect2(x, y - 20, 250, 26), "The Chronicle of Forgeborn", "vxtab", "forge", true, bk == "forge")
		s._btn(Rect2(x + 258, y - 20, 180, 26), "Your Chronicle", "vxtab", "mine", true, bk == "mine")
		y += 40
		if bk == "mine": g.chron.draw(s, R, x, y); return
	if bk == "forge":
		var L: Array = D.RLORE
		bp = clampi(bp, 0, L.size() - 1)
		s._txt(Vector2(x, y), "The Chronicle of Forgeborn", 26, Color("#e8d8b0"))
		var per := maxi(1, int((R.size.x - 60.0) / 80.0))
		for i in L.size():
			s._btn(Rect2(x + (i % per) * 80, y + 14 + (i / per) * 30, 74, 26), str(L[i].t).split(".")[0], "vxpg", i, true, i == bp)
		y += 14 + ((L.size() - 1) / per + 1) * 30 + 14
		var C: Dictionary = L[bp]
		s._txt(Vector2(x, y), C.t, 22, Color("#ffcf9a")); y += 28
		if not lore_ok(C):
			s._wrap(Vector2(x, y), "This chapter is still blank. Some things in the Chronicle are only written once you have lived them.", 16, Color("#8a8494"), W)
			return
		var sz := 15   # a long chapter on a small screen: smaller letters before it runs off the page
		while sz > 12:
			var h := 0.0
			for para in C.p: h += UIKit.wrap_lines(str(para), W, sz).size() * (sz + 5) + 10
			if h <= R.end.y - 40.0 - y: break
			sz -= 1
		for para in C.p: y = s._wrap(Vector2(x, y), para, sz, Color("#efe6d6"), W) + 10
		return
	var G: Dictionary = D.GCHRON if bk == "chron" else giant(bk)
	if G.is_empty(): return
	var pages: Array = G.pages
	bp = clampi(bp, 0, pages.size() - 1)
	var open := pages_open(bk)
	s._txt(Vector2(x, y), G.get("title", G.get("name", "")), 26, Color("#e8d8b0"))
	if bk != "chron": s._txt(Vector2(x, y + 22), G.ep, 14, Color(G.col))
	y += 44
	for i in pages.size():
		s._btn(Rect2(x + i * 70, y, 64, 26), "Page %d" % (i + 1), "vxpg", i, true, i == bp)
	s._btn(Rect2(x + pages.size() * 70 + 20, y, 120, 26), "The Journal", "vxjour", null)
	y += 50
	if bp >= open:
		s._txt(Vector2(x, y), "This page is blank.", 20, Color("#8a8494")); y += 30
		s._wrap(Vector2(x, y), unlock_text(G, bp), 15, Color("#c9c4d4"), W)
		return
	s._txt(Vector2(x, y), pages[bp][0], 22, Color("#ffcf9a")); y += 30
	s._wrap(Vector2(x, y), pages[bp][1], 16, Color("#efe6d6"), W)


## the Journal of the Vast: each giant, where it is said to be, how many pages you hold
func draw_journal(s, R: Rect2, x: float, y: float) -> void:
	s._txt(Vector2(x, y), "The Journal of the Vast", 26, Color("#e8d8b0")); y += 22
	s._txt(Vector2(x, y), "%d of %d found. Read their books at the Old Kings' Hall in Aldmoor, or here." % [n_found(), giants().size()], 13, Color("#a89a86")); y += 26
	for G in giants():
		var f := found(G.id)
		s._txt(Vector2(x, y + 16), G.name if f else "? ? ?", 17, Color(G.col) if f else Color("#8a8494"))
		s._txt(Vector2(x + 260, y + 16), G.land, 13, Color("#c9c4d4"))
		s._txt(Vector2(x + 560, y + 16), "met %d · %d/4 pages" % [meets(G.id), pages_open(G.id)], 13, Color("#a89a86"))
		s._btn(Rect2(R.end.x - 140, y, 100, 24), "Read", "vxbook", G.id)
		y += 30
	y += 6
	s._btn(Rect2(x, y, 260, 26), "The Chronicle of the Old Kings", "vxbook", "chron")
	s._btn(Rect2(x + 270, y, 260, 26), "The Chronicle of Forgeborn (L)", "vxbook", "forge")
	y += 40
	var tips: Array = D.get("GTIPS", [])
	if not tips.is_empty(): s._wrap(Vector2(x, y), "“" + str(tips[int(Time.get_unix_time_from_system() / 20.0) % tips.size()]) + "”", 14, Color("#c8b8a0"), minf(760.0, R.size.x - 80))


func act(s, a: String, arg) -> void:
	if a.begins_with("vxc"): g.chron.act(s, a, arg); return   # Your Chronicle (scripts/chronicle.gd)
	match a:
		"vxtab": bk = str(arg); bp = 0
		"vxpg": bp = int(arg)
		"vxbook": open_book(str(arg))
		"vxjour": s.mode = "discover"; s.jt = "vast"


# ---------------------------------------------------------------- the world map

func map_marks(wm) -> void:
	var t := Time.get_unix_time_from_system()
	if found("walkers"):
		for i in 3:
			var q := walk_pos(i, t)
			if not wm._sym(Vector2(q.x, q.z), "titan", 16, Color("#b89a6a")): wm._dot(Vector2(q.x, q.z), 5.0, Color("#b89a6a"))
			wm._txt(wm.to_screen(Vector2(q.x, q.z)) + Vector2(0, -9), GWALK[i].n, 11, Color("#e0c89a"))
	for id in GSITE:
		if not found(id): continue
		var pos := site(id)
		if not wm._sym(pos, "titan", 16, Color(giant(id).col)): wm._dot(pos, 5.0, Color(giant(id).col))
		wm._txt(wm.to_screen(pos) + Vector2(0, -9), giant(id).name, 11, Color(giant(id).col))


# ---------------------------------------------------------------- the Old Kings' Hall (gHallBuild), inside Aldmoor

## the rooms, statues, lecterns, chests and the treasury; t is the town, the room is x0..x0+W, z0..z0+Dd
func build_hall(t, x0: int, z0: int, W: int, Dd: int, H: float) -> void:
	var N := 40
	var wm: Material = t._surf("castle", Color("#c8c0b0"), 0.45)
	var wood: Material = t._surf("wood", Color.WHITE, 0.6)
	var gold := StandardMaterial3D.new(); gold.albedo_color = Color("#e0b040"); gold.emission_enabled = true; gold.emission = Color("#3a2600"); gold.metallic = 0.6
	var red: Material = t._mat(Color("#8a2a26"))
	# the gallery's carpet, and the alcoves' partitions: 5 rooms down each side
	t._box(Vector3(4.0, 0.02, Dd - 7.0), Vector3(20, 0.02, z0 + 6.0 + (Dd - 7.0) / 2.0), red)
	var zs := [z0 + 6, z0 + 11, z0 + 16, z0 + 21, z0 + 26, z0 + 31]
	for zp in zs:
		for side in [0, 1]:
			var xa := x0 if side == 0 else 27; var xb := 13 if side == 0 else x0 + W - 1
			t._box(Vector3(xb - xa + 1, H * 0.7, 0.3), Vector3((xa + xb + 1) / 2.0, H * 0.35, zp + 0.5), wm)
			for x in range(xa, xb + 1): g.dun.map[zp * N + x] = 1
	var rooms: Array = []
	for slot in 5:
		for side in [0, 1]: rooms.append({"slot": slot, "side": side})
	var GS := giants()
	for i in rooms.size():
		var R: Dictionary = rooms[i]
		var cz: float = zs[R.slot] + 3.0
		var back := x0 + 1.5 if R.side == 0 else x0 + W - 1.5
		var front := 11.5 if R.side == 0 else 28.5
		var face_yaw := PI / 2.0 if R.side == 0 else -PI / 2.0
		t._box(Vector3(1.6, 0.5, 1.6), Vector3(back, 0.25, cz), wm)
		g.dun.map[int(cz) * N + int(back)] = 1
		if i >= GS.size():
			_label(t, "This room waits for a giant no one has found yet.", Vector3(back, 2.4, cz), Color("#a89a86"))
			continue
		var G: Dictionary = GS[i]
		var f := found(G.id)
		if f:
			var sk: Array = {"walkers": [1.0, 0.0], "ribs": [0.5, 0.0], "sword": [0.95, 0.0], "face": [0.9, 0.5], "whale": [0.85, 1.2], "deep": [0.85, 1.0], "eye": [1.0, 0.03], "sleeper": [0.85, 0.15]}[G.id]
			var mdl := model(G.id, false)
			if G.id == "eye": mdl.scale = Vector3(0.9, 1, 0.9); mdl.position = Vector3(back, 0.52, cz)
			else: mdl.scale = Vector3.ONE * float(sk[0]); mdl.position = Vector3(back, 0.5 + float(sk[1]), cz)
			mdl.rotation.y = face_yaw
			if G.id == "sleeper": mdl.rotation.x = -PI / 2.0; mdl.position.y = 1.2
			t.add_child(mdl)
			_label(t, G.name, Vector3(back, 3.2, cz), Color(G.col))
		else:
			var v := MeshInstance3D.new(); var cn := CylinderMesh.new(); cn.top_radius = 0.0; cn.bottom_radius = 0.9; cn.height = 2.2; v.mesh = cn
			var vm := StandardMaterial3D.new(); vm.albedo_color = Color("#6a6460"); v.material_override = vm; v.position = Vector3(back, 1.6, cz); t.add_child(v)
			_label(t, "veiled", Vector3(back, 3.0, cz), Color("#a89a86"))
		# the lectern with the book, and the Old King's chest
		t._box(Vector3(0.5, 1.0, 0.4), Vector3(front, 0.5, cz - 1.2), wood)
		t._box(Vector3(0.6, 0.08, 0.5), Vector3(front, 1.04, cz - 1.2), t._mat(Color("#e8dcc0")))
		g.dun.map[int(cz - 1.2) * N + int(front)] = 1
		t.stations.append({"key": "gk:book:" + G.id, "n": "read the book of " + (G.name if f else "a veiled giant"), "x": front + (1.0 if R.side == 0 else -1.0), "z": cz - 1.2, "node": null})
		var taken: bool = st().chest.has(G.id)
		t._box(Vector3(0.9, 0.55, 0.6), Vector3(front, 0.28, cz + 1.2), t._surf("wood", Color("#8a5a30"), 0.6))
		var lid: MeshInstance3D = t._box(Vector3(0.92, 0.14, 0.62), Vector3(front, 0.62, cz + 1.2), gold)
		if taken: lid.rotation.x = -0.9
		g.dun.map[int(cz + 1.2) * N + int(front)] = 1
		t.stations.append({"key": "gk:chest:" + G.id, "n": "the Old King's chest", "x": front + (1.0 if R.side == 0 else -1.0), "z": cz + 1.2, "node": lid})
	# the treasury: seven crowns, the Chronicle of the Old Kings, the great chest and the map of the Vast
	for i in CROWNS.size():
		var cx := 14.0 + i * 2.0
		t._box(Vector3(0.7, 1.0, 0.7), Vector3(cx, 0.5, z0 + 0.8), wm)
		var ring := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.22; cm.bottom_radius = 0.2; cm.height = 0.16; ring.mesh = cm; ring.material_override = gold
		ring.position = Vector3(cx, 1.1, z0 + 0.8); if i == 6: ring.rotation.z = 0.2
		t.add_child(ring)
		g.dun.map[z0 * N + int(cx)] = 1
		t.stations.append({"key": "gk:crown:%d" % i, "n": "a crown", "x": cx, "z": z0 + 1.8, "node": null})
	for q in [[16.0, z0 + 4.5, 1.0], [24.5, z0 + 4.0, 0.8]]:
		var pile := MeshInstance3D.new(); var pc := CylinderMesh.new(); pc.top_radius = 0.0; pc.bottom_radius = 0.9 * q[2]; pc.height = 0.6 * q[2]; pile.mesh = pc; pile.material_override = gold
		pile.position = Vector3(q[0], 0.3 * q[2], q[1]); t.add_child(pile)
	t._box(Vector3(0.5, 1.0, 0.4), Vector3(20, 0.5, z0 + 3.0), wood)
	t._box(Vector3(0.6, 0.08, 0.5), Vector3(20, 1.04, z0 + 3.0), t._mat(Color("#e8dcc0")))
	g.dun.map[(z0 + 3) * N + 20] = 1
	t.stations.append({"key": "gk:book:chron", "n": "The Chronicle of the Old Kings", "x": 20.0, "z": z0 + 4.0, "node": null})
	t._box(Vector3(1.3, 0.7, 0.8), Vector3(22.5, 0.35, z0 + 2.2), wood)
	var tl: MeshInstance3D = t._box(Vector3(1.32, 0.2, 0.82), Vector3(22.5, 0.8, z0 + 2.2), gold)
	if st().chest.has("all"): tl.rotation.x = -0.9
	g.dun.map[(z0 + 2) * N + 22] = 1
	t.stations.append({"key": "gk:final", "n": "the Treasury of the Old Kings", "x": 22.5, "z": z0 + 3.2, "node": tl})
	t._box(Vector3(2.6, 0.12, 2.6), Vector3(17.0, 0.9, z0 + 8.5), wood)
	t._box(Vector3(0.3, 0.85, 0.3), Vector3(17.0, 0.42, z0 + 8.5), wood)
	t._box(Vector3(2.4, 0.02, 2.4), Vector3(17.0, 0.97, z0 + 8.5), t._mat(Color("#e8dcc0")))
	for G in giants():
		if found(G.id): t._box(Vector3(0.16, 0.04, 0.16), Vector3(16.0 + (hash(G.id) % 20) / 10.0, 0.99, z0 + 7.5 + (hash(G.id + "z") % 20) / 10.0), t._mat(Color(G.col)))
	g.dun.map[(z0 + 8) * N + 17] = 1
	t.stations.append({"key": "gk:map", "n": "the Map of the Vast", "x": 18.6, "z": z0 + 8.5, "node": null})
	_npc_town(t, "velmora", 22.0, z0 + 6.5)
	var lab := Label3D.new(); lab.text = "THE OLD KINGS' HALL"; lab.modulate = Color("#f6cf4e"); lab.outline_size = 10; lab.font_size = 56; lab.pixel_size = 0.004
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lab.position = Vector3(20, H - 1.2, z0 + 3.0); t.add_child(lab)


func _label(t, s: String, p: Vector3, c: Color) -> void:
	var lab := Label3D.new(); lab.text = s; lab.modulate = c; lab.outline_size = 8; lab.font_size = 36; lab.pixel_size = 0.004
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lab.position = p; t.add_child(lab)


## one of the people who remember, in town or in the Hall
func _npc_town(t, gk: String, x: float, z: float) -> void:
	var N: Dictionary = D.GNPCS[gk]
	var f := Folk.make(_folk_kind(N.folk), "", "", 1.0, hash(gk), gk); f.position = Vector3(x, 0, z); f.player_ref = g.player; t.add_child(f)
	g.dun.map[int(z) * int(g.dun.N) + int(x)] = 1
	t.stations.append({"key": "gk:npc:" + gk, "n": N.name, "x": x, "z": z + 0.9, "node": f})


## the two in the streets of Aldmoor
func town_npcs(t) -> void:
	for gk in TOWNNPC: _npc_town(t, gk, TOWNNPC[gk].x, TOWNNPC[gk].y)


## G on one of the Hall's things
func use(st0: Dictionary) -> void:
	var k: String = st0.key.substr(3)
	var s := st()
	if k.begins_with("npc:"): talk(k.substr(4)); return
	if k.begins_with("book:"): open_book(k.substr(5)); return
	if k == "map": g.stations.open("discover"); g.stations.jt = "vast"; return
	if k.begins_with("crown:"):
		var i := int(k.substr(6))
		g.say("The crown of " + CROWNS[i] + "." + (" It has never been worn." if i == 0 else (" A crack runs through it from the night he drew Oathcleaver." if i == 6 else "")), Color("#e8d8b0")); return
	var p = g.player
	if k == "final":
		if s.chest.has("all"): g.say("The treasury is empty now. You took the crown that no one would wear.", Color("#c9c4d4")); return
		if n_found() < giants().size():
			g.say("The treasury is sealed with %d locks, one for each of the Vast. %d are open." % [giants().size(), n_found()], Color("#ff9a8a")); return
		s.chest.all = 1
		var it: Dictionary = DB.make_gear("arm", 5, maxi(10, g.floor_n))
		it.name = "Orrin's Unworn Crown"
		for sk in it.s: it.s[sk] = roundf(float(it.s[sk]) * 1.6)
		it.s.hp = float(it.s.get("hp", 0.0)) + 60.0; it.lock = true
		g.add_pickup("item", p.x, p.z + 0.6, {"it": it})
		p.coins += 10000
		if st0.node: st0.node.rotation.x = -0.9
		_tell("The Treasury of the Old Kings", "The %d locks open together. Inside: 10,000 coins and Orrin's Unworn Crown." % giants().size(), "chest")
		g.save_now(); return
	if k.begins_with("chest:"):
		var gid := k.substr(6); var G := giant(gid)
		if not found(gid): g.say("The chest will not open. Its lock is shaped like %s. Find it first." % G.name, Color("#ff9a8a")); return
		if s.chest.has(gid): g.say("You have already taken what this Old King left.", Color("#c9c4d4")); return
		s.chest[gid] = 1
		var coins := 1500 + giants().find(G) * 750
		p.coins += coins
		g.add_pickup("item", p.x, p.z + 0.6, {"it": DB.make_item(5 if randf() < 0.3 else 4, maxi(10, g.floor_n))})
		if st0.node: st0.node.rotation.x = -0.9
		_tell("An Old King's treasure", "The chest of %s opens: %d coins and a relic of the Old Kings." % [G.name, coins], "chest")
		g.save_now()
