class_name SimWatch
extends RefCounted
## What a simulated player writes down by itself (tests/sim/bot.gd holds it and calls tick once a frame): every message, tip,
## banner, prompt and tracker line, pages and how long they stood open, fights, blows and deaths, levels, places, long
## stretches where nothing happens, walls it stands in, slow frames, numbers that make no sense, and quests that stay undone.

const DULL := 75.0       # seconds with no fight, no talk, no find and no new place
const SLOW := 100.0      # ms of the main thread's own time in one frame
const QUEST := 480.0     # a step of a quest that stays undone this long

var b                    # the player
var g
var p: Player
var hurt_by = null       # who hurt you last (may be freed)
var hurt_t := -99.0
var rolls := 0
var deaths := 0
var kills := 0
var slowest := 0.0
var deepest := 0
var mem := 0.0


func _init(bot) -> void:
	b = bot; g = bot.g; p = bot.p
	_hp = p.hp; _coins = p.coins


var _last := 0.0         # when something last happened
var _walked := 0.0       # metres since
var _at := Vector2.INF
## something happened: what went before it was dull if it was long
func did(what: String) -> void:
	var s: float = b.now - _last
	if s > DULL and b.now > 5.0: b.note("dull", "%d s and %d m with nothing happening, until: %s" % [roundi(s), roundi(_walked), what], {"secs": roundi(s), "metres": roundi(_walked), "doing": _was_doing})
	_last = b.now; _walked = 0.0
	if b.doing != "": _was_doing = b.doing
var _was_doing := ""


var _once := {}
func once(k: String) -> bool:
	if _once.has(k): return false
	_once[k] = true
	return true


func tick(dt: float) -> void:
	_frame()
	_words()
	_pages()
	_blows()
	_health()
	_places(dt)
	_quests()
	_minute()


# ---------------------------------------------------------------- words on the screen

var _msgs := {}          # words -> when they were last written down
func _new(kind: String, s: String, gap := 20.0) -> bool:
	if s == "": return false
	var k := kind + s; var was: float = _msgs.get(k, -999.0)
	_msgs[k] = b.now
	if b.now - was < gap: return false
	b.note(kind, s)
	return true


var _queue := {}         # lines for the middle of the screen: words -> since when they wait for their turn (-1: shown)
## at most three stand there at a time, the rest wait, and with too many waiting the oldest go: which came late, and which never
func _turns() -> void:
	var there := {}
	for m in g.msgs:
		if m.get("feed", false): continue
		var s := str(m.t); there[s] = true
		var t: float = _queue.get_or_add(s, b.now)
		if t < 0.0 or there.size() > 3: continue
		if b.now - t > 4.0: b.note("late", s, {"secs": snappedf(b.now - t, 0.1)})
		_queue[s] = -1.0
	for s in _queue.keys():
		if there.has(s): continue
		if _queue[s] >= 0.0 and not g.in_title: b.note("unseen", s, {"secs": snappedf(b.now - _queue[s], 0.1)})
		_queue.erase(s)


var pops := {}           # words that floated up: how often
var _pop_ids := {}
var _lines := []
func _words() -> void:
	for m in g.msgs: _new("say", str(m.t), 8.0)
	_turns()
	if g.in_title: return
	_new("prompt", b.prompt)
	for f in g.fx:   # words that float up over the foes; the ones about you stand by the crosshair (Perfect dodge, Blocked, Spikes!)
		if f.kind != "num" or f.t > 0.06 or not is_instance_valid(f.node) or str(f.node.text).to_lower() == str(f.node.text).to_upper(): continue
		var id: int = f.node.get_instance_id()
		if _pop_ids.has(id): continue
		_pop_ids[id] = true; pops[f.node.text] = int(pops.get(f.node.text, 0)) + 1
	for q in g.feel.words: if not q.has("seen"): q.seen = true; pops[q.txt] = int(pops.get(q.txt, 0)) + 1
	if g.hints.cur != "": _new("tip", g.hints.text(g.hints.cur))
	if g.gates and g.gates.banner_t > 0.0: _new("banner", str(g.gates.banner))
	if Engine.get_process_frames() % 15 == 0:
		var L: Array = g.story.lines().map(func(q): return "%s: %s" % [q[0], q[1]])
		for s in L:
			if not s in _lines: _new("tracker", s, 1.0)
		_lines = L


## words that lie on other words, or run out of their page (UIKit finds them for --uifittest), each pair once, and only what
## stays so for half a second: a page finds its size in its first frames. The play screen has no edge to run past
func clash(over: Array, out: Array, pg: String) -> void:
	for s in over.map(str) + out.filter(func(q): return b.g.hud == null or q.who != str(b.g.hud.name)).map(func(q): return "'%s' runs past the edge of %s" % [str(q.s).left(60), q.who]):
		var two: PackedStringArray = s.split(" over ")
		if two.size() == 2 and two[0] == two[1]: continue   # (words drawn twice, for their shadow)
		var k := _num.sub(s, "#", true); var T: Array = _over.get_or_add(k, [b.now, b.now])
		if b.now - T[1] > 0.4: T[0] = b.now
		T[1] = b.now
		if b.now - T[0] >= 0.5 and _clashes < 60 and once("clash " + k): _clashes += 1; b.note("clash", s, {"page": _page if pg != "" and _page.begins_with(pg) else pg})
var _over := {}          # such a pair -> [since when, last seen]
var _clashes := 0
var _num := RegEx.create_from_string("[0-9]+")


var _page := ""
var _page_t := 0.0
func _pages() -> void:
	var pg: String = b.page()
	if pg == "stations": pg += ":" + str(g.stations.mode)
	if pg == _page: return
	if _page != "" and _page != "title": b.note("page", _page, {"secs": snappedf(b.now - _page_t, 0.1)})
	_page = pg; _page_t = b.now
	if pg != "": did("opens " + pg)


# ---------------------------------------------------------------- fights

var _foes := {}          # foe -> what has passed between you: {name, lv, t0, hp0, given, taken, lost, pots, e}
var _hps := {}           # foe -> its health a frame ago
var _blowl: Array = []   # blows taken lately: {t, by, lv, lost, dist, how}


func lv(e) -> int: return maxi(1, int(e.get_meta("lv", g.floor_n)))


## it takes this one on (or is taken on)
func met(e) -> void:
	if e.ai == "spawner": did("breaks a spawner"); return
	var id: int = e.get_instance_id()
	if _foes.has(id): return
	_foes[id] = {"name": str(e.m.name), "body": str(e.m.get("body", "")), "lv": lv(e), "t0": b.now, "hp0": float(e.hp), "given": 0, "taken": 0, "lost": 0.0, "pots": p.potions, "boss": bool(e.m.get("boss", false)), "last": b.now, "e": e, "rolls": rolls, "with": _with()}
	did("fights " + str(e.m.name))


var _kills := 0
func _blows() -> void:
	var fell: bool = p.kills > _kills; _kills = p.kills   # whoever has left the list this frame was killed
	var dies: bool = (g.death_t > 0.0 or g.over) and not _dead   # (you went down for a moment first: by now you are in Aldmoor)
	if dies: _last_foes = _foes.duplicate()
	var bite := clampf(0.1 * float(b._weapon().get("dmg", 1.0)), 0.4, 2.0) if b._weapon() != null else 0.4   # (less in one frame is fire or poison at work)
	# what you did to them
	for e in g.enemies:
		if not is_instance_valid(e) or e.dormant or e.ai == "spawner": continue
		var id: int = e.get_instance_id(); var was: float = _hps.get(id, e.hp)
		if e.hp < was - bite and b.dist(e.x, e.z) < 32.0 and (_foes.has(id) or b.now - _click_t() < 2.0):
			met(e)
			var F0: Dictionary = _foes[id]; F0.big = maxf(float(F0.get("big", 0.0)), was - e.hp)   # (a tenth of your best blow or less is fire at work)
			if was - e.hp > float(F0.big) * 0.1 and b.now - float(F0.get("struck", -9.0)) > 0.12: F0.given += 1; F0.struck = b.now; F0.with = _with()
			_foes[id].last = b.now
		_hps[id] = e.hp
		if _foes.has(id): _foes[id]["hp"] = e.hp
	for id in _foes.keys():
		var F: Dictionary = _foes[id]
		var there: bool = is_instance_valid(F.e) and F.e.hp > 0.0 and F.e in g.enemies
		if there and b.now - float(F.last) < 25.0: continue
		var won: bool = not there and (fell or (is_instance_valid(F.e) and F.e.hp <= 0.0))
		if won: kills += 1; F.given += 1; F.last = b.now   # (the last blow: it was off the list before anyone saw its health fall)
		if F.given > 0 or F.taken > 0:
			b.note("fight", "%s %s" % ["felled" if won else ("lost to" if dies else "left"), F.name], (_fell() if dies else {}).merged({"foe": F.name, "body": F.body, "foe_lv": F.lv, "boss": F.boss, "won": won, "secs": snappedf(float(F.last) - float(F.t0), 0.1),
				"given": F.given, "taken": F.taken, "lost": snappedf(float(F.lost) / maxf(1.0, p.max_hp), 0.01), "potions": maxi(0, int(F.pots) - p.potions), "rolls": rolls - int(F.rolls), "foe_hp": roundi(F.hp0), "with": F.with}))
		_foes.erase(id)
	if _hps.size() > 600: _hps = {}


## where you fell, for a line that is written when you are in Aldmoor already
func _fell() -> Dictionary: return {"place": _place, "x": snappedf(_me.x, 0.1), "z": snappedf(_me.y, 0.1)}
var _last_foes := {}     # whom you were fighting when you fell


## the weapon in hand: its name and what a blow of it does before anything else counts
func _with() -> String:
	var w = b._weapon()
	return "%s (%s a blow, every %.2f s)" % [DB.full_name(w), roundi(float(w.get("dmg", 0.0))), float(w.get("cd", 0.0))] if w != null else "bare hands"


func _click_t() -> float: return b.now if p.swing > 0.0 or p.lswing > 0.0 else _fired
var _fired := -99.0


var _hp := 0.0
var _dead := false
var _near: Array = []    # who was near a frame ago: [name, level, x, z] (when you die the place is gone in the same frame)
var _me := Vector2.ZERO  # ... and where you stood
var _sick := ""          # ... and whether you burned or were poisoned
func _health() -> void:
	if p.swing > 0.0 or p.lswing > 0.0: _fired = b.now
	if g.in_title: _hp = p.hp; return
	if is_nan(p.hp) or is_nan(p.x) or is_nan(p.z) or p.coins < 0 or is_nan(p.stam) or is_nan(p.mana):
		if once("nan"): b.note("bad", "a number that makes no sense: health %s, at %s, %s, coins %s, stamina %s, mana %s" % [p.hp, p.x, p.z, p.coins, p.stam, p.mana])
	var died: bool = g.death_t > 0.0 or g.over
	var lost := _hp - p.hp
	if died and not _dead: lost = _hp   # the last blow: health is full again by now
	b.low = minf(b.low, 0.0 if died and not _dead else p.hp / p.max_hp)
	# whose mark on the HUD is new this frame (it points at who struck)
	var by = null; var a = null
	for h in g.feel.hurts:
		if h.m >= 0.88: a = h.a
	if a != null:
		var bd := 0.06
		for e in g.enemies:
			if not is_instance_valid(e) or e.ai == "spawner": continue
			var d := absf(wrapf(atan2(e.z - p.z, e.x - p.x) - float(a), -PI, PI))
			if d < bd: bd = d; by = e
	var was: Array = []
	if a != null and by == null:
		for q in _near:
			if absf(wrapf(atan2(q[3] - _me.y, q[2] - _me.x) - float(a), -PI, PI)) < 0.15: was = q
	_near = g.enemies.filter(func(e): return is_instance_valid(e) and b.dist(e.x, e.z) < 24.0).map(func(e): return [str(e.m.name), lv(e), e.x, e.z])
	var me := _me; _me = Vector2(p.x, p.z)
	if not died and g.dying < 0.0: _sick = "burning" if p.burn > 0.0 else ("poison" if p.pT > 0.0 else "")   # (as you go down it is over in the same frame)
	if lost > 0.05 and (not died or not _dead):
		var how := "a blow"; var who := "?"; var fl := 0; var far := 0.0
		if by != null:
			who = str(by.m.name); fl = lv(by); far = b.dist(by.x, by.z)
			how = "struck" if far < 2.6 else "shot from %d m" % roundi(far)
			met(by); _foes[by.get_instance_id()].taken += 1; _foes[by.get_instance_id()].lost += lost; _foes[by.get_instance_id()].last = b.now
		elif not was.is_empty():
			who = was[0]; fl = was[1]; far = Vector2(was[2], was[3]).distance_to(me)
			how = "struck" if far < 2.6 else "shot from %d m" % roundi(far)
		elif a != null: how = "a shot of one that is gone"
		elif _sick != "": how = _sick; who = how
		elif g.dun != null and g.extras.traps.any(func(q): return int(q.x) == int(p.x) and int(q.z) == int(p.z)): how = "spikes"; who = "spikes"
		elif p.swim: how = "drowning"; who = "the water"
		if lost > 0.6 or by != null or died:
			_blowl.append({"t": snappedf(b.now, 0.1), "by": who, "lv": fl, "lost": snappedf(lost, 0.1), "far": snappedf(far, 0.1), "how": how})
			hurt_t = b.now
			if by != null: hurt_by = by
			if by != null: did("struck by " + who)
	while not _blowl.is_empty() and b.now - float(_blowl[0].t) > 10.0: _blowl.pop_front()
	if died and not _dead: _me = me; _death(); _me = Vector2(p.x, p.z)
	_dead = died
	_hp = p.hp


func _death() -> void:
	deaths += 1; b.dead_now = true
	var last: Dictionary = _blowl[-1] if not _blowl.is_empty() else {"by": "?", "lv": 0, "how": "?"}
	var F := {}
	for id in _last_foes:
		if _last_foes[id].name == last.by and (F.is_empty() or _last_foes[id].t0 < F.t0): F = _last_foes[id]
	b.note("death", "%s (level %s) at level %d, %s: %s" % [last.by, last.lv, int(Skills.sk(g).get("L", 1)), last.how, " ".join(g.death_msg)], _fell().merged({"by": last.by, "by_lv": last.lv, "how": last.how, "fight_secs": snappedf(b.now - float(F.get("t0", b.now)), 0.1),
		"blows": _blowl.duplicate(), "max_hp": roundi(p.max_hp), "potions": p.potions, "where": _place, "doing": b.doing, "text": g.death_msg, "foe_left": snappedf(float(F.get("hp", 0.0)) / maxf(1.0, float(F.get("hp0", 1.0))), 0.01)}))
	did("dies"); _blowl = []


# ---------------------------------------------------------------- places, finds and nothing at all

var _place := ""
var _coins := 0
var _things := 0
var _been := {}
var _wall_t := 0.0
var _lv := 1
func _places(dt: float) -> void:
	var at := Vector2(p.x, p.z)
	if _at != Vector2.INF and at.distance_to(_at) < 3.0: _walked += at.distance_to(_at)
	_at = at
	if Engine.get_process_frames() % 5 != 0 or g.in_title: return
	var pl: String = b.place()
	if pl != _place:
		_place = pl
		b.note("place", pl, {"new": not _been.has(pl)})
		if not _been.has(pl): _been[pl] = true; did("a new place: " + pl)
	if g.in_depths(): deepest = maxi(deepest, g.floor_n)
	var n: int = p.bag.size() + p.hot.filter(func(it): return it != null).size() + p.potions
	if p.coins > _coins or n > _things: did("finds something")
	_coins = p.coins; _things = n
	var L := int(Skills.sk(g).get("L", 1))
	if L > _lv and _lv > 0: b.note("level", "level %d" % L); did("a new level")
	_lv = L
	# in a wall, or outside of everything
	var shut: bool = b.way.known(p.x, p.z) and g.dun.is_wall(p.x, p.z) if g.in_wild else g.dun.is_wall(p.x, p.z)
	_wall_t = _wall_t + dt * 5.0 if shut and p.jy <= 0.0 and not g.transport.busy() else 0.0
	if _wall_t > 1.0 and once("wall %d %d %s" % [int(p.x), int(p.z), pl]): b.note("in_wall", "stands in something solid", {"map": b.way.picture(at)})


# ---------------------------------------------------------------- quests

var _step := {}          # quest line -> since when it stands so
func _quests() -> void:
	if Engine.get_process_frames() % 150 != 0 or g.in_title: return
	var new := {}
	for s in _lines:
		new[s] = _step.get(s, b.now)
		if b.now - float(new[s]) > QUEST and once("quest " + s): b.note("quest_stuck", "still undone after 8 minutes: %s" % s, {"doing": b.doing})
	_step = new


# ---------------------------------------------------------------- the machine

var _cpu := 0.0
var _real := 0
var _min := 0.0
var _exp := 0.0
static func cpu_ms() -> float:   # the main thread's own time, so that a crowded machine doesn't look like a slow game
	var f := FileAccess.open("/proc/self/schedstat", FileAccess.READ)
	return float(f.get_line().get_slice(" ", 0)) / 1e6 if f != null else float(Time.get_ticks_usec()) / 1000.0


static func faults() -> int:   # pieces of memory that had to be read back from disk: a machine out of memory, not a slow game
	var f := FileAccess.open("/proc/self/stat", FileAccess.READ)
	return int(f.get_line().get_slice(") ", 1).get_slice(" ", 9)) if f != null else 0


func _frame() -> void:
	var c := cpu_ms(); var r := Time.get_ticks_msec()
	if _real > 0:
		var ms := c - _cpu
		slowest = maxf(slowest, ms)
		if ms > SLOW and not g.in_title:
			var n := faults()
			b.note("slow", "a frame of %d ms: %s" % [roundi(ms), b.doing], {"ms": roundi(ms), "real": r - _real, "page": _page, "since_place": snappedf(b.now - _changed, 0.1), "from_disk": n - _faults})
			_faults = n
	_cpu = c; _real = r
	if b.visits != _vis: _vis = b.visits; _changed = b.now
var _vis := 0
var _changed := 0.0
var _faults := 0


func _minute() -> void:
	if b.now - _min < 60.0: return
	_min = b.now
	var K := Skills.sk(g)
	var f := FileAccess.open("/proc/self/statm", FileAccess.READ)
	mem = float(f.get_line().get_slice(" ", 1)) * 4096.0 / 1048576.0 if f != null else 0.0
	b.note("minute", "%d min" % roundi(b.now / 60.0), {"exp": int(K.get("xp", 0)), "potions": p.potions, "bag": p.bag.size(), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), "mb": roundi(mem), "foes": g.enemies.size(), "doing": b.doing, "max_hp": roundi(p.max_hp), "stats": {"def": snappedf(float(p.st.get("def", 0.0)), 0.1)}})


## the last line of the run
func summary() -> Dictionary:
	did("the end")
	var T: Dictionary = b.tally
	return {"minutes": snappedf(b.now / 60.0, 0.1), "deaths": deaths, "kills": kills, "deepest": deepest, "stuck": T.get("stuck", 0), "gave_up": T.get("gave_up", 0), "dull": T.get("dull", 0), "slow": T.get("slow", 0), "slowest": roundi(slowest), "mb": roundi(mem), "rolls": rolls, "pops": pops,
		"weapon": DB.full_name(p.right()) if p.right() != null else "fists", "max_hp": roundi(p.max_hp)}
