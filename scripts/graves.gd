class_name Graves
extends Node3D
## Graves (port of rGraveMake, rGraveTick, rGraveHere, rGraveMesh): when you die, everything in your pack, hotbar,
## hands, pouch and purse stays where you fell as a sack under a pale beam. Walk back to it within 10 minutes to take
## it all back; after that it crumbles to dust. Only time played counts, not a pause or an evening away. Up to 5 wait at
## once. Worn gear and the Vault stay with you, and on the first floors of the Depths your coins do too (data/start.json
## keep_coins_floors, owner, 23 Dec 2026).
## On a floor of the Depths the layout is new every visit, so the sack waits a step from where you come in.
## Also: dropped loot and coins fade after 10 minutes, blinking for the last 30 seconds (rDespawnTick).

const LIFE := 600.0
const MAX := 5

var g
var mesh := {}   # grave id -> its sack
var pos := {}    # grave id -> where it lies this visit


func _init(game) -> void:
	g = game
	name = "Graves"


static func now() -> float:
	return Time.get_unix_time_from_system()


func list() -> Array:
	if not (g.prog is Dictionary): return []
	if not (g.prog.get("graves") is Array): g.prog.graves = []
	return g.prog.graves


## which kind of place you are in: K Aldmoor, W the open wild, X a floor of the Depths (or a cave)
func frame() -> String:
	if g.in_town: return "K"
	if g.in_wild and not g.in_cave: return "W"
	return "X"


## leave everything you carry where you fell, but the coins if you may keep them
func make(where: String, keep_coins := false) -> Dictionary:
	var p = g.player
	var items: Array = []
	for it in p.bag: items.append(it.duplicate(true))
	p.ensure_hot()
	var slots := {}   # where in your hands an item was: its place in items -> hotbar slot (-1 the left hand)
	for j in p.hot.size():
		var it = p.hot[j]
		if it != null and not it.get("fist", false): slots[str(items.size())] = j; items.append(it.duplicate(true))
	if p.lhand != null and not p.lhand.get("fist", false) and not p.hot.has(p.lhand): slots[str(items.size())] = -1; items.append(p.lhand.duplicate(true))
	var mats: Dictionary = p.mats.duplicate(true)
	var coins: int = 0 if keep_coins else p.coins
	p.bag = []; p.hot = []; p.ensure_hot(); p.lhand = null; p.mats = {}; p.coins -= coins
	p.sync_hands(); p.recompute()
	if items.is_empty() and coins <= 0 and mats.is_empty(): return {}
	var x: float = p.x; var z: float = p.z; var fr := frame()
	if g.in_cave and g.cave.has("x"):   # a cave's sack waits at its mouth, out in the wild
		fr = "W"; x = g.cave.x + 0.5; z = g.cave.z + 7.5
	var G := {"id": str(Time.get_ticks_usec()) + str(randi() % 1000), "t": now(), "left": LIFE, "fr": fr, "fl": g.floor_n, "x": x, "z": z,
		"items": items, "mats": mats, "coins": coins, "where": where, "slots": slots}
	list().append(G)
	g.prog.graves = list().slice(-MAX)
	return G


func here(G: Dictionary) -> bool:
	match str(G.fr):
		"W": return g.in_wild and not g.in_cave
		"K": return g.in_town
		_: return not g.in_town and not g.in_wild and not g.in_cave and int(G.fl) == g.floor_n


## a new place was built: the sacks are placed again
func reset_view() -> void:
	for k in mesh: mesh[k].queue_free()
	mesh = {}; pos = {}


func tick(dt: float) -> void:
	if g.in_title or not (g.prog is Dictionary): return
	var L := list()
	for G in L.duplicate():
		G.left = float(G.get("left", LIFE)) - dt
		if G.left <= 0.0:
			L.erase(G); _drop_mesh(G.id)
			g.say("Your lost belongings have crumbled to dust.", Color("#a8a0b0"))
			continue
		if not here(G):
			_drop_mesh(G.id); continue
		var at: Vector2
		if str(G.fr) == "X":
			if not pos.has(G.id):
				# near where you come in, on open floor (not on your own spot, or you'd pick it up at once), and beside
				# whatever else stands there: on floor 1 it lay inside the Vault
				var spots: Array = range(8).map(func(k): return Vector2(g.player.x, g.player.z) + Vector2.from_angle(0.25 + k * TAU / 8.0) * 1.7).filter(func(c): return not g.dun.is_wall(c.x, c.y))
				var bare: Array = spots.filter(func(c): return not g.pickups.any(func(o): return Vector2(o.x - c.x, o.z - c.y).length() < 1.2))
				pos[G.id] = (bare + spots + [Vector2(g.player.x + 1.6, g.player.z + 0.4)])[0]
			at = pos[G.id]
		else: at = Vector2(float(G.x), float(G.z))
		if not mesh.has(G.id):
			mesh[G.id] = _sack(); add_child(mesh[G.id])
		var m: Node3D = mesh[G.id]
		m.position = Vector3(at.x, Wild.gy(at.x, at.y), at.y)
		m.get_meta("glow").transparency = 0.25 - sin(g.time * 5.5) * 0.25
		if Vector2(at.x - g.player.x, at.y - g.player.z).length() < 1.3 and g.player.hp > 0.0 and not g.over:
			_recover(G)
			L.erase(G); _drop_mesh(G.id)


func _recover(G: Dictionary) -> void:
	var p = g.player
	var n := 0; var over := 0
	var slots: Dictionary = G.get("slots", {})   # (a sack from before this has none: all of it goes in the bag)
	p.ensure_hot()
	for i in G.items.size():
		var it2: Dictionary = Saves.fix_item(G.items[i])
		var j := int(slots.get(str(i), -9))
		if j >= 0 and (j >= p.hot.size() or p.hot[j] != null): j = p.hot.find(null) if p.hot.has(null) else -9   # you hold something new there: the next free slot
		if j >= 0: p.hot[j] = it2; n += 1   # back in the hotbar slot it came from
		elif j == -1 and p.lhand == null: p.lhand = it2; n += 1
		elif p.bag.size() < p.BAGMAX: p.bag.append(it2); n += 1
		else: g.add_pickup("item", p.x, p.z, {"it": it2, "fresh": true}); over += 1
	for k in G.mats: p.mats[k] = int(p.mats.get(k, 0)) + int(G.mats[k])
	p.coins += int(G.coins)
	p.sync_hands(); p.recompute()
	g.say("You recover your belongings: %d item%s%s%s." % [n + over, "" if n + over == 1 else "s", " (%d on the ground, your pack is full)" % over if over > 0 else "", ", and %d coins" % int(G.coins) if int(G.coins) > 0 else ""], Color("#9ae8ff"))
	Sfx.play("chest")
	g.fx_ring(Vector3(p.x, 0.05, p.z), 1.4, Color("#9ae8ff"))
	g.save_now()


func _drop_mesh(id) -> void:
	if mesh.has(id):
		mesh[id].queue_free(); mesh.erase(id)


## the pale beam over a sack: soft at its sides and its foot (it was a solid bright tube indoors)
const BEAM := "shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
void fragment() {
	float side = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.3, 0.68, 1.0);
	ALPHA = 0.16 * side * smoothstep(1.0, 0.985, UV.y);
}"
static var _beam_sh: Shader = null
func _sack() -> Node3D:
	var n := Node3D.new()
	# a full burlap sack, slumped and tied at the neck (tools/art_kit/scripts/grave_sack.py)
	var bag := PropKit.make("grave_sack")
	if bag != null:
		bag.rotation.y = 0.6
		n.add_child(bag)
	var bm := CylinderMesh.new(); bm.top_radius = 0.3; bm.bottom_radius = 0.12; bm.height = 60.0; bm.radial_segments = 10; bm.cap_top = false; bm.cap_bottom = false
	var beam := MeshInstance3D.new(); beam.mesh = bm; beam.position.y = 30.75
	if _beam_sh == null: _beam_sh = Shader.new(); _beam_sh.code = BEAM
	var bmat := ShaderMaterial.new(); bmat.shader = _beam_sh
	beam.material_override = bmat; beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(beam)
	var glow := MonsterGear.glow("orb", Color("#8fd8ff")); glow.position.y = 1.25
	n.add_child(glow); n.set_meta("glow", glow)
	var l := OmniLight3D.new(); l.light_color = Color("#9ae8ff"); l.light_energy = 0.5; l.omni_range = 3.5; l.position.y = 1.7   # (nearer, it bleached the cloth white)
	n.add_child(l)
	return n


## the quest tracker's lines: each grave, how long it has left, and how far (with an arrow angle) if it is here
func lines() -> Array:
	var out: Array = []
	for G in list():
		var left: float = max(0.0, float(G.get("left", LIFE)))
		var s := "Your lost belongings (%s): %d:%02d left" % [G.get("where", ""), int(left) / 60, int(left) % 60]
		var ang = null
		if here(G):
			var at: Vector2 = pos.get(G.id, Vector2(float(G.x), float(G.z))) if str(G.fr) == "X" else Vector2(float(G.x), float(G.z))
			var dx: float = at.x - g.player.x; var dz: float = at.y - g.player.z
			s += " · %d m" % roundi(Vector2(dx, dz).length())
			ang = wrapf(atan2(-dx, -dz) - g.player.yaw, -PI, PI)
		out.append({"t": s, "a": ang, "blink": left < 60.0})
	return out


# ---------------------------------------------------------------- loot that fades

## dropped loot and coins fade after 10 minutes of play and blink for the last 30 seconds
func despawn_tick(dt: float) -> void:
	for p in g.pickups.duplicate():
		if not (p.kind in ["coin", "item"]): continue
		p.age = float(p.get("age", 0.0)) + dt
		if p.age > LIFE:
			p.node.queue_free(); g.pickups.erase(p)
		elif p.age > LIFE - 30.0:
			p.node.visible = int(g.time * 4.0) % 2 == 0
