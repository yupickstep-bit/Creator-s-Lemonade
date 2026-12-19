# Humanoid monsters (data/monsters.json: goblin, gnome, kobold, imp, orc, troll, ogre, minotaur, demon, golem,
# skeleton, lich) and the small monsters with their own anatomy (slime, skull, eye, gazer, shroom, spider,
# spiderq, beetle, worm, bat, pet_bat, dummy).
#   var m := Monster.make("orc", "grey"); add_child(m); m.play("attack_club_swing")
# Any other id that has its own model at assets/models/creatures/<id>/<id>.glb (gate bosses "boss_...", gate monsters
# "gm_...") also loads through Monster.make: it keeps the textures baked into the glb. Monster.height(id) gives its height.
# play() takes the clip names from data/creatures.json. Humanoid monsters share the people skeleton and clips,
# so catalogue names are mapped to the nearest people clip through "clip_alias".
class_name Monster
extends Node3D

static var _data := {}
var id := "goblin"
var coat := ""
var anim: AnimationPlayer

static func make(monster_id: String, coat_id := "") -> Monster:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.open("res://data/monsters.json", FileAccess.READ).get_as_text())
	var m := Monster.new(); m.id = monster_id; m.coat = coat_id
	return m

static var _creatures := {}
## Height in metres from data/creatures.json (0 when unknown). Used for marks above the head.
static func height(monster_id: String) -> float:
	if _creatures.is_empty():
		_creatures = JSON.parse_string(FileAccess.open("res://data/creatures.json", FileAccess.READ).get_as_text()).get("creatures", {})
	var h = _creatures.get(monster_id, {}).get("height_m", 0.0)
	return float(h) if h != null else 0.0

static func model_path(monster_id: String) -> String:
	return "res://assets/models/creatures/%s/%s.glb" % [monster_id, monster_id]

func _ready() -> void:
	if not _data.has(id):
		# self-contained model (gate boss, gate monster): baked materials stay as they are
		var p := model_path(id)
		if not ResourceLoader.exists(p):
			push_warning("Monster: no data and no model for '%s'" % id); return
		var own_model: Node3D = load(p).instantiate(); add_child(own_model)
		anim = own_model.find_child("AnimationPlayer", true, false)
		play("idle")
		return
	var D: Dictionary = _data[id]
	var model: Node3D = load(D.model).instantiate(); add_child(model)
	anim = model.find_child("AnimationPlayer", true, false)
	var coats: Dictionary = D.coats
	var tints: Array = coats.get(coat, coats.values()[0])
	var mat: ShaderMaterial = CreatureMaterial.make(D.sets, tints).duplicate()
	if D.get("eye_glow", false):
		mat.set_shader_parameter("eye_colour", Color(D.eye))
		mat.set_shader_parameter("eye_emission", Color(D.eye) * 3.0)
	else:
		mat.set_shader_parameter("eye_colour", Color(D.eye))
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		var own := m3.get_active_material(0)
		# creatures v2 carry their own baked PBR textures: keep them, only tint other coats
		if own is BaseMaterial3D and (own as BaseMaterial3D).albedo_texture != null:
			if coat != "" and coats.has(coat) and coat != coats.keys()[0]:
				var o2: BaseMaterial3D = own.duplicate()
				o2.albedo_color = Color(tints[0]) / Color(coats.values()[0][0]).lerp(Color.WHITE, 0.0001)
				m3.material_override = o2
			continue
		m3.material_override = mat
	play("idle")

func play(clip: String, blend := 0.15) -> void:
	if anim == null:
		return
	var c := clip
	var al: Dictionary = _data.get(id, {}).get("clip_alias", {})
	if not anim.has_animation(c) and al.has(c):
		c = al[c]
	if anim.has_animation(c):
		anim.play(c, blend)
	elif anim.has_animation("idle"):
		anim.play("idle", blend)
