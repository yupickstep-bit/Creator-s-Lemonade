class_name King
extends Node3D
## Vaseshamel, the Chained King, and Yusoshi of the Lamp (port of the JS game's RK / VASE / rKingPois / rMirage /
## rLamp and v127 stage F "Yusoshi listens", Part 41).
##  · the upper half of a stone king taller than the clouds, sunk in the Sunscorch Desert, bound by six iron chains
##    to six pillars; he shouts at you as if you were his servant, and near him you see gold that isn't there
##  · the Crown Range: seven mountains around him; one is hollow, with a lamp inside
##  · Yusoshi: type a wish in your own words. An interpreter (programmed, no AI) works out what you are asking for
##    and how big it is, and proposes approved actions only (coins, an item, an upgrade, materials, potions...),
##    each clamped to what your character has earned. Nothing is granted until you agree. Three wishes, and one
##    comes back every three days; big wishes cost coins or a task; some he will not grant at all.

const RKSC := 150.0
const LINK := 5.6              # the hole of a chain link, end to end (mega_models.py king_link): the next one hangs in it
const VASE := ["Kneel, servant. Your king is speaking.", "Bring me my crown. No... I am wearing it. I am always wearing it.", "Gold! Do you see it? All of it is mine.",
	"Three wishes. I had three wishes. I spent them like coins.", "Yusoshi! Come back! Undo it!", "Who let a peasant into my hall? Guards!",
	"Forever. I asked for forever. Nobody told me forever was this cold.", "You. Fetch the lamp. Fetch it and set me free, and I will make you a lord.",
	"Do not look at the chains. Kings do not wear chains.", "I can hear the mountain breathing. Can you?"]
const ANCH := [[0.75, 175.0], [-0.6, 165.0], [2.3, 180.0], [-2.35, 170.0], [0.0, 205.0], [-1.35, 190.0]]

static var peaks: Array = []   # the Crown Range: {x, z, r, h, hollow, ea}
static var anch: Array = []
static var K := {}

var g
var body = null                # the king himself (drawn like the Vast: far off, nearer and smaller)
var near_n = null              # pillars, chains, mountains and the lamp, built when you come close
var links: Array[Transform3D] = []   # every link of his chains, one chain after another
var yell := 14.0; var mir := 25.0; var vi := 0
var mirs: Array = []
var tint: ColorRect
var genie = null
var log: Array = []            # the lamp's conversation: [who, text]
var prop = null                # Yusoshi's offer on the table
var input: LineEdit
var _seen := false


# ---------------------------------------------------------------- the place (laid out once with the world)

static func layout() -> void:
	K = Wyrm.poi("vking")
	if K.is_empty(): return
	var x: float = K.x; var z: float = K.z
	var yaw := atan2(Wild.WC - x, Wild.WC - z); K.yaw = yaw
	anch = []
	for q in ANCH:
		var a: float = yaw + q[0]
		anch.append(Vector2(roundf(x + sin(a) * q[1]), roundf(z + cos(a) * q[1])))
	for dz in range(-36, 37):
		for dx in range(-36, 37):
			if dx * dx + dz * dz <= 34 * 34: Realms._op(int(x) + dx, int(z) + dz, Wild.T_ROCK)
	for A in anch:
		for dz in range(-3, 4):
			for dx in range(-3, 4):
				if dx * dx + dz * dz <= 9: Realms._op(int(A.x) + dx, int(A.y) + dz, Wild.T_RUIN)
	Realms.spots.append([x, z, 40.0, 110.0])
	# the Crown Range: seven mountains around him; one of them is hollow, and the lamp is inside
	peaks = []
	var rng := RandomNumberGenerator.new(); rng.seed = 41001
	for i in 7:
		var hol := i == 0
		var px := 0.0; var pz := 0.0
		for t in 40:
			var a := yaw + PI + (i / 7.0) * TAU + (rng.randf() - 0.5) * 0.5 + (0.35 if hol else 0.0)
			var dd := 182.0 if hol else 150.0 + rng.randf() * 130.0
			px = roundf(x + sin(a) * dd); pz = roundf(z + cos(a) * dd)
			if Wild.land_at(px, pz) == "desert" and not anch.any(func(q): return q.distance_to(Vector2(px, pz)) < 60.0): break
		var r := 34.0 if hol else 24.0 + rng.randf() * 22.0
		var P := {"x": px, "z": pz, "r": r, "h": 110.0 if hol else 80.0 + rng.randf() * 90.0, "hollow": hol, "ea": atan2(px - x, pz - z) + (0.9 if hol else 0.0), "sd": rng.randi() % 1000}
		peaks.append(P)
		_peak_ops(P)
		Realms.spots.append([px, pz, r + 4.0, r + 30.0])


static func _peak_ops(p: Dictionary) -> void:
	var R := ceili(p.r)
	var tun: Array = []
	if p.hollow:
		var t := 0.0
		while t <= 1.0001:
			var rr: float = p.r + 3.0 - t * (p.r + 3.0 - 6.5); var a: float = p.ea + t * 1.7
			tun.append(Vector2(p.x + sin(a) * rr, p.z + cos(a) * rr)); t += 0.02
	for dz in range(-R - 5, R + 6):
		for dx in range(-R - 5, R + 6):
			var d := sqrt(dx * dx + dz * dz); var x: int = int(p.x) + dx; var z: int = int(p.z) + dz
			if p.hollow:
				var onT := tun.any(func(q): return q.distance_to(Vector2(x, z)) < 1.15)
				if d <= 7.5: Realms._op(x, z, Wild.T_PLAZA); continue
				if onT and d <= p.r + 4.0: Realms._op(x, z, Wild.T_PATH); continue
				if d <= p.r: Realms._op(x, z, Wild.T_CLIFF); continue
				# boulders hide the way in: only a narrow gap between them
				var ma := atan2(dx, dz) - float(p.ea); var mn := atan2(sin(ma), cos(ma))
				if d <= p.r + 4.5 and absf(mn) < 0.22 and (hash(Vector2i(x, z)) % 100) < 80: Realms._op(x, z, Wild.T_ROCK)
				continue
			if d <= p.r: Realms._op(x, z, Wild.T_CLIFF)


static func hollow() -> Dictionary:
	for p in peaks:
		if p.hollow: return p
	return {}


func _ready() -> void:
	tint = ColorRect.new(); tint.color = Color(1.0, 0.81, 0.29, 0.0); tint.set_anchors_preset(Control.PRESET_FULL_RECT); tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cl := CanvasLayer.new(); cl.layer = 1; add_child(cl); cl.add_child(tint)
	var cl2 := CanvasLayer.new(); cl2.layer = 5; add_child(cl2)
	input = LineEdit.new(); input.placeholder_text = "I wish..."; input.max_length = 200; input.visible = false
	input.custom_minimum_size = Vector2(420, 34); input.add_theme_font_size_override("font_size", 16)
	input.text_submitted.connect(func(t): send(t); input.text = ""; input.grab_focus())
	cl2.add_child(input)


# ---------------------------------------------------------------- the meshes

func _mat(c: Color, e := 0.0, haze := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.95
	if e > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e
	if haze: m.disable_fog = true
	return m


func _bx(par: Node3D, s: Vector3, p: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s; mi.mesh = bm; mi.material_override = m; mi.position = p; mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; par.add_child(mi); return mi


## the king, at unit scale (×RKSC): sunk to the waist in the mountains, a crown on his head, arms in chains
func _king_model() -> Node3D:
	var mk := MegaArt.scene("king")
	if mk != null:   # the carved king (MegaArt "king"): same size, his "head" turns as before
		var own := {}
		for sl in ["sand", "gold", "iron"]: own[sl] = MegaArt.own(sl, "king"); own[sl].vertex_color_use_as_albedo = true; own[sl].metallic_specular = 0.15 if sl == "sand" else 0.5   # no wet glints on skin; his stains and shade (mega_models.py stain): the skin's pattern never repeats to the eye
		MegaArt.dress(mk, "king", own)
		return mk
	var n := Node3D.new()
	var stone := _mat(Color("#a89070")); var dark := _mat(Color("#7a6650")); var gold := _mat(Color("#d8a840"), 0.15)
	_bx(n, Vector3(0.9, 0.7, 0.5), Vector3(0, 0.3, 0), stone)
	_bx(n, Vector3(1.0, 0.25, 0.56), Vector3(0, 0.66, 0), dark)
	var head := Node3D.new(); head.name = "head"; head.position = Vector3(0, 0.9, 0.02); n.add_child(head)
	_bx(head, Vector3(0.3, 0.34, 0.3), Vector3(0, 0.1, 0), stone)
	_bx(head, Vector3(0.36, 0.08, 0.36), Vector3(0, 0.3, 0), gold)
	for i in 5: _bx(head, Vector3(0.05, 0.12, 0.05), Vector3(-0.14 + i * 0.07, 0.38, 0.16), gold)
	_bx(head, Vector3(0.3, 0.14, 0.06), Vector3(0, -0.03, 0.15), dark)   # the beard
	for s in [-1.0, 1.0]:
		var arm := Node3D.new(); arm.position = Vector3(s * 0.55, 0.62, 0); arm.rotation = Vector3(-0.35, 0, s * 0.5); n.add_child(arm)
		_bx(arm, Vector3(0.22, 0.6, 0.24), Vector3(0, -0.3, 0), stone)
		_bx(arm, Vector3(0.3, 0.1, 0.3), Vector3(0, -0.55, 0), _mat(Color("#3a3430")))   # an iron cuff
	return n


func _build_near() -> Node3D:
	var n := Node3D.new(); add_child(n)
	var iron := _mat(Color("#3a3430"), 0.0, false)
	var gy := func(x: float, z: float) -> float: return Wild.gy(x, z)
	# the six pillars and the chains up to him
	var pts: Array = []
	var kp := func(l: Vector3) -> Vector3:
		var c := cos(K.yaw); var s := sin(K.yaw)
		return Vector3(K.x + (l.x * c + l.z * s) * RKSC, gy.call(K.x, K.z) + 1.0 + l.y * RKSC, K.z + (-l.x * s + l.z * c) * RKSC)
	var ends := [kp.call(Vector3(0.62, 0.5, 0.08)), kp.call(Vector3(-0.36, 0.12, 0.26)), kp.call(Vector3(0.3, 0.6, -0.02)), kp.call(Vector3(-0.3, 0.6, -0.02)), kp.call(Vector3(0, 0.58, 0.12)), kp.call(Vector3(-0.24, 0.33, 0.1))]
	for i in anch.size():
		var A: Vector2 = anch[i]
		var pm := MegaArt.scene("king_pillar")
		if pm != null:
			MegaArt.dress(pm, "king_pillar", {"stone": MegaArt.own("stone", "king_pillar"), "iron": MegaArt.own("iron", "king_pillar")}, true); pm.position = Vector3(A.x + 0.5, gy.call(A.x, A.y) + 7.0, A.y + 0.5); n.add_child(pm)
		else:
			var pil := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 3.2; cm.bottom_radius = 4.2; cm.height = 16.0; cm.radial_segments = 10; pil.mesh = cm; pil.material_override = iron
			pil.position = Vector3(A.x + 0.5, gy.call(A.x, A.y) + 7.0, A.y + 0.5); n.add_child(pil)
		var a := Vector3(A.x + 0.5, gy.call(A.x, A.y) + 16.5, A.y + 0.5); var b: Vector3 = ends[i]
		var sag := a.distance_to(b) * 0.13; var cv := Curve3D.new(); cv.bake_interval = 2.0
		for k in 33: var t := k / 32.0; cv.add_point(a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
		var step := cv.get_baked_length() / ceili(cv.get_baked_length() / LINK)   # evenly along the chain itself: each link hangs in the last
		for k in roundi(cv.get_baked_length() / step): pts.append([cv.sample_baked(k * step), cv.sample_baked((k + 1) * step)])
	var km := MegaArt.scene("king")   # what you can read at his foot: carved panels, his chain, his armour's scales
	if km != null:
		MegaArt.foot(n, km, "king", Transform3D(Basis(Vector3.UP, K.yaw).scaled(Vector3.ONE * RKSC), Vector3(K.x + 0.5, gy.call(K.x, K.z) + 1.0, K.z + 0.5)), gy); km.free()
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	var tm := TorusMesh.new(); tm.inner_radius = LINK / 2.0; tm.outer_radius = LINK / 2.0 + 1.9; tm.rings = 8; tm.ring_segments = 6
	var lk := MegaArt.mesh_of("king_link", "king_link"); mm.mesh = lk if lk != null else tm
	mm.instance_count = pts.size(); links = []
	for i in pts.size():
		var a2: Vector3 = pts[i][0]; var b2: Vector3 = pts[i][1]
		links.append(Transform3D(Basis.looking_at(b2 - a2) * Basis(Vector3.BACK, PI / 2.0 if i % 2 else 0.0), (a2 + b2) / 2.0))   # long along the chain, each a quarter turn from the last
		mm.set_instance_transform(i, links[i])
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = MegaArt.mat("iron", 0.3).duplicate() if MegaArt.on() else iron; mmi.material_override.disable_fog = true; n.add_child(mmi)
	var crag := MegaArt.mesh_of("peak", "peak")
	var crag_m := MegaArt.own("sand", "peak", Color("#c89a78"))   # out of the haze like the king: in it they stood as flat white shapes against the sky
	# the Crown Range, and the lamp in the hollow one
	for p in peaks:
		if crag != null and not p.hollow:   # a carved crag of the Crown Range (MegaArt "peak"), stretched to the old cone
			var cg := MeshInstance3D.new(); cg.mesh = crag; cg.material_override = crag_m
			cg.position = Vector3(p.x + 0.5, gy.call(p.x, p.z) - 4.0, p.z + 0.5); cg.scale = Vector3(p.r * 1.12, p.h, p.r * 1.12); cg.rotation.y = float(p.x) * 0.37; n.add_child(cg)
		else:
			var mi := MeshInstance3D.new(); var cn := CylinderMesh.new(); cn.top_radius = 2.0 if not p.hollow else 6.0; cn.bottom_radius = p.r * 1.12; cn.height = p.h; cn.radial_segments = 14; cn.rings = 3
			cn.cap_top = not p.hollow; cn.cap_bottom = false; mi.mesh = cn
			var rm := _mat(Color("#9a6a48"), 0.0, false)
			if MegaArt.on(): rm = MegaArt.mat("sand", 0.05, Color("#c89a78")).duplicate()
			rm.disable_fog = true
			if p.hollow: rm.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.material_override = rm; mi.position = Vector3(p.x + 0.5, gy.call(p.x, p.z) - 4.0 + p.h / 2.0, p.z + 0.5); n.add_child(mi)
		if p.hollow:
			# the way in: a dark gash in the shell itself (it stood behind it, and only its top showed), framed by torn rock
			var cw := TAU / 14.0; var fa: float = (floorf(p.ea / cw) + 0.5) * cw; var lean: float = (p.r * 1.12 - 6.0) / p.h * cos(cw / 2.0)   # the cone's side it lies on, and how that leans in
			var rr: float = (p.r * 1.12 * cos(cw / 2.0) - lean * 6.4) / cos(p.ea - fa)
			var ex: float = p.x + 0.5 + sin(p.ea) * rr; var ez: float = p.z + 0.5 + cos(p.ea) * rr
			var rock: Material = MegaArt.mat("sand", 0.4, Color("#c89a78")) if MegaArt.on() else HouseKit.mat("lands/frozen_rock", Color(1.35, 0.94, 0.67))
			var mouth := _bx(n, Vector3(2.4, 5.5, 0.5), Vector3(ex, gy.call(ex, ez) + 2.4, ez), _mat(Color("#050302"), 0.0, false), Vector3(-atan(lean), fa, 0))
			var ring := [Vector2(1.8, -2.2), Vector2(1.75, -0.9), Vector2(1.8, 0.5), Vector2(1.65, 1.8), Vector2(1.1, 2.9), Vector2(0, 3.2), Vector2(-1.2, 2.8), Vector2(-1.7, 1.7), Vector2(-1.75, 0.3), Vector2(-1.8, -1.1), Vector2(-1.75, -2.3)]
			for i in ring.size():
				var bo := MeshInstance3D.new(); bo.mesh = WorldArt.base_mesh("boulder_a"); bo.material_override = rock
				bo.position = Vector3(ring[i].x, ring[i].y, 0); bo.rotation = Vector3(i * 1.7, i * 2.3, 0); bo.scale = Vector3.ONE * (0.42 + (i % 3) * 0.08); mouth.add_child(bo)
			_walls(n, p, gy, rock)
			var L := Node3D.new(); L.name = "lamp"; L.position = Vector3(p.x + 0.5, gy.call(p.x, p.z), p.z + 0.5); n.add_child(L)
			var ped := MeshInstance3D.new(); var pc := CylinderMesh.new(); pc.top_radius = 0.45; pc.bottom_radius = 0.6; pc.height = 0.9; ped.mesh = pc; ped.material_override = HouseKit.mat("world/quarry_rock", Color(1.0, 0.86, 0.74)); ped.position.y = 0.45; L.add_child(ped)
			# the lamp: a foot, a belly, a lid with its knob, a spout and a ring to hold it by
			var brass := HouseKit.mat("world/gold", Color(0.92, 0.72, 0.46)); var sp := SphereMesh.new(); sp.radius = 0.22; sp.height = 0.44; var kn := SphereMesh.new(); kn.radius = 0.035; kn.height = 0.07
			var ft := CylinderMesh.new(); ft.top_radius = 0.06; ft.bottom_radius = 0.15; ft.height = 0.09; var ld := CylinderMesh.new(); ld.top_radius = 0.03; ld.bottom_radius = 0.13; ld.height = 0.08
			var st := CylinderMesh.new(); st.top_radius = 0.028; st.bottom_radius = 0.085; st.height = 0.4; var hd := TorusMesh.new(); hd.inner_radius = 0.075; hd.outer_radius = 0.105
			for q in [[ft, Vector3(0, 0.945, 0), Vector3.ZERO, Vector3.ONE], [sp, Vector3(0, 1.08, 0), Vector3.ZERO, Vector3(1.25, 0.56, 0.9)], [ld, Vector3(0, 1.21, 0), Vector3.ZERO, Vector3.ONE], [kn, Vector3(0, 1.275, 0), Vector3.ZERO, Vector3.ONE],
					[st, Vector3(0.36, 1.13, 0), Vector3(0, 0, -1.05), Vector3.ONE], [hd, Vector3(-0.32, 1.11, 0), Vector3(PI / 2.0, 0, 0), Vector3.ONE]]:
				var lp := MeshInstance3D.new(); lp.mesh = q[0]; lp.position = q[1]; lp.rotation = q[2]; lp.scale = q[3]; lp.material_override = brass; L.add_child(lp)
			var gl := OmniLight3D.new(); gl.name = "glow"; gl.light_color = Color("#ffd070"); gl.light_energy = 1.5; gl.omni_range = 7.0; gl.position.y = 1.4; L.add_child(gl)
			var gold: Array = []   # his gold, heaped round it
			for i in 14:
				var a3 := i * 2.4; var r2 := 1.6 + (i % 7) * 0.55
				gold.append({"k": "ingots" if i % 5 == 4 else ("coffer_open" if i % 7 == 3 else "coins"), "size": Vector3(0.9, 0.3, 0.7), "xf": Transform3D(Basis(Vector3.UP, i * 1.9).scaled(Vector3.ONE * (0.75 + (i % 3) * 0.2)), Vector3(cos(a3) * r2, -HomeKit.FLOOR, sin(a3) * r2))})
			Interiors.furniture(L, gold)
	return n


## stalagmites wherever solid ground meets the way in and the chamber (you walked into walls that could not be seen)
func _walls(n: Node3D, p: Dictionary, gy: Callable, rock: Material) -> void:
	var X := [[], []]; var rg := RandomNumberGenerator.new(); rg.seed = int(p.sd); var R := ceili(p.r)
	for dz in range(-R, R + 1):
		for dx in range(-R, R + 1):
			var q := Vector2i(int(p.x) + dx, int(p.z) + dz)
			if g.wild.tile(q.x, q.y) != Wild.T_CLIFF: continue
			var open := Vector2.ZERO; var touch := false
			for s: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if g.wild.tile(q.x + s.x, q.y + s.y) in [Wild.T_PATH, Wild.T_PLAZA]: open += Vector2(s); touch = true
			if not touch: continue
			var at := Vector2(q) + Vector2(0.5, 0.5) - open.normalized() * 0.4; var k: int = (X[0].size() + X[1].size()) % 2; var t := rg.randf()
			X[k].append(Transform3D(Basis(Vector3.UP, t * TAU).scaled(Vector3(2.5, 2.1 + t * 1.2, 2.5) if k == 0 else Vector3(2.0, 1.9 + t, 2.0)), Vector3(at.x, gy.call(at.x, at.y), at.y)))
	for k in 2:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = GateScape.land_mesh(["stalagmite_a", "stalagmite_b"][k]); mm.instance_count = X[k].size()
		for i in X[k].size(): mm.set_instance_transform(i, X[k][i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = rock; n.add_child(mi)


# ---------------------------------------------------------------- every frame

func tick(dt: float) -> void:
	_mir_tick(dt)
	if K.is_empty() or not g.in_wild or g.in_cave or Wild.deep:
		if body != null: body.queue_free(); body = null
		if near_n != null: near_n.queue_free(); near_n = null
		_mir_clear(); genie_free()
		return
	var p = g.player
	var d := Vector2(K.x - p.x, K.z - p.z).length()
	if body == null and d < 4200.0 and g.turn(): body = _king_model(); add_child(body)
	if body != null and d > 4600.0: body.queue_free(); body = null
	if body != null:
		g.vast._place(body, K.x + 0.5, Wild.gy(K.x, K.z) + 1.0, K.z + 0.5, K.yaw, RKSC)
		# his head turns, very slowly, to follow you
		var hb: Node3D = body.get_node("head")
		if d < 1600.0:
			var a := atan2(p.x - K.x, p.z - K.z) - float(K.yaw); a = clampf(atan2(sin(a), cos(a)), -0.8, 0.8)
			hb.rotation.y += (a - hb.rotation.y) * minf(1.0, dt * 0.06)
	if near_n == null and d < 900.0 and g.turn(): near_n = _build_near()
	elif near_n != null and d > 1100.0: near_n.queue_free(); near_n = null
	if d < 2800.0 and not _seen:
		_seen = true
		if not _lore("king2"): g.say("Something vast stands in the mountains: a stone king, taller than the clouds, in chains.", Color("#e8c070"))
	if d < 1500.0:
		yell -= dt
		if yell <= 0.0:
			yell = 26.0 + randf() * 34.0
			var i := vi % VASE.size(); vi += 1
			g.say("Vaseshamel, the Chained King: " + VASE[i], Color("#e8c070"))
			g.shake(0.45 if d < 600.0 else 0.2); Sfx.play("drone", -6.0 if d < 600.0 else -12.0, 0.85)
			if i == 0: g.vast.lore_open("king2"); g.vast.lore_open("king4")   # "Kneel, servant": now you have stood in his shadow and been called it
	if d < 700.0:
		mir -= dt
		if mir <= 0.0 and mirs.is_empty(): mir = 40.0 + randf() * 45.0; mirage()
	_lamp_tick()


func _lore(id: String) -> bool: return (g.prog.get("rlore", {}) as Dictionary).has(id)


## inside the hollow mountain it is dark
func fog_cap() -> float:
	if not g.in_wild or g.in_cave: return 0.0
	var H := hollow(); if H.is_empty(): return 0.0
	var d := Vector2(g.player.x - H.x, g.player.z - H.z).length()
	if d < H.r + 1.0: return 20.0 if d < 8.5 else 14.0
	return 0.0


# ---------------------------------------------------------------- the gold mirage

func mirage() -> void:
	var p = g.player
	var n := 6 + randi() % 5
	for i in n:
		var a: float = p.yaw + PI + (randf() - 0.5) * 2.2; var r := 9.0 + randf() * 16.0
		var x: float = p.x - sin(a + PI) * r; var z: float = p.z - cos(a + PI) * r
		if g.wild.is_wall(x, z): continue
		var mi := MeshInstance3D.new(); var cn := CylinderMesh.new(); var s := 0.9 + randf() * 1.4
		cn.top_radius = 0.0; cn.bottom_radius = s * 1.3; cn.height = s; cn.radial_segments = 10; mi.mesh = cn
		var m := StandardMaterial3D.new(); m.albedo_color = Color(1.0, 0.78, 0.23, 0.0); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.emission_enabled = true; m.emission = Color("#ffd84a"); m.emission_energy_multiplier = 0.8
		mi.material_override = m; mi.position = Vector3(x, Wild.gy(x, z) + s / 2.0, z); add_child(mi)
		mirs.append({"n": mi, "m": m, "x": x, "z": z, "t": 0.0, "life": 5.0 + randf() * 2.5})
	if not mirs.is_empty(): g.say("Gold! Heaps of it, glittering on the sand...", Color("#ffd84a"))


func _mir_tick(dt: float) -> void:
	tint.color.a = move_toward(tint.color.a, 0.2 if not mirs.is_empty() else 0.0, dt * 0.5)
	if mirs.is_empty(): return
	var p = g.player; var pop := false
	for m in mirs:
		m.t += dt
		var f := minf(minf(1.0, m.t / 0.8), (m.life - m.t) / 1.2)
		m.m.albedo_color.a = maxf(0.0, f) * 0.95
		m.n.rotation.y += dt * 0.3
		if Vector2(m.x - p.x, m.z - p.z).length() < 2.4: pop = true
	if pop: g.say("Your hands close on hot sand. There was never any gold.", Color("#d8c8a0")); _mir_clear(); return
	if mirs.all(func(m): return m.t > m.life): _mir_clear()


func _mir_clear() -> void:
	for m in mirs: m.n.queue_free()
	mirs = []


# ---------------------------------------------------------------- the lamp

func lamp_near():
	if not g.in_wild or Wild.deep: return null
	var H := hollow(); if H.is_empty(): return null
	if Vector2(H.x + 0.5 - g.player.x, H.z + 0.5 - g.player.z).length() < 2.6: return {"n": "rub the lamp"}
	return null


func _lamp_tick() -> void:
	var H := hollow(); if H.is_empty(): return
	var d := Vector2(H.x - g.player.x, H.z - g.player.z).length()
	if d < 12.0: g.vast.lore_open("king3")
	if near_n != null and near_n.has_node("lamp"):
		var gl: OmniLight3D = near_n.get_node("lamp/glow"); gl.light_energy = 1.3 + sin(g.time * 3.0) * 0.4
	if genie != null:
		genie.rotation.y = atan2(g.player.x - H.x, g.player.z - H.z)
		if d > 14.0: genie_free()


func genie_free() -> void:
	if genie != null and is_instance_valid(genie): genie.queue_free()
	genie = null


## G at the lamp: Yusoshi comes out
func rub() -> void:
	var W := wst()
	var H := hollow()
	if genie == null:
		genie = Folk.make("robe", "#3a6ad8", "#9ac8ff", 1.15, 777, "Yusoshi"); genie.position = Vector3(H.x + 0.5, Wild.gy(H.x, H.z) + 1.1, H.z + 0.5); genie.player_ref = g.player; add_child(genie)
	Sfx.play("magic")
	g.vast.lore_open("yusoshi")
	if int(W.get("met", 0)) == 0:
		W.met = 1
		ysay("Ahh... fresh air. Well, cave air. It will do.")
		ysay("I am Yusoshi. You rubbed the lamp, so: wishes. Choose them well.")
		ysay("Some wishes I will not grant. I learned that lesson from a king.")
	open()


# ---------------------------------------------------------------- Yusoshi's wishes (gwS, gwParse, gwPropose, gwConfirm)

func wst() -> Dictionary:
	if not g.prog.has("rwish") or not (g.prog.rwish is Dictionary): g.prog.rwish = {"used": [], "met": 0}
	var W: Dictionary = g.prog.rwish
	if int(W.get("v", 0)) != 2:
		W.v = 2; W.old = (W.get("used", []) as Array).duplicate(); W.ch = maxi(0, 3 - W.old.size()); W.used = []; W.day = day(); W.hist = []; W.once = {}; W.n = 0; W.kind = 0; W.task = null; W.boon = {}
	for k in ["hist", "used"]:
		if not (W.get(k) is Array): W[k] = []
	for k in ["once", "boon"]:
		if not (W.get(k) is Dictionary): W[k] = {}
	return W


func day() -> int: return int(g.sky.dayn) if g.sky else 0


## one wish comes back every three days (two, once he is free)
func regen() -> void:
	var W := wst(); var d := day(); var per := 2 if W.once.has("free") else 3
	if int(W.ch) >= 3: W.day = d; return
	var n := (d - int(W.day)) / per
	if n > 0: W.ch = mini(3, int(W.ch) + n); W.day = int(W.day) + n * per


func lv() -> int: return int(Skills.sk(g).get("L", 1))
func rar_cap() -> int: return mini(7, 2 + lv() / 12 + (1 if int(wst().n) >= 5 else 0))
func coin_base() -> int: return roundi(300 + lv() * lv() * 6)


## the approved actions: the ONLY things a wish can do. Each clamps its own numbers.
func act(a: Dictionary):
	var p = g.player
	match str(a.a):
		"coins":
			var n := clampi(roundi(float(a.get("n", 0))), 1, mini(400000, coin_base() * 30)); p.coins += n; return "+%d coins" % n
		"item":
			var cat: String = a.get("cat", "atk") if a.get("cat", "atk") in ["atk", "arm", "trk"] else "atk"
			var rar := clampi(int(a.get("rar", 0)), 0, mini(7, rar_cap() + mini(2, int(a.get("over", 0)))))
			var it: Dictionary = DB.make_item(rar, maxi(g.floor_n, lv()), cat)
			g.add_pickup("item", p.x, p.z + 0.7, {"it": it})
			return DB.full_name(it)
		"upgrade":
			var w = p.hot[p.hsel] if p.hsel < p.hot.size() else null
			if not (w is Dictionary) or w.get("fang", "") != "" or w.get("anelse", false) or int(w.get("gwUp", 0)) >= 2: return null
			w.gwUp = int(w.get("gwUp", 0)) + 1; w.rar = mini(7, int(w.rar) + 1)
			if w.has("dmg"): w.dmg = roundf(float(w.dmg) * 1.25)
			p.sync_hands()
			return str(w.get("name", "Your weapon")) + " grows stronger"
		"mats":
			var m = g.craft.MATI.get(a.get("id", ""))
			if m == null: return null
			var n2 := clampi(int(a.get("n", 1)), 1, 2 if int(m.rar) >= 5 else (5 if int(m.rar) >= 3 else 12))
			g.craft.add_mat(m.id, n2); return "%d × %s" % [n2, m.n]
		"potions":
			var n3 := clampi(int(a.get("n", 1)), 1, 8); p.potions += n3; return "%d potion%s" % [n3, "s" if n3 > 1 else ""]
		"heal": p.hp = p.max_hp; return "fully healed"
		"xp":
			var n4 := clampi(roundi(float(a.get("n", 0))), 1, Skills.xp_need(lv()) * 2); Skills.give_xp(g, n4); return "+%d EXP" % n4
		"points":
			var n5 := clampi(int(a.get("n", 1)), 1, 4); var Ksk := Skills.sk(g); Ksk.pts = int(Ksk.get("pts", 0)) + n5; return "+%d skill point%s" % [n5, "s" if n5 > 1 else ""]
		"mount":
			if not Mounts.SP.has(a.get("sp", "")) or Mounts.SP[a.sp].lands.is_empty(): return null   # (Duskmane is one, not a kind)
			var c: Dictionary = Mounts.roll(a.sp); var where: String = g.mounts.store(c)
			if where == "": return null
			return c.name + " waits in your " + where
		"reveal":
			if not g.in_wild: return null
			g.exped.reveal({"x": p.x, "z": p.z}, clampf(float(a.get("r", 400)), 100.0, 1200.0), ""); return "places marked on your map"
		"legend":
			var L: Array = Structs.list.filter(func(q): return q.has("leg") and not g.structs.dd().has(q.id))
			if L.is_empty(): return null
			var q2: Dictionary = L.pick_random(); var e: Dictionary = g.structs.mark(q2.id); e.t = Time.get_unix_time_from_system(); e.hint = true
			return "the way to " + q2.name + " is on your map"
		"design":
			var dd: Dictionary = g.exped.lost_design()
			return ("a lost design: " + str(dd.get("n", ""))) if not dd.is_empty() else null
		"lore":
			for id in ["g_space", "g_time", "g_wealth", "g_ruler", "king2", "king3", "king4"]:
				if not _lore(id): g.vast.lore_open(id); return "a chapter of the Chronicle"
			return null
		"title":
			var t: String = str(a.get("t", "the Wishful")).left(28)
			var T: Array = g.prog.get("titles", []); if not t in T: T.append(t)
			g.prog.titles = T; return "you are now known as \"%s\"" % t
		"boon":
			var ok := {"hp": 0.05, "luck": 0.05, "dmg": 0.03, "spd": 0.03, "regen": 1.0, "gold": 0.05}
			var W := wst(); var k: String = a.get("k", "")
			if not ok.has(k) or float(W.boon.get(k, 0.0)) >= ok[k] * 2.0: return null
			W.boon[k] = float(W.boon.get(k, 0.0)) + ok[k]; p.recompute()
			return "a lasting gift: " + {"hp": "+5% health", "luck": "+5% luck", "dmg": "+3% damage", "spd": "+3% speed", "regen": "+1 health a second", "gold": "+5% coins"}[k]
		"friend":
			var key = a.get("key")
			if key == null: return null
			var M: Dictionary = Talk.rel(g, key); M.a = minf(100.0, float(M.a) + 8.0)
			return "someone in Aldmoor has a good day, and thinks of you"
		"charge":
			var W2 := wst(); W2.ch = mini(3, int(W2.ch) + 1); return "a wish returned"
		"kingrest":
			g.vast.lore_open("king4"); yell = 9999.0
			return "far away, the shouting stops. The Chained King sleeps tonight"
	return null


## the stats a granted boon adds
func stats(t: Dictionary) -> void:
	var B: Dictionary = wst().boon if g.prog.has("rwish") else {}
	for k in B:
		if k == "hp": continue
		if t.has(k): t[k] += float(B[k])
func hp_pct() -> float: return float((g.prog.get("rwish", {}) as Dictionary).get("boon", {}).get("hp", 0.0)) if g.prog.has("rwish") and g.prog.rwish is Dictionary else 0.0


const NOSAY := {"greed": ["\"All of it. Unlimited. Forever.\" I have heard that wish before, little one. He is a mountain now. No.", "Ah, the big one. I granted that once. Go and look at him, shouting at the sand. Ask smaller."],
	"more": ["Wishing for wishes. Every master tries it in the first hour. No. But wishes do come back, if you are patient: one every few days."],
	"king": ["Vaseshamel asked never to end. I cannot unmake a wish; I can only regret one. Do not ask me again... unless you can think of a kinder way to ask."],
	"blade": ["Those blades answer to an angel, not to a lamp. Go and ask her yourself. Bring bandages."],
	"gods": ["I am a spark off an anvil. The Gods' gifts are theirs to give. I do know where they keep the door, though. Under the plaza of Aldmoor, I hear."],
	"will": ["No. I will move mountains, but I will not move a heart. Someone died to keep that rule, and I liked him. Bring them flowers instead."],
	"dead": ["The dead belong to Othryx and Lefisha, and neither takes orders from a lamp. I am sorry. Truly."],
	"harm": ["I grant wishes. I do not do murders. Ask for something for yourself."],
	"code": ["I do not know what that is, and I can tell from your face that I should not find out."]}
const NO := [["\\b(infinite|unlimited|endless|all the (gold|coins|money)|every (item|weapon|sword)|everything|max(imum)? (level|stats|everything)|level (999|1000|max)|god ?mode|invincib\\w*|invulnerab\\w*|immortal\\w*|never die|live forever|cannot die|unkillable|one.?shot|kill (everyone|everything|all)|win the game|skip (the )?game|omnipoten\\w*)\\b", "greed"],
	["\\b(more|extra|another|infinite|unlimited|a thousand|100|million) wish(es)?\\b|\\bwish for wish", "more"],
	["\\b(free|release|unchain|save) (the )?(chained king|vaseshamel|king in chains)\\b|\\bundo (his|the king'?s) wish\\b", "king"],
	["\\banelse('s)? blade|last light|shardblade", "blade"], ["\\b(god dragons?'? (gifts?|powers?)|power of (the )?gods?|become a god|godhood)\\b", "gods"],
	["\\b(love me|fall in love with me|marry me|obey me|be my slave|control (him|her|them|people)|make (him|her|them) (love|obey|like))\\b", "will"],
	["\\b(bring back|resurrect|revive|raise) (my|the|a)?\\s*(dead|mother|father|wife|husband|friend|king)\\b|\\bbring .* back (to life|from the dead)\\b", "dead"],
	["\\b(kill|murder|destroy|hurt|curse) (king aldric|the king|lefisha|harishmal|rosa|hilde|everyone in|the town|aldmoor)\\b", "harm"],
	["\\b(delete|erase) (my )?(save|game|file)|console|javascript|eval\\(|<script|run (this|the) (code|command)|cheat (code|menu)|admin|debug mode\\b", "code"]]
const POW := [["\\b(legendary|mythic|godly|divine|ultimate|the best|best (in the world|ever)|most powerful|strongest|worthy of a (legend\\w*|god|king)|unbeatable|perfect)\\b", 3],
	["\\b(powerful|mighty|great|epic|rare|strong|amazing|incredible|huge|enormous|lots of|a fortune|tons of|heaps of|very)\\b", 2],
	["\\b(small|little|simple|modest|tiny|cheap|basic|a few|a bit|some|humble|just a)\\b", 0]]
const WPN := [["sword", "\\b(swords?|blades?|sabres?|rapiers?|katanas?)\\b"], ["axe", "\\b(axes?|hatchets?)\\b"], ["bow", "\\b(bows?|longbows?|crossbows?)\\b"], ["staff", "\\b(staff|staves|rods?)\\b"],
	["spear", "\\b(spears?|lances?|pikes?|halberds?)\\b"], ["hammer", "\\b(hammers?|mauls?|maces?|clubs?)\\b"], ["dagger", "\\b(daggers?|kni(fe|ves))\\b"], ["wand", "\\b(wands?)\\b"], ["shield", "\\b(shields?)\\b"]]
const CLS := ["Minor", "Moderate", "Major", "Legendary"]
## categories in the order they are tried (the first that matches wins)
const CATS := [["s_free", "\\b(you|yusoshi|genie) (were|was|to be|could be|be) free\\b|\\bfree (you|yusoshi|the genie)\\b|\\bset you free\\b|\\byour freedom\\b"],
	["s_nothing", "\\b(wish for )?nothing\\b|\\bi (need|want) nothing\\b|\\bno wish\\b"], ["s_zahir", "\\bzahir\\b|\\byour brother\\b"],
	["s_king", "\\b(king|vaseshamel|him)\\b.*\\b(rest|sleep|peace|quiet|dream)\\b|\\b(rest|sleep|peace)\\b.*\\b(king|vaseshamel)\\b"],
	["s_own", "\\b(what do you|what would you) (want|wish)\\b|\\byour (own )?wish\\b|\\bwhat is your wish\\b"],
	["food", "\\b(pie|cake|bread|soup|stew|supper|dinner|breakfast|lunch|something to eat|food|a meal|snack)\\b"],
	["upgrade", "\\b(sharpen|upgrade|improve|strengthen|enchant|bless|empower)\\b.*\\b(my|this)\\b|\\bmake my (sword|weapon|blade|axe|bow|staff)\\b.*\\b(stronger|better|sharper)\\b|\\bbetter weapon\\b|\\bfiner weapon\\b"],
	["weapon", "\\bweapons?\\b|\\bsomething to fight with\\b|\\b(swords?|blades?|sabres?|rapiers?|katanas?|axes?|hatchets?|bows?|longbows?|crossbows?|staff|staves|spears?|lances?|hammers?|maces?|daggers?|knives|knife|wands?|shields?)\\b"],
	["armor", "\\b(armou?r|helm(et)?|chest ?plate|breastplate|boots|greaves|gauntlets|mail|plate|protection|something to wear)\\b"],
	["trinket", "\\b(rings?|amulets?|necklaces?|trinkets?|charms?|accessor\\w*|jewel\\w*|talismans?)\\b"],
	["coins", "\\b(coins?|gold|money|rich\\w*|wealth\\w*|treasure chest|fortune|silver|cash|a raise)\\b"],
	["potions", "\\b(potions?|elixirs?|medicine)\\b"], ["heal", "\\b(heal me|healed|restore me|cure me|i am hurt|i am dying|health back|full health)\\b"],
	["dragon", "\\b(dragon)\\b.*\\b(pet|mount|ride|tame|friend|of my own)\\b|\\b(pet|tame|ride|my own) dragon\\b"],
	["mount", "\\b(horse|steed|mount|unicorn|pegasus|griffin|gryphon|something to ride|to ride|pony|stag|wolf to ride|pet|companion|creature|beast|animal)\\b"],
	["points", "\\b(skill points?|talent points?|attribute points?)\\b"], ["xp", "\\b(level up|levels?|experience|exp|xp|stronger character|grow stronger faster)\\b"],
	["b_dmg", "\\b(stronger|strength|more damage|hit harder)\\b"], ["b_spd", "\\b(faster|speed|quick\\w*|swift\\w*)\\b"], ["b_luck", "\\b(luck\\w*|fortunate|fortune's favou?r)\\b"],
	["b_hp", "\\b(health|tougher|hardier|longer life|more life|vitality)\\b"],
	["design", "\\b(recipe|blueprint|design|schematic|how to (forge|make|craft))\\b"],
	["mats", "\\b(materials?|ore|ingots?|wood|leather|cloth|gems?|crystals?|stone|iron|steel|herbs?)\\b"],
	["treasure", "\\b(treasure|secret place|hidden place|legendary place|treasure map|something hidden|a secret)\\b"],
	["reveal", "\\b(map|show me|reveal|where is|where are|see the (whole )?world|explore|unknown places|find .* for me)\\b"],
	["quest", "\\b(quest|adventure|task|challenge|something to do|purpose)\\b"], ["house", "\\b(house|home|castle|estate|cottage|land of my own|property)\\b"],
	["title", "\\b(title|famous|fame|known as|called|call me|name me|remembered|renown|a name)\\b"],
	["lore", "\\b(story|lore|history|truth|tell me about|secret of|know (about|the truth)|what happened)\\b"],
	["friend", "\\b(happy|happiness|joy|good day|luck) for\\b|\\bfor (my (friend|mother|father|wife|husband)|someone else|the town|everyone)\\b|\\bfriend\\b"]]


static func _re(p: String) -> RegEx:
	var r := RegEx.new(); r.compile(p); return r


func parse(raw: String) -> Dictionary:
	var n := " " + raw.to_lower().replace("’", "'") + " "
	var cl := RegEx.new(); cl.compile("[^a-z0-9\\s'?!.,-]"); n = cl.sub(n, " ", true)
	var R := {"raw": raw.left(200), "n": n, "pow": 1, "q": 0}
	for q in NO:
		if _re(q[0]).search(n): R.no = q[1]; return R
	for q in POW:
		if _re(q[0]).search(n): R.pow = q[1]; break
	var m := _re("\\b(\\d[\\d,]*)\\s*(k|thousand|million|m)?\\b").search(n)
	if m:
		var v := float(m.get_string(1).replace(",", ""))
		var u := m.get_string(2)
		if u in ["k", "thousand"]: v *= 1000.0
		if u in ["million", "m"]: v *= 1e6
		R.q = v
	for c in CATS:
		if _re(c[1]).search(n):
			R.cat = c[0]; break
	if R.get("cat", "") == "weapon":
		for w in WPN:
			if _re(w[1]).search(n): R.w = w[0]; break
	if R.get("cat", "") == "mount":
		for k in Mounts.SP:
			if n.contains(" " + k) and not Mounts.SP[k].lands.is_empty(): R.sp = k; break
		if _re("\\bfriend\\b").search(n) and not _re("\\b(pet|beast|animal|creature)\\b").search(n): R.cat = "friend"
	if R.get("cat", "") == "title":
		var tm := _re("\\b(?:known as|called|call me|name me|title of|title) (?:the )?([a-z][a-z' -]{2,24})").search(n)
		if tm: R.t = "the " + tm.get_string(1).strip_edges().capitalize()
	if R.get("cat", "") == "mats":
		for mm in g.craft.MATS:
			if not mm.b in ["gate", "yorn"] and n.contains(" " + str(mm.n).to_lower() + " "): R.mid = mm.id; break   # what gates and Great Beasts give is earned, not wished for
	return R


## what Yusoshi proposes: a list of options, each a list of approved actions (gwPropose)
func propose(raw: String) -> Dictionary:
	var W := wst(); var R := parse(raw); var L := lv(); var B := coin_base(); var cap := rar_cap()
	var cat: String = R.get("cat", "unknown")
	var last = W.hist.back() if not W.hist.is_empty() else null
	var again: bool = last != null and last.c == cat and not cat.begins_with("s_")
	var P := {"raw": R.raw, "cat": cat, "cls": int(R.pow), "say": "", "opts": [], "free": false, "kind": false}
	if R.has("no"):
		P.cls = 4; P.say = (NOSAY[R.no] as Array).pick_random(); P.refused = true
		if R.no == "greed": P.opts = [{"l": "Ask for a fair purse instead (%d coins)" % (B * 4), "acts": [{"a": "coins", "n": B * 4}], "cls": 1}]
		return P
	var cost := func(rar: int) -> int: return roundi(B * (8 if rar >= 6 else 5))
	var TASKS := {"greatfoes": {"c": "big", "n": 5, "t": "Defeat five great foes"}, "places": {"c": "places", "n": 5, "t": "Find five forgotten places"}, "bosses": {"c": "boss", "n": 2, "t": "Defeat two bosses"}}
	var RN: Array = DB.RN
	var an := func(r: int) -> String: return ("An " if str(RN[r]).left(1) in ["A", "E", "I", "O", "U"] else "A ") + str(RN[r])
	var item_opts := func(icat: String, label: String) -> Array:
		var want: int = [1, mini(cap, 2), mini(cap + 1, 4), 6][int(R.pow)]; var rar := mini(want, 7)
		if int(R.pow) <= 1: return [{"l": an.call(mini(rar, cap)) + " " + label, "acts": [{"a": "item", "cat": icat, "rar": mini(rar, cap)}], "cls": int(R.pow)}]
		if int(R.pow) == 2: return [{"l": "%s %s, for %d coins" % [an.call(rar), label, cost.call(rar)], "acts": [{"a": "item", "cat": icat, "rar": rar, "over": 1}], "cost": cost.call(rar), "cls": 2},
			{"l": "%s %s, for a task" % [an.call(rar), label], "acts": [{"a": "item", "cat": icat, "rar": rar, "over": 1}], "task": TASKS.greatfoes, "cls": 2},
			{"l": an.call(mini(cap, 2)) + " one, now", "acts": [{"a": "item", "cat": icat, "rar": mini(cap, 2)}], "cls": 1}]
		if L < 30: return [{"l": "Not yet. But %s %s, for a task" % [an.call(mini(cap + 1, 4)).to_lower(), label], "acts": [{"a": "item", "cat": icat, "rar": mini(cap + 1, 4), "over": 1}], "task": TASKS.greatfoes, "cls": 2},
			{"l": "Where a legend is hidden (your map)", "acts": [{"a": "legend"}], "cls": 1}]
		return [{"l": "%s %s, for a hard task" % [an.call(mini(7, cap + 2)), label], "acts": [{"a": "item", "cat": icat, "rar": mini(7, cap + 2), "over": 2}], "task": TASKS.bosses, "cls": 3},
			{"l": "Where a legend is hidden (your map)", "acts": [{"a": "legend"}], "cls": 1}]
	match cat:
		"weapon":
			P.say = (["Another one? What did you do with the last? No, do not tell me.", "You do go through them."] if again else (["A blade worthy of a legend. Mm. Legends are earned, even from a lamp.", "The best in the world? I made one of those once. It ended badly for a kingdom."] if int(R.pow) >= 3 else (["A proper weapon. I can do that. It will not be free.", "Something with a bit of weight to it. Yes."] if int(R.pow) == 2 else ["A %s. Sensible. I like sensible." % R.get("w", "weapon"), "Easily done."]))).pick_random()
			P.opts = item_opts.call("atk", R.get("w", "weapon"))
		"armor": P.say = ["Armour. The wish of someone who plans to still be alive next week. I approve.", "Something between you and the teeth. Wise."].pick_random(); P.opts = item_opts.call("arm", "piece of armour")
		"trinket": P.say = ["Something shiny. I am fond of shiny; I live in brass.", "A trinket. Small wishes are the safest kind."].pick_random(); P.opts = item_opts.call("trk", "trinket")
		"upgrade":
			P.say = ["Hold it out. Let me look. Hm. Yes, I can do something with that.", "The one in your right hand? It has good bones."].pick_random(); P.cls = 2
			P.opts = [{"l": "Raise the weapon in your right hand (one rarity, 25% stronger) for %d coins" % (B * 4), "acts": [{"a": "upgrade"}], "cost": B * 4, "cls": 2}, {"l": "The same, for a task", "acts": [{"a": "upgrade"}], "task": TASKS.greatfoes, "cls": 2}]
		"coins":
			var want: float = float(R.q) if float(R.q) > 0.0 else float([B, B * 4, B * 12, B * 30][int(R.pow)])
			var cls := 0 if want <= B * 1.5 else (1 if want <= B * 5 else (2 if want <= B * 14 else 3))
			var give := int(minf(want, float([B, B * 4, B * 12, mini(400000, B * 30)][cls])))
			P.cls = cls
			P.say = "Gold again. I knew a king like that." if again else (["A fortune. Careful: the last man who asked me for gold got all of it.", "That much? I can do it. You will work for it first."] if cls >= 3 else (["A heavy purse. I will want something back."] if cls == 2 else ["Coins. The simplest wish there is.", "Easily done. Do not spend it all on pies."])).pick_random()
			P.opts = [{"l": "%d coins" % give, "acts": [{"a": "coins", "n": give}], "cls": cls}] if cls <= 1 else [{"l": "%d coins, for a task" % give, "acts": [{"a": "coins", "n": give}], "task": TASKS.bosses if cls >= 3 else TASKS.places, "cls": cls}, {"l": "%d coins, now" % (B * 4), "acts": [{"a": "coins", "n": B * 4}], "cls": 1}]
			if float(R.q) > give: P.say += " (I will not give %d. This is what a kingdom could spare.)" % int(R.q)
		"potions": P.cls = 0; P.say = "Potions. Practical."; var pn := 6 if int(R.pow) >= 2 else 3; P.opts = [{"l": "%d healing potions" % pn, "acts": [{"a": "potions", "n": pn}], "cls": 0}]
		"heal": P.cls = 0; P.free = true; P.say = "Sit down before you fall down. That one is not a wish; that is just manners."; P.opts = [{"l": "Be healed (no wish spent)", "acts": [{"a": "heal"}], "cls": 0}]
		"food":
			var had: bool = W.once.has("pie"); P.cls = 0; P.free = not had
			P.say = "More pie? I am a genie, not a bakery. Fine." if had else "A pie! Four hundred years of kings asking for the world, and somebody finally asks for supper. On the house."
			P.opts = [{"l": "A hot pie (and two potions)" + (", no wish spent" if P.free else ""), "acts": [{"a": "potions", "n": 2}, {"a": "heal"}], "cls": 0, "once": null if had else "pie"}]
		"dragon":
			P.cls = 3; P.say = "A dragon of your own. They are not given; they choose. But I can point you at the ones who know how to be chosen."
			P.opts = [{"l": "A griffin, for a hard task", "acts": [{"a": "mount", "sp": "griffin"}], "task": TASKS.bosses, "cls": 3}, {"l": "Places where beasts gather (your map)", "acts": [{"a": "reveal", "r": 600}], "cls": 1}]
		"mount":
			var fancy: Array = ["unicorn", "pegasus", "griffin"].filter(func(k): return Mounts.SP.has(k))
			var pick: String = R.get("sp", "") if Mounts.SP.has(R.get("sp", "")) else (fancy.pick_random() if int(R.pow) >= 2 and not fancy.is_empty() else "horse")
			P.cls = 2 if pick in fancy else 1
			P.say = ["Something with legs and opinions. You need a stable with room, mind.", "A steed! I do enjoy making those."].pick_random()
			P.opts = [{"l": "A %s, for %d coins" % [pick, B * 6], "acts": [{"a": "mount", "sp": pick}], "cost": B * 6, "cls": 2}, {"l": "A %s, for a task" % pick, "acts": [{"a": "mount", "sp": pick}], "task": TASKS.places, "cls": 2}, {"l": "A good horse, now", "acts": [{"a": "mount", "sp": "horse"}], "cls": 1}] if P.cls >= 2 else [{"l": "A " + pick, "acts": [{"a": "mount", "sp": pick if Mounts.SP.has(pick) else "horse"}], "cls": 1}]
		"points": P.cls = 2; P.say = "A shortcut. I can give you a little of one."; P.opts = [{"l": "3 skill points, for a task", "acts": [{"a": "points", "n": 3}], "task": TASKS.greatfoes, "cls": 2}, {"l": "1 skill point, now", "acts": [{"a": "points", "n": 1}], "cls": 1}]
		"xp":
			var need := Skills.xp_need(L)
			P.cls = 2 if int(R.pow) >= 2 else 1; P.say = ["I cannot live your life for you. I can hurry a chapter.", "Experience, without the experiences. Well. A little."].pick_random()
			P.opts = [{"l": "Enough EXP for about two levels, for a task", "acts": [{"a": "xp", "n": need * 2}], "task": TASKS.places, "cls": 2}, {"l": "Half a level, now", "acts": [{"a": "xp", "n": need / 2}], "cls": 1}] if int(R.pow) >= 2 else [{"l": "Half a level of EXP", "acts": [{"a": "xp", "n": need / 2}], "cls": 1}]
		"b_dmg", "b_spd", "b_luck", "b_hp":
			P.cls = 3; P.say = "To be changed for good. That is the dangerous kind. A small one, then, and you will earn it."
			P.opts = [{"l": "A lasting gift, for a hard task", "acts": [{"a": "boon", "k": cat.substr(2)}], "task": TASKS.bosses, "cls": 3}, {"l": "A blessing for today only: full health", "acts": [{"a": "heal"}], "cls": 0}]
		"design": P.cls = 2; P.say = "A design. The first smiths left a few lying about; I was there."; P.opts = [{"l": "A lost forge design, for %d coins" % (B * 5), "acts": [{"a": "design"}], "cost": B * 5, "cls": 2}, {"l": "The same, for a task", "acts": [{"a": "design"}], "task": TASKS.places, "cls": 2}]
		"mats":
			var id: String = R.get("mid", "")
			if id == "":
				var land: String = Wild.land_at(g.player.x, g.player.z) if g.in_wild else "plains"
				var pool: Array = g.craft.MATS.filter(func(mm): return mm.b == land and int(mm.rar) <= mini(cap, int(R.pow) + 1) and mm.line != "trophy")
				id = (pool.pick_random() if not pool.is_empty() else g.craft.MATS[0]).id
			var mt: Dictionary = g.craft.MATI[id]
			P.cls = 2 if int(mt.rar) >= 5 else (1 if int(mt.rar) >= 3 else 0)
			P.say = ["Raw stuff. A maker, are you? Good.", "Materials I can do. The making is your business."].pick_random()
			P.opts = [{"l": "%d × %s" % [2 if int(mt.rar) >= 5 else (5 if int(mt.rar) >= 3 else 12), mt.n], "acts": [{"a": "mats", "id": id, "n": 12}], "cls": P.cls, "cost": B * 3 if P.cls >= 2 else 0}]
		"treasure": P.cls = 1; P.say = "I will not hand you treasure. I will tell you where some is. It is better that way; you will have a story afterwards."; P.opts = [{"l": "The way to a legendary place (your map)", "acts": [{"a": "legend"}], "cls": 1}, {"l": "Hidden places near you (your map)", "acts": [{"a": "reveal", "r": 500}], "cls": 0}]
		"reveal": P.cls = 1 if int(R.pow) >= 2 else 0; P.say = "To see. That costs me nothing and you a great deal of walking."; P.opts = [{"l": "Mark hidden places for %d paces around you" % (1000 if int(R.pow) >= 2 else 400), "acts": [{"a": "reveal", "r": 1000 if int(R.pow) >= 2 else 400}], "cls": P.cls}]
		"quest": P.cls = 0; P.free = true; P.say = "You wish for something to DO? Oh, I like you. Here: no wish spent, and I will owe you one."; P.opts = [{"l": "Take Yusoshi's errand: find five forgotten places (reward: a wish back)", "acts": [{"a": "charge"}], "task": TASKS.places, "cls": 0}]
		"house": P.cls = 2; P.say = "I do not build houses; the last palace I made is under a desert. But I can fill the purse that buys one."; P.opts = [{"l": "%d coins toward a home, for a task" % (B * 10), "acts": [{"a": "coins", "n": B * 10}], "task": TASKS.places, "cls": 2}, {"l": "%d coins, now" % (B * 3), "acts": [{"a": "coins", "n": B * 3}], "cls": 1}]
		"title": P.cls = 0; P.say = "A name! Names are free; it is living up to them that costs."; var tt: String = R.get("t", "the Wishful"); P.opts = [{"l": "Be known as \"%s\"" % tt, "acts": [{"a": "title", "t": tt}], "cls": 0}]
		"lore": P.cls = 1; P.say = "You want to KNOW things. That was my wish too, once."; P.opts = [{"l": "A hidden chapter of the Chronicle", "acts": [{"a": "lore"}], "cls": 1}]
		"friend":
			P.cls = 0; P.kind = true; P.say = "For someone else? ...Nobody has wished for someone else since before the desert. Yes. Gladly."
			var pk = null
			if g.people and not g.people.list.is_empty(): pk = "folk:" + str(g.people.list.pick_random().fid)
			P.opts = [{"l": "A good day for someone in Aldmoor", "acts": [{"a": "friend", "key": pk if pk != null else "n:Rosa"}], "cls": 0}]
		"s_nothing":
			var had2: bool = W.once.has("nothing"); P.cls = 0; P.free = true
			P.say = "Still nothing? You are a restful sort of master." if had2 else "Nothing. You rubbed the lamp to wish for nothing. ...Do you know, I think that is the kindest thing anyone has said to me in four hundred years. Have a wish back."
			P.opts = [] if had2 else [{"l": "Accept his thanks (a wish returned)", "acts": [{"a": "charge"}], "cls": 0, "once": "nothing"}]
		"s_zahir":
			P.cls = 0; P.free = true; P.kind = not W.once.has("zahir")
			P.say = "Zahir. My brother. He granted a wish that should not have been granted, for a master who asked him to forget who he was. He forgot. He is still in his lamp, somewhere in this desert, waiting for someone to tell him his own name." + ("" if W.once.has("zahir") else " ...Thank you for asking. Nobody asks.")
			P.opts = [] if W.once.has("zahir") else [{"l": "Promise to say his name, if you ever find his lamp", "acts": [{"a": "title", "t": "Friend of the Lamp"}], "cls": 0, "once": "zahir"}]
		"s_king":
			P.cls = 1; P.kind = true
			P.say = "He slept, that night. I listened. Thank you." if W.once.has("king") else "Not to free him. To let him rest. ...That is a kinder way to ask. I cannot unmake his wish. But one night of sleep, after four hundred years of shouting? Yes. I can do that. I would like to do that."
			P.opts = [] if W.once.has("king") else [{"l": "Give the Chained King one night of sleep", "acts": [{"a": "kingrest"}], "cls": 1, "once": "king"}]
		"s_own": P.cls = 0; P.free = true; P.say = "My wish? Nobody has ever... I would like to see the sea. I have granted four oceans and never seen one. And I would like someone to rub the lamp, one day, and ask for nothing."
		"s_free":
			var k := int(W.get("kind", 0))
			if W.once.has("free"): P.say = "I AM free. I stay because I like it here, and because you still need a pie now and then."; P.free = true
			elif k < 3: P.cls = 0; P.free = true; P.say = "Free. Hah. A genie is freed by a master who has learned to wish for other people. You have made %d such wish%s. Come back when it is three, and ask me again." % [k, "" if k == 1 else "es"]
			else:
				P.cls = 3; P.free = true; P.say = "You mean it. You have wished for others three times, and now for me. ...I have been in this lamp since it was cast. I do not know what I am outside it."
				P.opts = [{"l": "Free Yusoshi", "acts": [{"a": "title", "t": "Friend of the Lamp"}, {"a": "boon", "k": "luck"}, {"a": "charge"}], "cls": 3, "once": "free"}]
		_:
			P.cls = 0; P.free = true; P.unknown = true
			P.say = ["I have granted wishes in nine languages and I did not follow that at all. Try me again: a weapon, armour, gold, a steed, knowledge, a place, a lesson, something for a friend...", "Hm. Words, but no wish in them that I can find. What is it you actually want?"].pick_random()
	for o in P.opts: P.cls = maxi(int(P.cls), int(o.get("cls", 0)))
	return P


func task_val(c: String) -> int:
	match c:
		"big", "boss": return int(g.life.get("bosses", 0)) + int(g.life.get("elders", 0)) / 3 if c == "big" else int(g.life.get("bosses", 0))
		"places": return g.structs.dd().values().filter(func(e): return e.get("ex", false) or e.has("t")).size()
		"kind": return int(wst().get("kind", 0))
	return 0


func confirm(i: int) -> void:
	var W := wst()
	if prop == null or i >= prop.opts.size(): return
	var P: Dictionary = prop; var o: Dictionary = P.opts[i]
	regen()
	var need: bool = not P.free
	if o.get("once") != null and W.once.has(o.once): ysay("I have done that for you already."); return
	if need and int(W.ch) < 1: ysay("The lamp is cold. No wishes left: one returns every few days."); return
	if o.has("task"):
		if W.task != null: ysay("You already owe me a task: %s. One at a time." % W.task.t); return
		if need: W.ch = int(W.ch) - 1
		W.task = {"t": o.task.t, "c": o.task.c, "n": o.task.n, "b": task_val(o.task.c), "acts": o.acts, "once": o.get("once")}
		W.hist.append({"c": P.cat, "d": day()}); if W.hist.size() > 12: W.hist.pop_front()
		prop = null
		ysay("Then it is a bargain. %s, and come back. I will keep my half ready." % o.task.t); g.save_now(); return
	if int(o.get("cost", 0)) > 0:
		if g.player.coins < int(o.cost): ysay("You do not have %d coins. I checked." % int(o.cost)); return
		g.player.coins -= int(o.cost)
	if need: W.ch = int(W.ch) - 1
	var got := grant(o.acts)
	if o.get("once") != null: W.once[o.once] = 1
	if P.kind: W.kind = int(W.get("kind", 0)) + 1
	W.n = int(W.n) + 1; W.hist.append({"c": P.cat, "d": day()}); if W.hist.size() > 12: W.hist.pop_front()
	W.used.append(P.cat)
	g.life.wishes = int(g.life.get("wishes", 0)) + 1
	prop = null
	if got.is_empty():
		var why: String = {"mount": "you need a stable with room.", "upgrade": "hold a weapon I am allowed to touch in your right hand.", "reveal": "there is nothing left to show you here.", "legend": "there is nothing left to show you here."}.get(str(o.acts[0].a), "ask me for something else.")
		ysay("I tried. The world would not take it: " + why)
		if need: W.ch = int(W.ch) + 1
		if int(o.get("cost", 0)) > 0: g.player.coins += int(o.cost)
	else:
		ysay("Done: " + "; ".join(got) + "." + ((" %d wish%s left." % [W.ch, "" if int(W.ch) == 1 else "es"]) if need else ""))
		Sfx.play("chest"); g.shake(0.3)
	g.save_now()


func grant(acts: Array) -> Array:
	var out: Array = []
	for a in acts.slice(0, 4):
		var r = act(a)
		if r != null: out.append(str(r))
	return out


func task_claim() -> void:
	var W := wst(); var T = W.task
	if T == null: return
	var v := task_val(T.c) - int(T.b)
	if v < int(T.n): ysay("Not yet. %s: %d/%d." % [T.t, maxi(0, v), int(T.n)]); return
	var got := grant(T.acts)
	if T.get("once") != null: W.once[T.once] = 1
	W.task = null; W.n = int(W.n) + 1; g.life.wishes = int(g.life.get("wishes", 0)) + 1
	ysay("You did it. A bargain is a bargain. " + ("Done: " + "; ".join(got) + "." if not got.is_empty() else "...though the world will not take the gift just now. Make room, and wish again; I will not charge you."))
	if got.is_empty(): W.ch = mini(3, int(W.ch) + 1)
	g.save_now()


func task_drop() -> void:
	var W := wst(); W.task = null; W.ch = mini(3, int(W.ch) + 1)
	ysay("Then the bargain is off. No harm done; have the wish back.")


func ysay(t: String) -> void:
	log.append(["y", t]); if log.size() > 14: log.pop_front()


## you say it in your own words
func send(t: String) -> void:
	t = t.strip_edges()
	if t.length() < 2: return
	log.append(["m", t.left(200)])
	var P := propose(t)
	ysay(P.say)
	prop = P if not P.opts.is_empty() else null
	if P.kind and P.opts.is_empty(): var W := wst(); W.kind = int(W.get("kind", 0)) + 1


func open() -> void:
	var W := wst(); regen()
	if log.is_empty(): ysay("You again! Good. I was hoping it was you." if W.once.has("free") else ("Back again. What will it be this time? Say it in your own words." if int(W.n) > 0 else "Tell me what you wish for, in your own words. I will tell you what I can do about it, and what it costs. Nothing happens until you agree."))
	g.stations.open("lamp")


func _process(_dt: float) -> void:
	var on: bool = g != null and g.stations.visible and g.stations.mode == "lamp"
	if on != input.visible:
		input.visible = on
		if on: input.grab_focus()
		else: input.release_focus()


## the lamp's window (gwDraw), in the stations window; the text box sits under it
func draw(s, R: Rect2, x: float, y: float) -> void:
	var W := wst()
	s._txt(Vector2(x, y), "Yusoshi of the Lamp", 26, Color("#9ac8ff"))
	s._txt(Vector2(x + UIKit.measure("Yusoshi of the Lamp", 26) + 16, y), "✦".repeat(int(W.ch)) + "✧".repeat(maxi(0, 3 - int(W.ch))), 22, Color("#ffd860"))
	y += 22
	s._txt(Vector2(x, y), "%d wish%s left of 3. One returns every %d days." % [W.ch, "" if int(W.ch) == 1 else "es", 2 if W.once.has("free") else 3], 13, Color("#9aa8d8"))
	y += 16
	var Wd := minf(760.0, R.size.x - 80)
	for e in log.slice(maxi(0, log.size() - 8)):
		if e[0] == "m": y = s._wrap(Vector2(x + 120, y + 4), "“" + e[1] + "”", 14, Color("#ffe8b0"), Wd - 120)
		else: y = s._wrap(Vector2(x, y + 4), "Yusoshi: " + e[1], 14, Color("#e8eeff"), Wd)
	y += 10
	if prop != null:
		s._txt(Vector2(x, y + 14), "His offer · a %s wish%s" % [CLS[mini(3, int(prop.cls))], " · no wish spent" if prop.free else ""], 13, Color("#d0a0ff"))
		y += 22
		for i in prop.opts.size():
			s._btn(Rect2(x, y, Wd, 26), prop.opts[i].l, "kgok", i); y += 30
		s._btn(Rect2(x, y, 120, 26), "No, thank you", "kgno", null); y += 34
	if W.task != null:
		var T: Dictionary = W.task
		s._txt(Vector2(x, y + 16), "Your bargain: %s (%d/%d)" % [T.t, clampi(task_val(T.c) - int(T.b), 0, int(T.n)), int(T.n)], 14, Color("#ffd860"))
		s._btn(Rect2(x + 420, y, 80, 24), "Claim", "kgtask", null); s._btn(Rect2(x + 510, y, 110, 24), "Call it off", "kgdrop", null); y += 34
	var box := UIKit.to_screen(s, Rect2(x, y, Wd - 100, 34))   # what you type, under what was said
	input.position = box.position; input.size = box.size
	s._btn(Rect2(x + Wd - 90, y, 90, 34), "Wish", "kgsend", null)
	s._wrap(Vector2(x, y + 54), "Try: a weapon, armour, gold, a steed, a lesson, a place, a design, a title, the truth, something for a friend. Big wishes cost coins or a task. Some he will not grant.", 12, Color("#6a78a8"), Wd)


func ui_act(a: String, arg) -> void:
	match a:
		"kgok": confirm(int(arg))
		"kgno": prop = null; ysay("As you like. Think it over.")
		"kgtask": task_claim()
		"kgdrop": task_drop()
		"kgsend": send(input.text); input.text = ""


# ---------------------------------------------------------------- the world map

func map_marks(wm) -> void:
	if K.is_empty(): return
	if not wm._sym(Vector2(K.x, K.z), "titan", 24, Color("#e8c070")): wm._dot(Vector2(K.x, K.z), 6.0, Color("#e8c070"))
	wm._txt(wm.to_screen(Vector2(K.x, K.z)) + Vector2(0, -10), "The Chained King", 11, Color("#e8c070"))
