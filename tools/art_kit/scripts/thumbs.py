import sys, urllib.request, io
from PIL import Image, ImageDraw
names = sys.argv[2:]; out = sys.argv[1]; sz = 220; cols = 6
S = Image.new("RGB", (cols * sz, ((len(names) + cols - 1) // cols) * (sz + 14)), (20, 20, 20)); d = ImageDraw.Draw(S)
for i, n in enumerate(names):
    try:
        import subprocess; b = subprocess.run(["curl", "-sfL", f"https://cdn.polyhaven.com/asset_img/thumbs/{n}.png?width={sz}&height={sz}"], capture_output=True, check=True).stdout; im = Image.open(io.BytesIO(b)).convert("RGB").resize((sz, sz))
    except Exception as e:
        im = Image.new("RGB", (sz, sz), (90, 0, 0))
    x, y = (i % cols) * sz, (i // cols) * (sz + 14); S.paste(im, (x, y + 14)); d.text((x + 2, y + 1), n, fill=(255, 255, 0))
S.save(out, quality=85)
