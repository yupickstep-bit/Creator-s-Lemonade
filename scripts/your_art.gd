class_name YourArt
## Part 52: your own art (port of the original's artUI, ARTSLOTS, loadArt, applyArt): pick an image for the walls,
## floor or ceiling of the Depths, for any kind of creature (it covers all of that body's kinds, tinted by their
## colour) or for a weapon kind's pack picture. The images are copied into user://art and used from then on.
## The page is on the Options page (pause menu → Controls & save backups → Your art).

const DIR := "user://art"
static var _img := {}      # slot -> Image, or false when there's none


static func slots() -> Array:
	var L: Array = [["Textures", [["tex:wall", "Walls"], ["tex:floor", "Floor"], ["tex:ceil", "Ceiling"]]]]
	var B: Array = []
	var seen := {}
	for m in DB.MONS:
		if seen.has(m.body) or m.body == "spawner": continue
		seen[m.body] = 1; B.append(["body:" + str(m.body), str(m.body).capitalize()])
	L.append(["Creatures (each covers all of that body's kinds, tinted by colour)", B])
	var W: Array = []
	for p in ["slash", "spear", "dagger", "hammer", "bow", "whip", "boomerang", "shuriken", "bolt", "beam", "nova", "chain", "meteor", "flask", "siphon", "orbit", "scatter"]:
		W.append(["w:" + p, p.capitalize()])
	L.append(["Weapons (pack picture)", W])
	return L


static func path(k: String) -> String: return "%s/%s.png" % [DIR, k.replace(":", "_")]


static func image(k: String):
	if _img.has(k): return _img[k] if _img[k] is Image else null
	var p := path(k)
	if FileAccess.file_exists(p):
		var im := Image.load_from_file(p)
		_img[k] = im if im != null else false
	else: _img[k] = false
	return _img[k] if _img[k] is Image else null


static func has(k: String) -> bool: return image(k) != null


## copy an image file in (any size; the longest side is cut to 256)
static func put(k: String, file: String) -> String:
	var im := Image.load_from_file(file)
	if im == null or im.is_empty(): return "That file isn't an image I can read."
	im.convert(Image.FORMAT_RGBA8)
	var s := maxi(im.get_width(), im.get_height())
	if s > 256: im.resize(maxi(1, im.get_width() * 256 / s), maxi(1, im.get_height() * 256 / s), Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(DIR)
	im.save_png(path(k))
	_forget(k)
	return "Your picture is in. New floors, creatures and items use it from now on."


static func clear(k: String) -> void:
	if FileAccess.file_exists(path(k)): DirAccess.remove_absolute(path(k))
	_forget(k)


static func _forget(k: String) -> void:
	_img.erase(k)
	Art._tex.clear(); Art._mats.clear()
	Tex._cache.clear(); Puff._meshes.clear()


## the art for a surface texture (Art.tex asks): "surfaces/dwall_c" and the like
static func surface(path0: String):
	var m := {"surfaces/dwall_c": "tex:wall", "surfaces/dfloor_c": "tex:floor", "surfaces/dceil_c": "tex:ceil"}
	for suf in ["_n", "_r"]:
		for b in ["surfaces/dwall", "surfaces/dfloor", "surfaces/dceil"]:
			if path0 == b + suf and has(m[b + "_c"]): return false   # your picture has no bumps of its own
	if m.has(path0) and has(m[path0]):
		var t := ImageTexture.create_from_image(image(m[path0])); return t
	return null


## a creature's picture, tinted by its colour (the original tints by element)
static func monster(m: Dictionary):
	var im = image("body:" + str(m.body))
	if im == null: return null
	var out: Image = im.duplicate()
	var c := Color(m.get("c", "#ffffff"))
	for y in out.get_height():
		for x in out.get_width():
			var px := out.get_pixel(x, y)
			if px.a > 0.05: out.set_pixel(x, y, Color(px.r * (0.55 + 0.45 * c.r), px.g * (0.55 + 0.45 * c.g), px.b * (0.55 + 0.45 * c.b), px.a))
	return out
