#!/bin/bash
# Gate monsters: Blender metaball sculpt -> painterly bake -> rig. Resumable: b4v2/done4_<id>
cd /home/claude
for th in ${THEMES:-drowned foundry rime roots ossuary rift}; do for k in thrall hound crawler floater; do for e in "" _elder; do
  id=gm_${th}_${k}$e
  [ -f b4v2/done4_$id ] && continue
  timeout 1500 nice bl/bin/python scripts/bl_gate.py -- $id 2>&1 | grep -E "Error:|Trace"
  rig=b4_gen_rig; [ $k = hound ] && rig=b4_quad_rig
  tris=7000; [ -n "$e" ] && tris=9000
  rm -f b4v2/${id}_low.glb
  timeout 5000 nice bl/bin/python scripts/v2_build_sdf.py -- $id $tris 1024 2>&1 | grep -i "Trace\|Error:"
  [ -f b4v2/${id}_low.glb ] || { echo "FAIL bake $id"; continue; }
  timeout 3000 nice bl/bin/python scripts/$rig.py -- $id $tris 2>&1 | grep -i "Trace\|Error:\|no gen" | head -3
  [ godot_pack/assets/models/creatures/$id/$id.glb -nt b4v2/${id}_low.glb ] && { touch b4v2/done4_$id; echo "OK $id $(date +%T)"; } || echo "FAIL rig $id"
done; done; done
echo GATEDONE
