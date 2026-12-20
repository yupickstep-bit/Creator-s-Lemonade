class_name Ambience
extends Node
## What you hear around you (owner, 20 Dec 2026: weather, nature, towns, dungeons and caves): a loop for the place
## (the town's murmur and hammer, birds by day and crickets by night, the deep air of the Depths, cave drips, the sea,
## frogs), a loop for the weather (rain, heavy rain, wind, blizzard) with thunder in storms, and your own footsteps
## on what you walk on. Sounds from tools/sound_kit/sounds.py via SoundBank; numbers in data/sound_tune.json.

var g
var place := ""          # the place loop playing
var weather := ""        # the weather loop playing
var _pl: Array[AudioStreamPlayer] = []   # place: two players, crossfading
var _wx: Array[AudioStreamPlayer] = []   # weather
var _pi := 0
var _wi := 0
var thunder_t := 12.0
var stride := 0.0
var _last := Vector3.INF
var surface := ""
var steps_n := 0         # footsteps taken (for tests)


func _ready() -> void:
	for i in 4:
		var a := AudioStreamPlayer.new(); a.bus = "SFX"; a.volume_db = -80.0
		add_child(a)
		if i < 2: _pl.append(a)
		else: _wx.append(a)


func _process(dt: float) -> void:
	if g == null or g.player == null: return
	var want_p := "" if g.in_title else place_for()
	var want_w := "" if g.in_title else weather_for()
	if want_p != place: place = want_p; _pi = _swap(_pl, _pi, want_p, float(SoundBank.tune("amb.place_vol", -16.0)))
	if want_w != weather: weather = want_w; _wi = _swap(_wx, _wi, want_w, float(SoundBank.tune("amb.weather_vol", -10.0)))
	_thunder(dt)
	_steps(dt)


## crossfade a channel to a new loop ("" to fall quiet)
func _swap(ch: Array[AudioStreamPlayer], cur: int, nm: String, vol: float) -> int:
	var fade := float(SoundBank.tune("amb.fade_s", 2.5))
	var old := ch[cur]
	if old.playing:
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -80.0, fade)
		tw.tween_callback(old.stop)
	if nm == "": return cur
	var s := SoundBank.loop(nm)
	if s == null: return cur
	var nx := (cur + 1) % ch.size()
	var a := ch[nx]
	a.stream = s; a.volume_db = -60.0; a.play(randf() * 10.0)
	create_tween().tween_property(a, "volume_db", vol, fade)
	return nx


func _night() -> bool:
	if g.sky == null: return false
	var t: float = fposmod(float(g.sky.tod), 1.0)
	return t > 0.52 and t < 0.98


## the loop for where you are
func place_for() -> String:
	var p = g.player
	if g.in_cave or (g.gates != null and not g.gates.inside.is_empty()): return "cave"
	if g.in_town:
		var ins: String = g.town.inside if g.town != null else ""
		if ins in ["castle", "hall"]: return "fire"
		if ins != "": return ""
		return "forest_night" if _night() else "town"
	if g.in_wild:
		var land := Wild.land_at(p.x, p.z)
		match land:
			"sea", "orr_sea": return "sea"
			"drowned", "hollow": return "swamp"
			"forest", "verdant", "worldroot", "dream": return "forest_night" if _night() else "forest_day"
			"frost", "desert", "ashen", "hell", "battle", "shattered", "thunder": return "wind"
		return "forest_night" if _night() else "plains"
	return "dungeon"


func _open_air() -> bool:
	if g.in_cave or (g.gates != null and not g.gates.inside.is_empty()): return false
	if g.in_town: return g.town == null or g.town.inside == ""
	return g.in_wild


## the loop for the weather, out in the open
func weather_for() -> String:
	if g.sky == null or not _open_air(): return ""
	var S = g.sky
	var k: float = S.wx_k
	if S.storm_k > 0.3: return "rain_heavy"
	match str(S.weather):
		"rain": return "rain_heavy" if k > 0.7 else ("rain_light" if k > 0.15 else "")
		"snow": return "blizzard" if k > 0.8 else ("wind" if k > 0.15 else "")
		"dust", "ash": return "wind" if k > 0.15 else ""
	return ""


func _thunder(dt: float) -> void:
	if weather != "rain_heavy": return
	thunder_t -= dt
	if thunder_t > 0.0: return
	var R: Array = SoundBank.tune("amb.thunder_every", [9.0, 26.0])
	thunder_t = randf_range(float(R[0]), float(R[1]))
	Sfx.play_bank("fx", "thunder", float(SoundBank.tune("amb.thunder_vol", -5.0)), randf_range(0.85, 1.1))


## what you're walking on
func surface_for() -> String:
	var p = g.player
	if g.in_cave or (g.gates != null and not g.gates.inside.is_empty()): return "stone"
	if g.in_town:
		var ins: String = g.town.inside if g.town != null else ""
		if ins == "castle": return "stone"
		return "wood" if ins != "" else "stone"
	if g.in_wild:
		if g.sky != null and g.sky.weather == "snow" and g.sky.wx_k > 0.5: return "snow"
		match Wild.land_at(p.x, p.z):
			"frost": return "snow"
			"desert", "ashen", "hell", "battle": return "dirt"
			"drowned", "sea", "orr_sea": return "water"
		return "grass"
	return "stone"


func _steps(dt: float) -> void:
	var p = g.player
	var at := Vector3(p.x, 0, p.z)
	if _last == Vector3.INF or dt <= 0.0: _last = at; return
	var d := at.distance_to(_last)
	_last = at
	if d > 3.0: stride = 0.0; return   # a jump across the map (travel, a door): no steps
	var riding: bool = g.mounts != null and g.mounts.riding()
	if p.jy > 0.08 or riding or g.in_title: stride = 0.0; return
	var run := d / dt > 4.6
	stride += d
	var L := float(SoundBank.tune("step.run_stride" if run else "step.walk_stride", 1.65))
	if stride < L: return
	stride = 0.0
	surface = surface_for()
	steps_n += 1
	Sfx.play_bank("step", surface, float(SoundBank.tune("step.run_vol" if run else "step.vol", -17.0)), randf_range(0.9, 1.1))
