# Ore seams for the mining rooms (Gates._ore_node).
#   var seam := OreSeam.make("mithril")                 # ores: iron, silver, mithril, runestone, adamant, starmetal
#   add_child(seam)
#   OreSeam.set_state(seam, "half")                     # states: full, half, spent  (or OreSeam.state_for(left, total))
# About 1.1 m wide and 0.9 m tall when full; the base sits at y = 0. Potato/Light load the single light mesh with the veins
# painted into the colour map; Full/High load the mesh with the normal map and the glow map (veins and nuggets emit).
class_name OreSeam

const DIR := "res://assets/models/gate/ore/"
const COLOURS := {"iron": Color("#c8703a"), "silver": Color("#dfe6f0"), "mithril": Color("#7fe0e8"), "runestone": Color("#5a6cff"), "adamant": Color("#2fbf6a"), "starmetal": Color("#d8b8ff")}
const STATES := ["full", "half", "spent"]

static func path(ore: String, state := "full") -> String:
	var tier := str(Quality.p("texture_tier"))
	var cheap := tier == "potato" or tier == "low"
	return DIR + "%s_%s%s.glb" % [ore.to_lower(), state, "_potato" if cheap else ""]

static func make(ore: String, state := "full") -> Node3D:
	var root := Node3D.new(); root.name = "OreSeam"
	root.set_meta("ore", ore.to_lower())
	set_state(root, state)
	return root

static func set_state(seam: Node3D, state: String) -> void:
	if seam.get_meta("state", "") == state:
		return
	for c in seam.get_children():
		c.queue_free()
	var p := path(str(seam.get_meta("ore")), state)
	if ResourceLoader.exists(p):
		seam.add_child(load(p).instantiate())
	seam.set_meta("state", state)

## Picks the state from how much ore is left: above 60 % full, above 20 % half-mined, else nearly spent.
static func state_for(left: float, total: float) -> String:
	var f := left / maxf(total, 0.001)
	return "full" if f > 0.6 else ("half" if f > 0.2 else "spent")
