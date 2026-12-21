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
## out, its far end bright), tod (0..1, how bright that day is), light (Color). Returns its node.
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
	_bx(n, Vector3(w + T * 2.0, h + T, T), Vector3(0, (h + T) / 2.0, depth + T / 2.0), side)                        # the end wall
	# the way on at the far end: an inner doorway, dark going in, bright coming out
	var iw := w * 0.66; var ih := h * 0.84
	var frame := _m("wood", Color("#4a3a2c")) if wood else _m("castle", Color("#8a8278"))
	for s: float in [-1.0, 1.0]: _bx(n, Vector3(0.14, ih + 0.14, 0.12), Vector3(s * (iw / 2.0 + 0.07), (ih + 0.14) / 2.0, depth - 0.06), frame, false)
	_bx(n, Vector3(iw, 0.14, 0.12), Vector3(0, ih + 0.07, depth - 0.06), frame, false)
	var tod: float = clampf(float(o.get("tod", 1.0)), 0.0, 1.0)
	var end_c := Color("#fff4d8").lerp(Color("#1a2238"), 1.0 - tod) if day else Color("#07060a")
	var view := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(iw, ih); view.mesh = qm
	view.material_override = _view(day, tod); view.position = Vector3(0, ih / 2.0, depth - 0.02); view.rotation.y = PI
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(view)
	# a sconce on each side wall, and their warm light
	var iron := _m("", Color("#2a2622"))
	var col: Color = o.get("light", Color("#ffb060"))
	for s: float in [-1.0, 1.0]:
		var sx := s * (w / 2.0 - 0.09)
		_bx(n, Vector3(0.16, 0.05, 0.05), Vector3(sx, h * 0.6, depth * 0.5), iron, false)
		_bx(n, Vector3(0.09, 0.14, 0.09), Vector3(s * (w / 2.0 - 0.17), h * 0.6 + 0.07, depth * 0.5), iron, false)
		var fl := Dungeon.flame(0.24); fl.position = Vector3(s * (w / 2.0 - 0.17), h * 0.6 + 0.26, depth * 0.5); n.add_child(fl)
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = 1.5; l.omni_range = depth + 3.2; l.omni_attenuation = 1.3
	l.position = Vector3(0, h * 0.62, depth * 0.5); n.add_child(l)
	if day:   # daylight falling in from the far end
		var dl := OmniLight3D.new(); dl.light_color = end_c; dl.light_energy = 0.4 + tod * 1.2; dl.omni_range = depth + 2.0
		dl.position = Vector3(0, ih * 0.6, depth - 0.5); n.add_child(dl)
	return n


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
