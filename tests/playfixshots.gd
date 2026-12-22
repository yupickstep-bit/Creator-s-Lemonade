extends Node
## Pictures in the real renderer for the play-through fixes (HUD, pages, pets): a crowded moment in the wild (three
## lines in the middle at most, the side feed, the tracker with a lead, a tip, effect badges over the level line),
## the Chronicle's tabs and title, the Storylines page with a rumour, the Gilded Lemon (its icons, the missions page),
## a road town's shop, the world map for a new player, a ruler's page, and a wolf you can see ahead of you.
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --playfixshots
var g
var out := ""


func frames(n: int) -> void:
	for i in n:
		if g.player: g.player.hp = g.player.max_hp
		await get_tree().process_frame


func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(nm + ".png"))
	print("shot " + nm)


func page(mode: String, nm: String) -> void:
	g.stations.open(mode); await frames(4)
	await _shot(nm)
	g.stations.close()


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://")
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(10)
	var p = g.player
	p.coins = 50000
	# a crowded moment out of the West Gate: a rumour (a lead), notices, danger, a tip and effects
	g.enter_wild()
	await frames(30)
	p.yaw += 0.5   # past the signpost by the gate
	Skills.sk(g).L = 6; Skills.sk(g).pts = 2
	g.story.S().s["ruler"] = {"st": 1, "i": 0, "q": 0}
	g.msgs = []
	g.say("A rumour: " + g.story.rumour("ruler") + " (Quest tracker: Lead)", Color("#e8d8b0"))
	g.say("Coach post found: Aldmoor. Coaches from here reach every post you have visited.", Color("#ffd27a"))
	g.say("Danger 4: the creatures ahead are stronger than you.", Color("#ff9a7a"))
	g.say("Webbed!", Color("#e8e2cf")); g.say("Webbed!", Color("#e8e2cf"))
	g.say("Journal: Lands — The Grassy Plains", Color("#e8d8a0"), true)
	g.say("The Chronicle: You came up the stair of the Stair-Keep alone, and stood in the great hall of Castle Aldmoor. (L)", Color("#e8d8b0"), true)
	g.say("Achievement unlocked: First Blood — Slay your first monster", Color("#ffe040"), true)
	g.say("New creature: Cave Rat (#1)", Color("#c9e4a0"))
	p.burn = 3.0; p.pT = 4.0
	g.hints.queue = []; g.hints.cur = "map"; g.hints.t = 1.5
	await frames(6)
	g.hints.cur = "map"; g.hints.t = 1.5
	await _shot("hud_crowd")
	g.hints.cur = ""; p.burn = 0.0; p.pT = 0.0
	# a wolf at your side: ahead and to the right, where you can see it
	g.prog.pet = {"kind": "wolf", "lvl": 3, "xp": 0}
	g.msgs = []
	for i in 40: await frames(1)
	await _shot("pet_wolf_ahead")
	g.prog.erase("pet")
	# the world map for a new player: the ground you know, the key clear of the names
	g.worldmap.open(); await frames(20)
	await _shot("map_new_player")
	g.worldmap.close()
	g.enter_town(false); await frames(10)
	# pages
	g.vast.bk = "forge"; g.vast.bp = 0
	await page("vbook", "page_chronicle_forge")
	g.story.sel = "ruler"
	await page("storylines", "page_storylines_rumour")
	g.lemon.S().bag = {"sunburst": 1}
	await page("lemon", "page_lemon")
	for id in ["millbrook", "icemere", "fernwick"]: g.lemon.S().m[id] = {"st": "on", "have": 0, "step": 0, "day": 0}
	g.stations.open("lemon_info"); await frames(2); g.lemon.tab = "miss"; await frames(4)
	await _shot("page_lemon_missions")
	g.stations.close()
	g.stations.tshop = {"sk": "alch", "bk": "plains", "k": str(Realms.K.keys()[0]), "id": "shots_alch", "name": "Alchemist of Millbrook"}
	await page("tshop", "page_tshop")
	g.stock = g.stations.make_stock()
	await page("shop", "page_shop")
	g.book.open("guild"); g.book.tab = "guild"; await frames(4)
	await _shot("page_guild")
	g.book.close()
	g.realm_ui.open(str(Realms.K.keys()[1] if Realms.K.size() > 1 else Realms.K.keys()[0])); await frames(4)
	await _shot("page_ruler")
	g.realm_ui.visible = false; g.realm_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Saves.delete_slot(5)
	print("PLAYFIXSHOTS DONE")
	get_tree().quit()
