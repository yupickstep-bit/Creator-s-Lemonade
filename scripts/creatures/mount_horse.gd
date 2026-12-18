# mount_horse: the riding horse (Batch 4 / art handoff items 1-2).
#   var h := MountHorse.make("bay", true, false)    # coat, tack on, barding off
#   add_child(h); h.speed = 4.0                     # metres per second picks and blends the gait
#   h.play_once("rear")                             # one-shot clips: rear, buck, jump_*, hit, death, mount_on/off, shake_water
# Clips are in place (no root motion); your movement code moves the horse and sets `speed`.
# The rider attaches to the bone "socket_rider" (BoneAttachment3D), the saddle to "socket_saddle".
class_name MountHorse
extends Node3D

static var _data := {}
var coat := "bay"
var tack := true
var barding := false
var speed := 0.0
var kind := "mount_horse"
var turning := 0.0          # -1 left .. 1 right, blends turn_l / turn_r at walking pace
var anim: AnimationPlayer
var skeleton: Skeleton3D
var _one_shot := false
var _cur := ""

## kind: "mount_horse" (riding horse, has tack and barding), "mount_courser", "mount_warhorse", "mount_duskmane" (Yornlands mounts)
static func make(coat_id := "bay", with_tack := true, with_barding := false, kind_id := "mount_horse") -> MountHorse:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.open("res://data/mounts.json", FileAccess.READ).get_as_text())
	var h := MountHorse.new(); h.coat = coat_id; h.tack = with_tack; h.barding = with_barding; h.kind = kind_id
	return h

func _ready() -> void:
	var D: Dictionary = _data["mount_horse"]
	var path: String = D.model if kind == "mount_horse" else "res://assets/models/creatures/%s/%s.glb" % [kind, kind]
	var model: Node3D = load(path).instantiate(); add_child(model)
	anim = model.find_child("AnimationPlayer", true, false)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	var tints: Array = D.coats.get(coat, D.coats["bay"])
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var own: Material = (mi as MeshInstance3D).mesh.surface_get_material(0)
		if own is BaseMaterial3D and (own as BaseMaterial3D).albedo_texture and coat == "bay":
			continue   # v2 model: keep its painted texture unless another coat is asked for
		(mi as MeshInstance3D).material_override = CreatureMaterial.make(D.sets, tints)
	if kind == "mount_horse":   # tack and barding are fitted to the riding horse's bones
		set_gear("tack_saddle", tack); set_gear("tack_bridle", tack); set_gear("barding_varrowmark", barding)
	for loop_clip in ["idle", "idle_breathe", "walk", "trot", "canter", "gallop", "turn_l", "turn_r", "swim"]:
		if anim.has_animation(loop_clip): anim.get_animation(loop_clip).loop_mode = Animation.LOOP_LINEAR
	anim.animation_finished.connect(func(_n): _one_shot = false)
	anim.play("idle")

# show or hide a gear piece; pieces are bound to this horse's skeleton by bone name
func set_gear(id: String, on: bool) -> void:
	for n in skeleton.find_children("gear_" + id, "", false, false):
		skeleton.remove_child(n); n.queue_free()
	if not on: return
	var g: Dictionary = _data["mount_horse"].gear[id]
	var part: Node3D = load(g.file).instantiate(); var holder := Node3D.new(); holder.name = "gear_" + id; skeleton.add_child(holder)
	for mi in part.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.reparent(holder, false); m.transform = Transform3D.IDENTITY; m.skeleton = m.get_path_to(skeleton)
		m.material_override = CreatureMaterial.make(g.sets, g.tints)
	part.queue_free()

func play_once(clip: String) -> void:
	if anim.has_animation(clip):
		_one_shot = true; anim.play(clip, 0.15)

func _process(_delta: float) -> void:
	if _one_shot: return
	var gaits: Array = _data["mount_horse"].gaits
	var pick := "idle"; var ref := 1.0
	for g in gaits:
		if speed >= float(g[1]) * 0.75: pick = g[0]; ref = max(float(g[1]), 0.1)
	if pick == "walk" and abs(turning) > 0.4: pick = "turn_l" if turning < 0 else "turn_r"
	if pick != _cur:
		anim.play(pick, 0.25); _cur = pick
	# match the cycle to the ground speed so the hooves do not slide
	anim.speed_scale = 1.0 if pick == "idle" else clamp(speed / ref, 0.6, 1.6)
