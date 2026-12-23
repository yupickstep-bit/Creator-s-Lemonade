class_name YornCourt
extends Node3D
## The two rulers, their nobles and the captains of the strongholds (docs/Yornlands_Spec.md, part F).

var g
var y: Yornlands

func tick(_dt: float) -> void: pass
func clear() -> void: pass
func seat(_id: String, _n: Node3D) -> void: pass
func unseat(id: String) -> void: y.drop(self, id)
func open(_k: String) -> void: pass
func draw(_s, _L: Rect2, _x: float, _y: float) -> void: pass
func act(_s, _a: String, _arg) -> void: pass
func on_kill(_e) -> void: pass
func broke_cocoon() -> void: pass
func tracker() -> Array: return []
