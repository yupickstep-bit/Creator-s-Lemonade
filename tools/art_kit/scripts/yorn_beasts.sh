#!/bin/bash
# Yornlands Great Beasts (after the mounts): sculpt + v2 bake + rig
cd /home/claude
while pgrep -f "v2_all.sh|v2_redo.sh|v2_again.sh|yorn_mounts.sh" >/dev/null; do sleep 30; done
run() { local id=$1 tris=$2 rig=$3
  [ -f b4v2/done_$id ] && return
  timeout 7000 bl/bin/python scripts/v2_build_sdf.py -- $id $tris 2048 2>&1 | grep -i "DONE\|Trace\|Error:"
  [ -f b4v2/${id}_low.glb ] || { echo "FAIL bake $id"; return; }
  timeout 3000 bl/bin/python scripts/$rig.py -- $id $tris 2>&1 | grep -i "verts\|Trace\|Error:\|no gen"
  [ godot_pack/assets/models/creatures/$id/$id.glb -nt b4v2/${id}_low.glb ] && touch b4v2/done_$id && echo "OK $id"; }
for d in gb_thornmaw gb_glasswing; do [ -f b4/${d}_raw.npz ] || python3 scripts/b4_dragon_mesh.py $d; run $d 20000 b4_gen_rig; done
for m in gb_hollow_matriarch gb_riftcaller gb_ashen_strider; do [ -f b4/${m}_raw.npz ] || python3 scripts/b4_misc_mesh.py $m; run $m 16000 b4_gen_rig; done
[ -f b4v2/gb_duskmane_hi.npz ] || python3 scripts/v2_quad.py gb_duskmane; run gb_duskmane 14000 b4_quad_rig
echo BEASTSDONE
