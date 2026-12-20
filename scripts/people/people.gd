# People: builds a person from a "look" (data/looks.json) - body, face, clothes, hair, beard and armour -
# all on one skeleton, with the right textures, colours and shape keys.
# Autoload as "People" (after "Quality").
#   var npc := People.build("master_brandt")            # a look by id
#   var p := People.build_look({"sex": "m", "skin": "#c8906a", "parts": [{"part": "tunic", "tint": "#44302c"}]})
#   People.equip(p, "head", "greathelm")                      # wear armour: shows on the body at once
#   People.expression(p, "smile", 0.8); People.blink(p)
# Animations come with the body: idle, walk, run, sneak, talk, work_hammer, wave, attack_slash, attack_heavy,
# attack_stab, shoot_bow, cast, block, hit, death, jump, sit, crouch.
extends Node

const MODELS := "res://assets/models/"
const TEX := "res://assets/textures/"
const SHADER := preload("res://scripts/people/character.gdshader")
const EYE := preload("res://scripts/people/eye.gdshader")

var looks := {}
var armour := {}
var cover := {}
var _mat_cache := {}

func _ready() -> void:
	looks = JSON.parse_string(FileAccess.open("res://data/looks.json", FileAccess.READ).get_as_text())
	armour = JSON.parse_string(FileAccess.open("res://data/armour_items.json", FileAccess.READ).get_as_text())
	cover = JSON.parse_string(FileAccess.open("res://data/part_cover.json", FileAccess.READ).get_as_text())
	Quality.changed.connect(func(_l): _mat_cache.clear())

func build(look_id: String) -> Node3D:
	return build_look(looks.get(look_id, looks.values()[0]))

func build_look(L: Dictionary) -> Node3D:
	var sex: String = L.get("sex", "m")
	var sexname := "male" if sex == "m" else "female"
	var root: Node3D = load(MODELS + "people/body_%s.glb" % sexname).instantiate()
	root.set_meta("look", L)
	root.set_meta("sex", sexname)
	var skel := _skeleton(root)
	var body := _body_mesh(root)
	root.set_meta("body", body)       # found before any clothes go on (they carry the same shape keys)
	# skin, eyes, face and build
	root.set_meta("worn", {})
	for e in root.find_children("eye*", "MeshInstance3D", true, false):
		var em := ShaderMaterial.new(); em.shader = EYE
		em.set_shader_parameter("iris_colour", Color(L.get("eye_colour", "#4a3020")))
		em.set_shader_parameter("glowing", L.get("glowing_eyes", L.get("eye_glow", false)))
		(e as MeshInstance3D).material_override = em
	# clothes, hair and beard
	for p in L.get("parts", []):
		var file := "people/parts/%s_%s.glb" % [p.part, sexname]
		if not ResourceLoader.exists(MODELS + file):
			continue
		_attach(root, skel, MODELS + file, _material({"mode": 1, "sets": [p.get("set", _default_set(p.part))], "tints": [p.get("tint", "#6a5a48")], "wear": L.get("wear", 0.3)}))
	# armour worn on the body
	for slot in L.get("armour", {}):
		equip(root, slot, L.armour[slot])
	_refresh_skin(root)
	# shape keys (builds, ages, faces) on the body and everything it wears
	for k in L.get("keys", {}):
		set_key(root, k, float(L.keys[k]))
	# limbs and head made thicker, thinner or larger, and joints set further out (the player's own shape):
	# bone_scale {bone: [x, y, z]} scales a bone's pose, bone_reach {bone: k} moves a bone k times as far from its parent
	for b in L.get("bone_scale", {}):
		var bi := skel.find_bone(b)
		var sc: Array = L.bone_scale[b]
		if bi >= 0: skel.set_bone_pose_scale(bi, Vector3(sc[0], sc[1], sc[2]))
	for b in L.get("bone_reach", {}):
		var bi := skel.find_bone(b)
		if bi >= 0:
			var rest := skel.get_bone_rest(bi)
			rest.origin *= float(L.bone_reach[b])
			skel.set_bone_rest(bi, rest); skel.set_bone_pose_position(bi, rest.origin)
	# gods and holy beings: a soft warm aura (a light on the head and a faint glow on everything they wear)
	if L.has("aura"):
		var at := BoneAttachment3D.new(); at.bone_name = "head"; skel.add_child(at)
		var l := OmniLight3D.new(); l.light_color = Color(L.aura); l.light_energy = 1.2; l.omni_range = 4.0; l.position = Vector3(0, 0.1, 0.25)
		at.add_child(l)
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var m := (mi as MeshInstance3D).material_override
			if m is ShaderMaterial:
				var own := (m as ShaderMaterial).duplicate() as ShaderMaterial    # materials are shared: give this person their own
				own.set_shader_parameter("aura", Color(L.aura)); (mi as MeshInstance3D).material_override = own
	root.scale = Vector3.ONE * float(L.get("height", 1.0))
	return root

# Put an armour piece on (replaces whatever is in that slot). slot: head, chest, legs, feet, shield
func equip(root: Node3D, slot: String, item_id: String) -> void:
	for n in root.find_children("slot_" + slot, "", true, false):
		n.get_parent().remove_child(n)   # out of the tree now, so the new piece can take the name "slot_..."
		n.queue_free()
	var worn: Dictionary = root.get_meta("worn", {})
	worn[slot] = item_id
	root.set_meta("worn", worn)
	_refresh_skin(root)
	if item_id == "":
		return
	var it: Dictionary = armour.get(item_id, {})
	if it.is_empty():
		return
	var sexname: String = root.get_meta("sex", "male")
	var file := MODELS + "armour/%s.glb" % item_id
	if it.slot in ["chest", "legs"]:
		file = MODELS + "armour/%s_%s.glb" % [item_id, sexname]
	var sets := []; var tints := []; var metals := []
	for m in it.materials:
		var world := (m[0] as String).begins_with("world/")
		sets.append(m[0]); metals.append(1.0 if world else 0.0)
		tints.append(m[1])
	var mat := _material({"mode": 2, "sets": sets, "tints": tints, "metals": metals, "wear": 0.35})
	var skel := _skeleton(root)
	if it.slot == "shield":
		var b := BoneAttachment3D.new(); b.name = "slot_shield"; b.bone_name = "forearm.L"
		skel.add_child(b)
		var s: Node3D = load(file).instantiate()
		b.add_child(s)
		s.position = Vector3(0.05, 0.12, 0.0); s.rotation_degrees = Vector3(0, 90, 0)
		for mi in s.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).material_override = mat
		return
	var holder := _attach(root, skel, file, mat)
	holder.name = "slot_" + slot
	# keys follow the body
	var L: Dictionary = root.get_meta("look", {})
	for k in L.get("keys", {}):
		set_key(root, k, float(L.keys[k]))

func set_key(root: Node3D, key: String, v: float) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var i := m.find_blend_shape_by_name(key)
		if i >= 0: m.set_blend_shape_value(i, v)

func expression(root: Node3D, name: String, v: float) -> void:   # smile, frown, brows_up, brows_angry, mouth_open
	set_key(root, name, v)

func blink(root: Node3D) -> void:
	var t := root.create_tween()
	t.tween_method(func(x): set_key(root, "blink_L", x); set_key(root, "blink_R", x), 0.0, 1.0, 0.06)
	t.tween_method(func(x): set_key(root, "blink_L", x); set_key(root, "blink_R", x), 1.0, 0.0, 0.08)

# ---------------- helpers ----------------
# skin material with the body zones under clothes and armour tucked in or hidden
func _refresh_skin(root: Node3D) -> void:
	var body: MeshInstance3D = root.get_meta("body", null)
	if body == null: return
	var L: Dictionary = root.get_meta("look", {})
	var tuck := 0; var hide := 0
	for p in L.get("parts", []):
		var c: Dictionary = cover.clothes.get(p.part, {})
		tuck |= int(c.get("tuck", 0)); hide |= int(c.get("hide", 0))
	var worn: Dictionary = root.get_meta("worn", {})
	for slot in worn:
		var it: Dictionary = armour.get(worn[slot], {})
		if it.is_empty(): continue
		var t: Dictionary = cover.armour_tuck.get(it.slot, {})
		tuck |= int(t.get(it.style, t.get("_", 0)))
		hide |= int(cover.armour_hide.get(it.slot, {}).get(it.style, 0))
	body.material_override = _material({"mode": 0, "sets": ["people/skin"], "skin_tone": L.get("skin", "#c8906a"), "brow": L.get("hair_colour", "#2a1a10"),
		"stubble": L.get("stubble", 0.0), "scalp_shadow": L.get("scalp_shadow", 0.0), "tuck": tuck, "hide": hide})

func _skeleton(root: Node) -> Skeleton3D:
	return root.find_children("*", "Skeleton3D", true, false)[0]

func _body_mesh(root: Node) -> MeshInstance3D:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).find_blend_shape_by_name("build_heavy") >= 0 and not mi.name.begins_with("eye"):
			return mi
	return null

# moves the part's meshes onto the body's skeleton (all pieces share bone names and order)
func _attach(root: Node3D, skel: Skeleton3D, file: String, mat: Material) -> Node3D:
	var part: Node3D = load(file).instantiate()
	var holder := Node3D.new()
	skel.add_child(holder)
	for mi in part.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.owner = null                        # it leaves the part's scene (no "inconsistent owner" warning)
		m.reparent(holder, false)
		m.transform = Transform3D.IDENTITY
		m.skeleton = m.get_path_to(skel)      # bind to the body's skeleton (same bone names and order)
		m.material_override = mat
	part.queue_free()
	return holder

func _default_set(part: String) -> String:
	if part.begins_with("hair") or part.begins_with("beard") or part == "moustache": return "people/hair"
	if part in ["boots", "shoes", "gloves", "bracers", "belt", "jerkin"]: return "people/leather"
	if part in ["cloak", "hood", "scarf"]: return "people/wool"
	if part == "loincloth": return "people/burlap"
	return "people/linen"

func _material(o: Dictionary) -> ShaderMaterial:
	var key := JSON.stringify(o) + str(Quality.p("texture_tier"))
	if _mat_cache.has(key): return _mat_cache[key]
	var m := ShaderMaterial.new(); m.shader = SHADER
	var tier: String = Quality.p("texture_tier"); var low := tier == "low"; var ext := ".png" if low else ".webp"
	m.set_shader_parameter("mode", o.mode)
	m.set_shader_parameter("low_quality", low)
	var letters := ["a", "b", "c"]
	var sets: Array = o.get("sets", [])
	for i in sets.size():
		var d: String = TEX + sets[i] + "/" + tier
		m.set_shader_parameter("albedo_" + letters[i], load(d + "/albedo" + ext))
		if not low:
			m.set_shader_parameter("normal_" + letters[i], load(d + "/normal" + ext))
			m.set_shader_parameter("orm_" + letters[i], load(d + "/orm" + ext))
		var info: Dictionary = JSON.parse_string(FileAccess.open(TEX + sets[i] + "/set.json", FileAccess.READ).get_as_text())
		m.set_shader_parameter("metres_" + letters[i], float(info.get("uv_metres", 0.4)))
		var coloured: bool = (sets[i] as String).begins_with("world/") or sets[i] == "people/bone"
		m.set_shader_parameter("gain_" + letters[i], 1.0 if coloured else 2.0)
		if o.has("tints") and i < o.tints.size():
			# grey sets take the tint as their colour; metal and bone keep their own colour, lightly tinted
			m.set_shader_parameter("tint_" + letters[i], Color.WHITE.lerp(Color(o.tints[i]), 0.35) if coloured else Color(o.tints[i]))
		if o.has("metals") and i < o.metals.size(): m.set_shader_parameter("metal_" + letters[i], o.metals[i])
	if o.mode == 0:
		m.set_shader_parameter("skin_tone", Color(o.skin_tone))
		m.set_shader_parameter("brow_colour", Color(o.brow))
		m.set_shader_parameter("stubble", o.stubble)
		m.set_shader_parameter("scalp_shadow", o.scalp_shadow)
		m.set_shader_parameter("tuck_mask", int(o.get("tuck", 0)))
		m.set_shader_parameter("hide_mask", int(o.get("hide", 0)))
	m.set_shader_parameter("wear", o.get("wear", 0.3))
	_cache_put(key, m)
	return m

func _cache_put(k: String, m: ShaderMaterial) -> void:
	_mat_cache[k] = m
