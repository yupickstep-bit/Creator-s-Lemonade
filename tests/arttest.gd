extends Node
## the original's art: surfaces, weapon models, people's cloth, icons, flames, the moon and menus. Run: -- --arttest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	var q0 = Settings.val("quality")
	Settings.S.quality = "high"
	# every Blender surface with its colour, normal and roughness maps
	var keys := ["castle", "dwall", "dfloor", "plaza", "wood", "door", "plaster", "roof", "slate", "violet", "dceil", "cfloor", "ground", "rock", "trim", "leaf", "lawn", "window", "ladder", "tuft", "lawnd"]
	var miss: Array = []
	for k in keys:
		for ch in ["c", "n", "r"]:
			if Art.tex("surfaces/%s_%s" % [k, ch]) == null: miss.append(k + "_" + ch)
	check(miss.is_empty(), "all 21 surfaces load with colour, normal and roughness (%s)" % str(miss))
	var m := Art.surface("dwall", Color.WHITE)
	check(m.albedo_texture != null and m.normal_enabled and m.normal_texture != null and m.roughness_texture != null and m.uv1_triplanar, "a surface has its maps and lays on without UVs")
	check(Art.surface("window").emission_enabled, "windows glow from inside")
	check(Art.surface("dwall", Color.WHITE) == m, "surfaces are shared")
	Settings.S.quality = "potato"
	check(not Art.surface("dwall", Color.WHITE).normal_enabled, "on Low quality the normal maps are left off, as in the original")
	Settings.S.quality = "high"
	for k in ["nature/bark", "nature/cactus", "nature/crystal"]:
		if Art.tex(k + "_c") == null or Art.tex(k + "_n") == null: miss.append(k)
	for i in 6:
		if Art.tex("sky/cloud_%d" % i) == null: miss.append("cloud%d" % i)
	for k in ["sky/moon", "fx/flame", "deco/aldmoor", "deco/dungeon", "deco/board", "ui/panel", "ui/btn"]:
		if Art.tex(k) == null: miss.append(k)
	check(miss.is_empty(), "bark, cactus, crystal, clouds, moon, flames, banners and menu art load (%s)" % str(miss))
	# 34 weapon models
	var kinds := ["axe", "boomerang", "bow", "cannon", "chakram", "claw", "club", "crossbow", "crozier", "crystal", "dagger", "daxe", "flail", "great", "halberd", "hammer",
		"lance", "mace", "nunchaku", "orb", "pistol", "rifle", "saber", "scepter", "scythe", "shotgun", "sickle", "spear", "staff", "sword", "trident", "wand", "whip"]
	var bad: Array = []; var tris := 0
	for k in kinds:
		var D := Art.weapon_data(k)
		if D.is_empty() or D.I.size() % 3 != 0 or D.R.size() * 3 != D.P.size(): bad.append(k); continue
		var mx := 0
		for i in D.I: mx = maxi(mx, i)
		if mx >= D.R.size(): bad.append(k)
		tris += D.I.size() / 3
	check(bad.is_empty(), "every weapon model decodes cleanly (%d models, %d triangles) %s" % [kinds.size(), tris, str(bad)])
	var sw := DB.make_weapon(DB.WEAPONS.filter(func(x): return x.name == "Iron Sword")[0], 1)
	check(Art.weapon_kind(sw) == "sword", "an Iron Sword uses the sword model")
	check(Art.weapon_kind({"name": "Chipped Crossbow", "pat": "bow"}) == "crossbow" and Art.weapon_kind({"name": "Bent Staff", "pat": "bolt"}) == "staff", "crossbows and staves find theirs")
	check(Art.weapon_kind({"name": "Odd Thing", "pat": "boomerang"}) == "axe", "and the rest go by how they fire")
	var wm := Art.weapon_mesh(sw, "sword")
	check(wm != null and wm.get_surface_count() >= 1 and wm.surface_get_material(0) is ShaderMaterial, "a weapon model is built with the atlas material")
	var gk := ""
	for k in kinds:
		var D2 := Art.weapon_data(k)
		if 8 in Array(D2.R): gk = k; break
	var fire := {"name": "Test", "rar": 5, "elems": ["fire"]}
	var plain := {"name": "Test", "rar": 0, "elems": []}
	check(gk != "" and Art.weapon_mesh(fire, gk).get_surface_count() == 2 and Art.weapon_mesh(plain, gk).get_surface_count() == 1, "rare and elemental weapons light up their gems and runes (%s); plain ones don't" % gk)
	# icons
	var no_icon := DB.WEAPONS.filter(func(w): return Art.weapon_icon({"name": w.name}) == null)
	check(no_icon.is_empty(), "every one of the %d weapons has its picture (%d missing)" % [DB.WEAPONS.size(), no_icon.size()])
	var gear_miss: Array = []
	for b in DB.IT.ARMS.keys() + DB.IT.TRKS.keys():
		var cat := "arm" if DB.IT.ARMS.has(b) else "trk"
		if Art.gear_icon({"cat": cat, "bases": [b], "rar": 3}) == null: gear_miss.append(b)
	check(gear_miss.is_empty(), "armor and trinkets have their renders (%d missing: %s)" % [gear_miss.size(), str(gear_miss)])
	var gi := Art.gear_icon({"cat": "arm", "bases": ["plate"], "rar": 5})
	check(gi != null and str(gi.resource_path).contains("assets/icons/armour/"), "armour shows the art pack's icon")
	var shapes := ["blob", "bone", "coil", "feather", "flower", "gem", "horn", "ingot", "leaf", "log", "mote", "nugget", "pelt", "ring", "rock", "shard", "shell", "thorn"]
	check(shapes.all(func(s): return Art.mat_icon(s, Color.RED) != null), "all 18 material shapes")
	# a new game: the Depths, Aldmoor, the wild, people and hands
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(2)
	var town_real := 0
	for c in g.town.get_children():
		if c is MeshInstance3D and c.material_override is StandardMaterial3D and c.material_override.albedo_texture != null and (str(c.material_override.albedo_texture.resource_path).contains("art/surfaces") or str(c.material_override.albedo_texture.resource_path).contains("assets/textures/")): town_real += 1
	check(town_real >= 20, "Aldmoor is built from textured surfaces, the pack's or the original's (%d pieces)" % town_real)
	var keeper = g.town.stations[0].node
	var shaded := 0
	for mi in keeper.find_children("*", "MeshInstance3D", true, false):
		var mo = mi.material_override
		if mo is ShaderMaterial or (mo is StandardMaterial3D and mo.albedo_texture != null and str(mo.albedo_texture.resource_path).contains("assets/textures/")): shaded += 1
	# the art pack's people: body, clothes, hair and armour, each with the pack's textured character shader
	var packed := 0
	for mi in keeper.find_children("*", "MeshInstance3D", true, false):
		var mo = mi.material_override
		if mo is ShaderMaterial and mo.get_shader_parameter("albedo_a") is Texture2D and str(mo.get_shader_parameter("albedo_a").resource_path).contains("assets/textures/"): packed += 1
	check(keeper.model != null and packed >= 5 and shaded >= 7, "people wear textured cloth, leather and metal (%d parts, %d with pack textures)" % [shaded, packed])
	p_weapon(sw)
	await frames(2)
	check(g.vm_parts.has("real") and is_instance_valid(g.vm_parts.real) and g.vm_parts.real.name == "PackWeapon" and g.vm_parts.real.find_children("*", "MeshInstance3D", true, false).size() >= 3, "your sword is the art pack's model (built from its parts)")
	check(not g.vm_parts.W.sword.visible, "and the block sword steps aside")
	var bw := DB.make_weapon(DB.WEAPONS.filter(func(x): return x.pat == "bow" and x.name.to_lower().contains("bow"))[0], 1)
	p_weapon(bw)
	await frames(2)
	check(g.vm_parts.real.get_parent() == g.vm_parts.lh, "a bow is held in the left hand")
	var crafted := sw.duplicate(); crafted.name = "My Blade"; crafted.art = []; crafted.art.resize(256)
	p_weapon(crafted)
	await frames(2)
	check(not g.vm_parts.has("real") and g.vm_parts.W.sword.visible, "a crafted weapon keeps the shape you drew")
	g.leave_town(2)
	await frames(2)
	var mmi = null
	for c in g.dun.get_children():
		if c is MultiMeshInstance3D and c.multimesh == g.dun.wall_mm: mmi = c
	check(mmi != null and (str(mmi.material_override.albedo_texture.resource_path).contains("dwall") or str(mmi.material_override.albedo_texture.resource_path).contains("dungeon_wall")), "the Depths' walls are dungeon stone (the pack's dungeon_wall)")
	check(get_tree().get_nodes_in_group("flame").size() > 0, "torches burn with the original's flames")
	var fl = get_tree().get_nodes_in_group("flame")[0]
	g._flicker(); var f0: int = fl.frame
	g.time += 0.15; g._flicker()
	check(fl.frame != f0, "and they flicker through their 16 frames")
	g.enter_town(false); g.enter_wild()
	await frames(3)
	check((str(g.wild.mats.ground.albedo_texture.resource_path).contains("lawnd") or str(g.wild.mats.ground.albedo_texture.resource_path).contains("grass_ground")), "the wild's ground has the grass detail")
	var tm: Mesh = g.wild.pack_meshes.get("p|oak_mature|summer")
	check(tm != null and tm.get_surface_count() == 2 and tm.surface_get_material(0) is ShaderMaterial and tm.surface_get_material(0).shader == WorldArt.FOLIAGE
		and not tm.surface_get_material(0).get_shader_parameter("is_leaf") and tm.surface_get_material(1).get_shader_parameter("is_leaf")
		and tm.surface_get_material(1).get_shader_parameter("albedo_tex") is Texture2D and tm.surface_get_material(1).get_shader_parameter("albedo_tex").get_image().has_mipmaps(),
		"trees are the pack's oaks: bark trunks and leafy crowns that sway in the wind")
	var tf: Mesh = g.wild.pack_meshes.get("p|grass_tuft_a|summer")
	var nf := func(m: Material) -> float: return float(m.get_shader_parameter("near_fade")) if m.get_shader_parameter("near_fade") != null else 0.0
	check(nf.call(tm.surface_get_material(1)) > 1.0 and nf.call(tm.surface_get_material(0)) == 0.0 and (tf == null or nf.call(tf.surface_get_material(0)) == 0.0),
		"P2#6: a tree's leaves (not its trunk, nor the grass) thin out close to the camera")
	check(g.wild.tree_vars.size() == Wild.LANDK.size() and not g.wild.tree_vars[3].is_empty() and str(g.wild.tree_vars[3][0][0]).contains("pine"), "Frostreach grows the pack's pines (%s)" % [g.wild.tree_vars[3].map(func(v): return v[0])])
	check(g.sky.sky_mat.get_shader_parameter("has_moon"), "the moon is the original's painting")
	Settings.S.quality = q0
	print("ARTTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()


func p_weapon(w: Dictionary) -> void:
	g.player.weapons[g.player.cur] = w
	g.vm_key = ""
