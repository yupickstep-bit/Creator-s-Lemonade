# WeaponBuilder (Batch 5): puts a weapon together from parts and draws its inventory icon by itself.
#
#   var w := WeaponBuilder.build({"head": "head_arming_blade_iron", "guard": "guard_straight_crossguard_iron",
#                                 "grip": "grip_leather_wrap_iron", "charms": ["charm_round_pommel_iron"]},
#                                {"element": "fire", "rarity": 3})
#   hand_socket.add_child(w)                                  # weapon root = centre of the main hand
#   var item := WeaponBuilder.build_item("weapon:w3")         # any entry of data/items_catalog.json
#   var tex: Texture2D = await WeaponBuilder.icon_for_item("weapon:w3")          # 256 px, cached
#   var tex2: Texture2D = await WeaponBuilder.icon(recipe, {"element": "frost"})  # crafted weapons
#   WeaponBuilder.fire_pulse(gun_node)                        # rune guns: charge runs breech -> muzzle
#   var tip: Transform3D = WeaponBuilder.socket_transform(w, "socket_tip")       # projectile / trail origin
#
# Data: res://data/weapon_parts.json (300 parts: sockets, materials, model paths) and res://data/items_catalog.json.
# Models: res://assets/models/weapon_parts/<kind>/<shape>[_<style>|_low].glb. Every part .glb has its origin where it meets
# its parent and Marker3D / empty nodes named socket_* for its children. While a model is missing a simple box or
# cylinder of the right size stands in, so the whole system works before the art is done (this is also the Low look
# for parts without a _low.glb).
# Icons: a SubViewport with a transparent background, a fixed three-quarter camera, a warm key light and two cold/ember
# rim lights. PNGs are cached in user://icons/ (delete the folder or raise ICON_VERSION to redraw all icons).
# Written for Godot 4.4; not run inside Godot here.
class_name WeaponBuilder
extends RefCounted

const PARTS_PATH := "res://data/weapon_parts.json"
const CATALOG_PATH := "res://data/items_catalog.json"
const TEX_ROOT := "res://assets/textures/"
const MASK_DIR := "res://assets/textures/items/rune_masks/"
const RUNE_SHADER := "res://scripts/items/rune_glow.gdshader"
const ICON_DIR := "user://icons/"
const ICON_VERSION := 1
const STYLES := ["iron", "runed", "bone", "obsidian", "gilded"]
const SLOT_ORDER := ["primary", "secondary", "accent", "rune"]
const ELEMENT_INDEX := {"none": 0, "fire": 1, "frost": 2, "poison": 3, "shock": 4, "holy": 5, "void": 6, "anelse": 7}
const ELEMENT_COLOR := {
	"none": Color("#9ec8ff"), "fire": Color("#ff6a2a"), "frost": Color("#7fd8ff"), "poison": Color("#8be04e"),
	"shock": Color("#ffe14d"), "holy": Color("#fff3b0"), "void": Color("#b07cff"), "anelse": Color("#fff3a0")}
const STYLE_TINT := {"iron": Color("#8d949b"), "runed": Color("#5a6068"), "bone": Color("#d8ccb0"),
	"obsidian": Color("#1a1418"), "gilded": Color("#d8a440")}

# Icon stage, tuned once for the whole game. Pose: +Y (pommel -> tip) runs from lower left to upper right.
const ICON_POSE_DEG := Vector3(12.0, 28.0, -45.0)
const ICON_FOV := 24.0
const ICON_MARGIN := 1.06
const KEY_LIGHT := {"color": Color("#ffd9b0"), "energy": 1.5, "rot_deg": Vector3(-35.0, -40.0, 0.0)}
const RIM_COLD := {"color": Color("#6fb6ff"), "energy": 2.4, "rot_deg": Vector3(-20.0, 150.0, 0.0)}
const RIM_EMBER := {"color": Color("#ff7a3a"), "energy": 0.8, "rot_deg": Vector3(-10.0, -150.0, 0.0)}
const AMBIENT := {"color": Color("#2a2f3a"), "energy": 0.45}

static var _parts: Dictionary = {}
static var _catalog: Dictionary = {}
static var _scene_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _icon_mem: Dictionary = {}
static var _busy := false
static var _vp: SubViewport = null
static var _stage: Node3D = null
static var _cam: Camera3D = null


# ---------------------------------------------------------------- data

static func parts() -> Dictionary:
	if _parts.is_empty():
		var d: Variant = _read_json(PARTS_PATH)
		if d is Dictionary:
			for p in d.get("parts", []):
				_parts[p["id"]] = p
	return _parts


static func part(id: String) -> Dictionary:
	return parts().get(id, {})


static func catalog() -> Dictionary:
	if _catalog.is_empty():
		var d: Variant = _read_json(CATALOG_PATH)
		if d is Dictionary:
			_catalog = d.get("items", {})
	return _catalog


static func item(key: String) -> Dictionary:
	return catalog().get(key, {})


static func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_warning("WeaponBuilder: missing " + path)
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


# A recipe is {"head", "guard", "grip", "charms": [...]} or a plain Array of part ids.
static func recipe_ids(recipe: Variant) -> Array[String]:
	var out: Array[String] = []
	if recipe is Dictionary:
		for k in ["grip", "guard", "head"]:
			var v: Variant = recipe.get(k)
			if v is String and v != "":
				out.append(v)
		for c in recipe.get("charms", []):
			out.append(String(c))
	elif recipe is Array:
		for v in recipe:
			out.append(String(v))
	return out


# Swap the style suffix of a part id: "head_arming_blade_iron" -> "head_arming_blade_bone".
static func restyle(id: String, style: String) -> String:
	var s := style.to_lower()
	for st in STYLES:
		if id.ends_with("_" + st):
			return id.substr(0, id.length() - st.length()) + s
	return id


# Problems with a recipe as readable strings (empty = fine). The crafting table can show these.
static func check(recipe: Variant) -> PackedStringArray:
	var errs := PackedStringArray()
	var by_kind := {}
	for id in recipe_ids(recipe):
		var p := part(id)
		if p.is_empty():
			errs.append("unknown part " + id)
			continue
		if p["kind"] == "charm":
			by_kind.get_or_add("charm", []).append(p)
		else:
			by_kind[p["kind"]] = p
	if not by_kind.has("head"):
		errs.append("a weapon needs a head")
	if not by_kind.has("grip"):
		errs.append("a weapon needs a grip")
	if errs.size() > 0:
		return errs
	var h: Dictionary = by_kind["head"]
	var g: Dictionary = by_kind["grip"]
	if not h["grip_classes"].has(g["grip_class"]):
		errs.append("%s does not fit on %s" % [h["name"], g["name"]])
	if by_kind.has("guard") and not by_kind["guard"]["families"].has(h["families"][0]):
		errs.append("%s does not fit %s" % [by_kind["guard"]["name"], h["name"]])
	var pommels := 0
	for c in by_kind.get("charm", []):
		if c["mount"] == "pommel":
			pommels += 1
			if not c["grip_classes"].has(g["grip_class"]):
				errs.append("%s does not fit on %s" % [c["name"], g["name"]])
	if pommels > 1:
		errs.append("only one pommel or butt cap")
	return errs


# ---------------------------------------------------------------- building

# opts: element ("fire", "frost", "poison", "shock", "holy", "void", "anelse" or ""), rarity (int 0-9),
#       style ("Iron".."Gilded": restyles every part, used by the forge and tools), tier ("low"/"medium"/"high"),
#       unique_runes (bool: own copies of rune materials, needed for fire_pulse / per-item glow changes)
static func build(recipe: Variant, opts: Dictionary = {}) -> Node3D:
	var ids := recipe_ids(recipe)
	if opts.has("style"):
		for i in ids.size():
			ids[i] = restyle(ids[i], String(opts["style"]))
	var tier: String = opts.get("tier", _tier())
	var root := Node3D.new()
	root.name = "Weapon"
	root.set_meta("recipe", ids)
	root.set_meta("rune_materials", [])
	var sockets := {}          # socket name -> Node3D
	var head_id := ""
	var guard_id := ""
	var grip_id := ""
	var charm_ids: Array[String] = []
	for id in ids:
		var p := part(id)
		if p.is_empty():
			push_warning("WeaponBuilder: unknown part " + id)
			continue
		match String(p["kind"]):
			"head": head_id = id
			"guard": guard_id = id
			"grip": grip_id = id
			"charm": charm_ids.append(id)
	for e in check(ids):
		push_warning("WeaponBuilder: " + e)
	# grip = root of the chain, origin at the hand
	if grip_id != "":
		var gi := _part_node(part(grip_id), tier, opts, root)
		root.add_child(gi)
		_collect_sockets(gi, part(grip_id), sockets)
	else:
		sockets["socket_guard"] = root
	if guard_id != "":
		var at: Node3D = sockets.get("socket_guard", root)
		var gu := _part_node(part(guard_id), tier, opts, root)
		at.add_child(gu)
		_collect_sockets(gu, part(guard_id), sockets)
	if head_id != "":
		var at2: Node3D = sockets.get("socket_head", sockets.get("socket_guard", root))
		var hd := _part_node(part(head_id), tier, opts, root)
		at2.add_child(hd)
		_collect_sockets(hd, part(head_id), sockets)
	var hang := ["socket_charm_1", "socket_charm_2", "socket_charm_3"]
	for cid in charm_ids:
		var c := part(cid)
		var at3: Node3D = null
		if c["mount"] == "pommel":
			at3 = sockets.get("socket_pommel")
			sockets.erase("socket_pommel")
		else:
			for s in hang:
				if sockets.has(s):
					at3 = sockets[s]
					sockets.erase(s)
					break
			if at3 == null:
				at3 = sockets.get("socket_pommel", sockets.get("socket_guard"))
		if at3 == null:
			at3 = root
		var cn := _part_node(c, tier, opts, root)
		at3.add_child(cn)
		_collect_sockets(cn, c, sockets)
	var paths := {}
	for s in sockets:
		paths[s] = root.get_path_to(sockets[s]) if sockets[s] != root else NodePath(".")
	root.set_meta("sockets", paths)
	if head_id != "":
		root.set_meta("held_kind", part(head_id).get("held_kind", ""))
		root.set_meta("two_handed", part(head_id).get("two_handed", false))
	return root


# Any catalog item: a recipe when it has one, else its own model (guns, Anelse Blades, armour, trinkets...).
static func build_item(key: String, opts: Dictionary = {}) -> Node3D:
	var it := item(key)
	if it.is_empty():
		push_warning("WeaponBuilder: unknown item " + key)
		return Node3D.new()
	var o := opts.duplicate()
	if not o.has("element"):
		var els: Array = it.get("elems", [])
		if it.has("rune_glow") and it["cat"] == "anelse_blade":
			o["element"] = "anelse"
			o["rune_color"] = Color(String(it["rune_glow"]["color"]))
			o["rune_energy"] = float(it["rune_glow"]["energy"])
			o["pulse_speed"] = float(it["rune_glow"]["pulse_hz"])
		elif els.size() > 0:
			o["element"] = String(els[0])
	if not o.has("rarity"):
		o["rarity"] = int(it.get("rar", 0))
	if it.has("recipe") and it["recipe"] is Dictionary:
		if it.get("style_from", "") == "forge_look" and o.has("forge_look"):
			o["style"] = _forge_style(String(o["forge_look"]))
		var n := build(it["recipe"], o)
		n.set_meta("item_key", key)
		return n
	var tier: String = o.get("tier", _tier())
	var path := String(it.get("model", ""))
	if tier == "low" and it.has("low_model") and ResourceLoader.exists("res://" + String(it["low_model"])):
		path = String(it["low_model"])
	if not ResourceLoader.exists("res://" + path) and it.has("model_alt"):
		path = String(it["model_alt"])
	var root := Node3D.new()
	root.name = "Item"
	root.set_meta("item_key", key)
	root.set_meta("rune_materials", [])
	var inst := _instance("res://" + path)
	if inst == null:
		inst = _placeholder_item(it)
	root.add_child(inst)
	ItemMaterials.apply(inst, tier)   # tex__ / gem__ / glow__ surfaces of bespoke models (rune surfaces handled below)
	if it.get("rune_powered", false) or it["cat"] == "anelse_blade":
		o["unique_runes"] = true
		if it.has("gun_redesign"):
			o["rune_color"] = Color(String(it["gun_redesign"]["rune_color"]))
		_apply_item_runes(inst, o, root, tier)
	var paths := {}
	for n in inst.find_children("socket_*", "", true, false):
		paths[String(n.name)] = root.get_path_to(n)
	root.set_meta("sockets", paths)
	return root


static func socket_transform(weapon: Node3D, socket: String) -> Transform3D:
	var paths: Dictionary = weapon.get_meta("sockets", {})
	if paths.has(socket):
		var n := weapon.get_node_or_null(paths[socket]) as Node3D
		if n:
			return n.global_transform
	return weapon.global_transform


# Rune guns: run the charge band breech -> muzzle and flash. Needs unique_runes (build_item sets it for guns).
static func fire_pulse(weapon: Node3D, duration: float = 0.3) -> void:
	if not weapon.is_inside_tree():
		return
	var mats: Array = weapon.get_meta("rune_materials", [])
	if mats.is_empty():
		return
	var tw := weapon.create_tween().set_parallel(true)
	for m in mats:
		var sm := m as ShaderMaterial
		tw.tween_method(func(v: float) -> void: sm.set_shader_parameter("charge", v), 0.0, 1.0, duration)
		tw.tween_method(func(v: float) -> void: sm.set_shader_parameter("flare", v), 2.5, 0.0, duration * 1.6)
	var reset := func() -> void:
		for m2 in mats:
			(m2 as ShaderMaterial).set_shader_parameter("charge", 0.0)
	tw.chain().tween_callback(reset)


static func _tier() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "high"
	var q: Node = tree.root.get_node_or_null("Quality")
	if q != null and q.has_method("p"):
		return String(q.call("p", "texture_tier"))
	return "high"


static func _forge_style(look: String) -> String:
	var map := {"metal": "Iron", "raremetal": "Iron", "precious": "Gilded", "magicmetal": "Runed", "ancient": "Runed",
		"wood": "Iron", "stone": "Obsidian", "crystal": "Runed", "bone": "Bone", "leather": "Iron", "cloth": "Iron",
		"organic": "Bone", "elemental": "Runed", "monster": "Bone", "dragon": "Bone", "titan": "Obsidian", "special": "Gilded"}
	return map.get(look, "Iron")


static func _instance(path: String) -> Node3D:
	if path == "res://" or not ResourceLoader.exists(path):
		return null
	var ps: PackedScene = _scene_cache.get(path)
	if ps == null:
		ps = load(path) as PackedScene
		if ps == null:
			return null
		_scene_cache[path] = ps
	return ps.instantiate() as Node3D


static func _part_node(p: Dictionary, tier: String, opts: Dictionary, root: Node3D) -> Node3D:
	var candidates: Array[String] = []
	if tier == "low":
		candidates.append("res://" + String(p.get("low_model", "")))
	candidates.append("res://" + String(p.get("style_model", "")))
	candidates.append("res://" + String(p.get("model", "")))
	var inst: Node3D = null
	for c in candidates:
		inst = _instance(c)
		if inst != null:
			break
	if inst == null:
		inst = _placeholder_part(p)
	inst.name = String(p["id"])
	var off: Array = p.get("attach", {}).get("offset", [0, 0, 0])
	inst.position += Vector3(off[0], off[1], off[2])
	_apply_part_materials(inst, p, tier, opts, root)
	return inst


static func _collect_sockets(inst: Node3D, p: Dictionary, sockets: Dictionary) -> void:
	var found := {}
	for n in inst.find_children("socket_*", "", true, false):
		found[String(n.name)] = n
	var want: Dictionary = p.get("sockets", {})
	for s in want:
		if not found.has(s):
			var m := Marker3D.new()
			m.name = s
			var v: Array = want[s]
			m.position = Vector3(v[0], v[1], v[2])
			inst.add_child(m)
			found[s] = m
	for s in found:
		sockets[s] = found[s]


# ---------------------------------------------------------------- materials

static func _apply_part_materials(inst: Node3D, p: Dictionary, tier: String, opts: Dictionary, root: Node3D) -> void:
	var mats: Dictionary = p.get("materials", {})
	var style := String(p.get("style", "Iron")).to_lower()
	var glow: bool = p.get("rune_glow", false)
	for mi in _meshes(inst):
		var mesh := mi.mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var slot := _slot_of(mesh, i)
			if not mats.has(slot):
				slot = "primary"
			var m: Material
			if slot == "rune":
				m = _rune_material(_first_set(mats.get("primary", [])), "", 2, opts, tier, style, root)
			elif glow and slot == "primary":
				var mask := MASK_DIR + String(p.get("shape", "")) + ".png"
				if ResourceLoader.exists(mask):
					m = _rune_material(_first_set(mats["primary"]), mask, 0, opts, tier, style, root)
				elif mi.mesh is ArrayMesh and _has_vertex_color(mi.mesh as ArrayMesh, i):
					m = _rune_material(_first_set(mats["primary"]), "", 1, opts, tier, style, root)
				else:
					m = _set_material(_first_set(mats["primary"]), tier, style)
			else:
				m = _set_material(_first_set(mats.get(slot, [])), tier, style)
			mi.set_surface_override_material(i, m)


static func _apply_item_runes(inst: Node3D, opts: Dictionary, root: Node3D, tier: String) -> void:
	# Bespoke models (guns, Anelse Blades): surfaces whose material is named "rune" (or "rune_*") get the rune shader
	# on top of their imported textures; the rest keep their imported materials.
	for mi in _meshes(inst):
		var mesh := mi.mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			if _slot_of(mesh, i).begins_with("rune"):
				var sm := _rune_material("", "", 2, opts, tier, "iron", root)
				var aabb := mi.get_aabb()
				sm.set_shader_parameter("charge_axis_min", aabb.position.y)
				sm.set_shader_parameter("charge_axis_max", aabb.end.y)
				mi.set_surface_override_material(i, sm)


static func _meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.find_children("*", "MeshInstance3D", true, false):
		out.append(c as MeshInstance3D)
	return out


static func _slot_of(mesh: Mesh, i: int) -> String:
	var m := mesh.surface_get_material(i)
	var nm := ""
	if m:
		nm = m.resource_name.to_lower()
	if nm == "" and mesh is ArrayMesh:
		nm = (mesh as ArrayMesh).surface_get_name(i).to_lower()
	for s in SLOT_ORDER:
		if nm == s or nm.begins_with(s + "_") or nm.begins_with(s + "."):
			return s
	return SLOT_ORDER[min(i, SLOT_ORDER.size() - 2)]


static func _has_vertex_color(mesh: ArrayMesh, i: int) -> bool:
	return (mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR) != 0


static func _first_set(list: Variant) -> String:
	if list is Array:
		for s in list:
			if FileAccess.file_exists(TEX_ROOT + String(s) + "/set.json"):
				return TEX_ROOT + String(s)
	return ""


static func _set_material(set_path: String, tier: String, style: String) -> Material:
	if set_path != "":
		return ItemMaterials.material("tex__" + set_path.trim_prefix(TEX_ROOT).replace("/", "__"), tier)
	var key := "flat@" + style
	if not _mat_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = STYLE_TINT.get(style, Color(0.6, 0.6, 0.6))
		m.metallic = 0.0 if style == "bone" else 0.8
		m.roughness = 0.08 if style == "obsidian" else 0.5
		_mat_cache[key] = m
	return _mat_cache[key]


static func _rune_material(set_path: String, mask: String, mask_source: int, opts: Dictionary, tier: String,
		style: String, root: Node3D) -> ShaderMaterial:
	var element := String(opts.get("element", "none"))
	if element == "" or not ELEMENT_INDEX.has(element):
		element = "none"
	var rarity := int(opts.get("rarity", 0))
	var col: Color = opts.get("rune_color", ELEMENT_COLOR[element])
	var energy: float = opts.get("rune_energy", 1.2 + 0.3 * rarity)
	var key := "rune|%s|%s|%d|%s|%s|%s|%.2f" % [set_path, mask, mask_source, tier, element, col.to_html(), energy]
	var unique: bool = opts.get("unique_runes", false)
	if not unique and _mat_cache.has(key):
		return _mat_cache[key]
	var sm := ShaderMaterial.new()
	sm.shader = load(RUNE_SHADER) as Shader
	sm.set_shader_parameter("mask_source", mask_source)
	if mask != "":
		sm.set_shader_parameter("rune_mask", load(mask))
	sm.set_shader_parameter("rune_color", col)
	sm.set_shader_parameter("rune_energy", energy)
	sm.set_shader_parameter("element", ELEMENT_INDEX[element])
	sm.set_shader_parameter("pulse_speed", float(opts.get("pulse_speed", 0.35)))
	sm.set_shader_parameter("seed", float(absi(hash(root.get_meta("recipe", root.get_meta("item_key", "")))) % 1000) / 1000.0)
	sm.set_shader_parameter("low_quality", tier == "low")
	sm.set_shader_parameter("albedo_tint", STYLE_TINT.get(style, Color.WHITE) if set_path == "" else Color.WHITE)
	if set_path != "":
		var ext := ".png" if tier == "low" else ".webp"
		var dir := set_path + "/" + tier + "/"
		if ResourceLoader.exists(dir + "albedo" + ext):
			sm.set_shader_parameter("use_albedo_tex", true)
			sm.set_shader_parameter("albedo_tex", load(dir + "albedo" + ext))
		if tier != "low" and ResourceLoader.exists(dir + "normal" + ext):
			sm.set_shader_parameter("use_normal_tex", true)
			sm.set_shader_parameter("normal_tex", load(dir + "normal" + ext))
		if tier != "low" and ResourceLoader.exists(dir + "orm" + ext):
			sm.set_shader_parameter("use_orm_tex", true)
			sm.set_shader_parameter("orm_tex", load(dir + "orm" + ext))
		var info: Variant = _read_json(set_path + "/set.json")
		if info is Dictionary and info.has("uv_metres"):
			var s := 1.0 / float(info["uv_metres"])
			sm.set_shader_parameter("uv_scale", Vector2(s, s))
	if unique:
		root.get_meta("rune_materials").append(sm)
	else:
		_mat_cache[key] = sm
	return sm


# ---------------------------------------------------------------- placeholders (before the models exist)

static func _placeholder_part(p: Dictionary) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "mesh"
	var shape := String(p.get("shape", ""))
	var L := float(p.get("length_m", 0.1))
	match String(p["kind"]):
		"head":
			var fam := String(p["families"][0])
			if fam == "orb":
				var s := SphereMesh.new()
				s.radius = 0.05
				s.height = 0.1
				mi.mesh = s
				mi.position.y = 0.2
			elif fam == "bow":
				var b := BoxMesh.new()
				b.size = Vector3(0.03, L, 0.02)
				mi.mesh = b
			elif fam == "axe":
				var b2 := BoxMesh.new()
				b2.size = Vector3(0.14 if shape.contains("axe") else 0.1, L, 0.03 if shape.contains("axe") else 0.1)
				mi.mesh = b2
				mi.position = Vector3(0.04 if shape.contains("axe") else 0.0, L * 0.5, 0.0)
			else:
				if shape == "spear_tip":
					var pr := PrismMesh.new()
					pr.size = Vector3(0.05, L, 0.01)
					mi.mesh = pr
				else:
					var bx := BoxMesh.new()
					bx.size = Vector3(0.12 if shape == "cleaver" else 0.05, L, 0.008)
					mi.mesh = bx
				mi.position.y = L * 0.5
		"guard":
			var g := BoxMesh.new()
			g.size = Vector3(float(p.get("width_m", 0.15)), max(0.015, float(p["sockets"].get("socket_head", [0, 0.02, 0])[1])), 0.03)
			mi.mesh = g
			mi.position.y = g.size.y * 0.5
		"grip":
			var c := CylinderMesh.new()
			c.top_radius = 0.016
			c.bottom_radius = 0.016
			var top := float(p["sockets"].get("socket_guard", [0, L * 0.5, 0])[1])
			var bot := float(p["sockets"].get("socket_pommel", [0, -L * 0.5, 0])[1])
			c.height = max(0.05, top - bot)
			mi.mesh = c
			mi.position.y = (top + bot) * 0.5
		_:
			var s2 := SphereMesh.new()
			s2.radius = 0.022
			s2.height = 0.044
			mi.mesh = s2
			mi.position.y = -0.02
	n.add_child(mi)
	return n


static func _placeholder_item(it: Dictionary) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	var L := float(it.get("length_m", 0.6))
	b.size = Vector3(0.06, L, 0.06)
	mi.mesh = b
	mi.position.y = L * 0.5
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.35, 0.33, 0.36)
	m.resource_name = "primary"
	mi.material_override = m
	n.add_child(mi)
	return n


# ---------------------------------------------------------------- icons

# Cached icon (memory or disk) or null. UI can show a blank slot and call icon()/icon_for_item() to fill it.
static func cached_icon(key: String, size: int = 256, opts: Dictionary = {}) -> Texture2D:
	var k := _icon_key({"item": key, "opts": opts}, size)
	if _icon_mem.has(k):
		return _icon_mem[k]
	return _load_icon_file(k)


static func icon_for_item(key: String, size: int = 256, opts: Dictionary = {}) -> Texture2D:
	var k := _icon_key({"item": key, "opts": opts}, size)
	var hit := _icon_mem.get(k) as Texture2D
	if hit == null:
		hit = _load_icon_file(k)
	if hit:
		return hit
	var o := opts.duplicate()
	o["tier"] = "high"
	var node := build_item(key, o)
	return await _render_and_store(node, k, size, item(key).get("icon", {}))


static func icon(recipe: Variant, opts: Dictionary = {}, size: int = 256) -> Texture2D:
	var k := _icon_key({"recipe": recipe_ids(recipe), "opts": opts}, size)
	var hit := _icon_mem.get(k) as Texture2D
	if hit == null:
		hit = _load_icon_file(k)
	if hit:
		return hit
	var o := opts.duplicate()
	o["tier"] = "high"
	var node := build(recipe, o)
	return await _render_and_store(node, k, size, {})


# Draw many icons ahead of time (loading screen). Yields between icons so the game stays responsive.
static func prewarm(keys: Array, size: int = 256) -> void:
	for key in keys:
		await icon_for_item(String(key), size)


static func clear_icon_cache(delete_files: bool = false) -> void:
	_icon_mem.clear()
	if delete_files and DirAccess.dir_exists_absolute(ICON_DIR):
		var d := DirAccess.open(ICON_DIR)
		for f in d.get_files():
			d.remove(f)


static func _icon_key(what: Dictionary, size: int) -> String:
	return "%s_%d_v%d" % [JSON.stringify(what).md5_text(), size, ICON_VERSION]


static func _load_icon_file(k: String) -> Texture2D:
	var path := ICON_DIR + k + ".png"
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null:
		return null
	var tex := ImageTexture.create_from_image(img)
	_icon_mem[k] = tex
	return tex


static func _render_and_store(node: Node3D, k: String, size: int, icon_info: Dictionary) -> Texture2D:
	var img: Image = await _render(node, size, icon_info)
	if img == null:
		return null
	DirAccess.make_dir_recursive_absolute(ICON_DIR)
	img.save_png(ICON_DIR + k + ".png")
	var tex := ImageTexture.create_from_image(img)
	_icon_mem[k] = tex
	return tex


static func _render(node: Node3D, size: int, icon_info: Dictionary) -> Image:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		node.free()
		return null
	while _busy:
		await tree.process_frame
	_busy = true
	if _vp == null or not is_instance_valid(_vp):
		_make_stage(tree)
		await tree.process_frame
	_vp.size = Vector2i(size, size)
	var pivot := Node3D.new()
	_stage.add_child(pivot)
	pivot.add_child(node)
	# armour and trinkets are posed by their own icon.pose; weapons use the diagonal three-quarter pose
	var cat := String(item(String(node.get_meta("item_key", ""))).get("cat", "weapon"))
	if cat in ["weapon", "wand", "held_kind", "forge_blueprint", "anelse_blade", "tool", ""] or node.name == "Weapon":
		pivot.rotation_degrees = ICON_POSE_DEG
	else:
		pivot.rotation_degrees = Vector3(10.0, 25.0, 0.0)
	# fit: centre the bounds and back the camera off until they fill the frame
	var box := _bounds(pivot)
	node.position -= pivot.global_transform.basis.inverse() * box.get_center()
	var r: float = max(0.05, box.size.length() * 0.5)
	var d: float = r / sin(deg_to_rad(ICON_FOV * 0.5)) * ICON_MARGIN
	_cam.fov = ICON_FOV
	_cam.position = Vector3(0, 0, d)
	_cam.near = max(0.01, d - r * 2.0)
	_cam.far = d + r * 2.0
	_cam.look_at(Vector3.ZERO, Vector3.UP)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw   # second frame: shaders and textures are ready
	var img := _vp.get_texture().get_image()
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	pivot.queue_free()
	_busy = false
	if img:
		img.convert(Image.FORMAT_RGBA8)
	return img


static func _bounds(n: Node3D) -> AABB:
	var first := true
	var box := AABB()
	for vi in n.find_children("*", "VisualInstance3D", true, false):
		var v := vi as VisualInstance3D
		var b := v.global_transform * v.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box if not first else AABB(Vector3(-0.1, -0.1, -0.1), Vector3(0.2, 0.2, 0.2))


static func _make_stage(tree: SceneTree) -> void:
	_vp = SubViewport.new()
	_vp.name = "WeaponIconStage"
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.size = Vector2i(256, 256)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = AMBIENT["color"]
	env.ambient_light_energy = AMBIENT["energy"]
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	for L in [KEY_LIGHT, RIM_COLD, RIM_EMBER]:
		var dl := DirectionalLight3D.new()
		dl.light_color = L["color"]
		dl.light_energy = L["energy"]
		dl.rotation_degrees = L["rot_deg"]
		dl.shadow_enabled = false
		_vp.add_child(dl)
	_cam = Camera3D.new()
	_cam.current = true
	_vp.add_child(_cam)
	_stage = Node3D.new()
	_stage.name = "Stage"
	_vp.add_child(_stage)
	tree.root.add_child.call_deferred(_vp)
