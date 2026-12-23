class_name Net
extends Node
## Multiplayer (port of giants.js MP / mpConnect / mpMsg / mpTick and main.js's relay), on Godot's ENet
## instead of a Node `ws` relay. One player hosts: their game is also the relay, and every message one
## player sends reaches all the others. As in the original, each player fights their own monsters; you see
## each other walk about Aldmoor and the wild lands, chat with Y, share the host's time of day and travel
## to each other. Nothing here runs until you host or join, so playing alone is unchanged.
##
## Messages are small dictionaries packed with var_to_bytes (never objects):
##   hello {name}        where? {}           world {fr,x,z,tod}   st {fr,x,z,y,yaw,hp,sw,name}
##   chat {msg}          tod {tod}           bye {} (sent by the host when a player drops)
## The host adds `from` to everything it passes on; `to` sends to one player only.

const PORT := 47800
const MAXP := 8
const SEND := 0.1          # 10 position updates a second (the original's rate)
const DROP_AFTER := 15.0   # a player you haven't heard from for this long has gone

var g = null               # the game (null in a bare test peer)
var peer: ENetMultiplayerPeer = null
var host := false
var id := 0
var name_ := ""
var peers := {}            # id -> {name, x, z, y, tx, tz, yaw, fr, hp, at, node, tag, sw}
var log_lines: Array = []  # {t, col, life}
var send_t := 0.0
var tod_t := 0.0
var clock := 0.0
var was_on := false
var last_world := {}       # what the host last told us (for tests and the menu)
var got: Array = []        # message types received (tests)
var _lost := false
var port := PORT


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func on() -> bool:
	return peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func connecting() -> bool:
	return peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING


func my_name() -> String:
	if name_ != "": return name_
	if g != null and str(g.prog.get("mpName", "")) != "": return str(g.prog.mpName)
	return "Knight %d" % randi_range(100, 999)


func set_name_to(n: String) -> void:
	n = n.strip_edges().left(20)
	if n == "": return
	name_ = n
	if g != null: g.prog.mpName = n


func mlog(t: String, col := Color("#efe6d6")) -> void:
	log_lines.append({"t": t, "col": col, "life": 14.0})
	if log_lines.size() > 7: log_lines.pop_front()


func say(t: String, col := Color("#f3e6c8")) -> void:
	if g != null: g.say(t, col)
	else: mlog(t, col)


## the addresses friends can use to reach this computer
static func lan_ips() -> Array:
	var out: Array = []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254"): out.append(a)
	return out


# ---------------------------------------------------------------- hosting and joining

func host_game(port := PORT) -> bool:
	if peer != null: leave(true)
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(port, MAXP)
	if err != OK:
		say("Could not host on port %d (is another copy already hosting?)." % port, Color("#ff9a8a"))
		return false
	_take(p)
	self.port = port
	host = true; id = 1; was_on = true
	name_ = my_name()
	var ips := lan_ips()
	mlog("You are hosting on port %d. Friends join with: %s." % [port, " or ".join(ips.map(func(i): return "%s:%d" % [i, port])) if not ips.is_empty() else "your IP address"], Color("#ffcf6a"))
	return true


func join(addr: String) -> bool:
	if peer != null: leave(true)
	addr = addr.strip_edges().trim_prefix("ws://").trim_prefix("enet://")
	if addr == "": say("Type the host's address first."); return false
	var h := addr; var port := PORT
	var c := addr.rfind(":")
	if c > 0 and addr.substr(c + 1).is_valid_int():
		h = addr.left(c); port = int(addr.substr(c + 1))
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(h, port)
	if err != OK:
		say("Could not connect to %s:%d." % [h, port], Color("#ff9a8a"))
		return false
	_take(p)
	host = false; id = 0; was_on = false
	name_ = my_name()
	say("Connecting to %s:%d..." % [h, port])
	return true


func _take(p: ENetMultiplayerPeer) -> void:
	peer = p
	peer.peer_connected.connect(_on_peer_in)
	peer.peer_disconnected.connect(_on_peer_out)


func leave(quiet := false) -> void:
	if peer != null:
		peer.close()
		peer = null
	clear_peers()
	var was := host or was_on
	host = false; was_on = false; id = 0
	if not quiet and was: say("You left the multiplayer game.")


func _on_peer_in(pid: int) -> void:
	if host: return            # they say hello themselves
	if pid == 1:               # we reached the host
		id = peer.get_unique_id(); was_on = true
		send({"t": "hello", "name": name_})
		send({"t": "where?"})
		mlog(Final.keys("Connected. Press {key:chat} to chat."), Color("#9ae8ff"))


func _on_peer_out(pid: int) -> void:
	if host:
		_send_raw({"t": "bye", "from": pid}, 0, true)
		_bye(pid)
	elif pid == 1:
		_lost = true    # dropped after poll() returns: freeing the peer inside its own poll crashes


func _bye(pid: int) -> void:
	var P = peers.get(pid)
	if P == null: return
	mlog("%s left." % (P.name if P.name != "" else "A player"), Color("#bfae94"))
	drop(pid)


# ---------------------------------------------------------------- sending

## to everyone else (or to d.to only)
func send(d: Dictionary) -> void:
	if not on(): return
	if host:
		d.from = 1
		_send_raw(d, int(d.get("to", 0)), d.t != "st")
	else:
		_send_raw(d, 1, d.t != "st")


func _send_raw(d: Dictionary, target: int, reliable: bool) -> void:
	if peer == null: return
	var b := var_to_bytes(d)
	if b.size() > 20000: return
	peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	peer.transfer_channel = 0 if reliable else 1
	peer.set_target_peer(target)
	peer.put_packet(b)


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	clock += dt
	for l in log_lines: l.life -= dt
	log_lines = log_lines.filter(func(l): return l.life > 0.0)
	if peer == null: return
	var hold := peer   # keeps the peer alive through its own signals
	hold.poll()
	if _lost or (not host and was_on and hold.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED):
		_lost = false
		mlog("Disconnected from the host.", Color("#ff9a8a"))
		clear_peers()
		peer = null; was_on = false; id = 0
		return
	if not host and not was_on and hold.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		say("Could not reach the host. Check the address, and that the host's firewall lets the game through.", Color("#ff9a8a"))
		peer = null
		return
	while peer != null and peer.get_available_packet_count() > 0:
		var from := peer.get_packet_peer()
		var raw := peer.get_packet()
		var d = bytes_to_var(raw)
		if typeof(d) != TYPE_DICTIONARY or not d.has("t") or typeof(d.t) != TYPE_STRING: continue
		if host:
			d.from = from
			var to := int(d.get("to", 0))
			if to == 0:   # pass it on to everyone else
				for pid in peer_ids():
					if pid != from: _send_raw(d, pid, d.t != "st")
			elif to != 1:
				_send_raw(d, to, d.t != "st"); continue
		_msg(d)
	if not on(): return
	send_t -= dt
	if send_t <= 0.0 and g != null and not g.in_title:
		send_t = SEND
		var w := where()
		var p = g.player
		w.t = "st"; w.y = p.jy; w.yaw = p.yaw; w.hp = roundi(100.0 * p.hp / max(1.0, p.max_hp)); w.name = name_
		w.sw = p.swing > 0.0 or p.lswing > 0.0
		send(w)
	if host and g != null:
		tod_t -= dt
		if tod_t <= 0.0: tod_t = 10.0; send({"t": "tod", "tod": g.sky.tod})
	_draw_peers(dt)


## every player the host has (host only)
func peer_ids() -> Array:
	var out: Array = []
	for pid in peers.keys(): out.append(int(pid))
	return out


func _msg(d: Dictionary) -> void:
	var f := int(d.get("from", 0))
	if f == 0 or f == id: return
	if d.has("to") and int(d.to) != id: return
	got.append(d.t)
	match d.t:
		"hello":
			var P := peer_of(f); P.name = str(d.get("name", "?")).left(20)
			mlog(("%s is here." if d.get("old", false) else "%s joined.") % P.name, Color("#9ae8ff"))
			if host:
				_world_to(f)
				for q in peers:   # tell the newcomer who else is here
					if int(q) != f and peers[q].name != "": _send_raw({"t": "hello", "name": peers[q].name, "from": int(q), "to": f, "old": true}, f, true)
		"where?":
			if host: _world_to(f)
		"world":
			if not host:
				last_world = d
				go_to(d)
		"st":
			var P := peer_of(f)
			P.name = str(d.get("name", P.name)).left(20)
			P.tx = float(d.get("x", 0.0)); P.tz = float(d.get("z", 0.0)); P.ty = float(d.get("y", 0.0))
			P.yaw = float(d.get("yaw", 0.0)); P.fr = str(d.get("fr", "")); P.hp = int(d.get("hp", 100))
			P.at = clock
			if P.x == null: P.x = P.tx; P.z = P.tz
			if bool(d.get("sw", false)) and not P.sw and P.node != null: P.node.attack()
			P.sw = bool(d.get("sw", false))
		"chat":
			var P := peer_of(f)
			mlog("%s: %s" % [P.name if P.name != "" else "?", str(d.get("msg", "")).left(140)])
		"tod":
			if not host and d.get("tod") != null and g != null: g.sky.tod = fmod(float(d.tod), 1.0)
			last_world.tod = d.get("tod")
		"bye":
			_bye(f)


func _world_to(f: int) -> void:
	var w := where()
	w.t = "world"; w.to = f
	if g != null: w.tod = g.sky.tod
	send(w)


func chat(m: String) -> void:
	m = m.strip_edges().left(140)
	if m == "": return
	if not on(): say("Press {key:net} to host or join a multiplayer game first."); return
	send({"t": "chat", "msg": m})
	mlog("%s: %s" % [name_, m], Color("#ffe8b0"))


# ---------------------------------------------------------------- where you are, and going to someone

## T = Aldmoor, W = the wild lands, D = somewhere only you can be (the Depths, a cave, a dungeon, under the plains)
func where() -> Dictionary:
	if g == null: return {"fr": "T", "x": 0.0, "z": 0.0}
	var p = g.player
	if g.in_town: return {"fr": "T", "x": p.x, "z": p.z}
	if g.in_wild and not g.in_cave and g.realm_world.in_dun == "" and not Wild.deep: return {"fr": "W", "x": p.x, "z": p.z}
	return {"fr": "D", "x": p.x, "z": p.z, "fl": g.floor_n}


func go_to(d: Dictionary) -> void:
	if g == null or g.in_title: return
	if d.has("tod") and d.tod != null: g.sky.tod = fmod(float(d.tod), 1.0)
	var who := _name_of(int(d.get("from", 0)))
	var fr := str(d.get("fr", ""))
	if fr == "D":
		say("%s is somewhere you can't follow. Meet them in Aldmoor or the wild lands." % who, Color("#c9e4a0")); return
	var here := where()
	if here.fr == "D":
		say("Leave the Depths to meet %s: they are in %s." % [who, "the wild lands" if fr == "W" else "Aldmoor"], Color("#c9e4a0")); return
	var at := Vector2(float(d.get("x", 0.0)), float(d.get("z", 0.0)))
	if fr == "W":
		if g.in_town: g.enter_wild(_beside(at, true))
		else: _put(_beside(at, true))
	elif fr == "T":
		if g.in_wild: g.enter_town(false, true)
		_put(_beside(at, false))
	say("You join %s's world." % who, Color("#9ae8ff"))


func _name_of(f: int) -> String:
	var P = peers.get(f)
	if P != null and P.name != "": return P.name
	for k in peers:
		if peers[k].name != "": return peers[k].name
	return "the host"


## a free spot next to someone
func _beside(at: Vector2, wild: bool) -> Vector2:
	for o in [Vector2(1.2, 1.2), Vector2(-1.2, 1.2), Vector2(1.2, -1.2), Vector2(-1.2, -1.2), Vector2(1.5, 0), Vector2(0, 1.5), Vector2.ZERO]:
		var q: Vector2 = at + o
		if wild:
			if not g.wild.is_wall(q.x, q.y): return q
		elif g.dun != null and not g.dun.is_wall(q.x, q.y): return q
	return at


func _put(q: Vector2) -> void:
	g.player.x = q.x; g.player.z = q.y; g.player.jy = 0.0; g.player.vy = 0.0
	if g.in_wild: g.wild.stream(q.x, q.y, true)


# ---------------------------------------------------------------- the other players

func peer_of(pid: int) -> Dictionary:
	if not peers.has(pid):
		peers[pid] = {"id": pid, "name": "", "x": null, "z": null, "y": 0.0, "tx": 0.0, "tz": 0.0, "ty": 0.0, "yaw": 0.0,
			"fr": "", "hp": 100, "at": clock, "node": null, "tag": null, "sw": false}
	return peers[pid]


func drop(pid: int) -> void:
	var P = peers.get(pid)
	if P == null: return
	if P.node != null and is_instance_valid(P.node): P.node.queue_free()
	peers.erase(pid)


func clear_peers() -> void:
	for pid in peers.keys(): drop(pid)


const COLS := ["#3a6aa8", "#a83a3a", "#3a8a4a", "#8a5aa8", "#a8823a", "#3a9a9a", "#a85a8a", "#6a6a6a"]

func _draw_peers(dt: float) -> void:
	if g == null: return
	var me := where()
	for pid in peers.keys():
		var P: Dictionary = peers[pid]
		if P.x == null: continue
		if clock - float(P.at) > DROP_AFTER: drop(pid); continue
		var vis: bool = not g.in_title and me.fr != "D" and P.fr == me.fr
		if P.node == null and P.name != "":
			var n := Folk.make("soldier", COLS[int(pid) % COLS.size()], "#d8c070", 1.0, int(pid))
			n.look = false
			n.scale = Vector3.ONE * Player._stat("body_k", 0.78)   # another player stands as tall as you do
			var tag := Label3D.new(); tag.font = UIFont.body()
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED; tag.no_depth_test = true; tag.fixed_size = false
			tag.pixel_size = 0.004; tag.font_size = 40; tag.outline_size = 10
			tag.modulate = Color("#9ae8ff"); tag.position = Vector3(0, 2.15, 0)
			n.add_child(tag)
			g.add_child(n)
			P.node = n; P.tag = tag
		var k: float = min(1.0, dt * 8.0)
		P.x = float(P.x) + (float(P.tx) - float(P.x)) * k
		P.z = float(P.z) + (float(P.tz) - float(P.z)) * k
		if P.node == null: continue
		P.node.visible = vis
		if not vis: continue
		var gy: float = Wild.gy(P.x, P.z) if me.fr == "W" else 0.0
		P.node.position = Vector3(P.x, gy + float(P.ty), P.z)
		P.node.rotation.y = float(P.yaw) + PI
		P.tag.text = "%s  %d%%" % [P.name, int(P.hp)]
		P.tag.modulate = Color("#9ae8ff") if int(P.hp) > 30 else Color("#ff9a8a")
