# The picture shown while the game loads (project.godot, application/boot_splash): the icon's shield over the game's name, in
# the title screen's lettering, on the dark the picture ends in (so any screen shape continues it with boot_splash/bg_color).
# Run: blender -b --python tools/art_kit/scripts/app_icon.py -- /tmp/icon.png   (512x512)
#      python3 tools/art_kit/scripts/boot_splash.py /tmp/icon.png assets/ui/boot_splash.png
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H, BG = 1920, 1080, (13, 9, 7)
icon = Image.open(sys.argv[1]).convert("RGBA")
im = Image.new("RGB", (W, H), BG)
# a warm light behind the shield, gone well before the edges
glow = Image.new("L", (W, H), 0)
ImageDraw.Draw(glow).ellipse((W // 2 - 380, 210, W // 2 + 380, 610), fill=135)
glow = glow.filter(ImageFilter.GaussianBlur(70))
im = Image.composite(Image.new("RGB", (W, H), (74, 44, 22)), im, glow)
im.paste(icon, (W // 2 - icon.width // 2, 150), icon)
font = ImageFont.truetype("assets/fonts/Cinzel.ttf", 104); font.set_variation_by_axes([800])
d = ImageDraw.Draw(im)
text = "Creator's Lemonade"; gap = 3
x = (W - d.textlength(text, font=font) - gap * (len(text) - 1)) / 2; y = 820
for dy, col, st in ((7, (0, 0, 0), 6), (0, (10, 7, 5), 6), (0, (112, 74, 20), 2), (0, (246, 207, 78), 0)):
    cx = x
    for ch in text:
        d.text((cx, y + dy), ch, font=font, fill=col, anchor="ls", stroke_width=st, stroke_fill=col); cx += d.textlength(ch, font=font) + gap
for p in ((0, 0), (W - 1, 0), (0, H - 1), (W // 2, 0), (W // 2, H - 1), (0, H // 2)): assert im.getpixel(p) == BG, p
im.save(sys.argv[2], optimize=True); print("SPLASH", sys.argv[2], im.size)
