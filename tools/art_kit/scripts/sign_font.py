# The signs the game writes that its two lettering fonts don't have (a crown, a tick, stars, hearts, the storylines' and
# specialities' signs...), as one small font of the game's own (assets/fonts/Signs.ttf), so they never depend on what the
# player's computer has. It takes the shapes from three open fonts (SIL OFL; licence in assets/fonts/Signs-OFL.txt), the first
# that has a sign wins, all brought to one size. Run it again when --uifittest says a sign is missing.
# Run: npm pack @expo-google-fonts/noto-sans-symbols-2 @expo-google-fonts/noto-sans-symbols @expo-google-fonts/noto-emoji
#      (unpack them), then: python3 tools/art_kit/scripts/sign_font.py <NotoSansSymbols2_400Regular.ttf> <NotoSansSymbols_700Bold.ttf> <NotoEmoji_700Bold.ttf>
import glob, json, re, sys
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

UPM, SIZE = 1000, 760   # a sign's longer side fills SIZE at most; small ones (dots, stars) keep their own proportions
own = set(TTFont("assets/fonts/AlegreyaSans-Bold.ttf").getBestCmap())
used = set()
for f in glob.glob("scripts/**/*.gd", recursive=True) + glob.glob("data/**/*.json", recursive=True):
    t = open(f, encoding="utf-8").read()
    t = "\n".join(re.sub(r"(^|\s)#.*$", "", l) for l in t.split("\n")) if f.endswith(".gd") else json.dumps(json.loads(t), ensure_ascii=False)
    used |= {ord(c) for c in t if ord(c) > 126}
need = sorted(used - own - {0xFE0F})
fonts = [TTFont(p) for p in sys.argv[1:4]]
glyphs, cmap, wide = {".notdef": TTGlyphPen(None).glyph()}, {}, {".notdef": (500, 0)}
for u in need:
    f = next((f for f in fonts if u in f.getBestCmap()), None)
    if f is None: print("NOWHERE U+%04X %s" % (u, chr(u))); continue
    gs, name = f.getGlyphSet(), f.getBestCmap()[u]
    b = BoundsPen(gs); gs[name].draw(b); x0, y0, x1, y1 = b.bounds
    k = min(UPM / f["head"].unitsPerEm, SIZE / max(x1 - x0, y1 - y0))
    w, h = (x1 - x0) * k, (y1 - y0) * k
    pen = TTGlyphPen(None)   # centred on the capitals' middle, a little air on both sides
    gs[name].draw(TransformPen(pen, (k, 0, 0, k, 60 - x0 * k, 325 - (y0 + y1) / 2 * k)))
    n = "u%05X" % u; glyphs[n] = pen.glyph(); cmap[u] = n; wide[n] = (round(w + 120), 60)
fb = FontBuilder(UPM, isTTF=True)
fb.setupGlyphOrder(list(glyphs)); fb.setupCharacterMap(cmap); fb.setupGlyf(glyphs); fb.setupHorizontalMetrics(wide)
fb.setupHorizontalHeader(ascent=900, descent=-300); fb.setupOS2(sTypoAscender=900, sTypoDescender=-300, usWinAscent=900, usWinDescent=300)
fb.setupNameTable({"familyName": "Lemonade Signs", "styleName": "Regular", "copyright": "Shapes from Noto Sans Symbols 2, Noto Sans Symbols and Noto Emoji, copyright the Noto Project Authors and Google LLC, SIL Open Font License 1.1"})
fb.setupPost(); fb.save("assets/fonts/Signs.ttf"); print("SIGNS", len(cmap), "".join(map(chr, cmap)))
