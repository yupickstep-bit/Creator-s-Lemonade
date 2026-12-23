extends Node
## Runs one simulated player (tests/sim/bot.gd) on one route (tests/sim/routes.gd) from the title screen on, and ends it after
## MIN minutes of game time with a last line that sums it up. tools/sim/run.sh runs many at once; one alone:
##   ROUTE=<name> MIN=<minutes of game time> SEED=<n> SIM_OUT=<file.jsonl> godot --headless --fixed-fps 30 --audio-driver Dummy --path . -- --simplay
## Without a window the game can't hold the mouse, and nobody sprints or rolls with the keys: run.sh gives each its own small
## screen (Xvfb, --display-driver x11 --rendering-driver dummy). SIM_REAL: minutes of real time after which it gives up.
## SIM_ROUTES: another file of routes to play. Settings: Low quality, hints on, all else as a new player has it.
var g
var b
var min_left := 20.0
var real := 0.0


func _ready() -> void:
	g = get_parent()
	g.talk_ui.no_intros = false   # a new player sees every first-time introduction
	get_window().size = Vector2i(1280, 800)
	Settings.S.quality = "potato"; Settings.S.hints = true; Settings.apply(g)
	var route := OS.get_environment("ROUTE")
	min_left = float(OS.get_environment("MIN")) if OS.has_environment("MIN") else 20.0
	real = 60.0 * (float(OS.get_environment("SIM_REAL")) if OS.has_environment("SIM_REAL") else 10.0 + min_left * 6.0)
	var sd := int(OS.get_environment("SEED"))
	seed(sd * 7919 + 17)   # the game's own dice too, as far as they go
	b = load("res://tests/sim/bot.gd").new()
	add_child(b)
	b.setup(g, route, sd, OS.get_environment("SIM_OUT"))
	await b.frames(6)
	await _begin()
	b.note("start", route, {"seed": sd, "min": min_left, "mouse": "held" if b.captured() else "free (%s)" % DisplayServer.get_name(), "quality": Settings.S.quality})
	var path := OS.get_environment("SIM_ROUTES") if OS.has_environment("SIM_ROUTES") else "res://tests/sim/routes.gd"
	var R = load(path)
	if R == null or not R.can_instantiate(): b.note("error", "the routes in %s do not load" % path); end("no routes"); return
	await R.new().run(b, route)
	end("the route is done")


## a new character, made the way a player makes one
func _begin() -> void:
	await b.press_act("new")
	await b.wait(1.0)
	g.lounge.name_box.text = "Bram"
	await b.press_act("go")
	await b.wait(1.0)


func _process(_dt: float) -> void:
	if b == null or b.ended: return
	if b.now > min_left * 60.0: end("time is up")
	elif Time.get_ticks_msec() / 1000.0 > real: end("out of real time")


func end(how: String) -> void:
	if b.ended: return
	var D: Dictionary = b.watch.summary()
	D.real = roundi(Time.get_ticks_msec() / 1000.0); D.seed = b.rng.seed
	b.note("end", how, D)
	b.ended = true
	get_tree().quit()
