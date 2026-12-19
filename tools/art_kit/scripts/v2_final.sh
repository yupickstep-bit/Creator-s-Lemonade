#!/bin/bash
# after all builds: gallery sheets of every v2 creature, then zips
cd /home/claude
while pgrep -f "scripts/v2_all.sh|scripts/v2_redo.sh|scripts/v2_again.sh|scripts/yorn_mounts.sh|scripts/yorn_beasts.sh|scripts/boss_all.sh|scripts/v2_again2.sh" >/dev/null; do sleep 30; done
mkdir -p out/v2gal
for f in b4v2/done_*; do id=${f#b4v2/done_}; g=godot_pack/assets/models/creatures/$id/$id.glb; [ -f $g ] || continue
  [ -f out/v2gal/$id.png ] && [ out/v2gal/$id.png -nt $g ] && continue
  clip=$(python3 -c "
import json;C=json.load(open('godot_pack/data/creatures.json'))['creatures'];a=C.get('$id',{}).get('animations',['idle'])
print(next((x for x in ('idle','idle_breathe','idle_hover','swim_idle','idle_coil') if x in a), a[0]))")
  SPP=16 CLOSE=0 timeout 900 bl/bin/python scripts/v2_show.py -- out/v2gal/$id.jpg $g $clip:1 >/dev/null 2>&1
  python3 -c "
import cv2; im=cv2.imread('out/v2gal/$id.jpg'); im=cv2.resize(im,(350,450)); cv2.putText(im,'$id'.replace('_',' '),(8,440),0,0.6,(230,230,230),1,cv2.LINE_AA); cv2.imwrite('out/v2gal/$id.png',im)" 2>/dev/null
done
python3 - <<'PY'
import cv2, numpy as np, os, glob
fs = sorted(glob.glob('/home/claude/out/v2gal/*.png')); per = 24
for i in range(0, len(fs), per):
    ims = [cv2.imread(f) for f in fs[i:i + per]]
    while len(ims) % 6: ims.append(np.zeros_like(ims[0]))
    cv2.imwrite(f'/home/claude/out/Creatures_v2_sheet_{i // per + 1}.jpg', np.vstack([np.hstack(ims[r:r + 6]) for r in range(0, len(ims), 6)]), [cv2.IMWRITE_JPEG_QUALITY, 85])
print('sheets', (len(fs) + per - 1) // per)
PY
cd godot_pack && rm -f ../out/Creators_Lemonade_Godot_7_creatures_v2.zip && zip -qr ../out/Creators_Lemonade_Godot_7_creatures_v2.zip assets/models/creatures assets/models/items/materials data/animals.json data/monsters.json data/creatures.json scripts/creatures scripts/people/character.gdshader docs/Batch4_Creatures.md
zip -qr ../out/Creators_Lemonade_Godot_8_gate_pack.zip assets/textures/gate assets/icons scripts/gate docs/Gate_Dungeon_Pack.md
ls -la ../out/Creators_Lemonade_Godot_7_creatures_v2.zip ../out/Creators_Lemonade_Godot_8_gate_pack.zip
echo FINALDONE
