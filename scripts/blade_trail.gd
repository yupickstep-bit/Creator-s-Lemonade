class_name BladeTrail
extends MeshInstance3D
## The streak a melee blow leaves (the owner, 21 Dec 2026: "a thin short-lived streak drawn exactly where the blade's
## edge travels"; it replaces the old flat arc drawn round you at the moment of the hit). A ribbon spanned between the
## striking part's inner and outer points as they really were over the last moment: bright along the edge, fading
## to nothing inward and with age, and only as strong as the blade is fast (a slow wind-up or recovery leaves none).
## First person feeds it from the view model's poses between frames (Game._trail_tick: in the camera's frame), third
## person from the weapon in your body's hand once a frame (world space; smooth = true bends the ribbon through
## those samples). Numbers: data/combat_feel.json "trail".

var pts: Array = []        # [{a: inner, b: outer, age: s, k: strength 0..1}], oldest first
var smooth := false        # Catmull-Rom between samples (third person: one sample a frame)
var col := Color("#dcd6cc")
var _im := ImmediateMesh.new()
var _mat := StandardMaterial3D.new()


static func num(k: String, def: float) -> float: return CombatFeel.num("trail." + k, def)


func _init() -> void:
	mesh = _im
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.vertex_color_use_as_albedo = true
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 4.0


## a sample: the striking part from a (inner) to b (outer), k how strong (0..1, from its speed), already age s old
func push(a: Vector3, b: Vector3, k: float, age := 0.0) -> void:
	pts.append({"a": a, "b": b, "k": clampf(k, 0.0, 1.0), "age": age})
	while pts.size() > 96: pts.pop_front()


## a strength for a speed (m/s of the outer point): none below trail.v0, full from trail.v1
static func strength(v: float) -> float:
	var v0 := num("v0", 3.0); var v1 := num("v1", 9.0)
	return clampf((v - v0) / maxf(0.01, v1 - v0), 0.0, 1.0)


func clear() -> void:
	pts.clear()
	_im.clear_surfaces()


## age the samples by dt (the caller slows it in a hit-stop, so the streak holds with the blade) and redraw
func tick(dt: float) -> void:
	var life := num("life", 0.11)
	for p in pts: p.age = float(p.age) + dt
	while not pts.is_empty() and float(pts[0].age) >= life: pts.pop_front()
	_im.clear_surfaces()
	if pts.size() < 2: return
	var any := false
	for p in pts:
		if float(p.k) > 0.01: any = true; break
	if not any: return
	var L: Array = _smoothed() if smooth else pts
	var a0 := num("alpha", 0.6)
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in L.size():
		var p: Dictionary = L[i]
		var f := clampf(1.0 - float(p.age) / life, 0.0, 1.0)
		var al := a0 * float(p.k) * f * f
		if i == L.size() - 1: al *= 0.6   # the newest sample sits at the blade itself
		var ci := col; ci.a = 0.0
		var co := col; co.a = al
		_im.surface_set_color(ci); _im.surface_add_vertex(p.a)
		_im.surface_set_color(co); _im.surface_add_vertex(p.b)
	_im.surface_end()


## the samples with three more bent in between each pair (Catmull-Rom on both edges)
func _smoothed() -> Array:
	var o: Array = []
	var n := pts.size()
	for i in n - 1:
		var p0: Dictionary = pts[maxi(0, i - 1)]; var p1: Dictionary = pts[i]
		var p2: Dictionary = pts[i + 1]; var p3: Dictionary = pts[mini(n - 1, i + 2)]
		for j in 4:
			var u := j / 4.0
			o.append({"a": _cr(p0.a, p1.a, p2.a, p3.a, u), "b": _cr(p0.b, p1.b, p2.b, p3.b, u),
				"k": lerpf(float(p1.k), float(p2.k), u), "age": lerpf(float(p1.age), float(p2.age), u)})
	o.append(pts[n - 1])
	return o


static func _cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, u: float) -> Vector3:
	var u2 := u * u; var u3 := u2 * u
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3)
