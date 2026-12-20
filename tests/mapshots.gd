extends Node
## Pictures of the world map as a dark atlas (task #50) and the HUD minimap, to judge by eye. Needs a real display:
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver opengl3 --resolution 1280x800 -- --mapshots
## Writes map_far, map_mid, map_near, map_fog, map_break, mini_wild, mini_dungeon and the atlas picture itself.
var g
var out := ""

func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	await _wait(10)
	g.enter_wild()
	await _wait(20)
	var p = g.player
	p.x = g.wild.gate.x - 40.0; p.z = g.wild.gate.y
	var WM = g.worldmap
	WM.prepare()
	for i in 6000:
		if WM.ready_map() and WM.ready_atlas() != null: break
		await get_tree().process_frame
	if WM.atlas_img: WM.atlas_img.save_png(out.path_join("atlas_full.png"))
	var none := {"red": false, "double": false, "mismatch": false}
	var Q1: Dictionary = g.gates.debug_spawn("C", "bone_ossuary", none)
	Q1.x = p.x + 30.0; Q1.z = p.z - 20.0
	var Q2: Dictionary = g.gates.debug_spawn("B", "bone_ossuary", none)
	Q2.x = p.x - 60.0; Q2.z = p.z + 30.0
	g.gates.break_gate(Q2)
	g.world2.wp.append({"x": roundi(p.x + 80), "z": roundi(p.z - 40)})
	g.quests.gd().q.append({"id": "mapshot", "t": "bounty", "nm": "Grim Test", "x": p.x + 120.0, "z": p.z + 40.0, "n": 1, "have": 0, "bk": "plains"})
	var H: Dictionary = Realms.homes[0]
	if not g.prog.has("homes"): g.prog.homes = {}
	g.prog.homes[H.id] = true
	# the whole map, the fog lifted
	for k in g.world2.fog.size(): g.world2.fog[k] = 1
	g.world2.fog_dirty = true
	WM.open()
	WM.zoom = 0.065; WM.ctr = Vector2(6300, 6300)
	await _wait(6); await _shot("map_far")
	if OS.get_environment("MAPSHOTS_QUICK") != "": get_tree().quit(); return
	WM.zoom = 0.18; WM.ctr = Vector2(p.x, p.z)
	await _wait(4); await _shot("map_mid")
	WM.zoom = 0.6; WM.ctr = Vector2(p.x, p.z)
	await _wait(4); await _shot("map_near")
	WM.zoom = 0.5; WM.ctr = Vector2(Q2.x, Q2.z)
	await _wait(4); await _shot("map_break")
	# the fog of war back on: only a ring round Aldmoor seen
	for k in g.world2.fog.size(): g.world2.fog[k] = 0
	var n: int = g.world2.fog_n
	for j in n:
		for i in n:
			if Vector2(i * World2.FOG_C - Wild.WC, j * World2.FOG_C - Wild.WC).length() < 1400.0: g.world2.fog[j * n + i] = 1
	g.world2.fog_dirty = true
	WM.zoom = 0.1; WM.ctr = Vector2(Wild.WC, Wild.WC)
	await _wait(4); await _shot("map_fog")
	WM.close()
	await _wait(6)
	Settings.S["minimap"] = true
	await _wait(10); await _shot("mini_wild")
	Q1.x = p.x + 6.0; Q1.z = p.z
	GateUI.marker("", false)
	g.gates.enter(Q1)
	await _wait(30)
	await _shot("mini_dungeon")
	print("MAPSHOTS DONE")
	get_tree().quit()


func _wait(n: int) -> void:
	for i in n:
		if g.player: g.player.hp = g.player.max_hp
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot " + name)
