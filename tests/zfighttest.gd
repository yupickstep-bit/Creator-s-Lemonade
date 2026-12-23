extends Node
## No two faces in one plane (owner, 21 Dec 2026: "some textures will merge in to each other such as the stair area").
## Z-fighting is two surfaces lying in exactly the same plane, facing the same way, over the same patch: the renderer
## cannot tell which is in front and they flicker through each other. This walks every box, slab and flat plane built
## for Aldmoor's streets, each of its interiors, a road town and a kingdom, and fails on any pair of faces that share a
## plane (within 1.5 mm), face the same way and overlap by more than a hand's breadth, unless something else covers
## the spot. Pieces of the same material that only repeat each other are counted too: they hide nothing, they are a
## mistake waiting for a different tint. Run: -- --zfighttest      (ZFIGHT_LIST=1 prints every pair)
var g
var fails := 0
const EPS := 0.0015
const MIN_AREA := 0.02

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


var cover: Array = []   # every other mesh's box (roofs, gables, models): they cannot fight, but they can cover a patch

## every axis-aligned box or flat mesh under `root` as {"ab": AABB, "n": name, "m": material id, "flat": bool}
func boxes(root: Node) -> Array:
	var L: Array = []
	cover = []
	for c in root.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null: continue
		var q: Node = mi; var skip := false
		while q != null and q != root:
			if q is Folk or q is PackBeast: skip = true; break
			q = q.get_parent()
		if skip: continue
		var flat := mi.mesh is PlaneMesh or mi.mesh is QuadMesh
		var gt := mi.global_transform
		var b := gt.basis.orthonormalized()
		var aligned := true
		for ax in [b.x, b.y, b.z]:
			if maxf(absf(ax.x), maxf(absf(ax.y), absf(ax.z))) < 0.9999: aligned = false
		if not aligned or not (mi.mesh is BoxMesh or mi.mesh.has_meta("box") or flat):   # "box": HouseKit.stand's beams
			if not flat: cover.append(gt * mi.get_aabb())
			continue
		var m: Material = mi.material_override if mi.material_override != null else (mi.mesh.surface_get_material(0) if mi.mesh.get_surface_count() > 0 else null)
		if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and not flat: continue
		var up := Vector3.ZERO
		if mi.mesh is PlaneMesh: up = (gt.basis.y).normalized()
		elif mi.mesh is QuadMesh: up = (gt.basis.z).normalized()
		var wb: AABB = gt * mi.get_aabb()
		var c0 := wb.get_center()
		L.append({"ab": wb, "n": "%s at (%.2f, %.2f, %.2f) size (%.2f, %.2f, %.2f)" % [mi.mesh.get_class().trim_suffix("Mesh"), c0.x, c0.y, c0.z, wb.size.x, wb.size.y, wb.size.z],
			"m": m.get_instance_id() if m != null else 0, "flat": flat, "up": up,
			"two": m is BaseMaterial3D and (m as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED})
	return L


## the pairs of faces that fight: [[a, b, axis, sign, plane, area, centre]]
func fights(L: Array) -> Array:
	var faces := {}   # key -> [[box index, lo2, hi2 (Vector2 in the other two axes)]]
	for i in L.size():
		var ab: AABB = L[i].ab
		for axis in 3:
			for sg in [-1, 1]:
				if L[i].flat:
					var up: Vector3 = L[i].up
					if absf(up[axis]) < 0.9: continue
					if not L[i].two and signf(up[axis]) != float(sg): continue
				var co: float = ab.end[axis] if sg > 0 else ab.position[axis]
				if axis == 1 and sg < 0 and co <= (Wild.gy(ab.get_center().x, ab.get_center().z) if g.in_wild else 0.0) + 0.002: continue   # an underside under the ground
				var o1 := (axis + 1) % 3; var o2 := (axis + 2) % 3
				var F := [i, Vector2(ab.position[o1], ab.position[o2]), Vector2(ab.end[o1], ab.end[o2]), co]
				for kk in [floori(co / (EPS * 2.0)), floori(co / (EPS * 2.0)) + 1]:
					var key := "%d|%d|%d" % [axis, sg, kk]
					if not faces.has(key): faces[key] = []
					faces[key].append(F)
	var out: Array = []; var seen := {}
	for key in faces:
		var Fs: Array = faces[key]
		if Fs.size() < 2: continue
		var parts: PackedStringArray = key.split("|")
		var axis := int(parts[0]); var sg := int(parts[1])
		for a in Fs.size():
			for b in range(a + 1, Fs.size()):
				var A: Array = Fs[a]; var B: Array = Fs[b]
				if A[0] == B[0] or absf(float(A[3]) - float(B[3])) > EPS: continue
				var pk := "%d|%d|%d|%d" % [mini(A[0], B[0]), maxi(A[0], B[0]), axis, sg]
				if seen.has(pk): continue
				var lo := Vector2(maxf(A[1].x, B[1].x), maxf(A[1].y, B[1].y)); var hi := Vector2(minf(A[2].x, B[2].x), minf(A[2].y, B[2].y))
				if hi.x - lo.x < 0.02 or hi.y - lo.y < 0.02: continue
				var area := (hi.x - lo.x) * (hi.y - lo.y)
				if area < MIN_AREA: continue
				seen[pk] = true
				# is the patch covered by something else (a point a finger out from its middle, inside another box)?
				var c := Vector3.ZERO
				c[axis] = float(A[3]) + sg * 0.012; c[(axis + 1) % 3] = (lo.x + hi.x) / 2.0; c[(axis + 2) % 3] = (lo.y + hi.y) / 2.0
				var covered := false
				for k in L.size():
					if k == A[0] or k == B[0] or L[k].flat: continue
					var kb: AABB = L[k].ab
					if kb.grow(-0.001).has_point(c): covered = true; break
				for kb2: AABB in cover:
					if covered: break
					if kb2.grow(-0.001).has_point(c): covered = true
				if covered: continue
				out.append([L[A[0]], L[B[0]], axis, sg, A[3], area, c])
	out.sort_custom(func(p, q): return p[5] > q[5])
	return out


func judge(root: Node, what: String) -> void:
	var L := boxes(root)
	var F := fights(L)
	var show := OS.get_environment("ZFIGHT_LIST") != ""
	for f in F.slice(0, 400 if show else 12):
		print("  %s: %s  <>  %s   %s%s at %.3f, %.2f m2 near (%.2f, %.2f, %.2f)%s" % [what, f[0].n, f[1].n, "+" if f[3] > 0 else "-", "xyz"[f[2]], f[4], f[5], f[6].x, f[6].y, f[6].z,
			"" if f[0].m != f[1].m else "  (same material)"])
	check(F.is_empty(), "%s: no two faces share a plane (%d pieces, %d pairs)" % [what, L.size(), F.size()])


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(3)
	g.new_game(3)
	Aldmoor.rh(g).tier = 4
	var f: Dictionary = Aldmoor.rh(g).f
	for k in ["chest", "forge", "garden", "fire", "shelf", "rack", "rug", "banner", "plant", "trophy"]: f[k] = 1
	g.lemon.S().seen = true
	g.enter_town(false)
	await frames(3)
	judge(g.town, "Aldmoor")   # the keep, the Hall, the Lemon, your house and every home are real buildings in the streets
	g.town.go_inside("kings")   # the one separate hall
	await frames(3)
	judge(g.town, "inside kings")
	g.enter_wild()
	await frames(2)
	var p = g.player
	var RT: Dictionary = Realms.towns[0]
	p.x = RT.x + 0.5; p.z = RT.z + 2.5
	await frames(4)
	g.roads.tick(0.1)
	if g.roads.built.has(RT.id): judge(g.roads.built[RT.id], "road town " + str(RT.name))
	var kid := ""
	for id in Realms.K:
		if not Realms.K[id].get("home", false): kid = id; break
	var K: Dictionary = Realms.K[kid]
	p.x = K.x + 0.5; p.z = K.z + 0.5
	await frames(4)
	g.realm_world.tick(0.1); g.roads.tick(0.1)
	if g.realm_world.built.has(kid): judge(g.realm_world.built[kid], "kingdom " + str(K.name))
	if g.roads.built.has("m:" + kid): judge(g.roads.built["m:" + kid], "market of " + str(K.name))
	Saves.delete_slot(3)
	print("ZFIGHTTEST OK (0 failed)" if fails == 0 else "ZFIGHTTEST FAILED (%d failed)" % fails)
	get_tree().quit()
