#!/bin/bash
# Theme preview sheets for the gate monsters: bash gm_sheet.sh drowned foundry ...
cd /home/claude
for th in "$@"; do
  for k in thrall hound crawler floater; do for e in "" _elder; do id=gm_${th}_${k}$e
    w=1; [ $k = crawler ] && w=1.45; [ -f /tmp/gm/$id.jpg ] || WIDE=$w SPP=32 CLOSE=0 timeout 600 nice bl/bin/python scripts/v2_show.py -- /tmp/gm/$id.jpg godot_pack/assets/models/creatures/$id/$id.glb idle:5 2>&1 | grep -iE "^Error|Trace"
  done; done
  python3 - $th <<'PY'
import sys, json
from PIL import Image, ImageDraw, ImageFont
th = sys.argv[1]; C = json.load(open('/home/claude/godot_pack/data/creatures.json'))['creatures']
F = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 20); F2 = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 13); W, H = 440, 520
o = Image.new('RGB', (W * 4, H * 2), (12, 12, 14)); d = ImageDraw.Draw(o)
for i, k in enumerate(('thrall', 'hound', 'crawler', 'floater')):
    for j, e in enumerate(('', '_elder')):
        sid = f'gm_{th}_{k}{e}'
        try: im = Image.open(f'/tmp/gm/{sid}.jpg')
        except Exception: continue
        im.thumbnail((W, H - 40)); o.paste(im, (i * W + (W - im.width) // 2, j * H))
        d.text((i * W + 10, j * H + H - 40), C[sid]['name'], font=F, fill=(225, 220, 205)); d.text((i * W + 10, j * H + H - 17), sid, font=F2, fill=(140, 140, 150))
o.save(f'/home/claude/out/Gate_monsters_{th}.jpg', quality=88)
PY
done
