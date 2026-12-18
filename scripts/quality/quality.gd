# Quality: the game's three graphics settings (Low, Medium, High) for Godot 4 (Forward+).
# Add as an autoload named "Quality" (Project > Project Settings > Globals > Autoload).
#   Low    = frame rate first: lower render scale, no SSAO/SSIL/SDFGI/glow/volumetric fog, small hard shadows,
#            aggressive mesh LOD, short view distance, fewer particles and plants, far animations thinned a lot.
#   Medium = full detail near you, simpler far away: full render scale, SSAO, soft shadows, Godot's automatic
#            mesh LOD and visibility ranges do the "simpler far away" part, far animations thinned a little.
#   High   = maximum quality: everything on, MSAA 4x, SDFGI, volumetric fog, big soft shadows, no thinning.
extends Node

enum Level { LOW, MEDIUM, HIGH }
signal changed(level: Level)

const SAVE_PATH := "user://settings.cfg"
const NAMES := ["Low: frame rate first", "Medium: full detail near you, simpler far away", "High: maximum quality"]

# texture_tier picks which folder of each texture set is loaded (low = 256 px, medium = 1024 px, high = 2048 px).
# anim_ranges: distances (metres) where far animations update every 2nd, 4th, 8th frame. Empty = never thinned.
const PROFILES := {
	Level.LOW: {
		"scale_3d": 0.75, "msaa": Viewport.MSAA_DISABLED, "fxaa": true, "taa": false,
		"ssao": false, "ssil": false, "sdfgi": false, "glow": false, "volumetric_fog": false,
		"shadow_atlas": 1024, "shadow_filter": RenderingServer.SHADOW_QUALITY_HARD, "shadow_distance": 40.0,
		"lod_threshold": 4.0, "view_distance": 150.0, "texture_tier": "low",
		"foliage_density": 0.35, "particle_amount": 0.35, "anim_ranges": [10.0, 22.0, 40.0], "anisotropy": 2,
	},
	Level.MEDIUM: {
		"scale_3d": 1.0, "msaa": Viewport.MSAA_DISABLED, "fxaa": false, "taa": true,
		"ssao": true, "ssil": false, "sdfgi": false, "glow": true, "volumetric_fog": false,
		"shadow_atlas": 2048, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "shadow_distance": 80.0,
		"lod_threshold": 1.0, "view_distance": 400.0, "texture_tier": "medium",
		"foliage_density": 0.7, "particle_amount": 0.7, "anim_ranges": [18.0, 36.0, 64.0], "anisotropy": 8,
	},
	Level.HIGH: {
		"scale_3d": 1.0, "msaa": Viewport.MSAA_4X, "fxaa": false, "taa": false,
		"ssao": true, "ssil": true, "sdfgi": true, "glow": true, "volumetric_fog": true,
		"shadow_atlas": 4096, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_HIGH, "shadow_distance": 150.0,
		"lod_threshold": 0.5, "view_distance": 1200.0, "texture_tier": "high",
		"foliage_density": 1.0, "particle_amount": 1.0, "anim_ranges": [], "anisotropy": 16,
	},
}

var level: Level = Level.MEDIUM
var environment: Environment          # set by register_environment()
var camera: Camera3D                  # set by register_camera()
var _slow_seconds := 0
var _fps_timer := 0.0

# In Creator's Lemonade the game's own Settings menu (potato/light/full/high) owns the graphics settings:
# Settings.apply() calls follow(), which only picks the level the pack scripts read (texture tier, anim
# thinning, foliage and particle amounts). It doesn't touch the viewport or environment, and doesn't auto-step down.
var follow_game := true

func _ready() -> void:
	if follow_game: return
	_load()
	apply()

## the game's quality name -> this level (potato = Low, light/full = Medium, high = High)
func follow(q: String) -> void:
	var l: Level = {"potato": Level.LOW, "high": Level.HIGH}.get(q, Level.MEDIUM)
	if l != level:
		level = l
		changed.emit(level)

func p(key: String):
	return PROFILES[level][key]

func set_level(l: Level) -> void:
	level = l
	_save()
	apply()

func register_environment(env: Environment) -> void:
	environment = env
	apply()

func register_camera(cam: Camera3D) -> void:
	camera = cam
	apply()

func apply() -> void:
	var P: Dictionary = PROFILES[level]
	var vp := get_viewport()
	vp.scaling_3d_scale = P.scale_3d
	vp.msaa_3d = P.msaa
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if P.fxaa else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = P.taa
	vp.mesh_lod_threshold = P.lod_threshold
	RenderingServer.directional_shadow_atlas_set_size(P.shadow_atlas, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(P.shadow_filter)
	RenderingServer.positional_soft_shadow_filter_set_quality(P.shadow_filter)
	if environment:
		environment.ssao_enabled = P.ssao
		environment.ssil_enabled = P.ssil
		environment.sdfgi_enabled = P.sdfgi
		environment.glow_enabled = P.glow
		environment.volumetric_fog_enabled = P.volumetric_fog
	if camera:
		camera.far = P.view_distance
	changed.emit(level)

# Every second: if the game stays under 20 fps for 4 seconds in a row, step down one setting (High > Medium > Low).
func _process(delta: float) -> void:
	if follow_game: return
	_fps_timer += delta
	if _fps_timer < 1.0:
		return
	_fps_timer = 0.0
	if get_tree().paused or level == Level.LOW:
		_slow_seconds = 0
		return
	if Engine.get_frames_per_second() < 20:
		_slow_seconds += 1
		if _slow_seconds >= 4:
			_slow_seconds = 0
			set_level((level - 1) as Level)
			print("The game was running slowly, so it switched to ", NAMES[level])
	else:
		_slow_seconds = 0

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		level = clampi(int(cfg.get_value("graphics", "quality", Level.MEDIUM)), 0, 2) as Level
	else:
		level = _guess()

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("graphics", "quality", level)
	cfg.save(SAVE_PATH)

# First run: weak or small-screen machines start on Low, the rest on Medium.
func _guess() -> Level:
	var small := DisplayServer.screen_get_size().x < 1100
	var mobile := OS.has_feature("mobile")
	return Level.LOW if (small or mobile) else Level.MEDIUM
