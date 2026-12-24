class_name Yornlands
extends Node3D
## The Yornlands' war round you (docs/Yornlands_Spec.md). The war itself is numbers and goes on wherever you are (yorn_war.gd);
## this is the director out there. It keeps the war's clock, tells its news, holds the one list of what you can use here
## (`stations`), sets down what the war leaves near you (a merchant, a blade in the rubble), and runs the four that show it:
##   holds  the strongholds (yorn_holds.gd, the two capitals yorn_city.gd)      troops  who fights over them (yorn_troops.gd)
##   beasts the cocoons and the Great Beast (yorn_beasts.gd)                    court   whom you speak with (yorn_court.gd)
## Numbers and news: data/yornlands.json. --yornlandstest

const NEWS := Color("#d8c8a0")   # the war's news
const PINK := Color("#ff9ad0")   # a cocoon on the maps
const ORANGE := Color("#ff9a3a")   # the Great Beast

var g
var holds: YornHolds
var troops: YornTroops
var beasts: YornBeasts
var court: YornCourt
var stations: Array = []   # {own, key, n, x, z, camp, node, ask (what the use key does), go: Callable, r (2.4), talk {key, name, extra}}
var in_land := false       # you're up on its plateaus (not down in the chasms, not in a cave)
var finds := {}            # what the war has left near you: {"merchant" or "rumour": {n, x, z, t}}
var _due := {}             # what still waits for a place you don't see: {kind: tries left}
var _was := false          # in_land and "not down a ladder", a frame ago
var _up := true
var _told := -1e9          # when you last heard how the war stands
var _say_t := 0.0


func _ready() -> void:
	holds = YornHolds.new(); troops = YornTroops.new(); beasts = YornBeasts.new(); court = YornCourt.new()
	for m in [holds, troops, beasts, court]: m.g = g; m.y = self; add_child(m)


func war() -> Dictionary: return YornWar.of(g)
func me() -> String: return Talk.char_name()
static func num(k: String, d: float) -> float: return float((YornWar.D().get("near", {}) as Dictionary).get(k, d))


# ---------------------------------------------------------------- the clock

## every 5 seconds, wherever you are: the steps of the war that are due, and what came of them near you
func clock() -> void:
	if Realms.camps.is_empty(): return
	YornWar.here = Vector2(g.player.x, g.player.z) if in_land and g.in_wild else Vector2.INF
	var n := YornWar.catch_up(war(), Time.get_unix_time_from_system())
	for q in YornWar.gone: beasts.gone(q[0], q[1], q[2], q[3])
	YornWar.gone.clear()
	for k in YornWar.events: _due[k] = 12
	YornWar.events.clear()
	if YornWar.here == Vector2.INF: _due.clear()
	for k in _due.keys():
		_due[k] -= 1
		if find(k) or _due[k] <= 0: _due.erase(k)
	if n > 5 or YornWar.here == Vector2.INF: YornWar.shout.clear()   # the news of a week is not shouted at you line by line


func tick(dt: float) -> void:
	var p = g.player
	in_land = not Wild.deep and Wild.land_at(p.x, p.z) == "shattered"
	if _up == Wild.deep:   # down a ladder, or back up it: what fights up there is not down here with you
		_up = not Wild.deep
		if _up:
			for id in holds.built: troops.muster(id)
		else: troops.clear(); beasts.clear(); _lost()
	holds.tick(dt)
	if _up: troops.tick(dt); beasts.tick(dt); _finds(dt)
	court.tick(dt)
	if in_land and not _was: _headline()
	_was = in_land
	_say_t -= dt
	if in_land and _say_t <= 0.0 and not YornWar.shout.is_empty():
		_say_t = num("news_s", 7.0); g.say(str(YornWar.shout.pop_front()), NEWS, true)
	for s in stations:   # people turn to watch you; a thing stays put
		if is_instance_valid(s.node) and s.node is Folk and s.node.sit == false and not s.get("still", false):
			s.node.rotation.y = lerp_angle(s.node.rotation.y, atan2(p.x - s.x, p.z - s.z) - (s.node.get_parent() as Node3D).global_rotation.y, minf(1.0, dt * 3.0))


## you left the open: nothing of it stays behind
func clear() -> void:
	for m in [troops, beasts, court, holds]: m.clear()
	_lost(); stations.clear(); in_land = false; _was = false; _up = true
	YornWar.live = []; YornWar.here = Vector2.INF


## how the war stands, as you come in: the latest headline. Whoever knew the ten camps hears first what became of them
func _headline() -> void:
	if g.time - _told < num("head_s", 300.0) and g.time >= _told: return
	_told = g.time
	var Y := war()
	if Y.has("old"): Y.erase("old"); g.say(str(YornWar.D().news.kneel[0]), NEWS)
	var L := YornWar.news(Y, 1)
	if not L.is_empty(): g.say("Word of the war, %s: %s" % [str(L[0][0]).to_lower(), str(L[0][1])], NEWS)
	YornWar.shout.clear()


# ---------------------------------------------------------------- what you can use, and whom you can talk to

func drop(own: Object, camp := "") -> void:
	stations = stations.filter(func(s): return not is_same(s.own, own) or (camp != "" and str(s.get("camp", "")) != camp))


func near_station():
	var best = null; var bd := INF
	if Wild.deep: return null   # they are up there, over your head
	for s in stations:
		var d := Vector2(s.x - g.player.x, s.z - g.player.z).length()
		if d < float(s.get("r", 2.4)) and d < bd: bd = d; best = s
	return best


func use() -> bool:
	var s = near_station()
	if s == null: return false
	(s.go as Callable).call()
	return true


func talk_rows() -> Array:
	return [] if Wild.deep else stations.filter(func(s): return s.has("talk")).map(func(s): return {"x": s.x, "z": s.z, "key": s.talk.key, "name": s.talk.name, "extra": s.talk.get("extra", {})})


# ---------------------------------------------------------------- who died

func on_kill(e) -> void:
	troops.on_kill(e); beasts.on_kill(e); court.on_kill(e)


func yields(e) -> bool: return beasts.yields(e)


# ---------------------------------------------------------------- what the war leaves near you

## a trader with a cart, or an old blade in the rubble: set down where you don't see it appear. False: not here, not now
func find(kind: String) -> bool:
	if finds.has(kind): return true
	var p = g.player; var F: Dictionary = YornWar.D().finds; var q = null
	for i in 24:
		q = g.shattered.spot(p.x, p.z, float(F.away[0]), float(F.away[1]))
		if q != null and not g.in_view(q.x, q.y) and _firm(q): break
		q = null
	if q == null: return false
	var n := Node3D.new(); n.position = Vector3(q.x, Wild.gy(q.x, q.y), q.y); n.rotation.y = randf() * TAU; add_child(n)
	finds[kind] = {"n": n, "x": q.x, "z": q.y, "t": float(F.secs)}
	if kind == "merchant":
		var cart: Node3D = g.transport.vmesh("caravan"); n.add_child(cart)
		var side := n.transform * Vector3(1.7, 0, 0.4)
		var f := Folk.make("merchant", "#6a5a3a", "#c0a060", 1.0, hash(YornWar.D().finds.trader), YornWar.D().finds.trader)
		f.player_ref = g.player; f.position = side; add_child(f); finds[kind].f = f
		stations.append({"own": self, "key": "cart", "n": "the travelling merchant", "x": side.x, "z": side.z, "camp": "", "node": f, "ask": "trade with the travelling merchant",
			"go": func(): g.craft.open("trade"), "talk": {"key": "n:" + str(F.trader), "name": str(F.trader), "extra": {"job": "a trader who follows two armies and picks up what they drop", "g": "f"}}})
	else:
		Interiors.furniture(n, F.rubble.map(func(r): return {"k": r[0], "size": Vector3(r[1], r[2], r[3]), "xf": Transform3D(Basis(Vector3.UP, r[6]), Vector3(r[4], -HomeKit.FLOOR, r[5]))}))
		g.add_chest(q.x, q.y, 1)
		var b := n.transform * Vector3(1.0, 0, 0.8)
		if g.blades.too_early(): g.add_pickup("item", b.x, b.z, {"it": DB.make_item(4, maxi(1, Wild.level_at(q.x, q.y)), "atk")})   # an old blade, but not one of Anelse's
		else: g.blades.drop("living" if randf() < float(F.waking) else "dead", b.x, b.z)
	return true


## firm ground all round it: room for the cart, and for whoever stands beside it
func _firm(q: Vector2) -> bool:
	for k in 8:
		var c := q + Vector2.from_angle(k * TAU / 8.0) * 2.4
		if Wild.sp_f(floori(c.x) >> 2, floori(c.y) >> 2) != 0 or g.wild.is_wall(c.x, c.y): return false
	return true


func _finds(dt: float) -> void:
	for k in finds.keys():
		var f: Dictionary = finds[k]; f.t -= dt
		var d := Vector2(f.x - g.player.x, f.z - g.player.z).length()
		if d > 170.0 or (f.t <= 0.0 and k == "merchant" and (d > 40.0 and not g.in_view(f.x, f.z))): _lost(k)


func _lost(kind := "") -> void:
	for k in finds.keys():
		if kind != "" and k != kind: continue
		for q in ["n", "f"]:
			if finds[k].has(q) and is_instance_valid(finds[k][q]): finds[k][q].queue_free()
		finds.erase(k)
		if k == "merchant": drop(self)


# ---------------------------------------------------------------- the line at the top, the maps

## where you stand: ["Cinderwatch  ·  held by Varrowmark", safe], or [] outside every stronghold
func place() -> Array:
	var id: String = holds.at(g.player.x, g.player.z) if in_land else ""
	if id == "": return []
	var Y := war(); var own: String = Y.o[id].own
	return [YornWar.hold_name(id) + "  ·  " + ("held by " + str(YornWar.kd(own).n) if own != "" else "nobody holds it"), YornCity.has(id) and not YornWar.hostile(Y, own)]


## on the world map: the strongholds in their owner's colour, the cocoons, the Great Beast
func map_marks(wm) -> void:
	var Y := war(); var big: bool = wm.zoom > 0.09
	for C in Realms.camps:
		var own: String = Y.o[C.id].own; var cap := YornWar.is_cap(C.id); var at := Vector2(C.x, C.z)
		var col := Color(str(YornWar.kd(own).ink)) if own != "" else Color("#8a8078")
		if not wm._sym(at, "kingdom" if cap else "warcamp", 24 if big else 16, col): wm._dot(at, 6.0 if cap else 4.0, col)
		if big and (cap or wm.zoom > 0.2): wm._txt(wm.to_screen(at) + Vector2(0, -15), YornWar.hold_name(C.id), 15 if cap else 12, col, true, cap)
	for c in Y.c: wm._dot(Vector2(float(c.x), float(c.z)), 4.0, PINK)
	if Y.b != null:
		var b := Vector2(float(Y.b.x), float(Y.b.z)); wm._dot(b, 5.0, ORANGE)
		if big: wm._txt(wm.to_screen(b) + Vector2(0, -11), str(YornWar.beast_d(Y.b.id).n), 12, ORANGE)


## on the small map: [[place, colour, how big]]
func mini_marks() -> Array:
	if not in_land: return []
	var Y := war(); var L: Array = []
	for c in Y.c: L.append([Vector2(float(c.x), float(c.z)), PINK, 3.5])
	if Y.b != null: L.append([Vector2(float(Y.b.x), float(Y.b.z)), ORANGE, 4.5])
	for k in finds: L.append([Vector2(finds[k].x, finds[k].z), Color("#f6cf4e"), 3.0])
	L.append_array(troops.marks())
	return L
