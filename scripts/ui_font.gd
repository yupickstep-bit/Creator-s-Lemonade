class_name UIFont
## The game's own lettering (owner's request: on-screen text that looks like a game, not a debug overlay).
## Two faces, both open-licence (SIL OFL, licence texts beside them in assets/fonts/): Cinzel for headings and
## banners (size >= TITLE_FROM), Alegreya Sans Bold for everything else (lining figures on, so numbers sit level). Godot's built-in font stays as the fallback
## for signs these faces lack (arrows, stars, key symbols), and for everything if a file fails to load.

const TITLE_FROM := 20
const BODY_PATH := "res://assets/fonts/AlegreyaSans-Bold.ttf"
const TITLE_PATH := "res://assets/fonts/Cinzel.ttf"

static var _body: Font
static var _title: Font


static func body() -> Font:
	if _body == null: _body = _make(BODY_PATH, 0, 0)
	return _body


static func title() -> Font:
	if _title == null: _title = _make(TITLE_PATH, 800, 1)
	return _title


## the face for a text size
static func at(size: int) -> Font:
	return title() if size >= TITLE_FROM else body()


static func _make(path: String, weight: int, spacing: int) -> Font:
	if not ResourceLoader.exists(path): return ThemeDB.fallback_font
	var base := load(path) as Font
	if base == null: return ThemeDB.fallback_font
	var f := FontVariation.new()
	f.base_font = base
	if weight > 0: f.variation_opentype = {"wght": weight}
	f.opentype_features = {"lnum": 1}
	if spacing != 0: f.set_spacing(TextServer.SPACING_GLYPH, spacing)
	f.fallbacks = [ThemeDB.fallback_font]
	return f


## draw one line the game's way: a soft drop shadow, a dark edge, then the letters.
## Headings also get a faint warm glow under them so they read as carved, not typed.
static func text(ci: CanvasItem, p: Vector2, s: String, size: int, c: Color, edge := 4, edge_a := 0.85) -> void:
	var f := at(size)
	var L := HORIZONTAL_ALIGNMENT_LEFT
	var a := c.a
	var drop := maxf(1.0, size * 0.07)
	ci.draw_string_outline(f, p + Vector2(0, drop), s, L, -1, size, edge, Color(0, 0, 0, 0.45 * a))
	ci.draw_string_outline(f, p, s, L, -1, size, edge, Color(0.04, 0.03, 0.02, edge_a * a))
	if size >= TITLE_FROM:
		ci.draw_string_outline(f, p, s, L, -1, size, 1, Color(c.r * 0.45, c.g * 0.36, c.b * 0.25, a))
	ci.draw_string(f, p, s, L, -1, size, c)
