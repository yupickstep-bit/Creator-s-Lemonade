class_name Music
extends Node
## The soundtrack (port of TRK, TRKT, TRKNOW, trkMood, trkNat, trkPick and trkTick): the tracks in
## res://music, chosen by mood. Each mood has a few songs and picks a different one from last time; songs
## cross-fade in about a second and a half. Fights, bosses, titans, dying and victories cut in at once,
## other moods wait a couple of seconds so walking past a door doesn't flip the song. A song you leave
## carries on where it was if you come back within two minutes. When a song ends, the mood picks again.

## which songs each mood, land and titan plays: data/soundtrack.json, written by tools/music_kit/build_index.py from
## the song specs (the owner's new, happier soundtrack, 20 Dec 2026; the old 133 tracks were retired)
static var IDX := _load_index()
static var TRK: Dictionary = IDX.get("moods", {})
static var TRKT: Dictionary = IDX.get("titans", {})


static func _load_index() -> Dictionary:
	var f := FileAccess.open("res://data/soundtrack.json", FileAccess.READ)
	if f == null: return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


## a land's songs (lands.gd): its own, else the ones it borrows
## an old song name (realm "mus" lists in data still use the first soundtrack's names) → the nearest mood
static func old_mood(n: String) -> String:
	for p in [["boss", "boss"], ["crypt", "dun2"], ["scary", "dun2"], ["sky", "sky"], ["siege", "war"], ["crystal", "cave"],
			["cavern", "cave"], ["piano", "shrine"], ["chase", "rush"], ["fast", "rush"], ["mountain", "plains"], ["desert", "desert"]]:
		if p[0] in n: return p[1]
	return "dun1"


static func land_songs(k: String, old: Array) -> Array:
	var L: Array = IDX.get("lands", {}).get(k, [])
	return L if not L.is_empty() else old


const NOW := {"title": 1, "over": 1, "boss": 1, "final": 1, "titan": 1, "colossus": 1, "levi": 1, "dragon": 1, "rush": 1, "war": 1, "goblins": 1, "devil": 1, "fight": 1, "victory": 1, "sad": 1}
const CALM := {"town": 1, "townN": 1, "castle": 1, "home": 1, "camp": 1, "plains": 1, "forest": 1, "frost": 1, "desert": 1, "divine": 1,
	"shattered": 1, "wyrm": 1, "night": 1, "sea": 1, "sky": 1, "shop": 1, "shrine": 1, "lemonade": 1}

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
	if C != null and C.get("st", "sleep") != "sleep": return "final" if g.floor_n == int(DB.mt("final_floor", 20)) else "colossus"
	var G = g.guard
	if g.boss_fight and G != null and is_instance_valid(G):
		if G.m.get("levi", false) or G.has_meta("levi"): return "levi"
		if F.get("kind", "") == "lair": return {"goblin": "goblins", "devil": "devil", "dragon": "dragon"}.get(F.id, "boss")
		if str(G.m.get("body", "")) == "dragon": return "dragon"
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
	if g.in_town and g.town.room == "lemon": return "lemonade"   # the Gilded Lemon has its own tune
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
		if b == "shattered" and g.shattered.in_sp:
			var at := YornHolds.at(p.x, p.z)
			return "shattered" if at == "" else ("castle" if YornWar.is_cap(at) else "camp")
		if night() and b in ["plains", "forest", "frost", "desert"]: return "night"
		return b if TRK.has(b) else "plains"
	return "dun3" if g.floor_n > 40 else ("dun2" if g.floor_n > 15 else "dun1")


# ---------------------------------------------------------------- playing

func pick(m: String):
	var P: Array = TRK.get(m, [])
	if m == "titan":
		var id := str(g.realm_world.fight.get("id", ""))
		P = [TRKT[id]] if TRKT.has(id) else TRK.get("boss", [])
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
