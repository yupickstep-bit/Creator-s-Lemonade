class_name StartArea
## The gentle ground round Aldmoor (owner, 21 Dec 2026): weak monsters near town, tougher further out.
## Wild.level_at asks level() (plains and sea only: level lv0 near town, rising one level every `step` metres
## until the land's own level is reached), Game.wild_tick asks pool_ok() (gentle bodies close in, no element kinds
## such as the Bog Slime or elders within plain_r), Myth.aqua_tick asks aqua() (small water monsters near town).
## Numbers in data/start_area.json. Nothing is saved.

static var _C: Dictionary = {}


static func C() -> Dictionary:
	if _C.is_empty():
		var f := FileAccess.open("res://data/start_area.json", FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f != null else null
		_C = d if d is Dictionary else {"lands": []}
	return _C


static func num(k: String, def: float) -> float: return float(C().get(k, def))


## the middle of Aldmoor's walled block (80 x 80 from Wild.KX, KZ)
static func centre() -> Vector2: return Vector2(Wild.KX + 40.0, Wild.KZ + 40.0)


static func dist(x: float, z: float) -> float: return Vector2(x, z).distance_to(centre())


static func in_lands(bk: String) -> bool: return bk in (C().get("lands", []) as Array)


## the wild level here: the land's own level `lv`, held down near Aldmoor
static func level(bk: String, x: float, z: float, lv: int) -> int:
	if not in_lands(bk): return lv
	var d := dist(x, z)
	var cap := int(num("lv0", 1.0)) + int(maxf(0.0, d - num("r0", 220.0)) / maxf(1.0, num("step", 55.0)))
	return mini(lv, maxi(1, cap))


## may this monster kind appear at (x, z)? (the wild's spawner)
static func pool_ok(m: Dictionary, x: float, z: float) -> bool:
	if not in_lands(Wild.land_at(x, z)): return true
	var d := dist(x, z)
	if d < num("plain_r", 700.0) and (str(m.get("el", "")) != "" or m.get("elder", false)): return false
	if d < num("gentle_r", 480.0) and not (str(m.get("body", "")) in (C().get("gentle_bodies", []) as Array)): return false
	return true


## may a wild monster here be an Alpha (Myth.alpha)? Not on the gentle ground.
static func alpha_ok(x: float, z: float) -> bool:
	return not in_lands(Wild.land_at(x, z)) or dist(x, z) >= num("gentle_r", 480.0)


## near town: the water monsters that may come, and how many at once; {} = the usual
static func aqua(x: float, z: float) -> Dictionary:
	if not in_lands(Wild.land_at(x, z)) or dist(x, z) >= num("aqua_r", 700.0): return {}
	return {"kinds": C().get("aqua_kinds", ["crab"]), "max": int(num("aqua_max", 2.0))}
