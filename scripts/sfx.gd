extends Node
## Small synthesized sound effects (the JS game makes its sounds in code too).
## Each sound is rendered once into a 16-bit WAV in memory, then played from a pool.

const RATE := 22050
var _snd := {}
var _lazy := {}   # sounds made the first time they're played: name -> [seconds, Callable]
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _pool3: Array[AudioStreamPlayer3D] = []   # sounds that come from somewhere: monsters, townsfolk (SoundBank)
var _next3 := 0


func _ready() -> void:
	Settings.ensure_buses()
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	for i in 14:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "SFX"; p3.unit_size = 4.0; p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.max_distance = 34.0; p3.panning_strength = 0.8
		add_child(p3)
		_pool3.append(p3)
	_snd["swing"] = _make(0.14, func(t, u): return _noise() * (1.0 - u) * 0.5 * sin(u * PI))
	_snd["magic"] = _make(0.22, func(t, u): return sin(TAU * (500.0 + 900.0 * u) * t) * (1.0 - u) * 0.35)
	_snd["hit"] = _make(0.09, func(t, u): return (_noise() * 0.6 + sin(TAU * 140.0 * t) * 0.6) * (1.0 - u))
	_snd["hurt"] = _make(0.25, func(t, u): return sin(TAU * (220.0 - 120.0 * u) * t) * (1.0 - u) * 0.6 + _noise() * 0.15 * (1.0 - u))
	_snd["kill"] = _make(0.3, func(t, u): return (_noise() * 0.5 + sin(TAU * (180.0 - 140.0 * u) * t) * 0.5) * pow(1.0 - u, 2))
	_snd["coin"] = _make(0.16, func(t, u): return sin(TAU * (1300.0 if u < 0.35 else 1750.0) * t) * (1.0 - u) * 0.3)
	_snd["shoot"] = _make(0.12, func(t, u): return sin(TAU * (700.0 - 400.0 * u) * t) * (1.0 - u) * 0.25)
	_snd["dash"] = _make(0.18, func(t, u): return _noise() * sin(u * PI) * 0.35)
	_snd["stairs"] = _make(0.6, func(t, u): return sin(TAU * (330.0 + 110.0 * floor(u * 4)) * t) * (1.0 - u) * 0.3)
	_snd["chest"] = _make(0.4, func(t, u): return sin(TAU * (520.0 + 520.0 * floor(u * 3) / 2.0) * t) * (1.0 - u) * 0.3)
	# a sound for each kind of attack, and the bigger moments (Part 47)
	_snd["slash"] = _make(0.16, func(t, u): return _noise() * sin(u * PI) * (0.35 + 0.25 * sin(TAU * 900.0 * t)) * (1.0 - u))
	_snd["stab"] = _make(0.08, func(t, u): return (_noise() * 0.5 + sin(TAU * 1200.0 * t) * 0.3) * pow(1.0 - u, 2))
	_snd["smash"] = _make(0.28, func(t, u): return (sin(TAU * (90.0 - 40.0 * u) * t) * 0.8 + _noise() * 0.4 * (1.0 - u)) * pow(1.0 - u, 1.5))
	_snd["whip"] = _make(0.12, func(t, u): return (_noise() * (1.0 if u > 0.75 else 0.2)) * (1.0 - u) * 0.7)
	_snd["punch"] = _make(0.1, func(t, u): return (sin(TAU * 110.0 * t) * 0.8 + _noise() * 0.3) * pow(1.0 - u, 3))
	_snd["bow"] = _make(0.2, func(t, u): return sin(TAU * (220.0 + 40.0 * sin(u * 30.0)) * t) * pow(1.0 - u, 2) * 0.45)
	_snd["throw"] = _make(0.15, func(t, u): return _noise() * sin(u * PI) * 0.25 + sin(TAU * (400.0 + 300.0 * u) * t) * 0.1 * (1.0 - u))
	_snd["zap"] = _make(0.18, func(t, u): return (sin(TAU * (1800.0 - 1200.0 * u) * t) * 0.3 + _noise() * 0.2 * (1.0 - u)) * (1.0 - u))
	_snd["boom"] = _make(0.5, func(t, u): return (_noise() * 0.6 + sin(TAU * 60.0 * t) * 0.6) * pow(1.0 - u, 2))
	_snd["hum"] = _make(0.3, func(t, u): return sin(TAU * 260.0 * t) * sin(u * PI) * 0.3 + sin(TAU * 390.0 * t) * sin(u * PI) * 0.15)
	_snd["roar"] = _make(0.8, func(t, u): return (sin(TAU * (140.0 + 40.0 * sin(u * 18.0)) * t) * 0.5 + _noise() * 0.35) * sin(u * PI) * 0.8)
	_snd["level"] = _make(0.7, func(t, u): return sin(TAU * (440.0 * pow(1.5, floor(u * 4))) * t) * (1.0 - u) * 0.3)
	# combat feel (scripts/combat_feel.gd): what a blow strikes, warnings, the perfect dodge. Made on first use.
	_lazy["hit_flesh"] = [0.14, func(t, u): return (sin(TAU * (110.0 - 50.0 * u) * t) * 0.9 + _noise() * 0.35 * (1.0 - u)) * pow(1.0 - u, 2.2)]
	_lazy["hit_bone"] = [0.12, func(t, u): return (sin(TAU * 1450.0 * t) * 0.3 + sin(TAU * 2380.0 * t) * 0.2 + _noise() * 0.5) * pow(1.0 - u, 6) + sin(TAU * 320.0 * t) * 0.4 * pow(1.0 - u, 4)]
	_lazy["hit_metal"] = [0.32, func(t, u): return (sin(TAU * 620.0 * t) * 0.32 + sin(TAU * 1563.0 * t) * 0.27 + sin(TAU * 2417.0 * t) * 0.2 + sin(TAU * 3301.0 * t) * 0.1) * pow(1.0 - u, 2.5) + _noise() * 0.4 * pow(1.0 - u, 12)]
	_lazy["hit_stone"] = [0.2, func(t, u): return (sin(TAU * (70.0 - 20.0 * u) * t) * 0.7 + _noise() * 0.55 * pow(1.0 - u, 1.5)) * pow(1.0 - u, 2)]
	_lazy["hit_chitin"] = [0.13, func(t, u): return _noise() * (1.0 if fmod(t * 180.0, 1.0) < 0.35 else 0.15) * pow(1.0 - u, 2.5) * 0.8 + sin(TAU * 240.0 * t) * 0.3 * pow(1.0 - u, 4)]
	_lazy["hit_ooze"] = [0.22, func(t, u): return sin(TAU * (180.0 + 260.0 * u + 40.0 * sin(u * 40.0)) * t) * 0.5 * sin(u * PI) + _noise() * 0.15 * (1.0 - u)]
	_lazy["hit_spirit"] = [0.25, func(t, u): return _noise() * 0.3 * sin(u * PI) + sin(TAU * (900.0 - 500.0 * u) * t) * 0.12 * (1.0 - u) + sin(TAU * 1350.0 * t) * 0.08 * (1.0 - u)]
	_lazy["hit_ice"] = [0.18, func(t, u): return _noise() * 0.6 * pow(1.0 - u, 10) + (sin(TAU * 2900.0 * t) * 0.2 + sin(TAU * 4100.0 * t) * 0.12) * pow(1.0 - u, 3)]
	_lazy["hit_wood"] = [0.12, func(t, u): return (sin(TAU * 380.0 * t) * 0.6 + sin(TAU * 760.0 * t) * 0.25 + _noise() * 0.25 * pow(1.0 - u, 6)) * pow(1.0 - u, 4)]
	_lazy["stagger"] = [0.25, func(t, u): return sin(TAU * (220.0 - 150.0 * u) * t) * 0.5 * pow(1.0 - u, 1.5) + _noise() * 0.3 * pow(1.0 - u, 3)]
	_lazy["tell"] = [0.3, func(t, u): return sin(TAU * (180.0 + 220.0 * u) * t) * 0.25 * sin(u * PI) + _noise() * 0.1 * sin(u * PI)]
	_lazy["glint"] = [0.2, func(t, u): return sin(TAU * 3200.0 * t) * 0.22 * pow(1.0 - u, 2) + sin(TAU * 4800.0 * t) * 0.1 * pow(1.0 - u, 3)]
	_lazy["perfect"] = [0.5, func(t, u): return sin(TAU * (500.0 - 380.0 * u) * t) * 0.3 * (1.0 - u) + _noise() * 0.2 * sin(u * PI) * (1.0 - u)]
	# two names the game already called that never had a sound
	_lazy["potion"] = [0.35, func(t, u): return sin(TAU * (300.0 + 200.0 * fmod(u * 5.0, 1.0)) * t) * 0.35 * (1.0 - u)]
	_lazy["deny"] = [0.22, func(t, u): return (sin(TAU * 150.0 * t) * 0.4 + sin(TAU * 155.0 * t) * 0.2) * (1.0 if fmod(u * 2.0, 1.0) < 0.75 else 0.0) * (1.0 - u * 0.5)]


func _noise() -> float:
	return randf() * 2.0 - 1.0


func _make(len_s: float, f: Callable) -> AudioStreamWAV:
	var n := int(len_s * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var v: float = clamp(f.call(t, float(i) / n), -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w


## build one not-yet-made sound per frame after start (title screen), so a fight never waits on one
func _process(_dt: float) -> void:
	for nm in _lazy:
		if not _snd.has(nm):
			_snd[nm] = _make(float(_lazy[nm][0]), _lazy[nm][1])
			return
	set_process(false)


## one of the sound kit's sounds (SoundBank: group "mon", "folk", "step", "fx"; name like "goblin_chatter"), heard
## where you are. bus "Body": your own body's (a blow you take, your heart), which stay clear when the world goes dull
func play_bank(grp: String, pre: String, vol_db: float = -8.0, pitch: float = 1.0, bus := "SFX") -> void:
	var s := SoundBank.pick(grp, pre)
	if s == null: return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = s; p.volume_db = vol_db; p.pitch_scale = pitch; p.bus = bus
	p.play()


## the same, coming from a spot in the world: it fades with distance and sits left or right of you
func play_at(grp: String, pre: String, at: Vector3, vol_db: float = -8.0, pitch: float = 1.0, max_d := 34.0) -> void:
	var s := SoundBank.pick(grp, pre)
	if s == null: return
	var p := _pool3[_next3]
	_next3 = (_next3 + 1) % _pool3.size()
	if not p.is_inside_tree(): return
	p.stream = s; p.volume_db = vol_db; p.pitch_scale = pitch; p.max_distance = max_d
	p.global_position = at
	p.play()


func play(name: String, vol_db: float = -6.0, pitch: float = 1.0) -> void:
	if not _snd.has(name):
		if not _lazy.has(name): return
		_snd[name] = _make(float(_lazy[name][0]), _lazy[name][1])
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _snd[name]
	p.bus = "SFX"
	p.volume_db = vol_db
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.play()
