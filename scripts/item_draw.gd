class_name ItemDraw
## Draws an item's little picture on any canvas: the art pack's icon (ItemArt, via Art.weapon_icon / gear_icon /
## Wands.gem_icon), else the old picture in its rarity colour, with dots for socketed gems. Shared by the inventory,
## the hotbar and the town's shops.


static func rc(r: int) -> Color:
	return Color(DB.RC[mini(r, DB.RC.size() - 1)])


static func icon(ci: CanvasItem, it: Dictionary, r: Rect2) -> void:
	var c := rc(it.rar)
	var m := r.get_center(); var u := r.size.x / 10.0
	if it.get("cat", "") == "shd" and Wands.RGEM.has(it.get("sk", "")):   # a cut gemstone in its own colour
		ci.draw_texture_rect(ItemArt.soft(Wands.gem_icon(it)), r.grow(-r.size.x * 0.06), false); return
	if it.get("cat", "") in ["arm", "trk", "shd"]:
		var gi := Art.gear_icon(it)            # the original's Blender render of the piece, in its colours
		if gi != null:
			ci.draw_texture_rect(ItemArt.soft(gi), r.grow(-r.size.x * 0.06), false); return
	match it.get("cat", ""):
		"atk":
			if it.get("art") is Array and it.art.size() == 256:   # a crafted weapon shows its own drawing
				var q := r.grow(-r.size.x * 0.08); var cs := q.size.x / 16.0
				for i in 256:
					if it.art[i] != null: ci.draw_rect(Rect2(q.position + Vector2((i % 16) * cs, (i / 16) * cs), Vector2(cs, cs)), Color(it.art[i]))
				return_sockets(ci, it, r); return
			var wi := Art.weapon_icon(it)          # the original's picture of this weapon
			if wi != null:
				ci.draw_texture_rect(ItemArt.soft(wi), r.grow(-r.size.x * 0.06), false)
				return_sockets(ci, it, r); return
			var pc: Color = Color(DB.EL[it.elems[0]].c) if it.elems.size() > 0 else Color("#d8dce4")
			ci.draw_line(m + Vector2(-3, 3) * u, m + Vector2(3, -3) * u, pc, u * 1.4)
			ci.draw_line(m + Vector2(-3.6, 1.6) * u, m + Vector2(-1.6, 3.6) * u, c, u * 1.2)
			ci.draw_line(m + Vector2(-3.4, 3.4) * u, m + Vector2(-4.2, 4.2) * u, Color("#6a4320"), u * 1.2)
		"arm":
			var pts := PackedVector2Array([m + Vector2(-3, -3.5) * u, m + Vector2(3, -3.5) * u, m + Vector2(3, 0.5) * u, m + Vector2(0, 3.8) * u, m + Vector2(-3, 0.5) * u])
			ci.draw_colored_polygon(pts, c.darkened(0.3))
			ci.draw_polyline(pts + PackedVector2Array([pts[0]]), c, u * 0.6)
		"trk":
			ci.draw_arc(m + Vector2(0, 0.6) * u, 2.6 * u, 0, TAU, 20, Color("#f6cf4e"), u * 0.9)
			ci.draw_circle(m + Vector2(0, -2.4) * u, 1.2 * u, c)
		"shd":
			var gc := Color(DB.IT.SHK[it.sk].c)
			ci.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -3.5) * u, m + Vector2(3, 0) * u, m + Vector2(0, 3.5) * u, m + Vector2(-3, 0) * u]), gc)
		"potion":
			var pp := ItemArt.icon(it)   # the art pack's potions
			if pp != null: ci.draw_texture_rect(ItemArt.soft(pp), r.grow(-r.size.x * 0.06), false); return
			ci.draw_circle(m + Vector2(0, 1) * u, 2.6 * u, Color("#d33a3a"))
			ci.draw_rect(Rect2(m + Vector2(-0.8, -3.6) * u, Vector2(1.6, 2.4) * u), Color("#c9c4d4"))
	return_sockets(ci, it, r)


static func return_sockets(ci: CanvasItem, it: Dictionary, r: Rect2) -> void:
	if it.get("cat", "") == "atk" and not it.get("sock", []).is_empty():
		for k in it.sock.size():
			ci.draw_circle(r.position + Vector2(r.size.x - 5 - k * 7, r.size.y - 5), 2.6, Color(DB.IT.SHK[it.sock[k].sk].c))


## a slot: dark square, the item's picture, a rarity border
static func slot(ci: CanvasItem, it, r: Rect2, selected := false, hovered := false) -> void:
	UIKit.well(ci, r, 0.95)
	if it != null:
		var col: Color = rc(it.rar) if it.get("cat", "") != "potion" else Color("#d33a3a")
		ci.draw_rect(r.grow(-2), col.darkened(0.72))
		icon(ci, it, r)
		ci.draw_rect(r, col, false, 2.0)
	else:
		ci.draw_rect(r, Color(1, 1, 1, 0.12), false, 1.0)
	if selected: ci.draw_rect(r.grow(2), Color.WHITE, false, 2.5)
	if hovered: ci.draw_rect(r, Color(1, 1, 1, 0.12))
