extends Node
## The world layout must never move: saves name caves, ruins, homes, Titans and places by index-based ids, so
## if one shifts, an old save points at the wrong spot. This hashes every placed thing and compares it with
## tests/layout_baseline.json (recorded before the dungeon rework). Run: -- --layouttest
## To record a new baseline on purpose (only after asking the owner): LAYOUT_RECORD=1 godot ... -- --layouttest
var fails := 0
const BASE := "res://tests/layout_baseline.json"

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func _ready() -> void:
	await get_tree().process_frame
	Realms.ensure()
	var parts := {   # (the camps under the titles their leaders had when this was recorded)
		"kingdoms": Realms.K.keys().map(func(id): var k: Dictionary = Realms.K[id]; return [id, k.x, k.z, k.get("dun", {}).get("x", 0), k.get("dun", {}).get("z", 0)]),
		"spots": Realms.spots, "titans": Realms.TITANS.map(func(t): return [t.get("x", 0), t.get("z", 0)]),
		"lairs": Realms.lairs, "camps": Realms.camps.map(func(c): return {"id": c.id, "name": Shattered.talk_key(c).trim_prefix("n:"), "c": c.c, "x": c.x, "z": c.z}), "caves": Realms.caves, "ruins": Realms.ruins,
		"forges": Realms.forges, "homes": Realms.homes, "towns": Realms.towns,
		"structs": Structs.list.map(func(s): return [s.id, s.t, s.x, s.z]),
		"wyrm": Wyrm.pois, "peaks": King.peaks.map(func(p): return [p.x, p.z]),
	}
	var now := {}
	for key in parts: now[key] = str(parts[key]).sha256_text()
	if OS.get_environment("LAYOUT_RECORD") != "":
		var f := FileAccess.open(BASE, FileAccess.WRITE); f.store_string(JSON.stringify(now, "\t", true)); f.close()
		print("LAYOUT RECORDED ", now.size(), " parts")
	var base = JSON.parse_string(FileAccess.get_file_as_string(BASE)) if FileAccess.file_exists(BASE) else null
	check(base is Dictionary, "a recorded layout baseline exists")
	if base is Dictionary:
		for key in now: check(base.get(key, "") == now[key], "%s are where they always were" % key)
	print("LAYOUTTEST OK (0 failed)" if fails == 0 else "LAYOUTTEST FAILED (%d failed)" % fails)
	get_tree().quit()
