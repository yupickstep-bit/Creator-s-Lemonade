#!/bin/bash
cd /home/claude
nice -n 12 python3 scripts/anelse.py > /tmp/anelse_build.log 2>&1
nice -n 12 bl/bin/python scripts/anelse_export.py 2>&1 | grep "^blade\|Error\|Trace" > /tmp/anelse_export.log
python3 - <<'PY'
import cv2, numpy as np, glob
fs = sorted(glob.glob('/home/claude/godot_pack/assets/icons/anelse/*_256.png'))
ims = []
for f in fs:
    im = cv2.imread(f, cv2.IMREAD_UNCHANGED).astype(np.float32) / 255; a = im[..., 3:]; ims.append(((im[..., :3] * a + 0.12 * (1 - a)) * 255).astype(np.uint8))
while len(ims) % 10: ims.append(np.zeros_like(ims[0]))
cv2.imwrite('/home/claude/out/Anelse_blades.jpg', np.vstack([np.hstack(ims[r:r + 10]) for r in range(0, len(ims), 10)]), [cv2.IMWRITE_JPEG_QUALITY, 85])
PY
echo ANELSEDONE
