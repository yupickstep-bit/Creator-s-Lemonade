extends Node
## What you see of the powers (P.ui; what they do is powers.gd): the Powers page beside the Skills page (F9; mode "powers" of
## the station window), the four slots on the HUD with their waits and small counters, the pale layer on the health bar for
## a shield, and the banner for a new power or a fusion. It changes nothing itself: a click goes through Powers.buy and equip.

const DIR := "res://assets/ui/powers/%s.png"
const TABS := ["fists", "elements", "body", "speed", "hunter", "missions", "fusions"]
const GOLD := Color("#ffd84a")
const HEAD := Color("#ffe8b0")
const TEXT := Color("#efe6d6")
const DIM := Color("#a89a86")
const GOOD := Color("#9ae07a")
const BAD := Color("#ff9a8a")
const FUSE := Color("#ffb0e0")   # the fusions' own colour, beside the six groups'

var P: Powers
var g

# the page
var tab := "fists"
var sel := ""         # the power shown large
var fsel := ""        # the fusion shown large
var slot := -1        # the slot you clicked: the next power you click goes there
var carry := false    # the power shown is in your hand: the next slot you click takes it
var _for = null       # whose powers the page showed last, and in which frame
var _at := -9
var _mr := {}         # what the missions say of a power, asked once each time the page opens
var _ord := {}        # tab -> its powers, cheapest first, the mission ones last
var _tex := {}        # picture -> its texture, or null where there is none yet


# ---------------------------------------------------------------- small helpers

func tex(id: String) -> Texture2D:
	if not _tex.has(id): _tex[id] = ItemArt.soft(load(DIR % id)) if ResourceLoader.exists(DIR % id) else null
	return _tex[id]


## a secret power is only ??? and its hint until you have it
func secret(id: String) -> bool: return P.rank(id) == 0 and int(Powers.R[id].get("secret", 0)) != 0
func col(id: String) -> Color: return Color(Powers.D.groups[Powers.R[id].g].c)
func active(id: String) -> bool: return Powers.R[id].ty == "a"


## 12500 -> 12,500
static func n0(n: int) -> String:
	var s := str(n); var i := s.length() - 3
	while i > 0: s = s.insert(i, ","); i -= 3
	return s


## what picks slot i while the powers' key is held: its number, or the controller's button
func _n(i: int) -> String: return "ABXY"[i] if Pad.using else str(i + 1)
func _key(id: String) -> String:
	return g.final.key_name(id) if g.final.has_method("key_name") else OS.get_keycode_string(g.final.key_of(id) as Key)


## a power's picture in r ("" = a hidden one); where there is none yet, a stone in its group's colour with its first letter
func icon(ci: CanvasItem, r: Rect2, id: String, m := Color.WHITE) -> void:
	var hide := id == "" or secret(id)
	var t := tex("_secret" if hide else id)
	if t != null: ci.draw_texture_rect(t, r, false, m); return
	var c := (Color("#8a7a68") if hide else col(id)) * m
	_gem(ci, r.get_center(), r.size.x * 0.44, c.darkened(0.55)); _gem(ci, r.get_center(), r.size.x * 0.36, c.darkened(0.25))
	var s := "?" if hide else str(Powers.R[id].n).left(1); var z := int(r.size.x * 0.4)
	UIFont.text(ci, Vector2(r.get_center().x - UIKit.measure(s, z) / 2.0, UIKit.mid_base(r.get_center().y, z)), s, z, Color(1, 1, 1, m.a) * m)


func _gem(ci: CanvasItem, o: Vector2, h: float, c: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([o + Vector2(0, -h), o + Vector2(h, 0), o + Vector2(0, h), o + Vector2(-h, 0)]), c)


## five pips, as many lit as the rank
func _pips(ci: CanvasItem, at: Vector2, h: float, rank: int, c: Color) -> void:
	for i in 5:
		var o := at + Vector2(h + i * h * 2.5, 0)
		_gem(ci, o, h, Color("#5c4a36")); _gem(ci, o, h - 1.5, c if i < rank else Color("#17100b"))


## a box lit from its left edge in colour c
func _lit(ci: CanvasItem, r: Rect2, c: Color, a: float) -> void:
	var c0 := Color(c, 0.0); var c1 := Color(c, a)
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([c1, c0, c0, c1]))


## how far a text really reaches on the page. Its letters are whole pixels high (UIFont.line), so on a page drawn smaller a line comes
## out up to a twentieth longer than its size says: whatever goes on right behind it asks here
func _wide(s0, s: String, size: int) -> float:
	var k: float = (s0.get_viewport().get_final_transform() * s0.get_global_transform_with_canvas() * UIKit.drawing(s0)).get_scale().x
	return UIFont.at(size).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(1, roundi(size * k - 0.01))).x / k


func _over(s0, r: Rect2) -> bool: return r.has_point(UIKit.unscale(s0, s0.get_local_mouse_position()))


func _button(s0, r: Rect2, label: String, a: String, arg = null, on := true, hot := false, size := 15, tc := Color(0, 0, 0, 0)) -> void:
	UIKit.button(s0, r, label, on, hot, on and _over(s0, r), size, tc)
	s0.buttons.append({"rect": r, "act": a, "arg": arg, "on": on})


## is there a new power your purse can pay for (in one group)? The tip, the inventory's button and the tabs ask
func invites(group := "") -> bool:
	var n := P.purse()
	return Powers.IDS.any(func(id): return P.rank(id) == 0 and P.cost(id) > 0 and P.cost(id) <= n and (group == "" or Powers.R[id].g == group))


## what the missions say of a power you can't buy: {started, done, story, goal, have, need, where, who}, all optional
func _row(id: String) -> Dictionary:
	if not _mr.has(id): _mr[id] = P.mis.row(id) if P.mis else {}
	return _mr[id]


func _fuses(id: String) -> Array: return Powers.FU.keys().filter(func(f): return id in [Powers.FU[f].a, Powers.FU[f].b])


# ---------------------------------------------------------------- the page

## the two pages behind F9, as tabs at the head of both. Returns where the rest of that line may begin
func doors(s0, x: float, y: float) -> float:
	P.S().pg = s0.mode   # F9 opens the one you used last
	for d in [["skills", "Traditions"], ["powers", "Powers"]]:
		var r := Rect2(x, y - 26.0, UIKit.measure(d[1], 20) + 44.0, 35)
		_button(s0, r, d[1], "podoor", d[0], true, s0.mode == d[0], 20, HEAD if s0.mode == d[0] else Color("#b8a488"))
		if d[0] == "powers" and s0.mode != "powers" and invites(): _gem(s0, Vector2(r.end.x - 8, r.position.y + 6), 6, GOLD)
		x = r.end.x + 6.0
	return x + 12.0


## the page opens: nothing is in your hand, and something worth a look is shown
func _open() -> void:
	var now := Engine.get_process_frames(); var me := P.S()
	if now - _at > 2 or not is_same(_for, me):
		slot = -1; carry = false; _mr.clear()
		if not is_same(_for, me): tab = "fists"; sel = ""; fsel = ""
		if sel == "": sel = _pick(tab)
	_at = now; _for = me


## a tab's powers, cheapest first, the ones from missions last
func order(t: String) -> Array:
	if not _ord.has(t):
		var L: Array = Powers.IDS.filter(func(id): return Powers.R[id].g == t)
		var k := func(id) -> int: return (1000000 if Powers.R[id].get("m", 0) else int(Powers.R[id].price)) * 100 + int(Powers.R[id].i)
		L.sort_custom(func(a, b): return k.call(a) < k.call(b))
		_ord[t] = L
	return _ord[t]


## what to show first in a tab: a new one you can pay for, else one of yours, else the first
func _pick(t: String) -> String:
	var L := order(t)
	for id in L: if P.rank(id) == 0 and P.cost(id) > 0 and P.cost(id) <= P.purse(): return id
	for id in L: if P.rank(id) > 0: return id
	return L[0]


func draw(s0, R: Rect2, x: float, y: float) -> void:
	_open()
	var small: bool = R.size.x > s0.win.size.x   # drawn smaller to fit: it takes all the width there is, and may run further down
	var W := R.size.x - (28.0 if small else 48.0); var k: float = (s0.win.size.x - 16.0) / R.size.x if small else 1.0
	var end := R.position.y + (R.size.y - UIKit.n("pad", "foot", 28)) / k - 9.0
	var hx := doors(s0, x, y)
	if _ban.is_empty(): s0._txt(Vector2(hx, y), "%d of %d are yours" % [P.owned().size(), Powers.IDS.size()], 14, DIM)   # (a banner lies there)
	if tex("_exp"):   # by the purse in the corner, which Stations writes before a page is drawn smaller
		s0.draw_texture_rect(tex("_exp"), Rect2(UIKit.unscale(s0, Vector2(s0.win.end.x - 56.0 - s0._coins_w(), s0.win.position.y + 16.0)), Vector2(26, 26) / UIKit.drawing(s0).get_scale().x), false)
	_tabs(s0, x, y + 19.0, W)
	var dw := clampf(W * 0.34, 390.0, 470.0); var gw := W - dw - 12.0
	var top := y + 58.0; var foot := end - 120.0
	var A := Rect2(x, top, gw, foot - 10.0 - top); var D := Rect2(x + gw + 12.0, top, dw, A.size.y)
	if tab == "fusions": _fusion_grid(s0, A); _fusion_detail(s0, D)
	else:
		var L := order(tab); var cw := (gw - 12.0) / 3.0; var ch := minf(100.0, (A.size.y - 24.0) / 5.0)
		for i in L.size(): _card(s0, Rect2(x + (i % 3) * (cw + 6.0), top + (i / 3) * (ch + 6.0), cw, ch), L[i])
		_detail(s0, D, sel)
	_slots(s0, Rect2(x, foot, gw, 120))
	_total(s0, Rect2(D.position.x, foot + 22.0, dw, 98))


func _tabs(s0, x: float, y: float, W: float) -> void:
	var L := []; var sum := 0.0
	for t in TABS:
		var s := "Fusions  %d/%d" % [Powers.FU.keys().filter(P.known).size(), Powers.FU.size()] if t == "fusions" else "%s  %d/%d" % [Powers.D.groups[t].n, order(t).filter(func(id): return P.rank(id) > 0).size(), order(t).size()]
		L.append([t, s, UIKit.measure(s, 14), FUSE if t == "fusions" else Color(Powers.D.groups[t].c)]); sum += L[-1][2]
	var pad := (W - 6.0 * (L.size() - 1) - sum) / L.size()
	for t in L:
		var r := Rect2(x, y, t[2] + pad, 30)
		_button(s0, r, t[1], "potab", t[0], true, tab == t[0], 14, (t[3] as Color).lightened(0.25))
		if tab == t[0]: s0.draw_rect(Rect2(r.position.x + 5, r.end.y - 4, r.size.x - 10, 2), t[3])
		if t[0] != "fusions" and invites(t[0]): _gem(s0, Vector2(r.end.x - 8, r.position.y + 7), 5, GOLD)
		x = r.end.x + 6.0


## a word or two on a card for where you stand with a power: [words, price, colour]
func state(id: String) -> Array:
	var c := P.cost(id); var rk := P.rank(id); var pay := GOLD if P.purse() >= c else DIM
	if rk == 0:
		if c > 0: return ["", n0(c), pay]
		if secret(id): return ["Secret", "", DIM]
		var q := _row(id); var on: bool = q.get("started", false)
		return ["Mission %s/%s" % [n0(int(q.get("have", 0))), n0(int(q.need))] if on and int(q.get("need", 0)) > 1 else "Mission", "", Color("#ffe08a") if on else DIM]
	if P.worn(id): return ["Equipped", "", GOLD]
	if c < 0: return ["Highest rank", "", GOOD]
	return ["Rank %d" % (rk + 1), n0(c), pay]


func _card(s0, r: Rect2, id: String) -> void:
	var rk := P.rank(id); var c := P.cost(id); var can := c > 0 and P.purse() >= c; var gc := col(id); var worn := P.worn(id)
	var on := sel == id; var bright := rk > 0 or can
	UIKit.card(s0, r, Color("#2c2015") if rk > 0 else Color("#1c140d") if can else Color("#120d09"))
	if bright: _lit(s0, r, gc, 0.30 if rk > 0 else 0.16)
	if _over(s0, r): s0.draw_rect(r, Color(1, 1, 1, 0.06))
	s0.draw_rect(r, HEAD if on else (GOLD if worn else (Color(gc, 0.6) if can and rk == 0 else Color("#4a3a2a") if rk > 0 else Color("#2e241a"))), false, 2.0 if on or worn else 1.5 if can and rk == 0 else UIKit.hairline(s0))
	var z := minf(84.0, r.size.y - 16.0); var ir := Rect2(r.position + Vector2(8, 8), Vector2(z, z))
	s0.draw_rect(ir, Color(0.03, 0.02, 0.015, 0.75)); s0.draw_rect(ir, Color(gc, 0.7 if rk > 0 else 0.3), false, UIKit.hairline(s0))
	icon(s0, ir.grow(-3), id, Color.WHITE if rk > 0 else Color(0.9, 0.88, 0.86) if can else Color(0.58, 0.55, 0.52))
	var tx := ir.end.x + 10.0; var w := r.end.x - 8.0 - tx; var y := r.position.y + r.size.y / 2.0
	var nm := P._nm(id); var fz := UIKit.fit_size(nm, w, 16, 13)
	s0._txt(Vector2(tx, y - 16.0), UIKit.cut(nm, w, fz), fz, Color("#fff4dc") if rk > 0 else TEXT if can else DIM)
	_pips(s0, Vector2(tx, y - 0.5), 5.0, rk, gc)
	var st := state(id)
	if st[0] != "": s0._txt(Vector2(tx, y + 26.0), st[0], 14, st[2] if st[1] == "" else TEXT if can else DIM); tx += UIKit.measure(st[0] + "  ", 14)
	if st[1] != "":
		if tex("_exp"): s0.draw_texture_rect(tex("_exp"), Rect2(tx - 2.0, y + 11.0, 18, 18), false, Color.WHITE if can else Color(0.5, 0.5, 0.5)); tx += 20.0
		s0._txt(Vector2(tx, y + 26.0), st[1], 14, st[2])
	if worn: _tag(s0, ir.position + Vector2(-2, -2), P.S().eq.find(id))
	if worn and can: s0.draw_colored_polygon(PackedVector2Array([Vector2(r.end.x - 20, r.end.y - 12), Vector2(r.end.x - 14, r.end.y - 20), Vector2(r.end.x - 8, r.end.y - 12)]), GOLD)   # you can pay for its next rank
	s0.buttons.append({"rect": r, "act": "popick", "arg": id, "on": true})


## the number of the slot a power is in, on the corner of its picture
func _tag(ci: CanvasItem, at: Vector2, i: int) -> void:
	ci.draw_rect(Rect2(at, Vector2(17, 17)), Color("#1a120b")); ci.draw_rect(Rect2(at, Vector2(17, 17)), GOLD, false, 1.5)
	UIFont.text(ci, at + Vector2(8.5 - UIKit.measure(str(i + 1), 13) / 2.0, 13.0), str(i + 1), 13, GOLD, 2)


# ---------------------------------------------------------------- one power, large

func _detail(s0, D: Rect2, id: String) -> void:
	var o: Dictionary = Powers.R[id]; var rk := P.rank(id); var hide := secret(id); var gc := col(id); var c := P.cost(id); var no := P.why_not()
	var at: int = P.S().eq.find(id)
	var ms: bool = rk == 0 and c < 0
	UIKit.panel(s0, D, "inset", false)
	_lit(s0, D.grow(-4), gc, 0.10)
	var x := D.position.x + 16.0; var w := D.size.x - 32.0; var y := D.position.y + 16.0
	var ir := Rect2(x, y, 92, 92)
	s0.draw_rect(ir, Color(0.03, 0.02, 0.015, 0.8)); s0.draw_rect(ir, gc if rk > 0 else Color(gc, 0.45), false, 2.0)
	icon(s0, ir.grow(-3), id, Color.WHITE if rk > 0 or not ms else Color(0.6, 0.58, 0.56))
	var tx := ir.end.x + 12.0; var tw := D.end.x - 14.0 - tx
	var nm := P._nm(id); var fz := UIKit.fit_size(nm, tw, 22, 15)
	s0._txt(Vector2(tx, y + 22), nm, fz, gc.lightened(0.4))
	s0._txt(Vector2(tx, y + 43), ("Rank %d of 5" % rk if rk < 5 else "Rank 5, the highest") if rk > 0 else ("Secret" if hide else "From a mission" if ms else "Not yours yet"), 15, GOLD if rk > 0 else DIM)
	if not hide:
		var how := "Works by itself while it is equipped."
		if active(id): how = ("Press %s+%s to use it." % [_key("power"), _n(at)] if at >= 0 else "You use it: hold %s and press its slot's %s." % [_key("power"), "button" if Pad.using else "number"]) + " Ready again after %s s." % rest(id, maxi(1, rk))
		s0._wrap(Vector2(tx, y + 64), how, 13, DIM, tw)
	y = ir.end.y + 28.0
	if hide: y = s0._wrap(Vector2(x, y), "\"%s\"" % str(o.hint), 17, HEAD, w) + 8.0
	else:
		y = _words(s0, Vector2(x, y), id, maxi(1, rk), 17, w) - 6.0
		if ms and str(_row(id).get("story", "")) != "": y -= 10.0   # a mission under way: its story takes the ranks' place
		else: y = _ladder(s0, Vector2(x, y), id, rk, w)
	if ms: _mission(s0, D, id, y)
	else:
		_fusions_of(s0, id, Vector2(x, y + 22.0), w, D.end.y - 90.0)
		_buttons(s0, D, id, rk, c, at, no)


## what a power does, its numbers standing out
func _words(s0, p: Vector2, id: String, r: int, size: int, w: float) -> float:
	var s := Powers.words(id, r); var hot := {}; var at := 0
	for v in values(id, r): for i in range(v[0] - int(s[maxi(0, v[0] - 1)] == "+"), v[0] + str(v[1]).length()): hot[i] = true
	for ln in UIKit.wrap_lines(s, w, size):
		var i := 0; var x := p.x
		while i < ln.length():   # a stretch of one colour at a time
			var j := i + 1
			while j < ln.length() and hot.has(at + j) == hot.has(at + i): j += 1
			var t := ln.substr(i, j - i)
			s0._txt(Vector2(x, p.y), t, size, GOLD if hot.has(at + i) else TEXT)
			x += _wide(s0, t, size); i = j
			if t.ends_with(" ") or ln.substr(i, 1) == " ": x = ceilf(x)   # (_txt goes to the nearest whole pixel, and this face's spaces are too thin to lose half of one)
		at += ln.length() + 1; p.y += size + 5
	return p.y


## the numbers in a power's words at a rank, in the order they stand there: [[where, text], ...]
static func values(id: String, r: int) -> Array:
	var s := Powers.words(id, r); var L: Array = []; var parts := str(Powers.R[id].d).split("{"); var at := parts[0].length()
	for i in range(1, parts.size()):
		var lit := parts[i].get_slice("}", 1)   # the plain words after this number
		var to := s.length() - lit.length() if i == parts.size() - 1 else s.find(lit, at)
		L.append([at, s.substr(at, to - at)]); at = to + lit.length()
	return L


## how long an active power needs at a rank
static func rest(id: String, r: int) -> String: return Powers.num(lerpf(float(Powers.R[id].cd[0]), float(Powers.R[id].cd[1]), (r - 1) / 4.0))


## what each of the five ranks makes of those numbers: what you have is lit, the next step is green
func _ladder(s0, p: Vector2, id: String, rk: int, w: float) -> float:
	var V := range(1, 6).map(func(r): return values(id, r).map(func(q): return q[1])); var rows := []
	for i in V[0].size():
		var row := V.map(func(v): return v[i])
		if row[0] != row[4] and not row in rows: rows.append(row)
	if active(id) and Powers.R[id].cd[0] != Powers.R[id].cd[1]: rows.append(range(1, 6).map(func(r): return "wait %s s" % rest(id, r)))
	if rows.is_empty(): return p.y
	var cw := (w - 16.0) / 5.0; var gc := col(id)
	for i in 5:
		var r := Rect2(p.x + i * (cw + 4.0), p.y, cw, 24.0 + rows.size() * 17.0); var c := GOLD if i + 1 == rk else GOOD if i == rk and rk > 0 else DIM
		UIKit.card(s0, r, Color("#2c2015") if i < rk else Color("#100b07"))
		if i < rk: _lit(s0, r, gc, 0.35)
		s0.draw_rect(r, c if i + 1 == rk or (i == rk and rk > 0) else Color("#3a2e22"), false, 1.5)
		s0._txt(Vector2(r.get_center().x, r.position.y + 15.0), "Rank %d" % (i + 1), 12, c, true)
		for n in rows.size():
			var s: String = rows[n][i]
			s0._txt(Vector2(r.get_center().x, r.position.y + 32.0 + n * 17.0), s, UIKit.fit_size(s, cw - 6.0, 13 if s.begins_with("wait") else 15, 11), c if c != DIM else TEXT if rk == 0 else DIM, true)
	return p.y + 24.0 + rows.size() * 17.0


## the powers it fuses with: the fusion is ??? until you have found it
func _fusions_of(s0, id: String, p: Vector2, w: float, end: float) -> void:
	var F := _fuses(id); var x := p.x + 72.0
	if F.is_empty(): return
	s0.draw_rect(Rect2(p.x, p.y - 8.0, w, UIKit.hairline(s0)), Color(FUSE, 0.35)); p.y += 4.0
	for f in F:
		var q: Dictionary = Powers.FU[f]; var on := P.known(f); var s := "With %s: " % Powers.R[q.b if q.a == id else q.a].n
		var L := UIKit.wrap_lines(str(q.d) if on else "Equip both to find out what they do together.", w - 72.0, 13)
		if p.y + 22.0 + L.size() * 17.0 > end: return
		_pair(s0, p, 37.0, q, true, 1.0 if on else 0.45)
		s0._txt(Vector2(x, p.y + 14.0), s, 14, DIM); s0._txt(Vector2(x + _wide(s0, s, 14) + 3.0, p.y + 14.0), str(q.n) if on else "???", 14, FUSE if on else TEXT)
		for i in L.size(): s0._txt(Vector2(x, p.y + 32.0 + i * 17.0), L[i], 13, Color("#c9c0b0") if on else DIM)
		p.y += maxf(46.0, 30.0 + L.size() * 17.0)


func _buttons(s0, D: Rect2, id: String, rk: int, c: int, at: int, no: String) -> void:
	var x := D.position.x + 16.0; var w := D.size.x - 32.0; var y := D.end.y - 56.0; var short := c - P.purse()
	var s := ""; var sc := DIM
	if c > 0 and short > 0: s = "%s more Power EXP to go." % n0(short)
	elif c > 0 and rk == 0: s = "You have %s Power EXP." % n0(P.purse()); sc = GOOD
	elif rk > 0 and no != "": s = no; sc = BAD   # (what the purse lacks comes first: the line over the slots says the other as well)
	if rk > 0 and carry and at < 0 and not (null in P.S().eq): s = "All four slots are full: click the one it should take."; sc = GOLD
	if s != "": s0._txt(Vector2(x, y - 12.0), UIKit.cut(s, w, 14), 14, sc)
	if rk == 0: _button(s0, Rect2(x, y, w, 42), "Buy for %s" % n0(c), "pobuy", null, short <= 0, short <= 0, 18); return
	var half := (w - 8.0) / 2.0
	if c > 0: _button(s0, Rect2(x, y, half, 42), "Rank %d for %s" % [rk + 1, n0(c)], "pobuy", null, short <= 0, false, 16)
	var r := Rect2(x + half + 8.0, y, half, 42) if c > 0 else Rect2(x, y, w, 42)
	if at >= 0: _button(s0, r, "Take off", "pooff", null, no == "", false, 16)
	else: _button(s0, r, "Equip", "poequip", null, no == "", no == "", 16)


## a power you have to earn: its story, the goal, how far you are, and where it begins
func _mission(s0, D: Rect2, id: String, y: float) -> void:
	var x := D.position.x + 16.0; var w := D.size.x - 32.0; var q := _row(id)
	if secret(id): s0._wrap(Vector2(x, y + 4.0), "A secret power. Do what the words say and it is yours.", 14, DIM, w); return
	y = s0._wrap(Vector2(x, y + 24.0), str(q.get("goal", "")) if str(q.get("goal", "")) != "" else "Earned in a mission.", 15, HEAD, w)
	var need := int(q.get("need", 0))
	if need > 1:
		var r := Rect2(x, y - 8.0, w, 18); var have := clampi(int(q.get("have", 0)), 0, need); var s := "%s of %s" % [n0(have), n0(need)]
		UIKit.card(s0, r, Color("#0a0705")); s0.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2((w - 4.0) * have / need, 14)), Color("#8a6a24")); s0.draw_rect(r, Color("#5c4a36"), false, UIKit.hairline(s0))
		s0._txt(Vector2(r.get_center().x, r.position.y + 14.0), s, 13, TEXT, true); y += 32.0
	var wh := str(q.get("where", "")); var who := str(q.get("who", ""))
	if not q.get("started", false) and wh + who != "": y = s0._wrap(Vector2(x, y + 2.0), ("Speak to %s, %s." % [who, wh] if who != "" and wh != "" else who + wh), 15, GOOD, w)
	var room := int((D.end.y - 12.0 - y) / 18.0); var said := ""   # of its story, the whole sentences there is room for
	for t in str(q.get("story", "")).replace("? ", "?|").replace("! ", "!|").replace(". ", ".|").split("|", false):
		if UIKit.wrap_lines(said + t, w, 13).size() > room: break
		said += t + " "
	s0._wrap(Vector2(x, y + 10.0), said, 13, Color("#c9c0b0"), w)


# ---------------------------------------------------------------- the fusions

func _fusion_grid(s0, A: Rect2) -> void:
	var cw := (A.size.x - 12.0) / 3.0; var ch := minf(80.0, (A.size.y - 30.0) / 6.0); var L: Array = Powers.FU.keys()
	if fsel == "": fsel = L[0]
	for f in L: if P.fused(f) and not P.known(fsel): fsel = f
	for i in L.size():
		var f: String = L[i]; var q: Dictionary = Powers.FU[f]; var on := P.known(f); var at := P.fused(f)
		var r := Rect2(A.position.x + (i % 3) * (cw + 6.0), A.position.y + (i / 3) * (ch + 6.0), cw, ch)
		UIKit.card(s0, r, Color("#2c2015") if on else Color("#120d09"))
		if on: _lit(s0, r, FUSE, 0.22)
		if _over(s0, r): s0.draw_rect(r, Color(1, 1, 1, 0.06))
		s0.draw_rect(r, HEAD if fsel == f else (GOLD if at else Color("#4a3a2a") if on else Color("#2e241a")), false, 2.0 if fsel == f or at else UIKit.hairline(s0))
		var z := ch - 20.0
		_pair(s0, r.position + Vector2(8, 10), z, q, on)
		var tx := r.position.x + 8.0 + z * 1.65 + 10.0; var w := r.end.x - 8.0 - tx; var nm := str(q.n) if on else "???"; var fz := UIKit.fit_size(nm, w, 16, 12)
		s0._txt(Vector2(tx, r.get_center().y + (0.0 if on else 6.0)), UIKit.cut(nm, w, fz), fz, HEAD if on else DIM)
		if on: s0._txt(Vector2(tx, r.get_center().y + 18.0), "At work" if at else "Found", 13, GOLD if at else DIM)
		s0.buttons.append({"rect": r, "act": "pofuse", "arg": f, "on": true})


## a fusion's two powers side by side, the second half behind the first
func _pair(ci: CanvasItem, p: Vector2, z: float, q: Dictionary, on: bool, a := 1.0) -> void:
	for k in ["b", "a"]:
		var r := Rect2(p + Vector2(z * 0.65 if k == "b" else 0.0, 0), Vector2(z, z)); var id: String = q[k] if on else ""
		ci.draw_rect(r, Color(0.05, 0.035, 0.025, a)); ci.draw_rect(r, Color(col(id) if on else Color("#4a3a2a"), 0.7 * a), false, 1.5)
		icon(ci, r.grow(-3), id, Color(1, 1, 1, a) if on else Color(0.45, 0.43, 0.4, a))


func _fusion_detail(s0, D: Rect2) -> void:
	UIKit.panel(s0, D, "inset", false); _lit(s0, D.grow(-4), FUSE, 0.08)
	var x := D.position.x + 16.0; var w := D.size.x - 32.0; var y := D.position.y + 16.0; var q: Dictionary = Powers.FU[fsel]; var on := P.known(fsel)
	_pair(s0, Vector2(x + w / 2.0 - 74.0, y), 90.0, q, on)
	y += 122.0
	var nm := str(q.n) if on else "???"
	s0._txt(Vector2(x + w / 2.0, y), nm, UIKit.fit_size(nm, w, 24, 16), FUSE.lightened(0.3), true); y += 30.0
	if on:
		y = s0._wrap(Vector2(x, y), str(q.d), 16, TEXT, w) + 10.0
		for id in [q.a, q.b]:
			var own := P.rank(id) > 0
			s0._txt(Vector2(x, y), str(Powers.R[id].n), 15, col(id).lightened(0.3))
			s0._txt(Vector2(x + w - UIKit.measure("equipped" if P.worn(id) else "yours" if own else "not yours yet", 13), y), "equipped" if P.worn(id) else "yours" if own else "not yours yet", 13, GOLD if P.worn(id) else TEXT if own else DIM); y += 24.0
	else: y = s0._wrap(Vector2(x, y), "Not found yet. Some pairs of powers change each other when you equip both.", 16, TEXT, w) + 6.0
	s0._wrap(Vector2(x, D.end.y - 46.0), "A fusion works by itself while both of its powers are equipped.", 13, DIM, w)


# ---------------------------------------------------------------- the foot: your four slots, and what they add up to

func _slots(s0, A: Rect2) -> void:
	var no := P.why_not(); var E: Array = P.S().eq; var w := (A.size.x - 18.0) / 4.0; var beat := 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.006)
	var s := "Your four slots. A power works only while it is in one."; var sc := DIM
	if no != "": s = no + " You can still buy."; sc = BAD
	elif slot >= 0: s = "Slot %d: now click the power it should hold." % (slot + 1); sc = GOLD
	elif carry: s = "Click a slot to put %s there." % P._nm(sel); sc = GOLD
	s0._txt(A.position + Vector2(2, 13), s, 14, sc)
	for i in 4:
		var r := Rect2(A.position.x + i * (w + 6.0), A.position.y + 22.0, w, 98); var id = E[i]; var call_: bool = no == "" and (slot == i or (carry and slot < 0))
		UIKit.well(s0, r)
		if id != null: _lit(s0, r.grow(-3), col(id), 0.28)
		if no == "" and _over(s0, r): s0.draw_rect(r.grow(-2), Color(1, 1, 1, 0.06))
		if call_: s0.draw_rect(r.grow(-1), Color(GOLD, beat), false, 2.5)
		var ir := Rect2(r.position + Vector2(10, 25), Vector2(62, 62)); var tx := ir.end.x + 8.0; var tw := r.end.x - 8.0 - tx
		s0._txt(r.position + Vector2(11, 18), "%s+%s" % [_key("power"), _n(i)], 13, HEAD if id != null and active(id) else DIM)
		s0.draw_rect(ir, Color(0.03, 0.02, 0.015, 0.8)); s0.draw_rect(ir, col(id) if id != null else Color("#4a3a2a"), false, UIKit.hairline(s0))
		if id == null: s0._txt(Vector2(tx, ir.get_center().y + 5.0), "Empty", 15, DIM)
		else:
			icon(s0, ir.grow(-3), id)
			var L := UIKit.wrap_lines(Powers.R[id].n, tw, 14); var ty := ir.position.y + (14.0 if L.size() > 1 else 22.0)
			for ln in L.slice(0, 2): s0._txt(Vector2(tx, ty), UIKit.cut(ln, tw, 14), 14, TEXT); ty += 16.0
			s0._txt(Vector2(tx, ty + 4.0), ("ready in %d s" % ceili(P.cd[id]) if P.waiting(id) > 0.0 else "ready to use") if active(id) else "by itself" if P.bare() or Powers.R[id].g != "fists" else "bare hands only", 12, DIM)
		if no != "": s0.draw_rect(r, Color(0.05, 0.04, 0.03, 0.55))
		s0.buttons.append({"rect": r, "act": "poslot", "arg": i, "on": true})


func _total(s0, A: Rect2) -> void:
	UIKit.well(s0, A)
	var x := A.position.x + 16.0; var w := A.size.x - 32.0
	if P.owned().is_empty():   # the first time: how you come by them
		var s := "All the EXP you earn also comes here as Power EXP, and spending it never costs you a level."
		if invites(): s = "You can buy your first power now: pick one with a price in gold."
		s0._wrap(Vector2(x, A.position.y + (30.0 if UIKit.wrap_lines(s, w, 15).size() > 2 else 40.0)), s, 15, HEAD, w); return
	var now := P.total(false); var best := maxf(now, P.total(true)); var cap := best >= Powers.tn("cap", 40.0) - 0.05
	var fist := P.total(true, true); var two: bool = fist > best   # powers of the fist sleep while you hold a weapon: say what they would do
	for q in [[0.0, now, "your blows now" if not two else "with your weapon", HEAD], [w * 0.5, best, "at their best" + (", the most there is" if cap else ""), GOLD]]:
		s0._txt(Vector2(x + q[0], A.position.y + (33.0 if two else 38.0)), "x" + Powers.num(q[1]), 28, q[3])
		s0._txt(Vector2(x + q[0], A.position.y + (50.0 if two else 57.0)), q[2], 13, DIM)
	if two:
		var a := Powers.num(P.total(false, true)); var b := Powers.num(fist)
		s0._txt(Vector2(x, A.position.y + 70.0), "Bare-handed: x%s" % a if a == b else "Bare-handed: x%s now, x%s at best" % [a, b], 14, HEAD)
	var F := P.fusions(); var fs := "Fusions at work: " + (", ".join(F.map(func(f): return Powers.FU[f].n)) if not F.is_empty() else "none"); var z := UIKit.fit_size(fs, w, 14, 12)
	s0._txt(Vector2(x, A.position.y + (88.0 if two else 82.0)), UIKit.cut(fs, w, z), z, FUSE if not F.is_empty() else DIM)


# ---------------------------------------------------------------- its clicks

func _no(s0, t: String) -> void: s0.say(t, BAD); Sfx.play("hurt", -12.0)


func _put(s0, i: int, id: String) -> void:
	var no := P.why_not()
	if no != "" or not P.equip(i, id): _no(s0, no); return
	slot = -1; carry = false
	s0.say("%s is in slot %d. %s" % [Powers.R[id].n, i + 1, "Hold %s and press %s to use it." % [_key("power"), _n(i)] if active(id) else "It works by itself."], GOOD)
	Sfx.play("coin", -14.0, 1.6)


func act(s0, a: String, arg) -> void:
	match a:
		"podoor": if s0.mode != arg: s0.open(arg); Sfx.play("coin", -18.0, 1.3)
		"potab":
			tab = arg; carry = false
			if arg != "fusions": sel = _pick(arg)
		"pofuse": fsel = arg
		"popick":
			sel = arg
			if slot >= 0 and P.rank(sel) > 0: _put(s0, slot, sel)
			else: carry = P.rank(sel) > 0 and not P.worn(sel) and P.why_not() == ""
		"poslot":
			var i := int(arg); var id = P.S().eq[i]; var no := P.why_not()
			if id != null and not carry: sel = id
			if no != "": _no(s0, no); return
			if carry and P.S().eq[i] != sel: _put(s0, i, sel); return
			carry = false; slot = -1 if slot == i else i
		"pobuy":
			var new_ := P.rank(sel) == 0; var c := P.cost(sel)
			if not P.buy(sel): _no(s0, "Not enough Power EXP: that costs %s." % n0(c) if c > 0 else "That can't be bought. It has to be earned."); return
			carry = new_ and P.why_not() == ""
			s0.say("%s is yours. Equip it to put it to work." % Powers.R[sel].n if new_ else "%s is now rank %d." % [Powers.R[sel].n, P.rank(sel)], GOOD)
		"poequip":
			var i: int = slot if slot >= 0 else P.S().eq.find(null)
			if i < 0 and P.why_not() == "": carry = true; s0.say("All four slots are full: click the one it should take.", GOLD); return
			_put(s0, i, sel)
		"pooff":
			if not P.worn(sel) or not P.equip(P.S().eq.find(sel), null): _no(s0, P.why_not()); return
			carry = false; slot = -1; s0.say("%s is off. It stays yours." % Powers.R[sel].n); Sfx.play("coin", -14.0, 1.3)


# ---------------------------------------------------------------- the HUD

const SL := 46.0
var _was := {}        # power -> how long since it came back (a short flash), 0 while it is away


## where the four slots and the counters stand: [[four rects], [a rect per counter], their top]. low: the top of what is drawn below
## them; tip: the plate of a tip for new players, if one is up
func hud_rects(low: float, tip := Rect2()) -> Array:
	var y := low - 8.0 - SL; var S := []; var C := []
	for i in 4: S.append(Rect2(24.0 + i * 50.0, y, SL, SL))
	if tip.has_area() and tip.position.x < 224.0: y = minf(y, tip.position.y)   # on a small screen it reaches over here
	for i in P.counters().size(): C.append(Rect2(24.0, y - 20.0 - i * 17.0, 196.0, 15.0))
	return [S, C, y if C.is_empty() else C[-1].position.y]


## the four slots at the bottom left, over your level and health; only when a power is equipped. h: the HUD
func hud(h: Control, V: Vector2) -> void:
	var E: Array = P.S().eq
	if not E.any(func(id): return id != null) or (g.base.on and V.x < 1110.0): return   # (there the building plate reaches over them)
	var X := hud_rects(h._fx_y, g.hints.plate_rect(V)); var K := P.counters(); var dt := h.get_process_delta_time()
	for i in 4:
		var r: Rect2 = X[0][i]; var id = E[i]
		UIKit.card(h, r, Color(0.05, 0.035, 0.025, 0.82 if id != null else 0.4))
		if id == null: h.draw_rect(r, Color(0.35, 0.28, 0.2, 0.5), false, 1.0); continue
		var a := active(id); var c := col(id); var away := P.waiting(id); var run := P.running(id)
		if a and away > 0.0: _was[id] = 0.0
		elif _was.has(id): _was[id] += dt; if _was[id] > 0.5: _was.erase(id)
		icon(h, r.grow(-3 if a else -6), id, Color(0.55, 0.55, 0.55) if away > 0.0 and run <= 0.0 else (Color.WHITE if a else Color(0.85, 0.83, 0.8, 0.9)))
		if a and away > 0.0 and run <= 0.0:
			_sweep(h, r.grow(-2), away)
			h._txt(Vector2(r.get_center().x, r.position.y + 32), str(ceili(P.cd[id])), 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		if run > 0.0:   # at work: a glow, and how long it still lasts
			var beat := 0.65 + 0.35 * sin(P.clock * 7.0)
			h.draw_rect(r.grow(2.5), Color(c.lightened(0.3), 0.4 * beat), false, 5.0); h.draw_rect(r, c.lightened(0.5), false, 2.0)
			h.draw_rect(Rect2(r.position.x + 3, r.end.y - 7, (SL - 6) * run, 4), c.lightened(0.6))
		elif a: h.draw_rect(r, GOLD if P.hold else c, false, 2.5 if P.hold else 2.0)
		else: h.draw_rect(r, Color(c, 0.45), false, 1.0)
		if _was.get(id, 0.0) > 0.0: h.draw_rect(r.grow(-2), Color(1, 1, 1, 0.55 * (1.0 - _was[id] * 2.0)))
		if a:
			var big: bool = P.hold and away <= 0.0
			var t := Rect2(r.position, Vector2(20, 22) if big else Vector2(15, 16)); var z := 18 if big else 13
			h.draw_rect(t, Color(0.05, 0.035, 0.025, 0.85))
			h._txt(Vector2(t.get_center().x, UIKit.mid_base(t.get_center().y, z)), _n(i), z, GOLD if P.hold else HEAD, HORIZONTAL_ALIGNMENT_CENTER)
	if E.any(func(id): return id != null and active(id)):
		var p: Vector2 = X[0][3].end + Vector2(8, -6)   # (it ends before the stamina bar)
		h._txt(p, UIKit.cut("Hold %s" % _key("power"), V.x / 2.0 - 232.0 - p.x, 12), 12, GOLD if P.hold else Color(1, 1, 1, 0.45))
	for i in K.size():
		var r: Rect2 = X[1][i]; var q: Array = K[i]; var on := float(q[1]) > 0.0; var b := Rect2(r.position.x + 66, r.position.y + 5, 100, 6)
		h._txt(r.position + Vector2(0, 12), q[0], 12, Color(q[3], 1.0 if on else 0.45))
		UIKit.card(h, b, Color(0, 0, 0, 0.6)); h.draw_rect(Rect2(b.position, Vector2(b.size.x * clampf(float(q[1]) / maxf(1.0, float(q[2])), 0.0, 1.0), 6)), q[3])
		if on: h._txt(Vector2(b.end.x + 8, r.position.y + 12), str(int(q[1])), 13, Color.WHITE)
	h._fx_y = X[2]   # what is hurting you goes above


## the dark part of a slot, shrinking clockwise as the wait runs out (k: 1 to 0)
func _sweep(ci: CanvasItem, r: Rect2, k: float) -> void:
	var c := Color(0, 0, 0, 0.62); var o := r.get_center(); var h := r.size.x / 2.0
	if k > 0.995: ci.draw_rect(r, c); return
	var pts := PackedVector2Array([o]); var a := TAU * (1.0 - k)
	for v in [a] + [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75].filter(func(q): return q > a) + [TAU]:
		var d := Vector2(sin(v), -cos(v)); pts.append(o + d * h / maxf(absf(d.x), absf(d.y)))
	if k > 0.01: ci.draw_colored_polygon(pts, c)


## what a shield (gold) and a shell (blue) still take, as a thin pale layer along the health bar hb
func health(h: Control, hb: Rect2) -> void:
	var x := hb.position.x + 2.0; var w := hb.size.x - 4.0; var mx := maxf(1.0, g.player.max_hp); var n := 0.0
	for q in [[P.shell, Color("#b8e8ff")], [P.shield, Color("#fff0b8")]]:
		if q[0] < 0.5: continue
		var b := minf(w * q[0] / mx, hb.end.x - 2.0 - x); n += q[0]
		h.draw_rect(Rect2(x, hb.position.y + 2.0, b, 6.0), Color(q[1], 0.85)); x += b
	if n > 0.0: h._txt(hb.position + Vector2(16 + UIKit.measure("%d / %d" % [roundi(g.player.hp), roundi(g.player.max_hp)], 16), 17), "+%d" % roundi(n), 15, Color("#d8f0ff"))


# ---------------------------------------------------------------- the banner

const SHOW := 4.0
var _ban: Array = []       # those that wait their turn: {t, s: title and line, ids: whose pictures, c: colour, at: when it was asked for}
var _up := 0.0             # how long the first of them has been up
var _low := 0.0            # the centre lines start below this while one is up (Hud._msgs)
var _lay: Control = null   # its own layer, over every page


## a new power (id), a finished mission (id) or a fusion (id "" or the fusion's own)
func banner(title: String, text: String, id: String) -> void:
	var b := {"t": title, "s": text, "ids": [id], "c": HEAD, "at": Time.get_ticks_msec()}
	for f in Powers.FU: if id == f or (id == "" and Powers.FU[f].n == title): b.ids = [Powers.FU[f].a, Powers.FU[f].b]; b.c = FUSE
	if Powers.R.has(id): b.c = col(id)
	g.msgs = g.msgs.filter(func(m): return not str(m.t).ends_with(": " + title))   # ("New power: X" in the middle of the screen says the same)
	_ban.append(b)
	if _lay == null:
		_lay = Control.new(); _lay.mouse_filter = Control.MOUSE_FILTER_IGNORE; _lay.set_anchors_preset(Control.PRESET_FULL_RECT)
		_lay.draw.connect(_draw_banner); g.hud.get_parent().add_child(_lay)


## where it can be seen now: "play", "page" (over one of the game's windows) or "" (it waits)
func _where() -> String:
	if g.in_title or g.over or not (g.prog is Dictionary) or g.settings_ui.busy() or g.talk_ui.visible: return ""
	if g.stations.visible or g.inv.visible or g.craft.visible or g.forge_ui.visible: return "page"
	return "play" if g.hints.playing() and g.death_t <= 0.0 and (g.gates == null or g.gates.banner_t <= 0.0) else ""


func _process(dt: float) -> void:
	if _ban.is_empty() and _low <= 0.0: return
	if g.in_title: _ban.clear(); _up = 0.0
	var w := _where() if not _ban.is_empty() else ""
	if w != "":
		if _up == 0.0 and Time.get_ticks_msec() - int(_ban[0].at) > 500: Sfx.play("chest", -6.0, 1.2)   # (the power itself was heard when it came)
		_up += dt
		if _up >= SHOW: _ban.pop_front(); _up = 0.0
	_low = maxf(ban_rect(_lay.size).end.y + 30.0 if w == "play" and _up > 0.0 else 0.0, _low - dt * 500.0)
	if _lay: _lay.queue_redraw()


## its box: in play under the boss's bar and the name of what you aim at, over a page at the very top. Never on the crosshair
func ban_rect(V: Vector2) -> Rect2:
	if _ban.is_empty(): return Rect2()
	var b: Dictionary = _ban[0]; var box: Vector2 = g.hud.msg_box(V); var y := 6.0; var mid := V.x / 2.0; var iw := 56.0 * (1.65 if b.ids.size() > 1 else 1.0)
	if _where() != "page":
		y = 122.0 + (24.0 if g.in_wild and g.realm_world.army_left > 0 else 0.0) + (24.0 if g.in_wild and g.gates and not g.gates.brk_near.is_empty() else 0.0)
	else: mid = V.x * 0.54; box = Vector2(mid, V.x - 80.0)   # (a page's title and tabs stand at its left)
	var room := minf(620.0, box.y) - iw - 52.0
	var w := maxf(UIKit.measure(b.t, 22), minf(room, UIKit.measure(b.s, 15)))
	var n := UIKit.wrap_lines(b.s, w + 1.0, 15).size()
	var W := iw + 52.0 + w
	return Rect2(minf(mid, box.x + box.y / 2.0 - W / 2.0) - W / 2.0, y, W, 72.0 if n < 2 else 50.0 + n * 19.0)


func _draw_banner() -> void:
	if _ban.is_empty() or _up <= 0.0 or _where() == "": return
	var b: Dictionary = _ban[0]; var a := clampf(minf(_up / 0.25, (SHOW - _up) / 0.4), 0.0, 1.0); var r := ban_rect(_lay.size); var c: Color = b.c
	r.position.y -= (1.0 - minf(1.0, _up / 0.25)) * 12.0   # it drops in
	UIKit.panel(_lay, r, "plate", false, a); UIKit.panel(_lay, r, "plate", false, a)   # (twice: it lies on bright skies and pages)
	for y in [r.position.y + 3.0, r.end.y - 5.0]:
		for d in [-1.0, 1.0]: _lay.draw_polygon(PackedVector2Array([Vector2(r.get_center().x, y), Vector2(r.get_center().x + d * r.size.x * 0.46, y), Vector2(r.get_center().x + d * r.size.x * 0.46, y + 2.0), Vector2(r.get_center().x, y + 2.0)]), PackedColorArray([Color(c, a), Color(c, 0.0), Color(c, 0.0), Color(c, a)]))
	var p := Vector2(r.position.x + 14.0, r.get_center().y - 28.0); var tx := p.x + 56.0 * (1.65 if b.ids.size() > 1 else 1.0) + 14.0
	if b.ids.size() > 1: _pair(_lay, p, 56.0, {"a": b.ids[0], "b": b.ids[1]}, true, a)
	elif Powers.R.has(b.ids[0]):
		var ir := Rect2(p, Vector2(56, 56)); _lay.draw_rect(ir, Color(0.05, 0.035, 0.025, a)); _lay.draw_rect(ir, Color(c, a), false, 2.0); icon(_lay, ir.grow(-3), b.ids[0], Color(1, 1, 1, a))
	var L := UIKit.wrap_lines(b.s, r.end.x - 23.0 - tx, 15); var y := r.get_center().y - 5.0 - (L.size() - 1) * 9.5
	UIFont.text(_lay, Vector2(tx, y), b.t, 22, Color(c.lightened(0.35), a))
	for ln in L: y += 21.0 if ln == L[0] else 19.0; UIFont.text(_lay, Vector2(tx, y), ln, 15, Color(TEXT, a))
