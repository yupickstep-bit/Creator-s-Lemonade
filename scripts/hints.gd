class_name Hints
extends Node
## Hints for new players (owner, 21 Dec 2026): a one-line tip the first time each thing comes up (a foe, a blow,
## the bag, a level, shops, talking, the map, mounts, skills, lemonade, gates, swimming). Each shows once per
## character: what was shown is kept in prog.hints.seen (new key, additive; prog is saved per character); a tip about a
## page you have found by yourself counts as shown. Tips wait while a menu is open and queue one at a time; the setting
## "hints" turns them off. Text and numbers: data/hints.json. The HUD draws the current tip (draw). A character from
## before this, loaded at "seasoned_level" or more, starts with every tip seen.

var g
var D: Dictionary = {}
var cur := ""          # the tip on screen, or ""
var t := 0.0           # how long it has been up
var gap := 0.0         # quiet time before the next one
var queue: Array = []  # tips waiting their turn
var play_t := 0.0      # seconds played since this character came in (for the bag tip)
var _poll := 0.0
var _bag0 := -1
var _prog = null       # the prog dictionary we last looked at


func _ready() -> void:
	D = load_data()


static func load_data() -> Dictionary:
	var f := FileAccess.open("res://data/hints.json", FileAccess.READ)
	if f == null: return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


func num(k: String, def: float) -> float: return float(D.get(k, def))


func on() -> bool: return Settings.val("hints") != false


## the character's record: {seen: {id: true}}. An older save without one starts fresh, or all seen for a seasoned character.
func S() -> Dictionary:
	if not (g.prog is Dictionary): return {"seen": {}}
	if not (g.prog.get("hints") is Dictionary):
		var seen := {}
		if int(Skills.sk(g).get("L", 1)) >= int(num("seasoned_level", 4)):
			for k in (D.get("list", {}) as Dictionary): seen[k] = true
			seen.erase("powers")   # new to everybody (Dec 2026)
		g.prog.hints = {"seen": seen}
	var H: Dictionary = g.prog.hints
	if not (H.get("seen") is Dictionary): H.seen = {}
	return H


func seen(id: String) -> bool: return (S().seen as Dictionary).has(id)


## the tip's words, each {key:<name>} as the key or button you press for it (Final.NAMES)
func text(id: String) -> String: return Final.keys(str((D.get("list", {}) as Dictionary).get(id, {}).get("t", "")))


## something came up: show its tip if this character hasn't seen it
func want(id: String) -> void:
	if not on() or id == cur or queue.has(id) or not (D.get("list", {}) as Dictionary).has(id) or seen(id): return
	queue.append(id)
	var O: Array = D.get("order", [])
	queue.sort_custom(func(a, b): return O.find(a) < O.find(b))


## a new character or a load: forget the old queue
func reset() -> void:
	cur = ""; t = 0.0; gap = num("start_s", 3.0); queue = []; play_t = 0.0; _bag0 = -1


## while you play (no menu, mouse held by the game)
func playing() -> bool:
	if g == null or g.in_title or g.over or g.player == null or _page(): return false
	if (g.transport != null and g.transport.busy()) or _card(): return false
	return Player.mouse_on()


## a page is open: a tip that is up waits too, or it stands there half behind it
func _page() -> bool: return g.talk_ui.visible or g.inv.visible or g.stations.visible or g.book.visible or g.worldmap.visible or g.settings_ui.busy()


## a gate's clear screen is up, where the tips stand, or the card that says you died: they wait
func _card() -> bool: return g.death_t > 0.0 or (g.gates != null and g.gates.card_t > 0.0)


## the page a tip tells you to open is open: it has nothing left to say
func _found() -> void:
	var id := "bag" if g.inv.visible else ""
	if g.stations.visible: id = "shop" if g.stations.mode in D.get("shop_keys", []) else str({"grace": "level", "skills": "skills"}.get(g.stations.mode, ""))
	if id == "": return
	S().seen[id] = true; queue.erase(id)
	if cur == id: cur = ""; gap = num("gap_s", 1.2)


func _process(dt: float) -> void:
	if g == null or g.in_title or not (g.prog is Dictionary): return
	if not is_same(g.prog, _prog): _prog = g.prog; reset()   # a new game or a load brings this character's prog
	if not on() or g.dying >= 0.0:   # (going down: what waits is about the place you leave)
		cur = ""; queue = []; return
	_found()
	if not playing(): return
	play_t += dt
	_poll -= dt
	if _poll <= 0.0:
		_poll = 0.25
		look()
	if cur != "":
		t += dt
		if t >= num("show_s", 7.5): cur = ""; gap = num("gap_s", 1.2)
		return
	gap -= dt
	if gap > 0.0 or queue.is_empty(): return
	cur = queue.pop_front(); t = 0.0
	S().seen[cur] = true   # shown once: kept with the character's progress


## what is around you now
func look() -> void:
	var p = g.player
	# talking, shops
	if g.talk_target() != null: want("talk")
	var st = null
	if g.in_town: st = g.town.near_station()
	elif g.in_wild and g.roads != null: st = g.roads.near_station()
	if st != null and str(st.get("key", "")) in (D.get("shop_keys", []) as Array): want("shop")
	# the bag: your first pickup, or after a while
	var bn: int = p.bag.size()
	if _bag0 >= 0 and bn > _bag0: want("bag")
	_bag0 = bn
	if play_t > num("bag_after_s", 75.0): want("bag")
	# the wild and its map
	if g.in_wild and not g.in_cave and not seen("map") and SafeZone.at(g, p.x, p.z, -SafeZone.pad()).is_empty() and not Aldmoor.in_ward(g, p.x, p.z): want("map")   # not inside a town's walls, nor just outside Aldmoor's
	# a foe close by; a blow taken
	if not g.in_town:
		var fr := num("foe_r", 16.0)
		for e in g.enemies:
			if is_instance_valid(e) and e.hp > 0.0 and Vector2(e.x - p.x, e.z - p.z).length() < fr: want("attack"); break
	if p.hurt > 0.05 and not g.in_town: want("dodge")
	# levels and skills
	var K := Skills.sk(g)
	if int(K.get("L", 1)) >= 2:
		want("level"); want("skills")
	if g.powers.owned().is_empty() and g.powers.ui.invites(): want("powers")
	# lemonade in the satchel
	var LB = (g.prog.get("lemon", {}) as Dictionary).get("bag", {}) if g.prog.get("lemon") is Dictionary else {}
	if LB is Dictionary:
		for k in LB:
			if int(LB[k]) > 0: want("lemon"); break
	# mounts
	if g.in_wild and g.mounts != null:
		if g.mounts.near_w != null: want("ride")
		else:
			for w in g.mounts.list:
				if not w.mine and Vector2(w.x - p.x, w.z - p.z).length() < num("mount_r", 14.0): want("ride"); break
	# gates
	if g.in_wild and g.gates != null:
		if g.gates.near_gate != null: want("gate")
		else:
			var GL = (g.prog.get("gate", {}) as Dictionary).get("list", []) if g.prog.get("gate") is Dictionary else []
			for q in GL:
				if q is Dictionary and str(q.get("state", "")) == "open" and Vector2(float(q.x) - p.x, float(q.z) - p.z).length() < num("gate_r", 45.0): want("gate"); break
	if p.swim: want("swim")


## the tip's (last) baseline: low in the middle, lifted over the lines drawn there while you ride, tame, travel or climb
func top_y(V: Vector2) -> float:
	var busy: bool = (g.mounts != null and g.mounts.riding()) or (g.transport != null and g.transport.hud_line() != "") \
		or (g.player != null and g.player.mv != null and g.player.mv.hud_line() != "") or (g.base != null and g.base.on)
	return V.y - (236.0 if busy else 150.0) - g.hud._up


const SIZE := 17


## [the middle of its plate, the widest its text may be]: the middle of the page, or the centre lines' own column (Hud.msg_box) where a
## long quest list on a small page comes down this far
func _col(V: Vector2) -> Vector2:
	var w := minf(V.x - 80.0, 760.0); var q: Rect2 = g.story.box if g.story != null else Rect2()
	if q.has_area() and q.position.x < (V.x + w) / 2.0 + 20.0 and q.end.y > top_y(V) - 60.0: return g.hud.msg_box(V)
	return Vector2(V.x / 2.0, w)


func _lines(V: Vector2) -> PackedStringArray:
	var s := "Tip: " + text(cur)
	var mw := _col(V).y
	return UIKit.wrap_lines(s, mw, SIZE) if UIKit.measure(s, SIZE) > mw else PackedStringArray([s])


func _y(V: Vector2, L: PackedStringArray) -> float:
	return top_y(V) - float(L.size() - 1) * (SIZE + UIKit.n("font", "line_gap", 5))


## where the tip's plate stands now, or an empty rect: the HUD keeps its lines and notices clear of it
func plate_rect(V: Vector2) -> Rect2:
	if cur == "" or not on() or _card() or _page(): return Rect2()
	var L := _lines(V)
	return UIKit.plate_rect(_col(V).x, _y(V, L), L, SIZE)


## the tip on screen, low in the middle on a wood plate (called from the HUD's _draw)
func draw(ci: CanvasItem, V: Vector2) -> void:
	if cur == "" or not on() or _card() or _page(): return
	var fd := num("fade_s", 0.6)
	var a := clampf(minf(t / fd, (num("show_s", 7.5) - t) / fd), 0.0, 1.0)
	var size := SIZE
	var L := _lines(V)
	var x := _col(V).x; var y := _y(V, L)
	UIKit.plate(ci, x, y, L, size, a)
	for ln in L:
		var w := UIKit.measure(ln, size)
		UIFont.text(ci, Vector2(x - w / 2.0, y), ln, size, Color(1.0, 0.89, 0.62, a))
		y += size + UIKit.n("font", "line_gap", 5)
