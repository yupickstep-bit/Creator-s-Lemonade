extends Node
## Pictures of Lefisha's Lounge with different bodies (sex, styles, shape sliders).
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver opengl3 --resolution 1280x800 -- --bodyshots
var g
var out := ""

func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	for i in 10: await get_tree().process_frame
	var L = g.lounge
	L.open()
	var sets := {
		"1_default_m": {},
		"2_default_f": {"sex": "f", "hstyle": "hair_long"},
		"3_big_m": {"beard": true, "bstyle": "beard_full", "shape": {"ht": 1.0, "wt": 0.7, "mus": 1.0, "sho": 1.0, "arm": 1.0, "leg": 1.0, "head": 0.4}},
		"4_small_f": {"sex": "f", "hstyle": "hair_ponytail", "shape": {"ht": 0.0, "wt": 0.1, "sho": 0.0, "arm": 0.0, "leg": 0.0, "head": 0.7, "fs": 1.0, "lips": 1.0}},
		"7_full_f": {"sex": "f", "hstyle": "hair_flowing", "shape": {"chest": 1.0, "butt": 1.0}},
		"8_flat_f": {"sex": "f", "hstyle": "hair_bun", "shape": {"chest": 0.0, "butt": 0.0}},
		"9_chest_m": {"shape": {"chest": 1.0, "butt": 1.0, "mus": 0.8}},
		"5_heavy_m": {"hstyle": "hair_wild", "shape": {"wt": 1.0, "fw": 1.0, "nose": 1.0, "sho": 0.7}},
		"6_strong_f": {"sex": "f", "hstyle": "hair_braid", "shape": {"ht": 0.8, "mus": 0.9, "sho": 0.8, "arm": 0.8, "leg": 0.7}},
	}
	for k in sets:
		L.look = {"skin": Chars.SKINS[3], "hair": Chars.HAIRS[1], "build": "average", "beard": false, "hairOn": true, "sex": "m", "hstyle": "hair_short", "bstyle": "beard_short", "shape": {}}
		for kk in sets[k]: L.look[kk] = sets[k][kk]
		for i in 40: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join("body_%s.png" % k))
		print("shot ", k)
	print("BODYSHOTS DONE")
	g.get_tree().quit()
