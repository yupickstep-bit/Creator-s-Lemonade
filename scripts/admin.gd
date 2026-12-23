extends PanelContainer
## The admin menu (owner asked, 20 Dec 2026): Pause -> "Enter a code" -> type admin. For testing the game: take any item
## or material, top yourself up, set the time and the weather, open and break gates, travel anywhere, and move the war of
## the Yornlands along.
## Security: this is a fixed list of approved game actions. Nothing typed here is ever run: the code box is only compared
## with the word "admin", and the item search only filters the list. Every button calls one named action in run().

var g
var tabs: TabContainer
var note: Label
var items: ItemList
var item_kind: OptionButton
var item_rar: OptionButton
var item_find: LineEdit
var item_fl: SpinBox
var mats: ItemList
var mat_n: SpinBox
var shown: Array = []      # what the item list shows: [kind, key]

const KINDS := ["Weapons", "Armour", "Trinkets", "Gems"]
const TIMES := [["Dawn", 0.02], ["Noon", 0.25], ["Dusk", 0.48], ["Midnight", 0.75]]
const WEATHER := ["clear", "rain", "snow", "ash", "dust"]
const FLOORS := [1, 5, 10, 20, 25, 50, 75, 100]


func _init() -> void:
	visible = false
	custom_minimum_size = Vector2(760, 560)
	var sb := StyleBoxFlat.new(); sb.bg_color = Color("#1a120c"); sb.border_color = Color("#8a6a3a"); sb.set_border_width_all(2)
	sb.set_content_margin_all(16)
	add_theme_stylebox_override("panel", Art.panel_box() if Art.panel_box() != null else sb)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8); add_child(v)
	var top := HBoxContainer.new(); v.add_child(top)
	var t := Label.new(); t.text = "Admin"; t.add_theme_font_size_override("font_size", 28); t.add_theme_color_override("font_color", Color("#ffcf6a"))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(t)
	var close := Button.new(); close.text = "Close"; close.custom_minimum_size.x = 110; close.pressed.connect(func(): visible = false; g.settings_ui.open_pause()); top.add_child(close)
	tabs = TabContainer.new(); tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(tabs)
	_items_tab(); _mats_tab(); _you_tab(); _world_tab(); _travel_tab(); _yorn_tab()
	note = Label.new(); note.add_theme_color_override("font_color", Color("#9fe08a")); note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 720; v.add_child(note)


func open() -> void:
	visible = true; note.text = "Every button here is one of a fixed set of test actions."
	_fill_items(); _fill_mats()


func _page(name: String) -> VBoxContainer:
	var sc := ScrollContainer.new(); sc.name = name; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; tabs.add_child(sc)
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 8); sc.add_child(v)
	return v


func _row(par: Control) -> HFlowContainer:   # (what doesn't fit goes on the next line)
	var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 8); h.add_theme_constant_override("v_separation", 8); par.add_child(h)
	return h


func _btn(par: Control, text: String, act: String, arg = null) -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size = Vector2(0, 34); b.pressed.connect(run.bind(act, arg)); par.add_child(b)
	return b


func _head(par: Control, text: String) -> void:
	var l := Label.new(); l.text = text; l.add_theme_color_override("font_color", Color("#e8c070")); par.add_child(l)


# ---------------------------------------------------------------- the pages

func _items_tab() -> void:
	var v := _page("Items")
	var h := _row(v)
	item_kind = OptionButton.new(); for k in KINDS: item_kind.add_item(k)
	item_kind.item_selected.connect(func(_i): _fill_items()); h.add_child(item_kind)
	item_rar = OptionButton.new(); for i in 8: item_rar.add_item(DB.RN[i])
	h.add_child(item_rar)
	var fl := Label.new(); fl.text = "Floor"; h.add_child(fl)
	item_fl = SpinBox.new(); item_fl.min_value = 1; item_fl.max_value = 100; item_fl.value = 10; h.add_child(item_fl)
	item_find = LineEdit.new(); item_find.placeholder_text = "search names"; item_find.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_find.text_changed.connect(func(_t): _fill_items()); h.add_child(item_find)
	items = ItemList.new(); items.custom_minimum_size = Vector2(700, 300); items.select_mode = ItemList.SELECT_MULTI; v.add_child(items)
	var b := _row(v)
	_btn(b, "Take selected", "items_sel"); _btn(b, "Take everything shown", "items_all")
	var tip := Label.new(); tip.text = "Your pack first; what doesn't fit goes to the Vault."; tip.add_theme_color_override("font_color", Color("#a89a86")); b.add_child(tip)


func _mats_tab() -> void:
	var v := _page("Materials")
	mats = ItemList.new(); mats.custom_minimum_size = Vector2(700, 330); mats.select_mode = ItemList.SELECT_MULTI; v.add_child(mats)
	var b := _row(v)
	var nl := Label.new(); nl.text = "How many"; b.add_child(nl)
	mat_n = SpinBox.new(); mat_n.min_value = 1; mat_n.max_value = 999; mat_n.value = 20; b.add_child(mat_n)
	_btn(b, "Take selected", "mats_sel"); _btn(b, "Take some of every material", "mats_all")


func _you_tab() -> void:
	var v := _page("You")
	var a := _row(v)
	_btn(a, "Heal and refill", "heal"); _btn(a, "+10,000 coins", "coins"); _btn(a, "+10 potions", "potions")
	var b := _row(v)
	_btn(b, "+1 level", "level", 1); _btn(b, "+10 levels", "level", 10); _btn(b, "All climbing and travel gear", "gear")
	var c := _row(v)
	_btn(c, "Show what monsters think (state, attack, poise, hit area)", "minds")
	var d := _row(v)
	_btn(d, "Power EXP +%s" % preload("res://scripts/powers_ui.gd").n0(int(Powers.tn("admin_xp", 50000.0))), "power_xp"); _btn(d, "Unlock all powers", "powers_all"); _btn(d, "Forget all powers", "powers_none")


func _world_tab() -> void:
	var v := _page("World")
	_head(v, "Time of day")
	var a := _row(v)
	for t in TIMES: _btn(a, t[0], "time", t[1])
	_head(v, "Weather (held until you pick Let it change)")
	var b := _row(v)
	for w in WEATHER: _btn(b, w.capitalize(), "weather", w)
	_btn(b, "Let it change", "weather", "")
	_head(v, "Gates (out in the wild lands)")
	var c := _row(v)
	for r in ["E", "D", "C", "B", "A", "S"]: _btn(c, "Open a %s gate here" % r, "gate", r)
	var d := _row(v)
	_btn(d, "Break the nearest gate", "gate_break"); _btn(d, "Close every gate", "gate_clear")


func _travel_tab() -> void:
	var v := _page("Travel")
	var a := _row(v)
	_btn(a, "Aldmoor", "go_town"); _btn(a, "Outside Aldmoor's gate", "go_wild")
	_head(v, "The kingdoms")
	var b := _row(v); var n := 0
	for id in Realms.K:
		if id == "aldmoor": continue
		_btn(b, str(Realms.K[id].get("name", id)), "go_realm", id); n += 1
		if n % 4 == 0: b = _row(v)
	_head(v, "The Depths")
	var c := _row(v)
	for f in FLOORS: _btn(c, "Floor %d" % f, "go_floor", f)


func _yorn_tab() -> void:
	var v := _page("Yornlands"); var n := 0
	_head(v, "Travel to a stronghold")
	var a := _row(v)
	for id in YornWar.D().holds:
		if n > 0 and n % 5 == 0: a = _row(v)
		_btn(a, YornWar.hold_name(id), "yo_go", id); n += 1
	_head(v, "The stronghold you stand in")
	var b := _row(v)
	for k in YornWar.KS: _btn(b, "Give it to %s" % YornWar.kd(k).n, "yo_take", k)
	_btn(b, "Empty it", "yo_take", ""); _btn(b, "Send a war band", "yo_band"); _btn(b, "Send a raid of beasts", "yo_raid")
	_head(v, "Near you, up on the plateaus")
	var c := _row(v)
	_btn(c, "A young cocoon", "yo_cocoon", 0.0); _btn(c, "One about to open", "yo_cocoon", 0.98)
	_btn(c, "The travelling merchant", "yo_find", "merchant"); _btn(c, "An old blade in the rubble", "yo_find", "rumour")
	_head(v, "Wake a Great Beast near you")
	var d := _row(v)
	for id in YornWar.D().beasts: _btn(d, str(YornWar.beast_d(id).n), "yo_beast", id)
	_head(v, "What the two crowns think of you")
	var e := _row(v)
	for k in YornWar.KS:
		for q in [25, -25]: _btn(e, "%s %+d" % [YornWar.kd(k).n, q], "yo_st", [k, q])
	_btn(e, "Send hunters after me", "yo_hunt")
	_head(v, "The war itself (it goes on by itself, a step a minute)")
	var f := _row(v)
	for r in [["One step", 1], ["A day of it", YornWar.days(1.0)], ["Ten days", YornWar.days(10.0)]]: _btn(f, r[0], "yo_step", r[1])
	_btn(f, "Latest news", "yo_step", 0)


func _fill_items() -> void:
	if items == null: return
	items.clear(); shown = []
	var q := item_find.text.strip_edges().to_lower()
	var L: Array = []
	match item_kind.selected:
		0: for w in DB.WEAPONS: L.append(["atk", str(w.name), "%s  (%s)" % [w.name, str(w.get("pat", ""))]])
		1: for k in DB.IT.ARMS: L.append(["arm", k, str(DB.IT.ARMS[k].n)])
		2: for k in DB.IT.TRKS: L.append(["trk", k, str(DB.IT.TRKS[k].n)])
		3: L.append(["gem", "", "A gem (of the rarity chosen)"])
	for e in L:
		if q != "" and not q in str(e[2]).to_lower(): continue
		items.add_item(e[2]); shown.append(e)


func _fill_mats() -> void:
	if mats == null or g == null: return
	mats.clear()
	for m in g.craft.MATS: mats.add_item("%s   (have %d)" % [m.n, int(g.player.mats.get(m.id, 0))])


# ---------------------------------------------------------------- the approved actions

func _give(it: Dictionary) -> void:
	var p = g.player
	if p.bag.size() < p.BAGMAX: p.bag.append(it)
	else: g.vault.append(it)


func _make(e: Array) -> Dictionary:
	var rar := item_rar.selected; var fl := int(item_fl.value)
	match e[0]:
		"atk": return DB.make_weapon(DB.weapon_by_name(e[1]), fl, rar)
		"arm", "trk": return DB.make_gear(e[0], rar, fl, e[1])
		_: return DB.make_gem(rar)


func run(act: String, arg = null) -> void:
	var p = g.player
	match act:
		"items_sel", "items_all":
			var idx: Array = items.get_selected_items() if act == "items_sel" else range(shown.size())
			for i in idx: _give(_make(shown[i]))
			say("%d item(s) given." % idx.size())
		"mats_sel", "mats_all":
			var idx2: Array = mats.get_selected_items() if act == "mats_sel" else range(g.craft.MATS.size())
			var got := 0
			for i in idx2: got += g.craft.add_mat(g.craft.MATS[i].id, int(mat_n.value))
			_fill_mats(); say("%d material(s) put in your Pouch." % got)
		"heal":
			p.hp = p.max_hp; p.stam = 100.0; p.mana = 100.0; p.exh = false
			say("Healed and refilled.")
		"coins": p.coins += 10000; say("+10,000 coins.")
		"potions": p.potions += 10; say("+10 potions.")
		"level":
			for i in int(arg):
				var K := Skills.sk(g)
				Skills.give_xp(g, maxf(0.0, float(Skills.xp_need(int(K.L))) - float(K.xp)) + 1.0)
			say("Level %d." % int(Skills.sk(g).L))
		"gear":
			var n := 0
			for id in p.mv.GEAR: if p.mv.give(id): n += 1
			say("%d pieces of gear added (equip them on the Movement page)." % n)
		"minds":
			g.mind.debug = not g.mind.debug
			say("What monsters think is %s." % ("shown over their heads, their hit areas on the ground" if g.mind.debug else "hidden again"))
		"power_xp": g.powers.earn(int(Powers.tn("admin_xp", 50000.0))); say("%s Power EXP in your purse." % g.powers.ui.n0(g.powers.purse()))
		"powers_all":
			for id in Powers.IDS: g.powers.S().own[id] = 5
			g.powers.touched(); say("All %d powers are yours, at their highest rank. Equip them on the Powers page." % Powers.IDS.size())
		"powers_none": g.prog.erase("powers"); g.powers.reset(); say("Every power is forgotten. Your purse starts again with a share of the EXP you have earned.")
		"time": g.sky.tod = float(arg); say("The time is set.")
		"weather": g.sky.force_wx = str(arg); say("Weather: %s." % (str(arg) if str(arg) != "" else "left to change on its own"))
		"gate":
			if not g.in_wild or g.in_cave: say("Gates open out in the wild lands: travel there first."); return
			var Q: Dictionary = g.gates.debug_spawn(str(arg))
			say("A %s gate opens beside you." % str(arg) if not Q.is_empty() else "No gate could open here.")
		"gate_break":
			var best = null; var bd := INF
			for q in g.gates.open_gates():
				var d := Vector2(float(q.x) - p.x, float(q.z) - p.z).length()
				if d < bd: bd = d; best = q
			if best == null: say("No gate is open."); return
			g.gates.break_gate(best); say("The nearest gate breaks.")
		"gate_clear":
			var n2 := 0
			for q in g.gates.open_gates().duplicate(): g.gates.close_gate(q, "admin"); n2 += 1
			say("%d gate(s) closed." % n2)
		"go_town": visible = false; g.settings_ui.resume(); g.enter_town(false); say("")
		"go_wild": visible = false; g.settings_ui.resume(); g.enter_wild()
		"go_realm":
			var k: Dictionary = Realms.K[str(arg)]
			visible = false; g.settings_ui.resume()
			g.enter_wild(Vector2(float(k.x), float(k.get("z0", k.z)) + 26.0))
		"go_floor":
			visible = false; g.settings_ui.resume()
			g.floor_n = int(arg); g.start_floor()
		"yo_go":
			var to := YornWar.at(str(arg)); var G := YornHolds.gates(str(arg))
			if not G.is_empty(): to = (G[0] as Vector2).move_toward(to, 4.0)
			visible = false; g.settings_ui.resume(); g.enter_wild(to)
		"yo_step":
			for i in int(arg): YornWar.step(g.yorn.war())
			if int(arg) > 5: YornWar.shout.clear()
			g.yorn.clock()
			var L := YornWar.news(g.yorn.war(), 1); say("No news yet." if L.is_empty() else "%s: %s" % L[0])
		"yo_st":
			YornWar.add_standing(g.yorn.war(), arg[0], arg[1])
			say("In %s you are %s now (%d)." % [YornWar.kd(arg[0]).n, YornWar.standing_name(g.yorn.war(), arg[0]), YornWar.standing(g.yorn.war(), arg[0])])
		"yo_take", "yo_band", "yo_raid", "yo_cocoon", "yo_find", "yo_beast", "yo_hunt": _yorn(act, arg)


## what needs you to stand up there
func _yorn(act: String, arg) -> void:
	var p = g.player; var Y: Dictionary = g.yorn.war(); var id := YornHolds.at(p.x, p.z)
	if not g.in_wild or g.in_cave or not g.yorn.in_land: say("That happens up on the plateaus of the Yornlands: travel to a stronghold first."); return
	var spot := YornWar.open_near(p.x, p.z, 20.0, 60.0) if act in ["yo_cocoon", "yo_beast"] else Vector2.ZERO
	if spot == Vector2.INF: say("No open ground near here."); return
	match act:
		"yo_take":
			if id == "" or YornWar.is_cap(id): say("Stand in one of the eight outposts: a capital never falls."); return
			if str(arg) == "": YornWar.leave(Y, id, "abandon", 2.0)
			else: YornWar.take(Y, id, str(arg))
			say(str(YornWar.news(Y, 1)[0][1]))
		"yo_band": say("A war band is on its way to %s." % YornWar.hold_name(id) if id != "" and g.yorn.troops.band(id) else "No war band can come here now.")
		"yo_raid": say("%d beasts are coming." % g.shattered.raid(p.x, p.z, 8, Wild.level_at(p.x, p.z)))
		"yo_cocoon": YornWar.lay(Y, spot, "common", float(arg)); say("A cocoon stands %d m from you: it is on your map." % int(spot.distance_to(Vector2(p.x, p.z))))
		"yo_find": say("It is near you: look for the gold dot on the small map." if g.yorn.find(str(arg)) else "No place for it out of your sight. Turn round and try again.")
		"yo_beast":
			g.yorn.beasts.clear(); Y.b = null; YornWar.beast_live = false
			YornWar.hatch(Y, {"k": "common", "x": spot.x, "z": spot.y}, str(arg)); say("%s is loose, %d m from you." % [YornWar.beast_d(arg).n, int(spot.distance_to(Vector2(p.x, p.z)))])
		"yo_hunt":
			var sent := false
			for k in YornWar.KS: if YornWar.hostile(Y, k) and g.yorn.troops.hunt(k): sent = true
			say("Three hunters are after you." if sent else "Nobody hunts you: a crown sends hunters when you stand at -25 or lower with it, and only onto its own land.")


func say(t: String) -> void:
	if note: note.text = t


func _process(_dt: float) -> void:
	if visible and get_parent() is Control: position = ((get_parent().size - size) / 2.0).floor()
