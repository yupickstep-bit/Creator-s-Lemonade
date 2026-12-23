class_name YornBeasts
extends Node3D
## The cocoons near you, and the Great Beast (docs/Yornlands_Spec.md, part E).

var g
var y: Yornlands
var cocoons := {}   # cocoon id -> its Enemy (meta "cocoon" = the id)
var beast = null    # the Great Beast near you (meta "yb" = its id)

func tick(_dt: float) -> void: pass
func clear() -> void: pass
func wake(_id: String, _x: float, _z: float): return null
func gone(_cid: int, _how: String, _x: float, _z: float) -> void: pass
func on_kill(_e) -> void: pass
func yields(_e) -> bool: return false


## a Great Beast as a monster (its attacks: data/foes, by its name or by the model it wears). No more than 6 m of it counts
## for walls and blows, or it could not cross the land's bridges; it is drawn at its own size (`drawn`)
static func mon(id: String) -> Dictionary:
	var B: Dictionary = YornWar.beast_d(id); var F: Dictionary = YornWar.D().fight
	var m := {"no": int(F.no) + YornWar.D().beasts.keys().find(id), "name": B.n, "boss": true, "elder": false, "minF": 1, "s": float(F.s), "hp": float(B.hp), "dmg": float(B.dmg), "el": B.el, "c": B.c,
		"acc": B.c, "shot": "boss", "rate": 1.15, "fly": false, "kit": []}
	m.merge(F.mons[id], true)
	return m
