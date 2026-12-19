extends Node
## Pictures of ranked gates in the wild (scripts/gates.gd), for checking how the portals look: one of each rank in a row,
## a red gate, and a close-up with its page open. Needs a real display (not --headless):
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 960x600x24" godot --path . --rendering-driver opengl3 -- --gateshots
var g
var out := ""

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
	g.enter_wild()
	await _wait(10)
	var p = g.player
	p.x = g.wild.gate.x - 40.0; p.z = g.wild.gate.y
	var none := {"red": false, "double": false, "mismatch": false}
	var at := Vector2(p.x, p.z)
	# a row of ranks, E to S, in front of you
	var ranks := ["E", "D", "C", "B", "A", "S"]
	var themes := ["drowned_crypt", "rootwarren", "ember_foundry", "rimefrost_hollow", "bone_ossuary", "riftbreach"]
	for i in ranks.size():
		g.gates.make_gate(at.x - 14.0, at.y - 15.0 + i * 6.0, ranks[i], themes[i], none)
	var red := {"red": true, "double": false, "mismatch": false}
	g.gates.make_gate(at.x + 12.0, at.y, "B", "ember_foundry", red)
	if g.hud: g.hud.visible = false
	p.yaw = PI / 2.0   # facing -x: the row
	await _wait(40)
	await _shot("gate_row")
	p.yaw = -PI / 2.0  # the red gate behind you
	p.x = at.x + 6.0
	await _wait(30)
	await _shot("gate_red")
	# up close to the Rank S gate, then its page
	p.yaw = PI / 2.0; p.x = at.x - 8.0; p.z = at.y + 15.0
	await _wait(30)
	await _shot("gate_close")
	if g.hud: g.hud.visible = true
	p.x = at.x - 12.0
	await _wait(10)
	if g.gates.near_gate != null: g.gates.use(g.gates.near_gate)
	await _wait(10)
	await _shot("gate_page")
	# inside: two themes, the start room and the master's hall
	var n := 0
	for th in ["rootwarren", "ember_foundry", "drowned_crypt", "rimefrost_hollow", "bone_ossuary", "riftbreach"]:
		g.stations.visible = false
		var Q: Dictionary = g.gates.debug_spawn("C", th, none)
		g.gates.enter(Q)
		if g.hud: g.hud.visible = false
		await _wait(30)
		if n < 2: await _shot("inside_%s_start" % th)
		g.gates.debug_to_boss()
		g.player.yaw = PI
		for k in 30:   # let the master sleep through its portrait
			for e in g.enemies: e.dormant = true; e.aggro = false
			await get_tree().process_frame
		await _shot("inside_%s_hall" % th)
		g.gates.leave()
		await _wait(10)
		n += 1
	Saves.delete_slot(4)
	print("GATESHOTS DONE -> " + out)
	get_tree().quit()

func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot " + name)
