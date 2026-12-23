extends Control
## The HUD, drawn every frame: health, coins, floor, your two weapons, the boss bar,
## messages, a minimap of what you've explored, the crosshair and the hurt flash.

var g
var font: Font
var fps_t := 0.0
var mini_ci: Control   # the minimap's own layer: a parchment picture, so the deep-blue theme leaves it alone (task #50)
var _M: CanvasItem = self   # where the minimap's marks are drawn
var mini_end := 0.0   # how far down its frame reaches (0: no minimap); the quest list starts below it
var _top := 0.0             # the left column's drop during a boss fight (the boss's bar takes the top)
var _fx_y := 0.0            # the top of the bottom-left stack (level line, the Vast's badges): effect badges sit above it
var _gy := 118.0            # where your lost belongings' lines start (under the left column); once drawn, where they end (0: there are none)
var click := false          # the "Click to play" card is up
var _up := 0.0              # how far a wand's spell bar lifts whatever else stands over the hotbar (names, the saddle's lines, tips)


func _ready() -> void:
	font = UIFont.body()
	mini_ci = Control.new(); mini_ci.name = "Minimap"
	mini_ci.set_anchors_preset(Control.PRESET_FULL_RECT); mini_ci.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_ci.material = CanvasItemMaterial.new()   # not null, so UiTheme._put skips it
	mini_ci.show_behind_parent = true             # under the rest of the HUD, as when it was drawn first
	mini_ci.draw.connect(_draw_mini)
	add_child(mini_ci)


func _process(_dt: float) -> void:
	queue_redraw()
	if mini_ci: mini_ci.queue_redraw()


func _draw_mini() -> void:
	mini_end = 0.0
	if g == null or g.player == null or g.in_title or not Settings.val("minimap"): return
	_M = mini_ci
	_minimap(mini_ci.size)
	_M = self


## _w: the widest the text may be. 0 on centred text means the screen less a margin. Wider text breaks into lines
## going down (task #30: the controls help and long death lines no longer run off the screen).
func _txt(p: Vector2, s: String, size: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, _w := -1.0) -> void:
	var tw := UIKit.measure(s, size)
	var mw := _w if _w > 0.0 else (self.size.x - 40.0 if _w == 0.0 and align == HORIZONTAL_ALIGNMENT_CENTER else -1.0)
	if mw > 0.0 and tw > mw:
		for ln in UIKit.wrap_lines(s, mw, size):
			_txt(p, ln, size, c, align, -1.0); p.y += size + UIKit.n("font", "line_gap", 5)
		return
	if align == HORIZONTAL_ALIGNMENT_CENTER: p.x -= tw / 2.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT: p.x -= tw
	UIKit.note(self, p, s, size)   # (UIKit.note, .card: the fit test sees what the HUD draws)
	UIFont.text(self, p, s, size, c, 5, 0.85)


## the widest a plated HUD line may be (ui_look.json pad.hud_w), so messages stay clear of the minimap
func _pw() -> float:
	return minf(self.size.x - 60.0, UIKit.n("pad", "hud_w", 820))


## the place name at the top left: shrunk, then cut, so it ends before the minimap; in a boss fight, when it stands lower,
## before the name of the foe you look at (_target)
func _title(s: String, c: Color) -> void:
	_line(Vector2(24, 36 + _top), s, size.x - 254.0 if _top == 0.0 else size.x / 2.0 - 174.0, 22, c, 15)


## one line in a set width: shrunk, then cut
func _line(p: Vector2, s: String, w: float, z: int, c: Color, least := 11) -> void:
	z = UIKit.fit_size(s, w, z, least)
	_txt(p, UIKit.cut(s, w, z), z, c)


## centred HUD text on a smoky plate (the [G] prompts, messages, the boss's name), so it reads over any scene
## Returns the plate's height.
func _ptxt(p: Vector2, s: String, size: int, c: Color, align := HORIZONTAL_ALIGNMENT_CENTER, _w := 0.0) -> float:
	var mw := _w if _w > 0.0 else _pw()
	var L := UIKit.wrap_lines(s, mw, size) if UIKit.measure(s, size) > mw else PackedStringArray([s])
	UIKit.plate(self, p.x, p.y, L, size, c.a)
	for ln in L:
		_txt(p, ln, size, c, align, -1.0); p.y += size + UIKit.n("font", "line_gap", 5)
	return UIKit.plate_rect(p.x, 0.0, L, size).size.y


## lettering on the minimap's layer
func _mtxt(p: Vector2, s: String, size: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, _w := -1.0) -> void:
	var tw := UIKit.measure(s, size)
	if align == HORIZONTAL_ALIGNMENT_CENTER: p.x -= tw / 2.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT: p.x -= tw
	UIFont.text(_M, p, s, size, c, 5, 0.85)


func _draw() -> void:
	if g == null or g.player == null or g.in_title: return
	var V := size
	var p = g.player
	# burning and poison colour the edges (a blow's red: CombatFeel.draw_hud)
	if g.feel and p.burn > 0.0: g.feel.edges(self, V, Color(1, 0.4, 0.1, 0.4))
	if g.feel and p.pT > 0.0: g.feel.edges(self, V, Color(0.35, 0.75, 0.15, 0.35))
	# crosshair
	var c := V / 2.0
	_up = 0.0 if Wands.held(p).is_empty() else 58.0
	if g.feel: g.feel.draw_hud(self, V, c)   # slow motion, low health, where blows came from
	var near = g.near_pick
	# a card is up where the crosshair and the prompts are (you died, or the run is over), or the "Click to play" one, down to the tips
	var dead: bool = g.over or (g.death_t > 0.0 and g.death_msg.size() == 2)
	click = not dead and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not g.inv.visible and not g.stations.visible and not g.elev_ui.visible and not g.craft.visible and not g.forge_ui.visible and not g.realm_ui.visible and not g.book.visible and not g.net_ui.busy() and not g.settings_ui.busy() and not g.worldmap.visible and not g.talk_ui.visible
	if Settings.val("crosshair") and not dead and g.dying < 0.0: _cross(c)
	var st = g.town.near_station() if g.in_town else null
	var ask := ""; var ask_c := Color("#f6cf4e"); var ask_sub: Array = []   # what the use key does here, its colour, a small line under it
	if dead or g.dying >= 0.0: pass
	elif g.spec and g.spec.near_station() != null and st == null:
		ask = g.spec.near_station().n
	elif g.in_wild and Vector2(g.player.x - g.wild.gate.x, g.player.z - g.wild.gate.y).length() < 2.4:
		ask = "enter Aldmoor"
	elif g.in_wild and g.transport.near_s != null:
		ask = g.transport.near_s.label
	elif g.in_wild and g.gates and g.gates.near_gate != null:
		var gq: Dictionary = g.gates.near_gate
		ask = "look into the Rank %s gate" % gq.shown; ask_c = Color(g.gates.rank_info(gq.shown).get("colour", "#ffffff"))
	elif g.in_wild and g.mounts.near_w != null and not g.mounts.riding():
		var nw: Dictionary = g.mounts.near_w
		ask = "leap on the %s and tame it" % Mounts.SP[nw.c.sp].n
		ask_sub = [nw.c.name, Color(Mounts.RAR_C[Mounts.rar(nw.c.sp)])]
	elif (g.in_wild or (g.in_cave and (g.cave.has("st") or g.cave.has("realm")))) and g.structs.near_station() != null:
		ask = g.structs.near_station().n
	elif g.in_wild and g.roads.near_station() != null:
		var rs2 = g.roads.near_station()
		ask = ("rest at " if rs2.key == "inn" else "shop at the ") + rs2.n
	elif g.in_wild and g.wyrm.anelse_near() != null:
		ask = g.wyrm.anelse_near().n; ask_c = Color("#fff4d0")
	elif g.in_wild and g.base.near_station() != null:
		ask = g.base.near_station().n
	elif g.in_wild and g.orrin.near_station() != null:
		ask = g.orrin.near_station().n
	elif g.in_wild and g.story.near_station() != null:
		ask = g.story.near_station().n
	elif g.in_wild and g.king.lamp_near() != null:
		ask = "rub the lamp"; ask_c = Color("#9ac8ff")
	elif g.in_wild and g.wyrm.tame_near() != null:
		ask = g.wyrm.tame_near().n; ask_c = Color("#ffe8a0")
	elif g.in_wild and g.vast.near_station() != null:
		ask = g.vast.near_station().n
	elif g.in_wild and g.places.near_station() != null:
		ask = g.places.prompt(g.places.near_station())
	elif g.in_wild and g.shattered.near_ladder() != null:
		ask = "climb " + ("down into the chasm" if g.shattered.near_ladder().down else "up the ladder")
	elif g.in_wild and g.yorn.near_station() != null:
		ask = g.yorn.near_station().ask
	elif g.in_wild and g.realm_world.near_station() != null:
		var rs = g.realm_world.near_station()
		ask = ("speak with " if rs.key == "ruler" else "") + rs.n
	elif st != null:
		ask = ("talk to " if st.key == "person" else ("go into " if st.key.begins_with("door:") else ("leave by " if st.key == "exit" else (Aldmoor.bed_does(g) + " in " if st.key == "hbed" else "")))) + st.n
	elif g.deep.near_station() != null:
		ask = g.deep.near_station().n; ask_c = Color("#c8a8e8")
	elif g.extras.near_crack:
		ask = "break the cracked wall"
	elif near != null:
		var what: String = {"chest": "open the chest", "vault": "open the Vault", "elevator": "ride the elevator", "dforge": "forge at the Ancient Dwarven Forge", "ore": "mine the seam of " + str(near.get("n", "ore"))}.get(near.kind, "")
		ask = what
	var low := c.y + 74.0   # the next line, below the prompt's plate
	if ask != "": low = c.y + 38.0 + _ptxt(c + Vector2(0, 48), "[%s] %s" % [Final.key_name("use"), ask], 18, ask_c, HORIZONTAL_ALIGNMENT_CENTER, 0)
	if not ask_sub.is_empty(): _txt(Vector2(c.x, low), ask_sub[0], 13, ask_sub[1], HORIZONTAL_ALIGNMENT_CENTER, 0); low += 20.0
	# someone you're looking for
	var tp = g.people.track_pos() if g.people else null
	if tp != null:
		var cam: Camera3D = g.split.cam1 if g.split.on else g.player.cam
		var sp := cam.unproject_position(tp) * V / cam.get_viewport().get_visible_rect().size
		var behind := cam.is_position_behind(tp)
		if behind: sp = Vector2(V.x - sp.x, V.y)
		var ts := "▼ %s · %d m" % [g.people.name_of(Talk.st(g).track).split(" ")[-1], roundi(Vector2(tp.x - g.player.x, tp.z - g.player.z).length())]
		var hw := UIKit.measure(ts, 13) / 2.0 + 12.0
		_txt(Vector2(clampf(sp.x, hw, V.x - hw), clampf(sp.y, 40, V.y - 200.0 - _up)), ts, 13, Color("#ffcf6a"), HORIZONTAL_ALIGNMENT_CENTER, 0)   # whole, and above your bars and the tips
	# someone you could talk to
	if not dead and not g.talk_ui.visible and not g.transport.busy():
		var tt = g.talk_target()
		if tt != null: _txt(Vector2(c.x, low), "[%s] talk to %s%s" % [Final.key_name("talk"), tt.name, "  (knows of a power)" if g.powers.mis and g.powers.mis.knows(tt.key) else ""], 15, Color("#e8d8b8"), HORIZONTAL_ALIGNMENT_CENTER, 0)
	# health
	var hb := Rect2(24, V.y - 54, minf(300.0, V.x / 2.0 - 256.0), 22)   # on a narrow page it ends before the hotbar
	UIKit.card(self, hb, Color(0, 0, 0, 0.6))
	var k: float = clamp(p.hp / p.max_hp, 0.0, 1.0)
	draw_rect(Rect2(hb.position + Vector2(2, 2), Vector2((hb.size.x - 4) * k, hb.size.y - 4)), Color("#d23a3a").lerp(Color("#5fd35f"), k))
	_txt(hb.position + Vector2(8, 17), "%d / %d" % [roundi(p.hp), roundi(p.max_hp)], 16, Color.WHITE)
	g.powers.ui.health(self, hb)
	# the Vast's effects, with the seconds left (GHUD)
	var by := hb.position.y - 30.0   # above the "Level N" line (_bars, V.y - 62)
	_fx_y = V.y - 76.0
	for b in g.vast.badges():
		var bw: float = UIKit.measure(b[0], 13) + 14
		draw_rect(Rect2(24, by - 16, bw, 18), Color(0, 0, 0, 0.6)); draw_rect(Rect2(24, by - 16, 3, 18), b[1])
		_txt(Vector2(32, by - 3), b[0], 13, b[1]); _fx_y = by - 16.0; by -= 21
	# dash
	var dk: float = clamp(1.0 - p.dash_cd / 0.85, 0.0, 1.0)
	draw_rect(Rect2(24, V.y - 28, hb.size.x * dk, 4), Color("#9fe4ff") if dk >= 1.0 else Color(0.6, 0.8, 1, 0.4))
	# where you are and how dangerous its creatures are ("Danger N"; your own level is the "Level N" at the bottom);
	# below ground, "Floor N of M". In a boss fight the column drops under the boss's name and bar.
	_top = 40.0 if g.guard != null and is_instance_valid(g.guard) and g.boss_fight else 0.0
	if g.in_town:
		_title("Aldmoor  ·  " + g.town.place_name(p.x, p.z), Color("#f6cf4e"))
	elif g.in_cave and g.cave.has("gate"): _title(g.gates.title(), Color(g.gates.rank_info(g.gates.inside.get("shown", "E")).get("colour", "#e8d8b0")))
	elif g.in_cave and g.cave.has("realm"):
		_title("%s  ·  depth %d  ·  Danger %d" % [(Divinity.name_of(g.cave.realm) if Divinity.is_dv(g.cave.realm) else (Orrin.OD[g.cave.realm].n if Orrin.is_od(g.cave.realm) else Wild.WNAME[g.cave.realm])), int(g.cave.depth) + 1, g.floor_n], Color("#d0b0ff"))
	elif g.in_cave and g.cave.has("st"):
		var sp: Dictionary = Structs.by.get(g.cave.st, {})
		_title("%s  ·  Floor %d of %d  ·  Danger %d" % [sp.get("name", "?"), int(g.cave.fl) + 1, int(sp.get("nf", 1)), g.floor_n], Color("#e8d8b0"))
	elif g.in_cave: _title(("The Coin Cave  ·  Danger %d" % g.floor_n) if g.cave.get("coin", false) else ("A cave in the %s  ·  Danger %d" % [Wild.WNAME[g.cave.bk].trim_prefix("The "), g.floor_n]), Color("#e8d8b0"))
	elif g.in_wild:
		var where: String = Wild.WNAME[Wild.land_at(p.x, p.z)]
		var safe := true   # inside a town's walls no creature comes: no danger shown
		var hold: Array = g.yorn.place()
		if g.realm_world.in_dun != "" and Realms.USE_LEGACY_DUNGEONS: where = Realms.K[g.realm_world.in_dun].dun.n; safe = false
		elif g.realm_world.in_realm != "":
			where = "Kingdom of " + Realms.K[g.realm_world.in_realm].name
			var rn := RealmWorld.room_name(g.room)   # a walk-in house you stand in
			if rn != "": where += "  ·  " + rn
		elif Wild.deep: where = "The Chasms"; safe = false
		elif g.roads.town_at(p.x, p.z, 24.0) != null: where = g.roads.town_at(p.x, p.z, 24.0).name
		elif not g.low.is_empty() and Vector2(p.x - Aldmoor.low_at(g).x + 30.0, p.z - Aldmoor.low_at(g).y).length() < 32.0: where = "Lower Aldmoor"
		elif Aldmoor.in_ward(g, p.x, p.z): where = "Aldmoor · Outer Ward"
		elif not hold.is_empty(): where = hold[0]; safe = hold[1]
		else: safe = false
		var ruin: Dictionary = g.structs.here(p.x, p.z) if not safe and g.structs else {}   # on a ruin's ground: how dangerous it is inside
		if not ruin.is_empty(): where = str(ruin.name)
		_title("%s%s%s%s" % [where, "" if safe else "  ·  Danger %d" % (Structs.way_lv(ruin) if not ruin.is_empty() else g.floor_n), "  ·  swimming" if p.swim else "", g.roads.storm_hud()], Color("#ff9a7a") if g.roads.storm.ph != "none" else Color("#c9e4a0"))
	else: _title("Floor %d  ·  %s" % [g.floor_n, DB.biome_of(g.floor_n).n], Color("#f3e6c8"))
	var ly := 62.0 + _top
	_txt(Vector2(24, ly), "%d coins   %d kill%s   %d potion%s [%s]" % [p.coins, p.kills, "" if p.kills == 1 else "s", p.potions, "" if p.potions == 1 else "s", Final.key_name("potion")], 18, Color("#f6cf4e"))
	if g.in_town or g.in_wild:
		var wn: String = {"clear": "", "rain": " · rain", "snow": " · snow", "ash": " · falling ash", "dust": " · dust storm"}.get(g.sky.weather if g.sky.wx_k > 0.3 else "clear", "")
		ly += 26.0; _txt(Vector2(24, ly), g.sky.clock_name() + wn, 16, Color("#c9c4d4"))
	if g.people:
		var bl: Array = []
		for bk in [["rest", "Well Rested"], ["warm", "Warmed by the fire"], ["dmg", "Blessed"], ["spd", "Blessing of the Road"], ["xp", "Blessing of Learning"]]:
			if g.people.buffs.has(bk[0]): bl.append("%s %d:%02d" % [bk[1], int(g.people.buffs[bk[0]]) / 60, int(g.people.buffs[bk[0]]) % 60])
		if not bl.is_empty(): ly += 22.0; _txt(Vector2(24, ly), "  ·  ".join(bl), 14, Color("#9fd8ff"))
	_gy = maxf(118.0 + _top, ly + 28.0)
	if g.story and not g.in_title: g.story.draw_tracker(self, V)   # the quest tracker (U): expeditions, storylines, the Divinity...
	_hotbar(V, p)
	if g.myth: g.myth.draw_hud(self, V)
	if not g.over: g.powers.ui.hud(self, V)   # the four powers
	if g.base: g.base.draw_hud(self, V)   # and your tools over them
	if g.myth and g.myth.creative(): _txt(Vector2(V.x / 2, 22), "CREATIVE", 14, Color("#7de07d"), HORIZONTAL_ALIGNMENT_CENTER, 0)   # the Coin Cave's waves, the Treads' flight (Part 45)   # the gathering ring, the build ghost's label, the tool belt (Part 44)
	_graves(V)
	# weapons: two cards beside the hotbar, narrower on a narrow page (they lay on its last slots), what they say cut to fit
	var cw := minf(196.0, V.x / 4.0 - 124.0)
	for i in p.weapons.size():
		var w: Dictionary = p.weapons[i]
		var has_en: bool = not w.get("ench", []).is_empty()
		var r := Rect2(V.x - 4 - (2 - i) * (cw + 6), V.y - (78 if has_en else 64), cw, 58 if has_en else 44)
		UIKit.well(self, r, 0.8)
		draw_rect(r, Color(DB.RC[w.rar]) if i == p.cur else Color(1, 1, 1, 0.15), false, 2.0 if i == p.cur else 1.0)
		_line(r.position + Vector2(8, 18), DB.full_name(w), cw - 16.0, 14, _rc(w.rar))
		_line(r.position + Vector2(8, 36), "%s · %d dmg%s" % [ItemArt.kind_name(w), roundi(p.w_dmg(w)), (" · %d gem%s" % [w.sock.size(), "s" if w.sock.size() > 1 else ""]) if not w.sock.is_empty() else ""], cw - 16.0, 13, Color("#c9c4d4"))
		var ex := 8.0
		for ek in w.get("ench", []):
			var F: Dictionary = DB.FXD[ek]
			if ex + UIKit.measure(F.n, 12) > cw - 8.0: break
			_txt(r.position + Vector2(ex, 52), F.n, 12, Color(F.c))
			ex += UIKit.measure(F.n, 12) + 10
		var ck: float = clamp(p.wcd[i] / w.cd, 0.0, 1.0)
		if ck > 0.0: draw_rect(Rect2(r.position + Vector2(0, r.size.y - 3), Vector2(r.size.x * ck, 3)), Color(1, 1, 1, 0.5))
	# boss bar
	if g.extras.rush != null and not g.extras.rush.done and not g.extras.rush.boss:
		_txt(Vector2(V.x / 2, 28), "MOB RUSH · wave %d of 3 · %d left" % [g.extras.rush.wave, g.enemies.size() + g.extras.rush.queue], 18, Color("#ff9a5a"), HORIZONTAL_ALIGNMENT_CENTER, 0)
	if g.guard != null and is_instance_valid(g.guard) and g.boss_fight:
		var two: Array = g.gates.masters() if g.gates and g.guard.has_meta("gboss") else []   # a combined gate's twin masters: a bar each, side by side
		if two.size() < 2: two = [g.guard]
		for n in two.size():
			var e = two[n]
			var bb := Rect2(V.x / 2 - 260, 34, 520, 16) if two.size() == 1 else Rect2(V.x / 2 - 310 + n * 320, 34, 300, 16)
			_ptxt(Vector2(bb.get_center().x, 28), e.m.name, 20 if two.size() == 1 else 17, Color("#ffdf6b"), HORIZONTAL_ALIGNMENT_CENTER, bb.size.x)   # the name's plate first, so the bar sits on top of it
			draw_rect(bb, Color(0, 0, 0, 0.65))
			draw_rect(Rect2(bb.position + Vector2(2, 2), Vector2((bb.size.x - 4) * clamp(e.hp / e.max_hp, 0.0, 1.0), 12)), Color("#c22a3a"))
			if g.gates:   # a gate master's bar is notched where its next phases begin
				for ph in g.gates.phase_marks():
					draw_rect(Rect2(bb.position.x + 2 + (bb.size.x - 4) * float(ph) - 1, bb.position.y, 2, bb.size.y), Color("#ffdf6b"))
	if g.gates: g.gates.draw_card(self, V)
	# a gate's big moments: GATE CLEARED, the master's new phase
	if g.gates and g.gates.banner_t > 0.0 and not g.gates.banner_art:
		var bc: Color = g.gates.banner_c; bc.a = clampf(g.gates.banner_t, 0.0, 1.0)
		_txt(Vector2(V.x / 2, V.y * 0.32), g.gates.banner, 44, bc, HORIZONTAL_ALIGNMENT_CENTER, 0)
	if not click and not g.over: _msgs(V); _feed(V)
	if g.in_wild and g.realm_world.army_left > 0:
		_txt(Vector2(V.x / 2, 118), ("The horde: %d left" if g.realm_world.fight.get("kind", "") == "titan" else "Goblins left: %d") % g.realm_world.army_left, 20, Color("#ffb070"), HORIZONTAL_ALIGNMENT_CENTER, 0)
	if g.in_wild and g.gates and not g.gates.brk_near.is_empty():
		var bq: Dictionary = g.gates.brk_near
		_txt(Vector2(V.x / 2, 118 if g.realm_world.army_left <= 0 else 142), "Rank %s gate break: %d left" % [bq.rank, int(bq.get("brk_left", 0))], 20, Color("#ff6a5a"), HORIZONTAL_ALIGNMENT_CENTER, 0)
	if g.get("hints") != null and not click and not g.over: g.hints.draw(self, V)   # a tip for new players (scripts/hints.gd)
	if g.show_char: _char_panel(V, p)   # (it lists the gear itself, and would lie half over the row)
	else: _gear_row(V, p)
	if p.sink > 0.05: draw_rect(Rect2(Vector2.ZERO, V), Color(0.2, 0.45, 0.8, 0.22 * minf(1.0, p.sink / maxf(0.05, p.sink_to(g)))))
	if p.mv and p.mv.dv > 0.6: draw_rect(Rect2(Vector2.ZERO, V), Color(0.04, 0.2, 0.3, minf(0.75, 0.35 + p.mv.dv * 0.08)))   # under water
	_effects(V, p)
	_target(V)
	# the minimap is drawn on its own layer (mini_ci, _draw_mini)
	# fps
	if Settings.val("fps"): _txt(Vector2(V.x - 90, V.y - 80), "%d fps" % Engine.get_frames_per_second(), 14, Color(1, 1, 1, 0.5))
	if g.feel and g.feel.dark > 0.0: draw_rect(Rect2(Vector2.ZERO, V), Color(0.01, 0.0, 0.0, g.feel.dark))   # your eyes close as you die, and open where you wake
	if dead and not g.over:
		var a: float = clamp(g.death_t, 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, V), Color(0.12, 0, 0, 0.55 * a))
		_card(V, V.y / 2 - 30, [[g.death_msg[0], 40, 26, Color(1, 0.42, 0.35, a)], [g.death_msg[1], 17, 17, Color(1, 1, 1, a)]])
	elif click:
		draw_rect(Rect2(Vector2.ZERO, V), Color(0, 0, 0, 0.45))
		_card(V, V.y / 2 - 40, [["Creator's Lemonade", 44, 26, Color("#f6cf4e")], ["Click to play · Q to save and go to the title", 24, 17, Color.WHITE]])
		# in lines that fit, and below the [G] and [T] prompts of whatever you stand at (it ran off the screen and over them)
		_card(V, V.y / 2 + 116, [[Final.keys("{key:walk} move · mouse look · Left click attack · Right click other hand · {key:jump} jump · {key:sprint} sprint · Shift roll · Right click heavy attack (two-handed) · {key:inv} inventory · {key:use} use · {key:talk} talk · wheel or 1–9 hotbar · Tab swap hands · {key:char} character · {key:journal} journal · {key:net} multiplayer · {key:chat} chat · Esc pause").replace(" ", "\u00a0").replace("·\u00a0", "· "), 15, 15, Color("#c9c4d4")]])   # a key stays with what it does
	if g.over and g.hard_fallen:
		var ch := Chars.me()
		draw_rect(Rect2(Vector2.ZERO, V), Color(0.12, 0.02, 0.02, 0.92))
		_card(V, V.y / 2 - 40, [["%s has fallen" % ch.name, 44, 26, Color("#ff6a5a")], ["Died %s, aged %d, at level %d." % [ch.get("diedWhere", ""), floori(float(ch.age)), int(Skills.sk(g).L)], 19, 19, Color("#bfae94")],
			["Hardcore characters do not come back. Lefisha will remember them. · Press %s for the title screen" % Final.key_name("enter"), 17, 17, Color("#bfae94")]])
	elif g.over:
		draw_rect(Rect2(Vector2.ZERO, V), Color(0.1, 0, 0, 0.6))
		_card(V, V.y / 2 - 20, [["You fell on floor %d" % g.floor_n, 40, 26, Color("#ff6a5a")], ["%d kill%s · %d coins · Your Vault is safe · Press %s for the title screen" % [p.kills, "" if p.kills == 1 else "s", p.coins, Final.key_name("enter")], 20, 17, Color.WHITE]])


## a card in the middle of the screen (you died, click to play): rows of [text, size, smallest size, colour], the first line's
## baseline at y. A row too long for the room shrinks to its smallest size, then goes into lines; the next row starts below
## them. Clear of the quest list and the minimap like the centre lines, but as near the middle as they leave room for (when
## the run is over there is no list, and the page is dark).
func _card(V: Vector2, y: float, rows: Array) -> void:
	var box := msg_box(V) if not g.over else Vector2(V.x / 2.0, V.x - 60.0)
	var L: Array = []; var w := 0.0; var last := 0
	for r in rows:
		var z := UIKit.fit_size(r[0], box.y, r[1], r[2])
		y += last * 0.5
		for ln in UIKit.wrap_lines(r[0], box.y, z):
			if not L.is_empty(): y += z + UIKit.n("font", "line_gap", 5)
			L.append([y, ln, z, r[3]]); w = maxf(w, UIKit.measure(ln, z))
		last = z
	var cx := minf(V.x / 2.0, box.x + (box.y - w) / 2.0)
	for l in L: _txt(Vector2(cx, l[0]), l[1], l[2], l[3], HORIZONTAL_ALIGNMENT_CENTER)


## where the centre lines go: [x of their middle, widest text]. Clear of the quest tracker's column and of the minimap;
## if that leaves too little room in the middle, the column moves left.
func msg_box(V: Vector2) -> Vector2:
	var right := V.x - 12.0
	if Settings.val("minimap"): right = V.x - 214.0   # the minimap's left edge, less a gap
	if g.story and g.story.box.has_area(): right = minf(right, g.story.box.position.x - 12.0)
	var pad := UIKit.n("pad", "plate_x", 14)
	var w := minf(_pw(), right - 24.0 - 2.0 * pad)
	return Vector2(minf(V.x / 2.0, right - pad - w / 2.0), w)


## the centre lines (Game.say): the first three stand (the rest wait their turn), fading in and out; never down onto the tip plate
func _msgs(V: Vector2) -> void:
	var box := msg_box(V)
	var tip: Rect2 = g.hints.plate_rect(V) if g.get("hints") != null else Rect2()
	var bottom: float = tip.position.y - 16.0 if tip.has_area() else V.y - 150.0   # above the tip's plate
	if g.death_t > 0.0: bottom = V.y / 2.0 - 62.0   # above the "You died" card
	var y := maxf(160.0, _gy + 18.0); var n := 0   # below the lines about your lost belongings
	y = maxf(y, g.powers.ui._low)   # below the powers' banner while one is up
	for m in g.msgs:
		var s: float = float(m.get("s", 5.0))
		if bool(m.get("feed", false)): continue
		if n >= 3: break
		var L := UIKit.wrap_lines(str(m.t), box.y, 18) if UIKit.measure(str(m.t), 18) > box.y else PackedStringArray([str(m.t)])
		if n > 0 and y + L.size() * 23.0 > bottom: break
		var col: Color = m.c; col.a = clampf(minf(float(m.life), (s - float(m.life)) * 4.0), 0.0, 1.0)
		y += _ptxt(Vector2(box.x, y), str(m.t), 18, col, HORIZONTAL_ALIGNMENT_CENTER, box.y) + 2.0   # the next starts below this one's plate
		n += 1


## the side feed: notices (journal, Chronicle, achievements, EXP, new creatures) and what you pick up, in small lines at the right, above
## your gear, newest at the bottom; the oldest give way when the quest tracker leaves no room
func _feed(V: Vector2) -> void:
	var L: Array = g.msgs.filter(func(m): return bool(m.get("feed", false)))
	var y := V.y - 146.0
	var tip: Rect2 = g.hints.plate_rect(V) if g.get("hints") != null else Rect2()
	if tip.has_area() and tip.end.x > V.x - 30.0 - minf(400.0, V.x * 0.34): y = minf(y, tip.position.y - 10.0)   # above a wide tip's plate
	var top: float = (g.story.box.end.y + 18.0) if g.story and g.story.box.has_area() else 230.0
	var mw := minf(400.0, V.x * 0.34)
	for i in range(L.size() - 1, -1, -1):
		var m: Dictionary = L[i]
		var rows := UIKit.wrap_lines(str(m.t), mw, 13)
		if rows.size() > 2: rows = PackedStringArray([rows[0], UIKit.cut(" ".join(rows.slice(1)), mw, 13)])
		if y - (rows.size() - 1) * 16.0 - 13.0 < top: break
		var col: Color = m.c; col.a = clampf(minf(float(m.life), (float(m.get("s", 6.0)) - float(m.life)) * 4.0), 0.0, 1.0)
		var w := 0.0
		for r in rows: w = maxf(w, UIKit.measure(r, 13))
		var y0 := y - (rows.size() - 1) * 16.0
		UIKit.card(self, Rect2(V.x - 26.0 - w, y0 - 14.0, w + 12.0, rows.size() * 16.0 + 4.0), Color(0, 0, 0, 0.45 * col.a))
		draw_rect(Rect2(V.x - 14.0, y0 - 14.0, 2.0, rows.size() * 16.0 + 4.0), Color(col, col.a))
		for k in rows.size(): _txt(Vector2(V.x - 20.0, y0 + k * 16.0), rows[k], 13, col, HORIZONTAL_ALIGNMENT_RIGHT)
		y = y0 - 22.0


func _minimap(V: Vector2) -> void:
	if g.in_wild: _wild_map(V); return
	var d = g.dun
	var s := minf(4.0, 184.0 / float(d.N))   # big gate dungeons shrink to fit
	var ms: float = d.N * s
	var o := Vector2(V.x - ms - 20, 20)
	# what you have explored, in the dark atlas inks (task #50)
	_M.draw_texture_rect(Atlas.dun_mini(d, g.stairs_sealed, get_process_delta_time()), Rect2(o, Vector2(ms, ms)), false)
	for e in g.enemies:
		var ei: int = int(e.z) * d.N + int(e.x)
		if e.aggro and ei >= 0 and ei < d.seen.size() and e.x >= 0.0 and e.x < d.N and d.seen[ei]:
			_M.draw_rect(Rect2(o + Vector2(e.x, e.z) * s - Vector2(1.5, 1.5), Vector2(3, 3)), Color("#ff4d4d"))
	if g.in_cave and g.cave.has("gate") and g.gates and not g.gates.D.is_empty():
		# inside a gate: the ways out in blue, and a red diamond where its master waits (hunters feel it from the door)
		for ex in g.gates.exits:
			_M.draw_rect(Rect2(o + Vector2(ex) * s - Vector2(1, 1), Vector2(s + 2, s + 2)), Color("#7fb0ff"))
		if g.gates.inside.get("state", "") != "cleared":
			var BR: Dictionary = g.gates.D.rooms[g.gates.D.boss]
			var bp: Vector2 = o + Vector2(BR.cx + 0.5, BR.cz + 0.5) * s
			_M.draw_colored_polygon(PackedVector2Array([bp + Vector2(0, -5), bp + Vector2(5, 0), bp + Vector2(0, 5), bp + Vector2(-5, 0)]), Color("#ff3a3a"))
	var pp: Vector2 = o + Vector2(g.player.x, g.player.z) * s
	var fwd := Vector2(-sin(g.player.yaw), -cos(g.player.yaw))
	_mini_you(pp, fwd)
	mini_end = Atlas.mini_frame(_M, Rect2(o, Vector2(ms, ms))).end.y


## you on the minimap: a light arrow with an ink edge and a red seal (the world map's mark)
func _mini_you(pp: Vector2, fwd: Vector2) -> void:
	var tri := PackedVector2Array([pp + fwd * 7, pp + fwd.rotated(2.5) * 5, pp + fwd.rotated(-2.5) * 5])
	_M.draw_colored_polygon(tri, Color("#f6e2a8"))
	_M.draw_polyline(tri + PackedVector2Array([tri[0]]), Atlas.col("ink"), 1.5)
	_M.draw_circle(pp, 1.6, Color("#a02018"))


## one effect badge: a coloured square with its short name and stack count; a dark shade drains down as it runs out
func _badge(at: Vector2, sz: float, s: String, c: Color, k: float, n: int) -> void:
	draw_rect(Rect2(at, Vector2(sz, sz)), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(at + Vector2(2, 2), Vector2(sz - 4, sz - 4)), c.darkened(0.25))
	draw_rect(Rect2(at + Vector2(2, 2), Vector2(sz - 4, (sz - 4) * clamp(1.0 - k, 0.0, 1.0))), Color(0, 0, 0, 0.55))
	_txt(at + Vector2(sz / 2, sz * 0.62), s, int(sz * 0.42), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 0)
	if n > 1: _txt(at + Vector2(sz - 2, sz - 2), str(n), int(sz * 0.36), Color("#ffdf6b"), HORIZONTAL_ALIGNMENT_RIGHT, 0)


## what is hurting you right now, above the health bar
func _effects(V: Vector2, p) -> void:
	var L: Array = p.effects()
	for i in L.size():
		var f: Dictionary = L[i]
		var at := Vector2(24 + i * 40, _fx_y - 38.0)   # above the level line and the Vast's badges, never on them
		_badge(at, 34, f.s, Color(f.c), f.t / max(f.t0, 0.01), 1)


## the monster you're aiming at: name, health and the effects on it
func _target(V: Vector2) -> void:
	var e = g.look_t
	if e == null or (g.boss_fight and e == g.guard): return
	var w := 260.0
	var o := Vector2(V.x / 2 - w / 2, 64 if not g.boss_fight else 76)
	var z := UIKit.fit_size(e.m.name, 280.0, 16)   # an elite's three words and its name: about as wide as the bar, clear of the place's name in a boss fight (_title)
	_txt(Vector2(V.x / 2, o.y), UIKit.cut(e.m.name, 280.0, z), z, Color(e.m.c).lerp(Color.WHITE, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 0)
	if e.ai == "spawner":
		_txt(Vector2(V.x / 2, o.y + 20), "%d hit%s to shut it down" % [2 - e.sp_hits, "" if e.sp_hits == 1 else "s"], 14, Color("#e0b0ff"), HORIZONTAL_ALIGNMENT_CENTER, 0)
		return
	draw_rect(Rect2(o + Vector2(0, 6), Vector2(w, 7)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(o + Vector2(1, 7), Vector2((w - 2) * clamp(e.hp / e.max_hp, 0.0, 1.0), 5)), Color("#d23a3a"))
	var items: Array = []
	for k in e.st:
		var F: Dictionary = DB.FXD[k]
		var s0: Dictionary = e.st[k]
		items.append([F.n.substr(0, 2), Color(F.c), s0.t / max(s0.get("t0", s0.t), 0.01), int(s0.get("n", 1))])
	for k in e.stk:
		var D: Dictionary = DB.PROC[k]
		items.append([D.s, Color(D.c), e.stk[k].t / D.t, int(e.stk[k].n)])
	if e.frzT > 0.0: items.append(["Fr", Color("#bfeaff"), e.frzT / 1.5, 1])
	if e.burn > 0.0: items.append(["Bu", Color("#ff6a2a"), e.burn / 3.0, 1])
	if e.pT > 0.0: items.append(["Po", Color("#8be04e"), e.pT / 4.0, 1])
	if e.slow > 0.0: items.append(["Sl", Color("#9fe4ff"), e.slow / 1.5, 1])
	var x0 := V.x / 2 - items.size() * 13.0
	for i in items.size():
		var it: Array = items[i]
		_badge(Vector2(x0 + i * 26, o.y + 18), 24, it[0], it[1], it[2], it[3])



func _rc(r: int) -> Color:
	return Color(DB.RC[mini(r, DB.RC.size() - 1)])


## your armor and trinkets as small coloured tiles above the weapon cards: slimmer before the skill bar (Spec.hud), and on a narrow page
## out at the edge, clear of the hotbar's names and a wand's spells (with the skill bar there is no room left)
func _gear_row(V: Vector2, p) -> void:
	var slots: Array = p.gear_list().slice(0, 12)
	var narrow := V.x < 1204.0; var bar: bool = g.spec != null and g.spec.bar()
	if narrow and bar: return
	var x0 := V.x - (312.0 if narrow else 424.0); var d := minf(30.0, 210.0 / maxi(1, slots.size())) if bar else 30.0
	for i in slots.size():
		var it = slots[i]
		var r := Rect2(x0 + i * d, V.y - 118, d - 4.0, 26)
		UIKit.well(self, r, 0.8)
		if it == null:
			draw_rect(r, Color(1, 1, 1, 0.12), false, 1.0); continue
		draw_rect(r.grow(-3), _rc(it.rar).darkened(0.35))
		draw_rect(r, _rc(it.rar), false, 1.5)
		var B: Dictionary = DB.IT.ARMS if it.cat == "arm" else DB.IT.TRKS
		_txt(r.position + Vector2(r.size.x / 2.0, 18), String(B[it.bases[0]].n).substr(0, 2), 12, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	if not click: _txt(Vector2(x0, V.y - 128), "%s inventory  ·  %s character  ·  pack %d/%d" % [Final.key_name("inv"), Final.key_name("char"), p.bag.size(), p.BAGMAX], 12, Color(1, 1, 1, 0.45))


func _char_panel(V: Vector2, p) -> void:
	var right := V.x / 2.0 + 430.0
	if mini_end > 0.0: right = minf(right, V.x - 232.0)   # beside the minimap, not over it
	var left := maxf(12.0, right - 860.0)
	var R := Rect2(left, 90, right - left, V.y - 196)   # down to the bars
	UIKit.panel(self, R)
	_txt(Vector2(R.position.x + 20, R.end.y - 16), "%s or Esc closes" % Final.key_name("char"), 12, Color("#8a8494"))
	UIKit.shrink_begin(self, R)   # on a small page, or with large letters, a full set of gear ran out below it
	var x := R.position.x + 20; var y := R.position.y + 32
	_txt(Vector2(x, y), "Character", 24, Color("#f6cf4e"))
	y += 30
	# stats
	for k in p.STAT_KEYS:
		var v: float = p.st.get(k, 0.0)
		var txt: String = ("%d%%" % roundi(v * 100)) if k in p.PCT else ("%.1f" % v if k == "regen" else str(roundi(v)))
		if k == "hp": txt = str(roundi(p.max_hp))
		_txt(Vector2(x, y), p.STAT_NAMES[k], 15, Color("#c9c4d4"))
		_txt(Vector2(x + 190, y), txt, 15, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 22
	# gear
	var gx := R.position.x + 250; var gy := R.position.y + 62
	_txt(Vector2(gx, gy), "Armor & trinkets", 17, Color("#f6cf4e")); gy += 24
	for it in p.gear_list():
		var line := DB.full_name(it)
		var bits: Array = []
		var mm := DB.mod_of(it)
		for k in it.s: bits.append(("+%d%% " % roundi(float(it.s[k]) * 100) if k in p.PCT else "%+.*f " % [1 if k == "regen" else 0, float(it.s[k])]) + p.STAT_NAMES[k])
		_txt(Vector2(gx, gy), line + "  · " + DB.IT.TRIBES[DB.tribe_of(it)].n, 14, _rc(it.rar)); gy += 17
		_txt(Vector2(gx + 10, gy), ", ".join(bits) + ("" if mm.is_empty() else "  (%s %+d%%)" % [mm.n, roundi(float(mm.p) * 100)]), 12, Color("#a8a2b4")); gy += 20
	# abilities
	var ax := R.position.x + 590; var ay := R.position.y + 62
	_txt(Vector2(ax, ay), "Active abilities", 17, Color("#f6cf4e")); ay += 22
	for k in p.A:
		_txt(Vector2(ax, ay), "%s  (strength %.1f)" % [DB.IT.ABIL[k].n, p.A[k]], 14, Color("#e8e2cf")); ay += 19
	if p.A.is_empty(): _txt(Vector2(ax, ay), "none yet", 14, Color("#8a8494")); ay += 19
	ay += 12
	_txt(Vector2(ax, ay), "Tribe sets", 17, Color("#f6cf4e")); ay += 22
	for tr in p.tribe_counts:
		var T: Dictionary = DB.IT.TRIBES[tr]
		var on := 0
		for tier in T.t:
			if p.tribe_counts[tr] >= tier[0]: on = int(tier[0])
		_txt(Vector2(ax, ay), "%s ×%d%s" % [T.n, p.tribe_counts[tr], ("  (set %d active)" % on) if on > 0 else ""], 14, Color(T.c) if on > 0 else Color("#8a8494")); ay += 19
	ay += 12
	_txt(Vector2(ax, ay), "Trinket procs", 17, Color("#f6cf4e")); ay += 22
	for k in p.procs:
		_txt(Vector2(ax, ay), "%s: %d%% per hit" % [DB.PROC[k].n, roundi(p.procs[k] * 100)], 14, Color(DB.PROC[k].c)); ay += 19
	# weapons and gems
	gy = max(gy, R.position.y + 300) + 10
	_txt(Vector2(gx, gy), "Weapons", 17, Color("#f6cf4e")); gy += 22
	for w in p.weapons:
		var mm2 := DB.mod_of(w)
		_txt(Vector2(gx, gy), "%s  · %d dmg · %.2fs" % [DB.full_name(w), roundi(p.w_dmg(w)), p.w_cd(w)], 14, _rc(w.rar)); gy += 17
		var ln: PackedStringArray = []
		if Wands.is_wand(w): ln.append("Spells %d/%d%s" % [w.sock.size(), Wands.slots(w), (": " + ", ".join(w.sock.map(func(gm): return Wands.spell_of(gm)[0]))) if not w.sock.is_empty() else ""])   # gems go into wands only
		if not w.traits.is_empty(): ln.append("traits: " + ", ".join(w.traits))
		if not ln.is_empty(): _txt(Vector2(gx + 10, gy), "  · ".join(ln), 12, Color("#a8a2b4"))
		gy += 20
	UIKit.shrink_end(self, R)


## out in the wild the minimap is the ground around you, 64 tiles across, north up
func _wild_map(V: Vector2) -> void:
	var tex: ImageTexture = Atlas.mini(g.wild, g.player.x, g.player.z, get_process_delta_time())   # the atlas inks (task #50)
	var s := 2.6
	var ms := 64.0 * s
	var o := Vector2(V.x - ms - 20, 20)
	_M.draw_texture_rect(tex, Rect2(o, Vector2(ms, ms)), false)
	var c0: Vector2 = Atlas.mini_at - Vector2(32, 32)
	for e in g.enemies:
		var ep: Vector2 = (Vector2(e.x, e.z) - c0) * s
		if ep.x > 0 and ep.y > 0 and ep.x < ms and ep.y < ms: _M.draw_rect(Rect2(o + ep - Vector2(1.5, 1.5), Vector2(3, 3)), Color("#ff4d4d"))
	if g.gates:   # open gates: a ring in the rank's colour with its letter
		for gq in g.gates.open_gates():
			var qp: Vector2 = (Vector2(gq.x, gq.z) - c0) * s
			if qp.x > 0 and qp.y > 0 and qp.x < ms and qp.y < ms:
				var gc := Color(g.gates.rank_info(gq.shown).get("colour", "#ffffff"))
				_M.draw_circle(o + qp, 6.5, Color(Atlas.col("ink"), 0.9)); _M.draw_circle(o + qp, 5.0, Color(0.1, 0.08, 0.06)); _M.draw_arc(o + qp, 5.0, 0, TAU, 16, gc, 2.0)
				_mtxt(o + qp + Vector2(0, 4), gq.shown, 10, gc, HORIZONTAL_ALIGNMENT_CENTER, 0)
		for gq in g.gates.broken_gates():   # a break: a red ring with a "!"
			var qp: Vector2 = (Vector2(gq.x, gq.z) - c0) * s
			if qp.x > 0 and qp.y > 0 and qp.x < ms and qp.y < ms:
				var mk: Texture2D = Atlas.keep(GateUI.marker(str(gq.rank), false)) if ResourceLoader.exists(GateUI.MAP + "gate_break_16.png") else null
				if mk: _M.draw_texture(mk, o + qp - mk.get_size() / 2.0)
				else:
					_M.draw_circle(o + qp, 7.0, Color(0.35, 0, 0, 0.8)); _M.draw_arc(o + qp, 6.5, 0, TAU, 16, Color("#ff3a3a"), 2.0)
					_mtxt(o + qp + Vector2(0, 4), "!", 11, Color("#ffd0c0"), HORIZONTAL_ALIGNMENT_CENTER, 0)
	for m in g.yorn.mini_marks():   # the Yornlands: soldiers in their crown's colour, cocoons, the Great Beast
		var mp: Vector2 = (m[0] - c0) * s
		if mp.x > 0 and mp.y > 0 and mp.x < ms and mp.y < ms: _M.draw_circle(o + mp, float(m[2]) + 1.0, Color(Atlas.col("ink"), 0.8)); _M.draw_circle(o + mp, m[2], m[1])
	var gp: Vector2 = (g.wild.gate - c0) * s
	if gp.x > 0 and gp.y > 0 and gp.x < ms and gp.y < ms:   # Aldmoor's gate
		if not Atlas.draw_sym(_M, "kingdom", o + gp, 16, Color("#f6cf4e")): _M.draw_rect(Rect2(o + gp - Vector2(3, 3), Vector2(6, 6)), Color("#f6cf4e"))
	var pp: Vector2 = o + (Vector2(g.player.x, g.player.z) - c0) * s
	var fwd := Vector2(-sin(g.player.yaw), -cos(g.player.yaw))
	_mini_you(pp, fwd)
	mini_end = Atlas.mini_frame(_M, Rect2(o, Vector2(ms, ms))).end.y


func _cross(c: Vector2) -> void:
	draw_line(c + Vector2(-7, 0), c + Vector2(-2, 0), Color(1, 1, 1, 0.8), 2)
	draw_line(c + Vector2(2, 0), c + Vector2(7, 0), Color(1, 1, 1, 0.8), 2)
	draw_line(c + Vector2(0, -7), c + Vector2(0, -2), Color(1, 1, 1, 0.8), 2)
	draw_line(c + Vector2(0, 2), c + Vector2(0, 7), Color(1, 1, 1, 0.8), 2)
	if g.feel: g.feel.draw_mark(self, c)   # the hit marker


## the hotbar (rHudTick): your left hand, then 9 slots; the chosen one is raised and is in your right hand
func _hotbar(V: Vector2, p) -> void:
	p.ensure_hot()
	var cs := 40.0; var gap := 4.0
	var w := cs * 10 + gap * 9 + 12
	var x0 := V.x / 2.0 - w / 2.0; var y0 := V.y - cs - 12
	var two: bool = p.two_handed()
	var L = p.lhand if p.lhand != null else p.shield()
	var lr := Rect2(x0, y0, cs, cs)
	ItemDraw.slot(self, L, lr)
	if two: draw_rect(lr, Color(0, 0, 0, 0.6))
	_txt(lr.position + Vector2(3, 11), "L", 10, Color("#7ac8ff"))
	for i in 9:
		var r := Rect2(x0 + cs + 12 + i * (cs + gap), y0 - (6.0 if i == p.hsel else 0.0), cs, cs)
		ItemDraw.slot(self, p.hot[i], r, i == p.hsel)
		_txt(r.position + Vector2(3, 11), str(i + 1), 10, Color("#9a8468"))
	# the chosen slot's name, for a moment after you pick it
	var nw := 0.0
	if g.hot_name_t > 0.0 and not click:
		g.hot_name_t -= get_process_delta_time()
		var it = p.hot[p.hsel]
		var t: String = DB.full_name(it) if it != null else "Empty hand"
		if it != null and DB.is_two(it): t += "  (two-handed)"
		var c: Color = _rc(it.rar) if it != null else Color("#9a8468")
		c.a = clamp(g.hot_name_t * 2.0, 0.0, 1.0)
		_txt(Vector2(V.x / 2.0, y0 - 62 - _up), t, 17, c, HORIZONTAL_ALIGNMENT_CENTER, 0); nw = UIKit.measure(t, 17)
	_bars(x0, y0, w, p, nw)
	if click: return   # that card's own words lie over the hotbar
	if p.mv:
		var ml: String = p.mv.hud_line()
		if ml != "": _txt(Vector2(V.x / 2.0, y0 - 118 - _up), ml, 14, Color("#e8f6ff"), HORIZONTAL_ALIGNMENT_CENTER, 0)
	g.mounts.hud_draw(self, V - Vector2(0, _up))
	var tl: String = g.transport.hud_line()
	if tl != "": _txt(Vector2(V.x / 2.0, V.y - 140 - _up), tl, 15, Color("#ffe8c0"), HORIZONTAL_ALIGNMENT_CENTER, 0)
	_spell_bar(V, y0, p)


## stamina and mana over the hotbar, EXP under them with your level and magic power (rBarsTick, #67's magic tag). nw: how wide the
## chosen slot's name over them is just now
func _bars(x0: float, y0: float, w: float, p, nw: float) -> void:
	var bw := w / 2.0 - 4.0
	var sr := Rect2(x0, y0 - 30, bw, 10)
	var mr := Rect2(x0 + bw + 8, y0 - 30, bw, 10)
	for pair in [[sr, p.stam / max(1.0, p.stam_max()), Color("#e84a4a") if p.exh else Color("#c8e04a"), "Stamina %d/%d" % [roundi(p.stam), roundi(p.stam_max())]],
			[mr, p.mana / max(1.0, p.mana_max()), Color("#5a9aff"), "Mana %d/%d" % [roundi(p.mana), roundi(p.mana_max())]]]:
		var r: Rect2 = pair[0]
		UIKit.card(self, r, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(r.position + Vector2(1, 1), Vector2((r.size.x - 2) * clamp(pair[1], 0.0, 1.0), r.size.y - 2)), pair[2])
		_txt(r.position + Vector2(4, -3), pair[3], 11, Color(1, 1, 1, 0.75))
	var K := Skills.sk(g)
	var need := Skills.xp_need(int(K.L))
	var xr := Rect2(x0, y0 - 15, w, 5)
	UIKit.card(self, xr, Color(0, 0, 0, 0.6))
	draw_rect(Rect2(xr.position, Vector2(xr.size.x * clamp(float(K.xp) / need, 0.0, 1.0), xr.size.y)), Color("#7de07d"))
	var lt := "Level %d" % K.L
	if int(K.pts) > 0: lt += " · %d point%s (%s)" % [K.pts, "" if int(K.pts) == 1 else "s", Final.key_name("inv")]
	var Vy := size.y
	var mt := "·  ✦ Magic ×%.2f" % Skills.mag_pow(g)
	var z := UIKit.fit_size(lt + mt, x0 - 42.0, 14)   # both beside the hotbar, however narrow the page
	_txt(Vector2(24, Vy - 62), lt, z, Color("#7de07d"))
	_txt(Vector2(34 + UIKit.measure(lt, z), Vy - 62), mt, z, Color("#7ab4ff"))
	for f in ([] if click else g.xp_fl):
		var a: float = clamp(1.6 - f.t, 0.0, 1.0)
		var xt := "+%d EXP" % f.n
		_txt(Vector2(x0 + w * 0.5 + ((nw + UIKit.measure(xt, 14)) / 2.0 + 14.0 if nw > 0.0 else 0.0), y0 - 50 - _up - f.t * 12), xt, 14, Color(0.49, 0.88, 0.49, a), HORIZONTAL_ALIGNMENT_CENTER, 0)   # beside that name


## your lost belongings: how long they have and which way they lie
func _graves(V: Vector2) -> void:
	var L: Array = g.graves.lines()
	var y := _gy
	for o in L:
		var c := Color("#9ae8ff")
		if o.blink and int(Time.get_ticks_msec() / 400) % 2 == 0: c = Color("#ff9a7a")
		_txt(Vector2(24, y), o.t, 14, c)
		if o.a != null:
			var tx: float = 24 + UIKit.measure(o.t, 14) + 16
			var cc := Vector2(tx, y - 5)
			var d := Vector2(0, -7).rotated(-float(o.a))
			draw_line(cc - d, cc + d, c, 2.0)
			draw_line(cc + d, cc + d * 0.2 + d.orthogonal() * 0.6, c, 2.0)
			draw_line(cc + d, cc + d * 0.2 - d.orthogonal() * 0.6, c, 2.0)
		y += 20
	_gy = y if not L.is_empty() else 0.0


## the spell bar: shows above the hotbar while you hold a wand (rSpellBar)
func _spell_bar(V: Vector2, y0: float, p) -> void:
	var H := Wands.held(p)
	if H.is_empty(): return
	var w: Dictionary = H.w
	var n := Wands.slots(w)
	var bw := 64.0; var bh := 54.0
	var x := V.x / 2.0 - (n * (bw + 5) - 5) / 2.0; var y := y0 - 50 - bh
	for i in n:
		var r := Rect2(x + i * (bw + 5), y, bw, bh)
		var gm = w.sock[i] if i < w.sock.size() else null
		UIKit.well(self, r, 0.8)
		draw_rect(r, Color(Wands.RGEM[gm.sk][1]) if gm != null else Color("#3e3124"), false, 2.0)
		_txt(r.position + Vector2(4, 12), str(i + 1), 11, Color("#ffcf6a"))
		if gm != null:
			draw_texture_rect(ItemArt.soft(Wands.gem_icon(gm)), Rect2(r.position + Vector2(bw / 2 - 13, 3), Vector2(26, 26)), false)
			var nm: String = Wands.spell_of(gm)[0]
			_txt(Vector2(r.get_center().x, r.end.y - 6), nm, 10 if nm.length() < 12 else 8, Color("#efe6d6"), HORIZONTAL_ALIGNMENT_CENTER, 0)
			var cd := Wands.cd_left(w, i)
			if cd > 0.0:
				draw_rect(r, Color(0, 0, 0, 0.62))
				_txt(r.get_center() + Vector2(0, 5), "%.1f" % cd, 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 0)
			elif p.mana < Wands.mana_cost(g, gm): draw_rect(r, Color(0.1, 0.2, 0.6, 0.35))
		else: _txt(Vector2(r.get_center().x, r.end.y - 8), "empty", 10, Color("#6a6474"), HORIZONTAL_ALIGNMENT_CENTER, 0)
