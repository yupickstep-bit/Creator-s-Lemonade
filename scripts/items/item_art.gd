class_name ItemArt
extends RefCounted
## The art pack's pictures and models for the game's own items (Batch 5). The game keeps its old item dictionaries
## (weapon names, armour/trinket bases, gem keys, material ids, forge blueprints); data/item_art.json maps each of
## them to a key of data/items_catalog.json, and each key to its icon PNG in assets/icons/.
##   ItemArt.icon(it)            the pack's icon for an item (null: draw the old picture)
##   ItemArt.mat_icon(id)        a crafting material's icon
##   ItemArt.model(it)           the pack's 3D model (WeaponBuilder), or null
##   ItemArt.view_model(g, w, f) puts it in the first-person hands (game.gd _vm_real)
## Every loader falls back to null when a file is missing or fails to load, so the old art shows instead.
## Textures are cached here; models are cached by WeaponBuilder (one PackedScene per file).

const MAP_PATH := "res://data/item_art.json"

static var _map := {}
static var _tex := {}


static func data() -> Dictionary:
	if _map.is_empty():
		var f := FileAccess.open(MAP_PATH, FileAccess.READ)
		if f:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary: _map = d
		if _map.is_empty(): _map = {"icons": {}}
	return _map


static func _look(table: String, k: String) -> String:
	var T: Variant = data().get(table, {})
	return str(T.get(k, "")) if T is Dictionary else ""


## which catalogue entry draws this item ("" = none: bare hands, a weapon you drew yourself, unknown things)
static func key_for(it: Dictionary) -> String:
	if it.is_empty(): return ""
	var c := str(it.get("cat", ""))
	if it.has("myth") and _look("myth", str(it.myth)) != "": return _look("myth", str(it.myth))
	match c:
		"atk":
			if it.get("fist", false) or it.get("art") is Array: return ""
			if it.has("sb"): return _look("blade", str(it.sb))
			var fg: Variant = it.get("forged")
			if fg is Dictionary and fg.has("bp") and _look("forge_bp", str(fg.bp)) != "": return _look("forge_bp", str(fg.bp))
			var k := _look("atk_name", str(it.get("name", "")))
			if k == "" and it.get("wand", false): k = "wand:willow"
			if k == "": k = _look("atk_pat", str(it.get("pat", "")))
			return k
		"arm":
			var fg2: Variant = it.get("forged")
			if fg2 is Dictionary and fg2.has("bp") and _look("forge_bp", str(fg2.bp)) != "": return _look("forge_bp", str(fg2.bp))
			return _look("arm", _base(it))
		"trk": return _look("trk", _base(it))
		"shd": return _look("gem", str(it.get("sk", "")))
		"potion": return str(data().get("potion", ""))
	return ""


static func _base(it: Dictionary) -> String:
	var b: Variant = it.get("bases", [])
	return str(b[0]) if b is Array and not b.is_empty() else ""


# ---------------------------------------------------------------- icons

## a catalogue key's icon (big: the 256 px version where there is one)
static func key_icon(key: String, big := false) -> Texture2D:
	if key == "": return null
	var p := _look("icons", key)
	if p == "": return null
	if big and ResourceLoader.exists(p.trim_suffix(".png") + "_256.png"): p = p.trim_suffix(".png") + "_256.png"
	if _tex.has(p): return _tex[p]
	var t: Texture2D = null
	if ResourceLoader.exists(p): t = load(p) as Texture2D
	_tex[p] = t
	return t


static var _soft := {}
## a big picture drawn small, smoothed (the game's canvas drops pixels when it shrinks a picture: thin blades vanished);
## small pixel pictures stay crisp
static func soft(t: Texture2D) -> Texture2D:
	if t == null or t.get_width() < 96: return t
	if not _soft.has(t):
		var ct := CanvasTexture.new(); ct.diffuse_texture = t; ct.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_soft[t] = ct
	return _soft[t]


static func icon(it: Dictionary, big := false) -> Texture2D:
	return key_icon(key_for(it), big)


## a crafting material's icon by its id (plains.ore.3, arcana.wwood.0 ...)
static func mat_icon(id: String, big := false) -> Texture2D:
	var k := _look("mat", id)
	if k == "": k = str(data().get("mat_prefix", "material:")) + id
	var t := key_icon(k, big)
	if t == null and id.contains("."):   # a whole family drawn by one picture ("wyrm.*")
		t = key_icon(_look("mat", id.get_slice(".", 0) + ".*"), big)
		if t == null: t = key_icon(_look("mat", id.get_slice(".", 0) + "." + id.get_slice(".", 1) + ".*"), big)
	return t


static func gem_icon(sk: String) -> Texture2D: return key_icon(_look("gem", sk))
static func tool_icon(k: String) -> Texture2D: return key_icon(_look("tool", k))
static func coin_icon() -> Texture2D: return key_icon(str(data().get("coin", "")))


# ---------------------------------------------------------------- models

## the model options for this item as the game rolled it: its own element and rarity, and a forged weapon's style
## from what it was made of
static func opts_for(it: Dictionary) -> Dictionary:
	var o := {"rarity": clampi(int(it.get("rar", 0)), 0, 9)}
	var els: Variant = it.get("elems", [])
	if els is Array and not els.is_empty() and WeaponBuilder.ELEMENT_INDEX.has(str(els[0])): o["element"] = str(els[0])
	elif it.get("cat", "") == "atk" and not it.has("sb"): o["element"] = "none"
	var fg: Variant = it.get("forged")
	if fg is Dictionary and fg.get("mats") is Dictionary:
		var best := ""; var n := -1
		for id in fg.mats:
			var st := _look("mat_style", "material:" + str(id))
			if st != "" and int(fg.mats[id]) > n: best = st; n = int(fg.mats[id])
		if best != "": o["style"] = best
	return o


static func has_model(key: String) -> bool:
	return key != "" and (data().get("has_model", []) as Array).has(key)


## the pack's model of this item (a new node each call), or null if there is none
static func model(it: Dictionary, opts := {}) -> Node3D:
	var key := key_for(it)
	if not has_model(key): return null
	var o := opts_for(it)
	o.merge(opts, true)
	var n := WeaponBuilder.build_item(key, o)
	if n == null: return null
	if n.find_children("*", "VisualInstance3D", true, false).is_empty():
		n.free(); return null
	n.set_meta("held", held_kind(key, n))
	if str(WeaponBuilder.item(key).get("cat", "")) == "armour": _armour_look(n, str(WeaponBuilder.item(key).get("old_id", "")))
	return n


## armour and shield models carry one plain "armour" material; their look (texture sets, tints and the vertex-colour
## zones) comes from data/armour_items.json through the people helper's shader, the same as when worn
static func _armour_look(n: Node3D, id: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var pk: Node = tree.root.get_node_or_null("PeopleKit") if tree != null else null
	if pk == null or not pk.has_method("_material"): return
	var A: Variant = pk.get("armour")
	if not (A is Dictionary) or not (A as Dictionary).has(id): return
	var sets := []; var tints := []; var metals := []
	for m in A[id].get("materials", []):
		sets.append(m[0]); tints.append(m[1]); metals.append(1.0 if str(m[0]).begins_with("world/") else 0.0)
	var mat: Material = pk.call("_material", {"mode": 2, "sets": sets, "tints": tints, "metals": metals, "wear": 0.35})
	if mat == null: return
	for mi in n.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).material_override = mat


## which kind of thing is held (sword, bow, pistol ...), for its size in the hand
static func held_kind(key: String, n: Node3D = null) -> String:
	var it := WeaponBuilder.item(key)
	if it.has("held_kind"): return str(it.held_kind)
	match str(it.get("cat", "")):
		"held_kind": return str(it.get("old_id", ""))
		"wand": return "wand"
		"anelse_blade": return "great"
		"armour": return "shield"
	if n != null and str(n.get_meta("held_kind", "")) != "": return str(n.get_meta("held_kind"))
	return "any"


## what to call a weapon in a list: its attack's name, but a gun or a wand by what it is (both read "Staff")
static func kind_name(w: Dictionary) -> String:
	var n: String = DB.PATS[w.pat].n
	if n != "Staff": return n
	var key := key_for(w)
	return "Gun" if is_gun(key) else ("Wand" if held_kind(key) == "wand" or str(w.get("name", "")).containsn("wand") else n)


static func is_gun(key: String) -> bool:
	var it := WeaponBuilder.item(key)
	return it.get("rune_powered", false) or held_kind(key) in ["pistol", "blaster", "rifle", "shotgun", "cannon", "xbow"]


## the bounds of everything drawn under n, in n's own space
static func bounds(n: Node3D) -> AABB:
	var first := true; var box := AABB()
	for vi in n.find_children("*", "VisualInstance3D", true, false):
		var v := vi as VisualInstance3D
		var t := Transform3D.IDENTITY
		var q: Node = v
		while q != null and q != n:
			if q is Node3D: t = (q as Node3D).transform * t
			q = q.get_parent()
		var b := t * v.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box if not first else AABB(Vector3(-0.05, -0.05, -0.05), Vector3(0.1, 0.1, 0.1))


## the length a held kind shows at (metres of its longest side, from data/item_art.json "view")
static func view_length(kind: String) -> float:
	var L: Dictionary = data().get("view", {}).get("length", {})
	return float(L.get(kind, L.get("any", 0.62)))


## scale a model so its longest side is `size` metres; returns the scale used
static func fit(n: Node3D, size: float) -> float:
	var b := bounds(n)
	var k := size / maxf(0.01, maxf(b.size.x, maxf(b.size.y, b.size.z)))
	n.scale = Vector3.ONE * k
	return k


## the model for dropped loot and racks: sized to `size`, centred over its origin, no shadows
static func display_model(it: Dictionary, size: float = -1.0) -> Node3D:
	var n := model(it)
	if n == null: return null
	if size <= 0.0:   # by what it is: a sword lies bigger than a ring (data/item_art.json view.drop)
		var D: Variant = data().get("view", {}).get("drop", 0.55)
		var ct := str(WeaponBuilder.item(key_for(it)).get("cat", ""))
		size = float(D.get(ct, D.get("any", 0.55))) if D is Dictionary else float(D)
	var hold := Node3D.new()
	hold.add_child(n)
	var k := fit(n, size)
	var b := bounds(n)
	n.position = -b.get_center() * k
	for gi in n.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return hold


# ---------------------------------------------------------------- first-person hands

## put the pack's model of weapon w in the first-person hands (game.gd vm_parts); false = keep the old model.
## Swords, axes, hammers and staves stand up from the right fist (+Y pommel to tip, origin in the hand), spears
## point ahead, bows stand in the left hand with the string toward you, and rune guns and crossbows point ahead
## from the right hand. A worn shield goes on the left arm while you hold a one-handed melee weapon.
static func view_model(g, w: Dictionary, fam: String) -> bool:
	var vp: Dictionary = g.vm_parts
	if vp.has("shield") and is_instance_valid(vp.shield): vp.shield.queue_free()
	vp.erase("shield")
	var n := model(w)
	if n == null: return false
	var key := key_for(w)
	var kind := str(n.get_meta("held", "any"))
	var gun := is_gun(key)
	for gi in n.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var holder := Node3D.new(); holder.name = "PackWeapon"
	holder.add_child(n)
	var b := bounds(n)
	var k := view_length(kind) / maxf(0.01, maxf(b.size.x, maxf(b.size.y, b.size.z)))
	n.scale = Vector3.ONE * k
	var par: Node3D = vp.rh
	if gun:
		# barrel +Y, grip toward -X: turn the barrel to point ahead (-Z), the grip down into the fist
		n.position = -_socket_local(n, "socket_hand", b) * k
		if kind == "xbow":   # the prod (along X) lies flat, the stock (+Y) points ahead
			holder.basis = Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
		else:                # the barrel (+Y) points ahead, the grip (-X) down into the fist
			holder.basis = Basis(Vector3.RIGHT, 0.3) * Basis(Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0))   # tipped up toward your aim
		holder.position = Vector3(-0.02, 0.07, 0.02)
	elif fam == "bow":
		par = vp.lh
		n.position = -b.get_center() * k
		holder.rotation = Vector3(0.0, PI / 2.0 - 0.6, -0.25)   # the string (-X) toward you, turned so the limbs' curve shows
	else:
		n.position = Vector3(0, -0.01, 0)
		if fam == "spear" or kind in ["spear", "pike", "lance", "partisan", "halberd", "trident"]:
			holder.rotation.x = -PI / 2.0; holder.position = Vector3(0, 0.02, 0.35)
	par.add_child(holder)
	vp.real = holder
	for kk in vp.W: vp.W[kk].visible = false
	vp.bow.visible = false
	vp.orb.visible = false
	# a worn shield on the left arm, with one-handed melee weapons
	var sh = g.player.shield() if g.player.has_method("shield") else null
	if sh is Dictionary and fam in ["sword", "dagger", "axe", "hammer"] and not DB.is_two(w):
		var sm := model(sh)
		if sm != null:
			for gi in sm.find_children("*", "GeometryInstance3D", true, false):
				(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sh_hold := Node3D.new(); sh_hold.name = "PackShield"
			sh_hold.add_child(sm)
			var k2 := fit(sm, float(FPArms.D().get("shield", {}).get("size", view_length("shield"))))
			sm.position = -bounds(sm).get_center() * k2
			# strapped to the left forearm: before the back of the hand, its face forward in the shield guard
			# (data/fp_arms.json "shield", fp_moves.json stance "shield"); it used to float a hand's width off the fist
			var SD: Dictionary = FPArms.D().get("shield", {})
			sh_hold.position = FPArms.vec_of(SD.get("pos"), Vector3(-0.075, -0.03, 0.13))
			var sr := FPArms.vec_of(SD.get("rot"), Vector3(0, -90, 0))
			sh_hold.rotation = Vector3(deg_to_rad(sr.x), deg_to_rad(sr.y), deg_to_rad(sr.z))
			# its inner face, the side you see: boards and an arm strap. The model's own back is bare polished metal, which
			# reads as a pane of glass from behind. (The outer face points along the holder's +z, away from the hand.)
			var bb := bounds(sm)
			var board := MeshInstance3D.new(); var bm := BoxMesh.new()
			bm.size = Vector3(bb.size.x * k2 * 0.8, bb.size.y * k2 * 0.55, 0.008)
			board.mesh = bm; board.material_override = Art.surface("wood", Color("#6a4a30"), 0.6)
			board.position = sm.position + Vector3(bb.get_center().x * k2, (bb.get_center().y + bb.size.y * 0.12) * k2, bb.position.z * k2 - 0.006)
			board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; sh_hold.add_child(board)
			var strap := MeshInstance3D.new(); var sb := BoxMesh.new()
			sb.size = Vector3(bb.size.x * k2 * 0.62, 0.026, 0.012)
			var lm := StandardMaterial3D.new(); lm.albedo_color = Color("#2e2016"); lm.roughness = 0.85
			strap.mesh = sb; strap.material_override = lm
			strap.position = board.position + Vector3(0, -bb.size.y * k2 * 0.06, -0.008)
			strap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; sh_hold.add_child(strap)
			vp.lh.add_child(sh_hold)
			vp.shield = sh_hold
	return true


static func _socket_local(n: Node3D, s: String, b: AABB) -> Vector3:
	var paths: Dictionary = n.get_meta("sockets", {})
	if paths.has(s):
		var q := n.get_node_or_null(paths[s]) as Node3D
		if q != null:
			var t := Transform3D.IDENTITY
			var c: Node = q
			while c != null and c != n:
				if c is Node3D: t = (c as Node3D).transform * t
				c = c.get_parent()
			return t.origin
	return Vector3(b.get_center().x, b.position.y + b.size.y * 0.25, b.get_center().z)
