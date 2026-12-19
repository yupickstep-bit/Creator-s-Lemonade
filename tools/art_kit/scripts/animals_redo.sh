#!/bin/bash
# Animals remodelled in Blender (metaball anatomy) -> painterly bake -> rig -> showcase tiles. Resumable: b4v2/done2_<id>
cd /home/claude
tex() { case $1 in bear|cow) echo 2048;; *) echo 1024;; esac; }
for id in ${IDS:-dog fox cat bear rabbit rat cow goat sheep pig boar duck hen rooster owl raven eagle}; do
  [ -f b4v2/done2_$id ] && continue
  timeout 1500 nice bl/bin/python scripts/bl_species.py -- $id 2>&1 | grep -E "META|Error:|Trace"
  rig=b4_quad_rig; case $id in duck|hen|rooster|owl|raven|eagle) rig=b4_bird_rig;; esac
  tris=9000; [ $rig = b4_bird_rig ] && tris=6000
  rm -f b4v2/${id}_low.glb
  timeout 5000 nice bl/bin/python scripts/v2_build_sdf.py -- $id $tris $(tex $id) 2>&1 | grep -i "DONE\|Trace\|Error:"
  [ -f b4v2/${id}_low.glb ] || { echo "FAIL bake $id"; continue; }
  timeout 3000 nice bl/bin/python scripts/$rig.py -- $id $tris 2>&1 | grep -i "verts\|Trace\|Error:" | head -3
  [ godot_pack/assets/models/creatures/$id/$id.glb -nt b4v2/${id}_low.glb ] && { touch b4v2/done2_$id; echo "OK $id $(date +%T)"; } || echo "FAIL rig $id"
done
echo ANIMALSDONE
