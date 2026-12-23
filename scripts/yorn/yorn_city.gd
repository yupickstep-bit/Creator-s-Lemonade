class_name YornCity
extends RefCounted
## Varrowhold and Lanmere Court (docs/Yornlands_Spec.md, part B). Until they are built the two capitals stand as outposts.

static func has(_id: String) -> bool: return false
static func lay(_C: Dictionary) -> void: pass
static func build(_g, _id: String, _n: Node3D) -> void: pass
static func unbuild(_g, _id: String) -> void: pass
static func seats(_id: String) -> Dictionary: return {}
static func guards(_id: String) -> Array[Vector2]: return []
static func gates(_id: String) -> Array[Vector2]: return []
static func rect(_id: String) -> Rect2: return Rect2()
