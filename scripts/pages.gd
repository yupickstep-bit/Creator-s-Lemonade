extends CanvasLayer
class_name StoryPages
## Story pages with art (port of STORY, storyArt and showStory): a picture painted from blocks at 160 × 90 and
## a line of text, page by page. "intro" plays after the opening cutscene of a new world; "end" plays when the
## Forgeborn falls on floor 100 and opens Endless mode. Space, Enter or a click turns the page; Esc skips.

const STORY := {"intro": [["castle", "For three hundred years, the Kingdom of Aldmoor lived in peace beneath its banners of blue and gold."],
		["depths", "Then the earth split open. From the Forgeborn Depths, a dungeon a hundred floors deep, horrors began to crawl into the streets."],
		["king", "King Aldric: \"Sir Knight, you are the last of my order. Descend through the Dungeon Gate, clear the Depths, and end the Forgeborn who sleeps at the bottom. Every tenth floor its stone body blocks the way, and every time it wakes a little more.\""],
		["knight", "You kneel and swear your oath. After every fifth floor you will return to report to the King. The Depths are waiting."]],
	"end": [["fall", "On the hundredth floor, the Forgeborn, fully awake at last, shatters into stone and ash. For the first time in a year, the Depths are silent."],
		["party", "Above, the bells of Aldmoor ring. The people pour into the streets, singing the name of the knight who cleared the Depths."],
		["depths", "Yet far below, something still stirs... Endless mode is now open at the Stair-Keep."]]}

var g
var on := false
var key := ""
var i := 0
var done_cb := Callable()
var view: Control
var art: TextureRect
var txt: Label
var num: Label
var btn: Button
var skip: Button


func _ready() -> void:
	layer = 60
	view = Control.new(); view.set_anchors_preset(Control.PRESET_FULL_RECT); view.mouse_filter = Control.MOUSE_FILTER_STOP; add_child(view)
	var bg := ColorRect.new(); bg.color = Color(0, 0, 0, 0.93); bg.set_anchors_preset(Control.PRESET_FULL_RECT); view.add_child(bg)
	var box := VBoxContainer.new(); box.set_anchors_preset(Control.PRESET_CENTER); box.custom_minimum_size = Vector2(680, 0)
	box.position = Vector2(-340, -260); box.add_theme_constant_override("separation", 12); view.add_child(box)
	var fr := PanelContainer.new(); var sb := StyleBoxFlat.new(); sb.bg_color = Color("#1a1014"); sb.border_color = Color("#5a3a22"); sb.set_border_width_all(3); fr.add_theme_stylebox_override("panel", sb); box.add_child(fr)
	art = TextureRect.new(); art.custom_minimum_size = Vector2(674, 379); art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; art.stretch_mode = TextureRect.STRETCH_SCALE; fr.add_child(art)
	txt = Label.new(); txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; txt.custom_minimum_size = Vector2(680, 0)
	txt.add_theme_font_size_override("font_size", 18); txt.add_theme_color_override("font_color", Color("#efe6d6")); box.add_child(txt)
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 8); box.add_child(row)
	btn = Button.new(); btn.custom_minimum_size = Vector2(120, 34); btn.pressed.connect(next); row.add_child(btn)
	skip = Button.new(); skip.text = "Skip"; skip.custom_minimum_size = Vector2(90, 34); skip.pressed.connect(close); row.add_child(skip)
	num = Label.new(); num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; num.add_theme_color_override("font_color", Color("#9a8468")); box.add_child(num)
	visible = false


func show_story(k: String, done := Callable()) -> void:
	if not STORY.has(k): return
	if "--selftest" in OS.get_cmdline_user_args():   # the self-test plays on through
		if done.is_valid(): done.call()
		return
	key = k; i = 0; done_cb = done; on = true; visible = true
	if g: g.hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_draw_page()


func _draw_page() -> void:
	var P: Array = STORY[key][i]
	art.texture = ImageTexture.create_from_image(paint(P[0], hash(key) + i))
	txt.text = P[1]
	var last: bool = i >= STORY[key].size() - 1
	btn.text = "Begin" if last else "Next"; skip.visible = not last
	num.text = "%d / %d" % [i + 1, STORY[key].size()]


func next() -> void:
	if not on: return
	if i < STORY[key].size() - 1: i += 1; _draw_page(); Sfx.play("hit", -14.0, 1.4)
	else: close()


func close() -> void:
	if not on: return
	on = false; visible = false
	if g: g.hud.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var cb := done_cb; done_cb = Callable()
	if cb.is_valid(): cb.call()


func _unhandled_input(e: InputEvent) -> void:
	if not on: return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_ESCAPE: close()
		elif e.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]: next()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- the pictures (storyArt): blocks on a 160 × 90 canvas

static func paint(k: String, seed_n := 1) -> Image:
	var im := Image.create(160, 90, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new(); rng.seed = seed_n
	var R := func(x: float, y: float, w: float, h: float, c: String) -> void:
		var col := Color(c)
		for yy in range(maxi(0, int(y)), mini(90, int(y + h))):
			for xx in range(maxi(0, int(x)), mini(160, int(x + w))):
				if col.a >= 1.0: im.set_pixel(xx, yy, col)
				else: im.set_pixel(xx, yy, im.get_pixel(xx, yy).lerp(Color(col, 1.0), col.a))
	var grad := func(a: String, b: String) -> void:
		for y in 90:
			var c := Color(a).lerp(Color(b), y / 89.0)
			for x in 160: im.set_pixel(x, y, c)
	var glow := func(cx: float, cy: float, r: float, c: String, k2 := 1.0) -> void:
		for y in range(maxi(0, int(cy - r)), mini(90, int(cy + r))):
			for x in range(maxi(0, int(cx - r)), mini(160, int(cx + r))):
				var d := Vector2(x - cx, y - cy).length() / r
				if d < 1.0: im.set_pixel(x, y, im.get_pixel(x, y).lerp(Color(c), (1.0 - d) * k2))
	var castle := func(x: float, y: float, s: float, col: String, win: String) -> void:
		R.call(x, y + 10 * s, 40 * s, 22 * s, col)
		for j in 10: R.call(x + j * 4 * s, y + 8 * s, 2 * s, 2 * s, col)
		for tx in [-4.0, 36.0]:
			R.call(x + tx * s, y, 8 * s, 32 * s, col); R.call(x + tx * s - s, y - 2 * s, 10 * s, 2 * s, col); R.call(x + tx * s + 2 * s, y - 7 * s, 4 * s, 5 * s, col)
		R.call(x + 16 * s, y + 20 * s, 8 * s, 12 * s, "#120a14")
		if win != "":
			for w in [Vector2(6, 14), Vector2(30, 14), Vector2(-1, 8), Vector2(39, 8)]: R.call(x + w.x * s, y + w.y * s, 2 * s, 3 * s, win)
	match k:
		"castle":
			grad.call("#2a1a4a", "#d0804a")
			for j in 30: R.call(rng.randf() * 160, rng.randf() * 35, 1, 1, "#ffffff88")
			R.call(0, 62, 160, 28, "#1a2a1a")
			for x in 160:
				var y := 70.0 - 30.0 * (1.0 - pow((x - 80.0) / 80.0, 2.0)) * 0.55
				R.call(x, y, 1, 90 - y, "#22381e")
			castle.call(56, 30, 1.0, "#1a1420", "#ffcf6a")
			R.call(62, 24, 1, 8, "#c9a24a"); R.call(63, 24, 5, 3, "#2a4aa8"); R.call(98, 24, 1, 8, "#c9a24a"); R.call(99, 24, 5, 3, "#2a4aa8")
		"depths":
			grad.call("#0a0608", "#2a0a08")
			R.call(50, 20, 60, 70, "#2a2428"); R.call(56, 26, 48, 64, "#0a0406")
			for y in range(26, 90, 6): R.call(56, y, 48, 1, "#1a1012")
			glow.call(80, 80, 40, "#ff5a2a")
			for q in [Vector2(66, 44), Vector2(90, 52), Vector2(74, 62), Vector2(86, 38)]: R.call(q.x, q.y, 2, 1, "#ff3a2a"); R.call(q.x + 4, q.y, 2, 1, "#ff3a2a")
			for j in 12: R.call(rng.randf() * 160, 60 + rng.randf() * 30, 1, 1, "#ff8a3a")
		"king":
			grad.call("#3a0a14", "#1a0408")
			R.call(0, 0, 30, 90, "#6a1020"); R.call(130, 0, 30, 90, "#6a1020")
			for x in range(4, 30, 6): R.call(x, 0, 1, 90, "#4a0a16")
			for x in range(134, 160, 6): R.call(x, 0, 1, 90, "#4a0a16")
			R.call(60, 30, 40, 50, "#5a3a1a"); R.call(64, 26, 32, 6, "#c9a24a"); R.call(0, 80, 160, 10, "#2a1a14")
			# the King on his throne: crown, beard, robe
			R.call(72, 34, 16, 14, "#e8b890"); R.call(71, 30, 18, 4, "#f6cf4e"); R.call(72, 27, 2, 3, "#f6cf4e"); R.call(79, 27, 2, 3, "#f6cf4e"); R.call(86, 27, 2, 3, "#f6cf4e")
			R.call(75, 38, 2, 2, "#1a1014"); R.call(83, 38, 2, 2, "#1a1014"); R.call(73, 43, 14, 8, "#e8e4d8")
			R.call(68, 50, 24, 26, "#1f3a8a"); R.call(78, 50, 4, 26, "#f6cf4e"); R.call(64, 52, 4, 20, "#1f3a8a"); R.call(92, 52, 4, 20, "#1f3a8a")
			R.call(36, 14, 10, 20, "#1f3a8a"); R.call(38, 18, 6, 2, "#f6cf4e"); R.call(114, 14, 10, 20, "#1f3a8a"); R.call(116, 18, 6, 2, "#f6cf4e")
		"knight":
			grad.call("#1a1a2a", "#3a2a3a")
			R.call(0, 70, 160, 20, "#2a2228"); R.call(60, 10, 40, 62, "#3a3438"); R.call(66, 16, 28, 56, "#0a0406")
			glow.call(80, 68, 30, "#ff5a2a", 0.55)
			R.call(74, 46, 12, 10, "#c4c8d0"); R.call(76, 48, 8, 2, "#120a14"); R.call(73, 56, 14, 14, "#a8b0bc"); R.call(77, 56, 6, 14, "#2a4aa0"); R.call(78, 58, 4, 3, "#f6cf4e")
			R.call(74, 70, 4, 8, "#5a5a64"); R.call(82, 70, 4, 8, "#5a5a64"); R.call(86, 52, 2, 8, "#a8b0bc"); R.call(87, 24, 2, 30, "#e8ecf2"); R.call(84, 50, 8, 2, "#c9a24a")
			R.call(64, 56, 10, 14, "#2a4aa0"); R.call(66, 58, 6, 10, "#1f3a8a"); R.call(68, 60, 2, 6, "#f6cf4e")
		"fall":
			grad.call("#1a0406", "#4a0a0a")
			for j in 14:
				var p := Vector2(80, 50)
				for s in 5:
					var q := p + Vector2((rng.randf() - 0.5) * 30, (rng.randf() - 0.5) * 20)
					for u in 12: R.call(lerpf(p.x, q.x, u / 12.0), lerpf(p.y, q.y, u / 12.0), 1, 1, "#ff5a2a")
					p = q
			R.call(64, 46, 32, 30, "#1a1014"); R.call(70, 52, 4, 3, "#ff3a2a"); R.call(86, 52, 4, 3, "#ff3a2a"); R.call(62, 40, 36, 6, "#3a3440"); R.call(0, 76, 160, 14, "#120a0c")
		"party":
			grad.call("#3a6ac0", "#d6e6f4")
			R.call(0, 62, 160, 28, "#5e9a40")
			castle.call(56, 30, 1.0, "#a6a4aa", "#ffd890")
			var cs := ["#ff5a5a", "#f6cf4e", "#7de07d", "#7de0ff", "#c9a0ff"]
			for j in 5:
				var x := 20 + j * 30; var y := 10 + (j % 2) * 12
				for a in 12: R.call(x + cos(a / 12.0 * TAU) * 7, y + sin(a / 12.0 * TAU) * 7, 2, 2, cs[j])
				R.call(x, y, 2, 2, "#ffffff")
			for j in 14:
				var x2 := 8 + j * 11
				R.call(x2, 70, 3, 6, ["#a83a3a", "#3a6aa8", "#6a8a3a", "#7a5a9a"][j % 4]); R.call(x2, 67, 3, 3, "#e8b890")
	return im
