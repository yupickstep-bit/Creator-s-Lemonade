extends Node
## Pictures of the walk-in ruins and landmarks (task 59, package E), for checking them: a hollowed tower from outside and
## from inside, a fort's keep hall from inside, and a village from its well. Needs a real display:
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --structinsideshots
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
	g.talk_ui.no_intros = true
	await _wait(5)
	g.enter_wild()
	await _wait(10)
	if g.hud: g.hud.visible = false
	if g.sky: g.sky.tod = 0.15; g.sky.force_wx = "clear"
	var p = g.player
	var tw: Dictionary = _find(func(q): return Structs.room_kind(q) == "tower")
	if not tw.is_empty():
		var e := Structs.world_of(tw, Structs.entry_at(tw))
		var c := Structs.world_of(tw, Vector2.ZERO)
		await _go(p, e + (e - c).normalized() * 5.0, c, -0.05)
		_shot("e_tower_out")
		await _go(p, Structs.world_of(tw, Structs.exit_at(tw)), e, -0.1)
		_shot("e_tower_in")
	var kp: Dictionary = _find(func(q): return Structs.room_kind(q) == "keep")
	if not kp.is_empty():
		await _go(p, Structs.world_of(kp, Structs.exit_at(kp)), Structs.world_of(kp, Structs.entry_at(kp)), -0.1)
		_shot("e_keep_in")
	var vl: Dictionary = _find(func(q): return str(Structs.T[q.t].kit) == "village")
	if not vl.is_empty():
		var c := Structs.world_of(vl, Vector2.ZERO)
		var K := Structs.Kit.new(vl, true)
		var hs: Array = K.homes.filter(func(h): return h.has("P"))
		var to: Vector2 = (hs[0].P as Dictionary).door if not hs.is_empty() else c + Vector2(0, -8)
		await _go(p, c + (c - to).normalized() * 2.0, to, -0.08)
		_shot("e_village")
		if not hs.is_empty():
			var P: Dictionary = hs[0].P
			await _go(p, P.door, P["in"] + (P["in"] - P.door) * 2.0, -0.2)
			_shot("e_village_house")
	print("STRUCTINSIDESHOTS DONE")
	get_tree().quit()


func _find(f: Callable) -> Dictionary:
	for q: Dictionary in Structs.list:
		if not q.has("leg") and f.call(q): return q
	return {}


func _go(p, from: Vector2, to: Vector2, pitch: float) -> void:
	p.x = from.x; p.z = from.y
	g.structs.stream_t = 0.0
	await _wait(40)
	p.x = from.x; p.z = from.y; p.pitch = pitch
	p.yaw = atan2(-(to.x - from.x), -(to.y - from.y))
	await _wait(40)


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
