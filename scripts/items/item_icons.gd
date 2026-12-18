## One lookup for every item icon. In item_draw.gd:  var tex := ItemIcons.get_icon(item)   # item = a catalogue entry
## big = true gives the 256 px version where one exists. Returns null when no icon has been made yet (draw your old picture then).
class_name ItemIcons

const DIRS := {"material": "materials", "armour": "armour", "anelse_blade": "anelse", "weapon": "weapons", "held_kind": "weapons",
	"forge_blueprint": "weapons", "wand": "wands", "gem": "gems", "ring": "rings", "trinket": "trinkets", "movement_gear": "gear", "tool": "tools",
	"other": "misc", "mythic": "mythic"}
static var _cache := {}

static func get_icon(item: Dictionary, big := false) -> Texture2D:
	var dir: String = DIRS.get(item.get("cat", ""), "")
	if dir == "": return null
	var id := String(item.get("old_id", item.get("id", "")))
	var key := dir + "/" + id + ("_256" if big else "")
	if _cache.has(key): return _cache[key]
	var p := "res://assets/icons/%s.png" % key
	if big and not ResourceLoader.exists(p): p = "res://assets/icons/%s/%s.png" % [dir, id]
	var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
	_cache[key] = t
	return t
