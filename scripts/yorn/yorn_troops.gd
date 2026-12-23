class_name YornTroops
extends Node3D
## The two crowns' soldiers near you (docs/Yornlands_Spec.md, part D).

var g
var y: Yornlands
var units: Array = []   # {node, x, z, hp, max, side, kind, hold, home}

func tick(_dt: float) -> void: pass
func clear() -> void: pass
func muster(_id: String) -> void: pass
func stand_down(_id: String) -> void: pass
func gather(_cid: int, _x: float, _z: float, _stage: int) -> void: pass
func disperse(_cid: int) -> void: pass
func mark(_e) -> Vector2: return Vector2.INF
func struck(_e, _q: Dictionary) -> bool: return false
func on_kill(_e) -> void: pass
func band(_id: String) -> bool: return false
func hunt(_side: String) -> bool: return false


## a soldier's step, a body's width clear of walls and tent cloth (or out of them), sliding along what stops them
func _step(a: Dictionary, mv: Vector2) -> void:
	var stuck: bool = g.dun.collide(a.x, a.z, 0.35)
	for q: Vector2 in [mv, Vector2(mv.x, 0.0), Vector2(0.0, mv.y)]:
		if g.dun.is_wall(a.x + q.x, a.z + q.y) if stuck else g.dun.collide(a.x + q.x, a.z + q.y, 0.35): continue
		a.x += q.x; a.z += q.y; return


## on the small map: each soldier in the crown's colour
func marks() -> Array: return units.map(func(u): return [Vector2(u.x, u.z), Color(str(YornWar.kd(u.side).ink)), 2.0])
