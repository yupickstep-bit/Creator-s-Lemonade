class_name Atlas
## The world map's look as a dark atlas (task #50, owner: "make the map more match the vibe of the game"): an old inked
## map on worn parchment, torchlit and grim. Hand-drawn coasts with ripple lines, hatched mountains, dotted borders
## between lands, cracks across the Shattered Plains, the real roads, inked labels and small inked symbols.
## Numbers and colours live in data/atlas.json; the painted parts (parchment, frames, symbols, compass) are made by
## tools/art_kit/scripts/map_atlas_art.py into assets/ui/map/.
## `paint` builds the atlas picture on a worker thread from the same land data the old map used (worldmap.gd keeps
## the old flat picture as well: the far view and the settings test read that one). `mini` is the HUD's wild minimap
## in the same inks, built from `Wild.tile` so wild.gd needs no change.

const DATA := "res://data/atlas.json"
const PAINT_V := 1   # bump when `paint` changes, so kept atlas pictures are painted anew
const DIR := "res://assets/ui/map/"
const SYMS := ["kingdom", "town", "cave", "ruin", "warcamp", "lair", "titan", "home", "home_own", "base", "struct", "waystone", "quest", "gate", "dot"]

static var _C: Dictionary = {}
static var abort := false   # set when the game quits mid-paint, so the worker stops at once
static var _tex := {}


## the atlas numbers (load once on the main thread before a worker uses them)
static func C() -> Dictionary:
	if _C.is_empty():
		var f := FileAccess.open(DATA, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f != null else null
		_C = d if d is Dictionary else {"scale": 2}
	return _C


static func col(k: String, def := "#000000") -> Color:
	return Color(str(C().get(k, def)))


static func num(k: String, def := 0.0) -> float:
	return float(C().get(k, def))


## a painted texture from assets/ui/map (cached); null if the file is missing
static func tex(name: String) -> Texture2D:
	if _tex.has(name): return _tex[name]
	var p := DIR + name
	var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
	_tex[name] = t
	return t


## hold on to a texture drawn this frame: a canvas draw keeps only the texture's id, so a texture nothing else
## references is freed before the frame is shown and draws as a white square (it happened to the gate break marker)
static func keep(t: Texture2D) -> Texture2D:
	if t != null and not _tex.has(t.resource_path): _tex[t.resource_path] = t
	return t


static func sym(id: String, px := 24) -> Texture2D:
	return tex("sym_%s_%d.png" % [id, 24 if px > 16 else 16])


## a symbol centred on a screen point, tinted (the ink stays dark, the light fill takes the tint)
static func draw_sym(ci: CanvasItem, id: String, s: Vector2, px := 24, tint := Color.WHITE) -> bool:
	var t := sym(id, px)
	if t == null: return false
	ci.draw_texture_rect(t, Rect2(s - Vector2(px, px) / 2.0, Vector2(px, px)), false, tint)
	return true


## a nine-patch of a painted frame or panel
static func box(name: String, margin: int) -> StyleBoxTexture:
	var t := tex(name)
	if t == null: return null
	var sb := StyleBoxTexture.new(); sb.texture = t
	sb.texture_margin_left = margin; sb.texture_margin_right = margin; sb.texture_margin_top = margin; sb.texture_margin_bottom = margin
	return sb


## a colour as map ink: same hue, dark, so a red label is dark red ink and a gold one dark umber
static func inkify(c: Color) -> Color:
	var k := num("tint_dark", 0.55)
	var d := Color(c.r, c.g, c.b).darkened(k).lerp(col("label_ink"), num("ink_mix", 0.45))
	d.a = c.a
	return d


## inked lettering: dark ink over a faint parchment halo (in place of the HUD's black edge)
static func label(ci: CanvasItem, p: Vector2, s: String, sz: int, c: Color, center := true, title := false) -> void:
	var f: Font = UIFont.title() if title else UIFont.at(sz)
	if center: p.x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x / 2.0
	var h := col("label_halo"); h.a = num("label_halo_a", 0.6) * c.a
	var ic := inkify(c)
	ci.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, h)
	if title or sz >= 15: ci.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 1, ic)   # a broader nib for names
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, ic)


# ---------------------------------------------------------------- the atlas picture (worker thread)

## the parchment as an Image for the worker (load on the main thread)
static func paper_image() -> Image:
	var t := tex("parchment_tile.png")
	if t == null: return null
	var im := t.get_image()
	if im == null: return null
	if im.is_compressed(): im.decompress()
	im.convert(Image.FORMAT_RGB8)
	return im


## paint the atlas: SZ pixels across at TPP tiles each, drawn at `scale` times that.
## Safe on a worker thread: reads only static land data (Wild's noise, Realms' layout and roads).
static func paint(SZ: int, TPP: int, paper: Image) -> Image:
	var D := C()
	Realms.ensure()
	var K := int(D.get("scale", 2))
	var S := SZ * K
	var step := float(TPP) / K            # tiles per atlas pixel
	# --- pass A: mountain and hill heights at the old map's resolution (smooth fields, read back bilinear)
	var mt := PackedFloat32Array(); mt.resize(SZ * SZ)
	var hl := PackedFloat32Array(); hl.resize(SZ * SZ)
	for j in SZ:
		if abort: return null
		for i in SZ:
			var h := Wild.lat_raw((i * TPP + TPP / 2) / Wild.LAT, (j * TPP + TPP / 2) / Wild.LAT)
			mt[j * SZ + i] = h.y; hl[j * SZ + i] = h.x
	# --- pass B: land, sea, lakes and lava at full size, from the world's own noise (so coasts and lakes are not blocky)
	var N := S * S
	var wm := PackedByteArray(); wm.resize(N)      # 0 land, 1 water, 2 lava
	var lm := PackedByteArray(); lm.resize(N)      # land index (0 = the open sea)
	for v in S:
		if abort: return null
		for u in S:
			var bi := int(u * step + step * 0.5) >> 2; var bj := int(v * step + step * 0.5) >> 2
			var l := Wild.land_of_block(bi, bj)
			var k2 := v * S + u
			lm[k2] = l
			if l == 0: wm[k2] = 1; continue
			var B: Dictionary = Wild.WBIO[Wild.LANDK[l]]
			if float(B.wet) >= 0.0 and Wild.fbm(bi / 22.0, bj / 22.0, int(B.seed)) < float(B.wet):
				wm[k2] = 2 if B.get("lava", false) else 1
	# --- distances from the coast (water side and land side, chamfer, capped)
	var dW := _dist(wm, S, true)
	var sea_m := PackedByteArray(); sea_m.resize(N)   # the sea only: lakes get a fainter rim and no shading on the land
	for k in N: sea_m[k] = 1 if (wm[k] != 0 and lm[k] == 0) else 0
	var dL := _dist(sea_m, S, false)
	# --- colours
	var paper_c := col("paper"); var tk := num("tint_k", 0.22)
	var tints := {}
	for bk in Wild.LANDK: tints[bk] = paper_c.lerp(Color(str(D.land_tint.get(bk, "#a08860"))), tk) if D.has("land_tint") else paper_c
	var hellw := col("hell_wash"); var hellk := num("hell_wash_k", 0.35)
	var sea := col("sea"); var seafar := col("sea_far"); var lake := col("lake"); var lava := col("lava")
	var csh := num("coast_shade", 0.28); var hsh := num("hill_shade", 0.05)
	var R := PackedFloat32Array(); R.resize(N); var G := PackedFloat32Array(); G.resize(N); var Bc := PackedFloat32Array(); Bc.resize(N)
	var ink := PackedFloat32Array(); ink.resize(N)
	var pw := paper.get_width() if paper != null else 0; var ph := paper.get_height() if paper != null else 0
	var pdata := paper.get_data() if paper != null else PackedByteArray()
	var pmean := 0.0
	if pw > 0:
		for q in range(0, pdata.size(), 3 * 97): pmean += pdata[q] + pdata[q + 1] + pdata[q + 2]
		pmean /= 3.0 * ceilf(pdata.size() / (3.0 * 97.0))
	var gk := num("grain_k", 0.35)
	var sc := K / 2.0   # pen sizes below are tuned for scale 2; a finer atlas draws them as big on screen
	_pen = sc
	var rip: Array = D.get("ripple_d", [3.5, 7.5]); var ripa: Array = D.get("ripple_a", [0.45, 0.22])
	var coast_a := num("coast_a", 0.95); var lca := num("lake_coast_a", 0.55)
	for v in S:
		if abort: return null
		for u in S:
			var k := v * S + u
			var c: Color
			var w := wm[k]
			if w == 0:
				var bk: String = Wild.LANDK[lm[k]]
				c = tints.get(bk, paper_c)
				if bk == "hell": c = c.lerp(hellw, hellk)
				var hh := _bil(hl, SZ, (u + 0.5) / K - 0.5, (v + 0.5) / K - 0.5)
				c = c.darkened(hsh * hh / 7.5 * (0.5 + Wild.vnoise(u / 9.0, v / 9.0, 23)))
				c = c.darkened(csh * exp(-dL[k] / (3.0 * sc)))
				if dL[k] <= sc: ink[k] = maxf(ink[k], coast_a * (0.55 if Wild.vnoise(u / 7.0, v / 7.0, 29) < 0.55 else 1.0))
			else:
				if w == 2: c = lava
				elif lm[k] == 0: c = sea.lerp(seafar, clampf(dW[k] / 40.0, 0.0, 1.0))
				else: c = lake
				var sea_px := lm[k] == 0
				if dW[k] <= sc: ink[k] = maxf(ink[k], coast_a if sea_px else lca)
				for r in (rip.size() if sea_px else 0):   # ripple lines along the sea's coasts, broken here and there like a pen lifting
					var dd := absf(dW[k] - float(rip[r]) * sc)
					if dd < 0.7 * sc and Wild.vnoise(u / (11.0 * sc), v / (11.0 * sc), 31 + r) > 0.32: ink[k] = maxf(ink[k], float(ripa[r]) * (1.0 - dd / (0.7 * sc)))
			if pw > 0:
				var pq := ((v % ph) * pw + (u % pw)) * 3
				var lum := (pdata[pq] + pdata[pq + 1] + pdata[pq + 2]) / 3.0
				var m := 1.0 + (lum / maxf(1.0, pmean) - 1.0) * gk * 2.0
				c = Color(c.r * m, c.g * m, c.b * m)
			R[k] = c.r; G[k] = c.g; Bc[k] = c.b
	# --- dotted borders between lands
	var ba := num("border_a", 0.5); var bd := int(float(D.get("border_dash", 5)) * sc)
	for v in S - 1:
		for u in S - 1:
			var k := v * S + u
			if wm[k] != 0: continue
			var a := lm[k]
			var e := (wm[k + 1] == 0 and lm[k + 1] != a) or (wm[k + S] == 0 and lm[k + S] != a)
			if e and ((u + v) / bd) % 2 == 0: ink[k] = maxf(ink[k], ba)
	var rng := RandomNumberGenerator.new(); rng.seed = 5011
	# --- forests: small inked tree marks where the land grows thick woods
	var stt := num("stipple_trees", 1.5); var sta := num("stipple_a", 0.5)
	var tst := int(6 * sc); var tj := int(2 * sc)
	for v in range(tst, S - tst, tst):
		for u in range(tst, S - tst, tst):
			var x := u + rng.randi_range(-tj, tj); var y := v + rng.randi_range(-tj, tj)
			var k := y * S + x
			if wm[k] != 0 or dL[k] < 3.0 * sc: continue
			var bk: String = Wild.LANDK[lm[k]]
			if not Wild.WBIO.has(bk) or float(Wild.WBIO[bk].get("trees", 0.0)) < stt: continue
			if Wild.vnoise(x / 13.0, y / 13.0, 41) < 0.42: continue
			if _bil(mt, SZ, (x + 0.5) / K - 0.5, (y + 0.5) / K - 0.5) > 2.0: continue
			var tr := 1.2 * sc   # a small tree: a crown and a stem
			_line(ink, S, Vector2(x - tr, y), Vector2(x, y - tr * 1.6), sta); _line(ink, S, Vector2(x, y - tr * 1.6), Vector2(x + tr, y), sta)
			_line(ink, S, Vector2(x - tr, y), Vector2(x + tr, y), sta * 0.8); _line(ink, S, Vector2(x, y), Vector2(x, y + tr), sta * 0.8)
	# --- mountains: little inked peaks, the shade side hatched, bigger where the ridges stand higher
	var hmin := num("hatch_min", 3.0); var hst := int(float(D.get("hatch_step", 7)) * sc); var ha := num("hatch_a", 0.85)
	for v in range(hst, S - hst, hst):
		for u in range(hst, S - hst, hst):
			var x := float(u + rng.randi_range(-tj, tj)); var y := float(v + rng.randi_range(-tj, tj))
			var m := _bil(mt, SZ, (x + 0.5) / K - 0.5, (y + 0.5) / K - 0.5)
			if m < hmin: continue
			var k := int(y) * S + int(x)
			if wm[k] != 0 or dL[k] < 2.0 * sc: continue
			var h := (2.5 + clampf(m / 16.0, 0.0, 1.0) * 4.0) * sc
			var top := Vector2(x, y - h * 0.8)
			_line(ink, S, Vector2(x - h, y + h * 0.4), top, ha)
			_line(ink, S, top, Vector2(x + h, y + h * 0.4), ha)
			for t in [0.3, 0.55, 0.8]:   # hatching on the east (shade) side
				var p0 := top.lerp(Vector2(x + h, y + h * 0.4), t)
				_line(ink, S, p0, p0 + Vector2(-1.2 * sc, h * 0.55 * (1.0 - t) + 0.8 * sc), ha * 0.6)
			for q in 3:   # lighten the paper under the peak a touch, so it reads as raised
				var kk := clampi(int(y) + q - 1, 0, S - 1) * S + int(x)
				R[kk] = minf(1.0, R[kk] * 1.06); G[kk] = minf(1.0, G[kk] * 1.06); Bc[kk] = minf(1.0, Bc[kk] * 1.06)
	# --- the Shattered Plains: cracks across the plateaus
	var cn := int(D.get("crack_n", 260)); var ca := num("crack_a", 0.6)
	var tries := 0
	while cn > 0 and tries < cn * 40:
		tries += 1
		var p := Vector2(rng.randf() * S, rng.randf() * S)
		var k := int(p.y) * S + int(p.x)
		if wm[k] != 0 or Wild.LANDK[lm[k]] != "shattered": continue
		cn -= 1
		var a := rng.randf() * TAU
		for n in rng.randi_range(4, 12):
			a += rng.randf_range(-0.7, 0.7)
			var q := p + Vector2(cos(a), sin(a)) * rng.randf_range(1.5, 3.5) * sc
			_line(ink, S, p, q, ca); p = q
			if rng.randf() < 0.15:   # a fork
				var b := a + rng.randf_range(0.6, 1.2) * (1 if rng.randf() < 0.5 else -1)
				_line(ink, S, p, p + Vector2(cos(b), sin(b)) * 2.5 * sc, ca * 0.7)
	# --- roads (Realms' real roads): a thin ink line, dashed
	var ra := num("road_a", 0.55); var rdd := num("road_d", 1.2)
	for lk in Realms.road_lat:
		if float(Realms.road_lat[lk]) > rdd: continue
		var ix: int = int(lk) / 100000; var iz: int = int(lk) % 100000
		var u := int(ix * Wild.LAT / step); var v := int(iz * Wild.LAT / step)
		if u < 0 or v < 0 or u >= S or v >= S: continue
		if wm[v * S + u] != 0: continue
		if ((u + v) / int(3 * sc)) % 3 == 2: continue
		_ink(ink, S, u, v, ra)
		if sc > 1.0: _ink(ink, S, u + 1, v, ra * 0.6); _ink(ink, S, u, v + 1, ra * 0.6)
	# --- vignette at the edges of the world, then ink over paper
	var vg := num("vignette", 0.55); var ic := col("ink"); var edge := col("paper_edge")
	var out := PackedByteArray(); out.resize(N * 3)
	for v in S:
		for u in S:
			var k := v * S + u
			var d := Vector2(u - S / 2.0, v - S / 2.0).length() / S
			var e := smoothstep(0.36, 0.72, d) * vg
			var r := lerpf(R[k], edge.r * R[k] / maxf(0.05, paper_c.r), e)
			var gg := lerpf(G[k], edge.g * G[k] / maxf(0.05, paper_c.g), e)
			var b := lerpf(Bc[k], edge.b * Bc[k] / maxf(0.05, paper_c.b), e)
			var a := ink[k]
			out[k * 3] = clampi(roundi(lerpf(r, ic.r, a) * 255.0), 0, 255)
			out[k * 3 + 1] = clampi(roundi(lerpf(gg, ic.g, a) * 255.0), 0, 255)
			out[k * 3 + 2] = clampi(roundi(lerpf(b, ic.b, a) * 255.0), 0, 255)
	return Image.create_from_data(S, S, false, Image.FORMAT_RGB8, out)


static func _bil(f: PackedFloat32Array, n: int, x: float, y: float) -> float:
	x = clampf(x, 0.0, n - 1.001); y = clampf(y, 0.0, n - 1.001)
	var i := int(x); var j := int(y); var fx := x - i; var fy := y - j
	var a := f[j * n + i]; var b := f[j * n + i + 1]; var c := f[(j + 1) * n + i]; var d := f[(j + 1) * n + i + 1]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


## distance (pixels, capped at 60) from each water pixel to land (water=true) or each land pixel to water
static func _dist(wm: PackedByteArray, S: int, water: bool) -> PackedFloat32Array:
	var d := PackedFloat32Array(); d.resize(S * S)
	for k in S * S: d[k] = 60.0 if ((wm[k] != 0) == water) else 0.0
	const D1 := 1.0
	const D2 := 1.4142
	for v in S:
		for u in S:
			var k := v * S + u
			if d[k] == 0.0: continue
			var m := d[k]
			if u > 0: m = minf(m, d[k - 1] + D1)
			if v > 0:
				m = minf(m, d[k - S] + D1)
				if u > 0: m = minf(m, d[k - S - 1] + D2)
				if u < S - 1: m = minf(m, d[k - S + 1] + D2)
			d[k] = m
	for v in range(S - 1, -1, -1):
		for u in range(S - 1, -1, -1):
			var k := v * S + u
			if d[k] == 0.0: continue
			var m := d[k]
			if u < S - 1: m = minf(m, d[k + 1] + D1)
			if v < S - 1:
				m = minf(m, d[k + S] + D1)
				if u < S - 1: m = minf(m, d[k + S + 1] + D2)
				if u > 0: m = minf(m, d[k + S - 1] + D2)
			d[k] = m
	return d


static func _ink(ink: PackedFloat32Array, S: int, x: int, y: int, a: float) -> void:
	if x < 0 or y < 0 or x >= S or y >= S: return
	var k := y * S + x
	ink[k] = maxf(ink[k], a)


static var _pen := 1.0   # how broad the pen is, in atlas pixels (set by paint)


## a pen stroke (soft on its two nearest pixels; broader on a finer atlas)
static func _line(ink: PackedFloat32Array, S: int, a: Vector2, b: Vector2, al: float) -> void:
	var L := a.distance_to(b)
	var n := maxi(1, ceili(L * 2.0))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		var x := int(floorf(p.x)); var y := int(floorf(p.y))
		var fx := p.x - x; var fy := p.y - y
		_ink(ink, S, x, y, al * (1.0 - fx * 0.5) * (1.0 - fy * 0.5))
		if fx > 0.5: _ink(ink, S, x + 1, y, al * (fx - 0.25))
		if fy > 0.5: _ink(ink, S, x, y + 1, al * (fy - 0.25))
		if _pen > 1.2: _ink(ink, S, x + 1, y + 1, al * 0.55 * (_pen - 1.0) * 2.0)


# ---------------------------------------------------------------- the HUD minimap in the wild

static var mini_img: Image
static var mini_tex: ImageTexture
static var mini_at := Vector2(-999, -999)
static var mini_t := 0.0
static var _mpal := {}


static func _mini_pal() -> Dictionary:
	if _mpal.is_empty():
		var M: Dictionary = C().get("mini", {})
		for k in ["grass", "tree", "water", "lava", "rock", "path", "wall", "ruin", "plaza", "dwall", "dfloor", "chasm", "dun_floor", "dun_wall", "dun_seen_wall"]:
			_mpal[k] = Color(str(M.get(k, "#808080")))
	return _mpal


## the ground around you, 64 tiles across, north up, in the atlas inks; rebuilt every 0.25 s or when you move a tile
static func mini(wild, px: float, pz: float, dt: float) -> ImageTexture:
	mini_t -= dt
	if mini_tex != null and (mini_t > 0.0 or Vector2(px, pz).distance_to(mini_at) < 1.0): return mini_tex
	mini_t = 0.25; mini_at = Vector2(px, pz)
	var P := _mini_pal()
	var Sm := 64
	if mini_img == null: mini_img = Image.create(Sm, Sm, false, Image.FORMAT_RGBA8)
	var x0 := floori(px) - Sm / 2; var z0 := floori(pz) - Sm / 2
	for j in Sm:
		for i in Sm:
			var t: int = wild.tile(x0 + i, z0 + j)
			var c: Color
			match t:
				Wild.T_WATER: c = P.water
				Wild.T_LAVA: c = P.lava
				Wild.T_TREE: c = P.tree
				Wild.T_ROCK, Wild.T_CLIFF, Wild.T_MOUND: c = P.rock
				Wild.T_PATH, Wild.T_KOPEN, Wild.T_BRIDGE: c = P.path
				Wild.T_KING, Wild.T_WALL, Wild.T_HOUSE, Wild.T_HWALL, Wild.T_HFLOOR: c = P.wall   # a walk-in house's floor shows as its building
				Wild.T_RUIN: c = P.ruin
				Wild.T_PLAZA: c = P.plaza
				Wild.T_DWALL: c = P.dwall
				Wild.T_DFLOOR: c = P.dfloor
				Wild.T_CHASM: c = P.chasm
				_: c = P.grass
			# a little paper grain so it is not flat
			c = c.darkened(0.08 * Wild.vnoise((x0 + i) / 3.0, (z0 + j) / 3.0, 53))
			mini_img.set_pixel(i, j, c)
	if mini_tex == null: mini_tex = ImageTexture.create_from_image(mini_img)
	else: mini_tex.update(mini_img)
	return mini_tex


## the minimap's frame (brass and leather) around a rect, with a compass at its top-left corner
static func mini_frame(ci: CanvasItem, r: Rect2) -> void:
	var M: Dictionary = C().get("mini", {})
	var m := int(M.get("frame_margin", 22)); var pad := float(M.get("pad", 10))
	var sb := box("minimap_frame.png", m)
	var outer := r.grow(pad)
	if sb == null:
		ci.draw_rect(outer, Color(0, 0, 0, 0.55)); return
	sb.draw_center = false
	ci.draw_style_box(sb, outer)
	var cp := tex("compass.png")
	if cp: ci.draw_texture_rect(cp, Rect2(outer.position - Vector2(8, 8), Vector2(34, 34)), false)



static var dun_img: Image
static var dun_tex: ImageTexture
static var dun_t := 0.0
static var dun_of = null


## the explored part of a dungeon floor as a picture in the atlas inks (seen floor light, walls dark ink, the stairs
## blue, or red while they are sealed); rebuilt every 0.25 s. A picture, so the HUD's blue theme leaves it alone.
static func dun_mini(d, sealed: bool, dt: float) -> ImageTexture:
	dun_t -= dt
	var N: int = d.N
	const Q := 4   # pixels per tile, so the tiles stay crisp when the HUD draws it smoothed
	if dun_tex != null and dun_t > 0.0 and dun_of == d and dun_img.get_width() == N * Q: return dun_tex
	dun_t = 0.25; dun_of = d
	var P := _mini_pal()
	if dun_img == null or dun_img.get_width() != N * Q:
		dun_img = Image.create(N * Q, N * Q, false, Image.FORMAT_RGBA8); dun_tex = null
	var fl: Color = P.dun_floor; var wl: Color = P.dun_wall
	var seen_wall: Color = P.get("dun_seen_wall", wl.lightened(0.2))
	for j in N:
		for i in N:
			var idx: int = j * N + i
			var c: Color = wl
			if d.seen[idx]:
				c = fl.darkened(0.1 * Wild.vnoise(i / 2.0, j / 2.0, 61)) if d.map[idx] == 0 else seen_wall   # map: 1 wall, 0 open
				if i == d.stairs.cx and j == d.stairs.cz: c = Color("#7fb0ff") if not sealed else Color("#ff6a5a")
			dun_img.fill_rect(Rect2i(i * Q, j * Q, Q, Q), c)
	if dun_tex == null: dun_tex = ImageTexture.create_from_image(dun_img)
	else: dun_tex.update(dun_img)
	return dun_tex
