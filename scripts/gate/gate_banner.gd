# "GATE CLEARED" banner for Gates.show_banner / hud.gd.
#   GateBanner.show(hud_node, "B")            # hud_node = any Control or CanvasLayer of the HUD; rank E, D, C, B, A or S
# The banner (900 x 160 art) drops in at the top third of the screen, holds, then fades, and frees itself.
# It scales with the window: at most 62 % of the screen width.
class_name GateBanner

const DIR := "res://assets/ui/gate/gate_cleared_%s.png"

static func texture(rank: String) -> Texture2D:
	var p := DIR % rank.to_upper()
	if not ResourceLoader.exists(p):
		p = DIR % "E"
	return load(p)

static func show(hud: Node, rank := "E", hold := 2.2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = texture(rank)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.z_index = 50
	hud.add_child(r)
	var vp := r.get_viewport_rect().size
	var w := minf(900.0, vp.x * 0.62)
	r.size = Vector2(w, w * 160.0 / 900.0)
	r.position = Vector2((vp.x - r.size.x) * 0.5, vp.y * 0.2)
	r.pivot_offset = r.size * 0.5
	r.modulate.a = 0.0
	r.scale = Vector2(1.25, 1.25)
	var tw := r.create_tween()
	tw.set_parallel(true)
	tw.tween_property(r, "modulate:a", 1.0, 0.25)
	tw.tween_property(r, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.set_parallel(false)
	tw.tween_interval(hold)
	tw.tween_property(r, "modulate:a", 0.0, 0.6)
	tw.tween_callback(r.queue_free)
	return r
