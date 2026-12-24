class_name PropKit
extends RefCounted
## Our own prop models (tools/art_kit/scripts/props_v2.py → assets/models/props): the Vault, treasure chests and the
## Wand Shop's magic anvil, and carriages (coach_v2, wagon_v2, caravan_v2, the Old Line's minecart_v2: wheels are their own
## nodes "wheel_*", turning about x), and the Old Line's track pieces (rail_track, rail_trestle, rail_turntable, rail_halt). Each model's material slots are named for what they're made of, and are dressed here with
## the game's own texture sets at the current quality, projected in the model's own space so they stay put when a
## part moves (a chest's lid). Named spots in a model: a "flame_*" gets a burning flame; "tug_*", "rein_*" and "pole_tip" are
## where scripts/harness.gd ties a team. make() returns null when a model is missing, so callers keep their old builds.

const DIR := "res://assets/models/props/"
## slot name -> [texture set, tint, how much of a mirror its metal is (1 when left out)]; "glow" is a plain glowing colour
const SLOTS := {"wood": ["world/planks", Color(1, 1, 1)], "darkwood": ["world/dark_planks", Color(1, 1, 1)],
	"iron": ["world/iron", Color(0.5, 0.5, 0.54)], "steel": ["world/iron", Color(0.5, 0.52, 0.58)],
	"blade": ["world/iron", Color(0.78, 0.79, 0.82), 0.65],   # a blade that must be seen in the dark: a full mirror has nothing to show there and is black
	"gold": ["world/gold", Color(1, 1, 1)], "stone": ["world/town_stone", Color(0.92, 0.92, 0.94)], "granite": ["lands/blank_stone", Color(1.0, 1.0, 1.02)],
	"canvas": ["people/linen", Color(0.95, 0.9, 0.8)],
	"rust": ["world/rusted_iron", Color(1, 1, 1)], "bone": ["people/bone", Color(1, 0.97, 0.9)],
	"leather": ["people/leather", Color(0.9, 0.8, 0.7)], "cloth": ["people/burlap", Color(1, 1, 1)],
	"timber": ["world/old_timber", Color(1, 1, 1)], "beam": ["world/old_timber", Color(1, 1, 1)], "gravel": ["world/gravel", Color(0.95, 0.93, 0.9)]}

static var _mats := {}


## models whose "stone" is one carved piece of rock rather than laid blocks
const GRANITE := ["waystone", "anvil_magic", "vault"]


## tints: slot -> colour over that slot's texture (a realm's colours on a wagon's canvas)
static func make(id: String, glow := Color("#b05cff"), dir := DIR, tints := {}) -> Node3D:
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
			m.set_surface_override_material(s, _mat(nm, glow, tints))
	for w in n.find_children("flame_*", "Node3D", true, false):   # a lantern's wick: the game's own flame burns on it, as big as the lantern is
		var sz: float = 0.17 * (w as Node3D).scale.x
		var fl := Dungeon.flame(sz); fl.name = "fire"; fl.position.y = sz * 0.32; (w as Node3D).scale = Vector3.ONE; w.add_child(fl)
	return n


static var _meshes := {}


## a model's one mesh with its dressed materials baked in, for drawing many at once (a MultiMesh of track lengths);
## null when the model is missing
static func baked_mesh(id: String, glow := Color("#ffc060")) -> Mesh:
	var k := "%s|%s|%s" % [id, glow.to_html(), Art.tier()]
	if _meshes.has(k): return _meshes[k]
	var n := make(id, glow)
	if n == null: return null
	var mis := n.find_children("*", "MeshInstance3D", true, false)
	var out: ArrayMesh = null
	if not mis.is_empty():
		var mi := mis[0] as MeshInstance3D; var xf := mi.transform; var q := mi.get_parent()
		while q != n: xf = q.transform * xf; q = q.get_parent()
		for s in mi.mesh.get_surface_count():   # where the model stands in its scene: without it the track lay 4 cm low, 0.8 m along and a hair askew, so its joints jogged and its gravel was buried
			var st := SurfaceTool.new(); st.append_from(mi.mesh, s, xf); out = st.commit(out)
			out.surface_set_material(s, mi.get_surface_override_material(s))
	n.free()
	_meshes[k] = out
	return out


static func _mat(nm: String, glow: Color, tints := {}) -> Material:
	var key0 := nm.get_slice(".", 0)
	var tint = tints.get(key0)
	var k := "%s|%s|%s|%s" % [nm, glow.to_html(), Art.tier(), tint.to_html() if tint is Color else ""]
	if _mats.has(k): return _mats[k]
	var m: Material = null
	if nm.begins_with("glass"):
		var gl := StandardMaterial3D.new(); gl.albedo_color = Color(0.1, 0.12, 0.15); gl.metallic = 0.6; gl.roughness = 0.08
		m = gl
	elif nm.begins_with("shadow"):   # the dark inside of a hole
		var sh := StandardMaterial3D.new(); sh.albedo_color = Color(0.02, 0.02, 0.02); sh.roughness = 1.0
		m = sh
	elif nm.begins_with("glow"):
		var g := StandardMaterial3D.new(); g.albedo_color = glow.darkened(0.3); g.emission_enabled = true
		g.emission = glow; g.emission_energy_multiplier = 2.2
		m = g
	else:
		var S: Array = SLOTS.get(key0, SLOTS.wood)
		var c: Color = tint if tint is Color else S[1]
		m = Art.pack_material(S[0], c, key0 != "beam", false)   # (a beam's grain runs along it, laid out by the model)
		if m != null and S.size() > 2: (m as StandardMaterial3D).metallic *= S[2]
		if m == null:
			var f := StandardMaterial3D.new(); f.albedo_color = c; m = f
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
