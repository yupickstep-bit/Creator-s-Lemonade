# Any four-legged animal from data/animals.json (wolves, foxes, dogs, cats, deer, cattle, sheep, goats, pigs,
# boars, bears, rats, rabbits, horses, kelpie, unicorn).
#   var a := Animal.make("wolf", "frost"); add_child(a); a.play("run")
# Clip names are the ones listed for the creature in data/creatures.json (idle, walk, run, attack_bite, sleep...).
# Babies and young use the same model: scale it (0.45 to 0.6) and play baby_idle / baby_walk.
class_name Animal
extends Node3D

static var _data := {}
var id := "wolf"
var coat := ""
var anim: AnimationPlayer
var skeleton: Skeleton3D

static func make(animal_id: String, coat_id := "") -> Animal:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.open("res://data/animals.json", FileAccess.READ).get_as_text())
	var a := Animal.new(); a.id = animal_id; a.coat = coat_id
	return a

func _ready() -> void:
	var D: Dictionary = _data[id]
	var model: Node3D = load(D.model).instantiate(); add_child(model)
	anim = model.find_child("AnimationPlayer", true, false)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	var coats: Dictionary = D.coats
	var tints: Array = coats.get(coat, coats.values()[0])
	var mat: ShaderMaterial = CreatureMaterial.make(D.sets, tints).duplicate()
	mat.set_shader_parameter("eye_colour", Color(D.get("eye", "#140c08")))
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
	for g in D.get("gear", []):
		var part: Node3D = load("res://assets/models/creatures/mount_horse/%s.glb" % g).instantiate()
		for mi in part.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			m.reparent(skeleton, false); m.transform = Transform3D.IDENTITY; m.skeleton = m.get_path_to(skeleton)
			m.material_override = CreatureMaterial.make(["people/bone", "world/gold", "world/gold"], ["#f0ecf4", "#d8b060", "#d8b060"])
		part.queue_free()
	for n in anim.get_animation_list():
		if n in ["idle", "walk", "run", "trot", "canter", "gallop", "flee", "graze_or_eat", "drink", "sniff", "rest_lying", "sleep", "groom",
				"young_play", "baby_idle", "baby_walk", "ride_idle", "ride_walk", "follow_trot", "sit_wait", "happy", "swim", "idle_breathe"]:
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	play("idle")

func play(clip: String, blend := 0.2) -> void:
	if anim.has_animation(clip): anim.play(clip, blend)
