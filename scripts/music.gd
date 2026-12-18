class_name Music
extends Node
## The soundtrack (port of TRK, TRKT, TRKNOW, trkMood, trkNat, trkPick and trkTick): 133 tracks in
## res://music, chosen by mood. Each mood has a few songs and picks a different one from last time; songs
## cross-fade in about a second and a half. Fights, bosses, titans, dying and victories cut in at once,
## other moods wait a couple of seconds so walking past a door doesn't flip the song. A song you leave
## carries on where it was if you come back within two minutes. When a song ends, the mood picks again.

static func _n(p: String, a: int, b: int) -> Array:
	var r: Array = []
	for i in range(a, b + 1): r.append(p + "%02d" % i)
	return r

static var TRK := {
	"title": _n("title_", 1, 12), "shop": _n("shop_", 1, 12), "sad": _n("sad_", 1, 12) + ["piano_08_old_photograph"],
	"over": _n("game_over_", 1, 12), "camp": _n("campfire_", 1, 12),
	"home": ["piano_07_sunday_at_home", "piano_09_candlewick_cafe", "campfire_02", "campfire_05", "campfire_09"],
	"calm": _n("calm_before_boss_", 1, 12),
	"town": ["town_1_market_morning", "town_3_harbor_village", "town_4_old_capital", "fast_town_1_festival_day", "fast_town_2_busy_bazaar", "return_of_the_hero"],
	"townN": ["town_2_lantern_inn", "piano_09_candlewick_cafe", "piano_02_lanterns_in_the_rain", "campfire_07"],
	"castle": ["coronation_march", "town_4_old_capital"],
	"shrine": ["piano_03_the_quiet_shrine", "piano_04_hollow_cathedral"],
	"plains": ["explore_1_green_plains", "fast_explore_1_wind_rider", "piano_12_a_thousand_horizons", "piano_11_the_forgotten_path"],
	"forest": ["explore_2_misty_forest", "weird_swamp_witch", "piano_11_the_forgotten_path"],
	"frost": ["explore_3_mountain_pass", "forever_ascending_orchestral"],
	"hell": ["scary_3_something_follows", "fast_scary_2_nightmare_clock"],
	"divine": ["weird_clockwork_sky_temple", "forever_ascending", "forever_ascending_orchestral"],
	"wyrm": ["fight_3_dragons_wrath", "explore_3_mountain_pass", "weird_deep_space_ruins"],
	"desert": ["explore_4_starlit_desert", "weird_desert_of_mirrors"],
	"shattered": ["weird_deep_space_ruins", "neon_horizon"],
	"night": ["piano_01_moonlit_meadow", "explore_4_starlit_desert", "piano_12_a_thousand_horizons"],
	"sea": ["piano_05_beneath_the_black_lake"],
	"sky": ["skyward_hearts", "piano_10_beyond_the_cloudline", "fast_explore_2_sky_voyage"],
	"storm": ["fast_scary_1_the_chase"],
	"cave": ["weird_crystal_cavern", "scary_2_crypt"],
	"chasm": ["weird_deep_space_ruins", "piano_05_beneath_the_black_lake"],
	"dun1": ["scary_2_crypt", "weird_crystal_cavern", "piano_04_hollow_cathedral", "piano_06_clockwork_shadows", "scary_1_haunted_manor"],
	"dun2": ["scary_1_haunted_manor", "scary_3_something_follows", "weird_goblin_workshop", "piano_06_clockwork_shadows", "fast_scary_2_nightmare_clock"],
	"dun3": ["scary_3_something_follows", "fast_scary_1_the_chase", "fast_scary_2_nightmare_clock", "scary_4_cursed_music_box", "weird_deep_space_ruins"],
	"fight": ["fight_1_clash_of_steel", "fight_2_ambush", "fast_fight_1_blade_storm", "fast_fight_2_last_stand"],
	"dragon": ["fight_3_dragons_wrath"],
	"boss": ["musical_boss_05_sky_devourer", "musical_boss_07_the_watching_moon", "musical_boss_08_abyss_choir", "musical_boss_09_iron_god", "musical_boss_12_the_thing_beyond", "fast_fight_2_last_stand"],
	"final": ["fight_4_final_boss"], "rush": ["fast_fight_1_blade_storm", "fight_2_ambush"], "goblins": ["weird_goblin_workshop"],
	"devil": ["scary_4_cursed_music_box", "fast_scary_2_nightmare_clock"],
	"war": ["siege_of_the_sky_citadel"], "victory": ["return_of_the_hero"], "colossus": ["musical_boss_02_the_colossus"],
	"levi": ["musical_boss_01_the_leviathan"],
}
## each titan has its own theme
const TRKT := {"treant": "06_mountain_that_walks", "hornet": "10_hive_mother", "medusa": "03_world_serpent", "beetle": "02_the_colossus",
	"frostdragon": "11_frozen_behemoth", "kraken": "04_drowned_titan", "vampire": "08_abyss_choir", "fireel": "01_the_leviathan",
	"lavagolem": "06_mountain_that_walks", "gargoyle": "05_sky_devourer", "cthulhu": "12_the_thing_beyond", "genie": "07_the_watching_moon",
	"clock": "09_iron_god", "wraith": "08_abyss_choir", "mech": "09_iron_god", "samurai": "02_the_colossus", "skelarmy": "08_abyss_choir", "bronze": "02_the_colossus"}
const NOW := {"title": 1, "over": 1, "boss": 1, "final": 1, "titan": 1, "colossus": 1, "levi": 1, "dragon": 1, "rush": 1, "war": 1, "goblins": 1, "devil": 1, "fight": 1, "victory": 1, "sad": 1}
const CALM := {"town": 1, "townN": 1, "castle": 1, "home": 1, "camp": 1, "plains": 1, "forest": 1, "frost": 1, "desert": 1, "divine": 1,
	"shattered": 1, "wyrm": 1, "night": 1, "sea": 1, "sky": 1, "shop": 1, "shrine": 1}

var g
var A: Array = []          # every player still sounding: {p, f, tgt, k, m}
var cur = null             # the one fading in / playing
var mood := ""
var want := ""
var want_t := 0.0
var last := {}             # mood -> the last song it played
var res := {}              # mood -> {k, t, at}: where a song was left
var force = null           # {m, one, done}
var was := {}
var fight_t := -99.0
var drag := false
var clock := 0.0
var missing := {}          # files that aren't there (a smaller copy of the game)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


static func has_track(k: String) -> bool:
	return ResourceLoader.exists("res://music/%s.ogg" % k)


func on() -> bool:
	return bool(Settings.val("trk"))


# ---------------------------------------------------------------- what mood are we in?

func night() -> bool:
	var h := int(fmod(g.sky.tod * 24.0 + 6.0, 24.0))
	return h >= 20 or h < 6


func mood_now() -> String:
	if g.in_title: return "title"
	# a short sting when you fall, then something sad; a hero's theme when a titan falls
	var dead: bool = g.over
	if dead and not was.get("dead", false): force = {"m": "over", "one": true, "done": false}
	was.dead = dead
	var F: Dictionary = g.realm_world.fight
	var tid := str(F.get("id", "")) if F.get("kind", "") == "titan" else ""
	if tid != "": was.titan = tid
	elif was.get("titan", "") != "":
		was.titan = ""
		if not dead: force = {"m": "victory", "one": true, "done": false}
	var n := natural()
	if force != null:
		if force.m == "over":
			if force.done: force = {"m": "sad", "one": true, "done": false}
			return force.m
		if CALM.has(n) or n == "sad": return force.m
		force = null
	return n


func natural() -> String:
	var p = g.player
	if g.over: return "sad"
	var F: Dictionary = g.realm_world.fight
	if F.get("kind", "") == "titan": return "titan"
	var C = g.extras.colo
	if C != null and C.get("st", "sleep") != "sleep": return "colossus"
	var G = g.guard
	if g.boss_fight and G != null and is_instance_valid(G):
		if G.m.get("levi", false) or G.has_meta("levi"): return "levi"
		if F.get("kind", "") == "lair": return {"goblin": "goblins", "devil": "devil", "dragon": "dragon"}.get(F.id, "boss")
		if str(G.m.get("body", "")) == "dragon": return "dragon"
		if not g.in_wild and g.floor_n >= 100: return "final"
		return "boss"
	if F.get("kind", "") == "lair": return {"goblin": "goblins", "devil": "devil", "dragon": "dragon"}.get(F.id, "war")
	var R = g.extras.rush
	if R != null and not R.get("done", false): return "rush"
	# a fight is any awake monster close by; the fight music lingers a few seconds after the last one
	var near := 0; var dr := false
	for e in g.enemies:
		if not is_instance_valid(e) or not e.aggro or e.hp <= 0.0 or e.dormant or e.ai == "spawner": continue
		if Vector2(e.x - p.x, e.z - p.z).length() < 12.0:
			near += 1
			if str(e.m.get("body", "")) == "dragon": dr = true
	if near > 0: fight_t = clock; drag = dr
	if clock - fight_t < 6.0: return "war" if g.shattered.in_sp and not Wild.deep else ("dragon" if drag else "fight")
	# the quiet before a boss: its room, or a titan's arena close by
	var BR = g.extras.boss_room
	if G != null and is_instance_valid(G) and G.hp > 0.0 and not g.boss_fight and BR != null and not g.in_wild:
		var cx: float = BR.x + BR.w / 2.0; var cz: float = BR.z + BR.h / 2.0
		if Vector2(p.x - cx, p.z - cz).length() < max(BR.w, BR.h) / 2.0 + 7.0: return "calm"
	if g.in_wild and not g.in_cave and not Wild.deep:
		for T in Realms.TITANS:
			if Vector2(T.x - p.x, T.z - p.z).length() < 34.0 and not Realms.titan_dead(g, T.id): return "calm"
	# people
	if g.realm_ui.visible: return "castle"
	if g.stations.visible: return "shop"
	if g.in_town: return "townN" if night() else "town"
	if g.in_cave: return "cave"
	if Wild.deep: return "chasm"
	if g.realm_world.in_dun != "": return "dun2"
	if g.in_wild:
		for h in Realms.homes:
			if g.places.home_owned(h.id) and Vector2(h.x + 5.0 - p.x, h.z + 5.0 - p.z).length() < 10.0: return "home"
		if g.sky.weather == "rain" and g.sky.wx_k > 0.8: return "storm"
		for k in Realms.K.values():
			if abs(p.x - k.x) < 24.0 and abs(p.z - k.z) < 24.0: return "townN" if night() else "town"
		if p.swim: return "sea"
		var b := Wild.land_at(p.x, p.z)
		if b == "sea": return "sea"
		if b == "shattered" and g.shattered.in_sp: return "camp" if g.shattered._near_camp(p.x, p.z, 20.0) != null else "shattered"
		if night() and b in ["plains", "forest", "frost", "desert"]: return "night"
		return b if TRK.has(b) else "plains"
	return "dun3" if g.floor_n > 40 else ("dun2" if g.floor_n > 15 else "dun1")


# ---------------------------------------------------------------- playing

func pick(m: String):
	var P: Array = TRK.get(m, [])
	if m == "titan":
		var id := str(g.realm_world.fight.get("id", ""))
		P = ["musical_boss_" + TRKT.get(id, "12_the_thing_beyond")]
	P = P.filter(func(k): return not missing.has(k))
	if P.is_empty(): return null
	var c := P.filter(func(k): return k != last.get(m, ""))
	if c.is_empty(): c = P
	var k: String = c[randi() % c.size()]
	last[m] = k
	return k


func start(m: String, resume = null) -> void:
	var k = resume.k if resume != null else pick(m)
	while k != null and not has_track(k):
		missing[k] = true
		k = pick(m)
	if k == null: return
	var s = load("res://music/%s.ogg" % k)
	if s == null: missing[k] = true; return
	s = s.duplicate(); s.loop = false
	var pl := AudioStreamPlayer.new(); pl.bus = "Music"; pl.stream = s; pl.volume_db = -80.0
	add_child(pl)
	var from := 0.0
	if resume != null and resume.t > 1.0: from = resume.t
	pl.play(from)
	if cur != null:
		cur.tgt = 0.0
		if cur.p.playing: res[cur.m] = {"k": cur.k, "t": cur.p.get_playback_position(), "at": clock}
	cur = {"p": pl, "f": 0.0, "tgt": 1.0, "k": k, "m": m, "end": false}
	pl.finished.connect(func(): if cur != null and cur.p == pl: cur.end = true)
	A.append(cur)


func stop_all() -> void:
	for a in A: a.p.queue_free()
	A = []; cur = null; mood = ""


func tick(dt: float) -> void:
	clock += dt
	if not on() or g == null:
		if not A.is_empty(): stop_all()
		return
	var m := mood_now()
	if m != want: want = m; want_t = clock
	var go: bool = m != mood and (NOW.has(m) or clock - want_t > 2.2 or cur == null)
	if go:
		if force != null and force.one and force.m != m and mood == force.m: force = null
		mood = m
		var r = res.get(m)
		start(m, r if r != null and clock - float(r.at) < 120.0 and not NOW.has(m) else null)
	if cur != null and cur.end:
		cur.end = false
		if force != null and force.m == mood and force.one:
			force.done = true
			if force.m != "over": force = null
		res.erase(mood); mood = ""    # pick again next frame
		cur.tgt = 0.0
	for a in A:
		var sp: float = dt / 1.6 if a.tgt > 0.0 else dt / 1.1
		a.f = clamp(a.f + (sp if a.tgt > 0.0 else -sp), 0.0, 1.0)
		a.p.volume_db = Settings.vol_db(a.f * a.f)
		if a.tgt == 0.0 and a.f <= 0.0: a.p.queue_free(); a.dead = true
	A = A.filter(func(a): return not a.get("dead", false))
	if cur != null and cur.get("dead", false): cur = null


func playing_key() -> String:
	return cur.k if cur != null else ""
