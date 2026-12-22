## Puts the right materials on bespoke item models (guns, held kinds, wands, gems, rings, trinkets, gear, tools,
## misc and mythic items). Their surfaces carry material names made in Blender:
##   tex__<set path with __ for />   a texture set, e.g. tex__items__ash_wood -> res://assets/textures/items/ash_wood
##   gem__RRGGBB                     glassy gem in that colour (refraction look + faint glow)
##   glow__RRGGBB                    plain emissive colour
##   rune                            left for WeaponBuilder's rune shader (element / gun rune colour)
## Usage: ItemMaterials.apply(node)  (WeaponBuilder.build_item calls it for you)
class_name ItemMaterials

const TEX_ROOT := "res://assets/textures/"
## sets stored near white for their user to dye ("Grey: tint" in set.json): the leather of the item icons, the house linen
const DYES := {"people/leather": Color(0.61, 0.55, 0.45), "people/linen": Color(0.85, 0.8, 0.7)}
static var _cache := {}

static func apply(n: Node, tier := "") -> void:
	if tier == "": tier = "medium"
	for mi in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null: continue
		for i in mesh.get_surface_count():
			var src := mesh.surface_get_material(i)
			var nm := String(src.resource_name) if src else ""
			var m := material(nm, tier)
			if m: (mi as MeshInstance3D).set_surface_override_material(i, m)

static func material(nm: String, tier := "medium") -> Material:
	nm = nm.get_slice(".", 0)
	var key := nm + "@" + tier
	if _cache.has(key): return _cache[key]
	var m: Material = null
	if nm.begins_with("tex__"):
		var path := TEX_ROOT + nm.substr(5).replace("__", "/")
		if FileAccess.file_exists(path + "/set.json"): m = TextureSet.material(path, tier)
		if m and DYES.has(path.trim_prefix(TEX_ROOT)):
			m = m.duplicate()   # TextureSet's own is shared with the townsfolk and houses
			(m as StandardMaterial3D).albedo_color = DYES[path.trim_prefix(TEX_ROOT)]
	elif nm.begins_with("gem__"):
		var s := StandardMaterial3D.new(); var c := Color("#" + nm.substr(5))
		s.albedo_color = Color(c, 0.75); s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.roughness = 0.04; s.metallic_specular = 1.0
		s.refraction_enabled = tier != "low"; s.refraction_scale = 0.06
		s.emission_enabled = true; s.emission = c; s.emission_energy_multiplier = 0.35; s.rim_enabled = true; s.rim = 0.6
		m = s
	elif nm.begins_with("glow__"):
		var s := StandardMaterial3D.new(); var c := Color("#" + nm.substr(6))
		s.albedo_color = c; s.emission_enabled = true; s.emission = c; s.emission_energy_multiplier = 2.5; m = s
	_cache[key] = m
	return m
