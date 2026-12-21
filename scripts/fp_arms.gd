class_name FPArms
extends Node3D
## Your own arms in first person (the owner, 20 Dec 2026: "the first person hands don't match the regular ones").
## The body PeopleKit builds for your third-person self, in your own skin, sleeves, gloves and armour, cut down to
## its two arms (every triangle whose corners all belong to an arm bone) and posed every frame by two-bone IK, so
## each hand holds its grip: the view model's rh and lh nodes, which the attack moves animate (scripts/fp_moves.gd).
## build() returns false where the pack body or its mesh data is missing (a headless run keeps no mesh data), and
## the old drawn arms stay then. Numbers: data/fp_arms.json.

const ARMB := ["upper_arm", "forearm", "hand", "fingers", "thumb"]
## the grip's frame (x right, y up the blade, z back toward you) to the hand bone's (y wrist to knuckles, -z thumb)
const GRIP_TO_HAND := Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))

static var _D := {}
static var _mesh_cache := {}
static var _hand_mats := {}   # mesh cache key -> [[mesh name, material]] of surfaces the hand wears (skin, gloves)
const FIST := {"R": "res://assets/models/fp/fist_R.glb", "L": "res://assets/models/fp/fist_L.glb"}
const FIST_KNUCKLE := 0.088   # the fist model's wrist-to-knuckle length (tools/art_kit/scripts/fp_fist.py)

var body: Node3D = null
var skel: Skeleton3D = null
var key := ""
var ok := false
var bi := {}            # bone name -> index
var rest_q := {}        # bone index -> its rest rotation
var len_a := {}         # "R"/"L" -> upper arm length, skeleton space
var len_b := {}         # forearm length
var curl := {"R": 1.0, "L": 1.0}   # 1 a closed fist, 0 an open hand (casting, a bow's string hand at rest)
## the rig has one bone for all four fingers, which only bends them into a claw: a closed hand shows a modelled fist
## on the hand bone instead (the rig's fingers fold away under it); an open hand shows the rig's own fingers
var fists := {}
var hand_mat: Material = null


const LAYER := 1 << 16   # your own first-person arms (the carried lamp skips it)
var _extra := 0          # split screen adds its hands-only layer (scripts/split.gd)


## put the arms on their own layer (plus split screen's, when Player 2 is in)
func relayer(extra: int) -> void:
	_extra = extra
	if body == null: return
	for vi in body.find_children("*", "VisualInstance3D", true, false): (vi as VisualInstance3D).layers = LAYER | extra


static func D() -> Dictionary:
	if _D.is_empty():
		var f := FileAccess.open("res://data/fp_arms.json", FileAccess.READ)
		var j = JSON.parse_string(f.get_as_text()) if f else null
		_D = j if j is Dictionary else {"scale": 0.62}
	return _D


static func num(k: String, def: float) -> float: return float(D().get(k, def))


static func vec(k: String, def: Vector3) -> Vector3:
	var a = D().get(k)
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and a.size() >= 3 else def


func clear() -> void:
	if body != null: body.queue_free()
	body = null; skel = null; ok = false; bi = {}; rest_q = {}; fists = {}; hand_mat = null


## (re)build for this look (what Player.gear_look() returns); cheap when nothing changed
func build(look: Dictionary) -> bool:
	var k := JSON.stringify(look)
	if k == key: return ok
	key = k
	clear()
	if not (bool(D().get("enabled", true)) or OS.get_environment("FP_ARMS") != ""): return false
	if DisplayServer.get_name() == "headless" or not Folk._pack_ready() or not is_inside_tree(): return false
	var kit := get_tree().root.get_node_or_null("PeopleKit")
	if kit == null: return false
	var f := Folk.new()
	var L: Dictionary = f._dressed_look(look, 11)
	f.free()
	if L.is_empty(): return false
	var b = kit.build_look(L)
	if not (b is Node3D): return false
	body = b
	var sk := body.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty(): body.free(); body = null; return false
	skel = sk[0]
	var anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim != null: anim.stop(); anim.active = false   # the bones are ours now
	for s in ["L", "R"]:
		for n in ARMB:
			var i := skel.find_bone(n + "." + s)
			if i < 0: body.free(); body = null; return false
			bi[n + "." + s] = i; rest_q[i] = skel.get_bone_rest(i).basis.get_rotation_quaternion()
		len_a[s] = skel.get_bone_rest(bi["forearm." + s]).origin.length()
		len_b[s] = skel.get_bone_rest(bi["hand." + s]).origin.length()
	# keep only the arms: skinned pieces are cut to their arm triangles, rigid ones stay only on an arm (a shield)
	var kept := 0
	var keys := []   # [mesh instance, shape values]: set again once the body is in the tree
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))   # posed far from its rest: never culled
		if m.skin == null or not (m.mesh is ArrayMesh):
			m.visible = _rides_arm(m)
			continue
		var vals := []
		for i in m.mesh.get_blend_shape_count(): vals.append(m.get_blend_shape_value(i))
		var am = _arms_only(m)
		if am == null: body.free(); body = null; return false   # no mesh data to cut
		m.mesh = am
		keys.append([m, vals])
		m.visible = am.get_surface_count() > 0
		if m.visible: kept += 1
	if kept == 0: body.free(); body = null; return false
	_add_fists()
	add_child(body)
	# the lamp you carry sits a hand's width from these arms and would blast them white: they're on their own layer,
	# which it leaves out (the sun and the world's lamps still light them)
	relayer(_extra)
	for kv in keys:
		var m2: MeshInstance3D = kv[0]
		if not m2.visible or m2.mesh.get_surface_count() == 0: continue   # nothing of it is left on the arms
		for i in mini(kv[1].size(), m2.mesh.get_blend_shape_count()): m2.set_blend_shape_value(i, kv[1][i])
	# the body faces +Z and stands on its feet: turn it to look where you look, sized for the view, shoulders
	# just below and behind your eye
	body.rotation = Vector3(0, PI, 0)
	body.scale = Vector3.ONE * num("scale", 0.62) * float(L.get("height", 1.0))
	body.position = Vector3.ZERO
	var mid := (to_local(skel.global_transform * skel.get_bone_global_rest(bi["upper_arm.L"]).origin) + to_local(skel.global_transform * skel.get_bone_global_rest(bi["upper_arm.R"]).origin)) / 2.0
	body.position = vec("shoulder", Vector3(0, -0.3, 0.16)) - mid
	ok = true
	return true


## the modelled fists, one on each hand bone, sized to the hand and in what the hand wears
func _add_fists() -> void:
	# what the hand wears: gloves or gauntlets over bare skin, bare skin (the body) over anything else (a bracer that
	# brushes the wrist must not win). PeopleKit dresses every piece through material_override (skin tone, cloth
	# sets): the fist wears that same material, not the model file's plain surface colour (which made it look white)
	var best: Array = []; var rank := -1
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		for c in _hand_mats.get(m.get_meta("fp_ck", ""), []):
			var nm := str(c[0]).to_lower()
			var r := 2 if ("glove" in nm or "gauntlet" in nm) else (1 if "body" in nm else 0)
			if r > rank:
				rank = r; best = c.duplicate()
				if m.material_override != null: best[1] = m.material_override
	hand_mat = best[1] if not best.is_empty() else null
	if OS.get_environment("FP_LOG") != "" and not best.is_empty(): print("fp_arms: fist wears %s from '%s' (%s)" % [hand_mat.get_class() if hand_mat else "nothing", best[0], "the hand's own material" if not (hand_mat is BaseMaterial3D) else "a flat copy"])
	if hand_mat is BaseMaterial3D: hand_mat = _flat_of(hand_mat as BaseMaterial3D, best[4])
	for s in ["R", "L"]:
		var ps = load(FIST[s])
		if not (ps is PackedScene): continue
		var at := BoneAttachment3D.new(); at.bone_name = "hand." + s
		skel.add_child(at)
		var f: Node3D = ps.instantiate()
		var pl: float = skel.get_bone_rest(bi["fingers." + s]).origin.length()
		f.scale = Vector3.ONE * (pl / FIST_KNUCKLE) * num("fist_scale", 1.0)
		for fm in f.find_children("*", "MeshInstance3D", true, false):
			if not best.is_empty(): _fit_mesh(fm as MeshInstance3D, f.scale.x, float(best[2]), best[3])
			(fm as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(fm as MeshInstance3D).custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
			if hand_mat != null: (fm as MeshInstance3D).material_override = hand_mat
		at.add_child(f)
		fists[s] = f


## a plain material in the colour the hand wears: its texture averaged where the hand's vertices sit on it
static func _flat_of(m: BaseMaterial3D, uvs: PackedVector2Array) -> Material:
	var c := m.albedo_color
	var tx := m.albedo_texture
	if tx != null and not uvs.is_empty():
		var im := tx.get_image()
		if im != null:
			if im.is_compressed(): im = im.duplicate(); im.decompress()
			var sum := Color(0, 0, 0, 0); var n := 0
			for u in uvs:
				var px := Vector2i(clampi(int(fposmod(u.x, 1.0) * im.get_width()), 0, im.get_width() - 1), clampi(int(fposmod(u.y, 1.0) * im.get_height()), 0, im.get_height() - 1))
				sum += im.get_pixelv(px); n += 1
			if n > 0: c = Color(sum.r / n, sum.g / n, sum.b / n) * m.albedo_color
	var f := StandardMaterial3D.new()
	f.albedo_color = c * num("fist_tone", 0.9)   # a fist faces the light more squarely than a forearm
	f.roughness = m.roughness; f.metallic = m.metallic
	f.shading_mode = m.shading_mode
	return f


## give the fist what the people shader reads: rest position in UV (x, y) and UV2.x (z), the hand's region in UV2.y,
## its tint in COLOR (scripts/people/character.gdshader)
static func _fit_mesh(mi: MeshInstance3D, sc: float, reg: float, col: Color) -> void:
	var src := mi.mesh as ArrayMesh
	if src == null: return
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var A := src.surface_get_arrays(s)
		var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
		var U := PackedVector2Array(); var U2 := PackedVector2Array(); var C := PackedColorArray()
		for v in V: var r := v * sc; U.append(Vector2(r.x, r.y)); U2.append(Vector2(r.z, reg)); C.append(col)
		A[Mesh.ARRAY_TEX_UV] = U; A[Mesh.ARRAY_TEX_UV2] = U2; A[Mesh.ARRAY_COLOR] = C
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
	mi.mesh = out


## a rigid piece (an eye, a helmet, a shield) stays only if it rides an arm bone
func _rides_arm(n: Node) -> bool:
	var p := n.get_parent()
	while p != null and p != body:
		if p is BoneAttachment3D: return str((p as BoneAttachment3D).bone_name).get_slice(".", 0) in ARMB
		p = p.get_parent()
	return false


## the same mesh with only the triangles whose three corners belong mostly to an arm bone (cached per mesh)
func _arms_only(m: MeshInstance3D):
	var src := m.mesh as ArrayMesh
	var ck := "%d|%d" % [src.get_rid().get_id(), m.skin.get_rid().get_id()]
	m.set_meta("fp_ck", ck)
	if _mesh_cache.has(ck): return _mesh_cache[ck]
	var arm := {}
	var handb := {}
	for b in m.skin.get_bind_count():
		var nm := str(m.skin.get_bind_name(b))
		if nm == "":
			var bb := m.skin.get_bind_bone(b)
			nm = skel.get_bone_name(bb) if bb >= 0 and bb < skel.get_bone_count() else ""
		if nm.get_slice(".", 0) in ARMB: arm[b] = true
		if nm.get_slice(".", 0) in ["hand", "fingers", "thumb"]: handb[b] = true
	var am := ArrayMesh.new()
	am.blend_shape_mode = src.blend_shape_mode
	for i in src.get_blend_shape_count(): am.add_blend_shape(src.get_blend_shape_name(i))
	for s in src.get_surface_count():
		var A := src.surface_get_arrays(s)
		if A.size() <= Mesh.ARRAY_INDEX or not (A[Mesh.ARRAY_VERTEX] is PackedVector3Array) or (A[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty(): return null
		var nv: int = (A[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if not (A[Mesh.ARRAY_BONES] is PackedInt32Array) or not (A[Mesh.ARRAY_WEIGHTS] is PackedFloat32Array): continue
		var BN: PackedInt32Array = A[Mesh.ARRAY_BONES]; var WT: PackedFloat32Array = A[Mesh.ARRAY_WEIGHTS]
		var per: int = BN.size() / maxi(1, nv)
		if per <= 0: continue
		var on := PackedByteArray(); on.resize(nv)
		var nh := 0; var hv := 0
		var huv := PackedVector2Array()
		var UVA = A[Mesh.ARRAY_TEX_UV]
		for v in nv:
			var best := -1.0; var bb := -1
			for q in per:
				var w: float = WT[v * per + q]
				if w > best: best = w; bb = BN[v * per + q]
			on[v] = 1 if arm.has(bb) else 0
			if handb.has(bb):
				nh += 1; hv = v
				if UVA is PackedVector2Array and v < (UVA as PackedVector2Array).size() and nh % 3 == 0 and huv.size() < 96: huv.append(UVA[v])
		if nh > 20 and src.surface_get_material(s) != null:
			# the people shader reads rest positions from UV/UV2, its region from UV2.y and a tint from COLOR:
			# keep a hand vertex's region and colour for the fist
			var u2 = A[Mesh.ARRAY_TEX_UV2]; var cc = A[Mesh.ARRAY_COLOR]
			var reg: float = (u2 as PackedVector2Array)[hv].y if u2 is PackedVector2Array and hv < (u2 as PackedVector2Array).size() else 0.0
			var col: Color = (cc as PackedColorArray)[hv] if cc is PackedColorArray and hv < (cc as PackedColorArray).size() else Color.WHITE
			if not _hand_mats.has(ck): _hand_mats[ck] = []
			_hand_mats[ck].append([m.name, src.surface_get_material(s), reg, col, huv])
		var I = A[Mesh.ARRAY_INDEX]
		if not (I is PackedInt32Array) or (I as PackedInt32Array).is_empty():
			I = PackedInt32Array(); for v in nv: I.append(v)
		var NI := PackedInt32Array()
		for t in range(0, (I as PackedInt32Array).size() - 2, 3):
			if on[I[t]] and on[I[t + 1]] and on[I[t + 2]]: NI.append(I[t]); NI.append(I[t + 1]); NI.append(I[t + 2])
		if NI.is_empty(): continue
		A[Mesh.ARRAY_INDEX] = NI
		var BS: Array = src.surface_get_blend_shape_arrays(s) if src.get_blend_shape_count() > 0 else []
		if BS.size() != src.get_blend_shape_count(): continue
		am.add_surface_from_arrays(src.surface_get_primitive_type(s), A, BS, {}, src.surface_get_format(s) | Mesh.ARRAY_FORMAT_INDEX)
		am.surface_set_material(am.get_surface_count() - 1, src.surface_get_material(s))
	if _mesh_cache.size() > 48: _mesh_cache.clear()
	_mesh_cache[ck] = am
	return am


## pose both arms: each hand to its grip (a view-model node). A hand that isn't in use hangs down out of view.
func pose(rh: Node3D, lh: Node3D, use_r: bool, use_l: bool) -> void:
	if not ok or skel == null: return
	for i in rest_q: skel.set_bone_pose_rotation(i, rest_q[i])
	_arm("R", rh.global_transform if use_r else global_transform * Transform3D(Basis(), Vector3(0.3, -0.85, 0.1)), curl.R)
	_arm("L", lh.global_transform if use_l else global_transform * Transform3D(Basis(), Vector3(-0.3, -0.85, 0.1)), curl.L)


## two-bone IK: the shoulder stays, the elbow bends toward a pole down and outside, the hand takes the grip's turn
func _arm(s: String, grip_g: Transform3D, cl: float) -> void:
	var sinv := skel.global_transform.affine_inverse()
	var G := sinv * grip_g
	var fx: Array = D().get("hand_fix", {}).get(s, [0, 0, 0])
	var hb: Basis = (G.basis.orthonormalized() * GRIP_TO_HAND * Basis.from_euler(Vector3(deg_to_rad(float(fx[0])), deg_to_rad(float(fx[1])), deg_to_rad(float(fx[2]))))).orthonormalized()
	var bsc: float = maxf(0.001, body.scale.x)
	var W: Vector3 = G.origin - hb.y * (num("palm", 0.05) / bsc)
	var ua: int = bi["upper_arm." + s]; var fa: int = bi["forearm." + s]; var ha: int = bi["hand." + s]
	var gu := skel.get_bone_global_pose(ua)
	var S := gu.origin
	var a: float = len_a[s]; var b: float = len_b[s]
	var d := W - S
	var dl := d.length()
	if dl < 0.0001: return
	var dn := d / dl
	dl = clampf(dl, absf(a - b) + 0.002, (a + b) * 0.998)
	var ca := clampf((a * a + dl * dl - b * b) / (2.0 * a * dl), -1.0, 1.0)
	var pl := vec("pole", Vector3(0.75, -1.0, 0.35))
	if s == "L": pl.x = -pl.x
	var pole: Vector3 = (sinv.basis * (global_transform.basis * pl)).normalized()
	var pd := pole - dn * pole.dot(dn)
	if pd.length() < 0.0001: pd = dn.cross(Vector3.RIGHT)
	pd = pd.normalized()
	var E := S + dn * (ca * a) + pd * (sqrt(maxf(0.0, 1.0 - ca * ca)) * a)
	var Wc := S + dn * dl
	gu.basis = _aim(gu.basis, (E - S).normalized())
	skel.set_bone_global_pose(ua, gu)
	var gf := skel.get_bone_global_pose(fa)
	gf.basis = _aim(gf.basis, (Wc - E).normalized())
	# some of the wrist's turn goes into the forearm, so the wrist doesn't wring like a cloth
	var rel := (gf.basis.orthonormalized().inverse() * hb).get_rotation_quaternion()
	var tw := Quaternion(0.0, rel.y, 0.0, rel.w).normalized()
	gf.basis = gf.basis * Basis(Quaternion.IDENTITY.slerp(tw, num("forearm_twist", 0.5)))
	skel.set_bone_global_pose(fa, gf)
	var gh := skel.get_bone_global_pose(ha)
	gh.basis = Basis(hb.get_rotation_quaternion()).scaled(gh.basis.get_scale())
	skel.set_bone_global_pose(ha, gh)
	# the fingers close around the grip (or open to cast)
	var C: Dictionary = D().get("curl", {})
	var fi: int = bi["fingers." + s]; var ti: int = bi["thumb." + s]
	var fk: float = lerpf(float(C.get("open", 0.15)), float(C.get("fingers", 1.35)), clampf(cl, 0.0, 1.0))
	var ax := vec("curl_axis", Vector3.RIGHT).normalized(); var tax := vec("thumb_axis", Vector3.RIGHT).normalized()
	skel.set_bone_pose_rotation(fi, rest_q[fi] * Quaternion(ax, fk))
	skel.set_bone_pose_rotation(ti, rest_q[ti] * Quaternion(tax, float(C.get("thumb", 0.7)) * clampf(cl, 0.0, 1.0)))
	# closed: the modelled fist shows and the rig's fingers fold away under it
	var closed: bool = fists.has(s) and cl >= num("fist_at", 0.7)
	if fists.has(s): (fists[s] as Node3D).visible = closed
	var fs := Vector3.ONE * (0.05 if closed else 1.0)
	skel.set_bone_pose_scale(fi, fs); skel.set_bone_pose_scale(ti, fs)


## turn a bone's frame so its +Y (along the bone) points along dir, by the shortest turn (keeps its roll and size)
static func _aim(b: Basis, dir: Vector3) -> Basis:
	var y := b.y.normalized()
	if y.dot(dir) > 0.99999: return b
	if y.dot(dir) < -0.99999: return Basis(b.x.normalized(), PI) * b
	return Basis(Quaternion(y, dir)) * b
