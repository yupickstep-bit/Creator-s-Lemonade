extends Node
## Contact sheets of the monsters' fighting clips (FolkClips "fight"), seen by the player: eye 1.30 m high, 2.4 m in front
## (further from a giant). One sheet a body: a row for each attack with guard, raise, hit, follow-through and recovery; one of
## the stances, steps and reactions; and "raises": every attack's drawn-back pose as a dark shape, to see that no two are alike.
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver opengl3 --resolution 1280x800 -- --fightclipshots
## FC_BODIES=knight,goblin:shaman,tyrant (as data.gd names them, with a goblin's kind), FC_CLIPS=<parts of names>, FC_SHEETS=attacks,rest,raises,
## FC_VIEW=front|side|3q|back, FC_TILE=230x290, FC_SHIELD=1 (guard_shield as the first pose), FC_EMPTY=1 (nothing in the hand)
var g
var out := ""
const N := 6                 # tiles drawn at once
const REST := ["guard", "guard_shield", "guard_big", "step_f", "step_b", "step_l", "step_r", "stalk", "stagger", "flinch_l", "flinch_r", "roar", "notice", "look", "taunt", "phase"]
var tiles: Array = []
var sz := Vector2i(230, 290)
var view := "front"


func _ready() -> void:
	g = get_parent()
	out = _env("SHOTS_DIR", ProjectSettings.globalize_path("user://shots"))
	DirAccess.make_dir_recursive_absolute(out)
	var t := _env("FC_TILE", "230x290").split("x"); sz = Vector2i(int(t[0]), int(t[1]))
	view = _env("FC_VIEW", "front")
	await get_tree().process_frame
	get_viewport().disable_3d = true
	var D: Dictionary = FolkClips.fight_data().clips
	var only := _env("FC_CLIPS", "").split(",", false); var sheets := _env("FC_SHEETS", "attacks,rest,raises").split(",")
	var ok := func(n: String) -> bool: return only.is_empty() or Array(only).any(func(o): return o in n)
	var blows := D.keys().filter(func(n): return D[n].has("raise") and ok.call(n))
	for b in _env("FC_BODIES", "knight,goblin,tyrant,golem").split(","):
		_tiles(b)
		if "attacks" in sheets:
			var L: Array = []
			for n in blows:
				var c: Dictionary = D[n]
				L.append_array([["guard_shield" if _env("FC_SHIELD", "") != "" else "guard", 0.0, n], [n, c.raise, "raise"], [n, c.hit, "hit"], [n, c.hit + 0.18, "follow"], [n, c.open, "open"], [n, lerpf(c.open, c.len, 0.6), "recovery"]])
			await _sheet("fight_%s_attacks" % b, L, 6)
		if "rest" in sheets:
			var L2: Array = []
			for n in REST.filter(ok):
				for k in 6: L2.append([n, D[n].len * k / (6.0 if D[n].loop else 5.0), n if k == 0 else "%.2f" % (D[n].len * k / (6.0 if D[n].loop else 5.0))])
			await _sheet("fight_%s_rest" % b, L2, 6)
		if "raises" in sheets:
			_shapes()
			await _sheet("fight_%s_raises" % b, blows.map(func(n): return [n, D[n].raise, n]), 8)
	print("FIGHTCLIPSHOTS DONE ", out)
	get_tree().quit()


func _env(k: String, dflt: String) -> String:
	var v := OS.get_environment(k); return v if v != "" else dflt


## N little worlds, each with the same monster on a floor of half-metre squares, by torchlight
func _tiles(b: String) -> void:
	for t in tiles: t.vp.queue_free()
	tiles.clear()
	var m: Dictionary = {}; var kind := b.get_slice(":", 1) if ":" in b else ("sword" if b == "goblin" else ""); b = b.get_slice(":", 0)
	for q in DB.MONS: if q.body == b: m = q; break
	if m.is_empty(): m = {"body": b, "s": 1.0, "c": "#b23a48", "el": "", "elder": false}
	var grid := Image.create(64, 64, true, Image.FORMAT_RGB8); grid.fill(Color(0.20, 0.19, 0.18))
	for i in 64: grid.set_pixel(i, 0, Color(0.45, 0.42, 0.38)); grid.set_pixel(0, i, Color(0.45, 0.42, 0.38))
	grid.generate_mipmaps()
	for i in N:
		var vp := SubViewport.new(); vp.size = sz; vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.msaa_3d = Viewport.MSAA_4X
		add_child(vp)
		var env := WorldEnvironment.new(); env.environment = Environment.new(); var E: Environment = env.environment
		E.background_mode = Environment.BG_COLOR; E.background_color = Color(0.055, 0.05, 0.06)
		E.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; E.ambient_light_color = Color(0.45, 0.50, 0.65); E.ambient_light_energy = 0.55
		vp.add_child(env)
		var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(12, 12); fl.mesh = pm
		var fm := StandardMaterial3D.new(); fm.albedo_texture = ImageTexture.create_from_image(grid); fm.uv1_scale = Vector3(24, 24, 1); fm.roughness = 1.0; fl.material_override = fm; vp.add_child(fl)
		var at := Node3D.new(); at.position.y = float(m.s) * 0.5; vp.add_child(at)
		var L := EnemyLook.make(m); if L == null: print("  no model for ", b); return
		at.add_child(L); L.set_process(false)
		for c in L.get_children(): if c.get_script() == EnemyLook.LOD_SCRIPT: c.set_process(false)   # it plays the clips on: here time stands still
		if _env("FC_EMPTY", "") == "": MonsterGear.hold(L.model, b, kind, L.box_h)
		var h: float = float(m.s) * (1.0 if L.C.get("rig", "") != "people" else 0.95)
		var d := 2.4 + maxf(0.0, h - 1.0) * 1.3
		var cam := Camera3D.new(); vp.add_child(cam); cam.fov = rad_to_deg(2.0 * atan(h * 0.82 / d)); cam.near = 0.05
		var a: float = {"front": 0.0, "3q": 0.7, "side": PI / 2.0, "back": PI}.get(view, 0.0)
		cam.look_at_from_position(Vector3(sin(a) * d, 1.30, cos(a) * d), Vector3(0, h * 0.55, 0))
		for q in [[Vector3(-1.5, 2.1, 1.9), Color(1.0, 0.72, 0.42), 2.4], [Vector3(1.9, 1.7, -1.7), Color(0.5, 0.62, 1.0), 1.6]]:
			var lt := OmniLight3D.new(); lt.position = (q[0] as Vector3) * maxf(1.0, h); lt.light_color = q[1]; lt.light_energy = q[2] * maxf(1.0, h * 0.8); lt.omni_range = 9.0 * maxf(1.0, h); lt.shadow_enabled = q[2] > 2.0; vp.add_child(lt)
		var tx := Label.new(); tx.position = Vector2(5, 2); tx.add_theme_font_size_override("font_size", 15); tx.add_theme_color_override("font_color", Color(1, 0.88, 0.55)); vp.add_child(tx)
		L.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		tiles.append({"vp": vp, "L": L, "tx": tx, "env": E, "fl": fl})


## dark shapes on grey
func _shapes() -> void:
	var dark := StandardMaterial3D.new(); dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; dark.albedo_color = Color(0.03, 0.03, 0.035); dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	for t in tiles:
		t.fl.visible = false; (t.env as Environment).background_color = Color(0.36, 0.35, 0.34); (t.tx as Label).add_theme_color_override("font_color", Color.BLACK)
		for mi in t.L.find_children("*", "GeometryInstance3D", true, false): (mi as GeometryInstance3D).material_override = dark; (mi as GeometryInstance3D).transparency = 0.0


## cells = [[clip, second, words]]: one picture of them all, `cols` a row
func _sheet(name: String, cells: Array, cols: int) -> void:
	var im := Image.create(cols * (sz.x + 3), int(ceil(cells.size() / float(cols))) * (sz.y + 3), false, Image.FORMAT_RGB8)
	for i in range(0, cells.size(), N):
		var L: Array = cells.slice(i, i + N)
		for k in L.size():
			var an: AnimationPlayer = tiles[k].L.anim; an.play("fight/" + L[k][0], 0.0); an.seek(minf(L[k][1], an.current_animation_length - 0.001), true)
			tiles[k].tx.text = L[k][2]
		for f in 3: await RenderingServer.frame_post_draw
		for k in L.size():
			var p: Image = tiles[k].vp.get_texture().get_image(); p.convert(Image.FORMAT_RGB8)
			var c := i + k; im.blit_rect(p, Rect2i(Vector2i.ZERO, sz), Vector2i((c % cols) * (sz.x + 3), (c / cols) * (sz.y + 3)))
	im.save_png(out.path_join(name.replace(":", "_") + ".png")); print("  wrote ", name)
