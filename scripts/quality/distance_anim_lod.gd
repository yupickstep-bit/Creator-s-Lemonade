# DistanceAnimLOD: far-away characters, monsters and animals animate less often on Low and Medium.
# Add this node as a child of any creature scene and point `mixer` at its AnimationPlayer or AnimationTree.
# Off-screen creatures are not animated at all (needs a VisibleOnScreenNotifier3D child, also pointed at below).
extends Node

@export var mixer: AnimationMixer               # the creature's AnimationPlayer or AnimationTree
@export var body: Node3D                         # the node whose position counts (usually the creature root)
@export var on_screen: VisibleOnScreenNotifier3D # optional: skip animation while off screen

## anything this near animates on every frame, whatever the quality setting says (owner: nearby monsters looked frozen)
const NEAR := 12.0

var _acc := 0.0
var _frame := 0


## how many frames pass between animation updates at d metres, for a quality's anim_ranges ([] = never thinned)
static func step_for(d: float, ranges: Array) -> int:
	if ranges.size() != 3 or d < maxf(NEAR, float(ranges[0])): return 1
	return 2 if d < float(ranges[1]) else 4 if d < float(ranges[2]) else 8

func _ready() -> void:
	if mixer:
		mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

func _process(delta: float) -> void:
	if not mixer or not body:
		return
	_acc += delta
	if on_screen and not on_screen.is_on_screen():
		return                          # time keeps adding up, so the pose is right when it comes back into view
	var step := 1
	var cam := get_viewport().get_camera_3d()
	if cam: step = step_for(cam.global_position.distance_to(body.global_position), Quality.p("anim_ranges"))
	_frame += 1
	if _frame % step != 0:
		return
	mixer.advance(_acc)
	_acc = 0.0
