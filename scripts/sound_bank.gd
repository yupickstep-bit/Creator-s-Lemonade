class_name SoundBank
extends RefCounted
## The game's own recorded-from-nothing sounds (tools/sound_kit/sounds.py -> assets/sounds): 20 for every monster
## body (chatter, alert, attack, hurt, death), 20 for every kind of townsperson's wordless voice, footsteps on seven
## surfaces, loops for weather and places, and one-shots (thunder, doors, gates). Which ones exist is
## assets/sounds/sounds.json; how often and how loud is data/sound_tune.json. Sounds load the first time they play.

const DIR := "res://assets/sounds/"
static var _man := {}       # "group/prefix" -> [names]
static var _tune := {}
static var _cache := {}


static func _load() -> void:
	if not _man.is_empty(): return
	_man["_"] = []
	var f := FileAccess.open(DIR + "sounds.json", FileAccess.READ)
	if f == null: return
	var D = JSON.parse_string(f.get_as_text())
	if not (D is Dictionary): return
	for grp in D:
		for nm in D[grp]:
			var s := str(nm)
			var cut := s.rfind("_")
			var pre := s.substr(0, cut) if cut > 0 and s.substr(cut + 1).is_valid_int() else s
			var k := str(grp) + "/" + pre
			if not _man.has(k): _man[k] = []
			_man[k].append(s)


static func tune(k: String, dflt = 0.0):
	if _tune.is_empty():
		var f := FileAccess.open("res://data/sound_tune.json", FileAccess.READ)
		_tune = JSON.parse_string(f.get_as_text()) if f else {}
		if not (_tune is Dictionary) or _tune.is_empty(): _tune = {"_": 1}
	var v = _tune
	for part in k.split("."):
		if not (v is Dictionary) or not v.has(part): return dflt
		v = v[part]
	return v


static func has(grp: String, pre: String) -> bool:
	_load()
	return _man.has(grp + "/" + pre)


static func count(grp: String, pre: String) -> int:
	_load()
	return (_man.get(grp + "/" + pre, []) as Array).size()


## one of the sounds under this name, at random (null if there are none); a whole name ("heart_1") is that one
static func pick(grp: String, pre: String) -> AudioStream:
	_load()
	var L: Array = _man.get(grp + "/" + pre, [])
	if L.is_empty(): return stream(grp, pre)
	return stream(grp, str(L[randi() % L.size()]))


static func stream(grp: String, nm: String) -> AudioStream:
	var p := DIR + grp + "/" + nm + ".ogg"
	if _cache.has(p): return _cache[p]
	var s: AudioStream = load(p) if ResourceLoader.exists(p) else null
	_cache[p] = s
	return s


## a looping place or weather sound
static func loop(nm: String) -> AudioStream:
	var s := stream("amb", nm)
	if s is AudioStreamOggVorbis: (s as AudioStreamOggVorbis).loop = true
	return s


## a townsperson's voice: man, woman, oldman, oldwoman or guard, from their job and look
static func folk_voice(kind: String, L: Dictionary) -> String:
	if kind in ["guard", "knight", "soldier"]: return "guard"
	var old := false
	var h = L.get("hair_colour", "")
	if h is String and h != "":
		var c := Color(h)
		old = c.s < 0.15 and c.v > 0.42
	var fem := str(L.get("sex", "m")) == "f"
	if fem: return "oldwoman" if old else "woman"
	return "oldman" if old else "man"
