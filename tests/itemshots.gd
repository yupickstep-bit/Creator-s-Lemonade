extends Node
## Screenshots of the art pack's items (Batch 5): weapons in your hands, loot on the floor, the inventory.
## Needs a real display (not --headless):
##   xvfb-run -a -s "-screen 0 960x600x24" godot --path . --rendering-driver opengl3 --resolution 960x600 -- --itemshots
## Images go to the folder in SHOTS_DIR (default user://shots); SHOTS_QUALITY picks the quality setting,
## SHOTS_FLOOR a floor of the Depths to stand on.
var g
var out := ""

const HELD := ["Iron Sword", "Worn Pistol", "Rusty Longbow", "Chipped Spear", "Bent Staff", "Willow Wand", "Bent Warhammer", "Greatsword", "Chipped Crossbow"]

func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	var q := OS.get_environment("SHOTS_QUALITY")
	if q != "":
		Settings.S["quality"] = q; Settings.apply(g)
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	await _wait(10)
	var p = g.player
	if OS.get_environment("SHOTS_FLOOR") != "":   # by torchlight in the Depths instead of the plaza
		g.floor_n = int(OS.get_environment("SHOTS_FLOOR")); g.start_floor()
		await _wait(20)
	var n := 0
	for nm in HELD:
		var ws: Array = DB.WEAPONS.filter(func(w): return w.name == nm)
		if ws.is_empty(): ws = DB.WEAPONS.filter(func(w): return str(w.name).contains(nm.split(" ")[1]))
		if ws.is_empty(): continue
		p.weapons[p.cur] = DB.make_weapon(ws[0], 1, 3)
		g.vm_key = ""
		await _wait(6)
		_shot("held_%d_%s" % [n, str(ws[0].name).replace(" ", "_")]); n += 1
	# a sword and a worn shield
	var sh := DB.make_gear("arm", 3, 1, "kiteshield")
	p.wear(sh)
	p.weapons[p.cur] = DB.make_weapon(DB.weapon_by_name("Iron Sword"), 1, 2)
	g.vm_key = ""
	await _wait(6)
	_shot("held_shield")
	# loot on the floor in front of you
	var loot := [DB.make_weapon(DB.weapon_by_name("Iron Sword"), 1), DB.make_gear("arm", 2, 1, "plate"), DB.make_gear("trk", 3, 1, "amulet"),
		Wands.make_gem("ember", 2), DB.make_weapon(DB.weapon_by_name("Worn Pistol"), 1)]
	var f: Vector3 = -p.cam.global_transform.basis.z
	for i in loot.size():
		var s: float = (i - 2) * 0.55
		g.add_pickup("item", p.x + f.x * 2.2 + f.z * s, p.z + f.z * 2.2 - f.x * s, {"it": loot[i], "fresh": true})
	await _wait(8)
	_shot("loot_floor")
	# the inventory with several things in it
	for it in loot: p.bag.append(it)
	for k in ["Bent Staff", "Willow Wand", "Rusty Longbow"]:
		if DB.WEAPONS.any(func(w): return w.name == k): p.bag.append(DB.make_weapon(DB.weapon_by_name(k), 1, 4))
	p.bag.append(DB.make_gear("trk", 4, 1, "ironband")); p.bag.append(DB.make_gear("arm", 5, 1, "kshield"))
	p.bag.append({"cat": "potion", "name": "Healing Potion", "rar": 0})
	p.mats = {"plains.ore.3": 5, "plains.wood.1": 3, "plains.hide.0": 2, "arcana.wcore.2": 1}
	g.inv.open()
	await _wait(8)
	_shot("inventory")
	g.inv.close()
	Saves.delete_slot(4)
	print("SHOTS DONE ", out)
	get_tree().quit()


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
