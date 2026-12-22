## PackBeast: one of the game's animals, pets or mounts drawn with its art-pack model (Batch 4 creatures) instead
## of the old code-built boxes and pivots. Which model, size, coat and clips each game kind uses is data:
## data/animal_looks.json ("fauna:deer", "town:hen", "pet:wolf", "mount:horse", "draft:ox" ...).
##   var b := PackBeast.make("mount:horse", "#7a4a2a")   # null if the kind has no model or it fails to load
##   if b: add_child(b); b.speed = 3.0                    # ground speed (game metres a second) picks and scales the gait
##   b.state = "eat"                                      # eat, sleep, fly, glide, hover, swim, buck ... ("" = walk by speed)
##   b.one_shot("attack")                                 # attack, hit, death, call, happy ... then back to moving
## The model's head points +Z. With `auto` on, the speed is measured from how far the node moved each frame,
## so anything that only moves the node (wagons, town animals) animates without more code.
## Far away animals animate less often on Low and Medium (scripts/quality/distance_anim_lod.gd).
class_name PackBeast
extends Node3D

const ANIM_LOD := preload("res://scripts/quality/distance_anim_lod.gd")
static var _looks := {}
static var _scenes := {}     # model file -> PackedScene (null when it failed to load)
static var _mats := {}       # model + tint -> material, shared between animals of the same coat

var kind := ""
var model_id := ""
var size := 1.0              # this kind's scale in the game (its 'scale', times stature.json beast_k for a model)
var speed := 0.0             # ground speed in game metres a second
var auto := true             # measure the speed from the node's own movement
var parent_k := 1.0          # extra scale from parents (a young one, a mount's size): converts game metres to model metres
var state := ""
var anim: AnimationPlayer
var skeleton: Skeleton3D
var model: Node3D
var wisp: Node3D = null      # pet wisps use the Wisp scene instead
var _gaits: Array = []
var _one := false
var _cur := ""
var _last := Vector3.INF
var _meas := 0.0
var _hold := 0.0             # a wisp's one-shot plays out before it drifts again
var rate := [0.5, 2.0]       # how much slower or faster a gait may play to keep step (a kind's "rate" in the data)


static func looks() -> Dictionary:
	if _looks.is_empty():
		var f := FileAccess.open("res://data/animal_looks.json", FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary: _looks = d
	return _looks


static func has_kind(k: String) -> bool:
	return looks().get("kinds", {}).has(k)


static func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path) as PackedScene if ResourceLoader.exists(path) else null
	return _scenes[path]


## the pack variant whose baked coat is closest in brightness to the coat asked for
static func _pick(K: Dictionary, coat: String) -> String:
	var opts: Array = K.get("models", [])
	if opts.is_empty(): return ""
	if coat == "" or opts.size() == 1: return opts[0]
	var want := Color(coat).get_luminance()
	var best: String = opts[0]; var bd := INF
	for m in opts:
		var M: Dictionary = looks().models.get(m, {})
		var d := absf(Color(M.get("base", "#808080")).get_luminance() - want)
		if d < bd: bd = d; best = m
	return best


## build one; coat is a colour ("#7a4a2a") the baked coat is tinted towards, "" keeps the pack's own paint
## own_scale false: the model stays at its own size and the caller scales a parent (mounts scale their root)
static func make(k: String, coat := "", glow := "", own_scale := true) -> PackBeast:
	var K: Dictionary = looks().get("kinds", {}).get(k, {})
	if K.is_empty(): return null
	var b := PackBeast.new(); b.kind = k; b.size = float(K.get("scale", 0.55)) if own_scale else 1.0; b.name = "Pack_" + k.replace(":", "_")
	if K.has("wisp"):
		var w := Wisp.make(str(K.wisp)); w.scale = Vector3.ONE * b.size; b.add_child(w); b.wisp = w
		return b
	if own_scale and not k.begins_with("draft:"): b.size *= Player._stat("beast_k", 1.0)   # animals drawn bigger next to the taller people (data/stature.json; looks only); draft beasts stay matched to their carriage
	if coat == "": coat = str(K.get("coat", ""))
	if K.get("rate") is Array and (K.rate as Array).size() == 2: b.rate = [float(K.rate[0]), float(K.rate[1])]
	b.model_id = _pick(K, coat)
	var M: Dictionary = looks().models.get(b.model_id, {})
	var ps := _scene(str(M.get("file", "")))
	if ps == null: b.free(); return null
	var inst := ps.instantiate()
	if not (inst is Node3D): inst.free(); b.free(); return null
	b.model = inst; b.model.scale = Vector3.ONE * b.size; b.model.position.y = float(K.get("lift", 0.0)) * b.size
	b.add_child(b.model)
	b.anim = b.model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var sks := b.model.find_children("*", "Skeleton3D", true, false)
	b.skeleton = sks[0] if not sks.is_empty() else null
	if b.anim == null or b.skeleton == null: b.free(); return null
	b._paint(M, coat, glow)
	for gear in K.get("tack", []): b.set_gear(str(gear), true)
	for n in looks().get("loops", []):
		if b.anim.has_animation(n): b.anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	for gt in M.get("gaits", []):
		if b.anim.has_animation(str(gt[0])): b._gaits.append([str(gt[0]), float(gt[1])])
	b._gaits.sort_custom(func(x, y): return x[1] < y[1])
	b.anim.animation_finished.connect(func(_n): b._one = false)
	# far away: animate less often (Low/Medium); off screen: not at all
	var vis := VisibleOnScreenNotifier3D.new(); vis.aabb = AABB(Vector3(-1.5, -0.2, -1.5), Vector3(3, 3, 3)); b.model.add_child(vis)
	var lod := ANIM_LOD.new(); lod.mixer = b.anim; lod.body = b; lod.on_screen = vis; b.add_child(lod)
	return b


func _ready() -> void:
	if anim == null: return
	_go(_clip("idle"), 0.0)
	if anim.current_animation != "":
		anim.seek(randf() * maxf(0.01, anim.current_animation_length), true)   # herds don't move in step


## tint the baked albedo towards the coat colour; a glow gene adds a faint emission
func _paint(M: Dictionary, coat: String, glow: String) -> void:
	if coat == "" and glow == "": return
	var key := model_id + "|" + coat + "|" + glow
	var base := Color(M.get("base", "#808080"))
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		var own := m3.get_active_material(0)
		if not (own is BaseMaterial3D): continue
		var k2 := key + "|" + str(own.get_instance_id())
		if not _mats.has(k2):
			var o2: BaseMaterial3D = own.duplicate()
			if coat != "":
				var t := Color(coat)
				o2.albedo_color = Color(clampf(t.r / maxf(base.r, 0.02), 0.2, 2.5), clampf(t.g / maxf(base.g, 0.02), 0.2, 2.5), clampf(t.b / maxf(base.b, 0.02), 0.2, 2.5))
			if glow != "":
				o2.emission_enabled = true; o2.emission = Color(glow); o2.emission_energy_multiplier = 0.25
			_mats[k2] = o2
		m3.material_override = _mats[k2]


## a gear piece (saddle, bridle, barding) skinned to this model's bones; fitted to the pack horses (same MountQuad rig)
func set_gear(id: String, on: bool) -> void:
	if skeleton == null: return
	for n in skeleton.find_children("gear_" + id, "", false, false):
		skeleton.remove_child(n); n.queue_free()
	if not on or not model_id in ["mount_horse", "mount_courser", "mount_warhorse", "mount_duskmane"]: return   # the horse rigs it is skinned to
	if MountHorse._data.is_empty():
		MountHorse._data = JSON.parse_string(FileAccess.open("res://data/mounts.json", FileAccess.READ).get_as_text())
	var G: Dictionary = MountHorse._data.get("mount_horse", {}).get("gear", {}).get(id, {})
	var file := str(G.get("file", "")); var own := file.replace("/mount_horse/", "/%s/" % model_id)
	var ps := _scene(own if ResourceLoader.exists(own) else file)   # a bridle is made for each head (tools/art_kit/scripts/bridle.py)
	if ps == null: return
	var part := ps.instantiate(); var holder := Node3D.new(); holder.name = "gear_" + id; skeleton.add_child(holder)
	for mi in part.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.owner = null; m.reparent(holder, false); m.transform = Transform3D.IDENTITY; m.skeleton = m.get_path_to(skeleton)
		m.material_override = CreatureMaterial.make(G.sets, G.tints)
		if m.skin != null:   # the bridle was skinned with a socket bone the horses are not made with: it goes by the head
			m.skin = m.skin.duplicate()
			for b in m.skin.get_bind_count():
				if m.skin.get_bind_name(b) != &"" and skeleton.find_bone(m.skin.get_bind_name(b)) < 0: m.skin.set_bind_name(b, "head")
	part.free()


func has_gear(id: String) -> bool:
	return skeleton != null and not skeleton.find_children("gear_" + id, "", false, false).is_empty()


## a bone's rest position in this node's space (sockets: socket_rider, socket_saddle, head ...); Vector3.INF if missing
func bone_pos(bone: String) -> Vector3:
	if skeleton == null: return Vector3.INF
	var i := skeleton.find_bone(bone)
	if i < 0: return Vector3.INF
	var t := skeleton.get_bone_global_rest(i)
	var n: Node = skeleton
	while n != self and n is Node3D:
		t = (n as Node3D).transform * t; n = n.get_parent()
	return t.origin


## where a rider sits, in this node's space: the socket_rider bone, a seat from the data, or the back of the model
func seat() -> Vector3:
	var p := bone_pos("socket_rider")
	if p != Vector3.INF: return p
	var M: Dictionary = looks().models.get(model_id, {})
	if M.has("seat"): return Vector3(M.seat[0], M.seat[1], M.seat[2]) * size
	return Vector3(0, 0.5 * size, 0)


## pin a part to a bone so it follows the clips (a unicorn horn, a pegasus's wings). `at` is where the part sits
## in the model's own space (its rest pose, the model's own metres); returns the holder, or null without that bone
func attach(bone: String, n: Node3D, at: Transform3D) -> Node3D:
	if skeleton == null: return null
	var i := skeleton.find_bone(bone)
	if i < 0: return null
	var ba := BoneAttachment3D.new(); ba.bone_name = bone; skeleton.add_child(ba)
	var holder := Node3D.new(); holder.transform = skeleton.get_bone_global_rest(i).affine_inverse() * at
	ba.add_child(holder); holder.add_child(n)
	return holder


func _clip(st: String) -> String:
	if anim == null: return ""
	if anim.has_animation(st): return st
	for c in looks().get("states", {}).get(st, []):
		if anim.has_animation(str(c)): return str(c)
	return ""


func has_clip(st: String) -> bool:
	return _clip(st) != ""


func one_shot(st: String) -> void:
	if wisp != null:
		wisp.play({"attack": "attack_spark_spiral", "hit": "hit_light", "death": "death_fade"}.get(st, st)); _cur = ""; _hold = 0.8; return
	var c := _clip(st)
	if c == "": return
	_one = true; _cur = c
	anim.play(c, 0.12); anim.speed_scale = 1.0


func _go(c: String, blend := 0.25) -> void:
	if c == "" or c == _cur: return
	_cur = c; anim.play(c, blend)


func _process(dt: float) -> void:
	if wisp != null:
		_hold -= dt
		if _hold > 0.0: return
		var ws := "drift" if speed > 0.3 else "idle_hover"
		if ws != _cur: _cur = ws; (wisp as Wisp).play(ws)
		return
	if anim == null: return
	if auto and is_inside_tree() and dt > 0.0:
		var gp := global_position
		if _last != Vector3.INF:
			var v := Vector2(gp.x - _last.x, gp.z - _last.z).length() / dt
			if v > 40.0: v = 0.0   # a jump to a new place, not a walk
			_meas = lerpf(_meas, v, minf(1.0, dt * 8.0))
			speed = _meas
		_last = gp
	if _one: return
	if state != "":
		var sc := _clip(state)
		if sc != "": _go(sc); anim.speed_scale = 1.0; return
	# the gait whose own speed is nearest the ground speed, its cycle sped up or slowed to match
	var k := maxf(0.01, size * parent_k)
	var v2 := speed / k
	if _gaits.is_empty() or v2 < float(_gaits[0][1]) * 0.25:
		_go(_clip("idle")); anim.speed_scale = 1.0; return
	var pick: Array = _gaits[0]
	for i in range(1, _gaits.size()):
		if v2 >= sqrt(float(_gaits[i - 1][1]) * float(_gaits[i][1])): pick = _gaits[i]
	_go(pick[0])
	anim.speed_scale = clampf(v2 / maxf(0.01, float(pick[1])), float(rate[0]), float(rate[1]))
