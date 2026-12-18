class_name DB_MSH
## the material icon shapes (MSH) and which shape each material line uses (MSHAPE), from data/mats.json
static var _d := {}
static func get_mats() -> Dictionary:
	if _d.is_empty():
		var f := FileAccess.open("res://data/mats.json", FileAccess.READ)
		var j: Dictionary = JSON.parse_string(f.get_as_text())
		_d = {"MSH": j.MSH, "MSHAPE": j.MSHAPE}
	return _d
