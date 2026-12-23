class_name UIKit
## UI boxes that fit their text and the game (task #30, owner: "fix the gui so that the boxes seem like it fits the
## text", "make the gui fit the game"). One look for every drawn menu: painted nine-patch frames of dark worn oak and
## iron (assets/ui/frame/, made by tools/art_kit/scripts/ui_frame_art.py), and text that is measured with the game's
## own lettering (UIFont) so it shrinks, wraps or is cut to fit its box instead of spilling out.
## Numbers live in data/ui_look.json. Each painted part falls back to a flat box in dark worn colours if its file is
## missing. Nothing here changes what a menu does: a button keeps the rect (and so the click area) it was given.
## Tests: `debug` on makes `note` collect every line of text that runs past its panel's inner edge into `spills`.

const DATA := "res://data/ui_look.json"
const DIR := "res://assets/ui/frame/"
const L := HORIZONTAL_ALIGNMENT_LEFT

static var _C: Dictionary = {}
static var _sb := {}
static var _tint := {}             # "kind|r|g|b|a" -> a tinted copy of a painted box (the shared ones are never changed)
static var _theme: Theme = null
static var debug := false
static var spills: Array = []      # [{"s": text, "x": right edge, "edge": panel inner edge}] while debug is on
static var fits: Array = []        # every button label drawn while debug is on: {"r", "w", "size", "s"}
static var _clip := {}             # canvas item id -> the inner rect of the last panel it drew
static var _ext := {}              # canvas item id -> [has, Rect2] while gathering what a menu drew
static var _seen := {}             # canvas item id -> what was drawn since its panel (words, buttons, boxes), while debug is on
static var clashes: Array = []     # things drawn over each other (debug)
static var _sc := {}               # canvas item id -> [scale, origin] while a menu too big for its panel is drawn smaller
static var _want := {}             # canvas item id -> the scale its content needed last frame
static var _on := {}               # canvas item id -> true between shrink_begin and shrink_end


static func C() -> Dictionary:
	if _C.is_empty():
		var f := FileAccess.open(DATA, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f != null else null
		_C = d if d is Dictionary else {"pad": {}}
	return _C


## a number from a group of ui_look.json ("pad", "font")
static func n(group: String, k: String, def := 0.0) -> float:
	var G = C().get(group, {})
	return float(G.get(k, def)) if G is Dictionary else def


static func col(group: String, k: String, def := "#000000") -> Color:
	var G = C().get(group, {})
	return Color(str(G.get(k, def))) if G is Dictionary else Color(def)


# ---------------------------------------------------------------- measuring

static var page_k := 1.0   # screen pixels to a step of the page (Settings.fit_ui)
static var _wide := {}     # [letters' size in pixels, a heading's gap between letters] -> {text: width in pixels}
## how wide a text comes out. Letters are drawn in whole pixels (UIFont.line), so on a screen that draws the page bigger a line is a few
## hundredths longer or shorter than its size says: on a 1080p screen 13 is drawn 18 pixels high, not 17.55, and ran out of its box.
## Remembered: Godot's font keeps only its last 64 strings and measures the rest anew, and wrapping a
## message asks for every growing piece of it every frame, which cost more than the rest of the game while one showed
static func measure(s: String, size: int, heading := false) -> float: return _drawn(s, size, page_k, heading)


static func _drawn(s: String, size: int, k: float, heading := false) -> float:
	heading = heading or size >= UIFont.TITLE_FROM
	var z := UIFont.px(size, k); var gap := UIFont.px(1, k) if heading else 0
	var W: Dictionary = _wide.get_or_add(Vector2i(z, gap), {})
	var w = W.get(s)
	if w == null:
		if W.size() > 4000: W.clear()
		w = (UIFont.title(gap) if heading else UIFont.body()).get_string_size(s, L, -1, z).x
		W[s] = w
	return w / k


## the lines a text breaks into at width w (words wider than w are split too; "\n" starts a new line)
static func wrap_lines(s: String, w: float, size: int) -> PackedStringArray:
	var out := PackedStringArray()
	if s.strip_edges() == "": return out
	for para in s.split("\n"):
		var line := ""
		for wd in para.split(" ", false):
			while measure(wd, size) > w and wd.length() > 1:   # a word too long for the line: cut it where it fits
				if line != "": out.append(line); line = ""
				var k := wd.length() - 1
				while k > 1 and measure(wd.left(k), size) > w: k -= 1
				out.append(wd.left(k)); wd = wd.substr(k)
			var t := wd if line == "" else line + " " + wd
			if line != "" and measure(t, size) > w:
				out.append(line); line = wd
			else: line = t
		if line != "" or para == "": out.append(line)
	return out


## the biggest size from `size` down to the smallest allowed (`mn`, or ui_look.json font.button_min) at which s fits w
static func fit_size(s: String, w: float, size: int, mn := -1) -> int:
	var lo: int = mn if mn > 0 else int(n("font", "button_min", 11))
	var z := size
	while z > lo and measure(s, z) > w: z -= 1
	return z


## s cut with "…" so it fits w
static func cut(s: String, w: float, size: int) -> String:
	if measure(s, size) <= w: return s
	var k := s.length()
	while k > 0 and measure(s.left(k).strip_edges() + "…", size) > w: k -= 1
	return s.left(k).strip_edges() + "…"


## the baseline that centres one line of this size on y
static func mid_base(y: float, size: int) -> float:
	var f := UIFont.at(size)
	return y + (f.get_ascent(size) - f.get_descent(size)) / 2.0


# ---------------------------------------------------------------- painted boxes

static func style(kind: String) -> StyleBoxTexture:
	if _sb.has(kind): return _sb[kind]
	var T = C().get("tex", {}).get(kind, null)
	var sb: StyleBoxTexture = null
	if T is Dictionary and ResourceLoader.exists(DIR + str(T.file)):
		var t := load(DIR + str(T.file)) as Texture2D
		if t != null:
			sb = StyleBoxTexture.new(); sb.texture = t
			var m := int(T.get("m", 8))
			sb.texture_margin_left = m; sb.texture_margin_right = m; sb.texture_margin_top = m; sb.texture_margin_bottom = m
			var pad := n("pad", "panel", 24) if kind == "wood" else (n("pad", "button_x", 10) if kind.begins_with("button") else n("pad", "inset", 12))
			sb.set_content_margin_all(pad)
			if kind.begins_with("button"):
				sb.content_margin_top = n("pad", "button_y", 6); sb.content_margin_bottom = n("pad", "button_y", 6)
	_sb[kind] = sb
	return sb


## a painted box tinted by c. The shared boxes are also used by Godot's own windows through the theme, and changing
## one makes every control that uses it lay itself out again, so a tint is a cached copy (alpha in steps of 1/20).
static func tinted(kind: String, c: Color) -> StyleBoxTexture:
	var sb := style(kind)
	if sb == null or c.is_equal_approx(Color.WHITE): return sb
	var q := Color(snappedf(c.r, 0.05), snappedf(c.g, 0.05), snappedf(c.b, 0.05), snappedf(c.a, 0.05))
	var key := "%s|%s" % [kind, q.to_html()]
	if not _tint.has(key):
		var d := sb.duplicate() as StyleBoxTexture
		d.modulate_color = q
		_tint[key] = d
	return _tint[key]


## a panel back: "wood" (a menu), "inset" (a section inside one), "parchment" (a page) or "plate" (behind HUD text).
## track: text drawn on this canvas item afterwards is checked against this panel's inner edge (tests).
static func panel(ci: CanvasItem, R: Rect2, kind := "wood", track := true, alpha := 1.0) -> void:
	var sb := style(kind)
	var F := R.grow(n("pad", "frame_out", 8)) if kind == "wood" else R   # the oak is wide: it stands a little outside the menu, clear of the words at its edge
	if sb != null:
		ci.draw_style_box(tinted(kind, Color(1, 1, 1, alpha)), F)
	else:
		var c := col("fallback", kind, "#1a130e"); c.a *= alpha
		var e := col("fallback", kind + "_edge", "#6a4e30"); e.a *= alpha
		ci.draw_rect(F, c); ci.draw_rect(F, e, false, 1.5)
	if track:
		_clip[ci.get_instance_id()] = R.grow(-n("pad", "edge" if kind == "wood" else "edge_box", 6))
		_seen[ci.get_instance_id()] = []
	else:
		_box(ci, R, kind)


## a flat box behind a row or a card of a page. (A bare draw_rect isn't counted in what the page drew: on a small screen the
## card then ran out over the window's frame.)
static func card(ci: CanvasItem, R: Rect2, c: Color) -> void:
	ci.draw_rect(R, c)
	_box(ci, R, "card")


static func _box(ci: CanvasItem, R: Rect2, kind: String) -> void:
	_grow(ci, R)
	if debug: _clash(ci, R, "box", kind); _edge(ci, R, "a box (%s)" % kind)


## in tests: a box or a button must not stick out of its window
static func _edge(ci: CanvasItem, R: Rect2, what: String) -> void:
	if not _clip.has(ci.get_instance_id()): return
	var e: Rect2 = (_clip[ci.get_instance_id()] as Rect2).grow(n("pad", "edge", 6) + 0.5); var r := to_screen(ci, R)
	if r.end.x > e.end.x or r.position.x < e.position.x: spills.append({"s": what, "x": r.end.x, "edge": e.end.x, "who": str(ci.name)})
	elif _on.has(ci.get_instance_id()) and r.end.y > e.end.y: spills.append({"s": what, "x": r.end.x, "edge": e.end.x, "y": r.end.y, "bottom": e.end.y, "who": str(ci.name)})


## a sunken well for an item slot, a card or a hotbar square: the inset frame, or a flat dark square when it is too
## small for the frame's corners
static func well(ci: CanvasItem, r: Rect2, alpha := 1.0) -> void:
	var m := float(C().get("tex", {}).get("inset", {}).get("m", 10))
	if r.size.x >= 2.0 * m + 4.0 and r.size.y >= 2.0 * m + 4.0: panel(ci, r, "inset", false, alpha)
	else:
		var c := col("fallback", "inset", "#0e0b09"); c.a *= alpha
		ci.draw_rect(r, c)
		if debug: _clash(ci, r, "box", "slot")


## stop checking text on this canvas item against its last panel
static func untrack(ci: CanvasItem) -> void:
	_clip.erase(ci.get_instance_id())


## a button: the painted plank for its state, and its label fitted inside. The rect is never changed.
## Too long a label shrinks to font.button_min; still too long, it takes two lines when the button is tall enough,
## else it is cut with "…".
static func button(ci: CanvasItem, r: Rect2, label: String, on := true, hot := false, hover := false, size := -1, tc := Color(0, 0, 0, 0), fill := Color(0, 0, 0, 0)) -> void:
	if r.size.x <= 0.0 or r.size.y <= 0.0: return   # a panel too small for it leaves it no room at all
	var kind := "button_off" if not on else ("button_hot" if hot else ("button_hover" if hover else "button"))
	if fill.a > 0.0:   # a colour swatch: its own fill, the plank's edge
		ci.draw_rect(r, fill.lightened(0.15) if hover and on else fill)
		ci.draw_rect(r, col("fallback", "button_hot_edge") if hot else col("fallback", "button_edge"), false, 2.5 if hot else 1.5)
	else:
		var sb := style(kind)
		var lit := hot and hover and on   # a hot button still lights up under the mouse
		if sb != null and r.size.x >= 12 and r.size.y >= 12:
			ci.draw_style_box(tinted(kind, Color(1.25, 1.2, 1.1)) if lit else sb, r)
		else:
			var fc := col("fallback", kind, "#2e2216")
			ci.draw_rect(r, fc.lightened(0.15) if lit else fc)
			ci.draw_rect(r, col("fallback", "button_hot_edge" if hot else ("button_off_edge" if not on else "button_edge"), "#5a4630"), false, 1.5)
	_grow(ci, r)
	if debug:
		_clash(ci, r, "button", label.strip_edges())
		if _on.has(ci.get_instance_id()): _edge(ci, r, "the button '%s'" % label.strip_edges())
	if label == "": return
	var z: int = size if size > 0 else int(n("font", "button", 14))
	var c: Color = tc if tc.a > 0.0 else col("text", "button_off" if not on else ("button_hot" if hot else "button"), "#efe3c8")
	if not on and tc.a > 0.0: c = col("text", "button_off", "#6e665c")
	var w := maxf(r.size.x * 0.7, r.size.x - 2.0 * n("pad", "button_x", 10))   # (a narrow one had 4 px left: "+" and "+5" read "…")
	var lines := PackedStringArray([label])
	var fz := fit_size(label, w, z)
	if measure(label, fz) > w:
		var gap := n("font", "line_gap", 5) - 3.0
		var two := wrap_lines(label, w, fz)
		if two.size() == 2 and r.size.y >= 2.0 * (fz + gap) + 2.0: lines = two
		else: lines = PackedStringArray([cut(label, w, fz)])
	var lh := fz + n("font", "line_gap", 5) - 3.0
	var y0 := r.get_center().y - lh * (lines.size() - 1) / 2.0
	for i in lines.size():
		var tw := measure(lines[i], fz)
		UIFont.text(ci, Vector2(r.get_center().x - tw / 2.0, mid_base(y0 + i * lh, fz)), lines[i], fz, c, 4, 0.8)
		if debug: fits.append({"r": r, "w": tw, "size": fz, "s": lines[i] if lines.size() > 1 or lines[i] == label else label + " (cut)"})


## the box behind HUD text: a smoky leather plate around lines of text, centred on x, first baseline at y
static func plate_rect(cx: float, y: float, lines: PackedStringArray, size: int) -> Rect2:
	var w := 0.0
	for s in lines: w = maxf(w, measure(s, size))
	var f := UIFont.at(size)
	var lh := size + n("font", "line_gap", 5)
	var px := n("pad", "plate_x", 14); var py := n("pad", "plate_y", 7)
	var top := y - f.get_ascent(size) - py
	var h := f.get_ascent(size) + f.get_descent(size) + lh * (lines.size() - 1) + 2.0 * py
	return Rect2(cx - w / 2.0 - px, top, w + 2.0 * px, h)


static func plate(ci: CanvasItem, cx: float, y: float, lines: PackedStringArray, size: int, alpha := 1.0) -> void:
	panel(ci, plate_rect(cx, y, lines, size), "plate", false, alpha * float(C().get("plate_alpha", 0.85)))


# ---------------------------------------------------------------- checks and fitting

## called by every menu's _txt: in tests, text whose right (or left) edge runs past the panel is recorded;
## while a menu gathers its extent (begin/end), the text's box is added to it
static func note(ci: CanvasItem, p: Vector2, s: String, size: int) -> void:
	var id := ci.get_instance_id()
	if not debug and not _ext.has(id): return
	var w := measure(s, size)
	_grow(ci, Rect2(p.x, p.y - size, w, size * 1.3))
	if debug and _on.has(id) and _sc.has(id): w = _drawn(s, size, page_k * float(_sc[id][0]))   # on a menu drawn smaller they are other whole pixels
	if debug and s.strip_edges() != "":
		var f := UIFont.at(size)
		_clash(ci, Rect2(p.x, p.y - f.get_ascent(size) * 0.8, w, f.get_ascent(size) * 0.8 + f.get_descent(size) * 0.5), "text", s)
	if not debug or not _clip.has(id) or s.strip_edges() == "": return
	var R: Rect2 = _clip[id]
	if _on.has(id) and _sc.has(id):   # the menu is drawn smaller: check where the text really lands
		var S: Array = _sc[id]
		p = (S[1] as Vector2) + (p - (S[1] as Vector2)) * float(S[0]); w *= float(S[0])
	if p.y < R.position.y: return   # drawn above the panel on purpose (a heading over it)
	if p.x + w > R.end.x + 0.5 or p.x < R.position.x - 0.5:
		spills.append({"s": s, "x": p.x + w, "edge": R.end.x, "who": str(ci.name)})
	elif p.y > R.end.y + 0.5:   # text whose baseline runs below the panel's bottom
		spills.append({"s": s, "x": p.x + w, "edge": R.end.x, "y": p.y, "bottom": R.end.y, "who": str(ci.name)})


## nothing on a menu may lie on another thing: words on words or across a button, a button on a button, anything half
## out of a box. Things inside a box, and the words on a button drawn without a label (a card you click), are as meant.
static func _clash(ci: CanvasItem, r: Rect2, what: String, s: String) -> void:
	var id := ci.get_instance_id()
	if not _seen.has(id): return
	var frame := what == "box" or (what == "button" and s == "")
	r = to_screen(ci, r)
	for e in _seen[id]:
		var x: Rect2 = (e.r as Rect2).intersection(r)
		if x.size.x <= 3.0 or x.size.y <= 3.0: continue
		if (frame or e.frame) and ((e.r as Rect2).grow(1.0).encloses(r) or r.grow(1.0).encloses(e.r)): continue
		clashes.append("%s '%s' over %s '%s'" % [what, s.left(30), e.what, str(e.s).left(30)])
	_seen[id].append({"r": r, "what": what, "s": s, "frame": frame})


static func _grow(ci: CanvasItem, r: Rect2) -> void:
	var id := ci.get_instance_id()
	if not _ext.has(id): return
	var E: Array = _ext[id]
	E[1] = r if not E[0] else (E[1] as Rect2).merge(r)
	E[0] = true


## start gathering the area a menu draws into (text and buttons)
static func begin(ci: CanvasItem) -> void:
	_ext[ci.get_instance_id()] = [false, Rect2()]


## stop gathering; the area drawn, or an empty rect
static func end(ci: CanvasItem) -> Rect2:
	var E = _ext.get(ci.get_instance_id(), [false, Rect2()])
	_ext.erase(ci.get_instance_id())
	return E[1] if E[0] else Rect2()


## a full-screen menu whose content is taller (or wider) than its panel, as on a small screen, is drawn smaller so it
## all stays inside (never below ui_look.json fit_scale_min). Call shrink_begin after the panel and fixed corner text,
## shrink_end after the content (it returns the area drawn); input must map the pointer through unscale. The scale is the one the content needed
## last frame, so a menu settles in a frame.
static func shrink_begin(ci: CanvasItem, R: Rect2) -> void:
	var id := ci.get_instance_id()
	var s := float(_want.get(id, 1.0))
	if s < 0.999:
		_sc[id] = [s, R.position]
		ci.draw_set_transform(R.position * (1.0 - s), 0.0, Vector2(s, s))
	else: _sc.erase(id)
	_on[id] = true
	begin(ci)


static func shrink_end(ci: CanvasItem, R: Rect2) -> Rect2:
	var id := ci.get_instance_id()
	if _sc.has(id): ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_on.erase(id)
	var E := end(ci)
	var s := 1.0
	if E.has_area():
		var e := n("pad", "edge", 6) + 4.0
		var need := Vector2(E.end.x - R.position.x, E.end.y - R.position.y)
		var room := Vector2(R.size.x - e, R.size.y - n("pad", "foot", 28))   # clear of the "Esc to leave" line
		if need.x > room.x: s = minf(s, room.x / need.x)
		if need.y > room.y: s = minf(s, room.y / need.y)
	s = maxf(s, float(C().get("fit_scale_min", 0.7)))
	if absf(s - float(_want.get(id, 1.0))) > 0.004: _want[id] = s
	return E   # the area drawn, in the menu's own (unscaled) space


## the scale and shift a menu is drawing under right now (between shrink_begin and shrink_end)
static func drawing(ci: CanvasItem) -> Transform2D:
	var id := ci.get_instance_id()
	if not _on.has(id) or not _sc.has(id): return Transform2D.IDENTITY
	var k := float(_sc[id][0])
	return Transform2D(0.0, Vector2(k, k), 0.0, (_sc[id][1] as Vector2) * (1.0 - k))


## how wide to draw an outline one pixel wide: on a page drawn smaller, a line 1 wide can fall between two pixels and is gone
static func hairline(ci: CanvasItem) -> float: return 1.0 / drawing(ci).get_scale().x


## the menu is drawn at full size again (a page that never shrinks)
static func unshrink(ci: CanvasItem) -> void:
	_sc.erase(ci.get_instance_id())


## where a rect drawn now lands on the screen (for a click area stored while a menu is drawn smaller)
static func to_screen(ci: CanvasItem, r: Rect2) -> Rect2:
	var id := ci.get_instance_id()
	if not _on.has(id) or not _sc.has(id): return r
	var S: Array = _sc[id]
	var o: Vector2 = S[1]; var k := float(S[0])
	return Rect2(o + (r.position - o) * k, r.size * k)


## a point on the screen (the pointer) in the menu's own drawing space, while it is drawn smaller
static func unscale(ci: CanvasItem, p: Vector2) -> Vector2:
	var S = _sc.get(ci.get_instance_id(), null)
	if S == null: return p
	return (S[1] as Vector2) + (p - (S[1] as Vector2)) / float(S[0])


## a fitted menu's window: ui_look.json fit_modes says how wide (0: the whole screen) and, if it is a page with tabs, how far
## from the top it hangs (0: in the middle of the screen). It is as tall as what it drew last frame (`last_h`, from the window's
## top), kept between fit_min and the screen. `top`: where it stood once it had settled. It stays there while the page is
## open, and only moves up if it needs the room, so nothing you click on jumps from under the pointer.
static func fit_rect(mode: String, V: Vector2, last_h: float, top := -1.0) -> Rect2:
	var F: Array = C().get("fit_modes", {}).get(mode, [0, 0])
	var mn: Array = C().get("fit_min", [420, 200])
	var w := clampf(float(F[0]) if float(F[0]) > 0.0 else V.x - 80.0, float(mn[0]), V.x - 80.0)
	var h := clampf(last_h + float(C().get("fit_pad_bottom", 56)) if last_h > 0.0 else V.y - 80.0, float(mn[1]), V.y - 80.0)
	var y := float(F[1]) if float(F[1]) > 0.0 else (minf(top, V.y - 40.0 - h) if top >= 0.0 else (V.y - h) / 2.0)
	return Rect2((V.x - w) / 2.0, y, w, h).abs()


## the least width a fitted page can lay itself out in: on a smaller screen it is drawn smaller, not on top of itself
static func fit_least(mode: String) -> float:
	var F: Array = C().get("fit_modes", {}).get(mode, [])
	return float(F[2]) if F.size() > 2 else 0.0


static func is_fit(mode: String) -> bool:
	return C().get("fit_modes", {}).has(mode)


# ---------------------------------------------------------------- the theme for Control windows

## the game's look for Godot's own controls (talk, settings, multiplayer, admin, loading): the game's lettering and
## the painted frames for buttons, panels, text boxes, sliders and tooltips
static func theme() -> Theme:
	if _theme != null: return _theme
	var T := Theme.new()
	T.default_font = UIFont.wide()
	T.default_font_size = int(n("font", "body", 16))
	var B := {"normal": style("button"), "hover": style("button_hover"), "pressed": style("button_hot"), "disabled": style("button_off"), "focus": StyleBoxEmpty.new()}
	var txt := col("text", "button", "#efe3c8")
	for cls in ["Button", "OptionButton", "MenuButton"]:
		for k in B:
			if B[k] != null: T.set_stylebox(k, cls, B[k])
		T.set_color("font_color", cls, txt)
		T.set_color("font_hover_color", cls, Color("#fff4dc"))
		T.set_color("font_pressed_color", cls, col("text", "button_hot", "#fff0c8"))
		T.set_color("font_disabled_color", cls, col("text", "button_off", "#6e665c"))
	for cls in ["CheckBox", "CheckButton"]:
		T.set_color("font_color", cls, Color("#e8dcc0")); T.set_color("font_hover_color", cls, Color("#fff4dc"))
	var wood := style("wood"); var inset := style("inset"); var parch := style("parchment")
	if wood != null:
		T.set_stylebox("panel", "PanelContainer", wood); T.set_stylebox("panel", "Panel", wood)
		T.set_stylebox("panel", "PopupMenu", wood); T.set_stylebox("panel", "PopupPanel", wood)
	if inset != null:
		var line := inset.duplicate() as StyleBoxTexture; line.content_margin_top = 4.0; line.content_margin_bottom = 4.0   # one line of writing, not a panel
		for k in ["normal", "focus", "read_only"]: T.set_stylebox(k, "LineEdit", line)
		T.set_stylebox("slider", "HSlider", inset)
		T.set_stylebox("normal", "TextEdit", inset)
	if parch != null:
		var tip := parch.duplicate() as StyleBoxTexture
		tip.set_content_margin_all(n("pad", "tooltip", 10))
		T.set_stylebox("panel", "TooltipPanel", tip)
	if style("button_hot") != null:
		T.set_stylebox("grabber_area", "HSlider", style("button_hot")); T.set_stylebox("grabber_area_highlight", "HSlider", style("button_hot"))
	T.set_color("font_color", "Label", Color("#e8dcc0"))
	T.set_color("font_color", "LineEdit", Color("#f0e6d0"))
	T.set_color("font_color", "TooltipLabel", Color("#efe3c8"))
	T.set_font("normal_font", "RichTextLabel", UIFont.wide())
	T.set_font("bold_font", "RichTextLabel", UIFont.wide())
	T.set_color("default_color", "RichTextLabel", Color("#e8dcc0"))
	_theme = T
	return T
