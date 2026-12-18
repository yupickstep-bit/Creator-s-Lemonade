extends Node
## Checks every art-pack script compiles with the game's autoloads (Quality, LandLooks, Nature, PeopleKit).
##   godot --headless --path . -- --packtest
var fails := 0

func _ready() -> void:
	await get_tree().process_frame
	for d in ["quality", "world", "nature", "sky", "water", "weather", "creatures", "people", "gate", "items", "yorn"]:
		for f in DirAccess.get_files_at("res://scripts/" + d):
			if not f.ends_with(".gd"): continue
			var s: Script = load("res://scripts/%s/%s" % [d, f])
			_check(s != null and s.can_instantiate(), "%s/%s compiles" % [d, f])
	print("PACKTEST OK (%d failed)" % fails if fails == 0 else "PACKTEST FAILED (%d failed)" % fails)
	get_tree().quit()


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1
