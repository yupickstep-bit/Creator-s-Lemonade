extends Node
## The 22 missions that earn a power (owner, 23 Dec 2026). Twenty are begun by asking somebody who already works in the
## game (TalkUI puts the question among the things you can say) or by reading a sign; the two secret ones need no start.
## Stories, places, words and numbers: data/power_missions.json. Here: what counts, the tracker's lines, the signs, and
## the two you fight yourself: Sergeant Ketteridge, bare hands only, and your own shadow.
##
## What the game writes down anyway is read from there, so what you did before counts too. What nobody wrote down is
## counted here from the first day, begun or not, for each character (prog.powers):
##   c  a mission's id: how many of it · k: foes by the kind of weapon they fell to · sip: lemonades drunk and falls ·
##      tb: what you had drunk when you first walked into each gate · shadow: the night it last got up · seed: 1
##   m  the missions you have begun, id: {o: when it last moved, a number that grows}

static var D := {}   # data/power_missions.json

var P                    # Powers
var g
var foe = null           # the sergeant or your shadow: on the way, fighting, or on the way home
var fight := {}          # that fight: {id, ph: come up on off, t, at, path, mesh, fit}
var _t := 0.0
var _own = null          # whose counters these are
var _gate := ""          # the gate you are in
var _deaths := 0         # what the world's own books said last (its characters share them)
var _lemons := 0
var _master := ""        # the gate whose master fell with your hand in it
var _told := ""          # the gate you were told no longer counts
var _last := {}          # how far each mission was when last looked at
var _signs := {}         # sign id -> its node
var _rows: Array = []    # the tracker's lines


func _init() -> void:
	if D.is_empty(): D = JSON.parse_string(FileAccess.get_file_as_string("res://data/power_missions.json"))


func tick(dt: float) -> void:
	if foe != null: _fight(dt)
	_t -= dt
	if _t <= 0.0 or str(g.gates.inside.get("id", _gate)) != _gate:
		_t = float(D._tune.look_s); _look()


## you changed place: no sign and no fight comes along (Powers.on_clear)
func clear() -> void:
	for id in _signs: _signs[id].queue_free()
	_signs = {}; _gone(); _t = 0.0


# ---------------------------------------------------------------- where each mission stands

func n(k: String) -> int: return int(P.S().c.get(k, 0))
func begun(id: String) -> bool: return P.S().m.has(id)
func done(id: String) -> bool: return P.rank(id) > 0
func secret(id: String) -> bool: return Powers.R[id].get("secret", 0) != 0


## one more of what a mission asks for
func add(id: String) -> void:
	if not g.myth.creative(): P.S().c[id] = n(id) + 1


## a mission with two steps has two of each thing in its row: which one you are on
func step(id: String) -> int:
	var q = D.missions[id].need
	return 1 if q is Array and _count(id, 0) >= int(q[0]) else 0


func _row(id: String, k: String):
	var v = D.missions[id].get(k, "")
	return v[step(id)] if v is Array else v


func need(id: String) -> int: return int(_row(id, "need"))
func have(id: String) -> int: return _count(id, step(id))


func _count(id: String, st: int) -> int:
	match id:
		"thousand_hands" when st == 0: return int(g.spec.C("ukill"))
		"limit_break" when st == 0: return P.owned().filter(func(q): return P.rank(q) >= 5).size()
		"wolf_pack": return int(g.spec.C("tame"))
		"stone_sentinels": return int(g.spec.F("puz"))
		"lemon_rush": return g.lemon.done_n()
		"living_weapon": return maxi(int(g.prog.get("forgeStats", {}).get("made", 0)), g.prog.get("forgeJ", {}).size())
		"ghost_walk": return int(g.prog.get("best", 0))
		"golden_fist": return maxi(g.player.coins, n(id))
		"blade_storm": return P.S().c.get("k", {}).values().filter(func(x): return int(x) >= int(D.missions[id].each)).size()
		"wild_card": return P.owned().size()
	return n(id)


## a mission begins: from now on it is in the tracker, and yours the moment it is met
func begin(id: String) -> void:
	if done(id) or begun(id): return
	P.S().m[id] = {"o": _order()}; _t = 0.0
	g.say(_say(id, D.words.new), _col(id))


func _order() -> int:
	var k := 0
	for q in P.S().m.values(): k = maxi(k, int(q.o))
	return k + 1


## four times a second (and at once when you walk into a gate, or when a mission begins)
func _look() -> void:
	var c: Dictionary = P.S().c; var p = g.player
	var fell := int(g.life.get("deaths", 0)); var drunk := int(g.life.get("lemon_drunk", 0))
	if not is_same(_own, P.S()):   # another character, or another save
		_own = P.S(); _last = {}; _master = ""; _told = ""; _deaths = fell; _lemons = drunk
		_seed()
	c.sip = n("sip") + maxi(0, fell - _deaths) + maxi(0, drunk - _lemons); _deaths = fell; _lemons = drunk
	var q: Dictionary = g.gates.inside; _gate = str(q.get("id", ""))
	if _gate != "": _in_gate(q, c)
	if p.coins >= need("golden_fist") and n("golden_fist") == 0 and not g.myth.creative(): c.golden_fist = need("golden_fist")
	_signs_near()
	if foe == null and begun("shadow_twin") and not done("shadow_twin"): _dusk()
	for id in D.missions:
		if done(id) or not (begun(id) or secret(id)): continue
		if have(id) >= need(id): P.grant(id); continue
		var k := have(id) * 40 / maxi(40, need(id)) + step(id) * 1000   # (coins come and go: only a good handful is a move)
		if begun(id) and int(_last.get(id, k)) != k: P.S().m[id].o = _order()
		_last[id] = k
	_rows = P.S().m.keys().filter(func(id): return not done(id))
	_rows.sort_custom(func(a, b): return int(P.S().m[a].o) > int(P.S().m[b].o))
	_rows = _rows.slice(0, 2).map(func(id): return [Powers.R[id].n, line(id), _col(id)])


## a character who has already lived: what was written down before there were missions (once)
func _seed() -> void:
	var c: Dictionary = P.S().c
	if c.has("seed"): return
	c.seed = 1
	var G: Dictionary = g.prog.get("gate", {}); var me := str(Chars.me().get("name", "you"))
	var had := {"dragons_breath": int(g.spec.C("dragon")), "titans_heart": 0, "giant_form": 0, "black_sun": 0}
	for q: Dictionary in G.get("list", []) + [G.get("last", {})]:   # (a gate keeps who cleared it first)
		if str(q.get("first_clear", q.get("by", ""))) != me: continue
		if _rank_ok("giant_form", q): had.giant_form = 1
		if q.get("red", false) or q.get("double", false): had.black_sun = 1
	if Chars.list.size() == 1:   # (the slot's characters share these: only sure when there is one)
		had.titans_heart = g.prog.get("giants", {}).get("titan", {}).size()
		for r in G.get("firsts", {}).get("rank", []): if _rank_ok("giant_form", {"rank": r}): had.giant_form = 1
	for id in had: if had[id] > n(id): c[id] = had[id]


# ---------------------------------------------------------------- what counts

## a foe you had a hand in fell (Powers.on_kill)
func on_kill(e) -> void:
	if e.has_meta("gboss"): _master = str(g.gates.inside.get("id", ""))
	if e.minion or g.myth.creative(): return
	if g.mounts.night(): add("moonlit_blood")
	if g.mounts.riding(): add("riders_fury")
	if e.has_meta("titan"): add("titans_heart")
	if e.has_meta("aq") or e.has_meta("levi"): add("tidal_wave")
	if Spec.dragon(e): add("dragons_breath")
	if (e.has_meta("alpha") or Powers.boss(e)) and not e.has_meta("spduel") and raining(): add("stormheart")
	if e.m.get("colo", false) and not e.has_meta("pw_foul"): add("worldpunch")
	var k := kind_of(P.by(e))
	if k != "":
		var K: Dictionary = P.S().c.get_or_add("k", {})
		K[k] = int(K.get(k, 0)) + 1


## what kind of weapon this is, in a word ("" for a power thrown with one in your hand)
static func kind_of(w: Dictionary) -> String:
	if w.get("fist", false) or w.get("spfist", false): return "Bare hands"
	if w.has("pw") or not DB.PATS.has(w.get("pat", "")): return ""
	return "Wand" if w.get("spell", false) else ItemArt.kind_name(w)


## is rain falling on you?
func raining() -> bool:
	return g.in_wild and not g.in_cave and not g.sky.under_roof and ((g.sky.weather == "rain" and g.sky.wx_k > float(D._tune.rain)) or g.sky.storm_k > 0.9)


func on_dodge() -> void: add("mirror_skin")
func on_die() -> void: P.S().c.sip = n("sip") + 1


## what you have drunk so far, and how often you fell: the same at the end of a gate as on the way in, or it won't count
func _used() -> int: return int(g.spec.C("potion")) + n("sip")
func _rank_ok(id: String, q: Dictionary) -> bool: return g.gates.rank_index(str(q.get("rank", ""))) >= g.gates.rank_index(D.missions[id].rank)


func _in_gate(q: Dictionary, c: Dictionary) -> void:
	var tb: Dictionary = c.get_or_add("tb", {})
	if not tb.has(_gate):
		for k in tb.keys(): if not g.gates.S().list.any(func(o): return str(o.id) == k): tb.erase(k)
		tb[_gate] = _used()
	elif int(tb[_gate]) != _used() and _told != _gate and q.state != "cleared" and begun("time_break") and not done("time_break") and _rank_ok("time_break", q):
		_told = _gate; g.say(D.words.sip, Color("#cbb898"))


## a gate is cleared (Gates.on_kill, as its last master falls)
func gate_clear(q: Dictionary) -> void:
	if _master != str(q.id): return   # none of its masters fell to you
	if _rank_ok("giant_form", q): add("giant_form")
	if q.get("red", false) or q.get("double", false): add("black_sun")
	if _rank_ok("time_break", q) and int(P.S().c.get("tb", {}).get(str(q.id), -1)) == _used(): add("time_break")
	if _rank_ok("limit_break", q) and step("limit_break") == 1 and not null in P.S().eq: add("limit_break")


## a blow of any kind on a foe (Powers.mul). On a Colossus and on the sergeant it matters what struck
func on_blow(e, w: Dictionary) -> void:
	var colo: bool = e.m.get("colo", false)
	if not colo and (e != foe or fight.id != "thousand_hands" or fight.ph != "on"): return
	if P.bare() and not w.has("bomb") and (w.get("fist", false) or w.get("spfist", false) or (w.has("spark") and not w.has("pw"))):   # (pw without spfist: a power thrown with a weapon in hand)
		if colo: e.set_meta("pw_bare", int(e.get_meta("pw_bare", 0)) + 1)
	elif not colo: _over("foul")
	elif not e.has_meta("pw_foul"):
		e.set_meta("pw_foul", true)
		if int(e.get_meta("pw_bare", 0)) >= int(D._tune.bare_n) and not done("worldpunch"): g.say(D.words.spoiled, Color("#cbb898"))


# ---------------------------------------------------------------- words: the tracker, the page, those who know something

func _col(id: String) -> Color: return Color(Powers.D.groups[Powers.R[id].g].c)
static func _num(k: int) -> String: return str(k) if k < 1000 else "%d,%03d" % [k / 1000, k % 1000]


func _say(id: String, t: String) -> String:
	var goal: String = _row(id, "goal")
	return t.format({"n": _num(mini(have(id), need(id))), "of": _num(need(id)), "power": Powers.R[id].n, "goal": goal.left(1).to_lower() + goal.substr(1)})


## the tracker's line for a mission
func line(id: String) -> String:
	var t: String = _row(id, "tr")
	match id:
		"shadow_twin": if _slept(): t = D.missions[id].tr_wait
		"blade_storm":   # and how the kind in your hand is doing
			var w = g.player.hand(0); var k := kind_of(w) if w is Dictionary else ""
			var each := int(D.missions[id].each); var m := int(P.S().c.get("k", {}).get(k, 0))
			if k != "": t += " · %s %d/%d" % [k, mini(m, each), each]
		"thousand_hands":
			var s: Dictionary = D.signs.hollow
			if step(id) == 1 and g.in_wild and not g.in_cave: t += " · %d m" % Vector2(s.x - g.player.x, s.z - g.player.z).length()
	if foe != null and fight.id == id: t = D.missions[id].tr_now
	return _say(id, t)


func tracker() -> Array: return _rows


## one mission, for the Powers page
func row(id: String) -> Dictionary:
	var M: Dictionary = D.missions[id]; var d := done(id); var b := d or begun(id)
	var out := {"started": b, "done": d, "story": "", "goal": "", "have": 0, "need": 0, "where": "", "who": ""}
	if secret(id) and not d: out.goal = Powers.R[id].hint; return out
	out.goal = _row(id, "goal"); out.need = need(id); out.have = out.need if d else mini(have(id), out.need)
	if b: out.story = M.get("say", "")
	out.who = M.get("who", ""); out.where = M.get("at", M.get("where", ""))
	return out


func _by(key: String) -> String:
	for id in D.missions: if D.missions[id].get("by", "") == key: return id
	return ""


## has whoever this is something to tell you that you haven't heard?
func knows(key: String) -> bool:
	var id := _by(key)
	return id != "" and not done(id) and not begun(id)


## what you can ask them ("" when there is nothing)
func ask(key: String) -> String:
	var id := _by(key)
	return "" if id == "" or done(id) else str(D.missions[id].ask)


## their answer, to that question or to a line with the word power in it while they have something to tell ({}: none)
func answer(key: String, t: String) -> Dictionary:
	var q := ask(key); var id := _by(key)
	if q == "" or (t != q and not (knows(key) and t.containsn("power"))): return {}
	var M: Dictionary = D.missions[id]; var s: String = M.say
	if begun(id): s = _say(id, D.words.again_n if need(id) > 1 else D.words.again)
	begin(id)
	if have(id) >= need(id): s += " " + str(M.done)
	return {"text": s, "end": false}


# ---------------------------------------------------------------- the signs

## the signs near you go up, those behind you come down
func _signs_near() -> void:
	var here := "town" if g.in_town and g.town.inside == "" else ("wild" if g.in_wild and not g.in_cave and not Wild.deep else "")
	for id in D.signs:
		if id == "_doc": continue
		var s: Dictionary = D.signs[id]; var up: bool = _signs.has(id)
		var near: bool = s.at == here and (here == "town" or Vector2(s.x - g.player.x, s.z - g.player.z).length() < float(D._tune.drop_m if up else D._tune.draw_m))
		if near and not up and (here == "town" or g.wild.has_ground(s.x, s.z, s.x, s.z)): _signs[id] = _put_up(s)
		elif up and not near: _signs[id].queue_free(); _signs.erase(id)


func _put_up(s: Dictionary) -> Node3D:
	var o := Node3D.new(); add_child(o)
	o.position = Vector3(s.x, (Wild.gy(s.x, s.z) if s.at == "wild" else 0.0) + float(s.get("y", 0.0)), s.z); o.rotation.y = float(s.yaw)
	match str(s.kind):
		"post": Signs.post(o, s.t, Vector3.ZERO, 0.0, Color("#f0d08a"), float(s.w))
		"stone": Interiors.furniture(o, [{"k": "stele", "size": Vector3(1.0, 1.1, 0.46), "xf": Transform3D(Basis(), Vector3(0, -HomeKit.FLOOR, 0))}])
		"knock": _hollow_post(o)
		_: Signs.board(o, s.t, Vector3.ZERO, 0.0, Color("#f0d08a"), float(s.w), float(s.get("h", 0.4)))
	if s.kind == "hook": _empty_hook(o)
	return o


## an oak post as thick as a thigh, struck hollow at the height of a chest: no bark there, the wood pale and smooth
func _hollow_post(o: Node3D) -> void:
	const H := 1.58; const N := 24
	var skin := func(y: float, a: float, out: float) -> Vector3:   # its skin at a height and a turn, `out` off the wood
		var r := 0.165 - y * 0.014 + 0.011 * sin(a * 3.0 + y * 2.2) - 0.085 * exp(-pow((y - 0.95) / 0.17, 2.0)) * pow(maxf(0.0, cos(a)), 1.5) + out
		return Vector3(sin(a) * r, y, cos(a) * r)
	var pale := HouseKit.mat("planks", Color(0.8, 0.6, 0.39)); var iron := HouseKit.mat("world/iron", Color(0.34, 0.31, 0.29))
	for k in 2:   # the bark all round, ring by ring; the bare wood in the hollow, from its middle out to a torn edge
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: int = [32, 9][k]
		for i in rings + 1:
			for j in N + 1:
				var u := float(i) / rings; var w := TAU * j / N; var edge := u * (1.0 + 0.07 * sin(w * 5.0 + 1.0) + 0.05 * sin(w * 9.0))
				st.add_vertex(skin.call(H * u, w, 0.0) if k == 0 else skin.call(0.95 + cos(w) * 0.21 * edge, sin(w) * 0.78 * edge, 0.004 - 0.003 * u))
		for i in rings:
			for j in N:
				var c := i * (N + 1) + j
				for q in [c, c + N + 1, c + 1, c + 1, c + N + 1, c + N + 2]: st.add_index(q)
		st.generate_normals()
		var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = pale if k == 1 else HouseKit.mat("nature/bark_oak", Color(0.8, 0.72, 0.62)); o.add_child(mi)
	for q in [[0.3, 0.174, 0.045, iron], [1.45, 0.158, 0.045, iron], [H, 0.15, 0.012, pale]]:   # two iron bands, and its sawn top
		var b := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = q[1]; c.bottom_radius = q[1]; c.height = q[2]; b.mesh = c
		b.material_override = q[3]; b.position.y = q[0]; o.add_child(b)
	Signs.board(o, "FORTY FIRST\nTHEN KNOCK", Vector3(0, 1.27, 0.17), 0.0, Color("#f0d08a"), 0.46, 0.17)


## a great iron hook out of the wall, as long as an arm, with nothing on it
func _empty_hook(o: Node3D) -> void:
	var c := Curve3D.new()   # out of its plate, down, round and up to the point
	c.add_point(Vector3(0, 1.12, 0), Vector3.ZERO, Vector3(0, 0.02, 0.2)); c.add_point(Vector3(0, 0.8, 0.27), Vector3(0, 0.17, -0.03), Vector3(0, -0.17, 0.03))
	c.add_point(Vector3(0, 0.5, 0.5), Vector3(0, 0, -0.14), Vector3(0, 0, 0.14)); c.add_point(Vector3(0, 0.86, 0.7), Vector3(0, -0.2, 0.02), Vector3.ZERO)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 22; var L := c.get_baked_length()
	for i in n: Pavilion._rod(st, c.sample_baked(L * i / n), c.sample_baked(L * (i + 1.15) / n), 0.05 * (1.0 - 0.72 * smoothstep(0.55, 1.0, (i + 1.0) / n)))
	for q in [[-1, 0.62], [1, 0.62], [-1, 1.3], [1, 1.3]]: Pavilion._knob(st, Vector3(q[0] * 0.11, q[1], 0.02), 0.026)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = HouseKit.mat("world/iron", Color(0.34, 0.31, 0.29)); o.add_child(mi)
	HouseKit._box(o, Vector3(0.32, 0.8, 0.04), Vector3(0, 0.96, -0.01), mi.material_override)


## the sign you stand before (asked by the HUD and by the use key, through Spec.near_station)
func near_station():
	if foe != null: return null
	var p = g.player
	for id in _signs:
		var s: Dictionary = D.signs[id]; var r: Array = s.get("room", [])
		if Vector2(s.x - p.x, s.z - p.z).length() < float(D._tune.read_m) and (r.is_empty() or Rect2(r[0], r[1], r[2], r[3]).has_point(Vector2(p.x, p.z))): return {"key": "pw:" + id, "n": s.n}
	return null


## you read it: its words, and what it asks for. At the Hollow Post you may knock
func read(key: String) -> void:
	var s: Dictionary = D.signs[key.trim_prefix("pw:")]; var id: String = s.m
	var L: Array = [s.get("say", D.missions[id].get("say", ""))]
	var O: Array = [["Leave it", func(): g.stations.close()]]
	if done(id) and not secret(id): L.append(D.words.sign_had)
	elif not secret(id):
		var ready: bool = have(id) >= need(id)
		begin(id)
		L.append(D.words.sign_done if ready else str(_row(id, "goal"))); L.append(_say(id, D.words.earns))
		if s.kind == "knock" and step(id) == 1: O.push_front([D.words.knock, func(): g.stations.close(); knock()])
	g.story.dlg = {"key": key, "who": s.who, "lines": L, "opts": O}
	g.stations.open("story")


# ---------------------------------------------------------------- the two fights

## somebody to fight you one against one, in the Knight's way (a copy of his row). Not a foe yet: it only stands there
func _raise(id: String, who: String, look: Dictionary, at: Vector2) -> void:
	var F: Dictionary = D._tune.fight; var p = g.player; var E := EnemyLook.data()
	var lk := "pw_%s_%d" % [id, hash(look)]
	E.people[lk] = look; E.by_name[who] = "people:" + lk
	var m: Dictionary = DB.MONS.filter(func(r): return r.body == "knight")[0].duplicate()
	m.name = who; m.s = 1.4 * float(look.get("height", 1.0)); m.erase("no")
	var lv := int(Skills.sk(g).L); var f0: int = g.floor_n
	g.floor_n = lv; foe = g.spawn(m, at.x, at.y); g.floor_n = f0
	g.enemies.erase(foe)
	foe.set_meta("lv", lv); foe.set_meta("pwm", id); foe.minion = true   # (no spoils)
	foe.gear = _way(id)
	fight = {"id": id, "ph": "up", "t": 0.0, "at": Vector2(p.x, p.z), "path": [], "mesh": [], "fit": false, "hit": 0.0}
	# as much health as your own blows need for a good fight (once it is on, what they really do: see _fight) ...
	var w = p.hand(0); var cd: float = p.w_cd(w) if w is Dictionary else 0.5
	foe.max_hp = maxf(20.0, P.base() * sqrt(P.total() * P.total(true)) * clampf(float(F.secs) * float(F.busy) / maxf(0.1, cd), F.least, F.most))
	foe.hp = foe.max_hp
	# ... and blows that take a fair share of yours, whatever your armour
	var past := 100.0 / (100.0 + float(p.st.get("def", 0.0))); var sh = F.share[id]
	var want: float = (clampf(P.base() * past / p.max_hp, sh[0], sh[1]) if sh is Array else float(sh)) * p.max_hp / past
	foe.dmg = want * float(F.touch)
	var S = g.get("strikes")   # the monsters' newer way of fighting weighs a blow itself: what does one of 1 come to?
	if S != null:
		foe.dmg = 1.0; S.ask(foe)
		foe.dmg = want / maxf(0.01, S.blow(foe, {})) if foe.sk_on == 1 else want * float(F.touch)


## which of the Knight's tables it fights by (data/foes/knight.<this>.json): your shadow strikes the way your weapon does
func _way(id: String) -> String:
	var w = g.player.hand(0); var pat := str(w.get("pat", "")) if w is Dictionary else "fist"
	if id == "thousand_hands" or pat == "fist": return "fists"
	return "shade" if Final.REACH.has(pat) else ("shade_bow" if pat == "bow" and not ItemArt.is_gun(ItemArt.key_for(w)) else "shade_cast")


## two real fists for who fights with nothing in the hands: the ones your own arms wear (a body's own hand can't shut)
class Fists extends SkeletonModifier3D:
	var R := {}   # FPArms.rig_of

	func set_up(S: Skeleton3D, look: Node3D) -> void:
		R = FPArms.rig_of(S)
		var m := FPArms.hand_material(look, S) if DisplayServer.get_name() != "headless" else [null, []]   # (no mesh to read there)
		FPArms.add_hands(R, m[0], m[1])

	func _process_modification_with_delta(_dt: float) -> void:
		for s in ["R", "L"]: FPArms.show_hand(R, s, 1.0, "punch")


## what it holds in its right hand, a bow in its left (null: nothing, and two fists)
func _arm(w: Node3D, long := 0.0) -> void:
	var look = foe.look
	var sk: Array = look.find_children("*", "Skeleton3D", true, false) if look != null else []
	if sk.is_empty():
		if w != null: w.free()
		return
	var S: Skeleton3D = sk[0]
	for k in ["fist", "gear"]:
		var q := S.find_child(k, false, false)
		if q != null: S.remove_child(q); q.free()
	if w == null:
		var z := Fists.new(); z.name = "fist"; z.set_up(S, look); S.add_child(z); return
	var bow: bool = foe.gear == "shade_bow"
	var at := BoneAttachment3D.new(); at.name = "gear"; at.bone_name = "hand.L" if bow else "hand.R"; S.add_child(at); at.add_child(w)
	var b := ItemArt.bounds(w)
	w.scale = Vector3.ONE * long / maxf(0.01, maxf(b.size.x, maxf(b.size.y, b.size.z))) / MonsterGear._sk_units(S, look)
	if bow:   # in its palm, upright when it is drawn, the string toward the arm
		var a: Array = D._tune.fight.bow
		w.position = Vector3(0, S.get_bone_rest(S.find_bone("fingers.L")).origin.length() * float(MonsterGear.data().fist.at[1]), 0); w.rotation_degrees = Vector3(a[0], a[1], a[2])
		return
	var f := MonsterGear.Fist.new(); f.name = "fist"; f.set_up(S, w, {"grip": 0.0}, look); S.add_child(f)


## somebody comes when you knock at the Hollow Post
func knock() -> void:
	if foe != null: g.say(D.words.busy, Color("#cbb898")); return
	if not (P.bare() and g.player.left_free()): g.say(D.words.hands, Color("#cbb898")); return
	var L: Array = D.signs.hollow.path
	_raise("thousand_hands", D.master.name, D.master.look, Vector2(L[0][0], L[0][1]))
	_arm(null)
	fight.ph = "come"; fight.path = L.slice(1); _line("come")
	for i in 3: get_tree().create_timer(0.24 * i).timeout.connect(func(): Sfx.play("hit_wood", -5.0, 0.72))


## on foot at the heart of a ruin, at night, under the open sky, with nobody after you: your shadow gets up
func _dusk() -> void:
	var p = g.player; var F: Dictionary = D._tune.fight
	if not (g.in_wild and not g.in_cave and g.mounts.night()) or g.mounts.riding() or _slept() or P.why_not() != "" or not _heart(): return
	if g.enemies.any(func(e): return e.aggro and Vector2(e.x - p.x, e.z - p.z).length() < 25.0): return   # (it waits until you are alone)
	var at := Vector2.INF; var best := -INF
	for i in 48:   # open ground a few steps off, before your eyes if it can be
		var v := Vector2.from_angle(i * 2.4); var q := Vector2(p.x, p.z) + v * lerpf(float(F.from), float(F.to), i / 47.0)
		var k := v.dot(Vector2(-sin(p.yaw), -cos(p.yaw)))
		if k > best and g.lemon.open_at(q) and g.wild.ceil_at(q.x, q.y) > 90.0 and g.dun.los(p.x, p.z, q.x, q.y): best = k; at = q
	if at == Vector2.INF: return
	P.S().c.shadow = g.sky.dayn
	var f := Folk.new(); var look := f._dressed_look(p.gear_look(), 11); f.free()
	_raise("shadow_twin", "Your Shadow", look, at)
	var w = p.hand(0)
	_arm(ItemArt.model(w) if w is Dictionary and not w.get("fist", false) else null, ItemArt.view_length(ItemArt.held_kind(ItemArt.key_for(w))) if w is Dictionary else 0.0)
	if foe.look != null: fight.mesh = PowerShade.paint(foe.look); PowerShade.fade(fight.mesh, 0.0)
	_face(0.0); _line("start")
	g.fx_ring(Vector3(at.x, 0.05, at.y), 1.6, Color("#7a5ab8")); _hum("void_cast")


## has it been up tonight already?
func _slept() -> bool: return int(P.S().c.get("shadow", -1)) == g.sky.dayn


## do you stand near the middle of a place that has fallen into ruin?
func _heart() -> bool:
	var at := Vector2(g.player.x, g.player.z); var R := float(D._tune.heart_m)
	if g.wild.ceil_at(at.x, at.y) < 90.0: return false
	for id in g.structs.built:
		var q: Dictionary = Structs.by[id]
		if at.distance_to(Vector2(q.x, q.z)) < R and Structs.T[q.t].cat != "natural" and not g.structs.built[id].safe and q.cond in D._tune.old: return true
	return Realms.ruins.any(func(r): return g.places.ruin_on.has(r.id) and at.distance_to(Vector2(r.x + 0.5, r.z + 0.5)) < R)


## a sound of the shadow's, from where it is
func _hum(snd: String) -> void: Sfx.play_at("fight", snd, foe.global_position + Vector3.UP, -3.0, 0.75)


func _line(why: String) -> void: g.say(D.fights[fight.id][why], Color("#e8c87a") if fight.id == "thousand_hands" else Color("#b79aff"))


## it is over, one way or another: the sergeant goes home, a shadow lies down
func _over(why: String) -> void:
	g.enemies.erase(foe)
	if g.get("strikes") != null: g.strikes.stop(foe)
	fight.ph = "off"; fight.t = 0.0; _line(why)
	if fight.id == "shadow_twin": _hum("void_hit")
	fight.path = [D.signs.hollow.path[1], D.signs.hollow.path[0]]
	for k in ["flash", "wind", "chW", "rollW", "lungeW", "hold_t", "chargeT", "rollT", "leapT", "tell", "stunT", "frzT", "burn", "pT", "slow", "stag"]: foe.set(k, 0)
	foe._set_look(Color.WHITE, 0.0)


## Game.kill: whoever fights you for a power does not die of it
func yields(e) -> bool:
	if not e.has_meta("pwm"): return false
	if e == foe and fight.ph == "on": add(fight.id); _over("won")
	return true


## Powers.hurt: a blow of theirs got past your armour. None takes more than a quarter of your health, and the sergeant
## stops before the last one
func blow(d: float, src) -> float:
	if foe == null or fight.ph != "on" or (src != null and src != foe): return d
	var p = g.player
	d = minf(d, p.max_hp * float(D._tune.fight.cap))
	if fight.id == "thousand_hands" and d >= p.hp: d = maxf(0.0, p.hp - 1.0); _over("lost")
	return d


func _gone() -> void:
	if foe != null and is_instance_valid(foe) and not foe in g.enemies: foe.queue_free()   # (else the game takes it away)
	foe = null; fight = {}


func _fight(dt: float) -> void:
	if not is_instance_valid(foe): foe = null; return
	var F: Dictionary = D._tune.fight; var p = g.player; var twin: bool = fight.id == "shadow_twin"
	fight.t += dt
	g.wild_spawn_t = maxf(g.wild_spawn_t, 1.0)   # one against one: nothing new wanders in on it, and nobody about takes notice
	for e in g.enemies: if e != foe and not e.aggro: e.set("note", 0.0)
	if fight.ph != "off":
		if fight.at.distance_to(Vector2(p.x, p.z)) > float(F.leave_m): _over("left"); return
		if twin and not g.mounts.night(): _over("dawn"); return
	match str(fight.ph):
		"come":   # up the road, and then to you
			if not fight.path.is_empty():
				if _walk(Vector2(fight.path[0][0], fight.path[0][1]), dt): fight.path.pop_front()
			else: _walk(Vector2(p.x, p.z), dt)
			if Vector2(foe.x - p.x, foe.z - p.z).length() < float(F.near_m) or fight.t > 14.0: fight.ph = "up"; fight.t = 0.0; _line("start")
		"up":
			_face(dt)
			if twin: PowerShade.fade(fight.mesh, clampf(fight.t / float(F.up_s), 0.0, 1.0))
			if fight.t >= float(F.up_s):
				fight.ph = "on"; g.enemies.append(foe); foe.aggro = true; foe.tac_al = true; foe.cd = 0.6; Sfx.play("kill", -6.0, 0.7)   # (tac_al: it calls nobody)
		"on":
			foe.aggro = true
			if foe.hp < foe.max_hp: fight.hit += dt
			# its health is set once more by what you really do, so it is as long a fight with any weapon and any powers
			if not fight.fit and fight.hit > 0.0 and (fight.hit > float(F.fit_s) or foe.hp < foe.max_hp * 0.5):
				fight.fit = true
				var k: float = foe.hp / foe.max_hp; var a: float = (foe.max_hp - foe.hp) / maxf(1.0, fight.hit)
				foe.hp = clampf(a * maxf(5.0, float(F.secs) - fight.hit), foe.hp * 0.5, foe.hp * 6.0); foe.max_hp = foe.hp / k
		"off":
			if twin:
				PowerShade.fade(fight.mesh, clampf(1.0 - fight.t / 1.6, 0.0, 1.0)); _face(dt)
				if fight.t > 1.6: _gone()
			elif fight.t < float(F.rest_s): _face(dt)
			elif fight.path.is_empty() or fight.t > 40.0: _gone()
			elif _walk(Vector2(fight.path[0][0], fight.path[0][1]), dt): fight.path.pop_front()


## one step of the way there. True: there
func _walk(to: Vector2, dt: float) -> bool:
	var v := to - Vector2(foe.x, foe.z); var d := v.length(); var sp := float(D._tune.fight.walk)
	if d < 0.15: return true
	foe.moved = true; foe.vel = sp
	foe.yaw = lerp_angle(foe.yaw, atan2(v.x, v.y), 1.0 - exp(-8.0 * dt))
	v *= minf(1.0, sp * dt / d)
	g.dun.move(foe, v.x, v.y, foe.wall_r()); foe._place(g.time)
	return false


## it stands and looks at you
func _face(dt: float) -> void:
	foe.moved = false; foe.vel = 0.0
	var a := atan2(g.player.x - foe.x, g.player.z - foe.z)
	foe.yaw = a if dt <= 0.0 else lerp_angle(foe.yaw, a, 1.0 - exp(-8.0 * dt))
	foe._place(g.time)
