#!/bin/bash
cd /home/claude
nice -n 10 timeout 5400 bl/bin/python scripts/armour_icons.py 2>&1 | grep -E "ICON|skip|nomodel|Error|Trace"
python3 - <<'PY'
import cv2, os
D = "/home/claude/godot_pack/assets/icons/armour"
for f in os.listdir(D):
    if f.endswith("_256.png"):
        im = cv2.imread(f"{D}/{f}", cv2.IMREAD_UNCHANGED); cv2.imwrite(f"{D}/{f[:-8]}.png", cv2.resize(im, (128, 128), interpolation=cv2.INTER_AREA))
print("small done")
PY
echo ARMOURICONSDONE
