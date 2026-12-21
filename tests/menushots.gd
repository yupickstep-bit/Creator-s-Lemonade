extends "res://tests/uifittest.gd"
## Pictures of every drawn menu, the HUD message plate and the talk intro (task #30), to judge the fit by eye. The
## same screens and checks as --uifittest. Needs a real display; run it at 1280x800 and again smaller (1024x640):
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver opengl3 --resolution 1280x800 -- --menushots
## (UIFIT_SMALL_ONLY=1 takes only the 1024x640 pass, which is quicker.)


func _init() -> void:
	shoot = true
