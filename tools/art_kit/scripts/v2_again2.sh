#!/bin/bash
# third pass for bakes that ran out of memory (after the beasts and bosses, one at a time)
cd /home/claude
while pgrep -f "scripts/v2_again.sh|scripts/yorn_mounts.sh|scripts/yorn_beasts.sh|scripts/boss_all.sh|scripts/yorn_props.sh" >/dev/null; do sleep 30; done
echo "again2 $(date +%T)"; scripts/v2_all.sh
if [ ! -f b4v2/done_gb_duskmane ]; then
  python3 scripts/v2_quad.py gb_duskmane
  timeout 7000 bl/bin/python scripts/v2_build_sdf.py -- gb_duskmane 14000 2048 2>&1 | grep -i "DONE\|Trace\|Error:"
  timeout 3000 bl/bin/python scripts/b4_quad_rig.py -- gb_duskmane 14000 2>&1 | grep -i "verts\|Trace\|Error:"
  [ godot_pack/assets/models/creatures/gb_duskmane/gb_duskmane.glb -nt b4v2/gb_duskmane_low.glb ] && touch b4v2/done_gb_duskmane && echo "OK gb_duskmane"
fi
echo AGAIN2DONE
