extends SceneTree
## starts the finished package with the repo's tests laid over it (they are left out of the package)
func _init() -> void:
	var a := OS.get_environment("PKG_TESTS")
	print("TESTS PACK ", a, " ", ProjectSettings.load_resource_pack(a, false))
	change_scene_to_file.call_deferred("res://main.tscn")
