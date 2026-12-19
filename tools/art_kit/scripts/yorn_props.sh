#!/bin/bash
cd /home/claude
while pgrep -f "v2_all.sh|v2_redo.sh|v2_again.sh|yorn_mounts.sh|yorn_beasts.sh|anelse_all.sh" >/dev/null; do sleep 30; done
mkdir -p godot_pack/assets/models/yorn
for nm in cocoon_stage1 cocoon_stage2 cocoon_stage3 cocoon_stage4 cocoon_stage5 yornheart; do
  [ -f godot_pack/assets/models/yorn/$nm.glb ] && continue
  [ -f b4v2/${nm}_hi.npz ] || python3 scripts/yorn_cocoon.py $nm
  timeout 5000 bl/bin/python scripts/v2_build_sdf.py -- $nm $( [ $nm = yornheart ] && echo 3000 || echo 9000 ) 1024 2>&1 | grep -i "DONE\|Trace\|Error:"
  [ -f b4v2/${nm}_low.glb ] && cp b4v2/${nm}_low.glb godot_pack/assets/models/yorn/$nm.glb && echo "OK $nm"
done
echo PROPSDONE
