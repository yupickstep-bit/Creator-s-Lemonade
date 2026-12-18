# Humanoid monsters (data/monsters.json: goblin, gnome, kobold, imp, orc, troll, ogre, minotaur, demon, golem,
# skeleton, lich) and the small monsters with their own anatomy (slime, skull, eye, gazer, shroom, spider,
# spiderq, beetle, worm, bat, pet_bat, dummy).
#   var m := Monster.make("orc", "grey"); add_child(m); m.play("attack_club_swing")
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

func _ready() -> void:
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
	var al: Dictionary = _data[id].get("clip_alias", {})
	if not anim.has_animation(c) and al.has(c):
		c = al[c]
	if anim.has_animation(c):
		anim.play(c, blend)
	elif anim.has_animation("idle"):
		anim.play("idle", blend)
