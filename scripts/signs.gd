class_name Signs
extends RefCounted
## Signs instead of floating text (owner, 20 Dec 2026): a shop's name is painted on a wooden board that hangs where you'd
## expect one, readable from both faces; a person's name is a small tag over their head, not a big floating banner.

const WOOD := "world/dark_planks"
static var _wood: Material = null


static func _board_mat() -> Material:
	if _wood == null:
		var m: StandardMaterial3D = Art.pack_material(WOOD, Color(0.75, 0.62, 0.48), true, false)
		if m == null:
			m = StandardMaterial3D.new(); m.albedo_color = Color("#5a3e26"); m.roughness = 0.9
		_wood = m
	return _wood


## a small name over someone's head (or over a thing you use)
static func tag(par: Node3D, text: String, pos: Vector3, c := Color("#f6cf4e")) -> Label3D:
	var l := Label3D.new(); l.text = text; l.modulate = c; l.font = UIFont.body(); l.font_size = 30; l.pixel_size = 0.0028
	l.outline_size = 7; l.outline_modulate = Color(0, 0, 0, 0.85); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos; par.add_child(l)
	return l


## a wooden board with the words on both faces; yaw turns it (0: its faces look along z). w is its width in metres.
static func board(par: Node3D, text: String, pos: Vector3, yaw := 0.0, c := Color("#f0d08a"), w := 1.6, h := 0.46) -> Node3D:
	var n := Node3D.new(); n.position = pos; n.rotation.y = yaw; par.add_child(n)
	var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(w, h, 0.07); b.mesh = bm; b.material_override = _board_mat(); n.add_child(b)
	var trim := StandardMaterial3D.new(); trim.albedo_color = Color("#2a2420"); trim.metallic = 0.5; trim.roughness = 0.5
	for sy in [-1.0, 1.0]:   # iron edging along the top and bottom
		var e := MeshInstance3D.new(); var em := BoxMesh.new(); em.size = Vector3(w + 0.02, 0.035, 0.085); e.mesh = em; e.material_override = trim
		e.position.y = sy * h / 2.0; n.add_child(e)
	var px := minf(0.0034, (w - 0.16) / maxf(1.0, text.length() * 0.62 * 48.0))
	for side in [1.0, -1.0]:
		var l := Label3D.new(); l.text = text; l.font = UIFont.title(); l.font_size = 48; l.pixel_size = px; l.modulate = c
		l.outline_size = 3; l.outline_modulate = Color("#1a1008"); l.double_sided = false
		l.position = Vector3(0, 0, side * 0.04); l.rotation.y = 0.0 if side > 0 else PI; n.add_child(l)
	return n


## a place's name on a board across the way in, between two timber posts; pos is the ground under its middle
static func posted(par: Node3D, text: String, pos: Vector3, yaw := 0.0, c := Color("#f6cf4e"), w := 3.6) -> Node3D:
	var n := board(par, text, pos + Vector3(0, 2.85, 0), yaw, c, w, 0.56)
	for s in [-1.0, 1.0]:
		var p := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.15, 3.4, 0.15); p.mesh = bm; p.material_override = _board_mat()
		p.position = Vector3(s * (w / 2.0 + 0.1), -1.2, 0); n.add_child(p)
	return n
