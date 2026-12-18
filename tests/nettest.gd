extends Node
## multiplayer over ENet: hosting, joining, the relay, seeing each other, chat, time of day, travelling to the
## host, and players leaving. The game hosts; bare Net peers in the same process play the friends.
## Run: -- --nettest
var g
var fails := 0
const PORT := 47861

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func wait_for(f: Callable, frames := 600) -> bool:
	for i in frames:
		if f.call(): return true
		await get_tree().process_frame
	return false


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	var p = g.player
	var N: Net = g.net
	check(not N.on() and N.peer == null, "alone, nothing is networked")
	# host
	N.name_ = "Hosty"
	check(N.host_game(PORT), "the game hosts on a port")
	check(N.on() and N.host, "hosting counts as connected")
	# a friend joins
	var A := Net.new(); A.name_ = "Alda"; add_child(A)
	check(A.join("127.0.0.1:%d" % PORT), "a friend starts joining")
	check(await wait_for(func(): return A.on() and A.id > 1), "the friend connects (id %d)" % A.id)
	check(await wait_for(func(): return N.peers.has(A.id) and N.peers[A.id].name == "Alda"), "the host hears their hello")
	check(await wait_for(func(): return A.last_world.get("fr", "") == "T"), "the host tells them where it is (Aldmoor)")
	# the friend walks about Aldmoor next to you
	var sx: float = p.x + 2.0; var sz: float = p.z
	A.send({"t": "st", "fr": "T", "x": sx, "z": sz, "y": 0.0, "yaw": 0.0, "hp": 80, "name": "Alda", "sw": false})
	check(await wait_for(func(): return N.peers[A.id].node != null), "the friend gets a body in your world")
	var P: Dictionary = N.peers[A.id]
	await wait_for(func(): return abs(P.node.position.x - sx) < 0.05, 120)
	check(P.node is Folk and P.node.visible and abs(P.node.position.x - sx) < 0.05, "standing where they said")
	check(P.tag.text.begins_with("Alda") and P.tag.text.contains("80%"), "with their name and health over them (%s)" % P.tag.text)
	for i in 20:
		A.send({"t": "st", "fr": "T", "x": sx + 0.15 * i, "z": sz, "y": 0.0, "yaw": 0.0, "hp": 80, "name": "Alda", "sw": false})
		await get_tree().process_frame
	check(P.node.walk > 0.2, "and they walk when they move (walk %.2f)" % P.node.walk)
	A.send({"t": "st", "fr": "T", "x": sx, "z": sz, "y": 0.0, "yaw": 0.0, "hp": 80, "name": "Alda", "sw": true})
	check(await wait_for(func(): return P.node.atk_t > 0.0, 60), "they swing when they attack")
	A.send({"t": "st", "fr": "W", "x": 0.0, "z": 0.0, "y": 0.0, "yaw": 0.0, "hp": 80, "name": "Alda", "sw": false})
	check(await wait_for(func(): return not P.node.visible, 60), "out in the wild lands they're not drawn in town")
	# the host's own position reaches them
	check(await wait_for(func(): return A.peers.has(1) and A.peers[1].fr == "T" and abs(float(A.peers[1].tx) - p.x) < 0.01), "the friend hears where you are")
	# a second friend, and the relay between friends
	var B := Net.new(); B.name_ = "Bryn"; add_child(B)
	B.join("127.0.0.1:%d" % PORT)
	check(await wait_for(func(): return B.on() and N.peers.has(B.id) and N.peers[B.id].name == "Bryn"), "a second friend joins")
	check(await wait_for(func(): return A.peers.has(B.id) and A.peers[B.id].name == "Bryn"), "friends hear each other's hello through the host")
	A.chat("hello from Alda")
	check(await wait_for(func(): return B.log_lines.any(func(l): return l.t == "Alda: hello from Alda")), "chat goes from friend to friend")
	check(await wait_for(func(): return N.log_lines.any(func(l): return l.t == "Alda: hello from Alda")), "and to the host")
	N.chat("welcome")
	check(await wait_for(func(): return A.log_lines.any(func(l): return l.t == "Hosty: welcome")), "the host chats too")
	# a message to one player only
	A.send({"t": "chat", "msg": "psst", "to": B.id})
	await wait_for(func(): return B.log_lines.any(func(l): return l.t.ends_with("psst")), 120)
	check(B.log_lines.any(func(l): return l.t.ends_with("psst")) and not N.log_lines.any(func(l): return l.t.ends_with("psst")), "a message to one player reaches only them")
	# time of day follows the host
	g.sky.tod = 0.61; N.tod_t = 0.0
	check(await wait_for(func(): return abs(float(A.last_world.get("tod", -1.0)) - 0.61) < 0.01), "the host's time of day is shared")
	# the game as a joiner: the host is out in the wild lands, so you go to them
	var wx: float = g.wild.gate.x - 6.0; var wz: float = g.wild.gate.y
	N.host = false
	N.go_to({"t": "world", "fr": "W", "x": wx, "z": wz, "tod": 0.3, "from": 1})
	check(g.in_wild and Vector2(p.x - wx, p.z - wz).length() < 2.5, "joining, you go out to the host in the wild lands")
	check(abs(g.sky.tod - 0.3) < 0.01, "and take their time of day")
	N.go_to({"t": "world", "fr": "T", "x": 24.0, "z": 20.0, "from": 1})
	check(g.in_town and Vector2(p.x - 24.0, p.z - 20.0).length() < 2.5, "and back into Aldmoor when they are there")
	N.go_to({"t": "world", "fr": "D", "x": 0.0, "z": 0.0, "from": 1})
	check(g.in_town, "a host down in the Depths can't be followed")
	N.host = true
	# leaving
	var bid := B.id
	B.leave(true)
	check(await wait_for(func(): return not N.peers.has(bid)), "a friend who leaves is dropped by the host")
	check(await wait_for(func(): return not A.peers.has(bid)), "and the others are told")
	var aid := A.id
	var node = N.peers[aid].node
	N.leave(true)
	check(N.peer == null and N.peers.is_empty() and not is_instance_valid(node) or node.is_queued_for_deletion(), "the host leaving clears everyone away")
	check(await wait_for(func(): return not A.on()), "and the friend is disconnected")
	check(A.peers.is_empty(), "and forgets the others")
	# bad input does nothing
	check(not A.join(""), "an empty address isn't joined")
	A.leave(true)
	check(N.host_game(PORT), "you can host again afterwards")
	N.leave(true)
	print("NETTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
