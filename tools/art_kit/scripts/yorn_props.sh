#!/bin/bash
cd /home/claude
while pgrep -f "v2_all.sh|v2_redo.sh|v2_again.sh|yorn_mounts.sh|yorn_beasts.sh|anelse_all.sh" >/dev/null; do sleep 30; done
mkdir -p godot_pack/assets/models/yorn
nm=yornheart
if [ ! -f godot_pack/assets/models/yorn/$nm.glb ]; then
  [ -f b4v2/${nm}_hi.npz ] || python3 scripts/yornheart.py
  timeout 5000 bl/bin/python scripts/v2_build_sdf.py -- $nm 3000 1024 2>&1 | grep -i "DONE\|Trace\|Error:"
  [ -f b4v2/${nm}_low.glb ] && cp b4v2/${nm}_low.glb godot_pack/assets/models/yorn/$nm.glb && echo "OK $nm"
fi
[ -f godot_pack/assets/models/yorn/cocoon_stage5.glb ] || blender -b --python scripts/yorn_cocoon.py -- godot_pack/assets/models/yorn 2>&1 | grep -i "cocoon\|Trace\|Error:"
echo PROPSDONE
