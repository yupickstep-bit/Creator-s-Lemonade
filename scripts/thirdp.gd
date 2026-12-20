class_name ThirdP
extends Node3D
## Third person (port of RTP: rTpToggle, rTpTick, rTpCam): F3 puts the camera behind and a little above you,
## and you see your own body, dressed in what you wear and built the way you made yourself in Lefisha's Lounge.
## It walks and runs with you, swings when you attack, and sits in the saddle when you ride.
## The camera stops short of walls. The setting is remembered.

var g
var on := false
var body: Folk = null
var key := ""
var key_t := 0.0
var at := false
var _sw0 := 0.0   # last frame's swing: a rise means a new attack began
var _lsw0 := 0.0  # the same for the left hand's punch


func toggle() -> void:
	on = not on
	Settings.S.tp = on; Settings.save_all()
	g.say("Third person. Press F3 to go back to first person." if on else "First person.")
	if not on and body != null: body.visible = false


func clear() -> void:
	if body != null: body.queue_free(); body = null
	key = ""


func tick(dt: float) -> void:
	var p = g.player
	var show: bool = on and not g.in_title and not g.over
	if not show:
		if body != null: body.visible = false
		return
	key_t -= dt
	if body == null or key_t <= 0.0:
		key_t = 1.0
		var look: Dictionary = p.gear_look()
		var k := JSON.stringify(look)
		if k != key or body == null:
			key = k
			if body != null: body.queue_free()
			body = Folk.make_dressed(look, 11)
			body.look = false
			body.scale = Vector3(0.55, 0.55, 0.55)   # about as tall as your eye height says you are (rTpBuild scales to 0.98)
			add_child(body)
	body.visible = true
	var y := 0.0
	if g.in_wild: y = Wild.gy(p.x, p.z) + p.jy - p.sink - (p.mv.dv * 0.55 if p.mv else 0.0)
	else: y = p.jy
	var M = g.mounts
	body.sit = M != null and M.riding()
	if body.sit: y += M.seat_h() - 0.3
	body.position = Vector3(p.x, y, p.z)
	body.rotation.y = p.yaw + PI
	if p.swing > _sw0 + 0.001 or p.lswing > _lsw0 + 0.001: at = true; body.attack()   # (swing starts at exactly 0.25, so 'above 0.25' never fired)
	if p.swing <= 0.0 and p.lswing <= 0.0: at = false
	_sw0 = p.swing; _lsw0 = p.lswing


## the camera: behind and above, short of walls (rTpCam). Called by the player after it places its eye.
func place_cam(p) -> void:
	if not on or g.in_title:
		p.cam.position = Vector3.ZERO; return
	var riding: bool = g.mounts != null and g.mounts.riding()
	var D := 4.4 if riding else 3.3
	var cp := cos(p.pitch)
	var fx := -sin(p.yaw) * cp; var fz := -cos(p.yaw) * cp
	var d := D
	var t := 0.3
	while t <= D:
		if g.dun.is_wall(p.x - fx * t, p.z - fz * t): d = maxf(0.3, t - 0.35); break
		t += 0.2
	# the eye node is pitched with your view, so "behind" is +z in its own space
	p.cam.position = Vector3(0.35, 0.42, d)
