"""Icons for the Gilded Lemon's lemonade potions (scripts/lemonade.gd, data/lemonade.json).

Painted here with Pillow, no AI and no outside art: a worn glass flask, the lemonade inside in the potion's own
colour, a cork tied with twine, a paper label with a lemon slice, a little grime. One 128x128 PNG per potion id in
assets/ui/lemon/. Run: python3 tools/art_kit/scripts/lemon_icons.py
"""
import json, math, os, random
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT = os.path.join(ROOT, "assets", "ui", "lemon")
S = 4            # supersampling
W = 128 * S


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(4))


def flask_mask(shape):
    m = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(m)
    cx = W // 2
    if shape == 0:      # round-bellied flask
        d.ellipse([cx - 40 * S, 52 * S, cx + 40 * S, 122 * S], fill=255)
        d.rectangle([cx - 11 * S, 22 * S, cx + 11 * S, 64 * S], fill=255)
    elif shape == 1:    # tall bottle
        d.rounded_rectangle([cx - 27 * S, 50 * S, cx + 27 * S, 122 * S], radius=10 * S, fill=255)
        d.polygon([(cx - 27 * S, 56 * S), (cx - 10 * S, 36 * S), (cx + 10 * S, 36 * S), (cx + 27 * S, 56 * S)], fill=255)
        d.rectangle([cx - 10 * S, 22 * S, cx + 10 * S, 40 * S], fill=255)
    else:               # squat jar-flask
        d.rounded_rectangle([cx - 38 * S, 64 * S, cx + 38 * S, 122 * S], radius=22 * S, fill=255)
        d.polygon([(cx - 34 * S, 70 * S), (cx - 12 * S, 46 * S), (cx + 12 * S, 46 * S), (cx + 34 * S, 70 * S)], fill=255)
        d.rectangle([cx - 12 * S, 24 * S, cx + 12 * S, 50 * S], fill=255)
    return m


def paint(p, idx, rng):
    col = hexc(p["c"])
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    shape = idx % 3
    mask = flask_mask(shape)
    # shadow under the flask
    sh = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse([W // 2 - 42 * S, 114 * S, W // 2 + 42 * S, 126 * S], fill=(0, 0, 0, 120))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(3 * S)))
    # glass: dark green-grey, see-through
    glass = Image.new("RGBA", (W, W), (54, 62, 52, 150))
    img.paste(glass, (0, 0), mask)
    # the lemonade: fills the belly up to a level, darker at the bottom, glowing a little at the top
    bbox = mask.getbbox()
    lvl = int(bbox[1] + (bbox[3] - bbox[1]) * (0.42 if shape != 1 else 0.36))
    liq = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    ld = ImageDraw.Draw(liq)
    dark = mix(col, (60, 40, 10, 255), 0.45)
    for y in range(lvl, bbox[3]):
        t = (y - lvl) / max(1, bbox[3] - lvl)
        ld.line([(0, y), (W, y)], fill=mix(mix(col, (255, 250, 210, 255), 0.25), dark, t ** 0.8))
    lm = Image.new("L", (W, W), 0)
    lm.paste(mask.crop((0, lvl, W, W)).point(lambda v: int(v * 0.97)), (0, lvl))
    lm = lm.filter(ImageFilter.MinFilter(2 * S + 1))
    img.paste(liq, (0, 0), lm)
    # the surface line, and bubbles
    ld2 = ImageDraw.Draw(img)
    for x in range(bbox[0], bbox[2]):
        if lm.getpixel((x, min(W - 1, lvl + 3 * S))) > 0:
            ld2.point((x, lvl + 2 * S), fill=mix(col, (255, 255, 230, 255), 0.6))
    for i in range(9):
        bx = rng.randint(bbox[0] + 14 * S, bbox[2] - 14 * S); by = rng.randint(lvl + 8 * S, bbox[3] - 10 * S)
        if lm.getpixel((bx, by)) > 0:
            r = rng.randint(1, 3) * S
            ld2.ellipse([bx - r, by - r, bx + r, by + r], outline=(255, 250, 220, 150), width=S)
    # the glass edge and a highlight down the left
    edge = mask.filter(ImageFilter.FIND_EDGES).filter(ImageFilter.MaxFilter(3))
    img.paste(Image.new("RGBA", (W, W), (20, 22, 18, 235)), (0, 0), edge)
    hl = Image.new("L", (W, W), 0)
    hd = ImageDraw.Draw(hl)
    hd.rounded_rectangle([bbox[0] + 9 * S, (bbox[1] + bbox[3]) // 2 - 6 * S, bbox[0] + 14 * S, bbox[3] - 14 * S], radius=3 * S, fill=150)
    hd.rectangle([W // 2 - 7 * S, bbox[1] + 6 * S, W // 2 - 4 * S, bbox[1] + 18 * S], fill=110)
    hl = Image.composite(hl, Image.new("L", (W, W), 0), mask).filter(ImageFilter.GaussianBlur(1.5 * S))
    img.paste(Image.new("RGBA", (W, W), (255, 255, 240, 255)), (0, 0), hl)
    # cork and twine
    d = ImageDraw.Draw(img)
    cx = W // 2
    d.rounded_rectangle([cx - 9 * S, 10 * S, cx + 9 * S, 26 * S], radius=3 * S, fill=(150, 110, 70, 255), outline=(70, 46, 26, 255), width=S)
    for i in range(6):
        px = rng.randint(cx - 7 * S, cx + 7 * S); py = rng.randint(12 * S, 24 * S)
        d.ellipse([px - S, py - S, px + S, py + S], fill=(110, 78, 48, 255))
    d.line([(cx - 12 * S, 28 * S), (cx + 12 * S, 30 * S)], fill=(196, 170, 120, 255), width=2 * S)
    d.line([(cx + 10 * S, 30 * S), (cx + 18 * S, 40 * S)], fill=(196, 170, 120, 255), width=2 * S)
    # the label: worn paper with a lemon slice
    ly = (lvl + bbox[3]) // 2 - 2 * S
    lw = 22 * S if shape != 1 else 18 * S
    paper = (226, 212, 172, 255)
    d.rounded_rectangle([cx - lw, ly - 12 * S, cx + lw, ly + 12 * S], radius=2 * S, fill=paper, outline=(110, 92, 60, 255), width=S)
    r = 8 * S
    d.ellipse([cx - r, ly - r, cx + r, ly + r], fill=(236, 200, 50, 255), outline=(150, 120, 20, 255), width=S)
    d.ellipse([cx - r + 2 * S, ly - r + 2 * S, cx + r - 2 * S, ly + r - 2 * S], fill=(250, 232, 120, 255))
    for k in range(6):
        a = k * math.pi / 3
        d.line([(cx, ly), (cx + math.cos(a) * (r - 2 * S), ly + math.sin(a) * (r - 2 * S))], fill=(236, 210, 90, 255), width=S)
    if p["id"] == "creator":   # the first recipe: a gold seal on the label
        d.ellipse([cx + lw - 9 * S, ly + 4 * S, cx + lw + 3 * S, ly + 16 * S], fill=(200, 150, 40, 255), outline=(110, 70, 10, 255), width=S)
    # grime and wear: dark specks over the glass
    gr = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    gd = ImageDraw.Draw(gr)
    for i in range(140):
        x = rng.randint(0, W - 1); y = rng.randint(0, W - 1)
        if mask.getpixel((x, y)) > 0:
            rr = rng.randint(1, 2) * S
            gd.ellipse([x - rr, y - rr, x + rr, y + rr], fill=(30, 26, 18, rng.randint(25, 70)))
    img.alpha_composite(gr)
    return img.resize((128, 128), Image.LANCZOS)


def main():
    D = json.load(open(os.path.join(ROOT, "data", "lemonade.json")))
    os.makedirs(OUT, exist_ok=True)
    for i, p in enumerate(D["potions"]):
        rng = random.Random(1000 + i)
        paint(p, i, rng).save(os.path.join(OUT, p["id"] + ".png"))
        print("wrote", p["id"])


if __name__ == "__main__":
    main()
