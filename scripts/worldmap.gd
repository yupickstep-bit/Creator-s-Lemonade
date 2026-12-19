extends Control
## The world map (M): every land, the five kingdoms and Aldmoor, the Titans' arenas and the four great
## lairs, the Shattered Plains' warcamps, caves, ruins and houses, you and any friends. Drag to look
## around, scroll to zoom. Click a house you own to go home (not in the middle of a fight).
## The picture of the lands (one pixel per 32×32 tiles) is drawn once on a worker thread, then kept in
## user://worldmap.png so later starts have it at once.

const TPP := 32                         # tiles per pixel
const X0 := 0
const SZ := 12672 / TPP                 # pixels across (the lands run from 50 to 8450, Orrin's Silence to 12650)
const CACHE := "user://worldmap_v4.png"   # v2: the eleven new lands (Part 37); v3: the Wyrmreach's nests (Part 40)

var g
var font: Font
var img: Image = null
var tex: ImageTexture = null
var job := -1
var ctr := Vector2.ZERO                 # the map point (in tiles) at the screen's centre
var zoom := 0.18                        # screen pixels per tile
var drag := false
var hot: Array = []                     # clickable homes: {rect, home}
var hover = null
var msg := ""
var msg_t := 0.0


func _ready() -> void:
	font = UIFont.body()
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


func ready_map() -> bool:
	if img == null and job >= 0 and WorkerThreadPool.is_task_completed(job):
		WorkerThreadPool.wait_for_task_completion(job); job = -1
		img = _built; _built = null
		if img != null: img.save_png(CACHE)
	if img != null and tex == null: tex = ImageTexture.create_from_image(img)
	return tex != null


func _exit_tree() -> void:
	if job >= 0: WorkerThreadPool.wait_for_task_completion(job); job = -1


func open() -> void:
	prepare()
	visible = true; mouse_filter = Control.MOUSE_FILTER_STOP
	ctr = Vector2(g.player.x, g.player.z) if g.in_wild else Vector2(Wild.WC, Wild.WC)
	zoom = 0.18; msg = ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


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
		ready_map()
		queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_ESCAPE, KEY_M]:
		close(); get_viewport().set_input_as_handled()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var at: Vector2 = to_map(e.position)
			zoom = clamp(zoom * (1.25 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8), 0.035, 3.0)
			ctr = at - (e.position - size / 2.0) / zoom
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
		if drag: ctr -= e.relative / zoom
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


# ---------------------------------------------------------------- drawing

func _txt(p: Vector2, s: String, sz: int, c: Color, center := true) -> void:
	if center: p.x -= UIFont.at(sz).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x / 2.0
	UIFont.text(self, p, s, sz, c, 4, 0.85)


func _dot(p: Vector2, r: float, c: Color, ring := Color(0, 0, 0, 0.8)) -> void:
	var s := to_screen(p)
	draw_circle(s, r + 1.5, ring); draw_circle(s, r, c)


func _draw() -> void:
	if not visible: return
	hot = []
	var V := size
	draw_rect(Rect2(Vector2.ZERO, V), Color("#14100c"))
	if not ready_map():
		_txt(V / 2.0, "Drawing the map of the lands...", 22, Color("#f6cf4e")); return
	var tl := to_screen(Vector2(X0, X0))
	draw_texture_rect(tex, Rect2(tl, Vector2(SZ, SZ) * TPP * zoom), false)
	var big := zoom > 0.09
	# land names
	var seen := {}
	for j in 4:
		for i in 4:
			var bk: String = Wild.LANDK[Wild.LGRID[j][i]]
			if bk == "sea" or seen.has(bk): continue
			seen[bk] = true
			var c := Vector2(Wild.LOFS + (i + 0.5) * Wild.WB, Wild.LOFS + (j + 0.5) * Wild.WB)
			if bk == "shattered": c = Vector2(Wild.LOFS + 3.0 * Wild.WB, Wild.LOFS + 3.0 * Wild.WB)
			if bk == "wyrm": c = Vector2(Wild.LOFS + 3.5 * Wild.WB, Wild.LOFS + 1.0 * Wild.WB)
			_txt(to_screen(c) + Vector2(0, -40), Wild.WNAME[bk], 15, Color(1, 1, 1, 0.55))
	for bk in Wild.NEWC:
		var q: Array = Wild.NEWC[bk]
		var c2 := Vector2(Wild.LOFS + (q[0] + 0.25 + q[2] * 0.5) * Wild.WB, Wild.LOFS + (q[1] + 0.5) * Wild.WB)
		_txt(to_screen(c2) + Vector2(0, -40), Wild.WNAME[bk], 15, Color(1, 1, 1, 0.55))
	_txt(to_screen(Vector2(Wild.ORR_X0 + Wild.ORR_S * 0.5, Wild.ORR_Z0 + Wild.ORR_S * 0.5)) + Vector2(0, -40), "Orrin's Silence", 15, Color("#e8e4d8", 0.7))   # Part 43
	# your base (Part 44): a house where your pieces stand, or your bed
	if g and g.base and not g.base.B().p.is_empty():
		var bb: Dictionary = g.base.B(); var bc := Vector2.ZERO
		for P in bb.p: bc += Vector2(float(P[2]), float(P[3]))
		bc /= bb.p.size()
		if bb.get("bed") is Dictionary: bc = Vector2(float(bb.bed.x), float(bb.bed.z))
		var bs := to_screen(bc)
		draw_colored_polygon(PackedVector2Array([bs + Vector2(0, -9), bs + Vector2(9, 0), bs + Vector2(-9, 0)]), Color("#5aff7a")); draw_rect(Rect2(bs + Vector2(-6, 0), Vector2(12, 8)), Color("#5aff7a"))
		_txt(bs + Vector2(-30, -14), "Your base", 13, Color("#5aff7a"))
	# places
	if big:
		for c in Realms.caves: _dot(Vector2(c.x, c.z), 2.5, Color("#6a645c"))
		for r in Realms.ruins: _dot(Vector2(r.x, r.z), 2.5, Color("#b8b0a0"))
	for C in Realms.camps:
		_dot(Vector2(C.x, C.z), 4.0, Color("#d0a050"))
	var RD: Dictionary = g.prog.get("rstD", {}) if g.prog is Dictionary else {}
	for id in RD:
		var sp = Structs.by.get(id)
		if sp == null: continue
		var ex: bool = RD[id].get("ex", false)
		_dot(Vector2(sp.x, sp.z), 3.5, Color(Structs.CAT[Structs.T[sp.t].cat][1]) if ex else Color("#9a9aa0"))
		if big and zoom > 0.3: _txt(to_screen(Vector2(sp.x, sp.z)) + Vector2(0, -8), sp.name if ex else "?", 10, Color(Structs.CAT[Structs.T[sp.t].cat][1]) if ex else Color("#c0c0c8"))
	for T in Realms.towns:
		_dot(Vector2(T.x, T.z), 4.5, Color("#e8c070"))
		if big and zoom > 0.2: _txt(to_screen(Vector2(T.x, T.z)) + Vector2(0, -9), T.name, 11, Color("#f0dca0"))
	if g.gates:   # open gates: a ring in the rank's colour with its letter
		for gq in g.gates.open_gates():
			var gs := to_screen(Vector2(gq.x, gq.z)); var gc := Color(g.gates.rank_info(gq.shown).get("colour", "#ffffff"))
			draw_circle(gs, 7.0, Color(0, 0, 0, 0.75)); draw_arc(gs, 6.5, 0, TAU, 20, gc, 2.0)
			_txt(gs + Vector2(0, 4), gq.shown, 11, gc)
		for gq in g.gates.broken_gates():   # a break: a red ring with a "!", and how many are left
			var gs := to_screen(Vector2(gq.x, gq.z))
			var mk: Texture2D = GateUI.marker(str(gq.rank), true) if ResourceLoader.exists(GateUI.MAP + "gate_break_24.png") else null
			if mk: draw_texture(mk, gs - mk.get_size() / 2.0)
			else:
				draw_circle(gs, 8.5, Color(0.35, 0, 0, 0.85)); draw_arc(gs, 8.0, 0, TAU, 20, Color("#ff3a3a"), 2.0)
				_txt(gs + Vector2(0, 4), "!", 12, Color("#ffd0c0"))
			if big and zoom > 0.2: _txt(gs + Vector2(0, -12), "Rank %s break: %d left" % [gq.rank, int(gq.get("brk_left", 0))], 11, Color("#ff8a7a"))
	for L in Realms.lairs:
		var dead := Realms.lair_dead(g, L.type)
		_dot(Vector2(L.x, L.z), 6.0, Color("#5a5a5a") if dead else Color("#c03030"))
		if big: _txt(to_screen(Vector2(L.x, L.z)) + Vector2(0, -10), L.type.capitalize() + " lair", 12, Color("#ffb0a0"))
	for T in Realms.TITANS:
		var dead := Realms.titan_dead(g, T.id)
		var s := to_screen(Vector2(T.x, T.z))
		draw_colored_polygon(PackedVector2Array([s + Vector2(0, -7), s + Vector2(6, 5), s + Vector2(-6, 5)]), Color("#5a5a5a") if dead else Color("#ff7a3a"))
		if big and zoom > 0.25: _txt(s + Vector2(0, -10), str(T.get("name", T.id)), 11, Color("#ffd0b0"))
	if g.vast: g.vast.map_marks(self)   # the giants you have found (Part 39)
	if g.king: g.king.map_marks(self)
	if g.wyrm: g.wyrm.map_marks(self)   # Anelse and the God Dragons' nests (Part 40)
	for id in Realms.K:
		var k: Dictionary = Realms.K[id]
		var s := to_screen(Vector2(k.x, k.z))
		draw_rect(Rect2(s - Vector2(7, 7), Vector2(14, 14)), Color("#f6cf4e")); draw_rect(Rect2(s - Vector2(7, 7), Vector2(14, 14)), Color.BLACK, false, 1.5)
		_txt(s + Vector2(0, -12), k.name, 16, Color("#f6cf4e"))
		if k.has("dun") and big and Realms.USE_LEGACY_DUNGEONS:
			_dot(Vector2(k.dun.x, k.dun.z), 4.0, Color("#8a5ad0"))
			if zoom > 0.25: _txt(to_screen(Vector2(k.dun.x, k.dun.z)) + Vector2(0, -8), k.dun.n, 11, Color("#d0b0ff"))
	# what you haven't seen yet stays dark (Part 49: rmeMask); land names, their danger and the roads stay on top
	if g.world2 and g.world2.fog_n > 0:
		draw_texture_rect(g.world2.fog_texture(), Rect2(tl, Vector2(g.world2.fog_n, g.world2.fog_n) * World2.FOG_C * zoom), false)
		g.world2.map_extra(self)
	for h in Realms.homes:
		var own: bool = g.places.home_owned(h.id)
		if not own and g.world2 and not g.world2.known(h.x, h.z): continue
		var s := to_screen(Vector2(h.x, h.z))
		var r := Rect2(s - Vector2(7, 7), Vector2(14, 14))
		var pts := PackedVector2Array([s + Vector2(0, -8), s + Vector2(7, -1), s + Vector2(5, -1), s + Vector2(5, 6), s + Vector2(-5, 6), s + Vector2(-5, -1), s + Vector2(-7, -1)])
		draw_colored_polygon(pts, Color("#ffd75a") if own else Color("#e8e4dc"))
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color.BLACK, 1.2)
		hot.append({"rect": r.grow(4), "home": h})
		if hover == h or (own and big): _txt(s + Vector2(0, -12), h.name + (" (yours: click to go home)" if own else ""), 12, Color("#ffe8a0") if own else Color("#e8e4dc"))
	# your waypoints (RWPC)
	if g.world2:
		for i in g.world2.wp.size():
			var w: Dictionary = g.world2.wp[i]; var ws := to_screen(Vector2(float(w.x), float(w.z)))
			var pts := PackedVector2Array([ws + Vector2(0, -7), ws + Vector2(5, 0), ws + Vector2(0, 7), ws + Vector2(-5, 0)])
			draw_colored_polygon(pts, Color(World2.WPC[i % World2.WPC.size()])); draw_polyline(pts + PackedVector2Array([pts[0]]), Color("#120c08"), 2.0)
			_txt(ws + Vector2(0, -10), str(i + 1), 12, Color.WHITE)
	# friends, then you
	if g.net.on():
		for pid in g.net.peers:
			var P: Dictionary = g.net.peers[pid]
			if P.fr == "W" and P.x != null:
				_dot(Vector2(P.x, P.z), 5.0, Color("#9ae8ff"))
				_txt(to_screen(Vector2(P.x, P.z)) + Vector2(0, -9), P.name, 12, Color("#9ae8ff"))
	var me := Vector2(g.player.x, g.player.z) if g.in_wild else Vector2(Wild.WC, Wild.WC)
	var ms := to_screen(me)
	var fwd := Vector2(-sin(g.player.yaw), -cos(g.player.yaw))
	var rt := Vector2(-fwd.y, fwd.x)
	draw_colored_polygon(PackedVector2Array([ms + fwd * 11, ms - fwd * 6 + rt * 7, ms - fwd * 3, ms - fwd * 6 - rt * 7]), Color("#ff4a3a"))
	draw_polyline(PackedVector2Array([ms + fwd * 11, ms - fwd * 6 + rt * 7, ms - fwd * 3, ms - fwd * 6 - rt * 7, ms + fwd * 11]), Color.WHITE, 1.5)
	# frame and help
	draw_rect(Rect2(0, 0, V.x, 44), Color(0, 0, 0, 0.6))
	_txt(Vector2(V.x / 2, 30), "Map of the Lands", 22, Color("#f6cf4e"))
	draw_rect(Rect2(0, V.y - 34, V.x, 34), Color(0, 0, 0, 0.6))
	_txt(Vector2(V.x / 2, V.y - 12), "Drag to look around · scroll to zoom · click your house to go home · right-click to place or remove a waypoint (up to 8) · M or Esc closes", 14, Color("#c9c4d4"))
	var lx := 16.0; var ly := 70.0
	for it in [["#f6cf4e", "Kingdoms"], ["#ff7a3a", "Titans"], ["#c03030", "Great lairs"], ["#d0a050", "Warcamps"], ["#4aa8ff", "Gates (rank letter)"], ["#ffd75a", "Your houses"], ["#9ae8ff", "Friends"]]:
		draw_circle(Vector2(lx + 6, ly - 5), 5, Color(it[0])); _txt(Vector2(lx + 16, ly), it[1], 13, Color("#e8e2cf"), false); ly += 20
	if msg_t > 0.0 and msg != "": _txt(Vector2(V.x / 2, V.y - 60), msg, 18, Color("#ffb0a0"))
