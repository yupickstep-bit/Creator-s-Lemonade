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
var moves: TPMoves = null   # your attacks on this body: the first-person moves on your own arms (scripts/tp_moves.gd)


func toggle() -> void:
	on = not on
	Settings.S.tp = on; Settings.save_all()
	g.say("Third person. Press F3 to go back to first person." if on else "First person.")
	if not on and body != null: body.visible = false


func clear() -> void:
	if body != null: body.queue_free(); body = null
	moves = null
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
			body.scale = Vector3.ONE * Player._stat("body_k", 0.78)   # as tall as your eye height says you are (data/stature.json)
			add_child(body)
			moves = TPMoves.attach(body, g)
	body.visible = true
	if g.dying >= 0.0:
		if moves != null: moves.active = false
		body.fall()
	var y := 0.0
	if g.in_wild:
		y = p.ground_y(g) + p.jy - p.sink - (p.mv.dv * 0.55 if p.mv else 0.0)
		if p.swim and p.jy <= 0.0: y = maxf(y, Wild.bed(p.x, p.z) + 0.02)   # swimming: your feet stay above the lake bed
		if p.swim and p.jy <= 0.0: y += Wild.wave_y(p.x, p.z)   # the swell lifts you
	else: y = p.jy
	var M = g.mounts
	body.sit = M != null and M.riding()
	if body.sit: y += M.seat_h() - 0.556 * body.scale.y   # hips 0.916 less the sitting drop 0.36, at the body's scale
	body.position = Vector3(p.x, y, p.z)
	body.rotation.y = p.yaw + PI
	if p.swing > _sw0 + 0.001 or p.lswing > _lsw0 + 0.001:
		at = true
		if moves == null or body.sit: body.attack()   # the old single clip: the box body, and riding (rider_attack_r)
	if p.swing <= 0.0 and p.lswing <= 0.0: at = false
	_sw0 = p.swing; _lsw0 = p.lswing


const DIST := 3.3        # the camera's metres behind you on foot
const DIST_RIDE := 4.4   # and in the saddle

## the camera: behind and above, short of walls (rTpCam). Called by the player after it places its eye.
func place_cam(p) -> void:
	if not on or g.in_title:
		p.cam.position = Vector3.ZERO; return
	var riding: bool = g.mounts != null and g.mounts.riding()
	var D := DIST_RIDE if riding else DIST
	var cp := cos(p.pitch)
	var fx := -sin(p.yaw) * cp; var fz := -cos(p.yaw) * cp
	var d := D
	var t := 0.3
	while t <= D:
		if g.dun.is_wall(p.x - fx * t, p.z - fz * t): d = maxf(0.3, t - 0.35); break
		t += 0.2
	# the eye node is pitched with your view, so "behind" is +z in its own space. Under a roof the lift shrinks, and
	# looking down (which raises the camera behind you) pulls it in, so it never pokes through the ceiling.
	var room: float = ceil_room(p)
	var lift := minf(0.42, maxf(0.0, room))
	var sp := sin(p.pitch)
	var cpz := cos(p.pitch)
	if sp < 0.0 and lift * cpz - d * sp > room: d = maxf(0.3, (room - lift * cpz) / -sp)
	if lift * cpz - d * sp > room: lift = maxf(0.0, (room + d * sp) / maxf(0.2, cpz))
	p.cam.position = Vector3(0.35, lift, d)


## how far above your eye the third-person camera may rise before it meets the roof (a gap under it is kept)
func ceil_room(p) -> float:
	var top: float = g.dun.ceil_at(p.x, p.z)   # the floor's roof, or a walk-in room's ceiling (Interiors)
	if top >= 98.0: return 99.0
	return top - Player._stat("cam_ceil_gap", 0.15) - (p.position.y - Wild.gy(p.x, p.z))
