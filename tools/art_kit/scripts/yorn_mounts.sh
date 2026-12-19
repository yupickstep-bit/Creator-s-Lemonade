#!/bin/bash
# Yornlands mounts (after the creature queue): courser, warhorse, duskmane on the MountQuad rig, v2 bake
cd /home/claude
while pgrep -f "v2_all.sh|v2_redo.sh|v2_again.sh" >/dev/null; do sleep 30; done
for m in mount_courser mount_warhorse mount_duskmane; do
  [ -f b4v2/done_$m ] && continue
  python3 scripts/v2_quad.py $m
  timeout 7000 bl/bin/python scripts/v2_build_sdf.py -- $m 10000 2048 2>&1 | grep -i "DONE\|Trace\|Error:"
  timeout 3000 bl/bin/python scripts/b4_quad_rig.py -- $m 10000 2>&1 | grep -i "verts\|Trace\|Error:"
  [ godot_pack/assets/models/creatures/$m/$m.glb -nt b4v2/${m}_low.glb ] && touch b4v2/done_$m && echo "OK $m"
done
echo MOUNTSDONE
