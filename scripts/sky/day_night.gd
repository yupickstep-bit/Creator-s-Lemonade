# DayNight: moves the sun and moon, sets light colours and the land's fog through the day.
# Scene: a Node3D with this script, two DirectionalLight3D children named Sun and Moon, and the WorldEnvironment
# using sky.gdshader. time_of_day: 0 sunrise, 0.25 noon, 0.5 sunset, 0.75 midnight (as in the old game).
extends Node3D

@export var day_length_seconds := 1200.0
@export var time_of_day := 0.1
@export var environment: WorldEnvironment
@export var land_id := "plains"                  # Lands.apply_atmosphere colours, mixed with the time of day

@onready var sun: DirectionalLight3D = $Sun
@onready var moon: DirectionalLight3D = $Moon

func _ready() -> void:
	Quality.changed.connect(func(_l): _quality())
	_quality()

func _quality() -> void:
	var hq: bool = Quality.level == Quality.Level.HIGH
	if environment and environment.environment.sky and environment.environment.sky.sky_material is ShaderMaterial:
		(environment.environment.sky.sky_material as ShaderMaterial).set_shader_parameter("high_quality", hq)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = Quality.p("shadow_distance")
	moon.shadow_enabled = Quality.level != Quality.Level.LOW

func _process(delta: float) -> void:
	time_of_day = fposmod(time_of_day + delta / day_length_seconds, 1.0)
	var a := time_of_day * TAU                    # sun angle: 0 at sunrise in the east
	sun.rotation = Vector3(-a, deg_to_rad(-35.0), 0.0)      # rises in the east, sets in the west
	moon.rotation = Vector3(-a - PI, deg_to_rad(-20.0), 0.0)  # opposite the sun
	var h := sin(a)                               # sun height: 1 noon, -1 midnight
	var day := smoothstep(-0.12, 0.25, h)
	sun.light_energy = 1.4 * day
	sun.light_color = Color(1.0, 0.62, 0.36).lerp(Color(1.0, 0.95, 0.88), smoothstep(0.0, 0.45, h))
	sun.visible = h > -0.15
	moon.light_energy = 0.18 * (1.0 - day)
	moon.light_color = Color(0.62, 0.7, 0.9)
	moon.visible = h < 0.15
	if environment:
		var env := environment.environment
		var lands := get_node_or_null("/root/Lands")
		var L: Dictionary = lands.land(land_id) if lands else {}
		var fog_day := Color(L.get("fog", "#8a9aa8"))
		env.fog_light_color = Color(0.03, 0.04, 0.07).lerp(fog_day, day)
		env.ambient_light_energy = lerp(0.25, 1.0, day)
