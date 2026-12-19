extends Node
## Screenshots of the open world's art (trees, land ground, water, sky, night, rain, snow), like tests/shots.gd:
##   SHOTS_DIR=/tmp/shots SHOTS_QUALITY=high xvfb-run -a -s "-screen 0 960x600x24" godot --path . --rendering-driver opengl3 --resolution 960x600 -- --worldshots
## SHOTS_ONLY=forest,night picks some of them.
var g
var out := ""

const SPOTS := [
	# name, land centre, what to look for, time of day, weather
	["forest", Vector2(1100, 3200), "trees", 0.18, "clear"],
	["plains_water", Vector2(3150, 3150), "water", 0.2, "clear"],
	["frost", Vector2(3200, 1100), "trees", 0.22, "snow"],
	["desert", Vector2(5300, 3200), "trees", 0.25, "clear"],
	["hell", Vector2(3200, 5300), "trees", 0.3, "ash"],
	["divine", Vector2(5300, 1100), "trees", 0.2, "clear"],
	["night", Vector2(3150, 3150), "trees", 0.72, "clear"],
	["rain", Vector2(1100, 3200), "path", 0.15, "rain"],
	["dusk", Vector2(3150, 3150), "path", 0.47, "clear"],
]


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://worldshots")
	DirAccess.make_dir_recursive_absolute(out)
	var q := OS.get_environment("SHOTS_QUALITY")
	if q != "":
		Settings.S["quality"] = q; Settings.apply(g)
	var only := OS.get_environment("SHOTS_ONLY").split(",", false)
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	await _wait(8)
	if OS.get_environment("SHOTS_NOHUD") != "" and g.hud: g.hud.visible = false
	if g.world2: g.world2.no_wx = true
	for S in SPOTS:
		if not only.is_empty() and not S[0] in only: continue
		var at := _find(S[1], S[2])
		g.enter_wild(at[0])
		g.player.yaw = at[1]; g.player.pitch = -0.05
		g.sky.tod = S[3]; g.sky.weather = S[4]; g.sky.wx_k = 1.0 if S[4] != "clear" else 0.0; g.sky.wx_t = 999.0
		await _wait(40)
		_shot(S[0])
		print("  at ", at[0], " land ", Wild.land_at(at[0].x, at[0].y))
	Saves.delete_slot(4)
	print("WORLDSHOTS DONE ", out)
	get_tree().quit()


## a walkable tile near c with the most of `what` in front of it, and which way to face
func _find(c: Vector2, what: String) -> Array:
	var W: Wild = g.wild
	var want: int = {"trees": Wild.T_TREE, "water": Wild.T_WATER, "path": Wild.T_PATH}[what]
	var best := [c, 0.0]; var bn := -1
	for j in range(-120, 121, 8):
		for i in range(-120, 121, 8):
			var x := int(c.x) + i; var z := int(c.y) + j
			if W.tile(x, z) != Wild.T_GRASS: continue
			for dir in 4:
				var a := dir * PI / 2.0
				var f := Vector2(-sin(a), -cos(a))
				var n := 0
				for d in range(3, 16, 2):
					for s in [-3, 0, 3]:
						var px := x + int(f.x * d - f.y * s); var pz := z + int(f.y * d + f.x * s)
						if W.tile(px, pz) == want: n += 1
				if n > bn: bn = n; best = [Vector2(x + 0.5, z + 0.5), a]
	return best


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
