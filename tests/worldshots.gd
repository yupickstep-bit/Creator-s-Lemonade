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
	["lake_bridge", Vector2(3080, 3216), "water", 0.25, "clear"],   # a road bridge over a lake (task 49)
	["lake_west", Vector2(2440, 2610), "water", 0.25, "clear"],     # sloped banks and the wet band
	["sea_coast", Vector2(600, 7400), "coast", 0.22, "clear"],      # the sea's shore and its swells (from the open sea toward land)
	["lake_low", Vector2(2440, 2610), "wade", 0.3, "clear"],        # standing in the shallows, looking down: clear water, caustics, foam
	["lake_shore", Vector2(3150, 3150), "shore", 0.26, "clear"],    # at the waterline on the bank: foam, the wet band, the bed going down
	["sea_swim", Vector2(700, 7300), "sea", 0.24, "clear"],         # swimming out at sea: the swell
	["reach_fight", Vector2(3150, 3150), "fight", 0.3, "clear"],   # a foe just ahead: the faint reach arc on the ground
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
		var at := [S[1], 0.0] if S[2] == "sea" else _find(_coast(S[1]) if S[2] == "coast" else S[1], "water" if S[2] in ["coast", "wade", "shore"] else ("path" if S[2] == "fight" else S[2]))
		if S[2] == "wade": at = _wade(at)
		if S[2] == "shore": at = _wade(at, true)
		g.enter_wild(at[0])
		g.player.yaw = at[1]; g.player.pitch = -0.38 if S[2] == "wade" else -0.5 if S[2] in ["shore", "fight"] else (-0.14 if S[2] in ["water", "coast"] else -0.05)
		g.sky.tod = S[3]; g.sky.weather = S[4]; g.sky.wx_k = 1.0 if S[4] != "clear" else 0.0; g.sky.wx_t = 999.0
		if S[2] == "fight":   # a foe held still 4 m ahead, awake and angry
			g.player.max_hp = 1e9; g.player.hp = 1e9
			var ms: Array = DB.MONS.filter(func(m): return not m.get("boss", false) and m.body == "goblin")
			var fm: Dictionary = ms[0] if not ms.is_empty() else DB.MONS[0]
			var fe = g.spawn(fm, at[0].x - sin(at[1]) * 4.0, at[0].y - cos(at[1]) * 4.0); fe.aggro = true; fe.hp = 1e7; fe.max_hp = 1e7; fe.frzT = 999.0
		await _wait(40)
		if S[2] == "sea": g.player.pitch = -0.08; await _wait(20)
		_shot(S[0])
		if S[2] == "fight": print("  reach arc shown: %s (%.2f), %d points" % [g.final.arc != null and g.final.arc.visible, g.final.arc_a, g.final.arc_line.size()])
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


## walk from the open sea toward the middle of the world until the first land
func _coast(from: Vector2) -> Vector2:
	var W: Wild = g.wild
	var d := (Vector2(Wild.WC, Wild.WC) - from).normalized()
	var p := from
	for i in 2000:
		p += d * 2.0
		if W.tile(int(p.x), int(p.y)) == Wild.T_GRASS: return p
	return from


## from a lake-side spot, step into the water until it's knee-deep
## (bank: stop a step before the water instead)
func _wade(at: Array, bank := false) -> Array:
	var W: Wild = g.wild
	var f := Vector2(-sin(at[1]), -cos(at[1]))
	var p: Vector2 = at[0]
	for i in 40:
		p += f * 0.5
		W.get_data(int(p.x) / Wild.CH, int(p.y) / Wild.CH)
		if bank and W.in_water(p.x + f.x * 1.5, p.y + f.y * 1.5): return [p, at[1]]
		if not bank and W.in_water(p.x, p.y) and W.water_depth(p.x, p.y) > 0.2: return [p, at[1]]
	return at


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
