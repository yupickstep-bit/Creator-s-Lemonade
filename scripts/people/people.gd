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
const FACE := {"m": Vector4(1.6635, 1.6, 0.0215, 1.0), "f": Vector4(1.6655, 1.606, 0.0195, 0.62)}   # where the brows and lips are drawn (the shader's `face`), measured on the two bodies
const EYE := preload("res://scripts/people/eye.gdshader")
## how far each shape key moves the left eye's socket (metres, measured on body_*.glb): the eyeballs are rigid pieces on
## the head bone and carry no keys, so build_look() moves them along
const SOCKET := {
	"male": {"age_elder": Vector3(-0.0009, -0.0307, -0.0078), "face_broad": Vector3(0.006, 0.0, -0.0016), "face_narrow": Vector3(-0.006, 0.0, 0.0016)},
	"female": {"age_elder": Vector3(-0.0002, -0.0136, 0.0299), "face_broad": Vector3(0.0061, 0.0, -0.0016), "face_narrow": Vector3(-0.0061, 0.0, 0.0016)}}

var looks := {}
var armour := {}
var cover := {}
var _mat_cache := {}
var _models := {}

func _ready() -> void:
	looks = JSON.parse_string(FileAccess.open("res://data/looks.json", FileAccess.READ).get_as_text())
	armour = JSON.parse_string(FileAccess.open("res://data/armour_items.json", FileAccess.READ).get_as_text())
	cover = JSON.parse_string(FileAccess.open("res://data/part_cover.json", FileAccess.READ).get_as_text())
	Quality.changed.connect(func(_l): _mat_cache.clear())
	FolkClips.fight_ahead()

## a model, kept once read: when nobody in sight wore a thing it was let go, and the next person in it was read from disk
## again (a new village's ten people: 100 ms, 20 kept)
func _glb(path: String) -> PackedScene:
	if not _models.has(path): _models[path] = load(path)
	return _models[path]

func build(look_id: String) -> Node3D:
	return build_look(looks.get(look_id, looks.values()[0]))

func build_look(L: Dictionary) -> Node3D:
	var sex: String = L.get("sex", "m")
	var sexname := "male" if sex == "m" else "female"
	# a child or teen is the grown body made as small, with a child's bigger head and flat chest: the age_teen shape key
	# shortens the mesh by up to a fifth but not its bones, so arms came off at the shoulder and the eyes stayed up above
	var teen := float((L.get("keys", {}) as Dictionary).get("age_teen", 0.0)); var child_k := 1.0
	if teen > 0.0:
		L = L.duplicate(true); L.keys.erase("age_teen")
		child_k = 1.0 - (0.15 if sex == "m" else 0.21) * teen; L.height = float(L.get("height", 1.0)) * child_k
		var hk := 1.0 + 0.12 * teen; L.bone_scale = {"head": [hk, hk, hk]}
		if sex != "m": L.chest = -1.0
		L.parts = (L.get("parts", []) as Array).filter(func(p): return not (str(p.part).begins_with("beard") or p.part == "moustache")); L.stubble = 0.0
	var root: Node3D = _glb(MODELS + "people/body_%s.glb" % sexname).instantiate()
	root.set_meta("look", L)
	if teen > 0.0: root.set_meta("child_k", child_k)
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
		var o := {"mode": 1, "sets": [p.get("set", _default_set(p.part))], "tints": [p.get("tint", "#6a5a48")], "wear": L.get("wear", 0.3)}
		var over: Dictionary = armour.get(str((L.get("armour", {}) as Dictionary).get("chest", "")), {})
		if p.part == "loincloth" and over.get("style", "") in ["jerkin", "garb"]: o.top_y = float(over.details.get("len", 0.86)) - 0.002   # from the coat's hem down
		if p.part in ["pants", "breeches"]: o.boot_y = _boot_y(L)
		_attach(root, skel, MODELS + file, _material(o))
	# armour worn on the body
	for slot in L.get("armour", {}):
		equip(root, slot, L.armour[slot])
	_refresh_skin(root)
	# a fuller or flatter chest and rear (the player's own shape): done before the shape keys are set
	if L.has("chest") or L.has("butt"): _reshape(root, sexname, float(L.get("chest", 0.0)), float(L.get("butt", 0.0)))
	# shape keys (builds, ages, faces) on the body and everything it wears
	for k in L.get("keys", {}):
		set_key(root, k, float(L.keys[k]))
		var mv: Vector3 = SOCKET[sexname].get(str(k), Vector3.ZERO) * float(L.keys[k])
		for e: Node3D in root.find_children("eye*", "MeshInstance3D", true, false): e.position += mv * Vector3(signf(e.position.x), 1.0, 1.0)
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
		var l := OmniLight3D.new(); l.light_color = Color(L.aura); l.light_energy = 0.8; l.omni_range = 4.0; l.position = Vector3(0, 0.45, -0.35)   # over and behind the head: before the face it burned the face white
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
	var D: Dictionary = it.get("details", {})
	var mat := _material({"mode": 2, "sets": sets, "tints": tints, "metals": metals, "wear": 0.35, "skirt_y": float(D.get("len", 0.86)) - 0.004 if D.has("faulds") else 0.0})
	var skel := _skeleton(root)
	if it.slot == "shield":
		var b := BoneAttachment3D.new(); b.name = "slot_shield"; b.bone_name = "forearm.L"
		skel.add_child(b)
		var s: Node3D = _glb(file).instantiate()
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
		"stubble": L.get("stubble", 0.0), "scalp_shadow": L.get("scalp_shadow", 0.0), "tuck": tuck, "hide": hide, "boot_y": _boot_y(L), "sex": L.get("sex", "m")})

# how high the boots or shoes someone wears close round the leg, a little less (0: barefoot or in sandals)
func _boot_y(L: Dictionary) -> float:
	var top := 0.0; var T: Dictionary = cover.boot_top
	for p in L.get("parts", []): top = maxf(top, float(T.get(p.part, 0.0)))
	var it: Dictionary = armour.get(str((L.get("armour", {}) as Dictionary).get("feet", "")), {})
	return maxf(0.0, maxf(top, float(T.get(it.get("style", ""), 0.0))) - 0.03)

func _skeleton(root: Node) -> Skeleton3D:
	return root.find_children("*", "Skeleton3D", true, false)[0]

func _body_mesh(root: Node) -> MeshInstance3D:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).find_blend_shape_by_name("build_heavy") >= 0 and not mi.name.begins_with("eye"):
			return mi
	return null

# ---- chest and rear ---------------------------------------------------------------------------------------------
# The body has no shape keys for these, so the meshes themselves are reshaped: the body and every skinned piece worn on
# it (clothes, armour) get the same push, worked out from where each point sits on the standing body, so cloth and
# plate keep covering what is under them. chest and butt run -1 (flatter) .. 0 (as made) .. 1 (fuller).
var _shape_cache := {}

func _reshape(root: Node3D, sexname: String, chest: float, butt: float) -> void:
	chest = snappedf(clampf(chest, -1.0, 1.0), 0.05); butt = snappedf(clampf(butt, -1.0, 1.0), 0.05)
	if chest == 0.0 and butt == 0.0: return
	if DisplayServer.get_name() == "headless": return   # no renderer keeps no shape-key data to rebuild from
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.skin == null or not (m.mesh is ArrayMesh): continue   # rigid pieces riding a bone (helm, shield) keep their shape
		var key := "%d|%s|%.2f|%.2f" % [m.mesh.get_rid().get_id(), sexname, chest, butt]
		if not _shape_cache.has(key):
			if _shape_cache.size() > 96: _shape_cache.clear()
			_shape_cache[key] = _reshaped(m.mesh as ArrayMesh, sexname == "female", chest, butt)
		m.mesh = _shape_cache[key]

# how far one point of the standing body moves (metres; the body faces +Z, feet at y 0, about 1.77 tall)
func _bulge(p: Vector3, female: bool, chest: float, butt: float) -> Vector3:
	var d := Vector3.ZERO
	var sx := signf(p.x) if absf(p.x) > 0.004 else 0.0
	if chest != 0.0 and p.y > 1.1 and p.y < 1.52 and p.z > 0.02:
		var cx := 0.098 if female else 0.085; var cy := 1.315 if female else 1.33
		var rx := 0.075 if female else 0.1; var ry := 0.07 if female else 0.075
		var amt := (0.055 if chest > 0.0 else 0.03) * chest if female else 0.03 * chest
		var w := exp(-pow((absf(p.x) - cx) / rx, 2.0) - pow((p.y - cy) / ry, 2.0)) * smoothstep(0.02, 0.1, p.z)
		d += Vector3(sx * 0.25, -0.12 * maxf(chest, 0.0) if female else 0.0, 1.0) * (w * amt)
	if butt != 0.0 and p.y > 0.68 and p.y < 1.14 and p.z < 0.04:
		var amt2 := (0.055 if butt > 0.0 else 0.025) * butt
		var w2 := exp(-pow((absf(p.x) - 0.065) / 0.085, 2.0) - pow((p.y - 0.93) / 0.09, 2.0)) * smoothstep(0.03, -0.05, p.z)
		d += Vector3(sx * 0.3, 0.05, -1.0) * (w2 * amt2)
	return d

func _reshaped(src: ArrayMesh, female: bool, chest: float, butt: float) -> ArrayMesh:
	var am := ArrayMesh.new()
	am.blend_shape_mode = src.blend_shape_mode
	for i in src.get_blend_shape_count(): am.add_blend_shape(src.get_blend_shape_name(i))
	for s in src.get_surface_count():
		var A := src.surface_get_arrays(s)
		if A.size() <= Mesh.ARRAY_VERTEX or not (A[Mesh.ARRAY_VERTEX] is PackedVector3Array) or (A[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			return src   # no mesh data to work on (a headless run keeps none): leave the body as made
		var BS: Array = src.surface_get_blend_shape_arrays(s) if src.get_blend_shape_count() > 0 else []   # shape keys hold whole positions: they take the same push
		if BS.size() != src.get_blend_shape_count(): return src
		var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
		var D := PackedVector3Array(); D.resize(V.size())
		for i in V.size():
			D[i] = _bulge(V[i], female, chest, butt)
			V[i] += D[i]
		A[Mesh.ARRAY_VERTEX] = V
		for b in BS.size():
			var BA: Array = BS[b]
			var bv: PackedVector3Array = BA[Mesh.ARRAY_VERTEX]
			for i in mini(bv.size(), D.size()): bv[i] += D[i]
			BA[Mesh.ARRAY_VERTEX] = bv; BS[b] = BA
		am.add_surface_from_arrays(src.surface_get_primitive_type(s), A, BS, {}, src.surface_get_format(s))
		am.surface_set_material(s, src.surface_get_material(s))
		am.surface_set_name(s, src.surface_get_name(s))
	return am

# moves the part's meshes onto the body's skeleton (all pieces share bone names and order)
func _attach(root: Node3D, skel: Skeleton3D, file: String, mat: Material) -> Node3D:
	var part: Node3D = _glb(file).instantiate()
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
	if part.begins_with("loincloth"): return "people/burlap"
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
		m.set_shader_parameter("face", FACE.get(o.get("sex", "m"), FACE.m))
		m.set_shader_parameter("tuck_mask", int(o.get("tuck", 0)))
		m.set_shader_parameter("hide_mask", int(o.get("hide", 0)))
	m.set_shader_parameter("wear", o.get("wear", 0.3))
	m.set_shader_parameter("skirt_y", o.get("skirt_y", 0.0))
	m.set_shader_parameter("top_y", o.get("top_y", 999.0))
	m.set_shader_parameter("boot_y", o.get("boot_y", 0.0))
	_cache_put(key, m)
	return m

func _cache_put(k: String, m: ShaderMaterial) -> void:
	_mat_cache[k] = m
