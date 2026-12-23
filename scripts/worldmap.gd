extends Control
## The world map (M): every land, the five kingdoms and Aldmoor, the Titans' arenas and the four great
## lairs, the Shattered Plains' warcamps, caves, ruins and houses, you and any friends. Drag to look
## around, scroll to zoom. Click a house you own to go home (not in the middle of a fight).
## The picture of the lands (one pixel per 32×32 tiles) is drawn once on a worker thread, then kept in
## user://worldmap.png so later starts have it at once.
## The map wears a dark atlas look (task #50, scripts/atlas.gd, data/atlas.json): a second, inked picture of the same
## lands is painted on another worker task the first time the map is opened, and kept in user://worldmap_atlas_<hash>.png,
## named from the plain picture's version, data/atlas.json and Atlas.PAINT_V, so a change to any of them paints it anew.
## The plain picture `img` stays as it was: the far view (World2.far_build) and the settings test read it.

const TPP := 32                         # tiles per pixel
const X0 := 0
const SZ := 12672 / TPP                 # pixels across (the lands run from 50 to 8450, Orrin's Silence to 12650)
const CACHE := "user://worldmap_v4.png"   # v2: the eleven new lands (Part 37); v3: the Wyrmreach's nests (Part 40)

var g
var font: Font
var img: Image = null
var tex: ImageTexture = null
var job := -1
var atlas_img: Image = null
var atlas_tex: ImageTexture = null
var ajob := -1
var _afail := false                     # the paint gave nothing back (quit mid-paint): don't start it again every frame
var _apath := ""
var taken: Array[Rect2] = []            # where this frame's names lie, your arrow, the key, the title's scroll and the help line (_letter)
var names: Array = []                   # this frame's lettering, waiting until every symbol is down (_txt)
var marks: Array[Rect2] = []            # the big symbols: names keep off them where they can
var lands := {}                         # land -> where its name lies this frame (the test reads it)
var stained := false                    # what is drawn now goes under the dark stain: no name for ground you haven't seen
var drawn := {}                         # what the last frame drew, by kind (gate, break, waystone, quest, home, key:<id> ...): the test reads it
var _abuilt: Image = null
var _paper: Image = null
var _vign: GradientTexture2D = null
var ctr := Vector2.ZERO                 # the map point (in tiles) at the screen's centre
var zoom := 0.18                        # screen pixels per tile
var drag := false
var hot: Array = []                     # clickable homes: {rect, home}
var hover = null
var msg := ""
var msg_t := 0.0
const KEY_N := 14                       # rows in the key (_legend)
const WORLD := Vector2(Wild.ORR_X0 + Wild.ORR_S, Wild.LOFS * 2 + Wild.WB * 4)   # every land lies in this, in tiles
const HELP := "Drag to look around · scroll to zoom · {key:click} your house to go home · {key:rclick} to place or remove a waypoint (up to 8) · {key:map} or {key:esc} closes"


func _ready() -> void:
	font = UIFont.body()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## start drawing the lands in the background as soon as the game starts
func prepare() -> void:
	if img != null or job >= 0: return
	if FileAccess.file_exists(CACHE):
		var im := Image.load_from_file(CACHE)
		if im != null and im.get_width() == SZ: img = im; return
	img = null
	job = WorkerThreadPool.add_task(_draw_lands)


var _built: Image = null

func _draw_lands() -> void:
	var im := Image.create(SZ, SZ, false, Image.FORMAT_RGB8)
	var cols := {}
	for k in Wild.WBIO: cols[k] = Color(Wild.WBIO[k].grass[0])
	for j in SZ:
		for i in SZ:
			var x := X0 + i * TPP + TPP / 2; var z := X0 + j * TPP + TPP / 2
			var bi := x >> 2; var bj := z >> 2
			var li := Wild.land_of_block(bi, bj)
			var c: Color
			if li == 0: c = Color("#2a5a9a").darkened(0.15 * Wild.vnoise(i / 9.0, j / 9.0, 5))
			else:
				var bk: String = Wild.LANDK[li]
				var B: Dictionary = Wild.WBIO[bk]
				c = cols[bk]
				if B.wet >= 0.0 and Wild.fbm(bi / 22.0, bj / 22.0, B.seed) < B.wet: c = Color(B.water)
				else:
					var sh := Wild.fbm(x / 160.0, z / 160.0, 91)
					c = c.darkened(0.12 * sh) if sh > 0.5 else c.lightened(0.06 * (0.5 - sh))
			im.set_pixel(i, j, c)
	_built = im


## where the atlas picture is kept: its name changes with the plain picture's version, data/atlas.json and the painter
func acache() -> String:
	if _apath == "":
		var key := CACHE + "|" + FileAccess.get_file_as_string(Atlas.DATA) + "|" + str(Atlas.PAINT_V)
		_apath = "user://worldmap_atlas_%s.png" % key.md5_text().left(10)
	return _apath


## start painting the atlas (once the map is first opened, after the plain picture; from its cache if it has one)
func prepare_atlas() -> void:
	if atlas_img != null or ajob >= 0 or img == null or _afail: return
	var A := int(Atlas.C().get("scale", 2)) * SZ
	var path := acache()
	if FileAccess.file_exists(path):
		var im := Image.load_from_file(path)
		if im != null and im.get_width() == A: atlas_img = im; return
	_paper = Atlas.paper_image()
	ajob = WorkerThreadPool.add_task(_paint_atlas)


## on the worker: paint, then keep it on disk (so saving the big picture doesn't hitch the game), and clear out older ones
func _paint_atlas() -> void:
	var im := Atlas.paint(SZ, TPP, _paper)
	if im != null and not Atlas.abort:
		im.save_png(_apath)
		var dir := DirAccess.open("user://")
		if dir != null:
			for f in dir.get_files():
				if f.begins_with("worldmap_atlas_") and f.ends_with(".png") and "user://" + f != _apath: dir.remove(f)
	_abuilt = im


## the atlas picture as a texture, once it is painted (null until then: the map shows the plain picture meanwhile)
func ready_atlas() -> ImageTexture:
	if atlas_img == null and ajob < 0: prepare_atlas()
	if atlas_img == null and ajob >= 0 and WorkerThreadPool.is_task_completed(ajob):
		WorkerThreadPool.wait_for_task_completion(ajob); ajob = -1
		atlas_img = _abuilt; _abuilt = null; _paper = null
		if atlas_img == null: _afail = true
	if atlas_img != null and atlas_tex == null:
		var ti := atlas_img.duplicate() as Image
		ti.generate_mipmaps()   # smooth when zoomed out (the map draws with linear filtering and mipmaps)
		atlas_tex = ImageTexture.create_from_image(ti)
	return atlas_tex


func ready_map() -> bool:
	if img == null and job >= 0 and WorkerThreadPool.is_task_completed(job):
		WorkerThreadPool.wait_for_task_completion(job); job = -1
		img = _built; _built = null
		if img != null: img.save_png(CACHE)
	if img != null and tex == null: tex = ImageTexture.create_from_image(img)
	return tex != null


func _exit_tree() -> void:
	if job >= 0: WorkerThreadPool.wait_for_task_completion(job); job = -1
	if ajob >= 0: Atlas.abort = true; WorkerThreadPool.wait_for_task_completion(ajob); ajob = -1; Atlas.abort = false


func open() -> void:
	prepare()
	visible = true; mouse_filter = Control.MOUSE_FILTER_STOP
	ctr = _me()
	zoom = 0.18; msg = ""
	var kb := known_box()   # a new player knows little: zoom in so the ground you know fills the view, not a dot in the dark
	if kb.has_area():
		var half := Vector2.ZERO   # how far the known ground reaches from the centre, each way
		for c in [kb.position, kb.end]: half = half.max((c - ctr).abs())
		zoom = clampf(minf(size.x / (2.0 * half.x + 1.0), size.y / (2.0 * half.y + 1.0)) * 0.8, 0.18, 1.2)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## the box round every map cell you have seen (World2's fog of war), in tiles; empty with no fog
func known_box() -> Rect2:
	var W = g.world2
	if W == null or W.fog_n <= 0: return Rect2()
	var n: int = W.fog_n; var lo := Vector2i(n, n); var hi := Vector2i(-1, -1)
	for j in n:
		for i in n:
			if W.fog[j * n + i] != 0: lo = Vector2i(mini(lo.x, i), mini(lo.y, j)); hi = Vector2i(maxi(hi.x, i), maxi(hi.y, j))
	if hi.x < 0: return Rect2()
	return Rect2(Vector2(lo) * World2.FOG_C, Vector2(hi - lo + Vector2i.ONE) * World2.FOG_C)


func close() -> void:
	visible = false; mouse_filter = Control.MOUSE_FILTER_IGNORE; drag = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func to_screen(p: Vector2) -> Vector2:
	return size / 2.0 + (p - ctr) * zoom


func to_map(s: Vector2) -> Vector2:
	return ctr + (s - size / 2.0) / zoom


func _process(dt: float) -> void:
	msg_t -= dt
	if visible:
		ready_map(); ready_atlas()
		queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_ESCAPE, KEY_M]:
		close(); get_viewport().set_input_as_handled()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var at: Vector2 = to_map(e.position)
			zoom = clamp(zoom * (1.25 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8), far_zoom(), 3.0)
			ctr = at - (e.position - size / 2.0) / zoom; _hold()
		elif e.button_index == MOUSE_BUTTON_RIGHT and g.world2:
			var at2: Vector2 = to_map(e.position)
			msg = g.world2.waypoint_at(at2.x, at2.y, 10.0 / zoom); msg_t = 3.0; accept_event(); return
		elif e.button_index == MOUSE_BUTTON_LEFT:
			for h in hot:
				if h.rect.has_point(e.position): go_home(h.home); accept_event(); return
			drag = true
	elif e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		drag = false
	elif e is InputEventMouseMotion:
		if drag: ctr -= e.relative / zoom; _hold()
		hover = null
		for h in hot:
			if h.rect.has_point(e.position): hover = h.home


## can you leave where you are right now?
func busy_reason() -> String:
	if g.boss_fight or not g.realm_world.fight.is_empty(): return "You can't leave in the middle of a fight like this."
	for e in g.enemies:
		if is_instance_valid(e) and e.aggro and e.hp > 0.0 and not e.dormant and Vector2(e.x - g.player.x, e.z - g.player.z).length() < 12.0:
			return "Monsters are on you. Get clear of them first."
	if not (g.in_town or g.in_wild): return "Climb out of the Depths first: the map only works up in the world."
	if g.in_cave or g.realm_world.in_dun != "" or Wild.deep: return "Get back out into the open first."
	if g.in_town and not g.in_wild and g.deep != null and not g.deep.gates_open(): return "The gates of Aldmoor stay shut until you have cleared Floor 10."
	return ""


func go_home(h: Dictionary) -> bool:
	if not g.places.home_owned(h.id):
		msg = "%s isn't yours. Claim it at its door first." % h.name; msg_t = 4.0; return false
	var why := busy_reason()
	if why != "": msg = why; msg_t = 4.0; return false
	var at := Vector2(h.x + 5.0, h.z + 11.5)    # on the path in front of the door
	for o in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(2, 1), Vector2(-2, 1)]:
		if not g.wild.is_wall(at.x + o.x, at.y + o.y): at += o; break
	close()
	if g.in_wild:
		g.player.x = at.x; g.player.z = at.y; g.player.jy = 0.0; g.player.vy = 0.0
		g.wild.stream(at.x, at.y, true)
		g.floor_n = Wild.level_at(at.x, at.y)
	else:
		g.enter_wild(at)
	Sfx.play("stairs")
	g.say("Home: %s." % h.name, Color("#f6cf4e"))
	return true


# ---------------------------------------------------------------- drawing (the dark atlas, task #50)

## an inked name on the map, said where its symbol stands. Others call this too (vast, king, wyrm): their colours become tinted
## ink. `title` letters it in Cinzel (the kingdoms). It is placed and drawn once every symbol is down (_letter).
func _txt(p: Vector2, s: String, sz: int, c: Color, center := true, title := false) -> void:
	if not _hidden(p): names.append({"p": p, "s": s, "sz": _title_sz(sz) if title else sz, "c": c, "center": center, "title": title})


func _hidden(p: Vector2) -> bool:
	var at := to_map(p)
	return stained and not g.world2.known(at.x, at.y)


## the lands' and kingdoms' names are smaller on the whole-world view
func _title_sz(sz: int) -> int:
	return int(clampf(sz * zoom / 0.09, 12.0, sz))


## all of this frame's lettering: the kingdoms, then the lands, then the small names. No two lie on each other, on your arrow,
## the key, the title's scroll or the help line, and none runs under the frame. What finds no room waits until you zoom in.
func _letter() -> void:
	taken = [Rect2(to_screen(_me()), Vector2.ZERO).grow(10.0), key_rect(), scroll_rect(), help_rect()]
	lands = {}
	if not view().has_area(): return   # a test's tiny window
	for t in names: if t.title: _place(t)
	var L := land_rects()
	for bk in L: _land(bk, L[bk])
	for t in names: if not t.title: _place(t)


func _place(t: Dictionary) -> void:
	if not view().has_point(t.p) or taken.slice(1, 4).any(func(q): return q.has_point(t.p)): return   # its symbol is out of sight
	var w: float = _wide(t.s, t.sz, t.title); var h: float = t.sz * 1.3
	var q := _room(Rect2(t.p.x - (w / 2.0 if t.center else 0.0), t.p.y - t.sz, w, h), [Vector2.ZERO, Vector2(-w / 4.0, 0), Vector2(w / 4.0, 0), Vector2(0, -h), Vector2(0, -h * 2.0), Vector2(0, h * 2.8), Vector2(0, -h * 3.0)] if t.title
		else [Vector2.ZERO, Vector2(0, -h), Vector2(0, h * 2.6), Vector2(w / 2.0 + 14.0, h), Vector2(-w / 2.0 - 14.0, h), Vector2(0, -h * 2.0)], view())
	if q.has_area(): taken.append(q); _ink(q, q.position + Vector2(0, t.sz), t.s, t.sz, t.c, t.title)


## a name in dark ink, or in light where most of it lies on the stain over ground you haven't seen: dark on dark could not be read
func _ink(q: Rect2, p: Vector2, s: String, sz: int, c: Color, title: bool) -> void:
	var at := to_map(q.get_center())
	if g.world2 == null or g.world2.known(at.x, at.y): Atlas.label(self, p, s, sz, c, false, title)
	else: UIFont.line(self, p, s, sz, Atlas.col("label_halo"), [[0.0, 4, Color(0, 0, 0, 0.85)]], title)


## the first of these places (steps from r) where a name lies clear, inside V. One that covers no big symbol is better, and one with
## a gap beside it (two names 3 px apart read as one).
func _room(r: Rect2, steps: Array, V: Rect2) -> Rect2:
	var second := Rect2()
	for o: Vector2 in steps:
		var q := Rect2((r.position + o).clamp(V.position, V.end - r.size), r.size)
		if taken.any(func(t): return q.intersects(t)): continue
		var wide := q.grow_individual(6.0, 0.0, 6.0, 0.0)
		if not marks.any(func(m): return q.intersects(m)) and not taken.any(func(t): return wide.intersects(t)): return q
		if not second.has_area(): second = q
	return second


func _wide(s: String, sz: int, title: bool) -> float:
	return UIKit.measure(s, sz, title)


## every land's own ground, in tiles
static func land_rects() -> Dictionary:
	var out := {}
	for j in 4:
		for i in 4:
			var bk: String = Wild.LANDK[Wild.LGRID[j][i]]; var r := Rect2(Wild.LOFS + i * Wild.WB, Wild.LOFS + j * Wild.WB, Wild.WB, Wild.WB)
			if bk != "sea": out[bk] = r if not out.has(bk) else (out[bk] as Rect2).merge(r)
	for bk in Wild.NEWC:
		var q: Array = Wild.NEWC[bk]; out[bk] = Rect2(Wild.LOFS + (q[0] + q[2] * 0.5) * Wild.WB, Wild.LOFS + q[1] * Wild.WB, Wild.WB * 0.5, Wild.WB)
	out["orr"] = Rect2(Wild.ORR_X0, Wild.ORR_Z0, Wild.ORR_S, Wild.ORR_S)   # Part 43
	return out


static var _steps: Array = []
## a land's name on its own ground, over two lines where the land is narrow, with its danger under it: above the middle (where
## the kingdom's keep is), or as near to that as there is room, on the part of the land you can see
func _land(bk: String, tiles: Rect2) -> void:
	var W2 = g.world2; var fog: bool = W2 != null and W2.fog_n > 0; var mid := tiles.get_center()
	if bk == "orr" and fog and not W2.known(mid.x, mid.y): return
	var A := Rect2(to_screen(tiles.position), tiles.size * zoom).intersection(view())
	var sz := _title_sz(17); var row := sz * 1.2; var s: String = "Orrin's Silence" if bk == "orr" else Wild.WNAME[bk]
	var two := PackedStringArray([s]); var w := _wide(s, sz, true)
	if w > tiles.size.x * zoom:
		for k in s.length():
			if s[k] != " ": continue
			var wk := maxf(_wide(s.left(k), sz, true), _wide(s.substr(k + 1), sz, true))
			if wk < w: w = wk; two = PackedStringArray([s.left(k), s.substr(k + 1)])
	var danger := "" if not fog or bk == "orr" else ("up to 20" if bk == "plains" else "danger %d+" % W2.land_lv(bk))
	var box := Vector2(maxf(w, _wide(danger, 13, false)), row * two.size() + (15.0 if danger != "" else 3.0))
	if A.size.x < box.x * 0.5 or A.size.y < box.y: return   # only a strip of it in sight
	if _steps.is_empty():
		for y in range(-14, 15):
			for x in range(-3, 4): _steps.append(Vector2(x * 0.3, y))
		_steps.sort_custom(func(a, b): return absf(a.y) * 11.0 + absf(a.x) * 60.0 < absf(b.y) * 11.0 + absf(b.x) * 60.0)
	var own := (to_screen(mid) + Vector2(0, -56.0 * clampf(zoom / 0.09, 0.75, 1.0))).clamp(A.position + Vector2(0, box.y / 2.0), A.end - Vector2(0, box.y / 2.0))
	var at: Array = []
	for o: Vector2 in _steps:
		var q := own + Vector2(o.x * A.size.x, o.y * 11.0)
		if q.x >= A.position.x and q.x <= A.end.x and q.y - box.y / 2.0 >= A.position.y and q.y + box.y / 2.0 <= A.end.y: at.append(q - own)
	var q := _room(Rect2(own - box / 2.0, box), at, view())
	if not q.has_area(): return
	taken.append(q); lands[bk] = q
	for k in two.size(): _ink(q, Vector2(q.get_center().x - _wide(two[k], sz, true) / 2.0, q.position.y + sz + row * k), two[k], sz, Color(1, 1, 1, 0.95), true)
	if danger == "": return
	# the danger keeps its colours (light lettering: it often sits on the dark stain, where dark ink would lose them)
	var lv: int = W2.land_lv(bk)
	_ui_txt(Vector2(q.get_center().x, q.end.y - 3.0), danger, 13, Color("#b8f0a0") if bk == "plains" else (Color("#ff9a7a") if lv >= 60 else (Color("#f0d080") if lv >= 40 else Color("#e8e0c8"))))


## where you stand, on the map
func _me() -> Vector2:
	return Vector2(g.player.x, g.player.z) if g and g.in_wild else Vector2(Wild.WC, Wild.WC)


## where the key panel stands (_legend)
func key_rect() -> Rect2:
	var KP: Dictionary = Atlas.C().get("key", {})
	return Rect2(float(KP.get("x", 52)), float(KP.get("y", 120)), float(KP.get("w", 190)), 36.0 + KEY_N * float(KP.get("row", 22)))


## the map inside its painted frame, the title's scroll and the help line: no name goes under any of them
func view() -> Rect2:
	return Rect2(Vector2.ZERO, size).grow(-Atlas.num("frame_margin", 40) - 2.0)


func scroll_rect() -> Rect2:
	var ct := Atlas.tex("cartouche.png"); var w := minf(float(Atlas.C().get("cartouche", {}).get("w", 440)), size.x * 0.5)
	return Rect2(size.x / 2.0 - w / 2.0, 2, w, w * float(ct.get_height()) / float(ct.get_width()) if ct else 40.0)


func help_rect() -> Rect2:
	var w := UIKit.measure(Final.keys(HELP), 14) + 28.0
	return Rect2(size.x / 2.0 - w / 2.0, size.y - 36.0, w, 28.0)


## the open part of the map, right of the key, under the title and over the help line: the whole world fits in here
func clear_rect() -> Rect2:
	var at := Vector2(key_rect().end.x + 6.0, scroll_rect().end.y)
	return Rect2(at, Vector2(view().end.x, help_rect().position.y) - at)


## as far out as the wheel goes: every land in sight. Further out there is nothing more to see, and no room for the names.
func far_zoom() -> float:
	return minf(clear_rect().size.x / WORLD.x, clear_rect().size.y / WORLD.y)


## the lands fill the window however far you slide the map, so zoomed all the way out you always see them all
func _hold() -> void:
	var F := clear_rect(); var lo := (size / 2.0 - F.position) / zoom; var hi := WORLD - (F.end - size / 2.0) / zoom
	for k in 2: ctr[k] = clampf(ctr[k], lo[k], hi[k]) if lo[k] <= hi[k] else (lo[k] + hi[k]) / 2.0


## lettering on the frame and panels (light on dark leather, the game's usual way)
func _ui_txt(p: Vector2, s: String, sz: int, c: Color, center := true) -> void:
	if center: p.x -= UIKit.measure(s, sz) / 2.0
	UIFont.text(self, p, s, sz, c, 4, 0.85)


## an inked point: a dark ink ring round a dot of colour
func _dot(p: Vector2, r: float, c: Color, ring := Color(0, 0, 0, 0.8)) -> void:
	var s := to_screen(p)
	var ink := Atlas.col("ink"); ink.a = maxf(0.85, ring.a)
	draw_circle(s, r + 1.6, ink); draw_circle(s, r, c.lerp(Atlas.col("label_halo"), 0.15))


## a symbol at a map point; false if the art is missing (callers then draw the old shape)
func _sym(p: Vector2, id: String, px: int, tint := Color.WHITE) -> bool:
	return _symat(id, to_screen(p), px, tint)


## a symbol at a screen point, counted in `drawn`
func _symat(id: String, s: Vector2, px: int, tint := Color.WHITE) -> bool:
	_mark(id)
	if px >= 20 and not _hidden(s): marks.append(Rect2(s, Vector2.ZERO).grow(px / 2.0 - 3.0))
	return Atlas.draw_sym(self, id, s, px, tint)


func _mark(k: String) -> void:
	drawn[k] = int(drawn.get(k, 0)) + 1


func _vignette() -> GradientTexture2D:
	if _vign == null:
		var gr := Gradient.new()
		var e := Atlas.col("bg")
		gr.set_color(0, Atlas.col("torch", "#ffb86112"))   # torchlight in the middle
		gr.set_color(1, Color(e.r, e.g, e.b, Atlas.num("vign_edge_a", 0.72)))
		gr.add_point(0.55, Color(0.0, 0.0, 0.0, 0.0))
		_vign = GradientTexture2D.new(); _vign.gradient = gr; _vign.width = 256; _vign.height = 256
		_vign.fill = GradientTexture2D.FILL_RADIAL; _vign.fill_from = Vector2(0.5, 0.5); _vign.fill_to = Vector2(1.08, 1.08)
	return _vign


func _draw() -> void:
	if not visible: return
	hot = []
	drawn = {}
	names = []; marks = []; stained = g != null and g.world2 != null and g.world2.fog_n > 0
	var V := size
	draw_rect(Rect2(Vector2.ZERO, V), Atlas.col("bg", "#14100c"))
	var paper := Atlas.tex("parchment_tile.png")
	if paper: draw_texture_rect(paper, Rect2(Vector2.ZERO, V), true, Atlas.col("paper_mod", "#524538"))
	if not ready_map():
		_ui_txt(V / 2.0, "Drawing the map of the lands...", 22, Color("#f6cf4e")); _frame(V); return
	var tl := to_screen(Vector2(X0, X0))
	var at := ready_atlas()
	if at: draw_texture_rect(at, Rect2(tl, Vector2(SZ, SZ) * TPP * zoom), false)
	else: draw_texture_rect(tex, Rect2(tl, Vector2(SZ, SZ) * TPP * zoom), false, Color(0.75, 0.66, 0.52))   # still painting: the plain map, toned down
	var big := zoom > 0.09
	# your base (Part 44): a palisade where your pieces stand, or your bed
	if g and g.base and not g.base.B().p.is_empty():
		var bb: Dictionary = g.base.B(); var bc := Vector2.ZERO
		for P in bb.p: bc += Vector2(float(P[2]), float(P[3]))
		bc /= bb.p.size()
		if bb.get("bed") is Dictionary: bc = Vector2(float(bb.bed.x), float(bb.bed.z))
		var bs := to_screen(bc)
		if not _sym(bc, "base", 24, Color("#8ad88a")):
			draw_colored_polygon(PackedVector2Array([bs + Vector2(0, -9), bs + Vector2(9, 0), bs + Vector2(-9, 0)]), Color("#5aff7a")); draw_rect(Rect2(bs + Vector2(-6, 0), Vector2(12, 8)), Color("#5aff7a"))
		_txt(bs + Vector2(0, -15), "Your base", 13, Color("#3a8a3a"))
	# places
	if big:
		for c in Realms.caves:
			if not _sym(Vector2(c.x, c.z), "cave", 16, Color("#a89a86")): _dot(Vector2(c.x, c.z), 2.5, Color("#6a645c"))
		for r in Realms.ruins:
			if not _sym(Vector2(r.x, r.z), "ruin", 16): _dot(Vector2(r.x, r.z), 2.5, Color("#b8b0a0"))
	g.yorn.map_marks(self)   # the strongholds in their owner's colour, cocoons, the Great Beast
	var RD: Dictionary = g.prog.get("rstD", {}) if g.prog is Dictionary else {}
	for id in RD:
		var sp = Structs.by.get(id)
		if sp == null: continue
		var ex: bool = RD[id].get("ex", false)
		var cc := Color(Structs.CAT[Structs.T[sp.t].cat][1]) if ex else Color("#9a9aa0")
		if not _sym(Vector2(sp.x, sp.z), "struct", 16, cc): _dot(Vector2(sp.x, sp.z), 3.5, cc)
		if big and zoom > 0.3: _txt(to_screen(Vector2(sp.x, sp.z)) + Vector2(0, -10), sp.name if ex else "?", 11, cc if ex else Color("#c0c0c8"))
	for T in Realms.towns:
		if not _sym(Vector2(T.x, T.z), "town", 16 if not big else 24, Color("#f0d690")): _dot(Vector2(T.x, T.z), 4.5, Color("#e8c070"))
		if big and zoom > 0.2: _txt(to_screen(Vector2(T.x, T.z)) + Vector2(0, -13), T.name, 12, Color("#f0dca0"))
	_waystones(big)
	if g.gates:   # open gates: an inked ring in the rank's colour with its letter
		for gq in g.gates.open_gates():
			var gs := to_screen(Vector2(gq.x, gq.z)); var gc := Color(g.gates.rank_info(gq.shown).get("colour", "#ffffff"))
			var ink := Atlas.col("ink"); _mark("gate"); marks.append(Rect2(gs, Vector2.ZERO).grow(7.0))
			draw_circle(gs, 8.5, Color(ink, 0.9)); draw_circle(gs, 6.6, Atlas.col("label_halo")); draw_arc(gs, 6.6, 0, TAU, 24, gc.darkened(0.15), 2.6)
			_ui_txt(gs + Vector2(0, 4), gq.shown, 11, gc)
		for gq in g.gates.broken_gates():   # a break: the painted red marker, and how many are left
			var gs := to_screen(Vector2(gq.x, gq.z))
			var mk: Texture2D = Atlas.keep(GateUI.marker(str(gq.rank), true)) if ResourceLoader.exists(GateUI.MAP + "gate_break_24.png") else null
			_mark("break"); marks.append(Rect2(gs, Vector2.ZERO).grow(9.0))
			if mk: draw_texture(mk, gs - mk.get_size() / 2.0)
			else:
				draw_circle(gs, 8.5, Color(0.35, 0, 0, 0.85)); draw_arc(gs, 8.0, 0, TAU, 20, Color("#ff3a3a"), 2.0)
				_ui_txt(gs + Vector2(0, 4), "!", 12, Color("#ffd0c0"))
			if big and zoom > 0.2: _txt(gs + Vector2(0, -14), "Rank %s break: %d left" % [gq.rank, int(gq.get("brk_left", 0))], 12, Color("#ff5a4a"))
	for L in Realms.lairs:
		var dead := Realms.lair_dead(g, L.type)
		if not _sym(Vector2(L.x, L.z), "lair", 24, Color("#7a7470") if dead else Color("#e07060")): _dot(Vector2(L.x, L.z), 6.0, Color("#5a5a5a") if dead else Color("#c03030"))
		if big: _txt(to_screen(Vector2(L.x, L.z)) + Vector2(0, -15), L.type.capitalize() + " lair", 12, Color("#ff9080"))
	for T in Realms.TITANS:
		var dead := Realms.titan_dead(g, T.id)
		var s := to_screen(Vector2(T.x, T.z))
		if not _sym(Vector2(T.x, T.z), "titan", 24, Color("#7a7470") if dead else Color("#ffa060")):
			draw_colored_polygon(PackedVector2Array([s + Vector2(0, -7), s + Vector2(6, 5), s + Vector2(-6, 5)]), Color("#5a5a5a") if dead else Color("#ff7a3a"))
		if big and zoom > 0.25: _txt(s + Vector2(0, -15), str(T.get("name", T.id)), 12, Color("#ffb080"))
	if g.vast: g.vast.map_marks(self)   # the giants you have found (Part 39)
	if g.king: g.king.map_marks(self)
	if g.wyrm: g.wyrm.map_marks(self)   # Anelse and the God Dragons' nests (Part 40)
	for id in Realms.K:
		var k: Dictionary = Realms.K[id]
		var s := to_screen(Vector2(k.x, k.z))
		if not _symat("kingdom", s, 24, Color("#f6cf4e")):
			draw_rect(Rect2(s - Vector2(7, 7), Vector2(14, 14)), Color("#f6cf4e")); draw_rect(Rect2(s - Vector2(7, 7), Vector2(14, 14)), Color.BLACK, false, 1.5)
		_txt(s + Vector2(0, -16), k.name, 17, Color("#f6cf4e"), true, true)
		if k.has("dun") and big and Realms.USE_LEGACY_DUNGEONS:
			_dot(Vector2(k.dun.x, k.dun.z), 4.0, Color("#8a5ad0"))
			if zoom > 0.25: _txt(to_screen(Vector2(k.dun.x, k.dun.z)) + Vector2(0, -8), k.dun.n, 11, Color("#d0b0ff"))
	# what you haven't seen yet stays under a dark stain (Part 49: rmeMask); land names, their danger and the roads stay on top
	if g.world2 and g.world2.fog_n > 0:
		draw_texture_rect(g.world2.fog_texture(), Rect2(tl, Vector2(g.world2.fog_n, g.world2.fog_n) * World2.FOG_C * zoom), false)
		g.world2.map_extra(self)
	stained = false
	for h in Realms.homes:
		var own: bool = g.places.home_owned(h.id)
		if not own and g.world2 and not g.world2.known(h.x, h.z): continue
		var s := to_screen(Vector2(h.x, h.z))
		var r := Rect2(s - Vector2(7, 7), Vector2(14, 14))
		if not _symat("home_own" if own else "home", s, 24 if own else 16, Color("#ffd75a") if own else Color.WHITE):
			var pts := PackedVector2Array([s + Vector2(0, -8), s + Vector2(7, -1), s + Vector2(5, -1), s + Vector2(5, 6), s + Vector2(-5, 6), s + Vector2(-5, -1), s + Vector2(-7, -1)])
			draw_colored_polygon(pts, Color("#ffd75a") if own else Color("#e8e4dc"))
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color.BLACK, 1.2)
		hot.append({"rect": r.grow(4), "home": h})
		if hover == h or (own and big): _txt(s + Vector2(0, -15), h.name + (" (yours: click to go home)" if own else ""), 12, Color("#ffe8a0") if own else Color("#e8e4dc"))
	_quests()
	# your waypoints (RWPC): inked diamonds in their beam colours
	if g.world2:
		for i in g.world2.wp.size():
			var w: Dictionary = g.world2.wp[i]; var ws := to_screen(Vector2(float(w.x), float(w.z)))
			var pts := PackedVector2Array([ws + Vector2(0, -7), ws + Vector2(5, 0), ws + Vector2(0, 7), ws + Vector2(-5, 0)])
			draw_colored_polygon(pts, Color(World2.WPC[i % World2.WPC.size()])); draw_polyline(pts + PackedVector2Array([pts[0]]), Atlas.col("ink"), 2.0)
			_txt(ws + Vector2(0, -10), str(i + 1), 12, Color.WHITE)
	# friends, then you
	if g.net.on():
		for pid in g.net.peers:
			var P: Dictionary = g.net.peers[pid]
			if P.fr == "W" and P.x != null:
				_dot(Vector2(P.x, P.z), 5.0, Color("#9ae8ff"))
				_txt(to_screen(Vector2(P.x, P.z)) + Vector2(0, -9), P.name, 12, Color("#9ae8ff"))
	var ms := to_screen(_me())
	var fwd := Vector2(-sin(g.player.yaw), -cos(g.player.yaw))
	var rt := Vector2(-fwd.y, fwd.x)
	var arrow := PackedVector2Array([ms + fwd * 12, ms - fwd * 6 + rt * 8, ms - fwd * 3, ms - fwd * 6 - rt * 8])
	draw_colored_polygon(arrow, Atlas.col("label_halo"))
	draw_polyline(arrow + PackedVector2Array([arrow[0]]), Atlas.col("ink"), 2.2)
	draw_circle(ms + fwd * 1.5, 3.6, Color("#8a1a12")); draw_circle(ms + fwd * 1.5 - Vector2(1, 1), 1.2, Color("#d05040"))   # a red wax seal
	_letter()
	draw_texture_rect(_vignette(), Rect2(Vector2.ZERO, V), false)
	_frame(V)
	_legend()
	if msg_t > 0.0 and msg != "": _ui_txt(Vector2(V.x / 2, V.y - 60), msg, 18, Color("#ffb0a0"))


## the woken and the seen waystones beside each coach post (transport.gd posts; ids s_<post>)
func _waystones(big: bool) -> void:
	if not g.transport or g.transport.posts.is_empty(): return
	var T: Dictionary = g.transport.S()
	for P in g.transport.posts:
		var W: Dictionary = g.transport.post_portal(P)
		var wx: float = float(W.x); var wz: float = float(W.z)
		var lit: bool = T.port.has("s_" + str(P.id))
		if not lit and g.world2 and not g.world2.known(wx, wz): continue
		var nd: Array = Atlas.C().get("waystone_nudge", [16, 8])
		var ws := to_screen(Vector2(wx, wz)) + Vector2(float(nd[0]), float(nd[1]))   # set beside its kingdom's keep so the two don't overlap
		if not _symat("waystone", ws, 16, Color("#8ad8f0") if lit else Color("#9a9488")):
			draw_circle(ws, 4.0, Atlas.col("ink")); draw_circle(ws, 3.0, Color("#7ad0f0") if lit else Color("#5a6470"))
		if big and zoom > 0.3: _txt(ws + Vector2(0, -10), str(W.n), 11, Color("#5ab0d0") if lit else Color("#c0b8a8"))


## your taken bounties and bandit camps: an inked X where they were last seen
func _quests() -> void:
	if not g.quests: return
	for q in g.quests.gd().q:
		if not (q is Dictionary) or not q.has("x") or not q.has("z"): continue
		if int(q.get("have", 0)) >= int(q.get("n", 1)): continue
		var p := Vector2(float(q.x), float(q.z))
		if not _sym(p, "quest", 24): _dot(p, 5.0, Color("#c03020"))
		var nm := ("Wanted: " + str(q.nm)) if q.get("t", "") == "bounty" and q.has("nm") else "Bandit camp"
		_txt(to_screen(p) + Vector2(0, -15), nm, 12, Color("#c84030"))


## the painted frame, the title on its scroll and the help line
func _frame(V: Vector2) -> void:
	var fm := int(Atlas.num("frame_margin", 40)); var fw := Atlas.num("frame_w", 26)
	var sb := Atlas.box("map_frame.png", fm)
	if sb:
		sb.draw_center = false
		sb.set_content_margin_all(fw)
		draw_style_box(sb, Rect2(Vector2.ZERO, V))
	else:
		draw_rect(Rect2(0, 0, V.x, 44), Color(0, 0, 0, 0.6)); draw_rect(Rect2(0, V.y - 34, V.x, 34), Color(0, 0, 0, 0.6))
	var ct := Atlas.tex("cartouche.png")
	if ct:
		var S := scroll_rect(); draw_texture_rect(ct, S, false)
		Atlas.label(self, Vector2(V.x / 2, 2 + S.size.y * 0.62), "Map of the Lands", 24, Color("#7a4a1a"), true, true)
	else:
		_ui_txt(Vector2(V.x / 2, 30), "Map of the Lands", 22, Color("#f6cf4e"))
	draw_rect(help_rect(), Color(0.05, 0.035, 0.02, 0.75))
	_ui_txt(Vector2(V.x / 2, V.y - 16), Final.keys(HELP), 14, Color("#d8cbb0"))


## the key: an inked parchment panel that uses the map's own symbols
func _legend() -> void:
	var items := [["kingdom", "#f6cf4e", "Kingdoms"], ["town", "#f0d690", "Towns"], ["titan", "#ffa060", "Titans"], ["lair", "#e07060", "Great lairs"],
		["warcamp", YornWar.kd("varrowmark").ink, "Varrowmark"], ["warcamp", YornWar.kd("saelith").ink, "Saelith"], ["dot", "#ff9ad0", "Cocoons"], ["dot", "#ff9a3a", "Great Beast"], ["gate", "#4aa8ff", "Gates (rank letter)"], ["break", "", "Gate breaks"], ["waystone", "#8ad8f0", "Waystones"],
		["quest", "#ffffff", "Bounties"], ["home_own", "#ffd75a", "Your houses"], ["dot", "#9ae8ff", "Friends"]]
	var KP: Dictionary = Atlas.C().get("key", {})
	var x0 := float(KP.get("x", 52)); var y0 := float(KP.get("y", 120)); var w := float(KP.get("w", 190)); var row := float(KP.get("row", 22))
	var h := 36.0 + items.size() * row   # KEY_N rows: key_rect keeps labels out from under it
	var sb := Atlas.box("key_panel.png", int(KP.get("margin", 20)))
	if sb: draw_style_box(sb, Rect2(x0, y0, w, h))
	else: draw_rect(Rect2(x0, y0, w, h), Color(0, 0, 0, 0.5))
	Atlas.label(self, Vector2(x0 + w / 2, y0 + 20), "Key", 16, Color("#2a1a0a"), true, true)
	var ly := y0 + 40.0
	for it in items:
		var at := Vector2(x0 + 24, ly - 5)
		if it[0] == "break":
			var mk: Texture2D = Atlas.keep(GateUI.marker("", false)) if ResourceLoader.exists(GateUI.MAP + "gate_break_16.png") else null
			if mk: draw_texture_rect(mk, Rect2(at - Vector2(9, 9), Vector2(18, 18)), false); _mark("key:break")
		elif Atlas.draw_sym(self, it[0], at, 18, Color(it[1])): _mark("key:" + it[0])
		else: draw_circle(at, 5, Color(it[1]))
		Atlas.label(self, Vector2(x0 + 42, ly), it[2], 13, Color("#2a1a0a"), false)
		ly += row
