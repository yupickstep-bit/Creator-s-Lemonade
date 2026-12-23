extends SceneTree
## Bakes the monsters' fighting clips into one AnimationLibrary a body (assets/anims/fight/<body>.res), from the keys
## fight_clips.py leaves in a folder. Run:
##   python3 tools/anim_kit/fight_clips.py <folder> && godot --headless --path . --script tools/anim_kit/fight_libs.gd -- <folder>

const OUT := "res://assets/anims/fight/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var dir := OS.get_cmdline_user_args()[0]
	for f in DirAccess.get_files_at(dir):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(f)))
		var n: Node = load("res://assets/models/%s.glb" % d.model).instantiate()
		var an: AnimationPlayer = n.find_child("AnimationPlayer", true, false); var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
		var t0 := Time.get_ticks_usec()
		var lib := FolkClips.build(sk, str(an.get_node(an.root_node).get_path_to(sk)), d.clips)
		var t1 := Time.get_ticks_usec(); var to := OUT + f.get_basename() + ".res"
		var err := ResourceSaver.save(lib, to, ResourceSaver.FLAG_COMPRESS); var t2 := Time.get_ticks_usec()
		ResourceLoader.load(to, "", ResourceLoader.CACHE_MODE_IGNORE)
		print("%s: %d clips, %d KB, built in %.1f ms, loads in %.1f ms%s" % [to, lib.get_animation_list().size(), FileAccess.get_file_as_bytes(to).size() / 1024, (t1 - t0) / 1000.0, (Time.get_ticks_usec() - t2) / 1000.0, "" if err == OK else "  FAILED %d" % err])
		n.free()
	quit()
