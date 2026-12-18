class_name Tex
## Textures drawn in code, like the JS game's art packs: pixel-art stone, floors and monster pictures.
## Everything is small and uses nearest filtering for the crisp pixel look.

static var _cache := {}


static func _shade(c: Color, k: float) -> Color:
	return Color(clamp(c.r * k, 0, 1), clamp(c.g * k, 0, 1), clamp(c.b * k, 0, 1), c.a)


static func wall() -> ImageTexture:
	if _cache.has("wall"): return _cache["wall"]
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var mortar := Color("#1d1814")
	for row in 4:
		var off := 8 if row % 2 else 0
		for bx in 3:
			var base := Color("#6d655c") * rng.randf_range(0.8, 1.15)
			base.a = 1
			for y in range(row * 8, row * 8 + 8):
				for x in range(bx * 16 - off, bx * 16 + 16 - off):
					var px := posmod(x, 32)
					var edge := (y % 8 == 7) or (posmod(x + off, 16) == 15)
					var c := mortar if edge else _shade(base, rng.randf_range(0.85, 1.1))
					if not edge and (y % 8 == 0 or posmod(x + off, 16) == 0):
						c = _shade(c, 1.18)
					img.set_pixel(px, y, c)
	var t := ImageTexture.create_from_image(img)
	_cache["wall"] = t
	return t


static func floor_tex() -> ImageTexture:
	if _cache.has("floor"): return _cache["floor"]
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	for qy in 2:
		for qx in 2:
			var base := Color("#4e4740") * rng.randf_range(0.85, 1.12)
			for y in 16:
				for x in 16:
					var edge := x == 15 or y == 15
					var c := Color("#16120f") if edge else _shade(base, rng.randf_range(0.88, 1.08))
					if not edge and (x == 0 or y == 0):
						c = _shade(c, 1.15)
					c.a = 1
					img.set_pixel(qx * 16 + x, qy * 16 + y, c)
	# a few cracks
	for k in 3:
		var x := rng.randi_range(2, 29); var y := rng.randi_range(2, 29)
		for s in 6:
			img.set_pixel(clamp(x, 0, 31), clamp(y, 0, 31), Color("#221c17"))
			x += rng.randi_range(-1, 1); y += 1
	var t := ImageTexture.create_from_image(img)
	_cache["floor"] = t
	return t


static func ceil_tex() -> ImageTexture:
	if _cache.has("ceil"): return _cache["ceil"]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	for y in 16:
		for x in 16:
			var c := Color("#2a2420") * rng.randf_range(0.7, 1.2); c.a = 1
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_cache["ceil"] = t
	return t


static var _spr: Dictionary = {}


static func _sprites() -> Dictionary:
	if _spr.is_empty():
		var f := FileAccess.open("res://data/sprites.json", FileAccess.READ)
		if f: _spr = JSON.parse_string(f.get_as_text())
	return _spr


## the JS game's shadeC: add d to every channel
static func shade_c(hex: String, d: int) -> Color:
	var c := Color(hex)
	return Color8(clampi(c.r8 + d, 0, 255), clampi(c.g8 + d, 0, 255), clampi(c.b8 + d, 0, 255))


## a monster's picture from the game's own pixel art: 16x16 maps (PXM) coloured with the monster's
## palette, with a crown for elders and bosses, or the hand-placed 32x32 boss art (BIG)
static func monster_image(m: Dictionary) -> Image:
	var yi = YourArt.monster(m)   # your own art for this body (Part 52)
	if yi != null: return yi
	var SP := _sprites()
	var body: String = m["body"]
	if SP.BIG.has(body):
		var Gd: Array = SP.BIG[body]
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for y in 32:
			for x in 32:
				var v = Gd[y][x]
				if v != null: img.set_pixel(x, y, Color(String(v).trim_prefix("!")))
		return img
	var map: Array = SP.PXM.get(body, SP.PXM["slime"])
	var el: String = m.get("el", "")
	var acc: String = m.get("acc", "#ff4d4d")
	if acc == "#fff" or acc == "#ffffff":
		acc = shade_c(DB.EL[el].c, 60).to_html(false) if el != "" else "#ff4d4d"
	var c: String = m["c"]
	var pal := {"B": Color(c), "D": shade_c(c, -45), "L": shade_c(c, 40), "E": Color("#1a1014"), "W": Color("#f4f0e8"), "A": Color(acc),
		"R": Color("#d33a3a"), "G": Color("#f6cf4e"), "C": Color("#efe3cf"), "c": Color("#c9b99a"), "K": Color("#6a4320"), "S": Color("#dfe3ec"), "M": Color("#9aa0ae"), "N": Color("#5c6170")}
	var rows: Array = map.duplicate()
	var blank := func(r: String) -> bool: return r.replace(".", "") == ""
	var top := 0
	while top < rows.size() and blank.call(rows[top]): top += 1
	if m.get("elder", false) or m.get("boss", false):
		while top < 2 and blank.call(rows[rows.size() - 1]):
			rows.pop_back(); rows.push_front("................"); top += 1
		if top >= 2:
			var CROWN: Array = SP.CROWN
			var x0: int = (16 - String(CROWN[0]).length()) >> 1
			for k in 2:
				var r: String = rows[top - 2 + k]
				for i in String(CROWN[k]).length():
					if CROWN[k][i] != ".": r = r.substr(0, x0 + i) + CROWN[k][i] + r.substr(x0 + i + 1)
				rows[top - 2 + k] = r
	var img2 := Image.create(16, rows.size(), false, Image.FORMAT_RGBA8)
	img2.fill(Color(0, 0, 0, 0))
	for y in rows.size():
		for x in 16:
			var ch: String = rows[y][x]
			if ch != ".": img2.set_pixel(x, y, pal.get(ch, Color(c)))
	return img2


static func monster(m: Dictionary) -> ImageTexture:
	var key := "m_%s_%s_%s_%s" % [m["body"], m["c"], m.get("acc", ""), "E" if (m.get("elder", false) or m.get("boss", false)) else ""]
	if _cache.has(key): return _cache[key]
	var t := ImageTexture.create_from_image(monster_image(m))
	_cache[key] = t
	return t


static func monster_key(m: Dictionary) -> String:
	return "m_%s_%s_%s_%s" % [m["body"], m["c"], m.get("acc", ""), "E" if (m.get("elder", false) or m.get("boss", false)) else ""]


static func coin() -> ImageTexture:
	if _cache.has("coin"): return _cache["coin"]
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 8:
		for x in 8:
			var d := Vector2(x + 0.5 - 4, y + 0.5 - 4).length()
			if d < 3.6: img.set_pixel(x, y, Color("#f6cf4e") if d < 2.6 else Color("#b8862a"))
	img.set_pixel(3, 2, Color("#fff4b0"))
	var t := ImageTexture.create_from_image(img)
	_cache["coin"] = t
	return t


static func heart() -> ImageTexture:
	if _cache.has("heart"): return _cache["heart"]
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows := ["01100110", "11111111", "11111111", "11111111", "01111110", "00111100", "00011000", "00000000"]
	for y in 8:
		for x in 8:
			if rows[y][x] == "1": img.set_pixel(x, y, Color("#e0304a"))
	img.set_pixel(1, 1, Color("#ff9aa8"))
	var t := ImageTexture.create_from_image(img)
	_cache["heart"] = t
	return t
