class_name UIFont
## The game's own lettering (owner's request: on-screen text that looks like a game, not a debug overlay).
## Two faces, both open-licence (SIL OFL, licence texts beside them in assets/fonts/): Cinzel for headings and
## banners (size >= TITLE_FROM), Alegreya Sans Bold for everything else (lining figures on, so numbers sit level). Signs these faces
## lack (crowns, ticks, stars) come from a third small font of the game's own; Godot's built-in font is the last resort.

const TITLE_FROM := 20
const BODY_PATH := "res://assets/fonts/AlegreyaSans-Bold.ttf"
const TITLE_PATH := "res://assets/fonts/Cinzel.ttf"
const SIGNS_PATH := "res://assets/fonts/Signs.ttf"   # crowns, ticks, stars: never the player's computer's own (sign_font.py)

static var _body: Font
static var _wide: Font
static var _title := {}   # gap between letters in pixels -> the heading face


static func body() -> Font:
	if _body == null: _body = _make(BODY_PATH, 0, 0)
	return _body


static func title(gap := 1) -> Font:
	if not _title.has(gap): _title[gap] = _make(TITLE_PATH, 800, gap)
	return _title[gap]


## the body face for Godot's own windows (labels, buttons, chat): a pixel more between words, because Godot itself places
## their letters, less exactly than line() does
static func wide() -> Font:
	if _wide == null: _wide = _make(BODY_PATH, 0, 0, 1)
	return _wide


## the face for a text size
static func at(size: int) -> Font:
	return title() if size >= TITLE_FROM else body()


static func _make(path: String, weight: int, spacing: int, words := 0) -> Font:
	if not ResourceLoader.exists(path): return ThemeDB.fallback_font
	var base := load(path) as Font
	if base == null: return ThemeDB.fallback_font
	var f := FontVariation.new()
	f.base_font = base
	if weight > 0: f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}   # by its number: by name Godot takes no notice
	f.opentype_features = {"lnum": 1}
	if spacing != 0: f.set_spacing(TextServer.SPACING_GLYPH, spacing)
	if words != 0: f.set_spacing(TextServer.SPACING_SPACE, words)
	f.fallbacks = [load(SIGNS_PATH), load(BODY_PATH), ThemeDB.fallback_font]   # the body face has the arrows a heading may want
	return f


## draw one line the game's way: a soft drop shadow, a dark edge, then the letters.
## Headings also get a faint warm glow under them so they read as carved, not typed.
static func text(ci: CanvasItem, p: Vector2, s: String, size: int, c: Color, edge := 4, edge_a := 0.85) -> void:
	var a := c.a
	var under := [[maxf(1.0, size * 0.07), edge, Color(0, 0, 0, 0.45 * a)], [0.0, edge, Color(0.04, 0.03, 0.02, edge_a * a)]]
	if size >= TITLE_FROM: under.append([0.0, 1, Color(c.r * 0.45, c.g * 0.36, c.b * 0.25, a)])
	line(ci, p, s, size, c, under, size >= TITLE_FROM)


## the whole pixels a size is drawn in on a page drawn k times as big. A half goes down: the window's own scale and the one text is
## measured for (UIKit.measure) differ in the last digit, so one would round up and the other down
static func px(size: int, k: float) -> int: return maxi(1, roundi(size * k - 0.01))


## one line over its outlines ([drop, width, colour] each), drawn at the screen's own pixels: Godot puts every letter on a whole
## step of the page, and a page grown for a big screen (Settings.fit_ui) or shrunk for a small one crowded letters and words
static func line(ci: CanvasItem, p: Vector2, s: String, size: int, c: Color, under: Array, heading: bool) -> void:
	var page := UIKit.drawing(ci)
	var T := ci.get_viewport().get_final_transform() * ci.get_global_transform_with_canvas() * page
	var k := T.get_scale().x
	if k < 0.01: return
	var z := px(size, k)
	var f := title(px(1, k)) if heading else body()
	ci.draw_set_transform_matrix(page * Transform2D(0.0, Vector2.ONE / k, 0.0, T.affine_inverse() * (T * p).round()))
	for u in under: ci.draw_string_outline(f, Vector2(0, roundf(u[0] * k)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, maxi(1, roundi(u[1] * k)), u[2], 3, 0, 0, 1.0)
	ci.draw_string(f, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, c, 3, 0, 0, 1.0)
	ci.draw_set_transform_matrix(page)
