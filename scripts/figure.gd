class_name Figure
extends SubViewport
## A small picture of you in your gear for the worn-gear panel (wrFigure): your body, dressed in what you wear,
## turning slowly under warm light. It's rebuilt when your gear changes.

var g
var body: Folk = null
var key := ""
var pivot: Node3D


func _ready() -> void:
	size = Vector2i(96, 300)
	transparent_bg = false
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("#140f0b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("#fff0dc"); env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var d := DirectionalLight3D.new(); d.light_color = Color("#ffe2b8"); d.light_energy = 1.1; d.rotation = Vector3(-0.6, 0.5, 0); add_child(d)
	var d2 := DirectionalLight3D.new(); d2.light_color = Color("#8aa0d8"); d2.light_energy = 0.45; d2.rotation = Vector3(-0.3, -2.4, 0); add_child(d2)
	var cam := Camera3D.new(); cam.fov = 24.0; cam.position = Vector3(0, 0.95, 4.6); add_child(cam)
	pivot = Node3D.new(); add_child(pivot)


func tex() -> Texture2D:
	return get_texture()


## called while the inventory is open
func tick(dt: float, on: bool) -> void:
	if not on:
		render_target_update_mode = SubViewport.UPDATE_DISABLED; return
	var look: Dictionary = g.player.gear_look()
	var k := JSON.stringify(look)
	if k != key or body == null:
		key = k
		if body != null: body.queue_free()
		body = Folk.make_dressed(look, 11)
		body.look = false
		pivot.add_child(body)
		var SH := Chars.shape_of(look)   # a tall body with a large head still fits the picture
		pivot.scale = Vector3.ONE / maxf(1.0, (0.9 + 0.2 * float(SH.ht)) * (1.0 + 0.08 * float(SH.head)))
	pivot.rotation.y = sin(Time.get_ticks_msec() / 1000.0 * 0.6) * 0.5 - 0.35
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
