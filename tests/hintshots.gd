extends Node
## Pictures in the real renderer: a tip for new players on the HUD (in the wild, by a foe) and menus in their
## default warm wood and gold (the deep-blue theme off): the bag, a shop, the settings page.
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --hintshots
var g
var out := ""


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(nm + ".png"))
	print("shot " + nm)


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://")
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	print("blueTheme ", Settings.val("blueTheme"))
	await frames(10)
	# a tip in the wild
	g.enter_wild()
	await frames(30)
	g.msgs = []
	var H: Hints = g.hints
	H.queue = []; H.cur = "attack"; H.t = 1.5
	var p = g.player
	var m: Dictionary = DB.MONS.filter(func(x): return x.body == "goblin" and x.el == "")[0]
	var e: Enemy = g.spawn(m, p.x - sin(p.yaw) * 6.0, p.z - cos(p.yaw) * 6.0)
	e.cd = 99.0
	await frames(20)
	H.cur = "attack"; H.t = 1.5
	await _shot("hint_attack")
	H.cur = "ride"; H.t = 1.5
	await frames(2)
	await _shot("hint_ride_two_lines")
	H.cur = ""
	# the bag
	g.inv.open()
	await frames(6)
	await _shot("menu_bag")
	g.inv.close()
	# the settings page
	g.settings_ui.open_settings()
	await frames(6)
	await _shot("menu_settings")
	g.settings_ui.close_settings()
	Saves.delete_slot(5)
	print("HINTSHOTS DONE")
	get_tree().quit()
