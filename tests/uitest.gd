extends Node
## Part 52: the deep-blue theme and your own art.
## Run: -- --uitest
var g
var fails = 0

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
	g.talk_ui.no_intros = true
	await frames(3)
	# the deep-blue theme
	check(Settings.val("blueTheme") == false, "the deep-blue theme is off by default (owner: warm wood and gold)")
	Settings.S.blueTheme = true; Settings.apply(g)
	check(g.hud.material == UiTheme.mat and g.stations.material == UiTheme.mat and g.inv.material == UiTheme.mat, "on the HUD and every menu")
	check(int(UiTheme.mat.get_shader_parameter("nprot")) >= 20, "rarity, element and skill colours are kept")
	Settings.S.blueTheme = false; Settings.apply(g)
	check(UiTheme.mat.get_shader_parameter("on") == false, "the classic colours, from the settings")
	# your own art
	var im := Image.create(40, 40, false, Image.FORMAT_RGBA8); im.fill(Color("#ff00ff"))
	im.save_png("user://tmp_art.png")
	var msg := YourArt.put("tex:wall", ProjectSettings.globalize_path("user://tmp_art.png"))
	var t = Art.tex("surfaces/dwall_c")
	check(msg.begins_with("Your picture") and t is ImageTexture and t.get_image().get_pixel(5, 5).is_equal_approx(Color("#ff00ff")), "your picture for the Depths' walls")
	check(Art.tex("surfaces/dwall_n") == null, "without the old bumps")
	YourArt.put("body:slime", ProjectSettings.globalize_path("user://tmp_art.png"))
	var m: Dictionary = DB.MONS.filter(func(x): return x.body == "slime")[0]
	check(Tex.monster_image(m).get_width() == 40, "your picture for every slime")
	YourArt.put("w:slash", ProjectSettings.globalize_path("user://tmp_art.png"))
	var sw: Dictionary = DB.make_weapon(DB.WEAPONS.filter(func(w): return w.pat == "slash")[0], 1, 1)
	check(Art.weapon_icon(sw) is ImageTexture and Art.weapon_icon(sw).get_width() == 40, "and for swords in your pack")
	g.final.open("art"); await frames(2)
	check(g.stations.visible and g.final.page == "art", "the Your art page")
	g.stations.close()
	for k in ["tex:wall", "body:slime", "w:slash"]: YourArt.clear(k)
	check(not YourArt.has("tex:wall") and Art.tex("surfaces/dwall_c") != null and Tex.monster_image(m).get_width() != 40, "clear: the game's own pictures again")
	DirAccess.remove_absolute("user://tmp_art.png")
	Saves.delete_slot(5)
	print("UITEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
