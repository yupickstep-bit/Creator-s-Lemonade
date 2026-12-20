class_name PropKit
extends RefCounted
## Our own prop models (tools/art_kit/scripts/props_v2.py → assets/models/props): the Vault, treasure chests and the
## Wand Shop's magic anvil, and carriages (coach_v2, wagon_v2, caravan_v2: wheels are their own nodes "wheel_*", turning
## about x). Each model's material slots are named for what they're made of, and are dressed here with
## the game's own texture sets at the current quality, projected in the model's own space so they stay put when a
## part moves (a chest's lid). make() returns null when a model is missing, so callers keep their old builds.

const DIR := "res://assets/models/props/"
## slot name -> [texture set, tint]; "glow" is a plain glowing colour
const SLOTS := {"wood": ["world/planks", Color(1, 1, 1)], "darkwood": ["world/dark_planks", Color(1, 1, 1)],
	"iron": ["world/iron", Color(0.85, 0.85, 0.9)], "steel": ["world/iron", Color(0.5, 0.52, 0.58)],
	"gold": ["world/gold", Color(1, 1, 1)], "stone": ["world/town_stone", Color(0.92, 0.92, 0.94)], "granite": ["lands/blank_stone", Color(1.0, 1.0, 1.02)],
	"canvas": ["people/linen", Color(0.95, 0.9, 0.8)],
	"rust": ["world/rusted_iron", Color(1, 1, 1)], "bone": ["people/bone", Color(1, 0.97, 0.9)],
	"leather": ["people/leather", Color(0.9, 0.8, 0.7)], "cloth": ["people/burlap", Color(1, 1, 1)]}

static var _mats := {}


## models whose "stone" is one carved piece of rock rather than laid blocks
const GRANITE := ["waystone", "anvil_magic", "vault"]


static func make(id: String, glow := Color("#b05cff"), dir := DIR) -> Node3D:
	var p := dir + id + ".glb"
	if not ResourceLoader.exists(p): return null
	var ps = load(p)
	if not (ps is PackedScene): return null
	var n: Node3D = ps.instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var sm := m.mesh.surface_get_material(s)
			var nm := str(sm.resource_name).to_lower() if sm != null else ""
			if (id in GRANITE or dir != DIR) and nm.begins_with("stone"): nm = "granite"
			m.set_surface_override_material(s, _mat(nm, glow))
	return n


static func _mat(nm: String, glow: Color) -> Material:
	var k := "%s|%s|%s" % [nm, glow.to_html(), Art.tier()]
	if _mats.has(k): return _mats[k]
	var m: Material = null
	if nm.begins_with("glass"):
		var gl := StandardMaterial3D.new(); gl.albedo_color = Color(0.1, 0.12, 0.15); gl.metallic = 0.6; gl.roughness = 0.08
		m = gl
	elif nm.begins_with("glow"):
		var g := StandardMaterial3D.new(); g.albedo_color = glow.darkened(0.3); g.emission_enabled = true
		g.emission = glow; g.emission_energy_multiplier = 2.2
		m = g
	else:
		var key := nm.get_slice(".", 0)
		var S: Array = SLOTS.get(key, SLOTS.wood)
		m = Art.pack_material(S[0], S[1], true, false)
		if m == null:
			var f := StandardMaterial3D.new(); f.albedo_color = S[1]; m = f
	_mats[k] = m
	return m


## a chest's lid swings open (the hinge is the lid's origin), then the chest fades away
static func open_chest(n: Node3D) -> void:
	if n == null or not is_instance_valid(n): return
	var lid := n.find_child("lid", true, false) as Node3D
	if lid == null: n.queue_free(); return
	var tw := n.create_tween()
	tw.tween_property(lid, "rotation:x", -1.9, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.4)
	tw.tween_property(n, "scale", Vector3(1, 0.02, 1), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(n.queue_free)
