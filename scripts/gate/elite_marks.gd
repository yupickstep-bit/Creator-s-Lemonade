# Elite modifier marks (Armored, Swift, Brutal, Regenerating, Explosive) for Gates.make_elite.
#   EliteMarks.attach(monster, ["armored", "explosive"])            # icons above the head + a faint aura in the first colour
#   EliteMarks.attach(monster, mods, 2.4)                           # give the head height in metres yourself
#   EliteMarks.clear(monster)                                       # on death, or when the elite state ends
# Names are case-insensitive. Icons: res://assets/icons/elite/<name>.png (64 px) and <name>_256.png.
# Quality: Potato/Light show the icons only; Full/High also add the rim aura (one extra draw pass per mesh).
class_name EliteMarks

const DIR := "res://assets/icons/elite/"
const AURA := preload("res://scripts/gate/elite_aura.gdshader")
const COLOURS := {"armored": Color("#9eb8d9"), "swift": Color("#f2e666"), "brutal": Color("#eb2a1f"), "regenerating": Color("#4dd959"), "explosive": Color("#ff801a")}
const HOLDER := "EliteMarks"

static func colour(mod: String) -> Color:
	return COLOURS.get(mod.to_lower(), Color.WHITE)

static func icon(mod: String, big := false) -> Texture2D:
	var p := DIR + mod.to_lower() + ("_256.png" if big else ".png")
	return load(p) if ResourceLoader.exists(p) else null

static func attach(monster: Node3D, mods: Array, head_height := 0.0, aura := true) -> Node3D:
	clear(monster)
	if mods.is_empty():
		return null
	var h := head_height
	if h <= 0.0 and monster is Monster:
		h = Monster.height((monster as Monster).id)
	if h <= 0.0:
		h = _measure(monster)
	var holder := Node3D.new(); holder.name = HOLDER
	holder.position = Vector3(0, h + 0.35, 0)
	monster.add_child(holder)
	var size := clampf(h * 0.16, 0.22, 0.6)                 # icon height in metres
	var n := mods.size()
	for i in n:
		var t := icon(str(mods[i]))
		if t == null:
			continue
		var s := Sprite3D.new()
		s.texture = t
		s.pixel_size = size / float(t.get_height())
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.shaded = false
		s.no_depth_test = false
		s.render_priority = 2
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		# the row is laid out with the sprite's own pixel offset, which is applied in screen space, so it reads from any side
		s.offset = Vector2((i - (n - 1) * 0.5) * t.get_width() * 1.08, 0)
		holder.add_child(s)
	var tier := str(Quality.p("texture_tier"))
	if aura and tier != "potato" and tier != "low":
		_aura(monster, colour(str(mods[0])))
	return holder

static func clear(monster: Node3D) -> void:
	var old := monster.get_node_or_null(HOLDER)
	if old:
		old.free()
	for mi in monster.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).material_overlay
		if m is ShaderMaterial and (m as ShaderMaterial).shader == AURA:
			(mi as MeshInstance3D).material_overlay = null

static func _aura(monster: Node3D, c: Color) -> void:
	var m := ShaderMaterial.new(); m.shader = AURA
	m.set_shader_parameter("aura_colour", c)
	for mi in monster.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = m

static func _measure(monster: Node3D) -> float:
	var top := 1.0
	for mi in monster.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		top = maxf(top, m3.position.y + m3.get_aabb().end.y * m3.scale.y)
	return top
