class_name Settings
extends RefCounted
## Settings (port of SET, SROWS, SCHK and settingsUI's quality list), kept in user://settings.json for this
## computer, and applied to the game whenever one changes.

const PATH := "user://settings.json"

const ROWS := [   # key, name, min, max, step, how it reads
	["uiScale", "Size of menus and text", 0.6, 1.25, 0.05, "pct"],
	["fov", "Field of view", 50.0, 110.0, 1.0, "%d°"],
	["sens", "Mouse / stick sensitivity", 0.3, 3.0, 0.1, "%.1f×"],
	["view", "View distance", 0.6, 1.6, 0.05, "pct"],
	["bright", "Brightness", 0.5, 2.0, 0.05, "pct"],
	["handSize", "Weapon size on screen", 0.6, 1.4, 0.05, "pct"],
	["music", "Music volume", 0.0, 1.0, 0.05, "pct"],
	["sfx", "Sound effects volume", 0.0, 1.0, 0.05, "pct"],
]
const CHECKS := [
	["invertY", "Invert looking up and down"],
	["bob", "Head bob when walking"],
	["shake", "Screen shake"],
	["dmgNums", "Damage numbers"],
	["hitstop", "Hit-stop: a short freeze when a blow lands, and slow motion after a perfect dodge"],
	["rumble", "Controller rumble"],
	["minimap", "Minimap"],
	["farview", "Far view: the whole world drawn cheaply in the distance"],
	["blueTheme", "Deep-blue theme for menus and the HUD (off: warm wood and gold)"],
	["hints", "Hints for new players: a one-line tip the first time something comes up"],
	["crosshair", "Crosshair"],
	["fps", "Show frames per second"],
	["trk", "Soundtrack music"],
	["gateBreaks", "Gate breaks: a gate left to run out of time spills its monsters into the wild"],
	["smartFoes", "Smart foes: monsters dodge, surround you, keep their distance and fall back when hurt"],
	["reach", "Weapon reach: a faint arc on the ground in a fight"],
	["keepInv", "Keep inventory: dying sends you back to Aldmoor with everything you carried"],
	["fullscreen", "Fullscreen (F11)"],
	["vsync", "V-Sync (off can feel smoother on fast screens)"],
]
const QUALITY := [["potato", "Low (very old or weak computers)"], ["light", "Medium (laptops)"], ["full", "High"], ["high", "Ultra (strong computers)"]]

const DEFAULTS := {"uiScale": 1.0, "fov": 72.0, "sens": 1.0, "view": 1.0, "bright": 1.0, "handSize": 0.85, "music": 0.2, "musicV2": true, "sfx": 0.8,
	"invertY": false, "bob": true, "shake": true, "dmgNums": true, "hitstop": true, "rumble": true, "minimap": true, "crosshair": true, "fps": false,
	"trk": true, "keepInv": false, "fullscreen": false, "vsync": true, "quality": "full", "tp": false, "farview": true, "blueTheme": false, "themeV2": true, "hints": true, "gateBreaks": true, "smartFoes": true, "reach": true}

static var S := DEFAULTS.duplicate()


static func val(k: String):
	return S.get(k, DEFAULTS.get(k))


static func load_all() -> void:
	S = DEFAULTS.duplicate()
	if not FileAccess.file_exists(PATH): return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null: return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY: return
	for k in d:
		if not DEFAULTS.has(k): continue
		if typeof(DEFAULTS[k]) == TYPE_BOOL: S[k] = bool(d[k])
		elif typeof(DEFAULTS[k]) == TYPE_FLOAT: S[k] = float(d[k])
		else: S[k] = str(d[k])
	# the owner made the music softer by default (20 Dec 2026): a setting still on the old default 35% moves to
	# the new one, once; a volume you picked yourself stays
	if not d.has("musicV2"):
		if absf(float(S.music) - 0.35) < 0.001: S.music = DEFAULTS.music
	# the owner made the menus warm wood and gold by default (21 Dec 2026): a settings file from before then holds
	# the old default (the deep-blue theme on) without anyone having chosen it, so it moves to off, once; turning it
	# back on afterwards is kept (the file then carries themeV2)
	if not d.has("themeV2"): S.blueTheme = false
	for r in ROWS: S[r[0]] = clamp(float(S[r[0]]), r[2], r[3])
	if not QUALITY.any(func(q): return q[0] == S.quality): S.quality = "full"


static func save_all() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(S, "\t"))


static func reset() -> void:
	S = DEFAULTS.duplicate()


static func fmt(r: Array, v: float) -> String:
	if r[5] == "pct": return "%d%%" % roundi(v * 100.0)
	if r[5].contains("%d"): return r[5] % roundi(v)
	return r[5] % v


## a bus for the music and one for sound effects, so their volumes are separate; "Body" is your own body's sounds (as loud
## as the effects are set, but clear when CombatFeel dulls those)
static func ensure_buses() -> void:
	for b in ["Music", "SFX", "Body"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b); AudioServer.set_bus_send(i, "Master")


static func vol_db(v: float) -> float:
	return -80.0 if v <= 0.001 else linear_to_db(v)


## the menus, the HUD and their text grow with the screen from the 1280 x 800 they are laid out for (on a 1080p screen the bag was
## a big empty box, on a 4K one nothing could be read), times your own setting, always leaving the 1024 x 640 every menu fits in
static func fit_ui(w: Window) -> void:
	var V := Vector2(w.size)
	var k := minf(float(val("uiScale")) * maxf(1.0, minf(V.x / 1280.0, V.y / 800.0)), maxf(1.0, minf(V.x / 1024.0, V.y / 640.0)))
	if not is_equal_approx(k, w.content_scale_factor): w.content_scale_factor = k
	UIKit.page_k = k   # what text is measured for


## put every setting into effect
static func apply(g) -> void:
	ensure_buses()
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), vol_db(float(val("music")) * 1.4))
	for b in ["SFX", "Body"]: AudioServer.set_bus_volume_db(AudioServer.get_bus_index(b), vol_db(float(val("sfx"))))
	if g == null: return
	var p = g.player
	p.base_fov = float(val("fov"))
	p.sens = 0.0025 * float(val("sens"))
	p.invert_y = bool(val("invertY"))
	p.bob_on = bool(val("bob"))
	if g.vm_parts.has("rh"):   # the hands shrink round their own grip (scaling the whole view would look the same)
		g.vm_parts.rh.scale = Vector3.ONE * float(val("handSize")); g.vm_parts.lh.scale = Vector3.ONE * float(val("handSize"))
	var env: Environment = g.env
	env.adjustment_enabled = true
	env.adjustment_brightness = float(val("bright"))
	g.view_k = float(val("view"))
	var q := str(val("quality"))
	var vp: Viewport = g.get_viewport()
	vp.scaling_3d_scale = {"potato": 0.6, "light": 0.8, "full": 1.0, "high": 1.0}.get(q, 1.0)
	vp.msaa_3d = {"potato": Viewport.MSAA_DISABLED, "light": Viewport.MSAA_DISABLED, "full": Viewport.MSAA_2X, "high": Viewport.MSAA_4X}.get(q, Viewport.MSAA_2X)
	env.glow_enabled = q != "potato"
	env.ssao_enabled = q == "high"
	g.quality = q
	Quality.follow(q)   # the art packs' scripts read their texture tier and detail from this
	UiTheme.apply(g); UiTheme.apply.call_deferred(g)   # the deep-blue theme (Part 52), again once every menu exists
	if DisplayServer.get_name() != "headless":
		var w: Window = g.get_window()
		var fs := bool(val("fullscreen"))
		if fs and w.mode != Window.MODE_FULLSCREEN: w.mode = Window.MODE_FULLSCREEN
		elif not fs and w.mode == Window.MODE_FULLSCREEN: w.mode = Window.MODE_WINDOWED
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(val("vsync")) else DisplayServer.VSYNC_DISABLED)
