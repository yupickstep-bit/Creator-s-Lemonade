extends Node3D
class_name Final
## The final pass (Part 46):
## - the loading screen (GLD, gLoadShow, gLoadTick): while you step into the world, until the land around you is
##   built; a tip from the world, a bar, any key skips
## - key rebinding (the Controls page, from the pause menu): any action to any key; kept in user://keys.json. The
##   key you choose is passed on to the game as the key it replaces
## - save backups: back up a world (all its characters' saves) to a file, see the list, restore one, open the folder
## - the weapon's reach on the ground: in a fight (or just after a swing) a faint arc fades in to show how far a
##   melee weapon reaches

const TIPS := ["Most of the lakes on the Grassy Plains are the footprints of the Wanderers.", "The Old Kings' Hall in Aldmoor keeps a room for every giant. Find one and its veil comes off.",
	"On some nights a piece of the starry sky detaches itself and swims.", "Sailors measure the open sea in shadows. A shadow's length is most of a day.",
	"Alpha monsters have red eyes and hit like a cart of stones. Their loot is worth it.", "Every tree and rock in the wilds can be gathered. Press {key:build} to build.",
	"The Coin Cave opens every half hour at the Stair-Keep.", "Far to the east, past the dragons, statues stand that you can see from a day away.",
	"A Strider has never once been seen to notice a person.", "Sleep in your own bed and you wake up Well Rested.", "Every fifth floor of the Depths, a named boss waits.",
	"The Wand Shop sells gems that gather stone and wood at range."]
## the actions you can rebind: [id, label, default key]
const ACTIONS := [["fwd", "Move forward", KEY_W], ["back", "Move back", KEY_S], ["left", "Move left", KEY_A], ["right", "Move right", KEY_D], ["jump", "Jump", KEY_SPACE], ["sprint", "Sprint (hold)", KEY_CTRL],
	["inv", "Inventory", KEY_E], ["use", "Take, open, use", KEY_G], ["talk", "Talk", KEY_T], ["char", "Character", KEY_C], ["journal", "Journal", KEY_J], ["map", "Map of the lands", KEY_M],
	["potion", "Potion", KEY_H], ["hook", "Grappling hook", KEY_F], ["slide", "Slide / slow time", KEY_X], ["step", "Space step", KEY_Z], ["mount", "Call your mount", KEY_V],
	["build", "Build", KEY_B], ["quests", "Quest tracker", KEY_U], ["stories", "Storylines", KEY_O], ["people", "People", KEY_P], ["discover", "Discovery Journal", KEY_K],
	["chronicle", "Chronicle", KEY_L], ["net", "Multiplayer", KEY_N], ["chat", "Chat", KEY_Y], ["creative", "Creative", KEY_F10],
	["skills", "Skills and powers", KEY_F9], ["skill1", "Active skill 1", KEY_F5], ["skill2", "Active skill 2", KEY_F6], ["skill3", "Active skill 3", KEY_F7], ["skill4", "Active skill 4", KEY_F8], ["power", "Powers (hold, with 1-4)", KEY_ALT], ["lemon", "Drink lemonade", KEY_R]]
const KEYS_PATH := "user://keys.json"
## how the screen names what to press: [with the keyboard and mouse ("" = the key the action is on), with a controller ("" = no
## button has it)]. The first are actions, the rest what can't be moved
const NAMES := {"jump": ["", "A"], "use": ["", "Y"], "talk": ["", "D-pad up"], "potion": ["", "X"], "map": ["", "RB"], "inv": ["", "Back"], "mount": ["", "R3"], "sprint": ["", "L3"], "power": ["", "D-pad down"],
	"fwd": ["", "the stick up"], "back": ["", "the stick down"], "left": ["", "the stick left"], "right": ["", "the stick right"],
	"walk": ["", "the left stick"], "row": ["", "the left stick"], "lean": ["", "the left stick"], "look": ["the mouse", "the right stick"],
	"attack": ["Left click", "RT"], "other": ["Right click", "LT"], "roll": ["Shift", "B"], "enter": ["Enter", "A"], "esc": ["Esc", "B"], "click": ["click", "A"], "rclick": ["right-click", "X"], "strike": ["Space or click", "A"]}

var g
static var map := {}            # action id -> the key you chose (only the changed ones)
var waiting := ""               # the action waiting for its new key
var _inj := false
var _pend := {}             # keys we passed on, still to come through
var load_on := false
var load_t := 0.0
var _tip_t := 0.0
var lay: CanvasLayer
var bar: ColorRect
var what: Label
var tip: Label
var arc: MeshInstance3D
var page := "keys"
var backups: Array = []
var bmsg := ""


func _ready() -> void:
	load_keys()
	lay = CanvasLayer.new(); lay.layer = 70; add_child(lay)
	var bg := ColorRect.new(); bg.color = Color("#0a0608"); bg.set_anchors_preset(Control.PRESET_FULL_RECT); bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; lay.add_child(bg)
	var box := VBoxContainer.new(); box.set_anchors_preset(Control.PRESET_CENTER); box.position = Vector2(-300, -110); box.custom_minimum_size = Vector2(600, 0)
	box.add_theme_constant_override("separation", 14); box.mouse_filter = Control.MOUSE_FILTER_IGNORE; lay.add_child(box)
	var t := Label.new(); t.text = "Creator's Lemonade"; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; t.add_theme_font_size_override("font_size", 44); t.add_theme_color_override("font_color", Color("#ffcf9a")); box.add_child(t)
	what = Label.new(); what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; what.add_theme_color_override("font_color", Color("#c8b8a0")); box.add_child(what)
	var frame := ColorRect.new(); frame.color = Color("#8a6a3a"); frame.custom_minimum_size = Vector2(600, 14); box.add_child(frame)
	var inner := ColorRect.new(); inner.color = Color("#1a120c"); inner.position = Vector2(2, 2); inner.size = Vector2(596, 10); frame.add_child(inner)
	bar = ColorRect.new(); bar.color = Color("#e8a040"); bar.position = Vector2(2, 2); bar.size = Vector2(20, 10); frame.add_child(bar)
	tip = Label.new(); tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tip.custom_minimum_size = Vector2(600, 50)
	tip.add_theme_color_override("font_color", Color("#a89a86")); box.add_child(tip)
	var sk := Label.new(); sk.text = "Press any key to skip"; sk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; sk.add_theme_font_size_override("font_size", 12); sk.add_theme_color_override("font_color", Color("#6a5e50")); box.add_child(sk)
	lay.visible = false


# ---------------------------------------------------------------- the loading screen

func load_show(txt := "Waking the kingdom…") -> void:
	if "--selftest" in OS.get_cmdline_user_args(): return
	load_on = true; load_t = 0.0; _tip_t = 0.0; lay.visible = true
	what.text = txt; tip.text = keys(TIPS.pick_random()); bar.size.x = 24.0


func load_hide() -> void:
	load_on = false; lay.visible = false


func _load_tick(dt: float) -> void:
	if not load_on: return
	load_t += dt; _tip_t += dt
	if _tip_t > 5.0: _tip_t = 0.0; tip.text = keys(TIPS.pick_random())
	var frac := 1.0
	if g.in_wild and g.wild:
		var want := (Wild.RADIUS * 2 + 1) * (Wild.RADIUS * 2 + 1)
		frac = clampf(float(g.wild.built.size()) / want, 0.0, 1.0)
		what.text = "Raising the land around you… %d of %d" % [g.wild.built.size(), want] if frac < 1.0 else "Ready"
	var b := clampf(frac * 0.85 + minf(0.15, load_t / 20.0), 0.04, 1.0)
	bar.size.x = 596.0 * b
	if (frac >= 1.0 and load_t > 1.2) or load_t > 12.0: load_hide()


# ---------------------------------------------------------------- key rebinding

func load_keys() -> void:
	map = {}
	if not FileAccess.file_exists(KEYS_PATH): return
	var f := FileAccess.open(KEYS_PATH, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f else null
	if d is Dictionary:
		for k in d:   # (two actions on one key, from before they swapped, come apart here; a key without a name was no key)
			if default_of(str(k)) != 0 and OS.get_keycode_string(int(d[k]) as Key) != "": _put(str(k), int(d[k]))


func save_keys() -> void:
	var f := FileAccess.open(KEYS_PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(map))


static func default_of(id: String) -> int:
	for A in ACTIONS:
		if A[0] == id: return int(A[2])
	return 0


static func key_of(id: String) -> int: return int(map.get(id, default_of(id)))


## what to press for something, by the name it has on what you are playing with (NAMES)
static func key_name(id: String) -> String:
	var N: Array = NAMES.get(id, ["", ""])
	if Pad.using and N[1] != "": return N[1]
	if N[0] != "": return N[0]
	if id == "row": id = "fwd"
	if id == "lean": return "%s and %s" % [key_name("left"), key_name("right")]
	if id == "walk": return "".join(["fwd", "left", "back", "right"].map(key_name))
	var s := OS.get_keycode_string(key_of(id) as Key)
	return s if s != "" else "(no key)"   # never a blank in a sentence


## a text with every {key:<name>} in it filled in
static func keys(s: String) -> String:
	while s.contains("{key:"):
		var a := s.find("{key:"); var b := s.find("}", a)
		if b < 0: break
		s = s.left(a) + key_name(s.substr(a + 5, b - a - 5)) + s.substr(b + 1)
	return s


## put an action on a key. A key belongs to one action: whoever had it takes the one this leaves. Returns who that is, or ""
func bind(id: String, key: int) -> String:
	var other := _put(id, key)
	save_keys()
	return other


func _put(id: String, key: int) -> String:
	var old := key_of(id); var other := ""
	for A in ACTIONS:
		if A[0] != id and key_of(A[0]) == key: other = A[0]
	for w in [[id, key], [other, old]]:
		if w[1] == default_of(w[0]): map.erase(w[0])
		elif w[0] != "": map[w[0]] = w[1]
	return other


func reset_keys() -> void:
	map = {}; save_keys()


## the key the game should see for a key you pressed (your key → the key it replaces), or -1 when unchanged
func key_to(key: int) -> int:
	for id in map:
		if int(map[id]) == key: return default_of(id)
	# a default key you've moved elsewhere no longer does its old job
	for id in map:
		if default_of(id) == key: return 0
	return -1


func _input(e: InputEvent) -> void:
	if load_on and e is InputEventKey and e.pressed and load_t > 0.4: load_hide()
	if not (e is InputEventKey) or _inj: return
	var pk: int = e.physical_keycode
	if int(_pend.get(pk, 0)) > 0:   # one we passed on ourselves
		_pend[pk] = int(_pend[pk]) - 1
		return
	if waiting != "":
		if e.pressed and not e.echo and not pk in [KEY_NONE, KEY_UNKNOWN]:   # a key the system can't tell from others: it goes on waiting
			if pk != KEY_ESCAPE:
				var other := bind(waiting, pk)
				bmsg = "%s is now on %s%s." % [label_of(waiting), OS.get_keycode_string(pk as Key), ", and %s on %s" % [label_of(other), OS.get_keycode_string(key_of(other) as Key)] if other != "" else ""]
			waiting = ""
		get_viewport().set_input_as_handled(); return
	if map.is_empty() or (pk == KEY_ALT and e.location == KEY_LOCATION_RIGHT): return   # (Right Alt calls the blade wherever the powers' key went)
	var to := key_to(e.physical_keycode)
	if to < 0: return
	get_viewport().set_input_as_handled()
	if to == 0: return
	var ev: InputEventKey = e.duplicate()
	ev.physical_keycode = to as Key; ev.keycode = to as Key
	_pend[int(to)] = int(_pend.get(int(to), 0)) + 1
	_inj = true; Input.parse_input_event(ev); _inj = false


func label_of(id: String) -> String:
	for A in ACTIONS:
		if A[0] == id: return A[1]
	return id


# ---------------------------------------------------------------- save backups

func backup_dir() -> String: return "user://backups"


## everything one world keeps: each character's run and progress, the world itself, and the shared life stats
func world_files(n: int) -> Array:
	var L: Array = []
	var d := DirAccess.open("user://")
	if d == null: return L
	for f in d.get_files():
		if f.ends_with(".json") and (f.begins_with("slot_%d" % n) or f.begins_with("prog_%d" % n) or f in ["world_%d.json" % n, "meta.json", "chars.json"]): L.append(f)
	return L


func backup(n: int) -> String:
	DirAccess.make_dir_recursive_absolute(backup_dir())
	var files := {}
	for f in world_files(n):
		var s: String = Saves._read("user://" + f, "", true)   # the copy the game goes by: the file itself may be broken
		if s != "": files[f] = s
	if files.is_empty(): return ""
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var name := "world%d_%s.json" % [n, stamp]
	var fa := FileAccess.open(backup_dir() + "/" + name, FileAccess.WRITE)
	if fa == null: return ""
	fa.store_string(JSON.stringify({"v": 1, "slot": n, "t": Time.get_unix_time_from_system(), "desc": Saves.describe(n), "files": files}))
	fa.close()
	return name


func list_backups() -> Array:
	var L: Array = []
	var d := DirAccess.open(backup_dir())
	if d == null: return L
	for f in d.get_files():
		if f.ends_with(".json"): L.append(f)
	L.sort(); L.reverse()
	return L


## put a backup's files back (the world it came from, or another slot). Its characters come along: whoever isn't on this
## computer joins the list, and if the one you play isn't in the backup you go on as the one who made it
func restore(name: String, n := -1) -> bool:
	var d = JSON.parse_string(FileAccess.get_file_as_string(backup_dir() + "/" + name))
	bmsg = "That backup couldn't be read."
	if not (d is Dictionary) or not (d.get("files") is Dictionary): return false
	var from: int = int(d.slot); if n < 0: n = from
	var who = JSON.parse_string(str(d.files.get("chars.json", "{}")))   # (an older backup has no list: its numbers are this computer's)
	if not (who is Dictionary): who = {}
	var L: Array = who.get("list", []).filter(func(c): return ["slot", "prog"].any(func(k): return d.files.has("%s_%d%s.json" % [k, from, Chars.sfx(int(c.id))])))
	var num = Chars.take_in(L)
	if num == null: bmsg = "Not restored: its characters don't fit beside yours (five at most). Delete one on the title screen."; return false
	for f in d.files:
		var m = JSON.parse_string(str(d.files[f]))
		if m == null: continue   # (a file that was broken when an older backup was made: the others still come back)
		var part := str(f).trim_suffix(".json").split("_")   # slot_2_c3: what, which world, whose
		match part[0]:
			"world": Saves.put(Saves.world_path(n), str(d.files[f]))
			"slot", "prog":
				var id := int(part[2].trim_prefix("c")) if part.size() > 2 else 1
				var to := int(num.get(id, id))
				if to > 0: Saves.put(Saves.run_path(n, to) if part[0] == "slot" else Saves.prog_path(n, to), str(d.files[f]))
			"meta":   # the creatures you know add up; the life totals are whichever have seen more
				for no in m.get("codex", []): g.codex[int(no)] = true
				if int(m.get("life", {}).get("kills", 0)) > int(g.life.get("kills", 0)): g.life = m.life
	if not num.is_empty() and not Chars.cur in num.values():
		var to := int(num.get(int(who.get("cur", 1)), 0))
		if to > 0: Chars.pick(to)
	return true


# ---------------------------------------------------------------- the Options page (stations mode "options")

func open(p := "keys") -> void:
	page = p; waiting = ""; bmsg = ""; backups = list_backups()
	if g.settings_ui.busy(): g.settings_ui.resume()
	g.stations.open("options")


func draw(s0, R: Rect2, x: float, y: float) -> void:
	s0._txt(Vector2(x, y), "Options", 24, Color("#ffe8b0"))
	s0._btn(Rect2(x + 140, y - 22, 150, 28), "Controls", "fnpage", "keys", true, page == "keys")
	s0._btn(Rect2(x + 300, y - 22, 150, 28), "Save backups", "fnpage", "backups", true, page == "backups")
	s0._btn(Rect2(x + 460, y - 22, 150, 28), "Your art", "fnpage", "art", true, page == "art")
	y += 20
	if page == "keys":
		s0._txt(Vector2(x, y), "Click an action, then press its new key (Esc cancels). Mouse buttons and Shift stay as they are.", 13, Color("#a8a2b4")); y += 12
		for i in ACTIONS.size():
			var A: Array = ACTIONS[i]
			var r := Rect2(x + (i % 3) * 360, y + (i / 3) * 34, 350, 30)
			var lab: String = "%s: %s" % [A[1], "press a key…" if waiting == A[0] else key_name(A[0])]
			s0._btn(r, lab, "fnkey", A[0], true, map.has(A[0]) or waiting == A[0])
		y += ceili(ACTIONS.size() / 3.0) * 34 + 14
		s0._btn(Rect2(x, y, 220, 28), "Reset all keys", "fnreset")
	elif page == "backups":
		var n: int = g.slot
		s0._txt(Vector2(x, y), "A backup keeps a whole world (every character in it) in one file. Restore puts it back exactly as it was.", 13, Color("#a8a2b4")); y += 14
		s0._btn(Rect2(x, y, 300, 30), "Back up this world (slot %d)" % n, "fnback", n, n > 0)
		s0._btn(Rect2(x + 310, y, 240, 30), "Open the backups folder", "fnfolder")
		y += 44
		if backups.is_empty(): s0._txt(Vector2(x, y + 14), "No backups yet.", 14, Color("#7a7488"))
		for i in mini(backups.size(), 14):
			s0._txt(Vector2(x, y + 20), str(backups[i]), 14, Color("#efe6d6"))
			s0._btn(Rect2(x + 420, y, 260, 28), "Restore into slot %d" % maxi(1, n), "fnrestore", backups[i], n > 0)
			y += 32
	if page == "art":   # Your art (artUI)
		s0._txt(Vector2(x, y + 14), "Pick images from anywhere on your computer. Square images work best. They're copied into the game's own folder.", 13, Color("#a8a2b4")); y += 26
		var col := 0; var row := 0
		for grp in YourArt.slots():
			s0._txt(Vector2(x, y + 16 + row * 30), grp[0], 15, Color("#f6cf4e")); row += 1
			col = 0
			for sl in grp[1]:
				var bx: float = x + col * 270; var by: float = y + row * 30
				if by > R.end.y - 50: break
				var yi = YourArt.image(sl[0])
				if yi != null: s0.draw_texture_rect(ImageTexture.create_from_image(yi), Rect2(bx, by + 2, 24, 24), false)
				s0._txt(Vector2(bx + 28, by + 19), str(sl[1]).left(14), 12, Color("#efe6d6"))
				s0._btn(Rect2(bx + 130, by, 64, 26), "Replace" if yi != null else "Upload", "fnartup", sl[0])
				if yi != null: s0._btn(Rect2(bx + 198, by, 56, 26), "Clear", "fnartclr", sl[0])
				col += 1
				if col >= 4: col = 0; row += 1
			if col > 0: row += 1
	s0.say(bmsg, Color("#9ae07a"))   # on the window's bottom line, like every page's


func act(s0, a: String, arg) -> void:
	match a:
		"fnpage": page = arg; backups = list_backups()
		"fnartclr": YourArt.clear(str(arg)); bmsg = "Back to the game's own picture."
		"fnartup":
			var fd := FileDialog.new(); fd.access = FileDialog.ACCESS_FILESYSTEM; fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
			fd.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Images"]); fd.use_native_dialog = true; fd.title = "Pick an image"
			var key := str(arg)
			fd.file_selected.connect(func(f): bmsg = YourArt.put(key, f); fd.queue_free())
			fd.canceled.connect(func(): fd.queue_free())
			g.add_child(fd); fd.popup_centered(Vector2i(800, 600))
		"fnkey": waiting = arg; bmsg = ""
		"fnreset": reset_keys(); bmsg = "Every key is back where it started."
		"fnback":
			g.save_now()
			var nm := backup(int(arg)); backups = list_backups()
			bmsg = ("Backed up as " + nm) if nm != "" else "Nothing to back up yet."
		"fnfolder":
			DirAccess.make_dir_recursive_absolute(backup_dir())
			OS.shell_open(ProjectSettings.globalize_path(backup_dir()))
		"fnrestore":
			if restore(str(arg), g.slot):
				bmsg = "Restored. Loading it…"
				s0.close(); g.continue_game(g.slot)


# ---------------------------------------------------------------- the weapon's reach on the ground

## how far each melee kind reaches [radius, half-angle]: game.gd `_player_fire` hits with this same table
const REACH := {"slash": [1.7, 1.1], "dagger": [1.3, 0.6], "hammer": [2.0, 1.2], "whip": [3.2, 0.35], "fist": [1.5, 0.8]}
const ARC_N := 20   # segments along the arc

var arc_a := 0.0        # how strongly the arc shows now, 0..1 (fades in and out)
var _arc_linger := 0.0  # seconds left showing it after your last melee swing
var arc_line := PackedVector3Array()   # the arc's middle line in world space, as last drawn (tests read it)
var arc_builds := 0     # how many times the mesh was rebuilt (tests read it)
var _arc_key := []      # [x, z, aim angle, R, half] it was last built for


static func _ra(k: String, def: float) -> float: return CombatFeel.num("reach_arc." + k, def)


## should the arc show now? Only in a fight (an awake foe near you) or just after a melee swing, never while you
## swim, ride, sit in a boat or coach, or have a page open. The setting "reach" turns it off.
func _arc_want(p, w) -> bool:
	if w == null or not REACH.has(str(w.get("pat", ""))): return false
	if Settings.S.get("reach", true) == false: return false
	if g.in_title or g.over or g.dying >= 0.0 or _ui_open(): return false
	if p.swim and _ra("hide_swim", 1.0) > 0.0: return false
	if g.mounts != null and g.mounts.riding(): return false
	if g.transport != null and g.transport.busy(): return false
	if _arc_linger > 0.0: return true
	var fr := _ra("foe_r", 9.0)
	for e in g.enemies:
		if not is_instance_valid(e) or e.dormant or e.hp <= 0.0: continue
		var d := Vector2(e.x - p.x, e.z - p.z).length()
		if d < fr and (e.aggro or d < fr * _ra("near_k", 0.5)): return true
	return false


func _ui_open() -> bool:
	for k in ["stations", "talk_ui", "inv", "craft", "forge_ui", "realm_ui", "book", "worldmap", "elev_ui"]:
		var n = g.get(k)
		if n != null and n is CanvasItem and n.visible: return true
	return false


## the ground height under a point, as the arc should lie on it
func _arc_y(x: float, z: float) -> float:
	return Wild.gy(x, z) if g.in_wild else 0.0


func _arc_tick(dt: float) -> void:
	var p = g.player
	var w = p.weapons[p.cur] if p.weapons.size() > p.cur else null
	if p.swing > 0.0 or p.lswing > 0.0: _arc_linger = _ra("linger_s", 1.2)
	else: _arc_linger = maxf(0.0, _arc_linger - dt)
	var want := _arc_want(p, w)
	if want: arc_a = minf(1.0, arc_a + dt / maxf(0.01, _ra("fade_in_s", 0.15)))
	else: arc_a = maxf(0.0, arc_a - dt / maxf(0.01, _ra("fade_out_s", 0.5)))
	if arc_a <= 0.0 or w == null or not REACH.has(str(w.get("pat", ""))):
		if arc: arc.visible = false
		_arc_key = []   # built afresh when it shows again (the ground may have changed under the same spot)
		if w == null or not REACH.has(str(w.get("pat", ""))): arc_a = 0.0
		return
	if arc == null:
		arc = MeshInstance3D.new(); arc.mesh = ImmediateMesh.new(); var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.cull_mode = BaseMaterial3D.CULL_DISABLED
		arc.material_override = m; arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(arc)
	var R: float = REACH[w.pat][0] * p.w_area(w) * float(w.get("slash_mul", 1.0)); var half: float = REACH[w.pat][1]
	(arc.material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, _ra("alpha", 0.45) * arc_a)
	arc.visible = true
	var A: Vector3 = p.aim_dir(); var a0 := atan2(A.z, A.x)
	# rebuilt only when you have moved, turned or changed weapon; otherwise only its strength changes
	if _arc_key.size() == 5 and Vector2(p.x - _arc_key[0], p.z - _arc_key[1]).length() < 0.02 \
			and absf(angle_difference(a0, _arc_key[2])) < 0.01 and absf(R - _arc_key[3]) < 0.001 and absf(half - _arc_key[4]) < 0.001: return
	_arc_key = [p.x, p.z, a0, R, half]
	arc_builds += 1
	var RA: Dictionary = CombatFeel.D().get("reach_arc", {})
	var col := Color(str(RA.get("colour", "#e4cf9c"))); var edge := Color(str(RA.get("edge", "#1e140c")))
	var y0 := _arc_y(p.x, p.z); var lift := _ra("lift", 0.06); var end_fade := _ra("end_fade", 0.18)
	arc.position = Vector3(p.x, y0, p.z); arc.rotation = Vector3.ZERO
	# a pale line between two soft dark bands, so it reads on sunlit grass and on a dark floor alike; every edge
	# fades to nothing, and so do the ends. Each point sits on the ground. bands: [offset from R, strength], the
	# middle one is the pale line
	var bands: Array = RA.get("bands", [[-0.22, 0.0], [-0.11, 0.7], [-0.05, 1.0], [0.01, 0.7], [0.12, 0.0]])
	var mid: int = bands.size() >> 1
	var rings := []
	for k in bands.size(): rings.append([R + float(bands[k][0]), float(bands[k][1]), col if k == mid else edge])
	var im := arc.mesh as ImmediateMesh; im.clear_surfaces(); im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	arc_line.clear()
	for i in ARC_N + 1:
		var f := float(i) / ARC_N; var a := a0 - half + 2.0 * half * f
		var endk := smoothstep(0.0, end_fade, minf(f, 1.0 - f))
		var row := []
		for r in rings:
			var rr: float = r[0]
			var vx: float = p.x + cos(a) * rr; var vz: float = p.z + sin(a) * rr
			var rc: Color = r[2]
			row.append([Vector3(vx - p.x, _arc_y(vx, vz) + lift - y0, vz - p.z), Color(rc.r, rc.g, rc.b, float(r[1]) * endk)])
		pts.append(row)
		arc_line.append(arc.position + (row[mid][0] as Vector3))
	for i in ARC_N:
		for j in rings.size() - 1:
			var q := [pts[i][j], pts[i + 1][j], pts[i + 1][j + 1], pts[i][j], pts[i + 1][j + 1], pts[i][j + 1]]
			for v in q:
				im.surface_set_color(v[1]); im.surface_add_vertex(v[0])
	im.surface_end()


func _process(dt: float) -> void:
	if g == null or g.player == null: return
	_load_tick(dt)
	_arc_tick(dt)
