extends Control
## The town's station screens (ports of shopUI, sellUI, enchantUI, gambleUI, graceUI, bankUI and the
## Hall of Trophies), with the JS game's prices and odds. Opened with G at a station; Esc closes.

const GUPC := {6: 250, 7: 600, 8: 1200}
const UPCH := [0.7, 0.55, 0.4, 0.25, 0.12]
const POTION := {"cat": "potion", "name": "Healing Potion", "rar": 1}   # always the first thing in the merchant's stock
const PLAIN := ["Iron Sword", "Rusty Broadsword", "Rusty Saber", "Chipped Spear", "Plain Flail", "Rough Battleaxe"]   # the merchant's cheap melee weapon

var g
var font: Font
var mode := ""
var respec_sure := false
var tears_sure := false
var ring_sure := ""   # a wedding ring takes two clicks: it costs a beginner's whole purse
var buttons: Array = []
var hover := -1
var win := Rect2()   # the window as it is drawn now (UIKit.fit_rect)
var fit_h := {}      # how tall what each page showed last frame was
var fit_y := -1.0    # where the window's top stands, once that has settled, while the page is open
var sel = null           # {"src", "i"} of the picked item
var msg := ""
var msg_c := Color("#ffcf8a")
var wsel := 0           # the Wand Shop's anvil: which wand you're working on
var rst_read := ""        # the place whose writings you're reading (scripts/structs.gd)
var jf := "all"           # the Discovery Journal's filter
var jt := "places"        # and its tab: places, exp, writ, realm (Part 38)
var rx_place := ""        # the place being restored or traded at
var tshop := {}          # the town shop or inn you're at (scripts/roads.gd)
var tab := "buy"         # the merchant has buy / sell / reforge
var bsel: Array = [null, null]   # the breeding pen: the two creatures picked
var lin_id = null                # whose lineage is shown
var born = null                  # the last young one born here: {id, msg}


func _ready() -> void:
	font = UIFont.body()
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func open(m: String) -> void:
	mode = m; fit_y = -1.0; sel = null; msg = ""; tab = "wands" if m == "wands" else ("sbuy" if m in ["wsmith", "armorer"] else ("horse" if m == "stable" else "buy")); tears_sure = false; respec_sure = false; ring_sure = ""
	visible = true; mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	visible = false; mouse_filter = Control.MOUSE_FILTER_IGNORE
	if g.player.mv: g.player.mv.caravan_shop = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	g.player.recompute(); g.save_now()


func _process(_dt: float) -> void:
	if visible: queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_ESCAPE, KEY_E, KEY_G]:
		close(); get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- prices (port of shopF, price, modVal, sellVal, gupCost, lvCost)

func shop_f() -> float:
	var P: float = max(1, g.best_floor)
	return (3.5 + 1.6 * P) / 5.1 * 2.0


func mod_val(it: Dictionary) -> float:
	var m := DB.mod_of(it)
	if m.is_empty(): return 0.0
	if it.cat == "atk": return float(m.get("dmg", 0.0)) + float(m.get("spd", 0.0)) + float(m.get("area", 0.0)) + float(m.get("crit", 0.0)) * 2.0
	return float(m.get("p", 0.0))


## what the merchant asks: Charisma makes it cheaper (rChaF); selling goes by the full value
func price(it: Dictionary) -> int:
	return roundi(base_price(it) * Skills.cha_f(g))


func base_price(it: Dictionary) -> float:
	if it.get("cat", "") == "potion": return 24.0 * shop_f()
	return (14.0 + 20.0 * pow(it.rar + 1, 1.75)) * shop_f() * (1.0 + mod_val(it))


func sell_val(it: Dictionary) -> int: return roundi(base_price(it) * 0.3)
func reforge_cost(it: Dictionary) -> int: return roundi(price(it) * 0.25) + 5
func gup_cost(n: int) -> int: return roundi(GUPC[n] * sqrt(shop_f()) / 10.0) * 10
func ench_cost(it: Dictionary) -> int: return roundi(40 + g.best_floor * 12 + it.rar * 25)
func max_ench(it: Dictionary) -> int: return 3 if it.rar >= 3 else 2


## a fresh stock for the merchant: a potion, a plain cheap melee weapon, 5-6 more items (no two of the same kind),
## maybe a gem (port of makeStock)
func make_stock() -> Array:
	var f: int = max(1, g.best_floor)
	var st: Array = [POTION.duplicate()]
	var plain: Array = DB.WEAPONS.filter(func(w): return int(w.rar) == 0 and str(w.name) in PLAIN)
	var kinds := {}
	if not plain.is_empty(): st.append(DB.make_weapon(plain.pick_random(), f, 0)); kinds[_kind(st[-1])] = true
	var n := 5 + (1 if randf() < 0.5 else 0)
	for k in n:
		var it: Dictionary = {}
		for tries in 6:   # "Runed Legwraps" and "Worn Runed Legwraps" side by side: roll again
			it = DB.make_item(DB.roll_rar(0.3 + f * 0.04, f), f)
			if not kinds.has(_kind(it)): break
		kinds[_kind(it)] = true
		st.append(it)
	if f >= 5 and randf() < 0.7: st.append(DB.make_gem(DB.roll_rar(0.3 + f * 0.04, f, 1)))
	return st


## what kind of thing an item is, for telling two of a kind apart in a stock (an armor or trinket's base, a weapon's name)
func _kind(it: Dictionary) -> String:
	var B = it.get("bases")
	return str(B[0]) if B is Array and not B.is_empty() else str(it.get("name", ""))


# ---------------------------------------------------------------- your items

func _my_items() -> Array:
	var L: Array = []
	var p = g.player
	for i in p.weapons.size():
		if not p.weapons[i].get("fist", false): L.append({"src": "hand", "i": i, "it": p.weapons[i]})
	p.ensure_hot()
	for i in 9:
		if p.hot[i] != null and not p.weapons.has(p.hot[i]): L.append({"src": "hot", "i": i, "it": p.hot[i]})
	for i in p.sack.size(): L.append({"src": "sack", "i": i, "it": p.sack[i].it})
	for i in p.bag.size(): L.append({"src": "bag", "i": i, "it": p.bag[i]})
	return L


func _sel_item():
	if sel == null: return null
	var p = g.player
	match sel.src:
		"hand": return p.weapons[sel.i] if sel.i < p.weapons.size() and not p.weapons[sel.i].get("fist", false) else null
		"hot": return p.hot[sel.i] if sel.i < p.hot.size() else null
		"sack": return p.sack[sel.i].it if sel.i < p.sack.size() else null
		"bag": return p.bag[sel.i] if sel.i < p.bag.size() else null
	return null


func _remove_sel() -> void:
	var p = g.player
	match sel.src:
		"hand": p.take_hand(sel.i)
		"hot": p.hot[sel.i] = null; p.sync_hands()
		"sack": p.sack.remove_at(sel.i)
		"bag": p.bag.remove_at(sel.i)
	sel = null


## what you buy goes to your pack, but a weapon goes straight into an empty right hand (after a death you have only your fists)
func take_home(it: Dictionary) -> void:
	var p = g.player
	p.ensure_hot()
	if it.cat == "atk" and p.hot[p.hsel] == null: p.hold(it); p.recompute()
	else: p.bag.append(it)


func _replace_sel(it: Dictionary) -> void:
	var p = g.player
	match sel.src:
		"hand": p.replace_hand(sel.i, it)
		"hot": p.hot[sel.i] = it; p.sync_hands()
		"sack": p.sack[sel.i].it = it
		"bag": p.bag[sel.i] = it


func say(t: String, c := Color("#ffcf8a")) -> void:
	msg = t; msg_c = c


# ---------------------------------------------------------------- drawing

func _txt(p: Vector2, s: String, size: int, c: Color, center := false) -> void:
	s = Final.keys(s)
	if center: p.x -= UIFont.at(size).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	UIKit.note(self, p, s, size)
	UIFont.text(self, p, s, size, c, 4, 0.8)


func _wrap(p: Vector2, s: String, size: int, c: Color, w: float) -> float:
	var y := p.y
	for ln in UIKit.wrap_lines(Final.keys(s), w, size): _txt(Vector2(p.x, y), ln, size, c); y += size + 5
	return y


func _btn(r: Rect2, label: String, act: String, arg = null, on := true, hot := false) -> void:
	var i := buttons.size()
	buttons.append({"rect": r, "act": act, "arg": arg, "on": on})
	UIKit.button(self, r, label, on, hot, hover == i and on, 14)


func _draw() -> void:
	if not visible: return
	buttons = []
	var V := size
	draw_rect(Rect2(Vector2.ZERO, V), Color(0, 0, 0, 0.5))
	# the window is as tall as what its page showed last frame; the page lays itself out in all it may take on this screen
	var page: String = "base_" + g.base.ui if mode == "base" and UIKit.is_fit("base_" + g.base.ui) else mode
	win = UIKit.fit_rect(page, V, fit_h.get(page, 0.0), fit_y)
	var most := Rect2(win.position, Vector2(win.size.x, V.y - 80.0))
	var L := Rect2(most.position, Vector2(maxf(most.size.x, UIKit.fit_least(page)), most.size.y))
	UIKit.panel(self, win)
	var x := win.position.x + 24; var y := win.position.y + 36
	_txt(Vector2(win.end.x - 24 - _coins_w(), y), _coins(), 18, Color("#f6cf4e"))
	UIKit.shrink_begin(self, most)   # a page too big for a small screen is drawn smaller to stay inside its panel
	# laid out wider than the window, all of that width is to fit, not just as far as its lines go: letters come in whole pixels, so a line can end a little further on
	if L.size.x > most.size.x: UIKit._grow(self, Rect2(L.position, Vector2(L.size.x, 1.0)))
	match mode:
		"shop": _draw_shop(L, x, y)
		"enchant": _draw_enchant(L, x, y)
		"gamble": _draw_gamble(L, x, y)
		"grace": _draw_grace(L, x, y)
		"bank": _draw_bank(L, x, y)
		"trophies": _draw_trophies(L, x, y)
		"stairs": _draw_stairs(L, x, y)
		"wands": _draw_wands(L, x, y)
		"wsmith", "armorer": _draw_smith(L, x, y)
		"move": _draw_move(L, x, y)
		"stable": _draw_stable(L, x, y)
		"trn": g.transport.draw(self, L, x, y)
		"gate": g.gates.draw(self, L, x, y)
		"people": _draw_people(L, x, y)
		"church": _draw_church(L, x, y)
		"housing": _draw_housing(L, x, y)
		"tshop": _draw_tshop(L, x, y)
		"rstlore": _draw_rstlore(L, x, y)
		"discover": _draw_discover(L, x, y)
		"vbook": g.vast.draw_book(self, L, x, y)
		"rgod": g.wyrm.draw_god(self, L, x, y)
		"lamp": g.king.draw(self, L, x, y)
		"story": g.story.draw_dlg(self, L, x, y)
		"base": g.base.draw(self, L, x, y)
		"creative": g.myth.draw_creative(self, L, x, y)
		"options": g.final.draw(self, L, x, y)
		"blade": g.blades.draw(self, L, x, y)
		"satan": g.deep.draw(self, L, x, y)
		"skills": g.spec.draw(self, L, x, y)
		"powers": g.powers.ui.draw(self, L, x, y)
		"hire": g.world2.draw_hire(self, L, x, y)
		"storylines": g.story.draw_page(self, L, x, y)
		"kingdom": g.story.draw_kd(self, L, x, y)
		"yruler": g.yorn.court.draw(self, L, x, y)
		"dvaltar": g.div.draw(self, L, x, y)
		"dreamask": _draw_dreamask(L, x, y)
		"cart": _draw_cart(L, x, y)
		"rxask": _draw_rxask(L, x, y)
		"rxrest": _draw_rxrest(L, x, y)
		"rxtrade": _draw_rxtrade(L, x, y)
		"inn": _draw_inn(L, x, y)
		"lemon", "lemon_rum", "lemon_info": g.lemon.draw(self, L, x, y)
	var E := UIKit.shrink_end(self, most)
	var h := E.end.y - win.position.y if E.has_area() else 0.0   # remembered: _process redraws every frame, so the box fits on the next
	if absf(h - float(fit_h.get(page, 0.0))) > 0.5: fit_h[page] = h
	elif fit_y < 0.0: fit_y = win.position.y
	var room := win.size.x - 48.0
	var z := UIKit.fit_size(msg, room, 16)
	if msg != "": _txt(Vector2(win.get_center().x, win.end.y - 18), UIKit.cut(msg, room, z), z, msg_c, true)
	if msg == "" or UIKit.measure(msg, z) < room - 176.0: _txt(Vector2(win.position.x + 24, win.end.y - 18), "{key:esc} to leave", 12, Color(1, 1, 1, 0.4))   # (a long message takes the whole line)


## what a page's top right corner says you have (the Powers page: Power EXP), and how wide that is
func _coins() -> String: return "%d coins" % g.player.coins if mode != "powers" else g.powers.ui.n0(g.powers.purse()) + " Power EXP"
func _coins_w() -> float: return UIKit.measure(_coins(), 18)


## how far right a page's top line may run: up to your coins
func head_end() -> float:
	return win.position.x + (win.size.x - 40.0 - _coins_w()) / UIKit.drawing(self).get_scale().x


## a page's title, and a few words about it on the same line, or under it where there is no room before your coins.
## Returns the baseline of the last line, to go on from.
func title(R: Rect2, x: float, y: float, s: String, size: int, c: Color, about := "", az := 13, ac := Color("#a8a2b4")) -> float:
	_txt(Vector2(x, y), s, size, c)
	if about == "": return y
	about = Final.keys(about)   # (measured as it will be read)
	var ax := x + UIKit.measure(s, size) + 16.0
	if ax + UIKit.measure(about, az) <= head_end(): _txt(Vector2(ax, y), about, az, ac); return y
	return _wrap(Vector2(x, y + 22), about, az, ac, R.size.x - 48.0) - az - 5.0


## a page's tabs on its title's line, narrower where your coins leave less room
func _head_tabs(tx: float, y: float, tabs: Array) -> void:
	var w := minf(148.0, (head_end() - tx) / tabs.size())
	for T in tabs: _btn(Rect2(tx, y - 21, w - 8.0, 27), T[1], "tab", T[0], true, tab == T[0]); tx += w


## a heading that fits the room left of the coins in the corner: smaller, then cut, if it must
func _head(x: float, y: float, s: String, size: int, c: Color) -> void:
	var room := head_end() - x
	var z := UIKit.fit_size(s, room, size, 16)
	_txt(Vector2(x, y), UIKit.cut(s, room, z), z, c)


## how wide a full-width line of text in a menu may run
func _wrap_w(R: Rect2) -> float:
	return minf(1000.0, R.size.x - 60)


## your items on the right, to pick one
func _picker(R: Rect2, title: String, filter := "") -> void:
	var x0 := R.end.x - 470.0; var y0 := R.position.y + 70
	_txt(Vector2(x0, y0), title, 16, Color("#f6cf4e"))
	var L := _my_items()
	if filter != "": L = L.filter(func(e): return e.it.cat == filter)
	var cs := 42.0
	for k in L.size():
		var e: Dictionary = L[k]
		var r := Rect2(x0 + (k % 10) * (cs + 4), y0 + 12 + (k / 10) * (cs + 4), cs, cs)
		var is_sel: bool = sel != null and sel.src == e.src and sel.i == e.i
		ItemDraw.slot(self, e.it, r, is_sel, false)
		if e.src != "bag": draw_rect(Rect2(r.position, Vector2(6, 6)), Color("#9fe4ff") if e.src == "hand" else Color("#7de07d"))
		buttons.append({"rect": r, "act": "sel", "arg": {"src": e.src, "i": e.i}, "on": true})
	if L.is_empty(): _txt(Vector2(x0, y0 + 30), "Nothing here.", 14, Color("#8a8494"))
	_txt(Vector2(x0, y0 + 20 + maxi(1, int(ceil(L.size() / 10.0))) * (cs + 4) + 14), "blue corner: in your hands · green: worn or in your hotbar", 11, Color("#8a8494"))   # under the row, or under "Nothing here."


func _desc(it: Dictionary, x: float, y: float) -> float:
	_txt(Vector2(x, y), DB.full_name(it) if it.cat != "potion" else it.name, 17, ItemDraw.rc(it.rar)); y += 20
	if it.cat == "atk":
		_txt(Vector2(x, y), "%s · %d damage · %s" % [ItemArt.kind_name(it), roundi(g.player.w_dmg(it)), DB.RN[mini(it.rar, 9)]], 13, Color("#c9c4d4")); y += 18
		for k in it.get("ench", []): _txt(Vector2(x, y), "Enchant: " + DB.FXD[k].n, 13, Color(DB.FXD[k].c)); y += 18
	elif it.cat in ["arm", "trk"]:
		var bits: Array = []
		for k in it.s: bits.append(("%+d%% " % roundi(float(it.s[k]) * 100) if k in Player.PCT else "%+.*f " % [1 if k == "regen" else 0, float(it.s[k])]) + Player.STAT_NAMES[k])
		_txt(Vector2(x, y), ", ".join(bits), 13, Color("#c9c4d4")); y += 18
	elif it.cat == "potion":
		_txt(Vector2(x, y), "Heals 40% of your max HP ({key:potion} to drink)", 13, Color("#c9c4d4")); y += 18
	return y


func _draw_shop(R: Rect2, x: float, y: float) -> void:
	var p = g.player
	y = title(R, x, y, "Merchant", 24, Color("#f6cf4e"), '"Coins for wares, friend. I can reforge your gear too."', 14, Color("#c9c4d4")) + 30
	for t in [["buy", "Buy"], ["sell", "Sell"], ["reforge", "Reforge"]]:
		_btn(Rect2(x + ["buy", "sell", "reforge"].find(t[0]) * 110, y, 100, 30), t[1], "tab", t[0], true, tab == t[0])
	y += 50
	if tab == "buy":
		for k in g.stock.size():
			var it: Dictionary = g.stock[k]
			var r := Rect2(x + (k % 2) * 504, y + (k / 2) * 56, 44, 44); var at := r.position + Vector2(54, 18)
			ItemDraw.slot(self, it, r)
			_txt(at, UIKit.cut(DB.full_name(it) if it.cat != "potion" else "Healing Potion (you have %d)" % p.potions, 312, 15), 15, ItemDraw.rc(it.rar) if it.cat != "potion" else Color("#ff9a9a"))
			_txt(at + Vector2(0, 18), UIKit.cut(_short(it), 312, 12), 12, Color("#a8a2b4"))
			_btn(Rect2(r.position + Vector2(374, 7), Vector2(114, 30)), "%d coins" % price(it), "buy", k, p.coins >= price(it), true)
		_txt(Vector2(x, y + ceili(g.stock.size() / 2.0) * 56 + 22), "Gear is worn: a helmet, chestpiece, legs, boots, two rings, three trinkets and a shield.", 13, Color("#8a8494"))
	elif tab == "sell":
		_picker(R, "Pick an item to sell (the merchant pays 30%)")
		var it = _sel_item()
		if it != null:
			var yy := _desc(it, x, y)
			_btn(Rect2(x, yy + 10, 200, 34), "Sell for %d coins" % sell_val(it), "sell", null, true, true)
		var junk: Array = p.bag.filter(func(t): return t.rar <= 1)
		if not junk.is_empty():
			var jv := 0
			for t in junk: jv += sell_val(t)
			_btn(Rect2(x, y + 150, 400, 34), "Sell all Common and Uncommon in the pack (+%d)" % jv, "selljunk", null, true)
	else:
		_picker(R, "Pick an item to reforge (a new random modifier)")
		var it2 = _sel_item()
		if it2 != null and it2.cat != "shd":
			var yy2 := _desc(it2, x, y)
			_btn(Rect2(x, yy2 + 10, 220, 34), "Reforge (%d coins)" % reforge_cost(it2), "reforge", null, p.coins >= reforge_cost(it2), true)


func _short(it: Dictionary) -> String:
	match it.cat:
		"atk": return "%s · %d damage" % [ItemArt.kind_name(it), roundi(g.player.w_dmg(it))]
		"arm", "trk":
			var bits: Array = []
			for k in it.s: bits.append(("%+d%% " % roundi(float(it.s[k]) * 100) if k in Player.PCT else "%+.*f " % [1 if k == "regen" else 0, float(it.s[k])]) + Player.STAT_NAMES[k])
			return ", ".join(bits)
		"shd": return "a gemstone: teaches %s when set into a wand at the Wand Shop's anvil" % Wands.spell_of(it)[0]
		"potion": return "heals 40% of your max HP"
	return ""


func _draw_enchant(R: Rect2, x: float, y: float) -> void:
	var p = g.player
	_txt(Vector2(x, y), "Enchanter", 24, Color("#c46bff"))
	y = _wrap(Vector2(x, y + 28), "Pick a weapon, then choose one of three enchantments. Each gives its hits a chance to inflict that effect, and it stacks up to 10. Control effects don't work on bosses. Weapons hold 2 enchantments (Epic and up hold 3).", 13, Color("#c9c4d4"), 560)
	_picker(R, "Your weapons", "atk")
	var it = _sel_item()
	if it == null or it.cat != "atk": return
	y = _desc(it, x, y + 10)
	ensure_offers(it)
	var cost := ench_cost(it)
	for k in it.offers.size():
		var F: Dictionary = DB.FXD[it.offers[k]]
		var r := Rect2(x, y + 10 + k * 58, 560, 50)
		_btn(r, "", "ench", it.offers[k], p.coins >= cost)
		_txt(r.position + Vector2(12, 20), F.n, 15, Color(F.c))
		_txt(r.position + Vector2(12, 40), F.d, 12, Color("#c9c4d4"))
	var yy: float = y + 10 + it.offers.size() * 58 + 10
	_txt(Vector2(x, yy + 10), "%d coins each.%s" % [cost, " This weapon is full: the new one replaces its oldest enchantment." if it.ench.size() >= max_ench(it) else ""], 13, Color("#a8a2b4"))
	_btn(Rect2(x, yy + 24, 180, 30), "New offers (20 coins)", "ereroll", null, p.coins >= 20)


## three enchantments on offer for this weapon, kept until you take one or pay for new ones
func ensure_offers(it: Dictionary) -> void:
	if not it.has("offers") or it.offers.is_empty():
		var pool: Array = DB.FXK.filter(func(k): return not k in it.get("ench", []))
		pool.shuffle(); it.offers = pool.slice(0, 3)


func _draw_gamble(R: Rect2, x: float, y: float) -> void:
	var p = g.player
	_txt(Vector2(x, y), "Gambler", 24, Color("#f6cf4e"))
	_txt(Vector2(x, y + 30), "Double or nothing. 47% to win.", 14, Color("#c9c4d4"))
	var bets := [10, 50, 100, 250]
	for k in bets.size(): _btn(Rect2(x + k * 100, y + 44, 90, 32), "Bet %d" % bets[k], "bet", bets[k], p.coins >= bets[k])
	_btn(Rect2(x + 400, y + 44, 90, 32), "All in", "bet", -1, p.coins >= 1, true)
	y += 110
	_txt(Vector2(x, y), "Gamble gear", 18, Color("#f6cf4e"))
	y = _wrap(Vector2(x, y + 22), "Stake an item for a 45% shot at a new item one rarity higher, or pay coins to try upgrading it in place (lower odds at higher rarity; you keep it if it fails).", 13, Color("#c9c4d4"), minf(560.0, R.end.x - 510.0 - x))
	_picker(R, "Pick an item")
	var it = _sel_item()
	if it == null: return
	y = _desc(it, x, y + 8)
	_btn(Rect2(x, y + 10, 160, 34), "Stake it (45%)", "gitem", null, true)
	if it.rar < 5 and it.cat != "shd":
		var cost := roundi(price(it) * 0.6) + 10
		_btn(Rect2(x + 170, y + 10, 280, 34), "Upgrade: %d%% for %d coins" % [roundi(UPCH[it.rar] * 100), cost], "gup_item", null, p.coins >= cost, true)
	elif it.rar >= 5:
		_txt(Vector2(x + 170, y + 32), "Already Mythic or higher.", 13, Color("#8a8494"))


## the Level Up page (BATCH 2's graceUI): spend the skill points you earn from EXP
func _draw_grace(R: Rect2, x: float, y: float) -> void:
	var p = g.player
	# the character card (BATCH 3): who you are, how old, immortal or Hardcore
	var c := Chars.me()
	var ag: float = float(c.age)
	var cr := Rect2(x, y - 22, minf(1000.0, head_end() - x), 58)
	UIKit.card(self, cr, Color(1, 1, 1, 0.04))
	var line := "%s · age %d (%d months)%s%s" % [Chars.STAGE[Chars.stage(ag)], floori(ag), roundi((ag - floorf(ag)) * 12.0), " · immortal" if c.imm else "", " · HARDCORE" if c.hard else ""]
	_txt(cr.position + Vector2(10, 20), c.name, 18, Color("#ffcf6a"))
	_txt(cr.position + Vector2(20 + UIKit.measure(c.name, 18), 20), line, 13, Color("#ff6a5a") if c.hard else Color("#c9c4d4"))
	var note: String = "You drank the Tears of Immortality: you never age." if c.imm else ("You are 100: you will not grow any older." if ag >= 100.0 else "A year passes every 2 hours of play.")
	_txt(cr.position + Vector2(10, 42), note + " Magic power ×%.2f: it grows every time you use magic.%s" % [Skills.mag_pow(g), " Age slows you a little." if Chars.stage(ag) == "elder" else ""], 12, Color("#a8a2b4"))
	# Gathering and Building (Part 44): they rise as you gather and build
	var gl: int = g.base.glv(); var bl2: int = g.base.blv()
	_txt(cr.position + Vector2(maxf(340.0, 30.0 + UIKit.measure(c.name, 18) + UIKit.measure(line, 13)), 20), "Gathering %d · Building %d" % [gl, bl2], 13, Color("#9ae07a"))
	if not c.imm and not c.get("tearsUsed", false):
		_btn(Rect2(cr.end.x - 330, cr.position.y + 12, 320, 30), ("Really? You'd stay %d forever. Click again." % floori(ag)) if tears_sure else "Drink the Tears of Immortality", "tears", null, true)
	y += 62
	var K := Skills.sk(g)
	var need := Skills.xp_need(int(K.L))
	_txt(Vector2(x, y), "Level %d" % K.L, 24, Color("#ffd870"))
	_txt(Vector2(x + UIKit.measure("Level %d" % K.L, 24) + 16, y), "%d skill point%s to spend" % [K.pts, "" if int(K.pts) == 1 else "s"], 16, Color("#7de07d"))
	var bar := Rect2(x, y + 14, 760, 12)
	draw_rect(bar, Color("#120d09")); draw_rect(bar, Color("#3e3124"), false, 2.0)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * min(1.0, float(K.xp) / need), bar.size.y)), Color("#5ad04a"))
	y = _wrap(Vector2(x, y + 44), "%d / %d EXP to level %d · kill monsters to earn EXP (stronger monsters give much more) · each level gives %d skill points · every skill goes up to %d" % [K.xp, need, int(K.L) + 1, Skills.PTS, Skills.MAXSK], 12, Color("#c9c4d4"), _wrap_w(R))
	y += 8
	var k := 0
	for a in Skills.RSK:
		var A: Dictionary = Skills.RSK[a]
		var n := Skills.skill(g, a)
		var r := Rect2(x + (k % 2) * 560, y + (k / 2) * 50, 540, 44)
		UIKit.card(self, r, Color(1, 1, 1, 0.04))
		draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color(A.c))
		_txt(r.position + Vector2(12, 18), "%s  %d/%d  · %s" % [A.n, n, Skills.MAXSK, A.d], 14, Color(A.c))
		_txt(r.position + Vector2(12, 36), Skills.fx(a, n), 12, Color("#c9c4d4"))
		var q := 0
		for amt in [1, 5, 10]:
			_btn(Rect2(r.end.x - 150 + q * 50, r.position.y + 8, 44, 28), "+%d" % amt, "skup", [a, amt], int(K.pts) >= 1 and n < Skills.MAXSK, true)
			q += 1
		k += 1
	y += ceili(Skills.RSK.size() / 2.0) * 50 + 16
	y = _wrap(Vector2(x, y), "Starting out: 100 health, 100 stamina, 100 mana, 2 health back per second and no critical hits. Spell weapons (staves, tomes, rods, beams, auras...) use mana and grow with Intelligence, never Strength; other weapons use a little stamina and grow with Strength.", 12, Color("#a8a2b4"), _wrap_w(R))
	var rc := Skills.respec_cost(g)
	_btn(Rect2(x, y + 8, 380, 30), ("Click again: unlearn everything for %d coins" if respec_sure else "Unlearn all skills (%d coins)") % rc, "respec", null, p.coins >= rc)


func _draw_bank(R: Rect2, x: float, y: float) -> void:
	var p = g.player
	var b: int = int(g.prog.get("bank", 0))
	_txt(Vector2(x, y), "Royal Treasury", 24, Color("#f6cf4e"))
	y = _wrap(Vector2(x, y + 28), "Coins kept here are safe when you die. The crown adds 5% interest every time you return from the Depths.", 13, Color("#c9c4d4"), 800)
	_txt(Vector2(x, y + 20), "In the treasury: %d coins · On you: %d coins" % [b, p.coins], 18, Color("#f6cf4e"))
	y += 40
	var k := 0
	for v in [100, 1000]:
		_btn(Rect2(x + k * 130, y, 120, 32), "Deposit %d" % v, "dep", v, p.coins >= v); k += 1
	_btn(Rect2(x + k * 130, y, 120, 32), "Deposit all", "dep", -1, p.coins >= 1, true)
	k = 0
	for v in [100, 1000]:
		_btn(Rect2(x + k * 130, y + 42, 120, 32), "Withdraw %d" % v, "wd", v, b >= v); k += 1
	_btn(Rect2(x + k * 130, y + 42, 120, 32), "Withdraw all", "wd", -1, b >= 1)


func _draw_trophies(R: Rect2, x: float, y: float) -> void:
	var T: Dictionary = g.prog.get("trophies", {})
	_txt(Vector2(x, y), "Hall of Trophies", 24, Color("#ffb347"))
	y = _wrap(Vector2(x, y + 28), "Each named boss you defeat in the Depths (every 5th floor) puts its trophy on a pedestal here and gives you +3% damage forever, for this save (up to 3 trophies count).", 13, Color("#c9c4d4"), 800)
	_txt(Vector2(x, y + 16), "Trophies: %d · bonus: +%d%% damage" % [T.size(), mini(3, T.size()) * 3], 17, Color("#f6cf4e"))
	y += 40
	var k := 0
	for bdef in DB.BOSS_DEFS:
		var have: bool = T.has(bdef.body)
		_txt(Vector2(x + (k % 2) * 420, y + (k / 2) * 30), ("★ " if have else "· ") + bdef.name, 15, Color(bdef.c).lightened(0.4) if have else Color("#5a5464"))
		k += 1


func _draw_stairs(R: Rect2, x: float, y: float) -> void:
	_txt(Vector2(x, y), "The Stair-Keep", 24, Color("#9fd8ff"))
	y = _wrap(Vector2(x, y + 28), "Stairs lead down into the Forgeborn Depths. Take them to floor 1, or ride the lift straight to any floor you have reached. Orange numbers are boss floors.", 13, Color("#c9c4d4"), 800)
	_btn(Rect2(x, y + 10, 280, 44), "Take the stairs down to floor 1", "descend", 1, true, true)
	var cr: bool = g.myth.cave_ready()
	_btn(Rect2(x + 300, y + 10, 400, 44), "The Coin Cave: 3 waves, double coins" if cr else "The Coin Cave reopens in %d min" % g.myth.cave_mins(), "coincave", null, cr, cr)
	_btn(Rect2(x + 710, y + 10, 180, 44), "A red door: Satan", "satan")
	var top: int = max(1, int(g.prog.get("best", 0)), g.best_floor)
	for f in range(1, top + 1):
		var i := f - 1
		var r := Rect2(x + (i % 15) * 56, y + 74 + (i / 15) * 44, 50, 36)
		_btn(r, str(f), "descend", f, true, f % 5 == 0)


# ---------------------------------------------------------------- clicks

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		hover = -1
		var mp := UIKit.unscale(self, e.position)
		for i in buttons.size():
			if buttons[i].rect.has_point(mp): hover = i
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var mp := UIKit.unscale(self, e.position)
		for b in buttons:
			if b.rect.has_point(mp):
				if b.on: act(b.act, b.arg)
				accept_event(); return


func act(a: String, arg) -> void:
	var p = g.player
	if a == "trnown": say(g.transport.own_set()); return
	if a.begins_with("trn"): g.transport.act(a, arg); return
	if a.begins_with("gate"): g.gates.act(a, arg); return
	if a.begins_with("vx"): g.vast.act(self, a, arg); return
	if a.begins_with("wy"): g.wyrm.act(self, a, arg); return
	if a.begins_with("kg"): g.king.ui_act(a, arg); return
	if a.begins_with("sy"): g.story.act(self, a, arg); return
	if a.begins_with("lm"): g.lemon.act(self, a, arg); return
	if a.begins_with("bd"): g.base.act(self, a, arg); return
	if a.begins_with("my"): g.myth.creative_act(self, a, arg); return
	if a.begins_with("fn"): g.final.act(self, a, arg); return
	if a.begins_with("dp"): g.deep.act(self, a, arg); return
	if a in ["spsel", "sppick", "splearn", "speq", "spuneq", "spab"]: g.spec.act(self, a, arg); return
	if a.begins_with("po"): g.powers.ui.act(self, a, arg); return
	if a.begins_with("w2"): g.world2.act(self, a, arg); return
	if a.begins_with("dv"): g.div.act(self, a, arg); return
	if a.begins_with("yo"): g.yorn.court.act(self, a, arg); return
	match a:
		"pring", "pstar":
			if ring_sure != a: ring_sure = a; return
			ring_sure = ""; say(g.people.buy_ring(a == "pstar")); return
		"pwed":
			var k = g.people.engaged_key()
			if k != null: close(); g.people.wedding(k)
			return
		"pbreak": say(g.people.break_up()); return
		"pdiv": say(g.people.divorce()); return
		"plounge": close(); g.people.open_lounge(); return
		"ptrack": Talk.st(g).track = arg; say("Tracking. Look for the marker over their head."); return
		"puntrack": Talk.st(g).track = null; return
		"cvow": say(g.people.vow()); return
		"tbuy":
			var r4: String = g.roads.buy(tshop, int(arg))
			say(r4, Color("#9ae07a") if r4.begins_with("Bought") or r4.begins_with("You drink") else Color("#ff9a8a")); return
		"jf": jf = str(arg); return
		"jt": jt = str(arg); return
		"rxtake":
			var E = g.exped
			if not E.offer.is_empty() and E.accept(E.offer): E.offer = E.make_offer("Ilsabet") if mode == "cart" else {}
			if mode == "rxask": close()
			return
		"rxnext": g.exped.skip[g.exped.offer.get("st", "")] = true; g.exped.offer = g.exped.make_offer("Ilsabet"); return
		"rxno": g.exped.offer = {}; close(); return
		"rxstory": g.exped.story_advance(); return
		"rxclaim": g.exped.claim(str(arg)); return
		"rxabandon": g.exped.abandon(str(arg)); return
		"rxbegin": say(g.exped.begin_restore(Structs.by[rx_place]), Color("#e8d8b0")); return
		"rxbuy": say(g.exped.buy_trade(g.exped.trade_stock(Structs.by[rx_place])[int(arg)])); return
		"dream":
			close()
			if arg == "go": g.structs.enter_realm("dream", null)
			return
		"tinn": say(g.roads.inn(str(arg)), Color("#ffd8a0")); return
		"hbuild": say(Aldmoor.act(g, "build", str(arg))); _house_door(); return
		"hbuy": say(Aldmoor.act(g, "buy")); _house_door(); return
		"hup": say(Aldmoor.act(g, "up")); _house_door(); return
		"hstyle": say(Aldmoor.act(g, "style", str(arg))); _house_door(); return
		"hfurn": say(Aldmoor.act(g, "furn", str(arg))); _house_door(); return
		"cpray": say(g.people.pray(int(arg)), Color("#fff0b0")); return
		"ctalk": close(); g.talk_ui.open({"key": "n:Lefisha", "name": "Lefisha"}); return
	match a:
		"tab": tab = arg; sel = null; msg = ""
		"wbuy", "wgem", "wsel", "wout", "wset", "wcraft": _wand_act(a, arg); p.sync_hands(); p.recompute()
		"sbuyit":
			var o: Dictionary = Forge.shop_stock(g, mode)[arg]
			var c := roundi(o.p * Wands.price_mul(g))
			if o.sold: return
			if p.coins < c: say("Not enough coins."); return
			if p.bag.size() >= p.BAGMAX: say("Your pack is full."); return
			p.coins -= c; o.sold = true; take_home(o.it.duplicate(true))
			say("Bought %s." % DB.full_name(o.it), ItemDraw.rc(o.it.rar)); Sfx.play("coin")
		"srep":
			var it: Dictionary = arg; var c2 := Forge.shop_repair_cost(g, it)
			if p.coins < c2: say("Not enough coins."); return
			p.coins -= c2; it.dur = float(it.durMax); it.erase("broke"); Forge.stat(g, "rep", 1); p.recompute()
			say("%s hands back your %s, good as new." % [Forge.SHOP[mode].keeper, DB.full_name(it)], Color("#7de07d")); Sfx.play("hit", -8.0, 1.2)
		"sforge": close(); g.forge_ui.open()
		"mveq": p.mv.equip(arg); p.recompute()
		"mvbuy":
			var r = p.mv.buy(arg)
			if r != "": say(r, Color("#7de07d") if r.begins_with("You bought") else Color("#ff9a8a"))
		"mvpl": say(p.mv.profile(arg, false))
		"mvps": say(p.mv.profile(arg, true))
		"stbuild":
			var r2: String = g.mounts.build_stable(arg)
			say(r2, Color("#7de07d") if r2.begins_with("The ") else Color("#ff9a8a"))
			if r2.begins_with("The "): Sfx.play("coin")
		"ract", "rmove", "rrel": _stable_act(a, arg)
		"bsel":
			var ia: int = int(arg[0]); var id = arg[1]
			bsel[ia] = null if bsel[ia] == id else id
			if bsel[0] == bsel[1]: bsel[1 - ia] = null
			born = null
		"blin": lin_id = arg; tab = "lin"
		"bgo":
			var r4: Dictionary = Breed.go(g, bsel[0], bsel[1])
			say(r4.msg, Color("#7de07d") if r4.ok else Color("#ff9a8a"))
			if r4.ok: born = {"id": r4.ch.id, "msg": r4.msg}; bsel = [null, null]
		"petbuy":
			var r3: String = g.pets.buy(arg)
			say(r3, Color("#7de07d") if r3.begins_with("A ") else Color("#ff9a8a"))
		"pethome": say(g.pets.send_home())
		"sel": sel = arg
		"buy":
			var it: Dictionary = g.stock[arg]
			var c := price(it)
			if p.coins < c: return
			if it.cat == "potion":
				p.coins -= c; p.potions += 1; say("Bought a Healing Potion.", Color("#ff9a9a")); Sfx.play("coin", -6.0)
				return
			if p.bag.size() >= p.BAGMAX: say("Your pack is full."); return
			p.coins -= c; take_home(it); g.stock.remove_at(arg)
			say("Bought " + DB.full_name(it) + ".", ItemDraw.rc(it.rar)); Sfx.play("coin", -6.0)
		"sell":
			var it2 = _sel_item()
			if it2 == null: return
			p.coins += sell_val(it2); _remove_sel(); say("Sold for %d coins." % sell_val(it2)); Sfx.play("coin", -6.0)
		"selljunk":
			var tot := 0
			for t in p.bag.duplicate():
				if t.rar <= 1: tot += sell_val(t); p.bag.erase(t)
			p.coins += tot; sel = null; say("Sold your junk for %d coins." % tot); Sfx.play("coin", -6.0)
		"reforge":
			var it3 = _sel_item()
			if it3 == null: return
			var c3 := reforge_cost(it3)
			if p.coins < c3: return
			p.coins -= c3; it3.mod = DB.roll_mod(it3.cat, it3.mod)
			say("Reforged: now %s." % DB.full_name(it3), ItemDraw.rc(it3.rar)); Sfx.play("swing", -4.0, 0.6)
		"ench":
			var w = _sel_item()
			if w == null or w.cat != "atk": return
			var c4 := ench_cost(w)
			if p.coins < c4: return
			p.coins -= c4
			if w.ench.size() >= max_ench(w): w.ench.pop_front()
			w.ench.append(arg); w.offers = []
			say("%s now carries %s." % [w.name, DB.FXD[arg].n], Color(DB.FXD[arg].c)); Sfx.play("magic", -4.0)
		"ereroll":
			var w2 = _sel_item()
			if w2 == null or p.coins < 20: return
			p.coins -= 20; w2.offers = []
		"bet":
			var v: int = p.coins if arg == -1 else arg
			if v <= 0 or p.coins < v: return
			if randf() < 0.47: p.coins += v; say("You win %d coins!" % v, Color("#7de07d")); Sfx.play("chest")
			else: p.coins -= v; say("You lose %d coins." % v, Color("#ff7070")); Sfx.play("hurt", -10.0)
		"gitem":
			var it4 = _sel_item()
			if it4 == null: return
			_remove_sel()
			if randf() < 0.45:
				var nr: int = mini(7, it4.rar + 1)
				var cat: String = it4.cat if it4.cat in ["atk", "arm", "trk"] else ""
				var won: Dictionary = DB.make_gem(nr) if it4.cat == "shd" else DB.make_item(nr, max(1, g.best_floor), cat)
				p.bag.append(won); say("You win: " + DB.full_name(won) + "!", ItemDraw.rc(won.rar)); Sfx.play("chest")
			else:
				say("The gambler keeps your %s." % it4.name, Color("#ff7070")); Sfx.play("hurt", -10.0)
		"gup_item":
			var it5 = _sel_item()
			if it5 == null or it5.rar >= 5: return
			var c5 := roundi(price(it5) * 0.6) + 10
			if p.coins < c5: return
			p.coins -= c5
			if randf() < UPCH[it5.rar]:
				var up := _upgraded(it5)
				_replace_sel(up); say("Success! It's now %s." % DB.full_name(up), ItemDraw.rc(up.rar)); Sfx.play("chest")
			else:
				say("It didn't take. You keep the item.", Color("#ff9a7a")); Sfx.play("hurt", -12.0)
		"tears":
			if not tears_sure: tears_sure = true; return
			tears_sure = false; Chars.drink_tears()
			say("The Tears of Immortality: you will never age again.", Color("#c890ff")); Sfx.play("stairs")
		"skup":
			var got := Skills.raise(g, arg[0], int(arg[1]))
			if got > 0: say("%s rises to %d." % [Skills.RSK[arg[0]].n, Skills.skill(g, arg[0])], Color(Skills.RSK[arg[0]].c)); Sfx.play("coin", -6.0, 1.4)
		"respec":
			if not respec_sure: respec_sure = true; return
			respec_sure = false
			if Skills.respec(g): say("You unlearn every skill. Your points are back to spend.", Color("#ffd870")); Sfx.play("stairs")
		"dep":
			var v2: int = p.coins if arg == -1 else arg
			if v2 <= 0 or p.coins < v2: return
			p.coins -= v2; g.prog.bank = int(g.prog.get("bank", 0)) + v2; Sfx.play("coin", -6.0)
			if g.in_town: g.town.coin_pile()
		"wd":
			var b: int = int(g.prog.get("bank", 0))
			var v3: int = b if arg == -1 else arg
			if v3 <= 0 or b < v3: return
			g.prog.bank = b - v3; p.coins += v3; Sfx.play("coin", -6.0)
			if g.in_town: g.town.coin_pile()
		"coincave": g.myth.enter_cave(); return
		"satan": open("satan"); return
		"descend":
			close()
			g.leave_town(int(arg))
	g.save_now()


## the same item one rarity higher: stats scale up, modifier and enchantments stay
func _upgraded(it: Dictionary) -> Dictionary:
	var nr: int = it.rar + 1
	var up: Dictionary = it.duplicate(true)
	up.rar = nr
	if it.cat == "atk":
		up.dmg = float(it.dmg) * (1.0 + nr * 0.35) / (1.0 + it.rar * 0.35)
		if up.traits.size() < 4:
			var t: String = DB.IT.TR.keys().pick_random()
			if not t in up.traits: up.traits.append(t)
	elif it.cat in ["arm", "trk"]:
		for k in up.s: up.s[k] = float(up.s[k]) * (1.0 + nr * 0.35) / (1.0 + it.rar * 0.35)
		var B: Dictionary = DB.IT.ARMS if it.cat == "arm" else DB.IT.TRKS
		if not it.name.begins_with(B[it.bases[0]].n) or it.rar > 0:
			up.name = (DB.RN[nr] + " " if nr > 0 else "") + B[it.bases[0]].n
	return up


# ---------------------------------------------------------------- the Wand Shop (BATCH 4's rWandUI)

func _draw_wands(R: Rect2, x: float, y: float) -> void:
	var p = g.player
	var pm := Wands.price_mul(g)
	_txt(Vector2(x, y), "The Wand Shop", 24, Color("#c890ff"))
	var tx := x + UIKit.measure("The Wand Shop", 24) + 20
	_head_tabs(tx, y, [["wands", "Buy a wand"], ["gems", "Buy gems"], ["anvil", "Magic anvil"], ["craft", "Craft a wand"]])
	y += 22
	match tab:
		"wands":
			y = _wrap(Vector2(x, y), "Wands sold here come with gems already set, up to Epic. Rarer gems must be found. The stock changes every hour. Hold a wand and press 1 to 5 to cast its spells.", 13, Color("#a8a2b4"), _wrap_w(R))
			var L := Wands.stock(g)
			for i in L.size():
				var o: Dictionary = L[i]; var w: Dictionary = o.w
				var r := Rect2(x + (i % 2) * 560, y + 6 + (i / 2) * 120, 540, 110)
				UIKit.card(self, r, Color(1, 1, 1, 0.04))
				ItemDraw.icon(self, w, Rect2(r.position + Vector2(8, 8), Vector2(48, 48)))
				_txt(r.position + Vector2(66, 26), DB.full_name(w), 16, ItemDraw.rc(w.rar))
				_txt(r.position + Vector2(66, 46), "%d gem slot%s · %d damage" % [Wands.slots(w), "" if Wands.slots(w) == 1 else "s", roundi(p.w_dmg(w))], 12, Color("#a8a2b4"))
				var sx := r.position.x + 66
				for gm in w.sock:
					var nm: String = Wands.spell_of(gm)[0]
					_txt(Vector2(sx, r.position.y + 66), nm, 12, Color(Wands.RGEM[gm.sk][1])); sx += font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12
				var c := roundi(o.p * pm)
				_btn(Rect2(r.position.x + 66, r.end.y - 34, 240, 28), "Buy for %d coins" % c, "wbuy", i, p.coins >= c, true)
		"gems":
			y = _wrap(Vector2(x, y), "Each gemstone teaches one spell. Common and Uncommon gems teach the first, Rare and Epic the second, Legendary and rarer the strongest.", 13, Color("#a8a2b4"), _wrap_w(R))
			var k := 0
			for sk in Wands.RGEM:
				if sk == "earthshape": continue   # found only as loot
				var r := Rect2(x + (k % 2) * 560, y + 4 + (k / 2) * 66, 540, 60)
				UIKit.card(self, r, Color(1, 1, 1, 0.04))
				ItemDraw.icon(self, {"cat": "shd", "sk": sk, "rar": 2}, Rect2(r.position + Vector2(4, 6), Vector2(48, 48)))
				_txt(r.position + Vector2(58, 20), Wands.RGEM[sk][0], 15, Color(Wands.RGEM[sk][1]))
				_txt(r.position + Vector2(58 + font.get_string_size(Wands.RGEM[sk][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 10, 20), Wands.RSPL[sk][0][0] if Wands.RSPL[sk][0][0] == Wands.RSPL[sk][-1][0] else " → ".join(Wands.RSPL[sk].map(func(q): return q[0])), 12, Color("#a8a2b4"))
				for rr in 4:
					var c2 := roundi(Wands.GEMP[rr] * pm)
					_btn(Rect2(r.position.x + 58 + rr * 118, r.position.y + 28, 112, 26), "%s %s" % [DB.RN[rr], str(c2) if c2 < 10000 else "%dk" % roundi(c2 / 1000.0)], "wgem", [sk, rr], p.coins >= c2)
				k += 1
		"anvil":
			y = _wrap(Vector2(x, y), "Choose a wand, then set gems into its slots or take them out. Slot 1 casts with key 1, slot 2 with key 2, and so on.", 13, Color("#a8a2b4"), _wrap_w(R))
			var ws := Wands.my_wands(p)
			if ws.is_empty():
				_txt(Vector2(x, y + 20), "You have no wands. Buy one or craft one.", 16, Color("#c9c4d4")); return
			wsel = clampi(wsel, 0, ws.size() - 1)
			var bx := x
			for i in ws.size():
				var lab := DB.full_name(ws[i])
				var bw := font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 24
				_btn(Rect2(bx, y + 4, bw, 28), lab, "wsel", i, true, i == wsel); bx += bw + 6
			var w: Dictionary = ws[wsel]
			y += 44
			var kst := minf(166.0, (R.size.x - 38.0) / maxf(1.0, Wands.slots(w)))   # the keys share the width on a narrow screen
			for i in Wands.slots(w):
				var r := Rect2(x + i * kst, y, kst - 10.0, 150)
				var kc := r.size.x / 2.0
				UIKit.card(self, r, Color(1, 1, 1, 0.05)); draw_rect(r, Color("#3e3124"), false, UIKit.hairline(self))
				_txt(r.position + Vector2(kc, 18), "Key %d" % (i + 1), 13, Color("#ffcf6a"), true)
				if i < w.sock.size():
					var gm: Dictionary = w.sock[i]
					ItemDraw.icon(self, gm, Rect2(r.position + Vector2(kc - 24, 26), Vector2(48, 48)))
					_txt(r.position + Vector2(kc, 92), UIKit.cut(Wands.spell_of(gm)[0], r.size.x - 8, 14), 14, Color(Wands.RGEM[gm.sk][1]), true)
					_txt(r.position + Vector2(kc, 108), UIKit.cut(gm.name, r.size.x - 8, 11), 11, Color("#a8a2b4"), true)
					_btn(Rect2(r.position.x + kc - 50, r.end.y - 32, 100, 24), "Take out", "wout", i)
				else: _txt(r.position + Vector2(kc, 80), "empty", 13, Color("#6a6474"), true)
			y += 170
			_txt(Vector2(x, y), "Your gems", 16, Color("#ffd870"))
			var gx := x; var gy := y + 10; var n := 0
			for i in p.bag.size():
				var gm2 = p.bag[i]
				if not (gm2 is Dictionary) or gm2.cat != "shd": continue
				var r2 := Rect2(gx, gy, 200, 40)
				_btn(r2, "      " + Wands.spell_of(gm2)[0], "wset", i, w.sock.size() < Wands.slots(w))
				ItemDraw.icon(self, gm2, Rect2(r2.position + Vector2(4, 4), Vector2(32, 32)))
				gx += 208; n += 1
				if n % 5 == 0: gx = x; gy += 46
			if n == 0: _txt(Vector2(x, gy + 22), "No gems in your pack.", 13, Color("#8a8494"))
		"craft":
			y = _wrap(Vector2(x, y), "A wand needs 3 wand-wood and 1 spell core of the same rarity, and coins. Wood and cores drop from monsters everywhere (more often the rarer ones from stronger monsters).", 13, Color("#a8a2b4"), _wrap_w(R))
			for r in 8:
				var wid := "arcana.wwood.%d" % r; var cid := "arcana.wcore.%d" % r
				var hw: int = p.mats.get(wid, 0); var hc: int = p.mats.get(cid, 0)
				var cost := Wands.craft_cost(g, r)
				var rr := Rect2(x + (r % 2) * 560, y + 4 + (r / 2) * 76, 540, 70)
				UIKit.card(self, rr, Color(1, 1, 1, 0.04))
				_txt(rr.position + Vector2(10, 22), Wands.RWANDS[r][0], 16, ItemDraw.rc(r))
				_txt(rr.position + Vector2(170, 22), "%s · %d slot%s" % [DB.RN[r], Wands.slots({"rar": r}), "" if r == 0 else "s"], 12, Color("#a8a2b4"))
				_txt(rr.position + Vector2(10, 44), "%s %d/3 · %s %d/1 · %d coins" % [Wands.WOODS[r], hw, Wands.CORES[r], hc, cost], 12, Color("#c9c4d4"))
				_btn(Rect2(rr.end.x - 100, rr.position.y + 20, 88, 30), "Craft", "wcraft", r, hw >= 3 and hc >= 1 and p.coins >= cost, true)


func _wand_act(a: String, arg) -> void:
	var p = g.player
	var pm := Wands.price_mul(g)
	match a:
		"wbuy":
			var o: Dictionary = Wands.stock(g)[arg]; var c := roundi(o.p * pm)
			if p.bag.size() >= p.BAGMAX: say("Your pack is full."); return
			if p.coins < c: say("Not enough coins."); return
			p.coins -= c; take_home(o.w)
			Wands.stock(g)[arg] = Wands.for_sale(g, int(o.w.rar))
			say("You bought %s. Hold it and press 1 to 5 to cast." % DB.full_name(o.w), Color("#c890ff")); Sfx.play("coin")
		"wgem":
			var c2 := roundi(Wands.GEMP[arg[1]] * pm)
			if p.bag.size() >= p.BAGMAX: say("Your pack is full."); return
			if p.coins < c2: say("Not enough coins."); return
			p.coins -= c2
			var gm := Wands.make_gem(arg[0], arg[1]); p.bag.append(gm)
			say("You bought a %s. It teaches %s." % [gm.name, Wands.spell_of(gm)[0]], Color(Wands.RGEM[gm.sk][1])); Sfx.play("coin")
		"wsel": wsel = arg
		"wout", "wset":
			var ws := Wands.my_wands(p)
			if ws.is_empty(): return
			var w: Dictionary = ws[clampi(wsel, 0, ws.size() - 1)]
			if a == "wout":
				if arg < w.sock.size():
					if p.bag.size() >= p.BAGMAX: say("Your pack is full."); return
					p.bag.append(w.sock[arg]); w.sock.remove_at(arg); Sfx.play("coin", -8.0, 0.8)
			else:
				if w.sock.size() >= Wands.slots(w): say("That wand's slots are full: take a gem out first."); return
				var gm2 = p.bag[arg]
				if not (gm2 is Dictionary) or gm2.cat != "shd": return
				p.bag.remove_at(arg); w.sock.append(gm2)
				say("%s is now on key %d." % [Wands.spell_of(gm2)[0], w.sock.size()], Color(Wands.RGEM[gm2.sk][1])); Sfx.play("stairs", -10.0, 1.6)
		"wcraft":
			var r: int = arg
			var wid := "arcana.wwood.%d" % r; var cid := "arcana.wcore.%d" % r; var cost := Wands.craft_cost(g, r)
			if int(p.mats.get(wid, 0)) < 3 or int(p.mats.get(cid, 0)) < 1 or p.coins < cost or p.bag.size() >= p.BAGMAX: return
			p.mats[wid] -= 3; p.mats[cid] -= 1
			if p.mats[wid] <= 0: p.mats.erase(wid)
			if p.mats[cid] <= 0: p.mats.erase(cid)
			p.coins -= cost
			var w2 := Wands.make_wand(r, maxi(1, g.best_floor)); p.bag.append(w2)
			say("You crafted %s!" % DB.full_name(w2), ItemDraw.rc(r)); Sfx.play("chest")


# ---------------------------------------------------------------- the Weaponsmith and the Armorer (rfsUI)

func _draw_smith(R: Rect2, x: float, y: float) -> void:
	var p = g.player
	var D: Dictionary = Forge.SHOP[mode]
	_txt(Vector2(x, y), D.n, 24, Color(D.col))
	var tx := x + UIKit.measure(D.n, 24) + 20
	_head_tabs(tx, y, [["sbuy", "Buy"], ["srep", "Repair"], ["sfg", "Use the forge"]])
	y = _wrap(Vector2(x, y + 24), "%s: \"%s\"" % [D.keeper, D.hi], 14, Color("#c9a878"), _wrap_w(R))
	match tab:
		"sbuy":
			y = _wrap(Vector2(x, y + 4), "Everything here was forged in this workshop from real materials. New stock every day, and better stock as your own Smithing grows.", 12, Color("#a8a2b4"), _wrap_w(R))
			var L := Forge.shop_stock(g, mode)
			var cw := minf(360.0, (R.size.x - 68.0) / 3.0)   # three cards a row, narrower on a small screen
			for i in L.size():
				var o: Dictionary = L[i]; var it: Dictionary = o.it
				var r := Rect2(x + (i % 3) * (cw + 10.0), y + 8 + (i / 3) * 132, cw, 124)
				UIKit.card(self, r, Color(1, 1, 1, 0.02 if o.sold else 0.05))
				ItemDraw.icon(self, it, Rect2(r.position + Vector2(8, 8), Vector2(48, 48)))
				_txt(r.position + Vector2(64, 24), UIKit.cut(DB.full_name(it), cw - 72, 15), 15, ItemDraw.rc(it.rar))
				_txt(r.position + Vector2(64, 42), UIKit.cut("%s · %s" % [DB.RN[mini(9, it.rar)], it.forged.grade], cw - 72, 12), 12, Color("#a8a2b4"))
				var line: String
				if it.cat == "atk": line = "%d damage · %s%s" % [roundi(it.dmg), ItemArt.kind_name(it), (" · " + " and ".join(it.elems)) if not it.elems.is_empty() else ""]
				else: line = " · ".join(it.s.keys().map(func(k): return ("%s %+d%%" % [Player.STAT_NAMES.get(k, k), roundi(it.s[k] * 100)]) if k in Player.PCT else ("%s %+.1f" % [Player.STAT_NAMES.get(k, k), it.s[k]])))
				_txt(r.position + Vector2(64, 62), UIKit.cut(line, cw - 72, 12), 12, Color("#c9c4d4"))
				_txt(r.position + Vector2(64, 80), "Durability %d" % it.durMax, 11, Color("#a8a2b4"))
				if o.sold: _txt(r.position + Vector2(64, 108), "Sold", 13, Color("#8a8494"))
				else:
					var c := roundi(o.p * Wands.price_mul(g))
					_btn(Rect2(r.position.x + 64, r.end.y - 34, minf(200.0, cw - 72), 28), "Buy for %d coins" % c, "sbuyit", i, p.coins >= c, true)
		"srep":
			y = _wrap(Vector2(x, y + 4), "%s mends forged %s for coins, no materials needed. Doing it yourself at a forge is cheaper." % [D.keeper, "armor and shields" if mode == "armorer" else "weapons"], 12, Color("#a8a2b4"), _wrap_w(R))
			var L2: Array = Forge.all_items(p).filter(func(it): return it.has("forged") and it.has("durMax") and float(it.dur) < float(it.durMax) - 0.5 and ((it.cat == "arm") == (mode == "armorer")))
			if L2.is_empty(): _txt(Vector2(x, y + 30), "Nothing of yours needs mending.", 14, Color("#8a8494"))
			for i in L2.size():
				var it2: Dictionary = L2[i]
				var r2 := Rect2(x, y + 8 + i * 56, 700, 50)
				UIKit.card(self, r2, Color(1, 1, 1, 0.05))
				ItemDraw.icon(self, it2, Rect2(r2.position + Vector2(4, 4), Vector2(42, 42)))
				_txt(r2.position + Vector2(56, 22), DB.full_name(it2), 14, ItemDraw.rc(it2.rar))
				_txt(r2.position + Vector2(56, 40), "%d/%d%s" % [roundi(it2.dur), it2.durMax, " · broken" if float(it2.dur) <= 0.0 else ""], 12, Color("#a8a2b4"))
				var c2 := Forge.shop_repair_cost(g, it2)
				_btn(Rect2(r2.end.x - 220, r2.position.y + 10, 210, 30), "Repair for %d coins" % c2, "srep", it2, p.coins >= c2, true)
		"sfg":
			_wrap(Vector2(x, y + 10), "%s lets anyone use the workshop forge. Bring your own materials." % D.keeper, 14, Color("#c9c4d4"), _wrap_w(R))
			_btn(Rect2(x, y + 40, 200, 34), "Use the forge", "sforge", null, true, true)


# ---------------------------------------------------------------- the Movement page (the original's Movement tab)

func _draw_move(R: Rect2, x: float, y: float) -> void:
	var p = g.player
	if p.mv == null: p.mv = Move.new(g, p)
	var mv: Move = p.mv
	var M := mv.S()
	y = title(R, x, y, "Movement", 24, Color("#a8d8ff"), "Underfoot: %s. Movement has its own masteries and gear; it doesn't use your combat skills or your magic." % str(Move.TER[mv.ter][0]).to_lower(), 12) + 22
	var LW: float = R.size.x - 540.0   # the left part; the outfitter is on the right
	var abil := [["Sprint", "hold {key:sprint} while moving"], ["Slide", "{key:slide} while sprinting; jump out of it for a long jump"], ["Short and long jumps", "tap {key:jump} for a hop, hold it for the full jump"],
		["Climb", "hold {key:fwd} and {key:jump} against a wall, cliff, tree or spire in the open world"], ["Wall run", "sprint-jump along a wall and keep holding {key:fwd}; {key:jump} kicks off"],
		["Glide", "hold {key:jump} in the air (needs a glider)"], ["Dive", "while swimming, look down and swim"], ["Dash", "your roll (tap {key:roll}), on the ground or in the air"], ["Hook", "{key:hook} throws the grappling hook (needs one)"]]
	for i in abil.size():
		_txt(Vector2(x + (i % 2) * (LW / 2.0), y + 12 + (i / 2) * 15), "%s: %s" % abil[i], 10, Color("#c9c4d4"))
	y += 84
	# masteries
	var k := 0
	for mk in Move.MAST:
		var X: Array = Move.MAST[mk]; var m: Dictionary = M.m[mk]
		var r := Rect2(x + (k % 2) * (LW / 2.0), y + (k / 2) * 58, LW / 2.0 - 8, 54)
		UIKit.card(self, r, Color(1, 1, 1, 0.04)); draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color(X[1]))
		var lv := int(m.l); var nd := Move.need(lv)
		_txt(r.position + Vector2(12, 18), "%s · level %d%s" % [X[0], lv, " (max)" if lv >= Move.P.maxL else " · %d / %d" % [floori(m.x), nd]], 14, Color(X[1]))
		draw_rect(Rect2(r.position + Vector2(12, 24), Vector2(200, 5)), Color("#1a1410"))
		draw_rect(Rect2(r.position + Vector2(12, 24), Vector2(200 * (1.0 if lv >= Move.P.maxL else minf(1.0, float(m.x) / nd)), 5)), Color(X[1]))
		var nxt := ""
		for tl in X[4]:
			if lv < int(tl): nxt = "Level %d: %s" % [tl, X[4][tl]]; break
		var about := UIKit.wrap_lines((X[2] + " Each level: " + X[3] + ".") if nxt == "" else nxt, r.size.x - 36.0, 10)
		for i in mini(2, about.size()): _txt(r.position + Vector2(12, 40 + i * 11), about[i], 10, Color("#a8a2b4"))
		k += 1
	y += 4 * 58 + 14
	# gear: what you own, what's on, the outfitter
	_txt(Vector2(x, y + 4), "Traversal gear", 16, Color("#ffd8a8"))
	y += 14
	for sl in Move.SLOT:
		var cur: String = M.eq.get(sl, ""); var own: Array = M.gear.filter(func(id): return Move.GEAR[id][0] == sl)
		_txt(Vector2(x, y + 16), Move.SLOT[sl] + (": none" if own.is_empty() else ""), 12, Color("#f6cf4e") if cur != "" else Color("#8a8494"))
		var bx := x + 104
		for id in own:
			var lab: String = ("Take off " if cur == id else "") + Move.GEAR[id][1]
			var bw := font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 18
			_btn(Rect2(bx, y, bw, 22), lab, "mveq", id, true, cur == id); bx += bw + 4
		y += 17 if own.is_empty() else 24
	y += 8
	# profiles and hidden techniques
	var px := x
	_txt(Vector2(x, y + 8), "Profiles:", 13, Color("#ffd8a8"))
	px += 70
	for pk in Move.PROF:
		var bw2 := font.get_string_size(Move.PROF[pk], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 16
		if px + bw2 + 46 > x + LW: px = x + 70; y += 26
		_btn(Rect2(px, y - 8, bw2, 22), Move.PROF[pk], "mvpl", pk, true, M.get("cur", "") == pk); px += bw2 + 2
		_btn(Rect2(px, y - 8, 40, 22), "Save", "mvps", pk); px += 46
	y += 26
	var sx := x
	for sk in Move.SEC:
		var t: String = (Move.SEC[sk][0] + ": " + Move.SEC[sk][3]) if M.sec.has(sk) else ("???: " + Move.SEC[sk][1])
		_txt(Vector2(sx, y + 4), t, 11, Color("#cfe8b0") if M.sec.has(sk) else Color("#7a6e5e")); y += 15
	# routes and portals (trn): what you know, and your own portal stone
	_txt(Vector2(sx, y + 6), g.transport.summary(), 11, Color("#c8d8f0")); y += 10
	_btn(Rect2(sx, y + 4, 320, 22), ("Move my portal stone here" if g.transport.S().own != null else "Set my portal stone here") + " (1500 coins)", "trnown", null, g.in_wild and p.coins >= 1500)
	# the outfitter
	var ox := R.end.x - 500.0; var oy := R.position.y + 80
	_txt(Vector2(ox, oy), "Outfitter", 16, Color("#ffd8a8"))
	_txt(Vector2(ox + 86, oy), "(order gear while you're in Aldmoor)" if not g.in_town and not M_caravan() else "Each piece gives something and costs something.", 10, Color("#a8a2b4"))
	var n := 0
	for id in Move.GEAR:
		if id in M.gear: continue
		var G: Array = Move.GEAR[id]
		var rr := Rect2(ox, oy + 10 + n * 30, 450, 26)
		_txt(rr.position + Vector2(0, 12), G[1], 12, Color("#efe6d6"))
		_txt(rr.position + Vector2(0, 24), G[3], 9, Color("#a8a2b4"))
		_btn(Rect2(rr.end.x - 96, rr.position.y, 96, 24), "%d coins" % G[2], "mvbuy", id, g.in_town and p.coins >= int(G[2]))
		n += 1
		if n >= 20: break


# ---------------------------------------------------------------- the Stablemaster: stables, your creatures, pets (rStableUI, the pet shop)

func _stable_act(a: String, arg: String) -> void:
	var M = g.mounts; var C: Dictionary = M.rhc()
	var bits := arg.split(":"); var k := bits[0]; var i := int(bits[1])
	if i >= C[k].size(): return
	var c: Dictionary = C[k][i]
	match a:
		"ract":
			if not Breed.grown(g, c): say("%s is too young to ride. It will be grown in two days." % c.name, Color("#ff9a8a")); return
			C.act = c.id; say("%s is your mount now. Press %s out in the world to call it." % [c.name, Final.key_name("mount")], Color("#7de07d"))
		"rmove":
			var o := "beast" if k == "horse" else "horse"
			if M.room(o) and (o == "beast" or Mounts.SP[c.sp].st == "horse"):
				C[k].remove_at(i); C[o].append(c); say("%s moves to the %s." % [c.name, Mounts.STAB[o].n])
		"rrel":
			if M.conf != c.id: M.conf = c.id; say("Press Release again to set %s free." % c.name, Color("#ffb070")); return
			C[k].remove_at(i)
			if C.act == c.id: C.act = null
			M.conf = ""; say("%s runs free." % c.name)


func _draw_stable(R: Rect2, x: float, y: float) -> void:
	var M = g.mounts; var C: Dictionary = M.rhc()
	y = title(R, x, y, "The Stablemaster (Wenna)", 26, Color("#ffcf9a"), "Tame creatures out in the world by riding them; keep them here. {key:mount} calls your mount.") + 30
	var tx := x
	for t in [["horse", "Horse Stable"], ["beast", "Beast Stable"], ["pen", "Breeding pen"], ["pets", "Pets"]]:
		var bw := font.get_string_size(t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 24
		_btn(Rect2(tx, y, bw, 26), t[1], "tab", t[0], true, tab == t[0]); tx += bw + 6
	y += 46
	if tab == "pen": _draw_pen(R, x, y); return
	if tab == "lin": _draw_lineage(R, x, y); return
	if tab == "pets":
		var P = g.pets.pet()
		_txt(Vector2(x, y), "A pet follows you everywhere and fights beside you (never in Aldmoor). It grows a level every few kills, up to level 20.", 14, Color("#c9c4d4"))
		y += 28
		if P != null:
			var D: Dictionary = Pets.PETS[P.kind]
			_txt(Vector2(x, y + 4), "With you: your %s, level %d (%d / %d to the next)" % [D.n, P.lvl, P.get("xp", 0), int(P.lvl) * 8], 16, Color(D.c))
			_btn(Rect2(x + 520, y - 14, 160, 24), "Send it home", "pethome")
			y += 34
		var pr: int = g.pets.price()
		for k in Pets.PETS:
			var D2: Dictionary = Pets.PETS[k]
			var r := Rect2(x, y, R.size.x - 48, 50)
			UIKit.card(self, r, Color(0.09, 0.07, 0.11, 0.95)); draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color(D2.c))
			_txt(r.position + Vector2(14, 21), D2.n, 17, Color(D2.c))
			_txt(r.position + Vector2(14, 41), "It " + D2.d + ".", 13, Color("#a8a2b4"))
			var have: bool = P != null and P.kind == k
			_btn(Rect2(r.end.x - 200, r.position.y + 12, 186, 26), "with you" if have else "Adopt · %d coins" % pr, "petbuy", k, not have and g.player.coins >= pr)
			y += 58
		if P != null: _txt(Vector2(x, y + 16), "Adopting another sends your current pet home (its levels are not kept).", 12, Color("#8a8494"))
		return
	var k: String = tab
	var S: Dictionary = Mounts.STAB[k]
	var L: Array = C[k]
	if not C.stab.get(k, false):
		_txt(Vector2(x, y), "%s: %s Holds %d creatures." % [S.n, S.d, Mounts.CAP], 16, Color("#efe6d6"))
		var need = k == "beast" and not C.stab.get("horse", false)
		_btn(Rect2(x, y + 16, 260, 30), "Build the %s · %d coins" % [S.n, S.p], "stbuild", k, not need and g.player.coins >= S.p)
		if need: _txt(Vector2(x + 274, y + 37), "Build the Horse Stable first.", 13, Color("#ff9a8a"))
		_txt(Vector2(x, y + 80), "Out in the world, walk up to a wild creature and press {key:use} to leap on. It bucks: keep the needle in the green with {key:lean}", 13, Color("#a8a2b4"))
		_txt(Vector2(x, y + 98), "until it trusts you. Rare ones (unicorns, griffins, dragons) are harder to tame and live in far lands. Taming skill makes it easier.", 13, Color("#a8a2b4"))
		return
	_txt(Vector2(x, y), "%s  %d / %d" % [S.n, L.size(), Mounts.CAP], 18, Color("#efe6d6"))
	_txt(Vector2(x + 260, y), "Your active mount comes when you press {key:mount} out in the world. Ride it more to grow your bond.", 13, Color("#a8a2b4"))
	y += 16
	if L.is_empty():
		_txt(Vector2(x, y + 30), "Empty. Out in the world, walk up to a wild creature and press {key:use} to start taming it.", 15, Color("#a8a2b4"))
		return
	var o := "beast" if k == "horse" else "horse"
	for i in L.size():
		var c: Dictionary = L[i]
		var S0: Dictionary = Mounts.SP[c.sp]
		var act: bool = C.act == c.id
		var r2 := Rect2(x, y, R.size.x - 48, 52)
		UIKit.card(self, r2, Color("#3a2e1a") if act else Color(0.09, 0.07, 0.11, 0.95))
		draw_rect(Rect2(r2.position, Vector2(4, r2.size.y)), Color(Mounts.RAR_C[Mounts.rar(c.sp)]))
		_txt(r2.position + Vector2(14, 19), c.name, 16, Color.WHITE)
		var G = Breed.genes(c); var brd = Breed.breed_of(g, c)
		var sub: String = S0.n + ("  ·  " + brd.n + " breed" if brd != null else "") + "  ·  gen %d  ·  %s" % [int(G.gen), G.tmp] + ("" if Breed.grown(g, c) else "  ·  growing %d%%" % roundi(Breed.grow(g, c) * 100)) + ("  ·  riding this one" if act else "")
		_txt(r2.position + Vector2(14 + font.get_string_size(c.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 10, 19), sub, 13, Color("#f6cf4e") if act else Color("#a89a86"))
		var b := float(c.get("bond", 0.0))
		_txt(r2.position + Vector2(14, 36), "Speed %d%%  ·  Jump %d%%  ·  Bond %d%% (+%d%% speed)" % [roundi(float(c.spd) * 100), roundi(float(c.jmp) * 100), roundi(b * 100), roundi(b * 12)], 12, Color("#d8d0c4"))
		if S0.ab != "": _txt(r2.position + Vector2(14, 49), Mounts.AB[S0.ab], 11, Color("#7de0ff"))
		var bx := r2.end.x - 12
		var arg := "%s:%d" % [k, i]
		bx -= 90; _btn(Rect2(bx, r2.position.y + 13, 86, 26), "Release", "rrel", arg, true, M.conf == c.id)
		if M.room(o) and (o == "beast" or S0.st == "horse"):
			var lab = "To " + Mounts.STAB[o].n
			var bw2 := font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 18
			bx -= bw2 + 6; _btn(Rect2(bx, r2.position.y + 13, bw2, 26), lab, "rmove", arg)
		if not act: bx -= 76; _btn(Rect2(bx, r2.position.y + 13, 70, 26), "Ride", "ract", arg, Breed.grown(g, c))
		bx -= 86; _btn(Rect2(bx, r2.position.y + 13, 80, 26), "Lineage", "blin", c.id)
		y += 55


# ---------------------------------------------------------------- the breeding pen (brdPenUI, brdCard, brdLineUI)

## a creature's card: colours, speed and jump, temperament, looks, the eleven stats and its mutations
func _brd_card(c: Dictionary, r: Rect2) -> void:
	var G = Breed.genes(c); var S0: Dictionary = Mounts.SP[c.sp]; var brd = Breed.breed_of(g, c); var bs = Breed.base(c.sp, brd)
	UIKit.card(self, r, Color(0.12, 0.09, 0.07, 0.95)); draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color(Mounts.RAR_C[Mounts.rar(c.sp)]))
	var x := r.position.x + 14; var y := r.position.y + 20
	_txt(Vector2(x, y), c.name, 17, Color.WHITE)
	_txt(Vector2(x + font.get_string_size(c.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 10, y), S0.n + ("  ·  " + brd.n + " breed" if brd != null else "") + "  ·  generation %d" % int(G.gen) + ("" if Breed.grown(g, c) else "  ·  growing %d%%" % roundi(Breed.grow(g, c) * 100)), 12, Color("#a89a86"))
	y += 12
	draw_rect(Rect2(x, y, 24, 24), Color(c.coat)); draw_rect(Rect2(x, y, 24, 24), Color(c.mane), false, 3.0)
	_txt(Vector2(x + 32, y + 9), "Speed %d%%  ·  Jump %d%%  ·  Size %d%%  ·  Bond %d%%" % [roundi(float(c.spd) * 100), roundi(float(c.jmp) * 100), roundi(float(c.get("size", 1.0)) * 100), roundi(float(c.get("bond", 0.0)) * 100)], 12, Color("#d8d0c4"))
	var looks: Array = []
	if G.pat != "plain": looks.append(G.pat + " coat")
	if int(G.ws): looks.append(Breed.WS[int(G.ws)] + " wings")
	if int(G.crest): looks.append("crest")
	if int(G.spk): looks.append("back spikes")
	if G.glow != "": looks.append("glowing")
	if G.eg: looks.append("shining eyes")
	_txt(Vector2(x + 32, y + 24), Breed.TMP.get(G.tmp, G.tmp) + "  ·  Looks: " + (", ".join(looks) if not looks.is_empty() else "plain"), 12, Color("#c8bca8"))
	y += 40
	var col := 0; var cw := r.size.x / 2.0 - 10.0; var lw := minf(130.0, cw - 144.0)   # two columns: a stat's name, its bar, its number
	for k in Breed.K:
		if bs[k] <= 0: continue
		var bx := x + (col % 2) * cw; var by := y + (col / 2) * 16
		_txt(Vector2(bx, by + 4), Breed.KN[k], 11, Color("#c8bca8"))
		var v: int = int(G.st[k])
		draw_rect(Rect2(bx + 110, by - 3, lw, 6), Color("#1a1410"))
		draw_rect(Rect2(bx + 110, by - 3, lw * minf(1.0, v / 100.0), 6), Color("#f6cf4e") if v >= bs[k] + 16 else Color("#8ab86a"))
		_txt(Vector2(bx + 118 + lw, by + 4), str(v), 11, Color.WHITE)
		col += 1
	if not G.mut.is_empty():
		_txt(Vector2(x, y + ceili(col / 2.0) * 16 + 10), " · ".join(G.mut.map(func(q): return Breed.MUT[q])), 12, Color("#d8b8ff"))


func _draw_pen(R: Rect2, x: float, y: float) -> void:
	var L = Breed.all(g)
	_txt(Vector2(x, y), "Choose two creatures. Only kinds that belong together can have young, and the young take after both parents without copying either.", 13, Color("#a8a2b4"))
	y += 22
	if L.is_empty(): _txt(Vector2(x, y + 20), "Your stables are empty.", 15, Color("#a8a2b4")); return
	var lw := R.size.x * 0.5 - 30
	var yy := y
	for o in L:
		var c: Dictionary = o.c; var G = Breed.genes(c)
		var s_: String = "A" if bsel[0] == c.id else ("B" if bsel[1] == c.id else "")
		var r := Rect2(x, yy, lw, 30)
		UIKit.card(self, r, Color("#3a2e1a") if s_ != "" else Color(0.09, 0.07, 0.11, 0.95))
		_txt(r.position + Vector2(8, 13), c.name, 14, Color.WHITE)
		_txt(r.position + Vector2(8, 26), "%s · gen %d · %s · bond %d%%%s" % [Mounts.SP[c.sp].n, int(G.gen), G.tmp, roundi(float(c.get("bond", 0.0)) * 100), "" if Breed.grown(g, c) else " · growing"], 11, Color("#a89a86"))
		_btn(Rect2(r.end.x - 214, yy + 3, 68, 24), ("✓ " if s_ == "A" else "") + "First", "bsel", [0, c.id], true, s_ == "A")
		_btn(Rect2(r.end.x - 142, yy + 3, 74, 24), ("✓ " if s_ == "B" else "") + "Second", "bsel", [1, c.id], true, s_ == "B")
		_btn(Rect2(r.end.x - 64, yy + 3, 60, 24), "Line", "blin", c.id)
		yy += 33
		if yy > R.end.y - 60: break
	# the right side: the pairing, or the young one just born
	var px := x + lw + 20; var pw := R.end.x - 24 - px
	if born != null:
		var o2 = Breed.find(g, born.id)
		if not o2.is_empty():
			_txt(Vector2(px, y + 4), "Born: a young " + Mounts.SP[o2.c.sp].n, 20, Color("#ffcf9a"))
			_wrap(Vector2(px, y + 26), born.msg + " It will be grown, and able to carry you, in two days.", 13, Color("#c8bca8"), pw)
			_brd_card(o2.c, Rect2(px, y + 70, pw, 230))
		return
	var A = Breed.find(g, bsel[0]); var B = Breed.find(g, bsel[1])
	if A.is_empty() or B.is_empty():
		_wrap(Vector2(px, y + 10), "Pick a First and a Second. Pairs need a bond of 20% or more, must be grown, and rest for a day afterwards. The same kind or the same family can have young; so can a griffin with a pegasus, a moonwing or a roc, and an aetherwing with a unicorn. Three generations that hold three unusual marks, one of them a true oddity, found a new breed.", 13, Color("#a8a2b4"), pw)
		return
	var a: Dictionary = A.c; var b: Dictionary = B.c
	var bad = Breed.check(g, a, b); var cp = Breed.compat(a, b)
	var ga = Breed.genes(a); var gb = Breed.genes(b)
	UIKit.card(self, Rect2(px, y, pw, 330), Color(0.08, 0.12, 0.08, 0.95)); draw_rect(Rect2(px, y, 4, 330), Color("#8ab86a") if cp else Color("#c0302a"))
	var yy2 := y + 20
	_txt(Vector2(px + 14, yy2), "%s and %s" % [a.name, b.name], 16, Color.WHITE); yy2 += 20
	var sps: Array = [a.sp] if a.sp == b.sp else [a.sp, b.sp]
	var what := ("A rare cross between two families. " if cp == 2 else "") + "The young one will be " + " or ".join(sps.map(func(q): return Breed.an(Mounts.SP[q].n))) + "." if cp else "These two cannot have young together."
	yy2 = _wrap(Vector2(px + 14, yy2), what, 13, Color("#c8bca8"), pw - 28)
	if cp:
		var u := func(p0, q0): return str(p0) if str(p0) == str(q0) else "%s or %s" % [p0, q0]
		yy2 = _wrap(Vector2(px + 14, yy2), "Coat: one parent's colour or a blend. Pattern: %s. Wings: %s. Temperament: most likely %s. Nothing is certain: a tenth of the time a trait falls back to plain, and now and then something new appears." % [u.call(ga.pat, gb.pat), u.call(Breed.WS[int(ga.ws)], Breed.WS[int(gb.ws)]), u.call(ga.tmp, gb.tmp)], 12, Color("#a8c8a0"), pw - 28)
		var col := 0
		for k in Breed.K:
			var lo := 999; var hi := -1
			for sp in sps:
				var bs = Breed.base(sp)
				if bs[k] <= 0: continue
				var m: float = (float(ga.st[k] if int(ga.st.get(k, 0)) > 0 else bs[k]) + float(gb.st[k] if int(gb.st.get(k, 0)) > 0 else bs[k])) / 2.0 * 0.75 + bs[k] * 0.25
				lo = mini(lo, roundi(maxf(bs[k] - 15, m - 5))); hi = maxi(hi, roundi(minf(bs[k] + 18, m + 5)))
			if hi < 0: continue
			_txt(Vector2(px + 14 + (col % 2) * (pw / 2.0 - 10), yy2 + 8 + (col / 2) * 15), "%s: %d to %d" % [Breed.KN[k], lo, hi], 11, Color("#d8d0c4"))
			col += 1
		yy2 += ceili(col / 2.0) * 15 + 14
	if not bad.is_empty():
		for t in bad: yy2 = _wrap(Vector2(px + 14, yy2), t, 13, Color("#ff9a8a"), pw - 28)
	else:
		_btn(Rect2(px + 14, yy2, 220, 28), "Pair them (%d coins)" % Breed.cost(a, b), "bgo", null, true, true)
		_txt(Vector2(px + 244, yy2 + 18), "Both rest for a day afterwards.", 12, Color("#a89a86"))


func _draw_lineage(R: Rect2, x: float, y: float) -> void:
	var B = Breed.ped(g)
	var o = Breed.find(g, lin_id)
	var e = Breed.ped_put(g, o.c) if not o.is_empty() else B.ped.get(lin_id)
	if e == null: _txt(Vector2(x, y), "No record of that creature.", 15, Color("#a8a2b4")); return
	_txt(Vector2(x, y + 6), "Lineage of " + e.n, 22, Color("#ffcf9a"))
	_btn(Rect2(R.end.x - 200, y - 10, 170, 26), "Breeding pen", "tab", "pen")
	y += 30
	if not o.is_empty(): _brd_card(o.c, Rect2(x, y, R.size.x - 48, 210)); y += 222
	var nm := func(id) -> String:
		var q = B.ped.get(id)
		if q == null: return "unknown, from the wild"
		return "%s (%s%s)" % [q.n, Mounts.SP.get(q.sp, {}).get("n", q.sp), "" if not Breed.find(g, id).is_empty() else ", no longer with you"]
	var par: String = " and ".join(e.p.map(nm)) if e.get("p") is Array else "tamed from the wild"
	_txt(Vector2(x, y), "Parents: " + par, 14, Color("#efe6d6")); y += 22
	if e.get("p") is Array:
		var gp: Array = []
		for pid in e.p:
			var q = B.ped.get(pid)
			gp.append(" and ".join(q.p.map(nm)) if q != null and q.get("p") is Array else "wild-born")
		_txt(Vector2(x, y), "Grandparents: " + " · ".join(gp), 13, Color("#c8bca8")); y += 22
	var kids: Array = []
	for k in B.ped:
		var q2 = B.ped[k]
		if q2.get("p") is Array and lin_id in q2.p: kids.append(nm.call(k))
	_txt(Vector2(x, y), "Young: " + (", ".join(kids) if not kids.is_empty() else "none yet"), 14, Color("#efe6d6")); y += 22
	var mk: Array = e.get("mk", [])
	_txt(Vector2(x, y), "Marks it carries: " + (", ".join(mk.map(func(m): return Breed.mark_name(m))) if not mk.is_empty() else "none"), 13, Color("#c8bca8")); y += 30
	var W = Breed.records(g)
	if not W.is_empty():
		_txt(Vector2(x, y), "Breeds on record", 15, Color("#f6cf4e")); y += 18
		for id in W:
			y = _wrap(Vector2(x, y + 4), W[id].n + ": " + W[id].desc, 12, Color("#d8d0c4"), R.size.x - 60)


func M_caravan() -> bool: return g.player.mv != null and g.player.mv.caravan_shop


# ---------------------------------------------------------------- the People page (RTABUI.people)

func _draw_people(R: Rect2, x: float, y: float) -> void:
	var S5 := Talk.st(g); var PE = g.people; var p = g.player
	y = title(R, x, y, "People", 26, Color("#ffcf9a"), "Everyone you have talked to, and how they feel about you. {key:talk} talks to whoever is near; type whatever you like. Romance is only for adults.", 12) + 22
	# married, courting, rings
	var lk = PE.lover_key()
	var two: bool = R.size.x < 1200.0 and (lk != null or S5.get("wed") != null)   # no room for the rings beside your sweetheart: they go under
	UIKit.card(self, Rect2(x, y, R.size.x - 48, 72 if two else 36), Color(0.12, 0.08, 0.1, 0.95))
	if S5.get("wed") != null:
		_txt(Vector2(x + 10, y + 23), "💍 Married to %s" % PE.name_of(S5.wed), 16, Color("#ffcf6a"))
		_btn(Rect2(x + 300, y + 5, 90, 26), "Divorce", "pdiv")
		if S5.wed == "n:Lefisha": _btn(Rect2(x + 396, y + 5, 210, 26), "Enter Lefisha's Lounge", "plounge", null, true, true)
	elif lk != null:
		var M0 := Talk.rel(g, lk)
		_txt(Vector2(x + 10, y + 23), "❀ %s %s" % ["Engaged to" if M0.st == "engaged" else "Courting", PE.name_of(lk)], 16, Color("#ff9ad8"))
		var bx := x + 300
		if M0.st == "engaged": _btn(Rect2(bx, y + 5, 170, 26), "Hold the wedding", "pwed", null, true, true); bx += 176
		_btn(Rect2(bx, y + 5, 100, 26), "Break up", "pbreak")
	else: _txt(Vector2(x + 10, y + 23), "Single.", 15, Color("#a8a2b4"))
	var rx := R.end.x - 24 - 540
	if two: rx = x + 10; y += 36
	_txt(Vector2(rx, y + 23), "Rings: %d" % int(S5.rings), 13, Color.WHITE)
	_btn(Rect2(rx + 66, y + 5, 170, 26), "Click again to buy" if ring_sure == "pring" else "Buy a ring (5,000)", "pring", null, p.coins >= People.RING)
	_txt(Vector2(rx + 246, y + 23), "Starlight: %d" % int(S5.star), 13, Color.WHITE)
	_btn(Rect2(rx + 336, y + 5, 200, 26), "Click again to buy" if ring_sure == "pstar" else "Ring of Starlight (150,000)", "pstar", null, p.coins >= People.STAR)
	y += 46
	# everyone you've met
	var met: Array = []
	for k in S5.r:
		var M: Dictionary = S5.r[k]
		if int(M.n) <= 0: continue
		var P: Dictionary = Talk.CACHE.get(k, {})
		if P.is_empty():
			var d0 = People.FOLK.filter(func(d): return "folk:" + d.fid == k)
			P = PE.persona_of(d0[0]) if not d0.is_empty() else Talk.persona(k, PE.name_of(k), YornCourt.extra(PE.name_of(k)))
		met.append({"P": P, "M": M})
	met.sort_custom(func(a, b): return (1 if a.M.st != "" else 0) > (1 if b.M.st != "" else 0) or ((1 if a.M.st != "" else 0) == (1 if b.M.st != "" else 0) and float(a.M.a) > float(b.M.a)))
	if met.is_empty(): _txt(Vector2(x, y + 20), "You have not talked to anyone yet. Walk up to someone in Aldmoor and press {key:talk}.", 15, Color("#a8a2b4")); return
	var cw := (R.size.x - 48 - 8) / 2.0
	for i in met.size():
		var P2: Dictionary = met[i].P; var M2: Dictionary = met[i].M
		var cx := x + (i % 2) * (cw + 8); var cy := y + (i / 2) * 84
		if cy > R.end.y - 110: _txt(Vector2(x, R.end.y - 40), "...and %d more" % (met.size() - i), 12, Color("#a8a2b4")); break
		var r := Rect2(cx, cy, cw, 78)
		UIKit.card(self, r, Color(0.1, 0.08, 0.06, 0.95))
		_txt(r.position + Vector2(10, 18), P2.name.left(1).to_upper() + P2.name.substr(1), 15, Color("#ffcf6a"))
		_txt(r.position + Vector2(18 + font.get_string_size(P2.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x, 18), P2.job, 11, Color("#a89a86"))
		var s := Talk.status(M2, P2)
		_txt(Vector2(r.end.x - 10 - font.get_string_size(Talk.STN.get(s, s), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x, r.position.y + 18), Talk.STN.get(s, s), 11, Color("#ff8a7a") if float(M2.a) < -15 else (Color("#7de07d") if float(M2.a) >= 55 else Color("#e8d8b8")))
		var a: float = M2.a
		var hs := ("✖".repeat(mini(5, ceili(-a / 20.0)))) if a < 0 else "♥".repeat(clampi(roundi(a / 20.0), 0, 5))
		_txt(r.position + Vector2(10, 36), hs, 13, Color("#7a6a5a") if a < 0 else Color("#ff6a7a"))
		var dd := int(S5.day) - int(M2.d)
		_txt(r.position + Vector2(90, 36), ("❀ %d  ·  " % roundi(float(M2.r)) if float(M2.r) > 0 and not P2.noRom else "") + "%d talks  ·  last %s" % [int(M2.n), "today" if dd <= 0 else ("yesterday" if dd == 1 else "%d days ago" % dd)], 11, Color("#a8a2b4"))
		# what you've learned
		var know: Array = []
		var lk2: Dictionary = M2.lk
		if lk2.has("likes"): know.append("loves " + ", ".join(P2.likes.map(func(k2): return Talk.D.T5TOP[k2].n)))
		if lk2.has("food"): know.append("favourite food: " + P2.food)
		if lk2.has("dis"): know.append("dislikes " + ", ".join(P2.dis.map(func(k2): return Talk.D.T5TOP[k2].n)))
		if lk2.has("fear"): know.append("afraid of " + P2.fear)
		if lk2.has("dream"): know.append("dream: " + P2.dream)
		if M2.get("want") != null: know.append("wants " + Talk.mat_name(g, M2.want))
		_txt(r.position + Vector2(10, 53), UIKit.cut(" · ".join(know) if not know.is_empty() else "Talk more to learn about them.", cw - 116, 11), 11, Color("#d8d0c4") if not know.is_empty() else Color("#7a6e5e"))
		_txt(r.position + Vector2(10, 70), "Usually " + PE.where(P2.key), 11, Color("#a89a86"))
		var tracking: bool = S5.get("track") == P2.key
		_btn(Rect2(r.end.x - 96, r.position.y + 50, 88, 22), "Stop" if tracking else "Track", "puntrack" if tracking else "ptrack", P2.key, true, tracking)


# ---------------------------------------------------------------- the Shrine of Lefisha and her Church (styChurch)

func _draw_church(R: Rect2, x: float, y: float) -> void:
	var PE = g.people; var C: Dictionary = PE.church(); var f := maxi(1, Skills.skill(g, "fth")); var d: int = PE.day()
	_txt(Vector2(x, y), "The Shrine of Lefisha", 26, Color("#fff0b0"))
	y += 24
	if C.m: _txt(Vector2(x, y), "Your standing in the Church of Lefisha: %s  ·  Faith %d/150  ·  %d prayers answered" % [People.RANKS[PE.rank()][1], f, int(C.n)], 14, Color("#e8dcc0"))
	else: _txt(Vector2(x, y), "People leave coins and flowers here. The Church of Lefisha takes anyone who asks.", 14, Color("#e8dcc0"))
	y += 22
	if not C.m:
		y = _wrap(Vector2(x, y + 10), "Take the vow, and you may pray here. What Lefisha answers depends on your Faith: twelve prayers, from a morning blessing at Faith 1 to the door of her own Lounge at Faith 150.", 15, Color.WHITE, R.size.x - 60)
		_btn(Rect2(x, y + 10, 330, 30), "Take the vow of the Church of Lefisha", "cvow", null, true, true)
		_btn(Rect2(x + 340, y + 10, 180, 30), "Talk to Lefisha", "ctalk")
		return
	var cw := (R.size.x - 48 - 16) / 3.0
	for i in People.PRAYERS.size():
		var P: Array = People.PRAYERS[i]
		var ok: bool = f >= int(P[0]); var used: bool = int(C.pr.get(str(i), -1)) == d
		var r := Rect2(x + (i % 3) * (cw + 8), y + (i / 3) * 78, cw, 72)
		UIKit.card(self, r, Color(0.1, 0.08, 0.06, 0.95)); draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color("#fff0b0") if ok else Color("#3e3124"))
		_txt(r.position + Vector2(12, 18), (P[1] if ok else "🔒 " + P[1]) + "   ", 14, Color("#fff0b0") if ok else Color("#9a8468"))
		_txt(r.position + Vector2(r.size.x - 70, 18), "Faith %d" % P[0], 11, Color("#a89a86"))
		_wrap(Vector2(r.position.x + 12, r.position.y + 36), P[2], 11, Color("#c8bca8"), cw - 110)
		if ok: _btn(Rect2(r.end.x - 98, r.position.y + 40, 90, 24), "Prayed today" if used else "Pray", "cpray", i, not used, not used)
	y += 4 * 78 + 6
	_wrap(Vector2(x, y), "Each prayer is answered once a day. Faith is a skill: raise it on the Level Up page. At Faith 150 the door of her Lounge opens to you.", 12, Color("#a89a86"), R.size.x - 60)
	_btn(Rect2(x, y + 26, 180, 28), "Talk to Lefisha", "ctalk")


## a house built, bought, grown, restyled or furnished: it is put up on its plot by the south wall straight away
func _house_door() -> void:
	if g.in_town and g.town.inside == "": g.town.rebuild_house()


## the Royal Housing Office (rOffice)
func _draw_housing(R: Rect2, x: float, y: float) -> void:
	var H: Dictionary = Aldmoor.rh(g); var t: int = int(H.tier)
	_txt(Vector2(x, y), "The Royal Housing Office", 26, Color("#f6cf4e"))
	y += 26
	if t <= 0:
		y = _wrap(Vector2(x, y), "A house in Aldmoor is where you wake up after a fall, where you sleep (and wake up Well Rested), and where you can keep chests, your own forge and a garden. Build a Cottage in the style you like, or buy a Townhouse outright.", 15, Color("#e8dcc0"), R.size.x - 60)
		y += 14
		var i := 0
		for k in Aldmoor.STYLES:
			_btn(Rect2(x + i * 250, y, 240, 30), "Build %s Cottage · %d" % [Breed.an(Aldmoor.STYLES[k].n), Aldmoor.PRICE.build], "hbuild", k, g.player.coins >= Aldmoor.PRICE.build, k == "timber"); i += 1
		y += 40
		_btn(Rect2(x, y, 300, 30), "Buy a Townhouse · %d" % Aldmoor.PRICE.buy, "hbuy", null, g.player.coins >= Aldmoor.PRICE.buy)
		return
	var T: Array = Aldmoor.TIERS[t]
	_txt(Vector2(x, y), "Your %s %s · %d × %d paces · chests %d/%d" % [Aldmoor.STYLES.get(H.style, Aldmoor.STYLES.timber).n, Aldmoor.TN[t], T[0], T[1], int(H.f.get("chest", 0)), Aldmoor.CH_MAX[t]], 15, Color("#e8dcc0"))
	y += 30
	if t < 4: _btn(Rect2(x, y, 320, 30), "Grow it into a %s · %d" % [Aldmoor.TN[t + 1], Aldmoor.PRICE.up[t + 1]], "hup", null, g.player.coins >= Aldmoor.PRICE.up[t + 1], true)
	else: _txt(Vector2(x, y + 20), "A Great Keep: there is no bigger house in Aldmoor.", 14, Color("#f6cf4e"))
	var i2 := 0
	for k in Aldmoor.STYLES:
		if k == H.style: continue
		_btn(Rect2(x + 340 + i2 * 200, y, 190, 30), "Restyle: %s · %d" % [Aldmoor.STYLES[k].n, Aldmoor.PRICE.style], "hstyle", k, g.player.coins >= Aldmoor.PRICE.style); i2 += 1
	y += 50
	_txt(Vector2(x, y), "Furnishings", 18, Color("#f6cf4e"))
	y += 12
	var cw := (R.size.x - 48 - 16) / 2.0
	for j in Aldmoor.FURN.size():
		var F: Array = Aldmoor.FURN[j]
		var have: int = int(H.f.get(F[0], 0)); var mx: int = Aldmoor.CH_MAX[t] if F[0] == "chest" else 1
		var r := Rect2(x + (j % 2) * (cw + 16), y + (j / 2) * 56, cw, 50)
		UIKit.card(self, r, Color(0.1, 0.08, 0.06, 0.95))
		_txt(r.position + Vector2(12, 20), F[1] + ("  (%d/%d)" % [have, mx] if F[0] == "chest" else ("  ✓" if have > 0 else "")), 15, Color("#fff0b0"))
		_txt(r.position + Vector2(12, 40), F[2], 11, Color("#c8bca8"))
		if have < mx: _btn(Rect2(r.end.x - 110, r.position.y + 10, 100, 28), "%d coins" % Aldmoor.PRICE[F[0]], "hfurn", F[0], g.player.coins >= Aldmoor.PRICE[F[0]])


## a shop in a town, or in a kingdom's market row (tshopUI)
func _draw_tshop(R: Rect2, x: float, y: float) -> void:
	var p = g.player; var sh: Dictionary = tshop
	if sh.is_empty(): return
	_head(x, y, sh.name, 24, Color("#f6cf4e"))
	y += 22
	var blurb: String = {"trink": "Custom trinkets made in the %s, with that land's own blessing on top of their usual powers." % str(Wild.WNAME.get(sh.bk, "wilds")).trim_prefix("The "),
		"alch": "Potions and elixirs. An elixir blesses you for a while.", "gem": "Cut gems for your wands: each teaches a spell.", "arms": "Weapons and armor from the local forges."}.get(sh.sk, "")
	y = _wrap(Vector2(x, y), blurb + " New stock every 30 minutes; better stock as the kingdom grows.", 13, Color("#c9c4d4"), R.size.x - 48) + 6
	var L: Array = g.roads.stock(sh)
	var TB: Array = g.prog.get("tbuy", [])
	for k in L.size():
		var it: Dictionary = L[k]
		var r := Rect2(x, y + k * 52, 44, 44)
		var nm: String; var sub: String; var col: Color
		match it.cat:
			"potion": nm = "Healing Potion"; sub = "Belt %d/5" % p.potions; col = Color("#ff9a9a")
			"elix": nm = it.name; sub = g.roads.elix_txt(it); col = Color("#9ae07a")
			_: nm = DB.full_name(it); sub = _short(it); col = ItemDraw.rc(it.rar)
		if it.cat in ["potion", "elix"]:
			UIKit.card(self, r, Color(0.08, 0.06, 0.1)); draw_rect(r, col, false, 1.5)
			draw_circle(r.get_center() + Vector2(0, 4), 12, col.darkened(0.2)); draw_rect(Rect2(r.get_center() + Vector2(-4, -16), Vector2(8, 10)), col.darkened(0.2))
		else: ItemDraw.slot(self, it, r)
		_txt(Vector2(x + 54, y + k * 52 + 18), nm, 15, col)
		_txt(Vector2(x + 54, y + k * 52 + 36), sub, 12, Color("#a8a2b4"))
		var c: int = g.roads.price(it)
		if it.cat != "potion" and it.sid in TB: _txt(Vector2(x + 470, y + k * 52 + 26), "Sold", 14, Color("#8a8494"))
		else: _btn(Rect2(x + 440, y + k * 52 + 7, 120, 30), "%d coins" % c, "tbuy", k, p.coins >= c, true)
	var E: Array = g.prog.get("elix", [])
	if not E.is_empty():
		var now := Time.get_unix_time_from_system()
		var yy: float = y + L.size() * 52 + 16
		_txt(Vector2(x, yy), "Your elixirs: " + ", ".join(E.filter(func(e): return float(e.u) > now).map(func(e): return "%s (%d min)" % [e.n, ceili((float(e.u) - now) / 60.0)])), 13, Color("#9ae07a"))


## an inn: a bed for the night, a round for the room, and the news
func _draw_inn(R: Rect2, x: float, y: float) -> void:
	var sh: Dictionary = tshop
	_txt(Vector2(x, y), sh.get("name", "The Inn"), 24, Color("#f6cf4e"))
	y += 26
	_txt(Vector2(x, y), "\"Welcome, traveller! A warm bed, a hot stew and all the gossip you can stand.\"", 15, Color("#e8dcc0"))
	y += 22
	var c: int = g.roads.inn_cost()
	var late := Aldmoor.late(g); var up: bool = not late and not Aldmoor.tired(g)   # (wide awake)
	_btn(Rect2(x, y, 260, 32), "Rest a while (%d coins): full health" % c, "tinn", "rest", g.player.coins >= c, true)
	_btn(Rect2(x + 270, y, 270, 32), "You only just got up" if up else "Sleep until %s (%d coins)" % ["morning" if late else "nightfall", c], "tinn", "sleep", g.player.coins >= c and not up)
	_btn(Rect2(x + 550, y, 200, 32), "Buy a round (%d coins)" % (c / 2), "tinn", "ale", g.player.coins >= c / 2)
	y += 58
	if g.prog.has("inn_talk"): y = _wrap(Vector2(x, y), str(g.prog.inn_talk), 15, Color("#ffd8a0"), R.size.x - 60) + 10
	_txt(Vector2(x, y), "News from the road:", 16, Color("#f6cf4e"))
	y += 22
	var D := Realms.dip(g)
	var lg: Array = D.log.slice(0, 6)
	if lg.is_empty(): lg = ["Quiet times."]
	for l in lg:
		y = _wrap(Vector2(x + 10, y), "· " + str(l), 13, Color("#c9c4d4"), R.size.x - 80) + 2


## the writings of a place (rstRead)
func _draw_rstlore(R: Rect2, x: float, y: float) -> void:
	var p = Structs.by.get(rst_read)
	if p == null: return
	var TT: Dictionary = Structs.T[p.t]
	_head(x, y, p.name, 24, Color("#e8d8b0"))
	y += 22
	_txt(Vector2(x, y), "%s · %s" % [Structs.CAT[TT.cat][0], Structs.COND[p.cond].n], 13, Color("#a89a86"))
	y += 24
	for l in g.structs.lore(p): y = _wrap(Vector2(x, y), l, 16, Color("#efe6d6"), minf(700.0, R.size.x - 60)) + 10
	_txt(Vector2(x, y + 6), "Copied into your Discovery Journal ({key:discover}).", 12, Color("#8a8494"))


## the Discovery Journal's tabs: places, expeditions, writings, realms and legends
func _draw_discover(R: Rect2, x: float, y: float) -> void:
	var tabs := [["places", "Places"], ["exp", "Expeditions" + (" (!)" if g.exped.ql().any(func(q): return q.s == "done") else "")], ["writ", "Writings"], ["realm", "Realms and legends"], ["vast", "The Vast"]]
	var tx := x + 300.0
	for t in tabs:
		var w: float = font.get_string_size(t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 22
		_btn(Rect2(tx, y - 22, w, 26), t[1], "jt", t[0], true, jt == t[0]); tx += w + 6
	match jt:
		"exp": _draw_jexp(R, x, y)
		"writ": _draw_jwrit(R, x, y)
		"realm": _draw_jrealm(R, x, y)
		"vast": g.vast.draw_journal(self, R, x, y)
		_: _draw_places(R, x, y)


func _draw_jexp(R: Rect2, x: float, y: float) -> void:
	_txt(Vector2(x, y), "Expeditions", 26, Color("#e8d8b0"))
	y += 24
	var L: Array = g.exped.ql().filter(func(q): return q.s != "claimed")
	if L.is_empty(): y = _wrap(Vector2(x, y), "No expeditions. Ilsabet Marrow, the cartographer in Aldmoor's Market Row, has work for explorers, and so do people in the settlements out in the world.", 14, Color("#c9c4d4"), R.size.x - 60) + 10
	var cw := (R.size.x - 48 - 8) / 2.0
	for i in L.size():
		var q: Dictionary = L[i]
		var r := Rect2(x + (i % 2) * (cw + 8), y + (i / 2) * 110, cw, 102)
		UIKit.well(self, r, 0.95)
		_txt(r.position + Vector2(12, 20), q.title, 15, Color("#7de07d") if q.s == "done" else Color("#e8d8b0"))
		_wrap(r.position + Vector2(12, 38), q.desc, 11, Color("#c9c4d4"), cw - 24)
		var mn: String = (" · 2 " + g.craft.MATI[q.rw.mat].n) if str(q.rw.mat) != "" and g.craft.MATI.has(q.rw.mat) else ""
		_txt(r.position + Vector2(12, 88), "Danger ~%d · %d coins%s" % [q.lv, q.rw.c, mn], 11, Color("#a89a86"))
		if q.s == "done": _btn(Rect2(r.end.x - 130, r.end.y - 32, 120, 26), "Claim reward", "rxclaim", q.id, true, true)
		else: _btn(Rect2(r.end.x - 90, r.end.y - 32, 80, 26), "Abandon", "rxabandon", q.id)
	y += ((L.size() + 1) / 2) * 110 + 8
	var st: int = g.exped.step(); var SS: Array = Expeditions.STORY
	UIKit.card(self, Rect2(x, y, R.size.x - 48, 60), Color(0.1, 0.08, 0.04, 0.95))
	_txt(Vector2(x + 12, y + 20), "The Unmapped Lands  %d/%d" % [mini(st, SS.size()), SS.size()], 15, Color("#ffd860"))
	_wrap(Vector2(x + 12, y + 38), ("%s: %s" % [SS[st][0], SS[st][1]]) if st < SS.size() else "Finished. You are a Pathfinder.", 11, Color("#e8dcc0"), R.size.x - 80)


func _draw_jwrit(R: Rect2, x: float, y: float) -> void:
	_txt(Vector2(x, y), "Writings", 26, Color("#e8d8b0"))
	y += 26
	var W: Dictionary = g.prog.get("rxWrit", {})
	var K: Array = W.keys(); K.sort_custom(func(a, b): return float(W[a].t) > float(W[b].t))
	if K.is_empty(): _wrap(Vector2(x, y), "Nothing yet. Read inscriptions, books and journals and they are copied here.", 14, Color("#c9c4d4"), R.size.x - 60); return
	for k in K:
		if y > R.end.y - 60: _txt(Vector2(x, y + 10), "and %d more" % (K.size() - K.find(k)), 12, Color("#8a8494")); break
		_txt(Vector2(x, y + 14), k, 14, Color("#e8d8b0"))
		y = _wrap(Vector2(x + 10, y + 30), str(W[k].text), 12, Color("#efe6d6"), R.size.x - 80) + 8


func _draw_jrealm(R: Rect2, x: float, y: float) -> void:
	_txt(Vector2(x, y), "The unmapped lands", 22, Color("#e8d8b0"))
	y += 12
	var RD: Dictionary = g.prog.get("realmD", {}); var B: Dictionary = g.prog.get("rflegBP", {})
	var keys: Array = Lands.data().RLAND.keys()
	var cw := (R.size.x - 48 - 16) / 3.0
	for i in keys.size():
		var k: String = keys[i]; var L: Dictionary = Lands.L(k)
		var seen: bool = g.exped.been(k) if k in Lands.SURFACE else int(RD.get(k, 0)) > 0
		var r := Rect2(x + (i % 3) * (cw + 8), y + (i / 3) * 52, cw, 46)
		UIKit.well(self, r, 0.95)
		_txt(r.position + Vector2(10, 18), L.n if seen else "???", 13, Color("#e8d8b0") if seen else Color("#8a8a90"))
		var sub: String = ("Danger %d+" % int(L.lv) if k in Lands.SURFACE else "Deepest: %d · danger %d+" % [int(RD.get(k, 0)), int(L.lv)]) if seen else ("Somewhere past the old edge of the map." if k in Lands.SURFACE else "Not on any map.")
		_txt(r.position + Vector2(10, 36), sub, 11, Color("#a89a86"))
	y += ((keys.size() + 2) / 3) * 52 + 24
	_txt(Vector2(x, y), "Legendary places", 22, Color("#ffd860"))
	y += 12
	var D: Dictionary = g.structs.dd()
	var lk: Array = Lands.data().RLEG.keys()
	for i in lk.size():
		var k2: String = lk[i]; var LG: Dictionary = Lands.leg(k2); var e: Dictionary = D.get(k2, {})
		var r2 := Rect2(x + (i % 3) * (cw + 8), y + (i / 3) * 52, cw, 46)
		UIKit.well(self, r2, 0.95)
		_txt(r2.position + Vector2(10, 18), LG.n if e.get("ex", false) else ("Marked on your map" if not e.is_empty() else "???"), 13, Color("#ffd860") if e.get("ex", false) else Color("#8a8a90"))
		var sb: String = ("Blueprint found" if B.has(k2) else ("Guardian defeated" if e.get("guard", false) else "Not yet conquered")) if e.get("ex", false) else "In " + Wild.WNAME[LG.land].replace("The ", "the ")
		_txt(r2.position + Vector2(10, 36), sb, 11, Color("#a89a86"))
	y += ((lk.size() + 2) / 3) * 52 + 24
	_txt(Vector2(x, y), "Designs found", 22, Color("#9fd0ff"))
	var names: Array = []
	for b in Lands.LEGBP + Expeditions.LOSTBP: names.append(b.n if B.has(b.leg) else "???")
	_wrap(Vector2(x, y + 22), " · ".join(names), 12, Color("#c9c4d4"), R.size.x - 60)


## Ilsabet Marrow, Royal Cartographer (rxCartUI)
func _draw_cart(R: Rect2, x: float, y: float) -> void:
	var E = g.exped
	_txt(Vector2(x, y), "Ilsabet Marrow, Royal Cartographer", 24, Color("#e8d8b0"))
	y += 24
	_txt(Vector2(x, y), "\"Half the world is blank on my maps, and the other half is wrong. Help me fix that, and I'll pay for it.\"", 14, Color("#c9c4d4"))
	y += 26
	var st: int = E.step(); var SS: Array = Expeditions.STORY
	UIKit.card(self, Rect2(x, y, R.size.x - 48, 92), Color(0.1, 0.08, 0.04, 0.95)); draw_rect(Rect2(x, y, R.size.x - 48, 92), Color("#ffd860"), false, UIKit.hairline(self))
	if st < SS.size():
		_txt(Vector2(x + 12, y + 20), "The Unmapped Lands · %d/%d: %s" % [st + 1, SS.size(), SS[st][0]], 15, Color("#ffd860"))
		_wrap(Vector2(x + 12, y + 38), SS[st][1], 13, Color("#efe6d6"), R.size.x - 80)
		if E.story_done(st): _btn(Rect2(x + 12, y + 60, 220, 26), "Tell her what you found", "rxstory", null, true, true)
		else: _txt(Vector2(x + 12, y + 80), "Not yet.", 11, Color("#8a8494"))
	else: _wrap(Vector2(x + 12, y + 24), "\"You've mapped more of the world than anyone alive. I'm putting your name on the edge of every chart.\"", 14, Color("#efe6d6"), R.size.x - 80)
	y += 104
	_draw_offer(R, x, y, true)
	_txt(Vector2(x, y + 146), "Your expeditions are in the Discovery Journal ({key:discover}), and the nearest shows at the right of your screen.", 12, Color("#8a8494"))


func _draw_offer(R: Rect2, x: float, y: float, cart: bool) -> void:
	var q: Dictionary = g.exped.offer
	UIKit.well(self, Rect2(x, y, R.size.x - 48, 120), 0.95)
	if q.is_empty():
		_wrap(Vector2(x + 12, y + 24), "\"Nothing new for you right now. Come back after you've seen more of the world.\"", 14, Color("#c9c4d4"), R.size.x - 80); return
	_txt(Vector2(x + 12, y + 22), q.title, 16, Color("#e8d8b0"))
	var yy := _wrap(Vector2(x + 12, y + 42), q.desc, 13, Color("#efe6d6"), R.size.x - 80)
	var mn: String = (", 2 " + g.craft.MATI[q.rw.mat].n) if str(q.rw.mat) != "" and g.craft.MATI.has(q.rw.mat) else ""
	_txt(Vector2(x + 12, yy + 10), "Danger around level %d · reward %d coins%s" % [q.lv, q.rw.c, mn], 11, Color("#a89a86"))
	_btn(Rect2(x + 12, y + 86, 200, 26), "Take this expedition" if cart else "I'll do it", "rxtake", null, true, true)
	_btn(Rect2(x + 220, y + 86, 160, 26), "Something else" if cart else "Not now", "rxnext" if cart else "rxno")


func _draw_rxask(R: Rect2, x: float, y: float) -> void:
	_txt(Vector2(x, y), "Someone needs help", 24, Color("#e8d8b0"))
	_draw_offer(R, x, y + 24, false)


## restoration (rxRestoreUI)
func _draw_rxrest(R: Rect2, x: float, y: float) -> void:
	var p = Structs.by.get(rx_place)
	if p == null: return
	var E = g.exped; var D: Dictionary = E.restore_def(p); var r: Dictionary = E.rr().get(p.id, {})
	_head(x, y, "Restore " + p.name, 24, Color("#e8d8b0"))
	y += 26
	_txt(Vector2(x, y), "Restored, it would become %s." % Expeditions.SVC[D.svc], 14, Color("#c9c4d4"))
	y += 28
	if r.get("s", "") == "work":
		_txt(Vector2(x, y), "Work is under way. It will be finished on day %d (today is day %d)." % [int(r.done) + 1, E.day() + 1], 15, Color("#efe6d6")); return
	for q in D.need:
		var m: Dictionary = g.craft.MATI[q[0]]
		_txt(Vector2(x, y), "%d× %s  (you have %d)" % [q[1], m.n, int(g.player.mats.get(q[0], 0))], 14, Color(DB.RC[mini(int(m.rar), 9)])); y += 20
	_txt(Vector2(x, y), "%d coins to pay the workers · takes %d day%s" % [D.coins, D.days, "s" if int(D.days) > 1 else ""], 14, Color("#f6cf4e")); y += 30
	_btn(Rect2(x, y, 240, 30), "Begin the restoration", "rxbegin", null, E.can_restore(p), true)


## a trading post (rxTradeUI)
func _draw_rxtrade(R: Rect2, x: float, y: float) -> void:
	var p = Structs.by.get(rx_place)
	if p == null: return
	_head(x, y, "%s: trading post" % p.name, 24, Color("#e8d8b0"))
	_txt(Vector2(x, y + 22), "Local goods, new every day.", 13, Color("#a89a86"))
	y += 44
	var st: Array = g.exped.trade_stock(p)
	for i in st.size():
		var m: Dictionary = st[i]; var c: int = g.exped.trade_price(m)
		_txt(Vector2(x, y + i * 36 + 18), m.n, 15, Color(DB.RC[mini(int(m.rar), 9)]))
		_btn(Rect2(x + 320, y + i * 36, 150, 28), "Buy for %d" % c, "rxbuy", i, g.player.coins >= c)


func _draw_places(R: Rect2, x: float, y: float) -> void:
	var D: Dictionary = g.structs.dd()
	var L: Array = D.keys().filter(func(id): return Structs.by.has(id)).map(func(id): return Structs.by[id])
	var nex: int = L.filter(func(p): return D[p.id].get("ex", false)).size()
	_txt(Vector2(x, y), "Discovery Journal", 26, Color("#e8d8b0"))
	_txt(Vector2(x, y + 24), "%d places found · %d explored" % [L.size(), nex], 14, Color("#a89a86"))   # under the title: the tabs share its row
	y += 36
	var tabs: Array = [["all", "Everything"]]
	for k in Structs.CAT: tabs.append([k, Structs.CAT[k][0]])
	var tx := x
	for t in tabs:
		var w: float = font.get_string_size(t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 22
		_btn(Rect2(tx, y, w, 26), t[1], "jf", t[0], true, jf == t[0]); tx += w + 6
	y += 40
	var show: Array = L.filter(func(p): return jf == "all" or Structs.T[p.t].cat == jf)
	show.sort_custom(func(a, b): return float(D[a.id].get("t", 0)) > float(D[b.id].get("t", 0)))
	if show.is_empty():
		_wrap(Vector2(x, y + 10), "Nothing yet. Ruins, towers and stranger things lie all over the lands beyond the walls. Anything you see is recorded here and on your map.", 15, Color("#c9c4d4"), R.size.x - 60)
		return
	var cw := (R.size.x - 48 - 16) / 3.0; var ch := 96.0
	var rows := int((R.end.y - 40 - y) / (ch + 8))
	for i in mini(show.size(), rows * 3):
		var p: Dictionary = show[i]; var e: Dictionary = D[p.id]; var TT: Dictionary = Structs.T[p.t]; var ex: bool = e.get("ex", false)
		var r := Rect2(x + (i % 3) * (cw + 8), y + (i / 3) * (ch + 8), cw, ch)
		UIKit.well(self, r, 0.95); draw_rect(Rect2(r.position, Vector2(4, ch)), Color(Structs.CAT[TT.cat][1]) if ex else Color("#5a5a60"))
		_txt(r.position + Vector2(12, 18), p.name if ex else "Unknown landmark", 14, Color(Structs.CAT[TT.cat][1]) if ex else Color("#9a9aa0"))
		_txt(r.position + Vector2(12, 34), ("%s · %s · " % [Structs.CAT[TT.cat][0], Structs.COND[p.cond].n] if ex else "") + Wild.WNAME.get(p.land, p.land), 11, Color("#a89a86"))
		_txt(r.position + Vector2(12, 48), Structs.dir_txt(p.x, p.z), 11, Color("#a89a86"))
		if ex:
			var info: String
			if TT.has("in"): info = "Explored %d of %d %s%s%s" % [int(e.get("fl", 0)), int(p.nf), "floors" if TT["in"][2] == "up" else "levels", " · puzzle solved" if e.get("puz", false) else (" · a puzzle remains" if TT.has("puz") else ""), " · guardian defeated" if e.get("guard", false) else (" · guarded" if TT.has("guard") else "")]
			else: info = "Open to the sky"
			_txt(r.position + Vector2(12, 64), info, 11, Color("#c8bca8"))
			var lt: String = g.structs.lore(p)[0] if e.get("lore", false) else "Its history is unknown. Look for inscriptions."
			_txt(r.position + Vector2(12, 80), lt.left(int(cw / 6.2)) + ("…" if lt.length() > int(cw / 6.2) else ""), 11, Color("#efe6d6") if e.get("lore", false) else Color("#8a8494"))
		else: _txt(r.position + Vector2(12, 64), "Get closer to learn what it is.", 11, Color("#8a8494"))
	if show.size() > rows * 3: _txt(Vector2(x, R.end.y - 40), "and %d more" % (show.size() - rows * 3), 12, Color("#8a8494"))


## sleeping deeply: something is dreaming nearby (rlDreamAsk)
func _draw_dreamask(R: Rect2, x: float, y: float) -> void:
	_txt(Vector2(x, y + 20), "You sleep deeply...", 26, Color("#d0b0ff"))
	y = _wrap(Vector2(x, y + 50), "Something is dreaming nearby, and its dream is wide enough to walk in. The Dreaming Lands are dangerous (around level %d)." % int(Lands.L("dream").lv), 15, Color("#e8dcc0"), minf(640.0, R.size.x - 60))
	_btn(Rect2(x, y + 14, 220, 32), "Walk in the dream", "dream", "go", true, true)
	_btn(Rect2(x + 230, y + 14, 160, 32), "Sleep on", "dream", "no")
