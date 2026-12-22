extends Node
## Batch 5 art: every item the game makes is drawn by the art pack's icon or model (scripts/items/item_art.gd,
## data/item_art.json), and the old art still shows when a file is missing.
## Run: -- --itemarttest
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
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(2)
	# icons: every loot weapon, wand, armour piece, trinket, gem and material has its pack icon
	var miss: Array = []
	for w in DB.WEAPONS:
		if ItemArt.icon(DB.make_weapon(w, 1)) == null: miss.append(w.name)
	check(miss.is_empty(), "every weapon (%d, wands and two-handers included) has a pack icon %s" % [DB.WEAPONS.size(), miss])
	miss = []
	for b in DB.IT.ARMS:
		if ItemArt.icon({"cat": "arm", "bases": [b], "rar": 1}) == null: miss.append(b)
	check(miss.is_empty(), "every armour piece and shield (%d) has a pack icon %s" % [DB.IT.ARMS.size(), miss])
	miss = []
	for b in DB.IT.TRKS:
		if ItemArt.icon({"cat": "trk", "bases": [b], "rar": 1}) == null: miss.append(b)
	check(miss.is_empty(), "every trinket and ring (%d) has a pack icon %s" % [DB.IT.TRKS.size(), miss])
	miss = []
	for sk in Wands.RGEM:
		if ItemArt.icon({"cat": "shd", "sk": sk, "rar": 1}) == null: miss.append(sk)
	print("  gems without a pack icon (old cut-stone picture): ", miss)
	check(miss.size() <= 3, "gemstones have pack icons (all but the gatherer gems)")
	miss = []
	for id in g.craft.MATI:
		if ItemArt.mat_icon(id) == null: miss.append(id)
	print("  materials without a pack icon: %d %s" % [miss.size(), miss.slice(0, 30)])
	check(miss.size() * 20 < g.craft.MATI.size(), "crafting materials have pack icons (%d of %d)" % [g.craft.MATI.size() - miss.size(), g.craft.MATI.size()])
	check(g.craft.icon_tex(g.craft.MATI["plains.ore.3"]) == ItemArt.mat_icon("plains.ore.3"), "the Pouch, the bench and the forge show the material's pack icon")
	var sw := DB.make_weapon(DB.weapon_by_name("Iron Sword"), 1)
	check(Art.weapon_icon(sw) == ItemArt.icon(sw) and str(Art.weapon_icon(sw).resource_path).contains("assets/icons/weapons/"), "the inventory draws a sword with its pack icon")
	check(Art.gear_icon({"cat": "arm", "bases": ["plate"], "rar": 3}).resource_path.contains("assets/icons/armour/"), "armour uses its pack icon")
	var gem := Wands.make_gem("ember", 2)
	check(str(Wands.gem_icon(gem).resource_path).contains("assets/icons/gems/"), "a ruby shows the pack's gem icon")
	check(Wands.gem_icon(Wands.make_gem("stonecall", 1)) is ImageTexture, "a gem with no pack icon keeps its old cut-stone picture")
	check(ItemArt.icon({"cat": "potion", "rar": 0}) != null, "potions have their pack icon")
	check(ItemArt.tool_icon("hatchet") != null and ItemArt.tool_icon("pick") != null, "the tool belt has pack icons")
	var crafted := sw.duplicate(); crafted.art = []; crafted.art.resize(256)
	check(ItemArt.icon(crafted) == null, "a weapon you drew yourself keeps your drawing")
	check(ItemArt.icon(DB.make_fist(1)) == null and ItemArt.model(DB.make_fist(1)) == null, "bare hands have no picture or model")
	# models: loot weapons, guns, wands, blades, shields
	var keys := {}
	for w in DB.WEAPONS:
		var it := DB.make_weapon(w, 1)
		var k := ItemArt.key_for(it)
		if not keys.has(k): keys[k] = it
	var built := 0; var none: Array = []; var white: Array = []; var dyed := 0; var iron_haft: Array = []
	for k in keys:
		var n := ItemArt.model(keys[k])
		if n == null: none.append(k); continue
		var u := _undyed(n); dyed += int(u[1])
		if u[0]: white.append(k)
		if str(keys[k].name) in ["Bent Staff", "Chipped Spear", "Crude Hatchet", "Rough Battleaxe"] and not _wears(n, "items/ash_wood"): iron_haft.append(keys[k].name)
		if str(keys[k].name) in ["Iron Sword", "Bent Longsword", "Crude Claymore"] and not _wears(n, "people/leather"): iron_haft.append(keys[k].name)
		built += 1; n.free()
	check(none.is_empty(), "every weapon builds its pack model (%d models) %s" % [built, none])
	check(dyed > 0 and white.is_empty(), "leather and linen on held weapons are dyed (%d models), not left near white: %s" % [dyed, white])
	check(iron_haft.is_empty(), "shafts are wood and grips are leather, not iron with a wooden cap: %s" % [iron_haft])
	check(TextureSet.material("res://assets/textures/people/leather", "medium").albedo_color == Color.WHITE, "the leather the townsfolk and houses share is left alone")
	var gun := ItemArt.model(DB.make_weapon(DB.weapon_by_name("Worn Pistol"), 1))
	check(gun != null and not (gun.get_meta("rune_materials", []) as Array).is_empty(), "a rune pistol has its own rune materials (for fire_pulse)")
	if gun: gun.free()
	var forged := {"cat": "atk", "name": "Ore Arming Sword", "pat": "slash", "rar": 2, "elems": ["fire"], "forged": {"bp": "arming", "mats": {"plains.ore.3": 3, "plains.hide.0": 1}}}
	check(ItemArt.key_for(forged) == "forge:arming" and ItemArt.model(forged) != null, "a forged weapon is drawn from its blueprint's parts")
	var bl: Dictionary = g.blades.make("d0") if g.get("blades") != null else {}
	if not bl.is_empty(): check(ItemArt.key_for(bl) == "anelse:d0" and ItemArt.icon(bl) != null, "an Anelse Blade has its own icon and model")
	# old saves: an item without any of the new keys still draws
	check(ItemArt.icon({"cat": "atk", "name": "Some Old Blade", "pat": "slash", "rar": 3}) != null, "an unknown old weapon falls back to its kind's pack art")
	check(ItemArt.key_icon("weapon:nope") == null, "a missing icon gives null (the old picture draws), never a crash")
	# in the hands
	p_weapon(sw); await frames(2)
	check(g.vm_parts.has("real") and is_instance_valid(g.vm_parts.real) and g.vm_parts.real.name == "PackWeapon", "your sword in first person is the pack model")
	var bw := DB.make_weapon(DB.weapon_by_name("Hunting Bow") if DB.WEAPONS.any(func(x): return x.name == "Hunting Bow") else DB.WEAPONS.filter(func(x): return x.pat == "bow" and str(x.name).to_lower().contains("bow") and not str(x.name).to_lower().contains("cross"))[0], 1)
	p_weapon(bw); await frames(2)
	check(g.vm_parts.real.get_parent() == g.vm_parts.lh, "a bow is held in the left hand")
	p_weapon(DB.make_weapon(DB.weapon_by_name("Worn Pistol"), 1)); await frames(2)
	check(g.vm_parts.real.get_parent() == g.vm_parts.rh, "a rune pistol is held in the right hand")
	# the lamp you carry is a hand's width from what you hold: it bleached every blade and stock till they left its light
	p_weapon(sw); await frames(2)
	var lit: Array = []
	for vi in g.view_model.find_children("*", "GeometryInstance3D", true, false):
		if (vi as GeometryInstance3D).layers & 0xFFFFF & ~FPArms.LAYER: lit.append(str(vi.name))
	check(lit.is_empty(), "nothing in your hands is lit by the lamp you carry %s" % [lit])
	# loot on the floor
	g.add_pickup("item", g.player.x + 3, g.player.z, {"it": sw})
	var pk: Dictionary = g.pickups.back()
	check(pk.node.find_child("PackDrop", true, false) != null, "dropped loot shows the pack model")
	Saves.delete_slot(5)
	print("ITEMARTTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()


## whether the texture set covers most of one of the parts this is built from
func _wears(n: Node, set_path: String) -> bool:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		var most := 0.0; var on := ""
		for i in mi.mesh.get_surface_count():
			var A: Array = mi.mesh.surface_get_arrays(i); var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var I: PackedInt32Array = A[Mesh.ARRAY_INDEX]; var area := 0.0
			for t in range(0, I.size(), 3): area += (V[I[t + 1]] - V[I[t]]).cross(V[I[t + 2]] - V[I[t]]).length()
			var m = mi.get_active_material(i)
			if area > most: most = area; on = str(m.albedo_texture.resource_path) if m is StandardMaterial3D and m.albedo_texture != null else ""
		if on.contains(set_path): return true
	return false


## [some leather or linen here still has the near-white of its texture, there is leather or linen here]
func _undyed(n: Node) -> Array:
	var out := [false, false]
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		for i in mi.mesh.get_surface_count():
			var m = mi.get_active_material(i)
			if not (m is StandardMaterial3D) or m.albedo_texture == null: continue
			var p := str(m.albedo_texture.resource_path)
			if not (p.contains("people/leather/") or p.contains("people/linen/")): continue
			out[1] = true
			if m.albedo_color == Color.WHITE: out[0] = true
	return out


func p_weapon(w: Dictionary) -> void:
	g.player.weapons[g.player.cur] = w
	g.vm_key = ""
