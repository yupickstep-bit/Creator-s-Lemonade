class_name DoorKit
extends RefCounted
## Doors you walk through (owner, 21 Dec 2026: "when there is a double door castle wall will be there, I want to be able to
## walk through the double doors without touching buttons"). Three things, all looks plus one small rule:
## - `wall_run`: a straight wall built as boxes with doorways cut out of it (so a door never stands on a wall face).
## - `passage`: what you see through an open doorway: a short stone (or timber) passage with a warm sconce on each side and
##   a way on at its end, dark for a way in, bright for a way out. It is lined inside the cut, so no two faces share a plane.
## - `doors` / `tick`: double leaves that swing open as you walk up, and the crossing rule: walking on through fires the
##   door once you have first stepped away from it (so arriving through a door never sends you straight back).
## Frames follow the game's door convention: a door's yaw turns local -Z to point out of the wall, toward whoever looks.

const LINE := 0.1        # the lining's thickness: cut a wall LINE wider each side and LINE higher than the opening
const ARM_D := 2.2       # step this far from a door before walking through it counts
const OPEN_D := 4.0      # leaves start to swing when you are this near
const CROSS := -0.1       # the crossing line, along the way in from the spot in front of the door (the castle's old line was -0.25)

static var _mats := {}


static func _m(key: String, c: Color, unlit := false, glow := 0.0) -> Material:
	var k := "%s|%s|%s|%.2f|%s" % [key, c.to_html(), unlit, glow, Art.tier()]
	if _mats.has(k): return _mats[k]
	var m: Material
	if key == "":
		var sm := StandardMaterial3D.new(); sm.albedo_color = c; sm.roughness = 1.0
		if unlit: sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if glow > 0.0: sm.emission_enabled = true; sm.emission = c; sm.emission_energy_multiplier = glow
		m = sm
	else: m = HouseKit.mat(key, c, true)
	_mats[k] = m
	return m


static func _bx(par: Node3D, size: Vector3, pos: Vector3, m: Material, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.material_override = m
	mi.position = pos; par.add_child(mi)
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## a straight wall from a to b along x (along_x) or z, between c0 and c1 across, H high, with doorways cut out.
## cuts: [[centre along the run, width, height]]; the wall carries on over each as a lintel.
static func wall_run(par: Node3D, along_x: bool, a: float, b: float, c0: float, c1: float, H: float, cuts: Array, m: Material) -> void:
	var cs: Array = cuts.duplicate()
	cs.sort_custom(func(p, q): return float(p[0]) < float(q[0]))
	var parts: Array = []   # [from, to, y0, y1]
	var t := a
	for c in cs:
		var lo: float = float(c[0]) - float(c[1]) / 2.0; var hi: float = float(c[0]) + float(c[1]) / 2.0
		if lo > t: parts.append([t, lo, 0.0, H])
		if float(c[2]) < H: parts.append([lo, hi, float(c[2]), H])
		t = hi
	if t < b: parts.append([t, b, 0.0, H])
	for p in parts:
		var ln: float = p[1] - p[0]; var ht: float = p[3] - p[2]
		var mid: float = (p[0] + p[1]) / 2.0; var cm := (c0 + c1) / 2.0
		if along_x: _bx(par, Vector3(ln, ht, c1 - c0), Vector3(mid, (p[2] + p[3]) / 2.0, cm), m)
		else: _bx(par, Vector3(c1 - c0, ht, ln), Vector3(cm, (p[2] + p[3]) / 2.0, mid), m)


## the passage behind a doorway. pos: the middle of the doorway on the wall's face, at the ground; yaw: the door's;
## w, h: the clear opening; depth: how far in it runs. o: wood (true: a timber-lined porch for a home), day (true: a way
## out, its far end bright), tod (0..1, how bright that day is), light (Color), through (true: no end wall, the passage
## opens into a real room behind a thick wall). Returns its node.
static func passage(par: Node3D, pos: Vector3, yaw: float, w: float, h: float, depth: float, o: Dictionary = {}) -> Node3D:
	var n := Node3D.new(); n.position = pos; n.rotation.y = yaw; par.add_child(n)
	var wood: bool = o.get("wood", false)
	var day: bool = o.get("day", false)
	var side := _m("wood", Color("#6a5440")) if wood else _m("castle", Color("#6e675e"))
	var floor_m := _m("wood", Color("#7a6248")) if wood else _m("castle", Color("#5a554e"))
	var T := LINE
	_bx(n, Vector3(w, 0.1, depth), Vector3(0, -0.02, depth / 2.0), floor_m, false)                                 # floor, 3 cm proud of the ground, between the side linings
	for s: float in [-1.0, 1.0]: _bx(n, Vector3(T, h + T, depth), Vector3(s * (w / 2.0 + T / 2.0), (h + T) / 2.0, depth / 2.0), side)
	_bx(n, Vector3(w, T, depth), Vector3(0, h + T / 2.0, depth / 2.0), side)                                        # ceiling
	var tod: float = clampf(float(o.get("tod", 1.0)), 0.0, 1.0)
	var end_c := Color("#fff4d8").lerp(Color("#1a2238"), 1.0 - tod) if day else Color("#07060a")
	if o.get("through", false):   # a doorway through a thick wall into a real room: lined, lit, open at the far end
		_sconces(n, w, h, depth, o)
		return n
	_bx(n, Vector3(w + T * 2.0, h + T, T), Vector3(0, (h + T) / 2.0, depth + T / 2.0), side)                        # the end wall
	# the way on at the far end: an inner doorway, dark going in, bright coming out
	var iw := w * 0.66; var ih := h * 0.84
	var frame := _m("wood", Color("#4a3a2c")) if wood else _m("castle", Color("#8a8278"))
	for s: float in [-1.0, 1.0]: _bx(n, Vector3(0.14, ih + 0.14, 0.12), Vector3(s * (iw / 2.0 + 0.07), (ih + 0.14) / 2.0, depth - 0.06), frame, false)
	_bx(n, Vector3(iw, 0.14, 0.12), Vector3(0, ih + 0.07, depth - 0.06), frame, false)
	var view := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(iw, ih); view.mesh = qm
	view.material_override = _view(day, tod); view.position = Vector3(0, ih / 2.0, depth - 0.02); view.rotation.y = PI
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(view)
	_sconces(n, w, h, depth, o)
	if day:   # daylight falling in from the far end
		var dl := OmniLight3D.new(); dl.light_color = end_c; dl.light_energy = 0.4 + tod * 1.2; dl.omni_range = depth + 2.0
		dl.position = Vector3(0, ih * 0.6, depth - 0.5); n.add_child(dl)
	return n


## a sconce on each side wall of a passage, and their warm light
static func _sconces(n: Node3D, w: float, h: float, depth: float, o: Dictionary) -> void:
	var iron := _m("", Color("#2a2622"))
	var col: Color = o.get("light", Color("#ffb060"))
	for s: float in [-1.0, 1.0]:
		var sx := s * (w / 2.0 - 0.09)
		_bx(n, Vector3(0.16, 0.05, 0.05), Vector3(sx, h * 0.6, depth * 0.5), iron, false)
		_bx(n, Vector3(0.09, 0.14, 0.09), Vector3(s * (w / 2.0 - 0.17), h * 0.6 + 0.07, depth * 0.5), iron, false)
		var fl := Dungeon.flame(0.24); fl.position = Vector3(s * (w / 2.0 - 0.17), h * 0.6 + 0.26, depth * 0.5); n.add_child(fl)
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = 1.5; l.omni_range = depth + 3.2; l.omni_attenuation = 1.3
	l.position = Vector3(0, h * 0.62, depth * 0.5); n.add_child(l)


## what shows through the inner doorway at the passage's end: outdoors by day (sky over pale ground, dim at night) for a
## way out; for a way in, the floor running on into the dark
static func _view(day: bool, tod: float) -> Material:
	var k := "_view|%s|%d" % [day, roundi(tod * 10.0)]
	if _mats.has(k): return _mats[k]
	var gr := Gradient.new()
	if day:
		var b := 0.12 + 0.88 * tod
		var sky := Color("#8fb8ea").lerp(Color("#0c1220"), 1.0 - tod)
		gr.offsets = PackedFloat32Array([0.0, 0.5, 0.6, 1.0])
		gr.colors = PackedColorArray([sky, Color("#f4f2e6") * b, Color("#c9c3b2") * b, Color("#8f897c") * b])
	else:
		gr.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
		gr.colors = PackedColorArray([Color("#020203"), Color("#060507"), Color("#2a1e14")])
	var tx := GradientTexture2D.new(); tx.gradient = gr; tx.fill_from = Vector2(0.5, 0.0); tx.fill_to = Vector2(0.5, 1.0); tx.width = 4; tx.height = 64
	var m := StandardMaterial3D.new(); m.albedo_texture = tx; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[k] = m
	return m


## one of the project's double-door models (assets/models/props: castle_doors, hall_doors, house_doors) standing in a
## doorway: {"node", "leaves": [door_l, door_r]} or {} when the model is missing. `sink` pushes its back into the wall a
## little, so nothing of it shares the wall face's plane.
static func model(par: Node3D, id: String, pos: Vector3, yaw: float, scale := 1.0, glow := Color("#ffc46a"), sink := 0.02) -> Dictionary:
	var n: Node3D = PropKit.make(id, glow)
	if n == null: return {}
	n.position = pos + Vector3(0, 0, sink).rotated(Vector3.UP, yaw); n.rotation.y = yaw; n.scale = Vector3.ONE * scale
	par.add_child(n)
	return {"node": n, "leaves": [n.find_child("door_l", true, false), n.find_child("door_r", true, false)]}


## a door record for `tick`. k: its key (the station is "door:<k>", or "exit"); at: the spot in front of it (the station's);
## yaw: the door's; half: half its width; leaves: two nodes hinged at the jambs; swing: how far they turn (radians;
## positive opens toward you, negative away into the passage)
static func door(k: String, at: Vector2, yaw: float, half: float, leaves: Array, swing := 1.35) -> Dictionary:
	var out := Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
	return {"k": k, "at": at, "nv": Vector2(-out.x, -out.z), "half": half, "leaves": leaves, "swing": swing, "open": 0.0}


## swing every door's leaves by how near you are; returns the door you have just walked through (or {}). `armed` is the
## caller's flag: false after you arrive through a door, true again once you are ARM_D from every door.
static func tick(doors: Array, px: float, pz: float, dt: float, armed: bool) -> Dictionary:
	var hit := {}
	for d in doors:
		var at: Vector2 = d.at; var nv: Vector2 = d.nv
		var rel := Vector2(px - at.x, pz - at.y)
		var dist := rel.length()
		var want := 1.0 if dist < OPEN_D else 0.0
		d.open = move_toward(float(d.open), want, dt * (1.6 if want > float(d.open) else 1.1))
		var e: float = float(d.open) * float(d.open) * (3.0 - 2.0 * float(d.open))
		var L: Array = d.leaves
		for i in L.size():
			if is_instance_valid(L[i]): L[i].rotation.y = (1.0 if i == 0 else -1.0) * e * float(d.swing)
		var fwd := rel.dot(nv); var lat := absf(rel.dot(Vector2(-nv.y, nv.x)))
		if armed and hit.is_empty() and float(d.open) > 0.7 and fwd > CROSS and fwd < 1.2 and lat < float(d.half): hit = d
	return hit


## are you far enough from every door for walking through one to count again?
static func clear_of(doors: Array, px: float, pz: float) -> bool:
	for d in doors:
		var at: Vector2 = d.at
		if Vector2(px - at.x, pz - at.y).length() <= ARM_D: return false
	return true


# ------------------------------------------------------------------------------------------------- hinged house doors
## (task 59, walk-in interiors) Every house door is one leaf up to SINGLE_MAX wide, two above, hung on hinges at the
## jambs in the middle of the wall. They have no collision: they swing open for anyone near (you, townsfolk, monsters),
## away from whoever is nearest, and shut behind them. Numbers: data/homes.json "door".

## hang the leaves of a doorway `gap` wide. at: the doorway's middle on the floor, in the middle of the wall; yaw: the
## door's (local +Z points out of the house). o: iron (true: an iron-banded leaf), h (2.0 high), t (0.07 thick), box
## (true: a plain box leaf, as on Potato). Returns the leaves as [{node, base, s}] (s: +1 left, -1 right).
static func leaf(par: Node3D, at: Vector3, yaw: float, gap: float, o: Dictionary = {}) -> Array:
	var D: Dictionary = Interiors.data().get("door", {})
	var h: float = float(o.get("h", 2.0)); var th: float = float(o.get("t", 0.07))
	var two: bool = gap > float(D.get("single_max", 1.3))
	var lw: float = (gap / 2.0 if two else gap) - 0.04
	var u := Vector3(1, 0, 0).rotated(Vector3.UP, yaw)
	var out: Array = []
	for s: float in ([1.0, -1.0] if two else [1.0]):
		var hinge := Node3D.new(); hinge.name = "leaf_hinge_l" if s > 0.0 else "leaf_hinge_r"
		hinge.position = at - u * s * (gap / 2.0 - 0.02)
		var base := yaw + (0.0 if s > 0.0 else PI)
		hinge.rotation.y = base
		par.add_child(hinge)
		var id := "door_iron" if o.get("iron", false) else "door_plank"
		var m: Node3D = null if o.get("box", false) else PropKit.make(id)
		if m != null:
			m.scale = Vector3(lw, h / 2.0, th / 0.07)   # the models are 1 m wide, 2 m high, 7 cm thick, hinged at their origin
			hinge.add_child(m)
		else:
			var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(lw, h, th); mi.mesh = bm
			mi.material_override = HouseKit.mat("door"); mi.position = Vector3(lw / 2.0, h / 2.0, 0.0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hinge.add_child(mi)
		out.append({"node": hinge, "base": base, "s": s})
	return out


## a hinged door's record for `swing`: at (the doorway's middle, Vector2), nv (out of the house), leaves (from `leaf`)
static func hinged(at: Vector2, nv: Vector2, leaves: Array, swing := -1.0) -> Dictionary:
	var D: Dictionary = Interiors.data().get("door", {})
	return {"at": at, "nv": nv, "leaves": leaves, "open": 0.0, "side": 1.0, "swing": swing if swing > 0.0 else float(D.get("swing", 1.45)), "was": false}


## swing hinged doors: each opens (in open_s seconds) when any walker comes within open_d, away from the nearest one
## (the side is latched while it stands open) and shuts once every walker is past shut_d. walkers: Array of Vector2.
## Plays the door sounds where the door is.
static func swing(doors: Array, walkers: Array, dt: float) -> void:
	var D: Dictionary = Interiors.data().get("door", {})
	var od: float = float(D.get("open_d", 2.6)); var sd: float = float(D.get("shut_d", 3.2)); var os: float = maxf(0.05, float(D.get("open_s", 0.35)))
	for d in doors:
		var at: Vector2 = d.at
		var best := INF; var bw := Vector2.ZERO
		for w: Vector2 in walkers:
			var L := w.distance_to(at)
			if L < best: best = L; bw = w
		var want: float = float(d.open)
		if best < od: want = 1.0
		elif best > sd: want = 0.0
		if want > 0.5 and float(d.open) <= 0.001:   # latch the side: away from the nearest walker
			d.side = 1.0 if (bw - at).dot(d.nv) >= 0.0 else -1.0
		var was: float = float(d.open)
		d.open = move_toward(was, want, dt / os)
		if was <= 0.001 and float(d.open) > 0.001: _sound(d, true)
		elif was > 0.2 and float(d.open) <= 0.2 and want < 0.5: _sound(d, false)
		var e: float = float(d.open) * float(d.open) * (3.0 - 2.0 * float(d.open))
		for L2 in d.leaves:
			if is_instance_valid(L2.node): L2.node.rotation.y = float(L2.base) + float(L2.s) * float(d.side) * e * float(d.swing)


static func _sound(d: Dictionary, opening: bool) -> void:
	if Engine.get_main_loop() == null or not (Engine.get_main_loop() as SceneTree).root.has_node("Sfx"): return
	var at: Vector2 = d.at
	Sfx.play_at("fx", "door_open" if opening else "door_close", Vector3(at.x, 1.0, at.y), -12.0, randf_range(0.92, 1.08), 22.0)
