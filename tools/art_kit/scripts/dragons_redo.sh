#!/bin/bash
# Dragons remodelled in Blender (bone-driven metaball anatomy + wing membranes) -> bake -> rig. Resumable: b4v2/done3_<id>
cd /home/claude
for id in ${IDS:-dr_great dragon dr_wyvern dr_drake dr_hydra dr_hydra5 w_fire w_ice w_storm w_earth w_venom w_shadow w_tide w_wind w_crystal w_magma w_bone w_sun w_god_space w_god_time w_god_wealth w_god_ruler mount_dragon mount_drake gb_thornmaw gb_glasswing}; do
  [ -f b4v2/done3_$id ] && continue
  timeout 1500 nice bl/bin/python scripts/bl_species.py -- $id 2>&1 | grep -E "META|Error:|Trace"
  tris=14000; case $id in w_god*|dr_hydra5|gb_*) tris=18000;; dr_great) tris=16000;; esac
  rm -f b4v2/${id}_low.glb
  timeout 5000 nice bl/bin/python scripts/v2_build_sdf.py -- $id $tris 2048 2>&1 | grep -i "DONE\|Trace\|Error:"
  [ -f b4v2/${id}_low.glb ] || { echo "FAIL bake $id"; continue; }
  timeout 3000 nice bl/bin/python scripts/b4_gen_rig.py -- $id $tris 2>&1 | grep -i "verts\|Trace\|Error:" | head -3
  [ godot_pack/assets/models/creatures/$id/$id.glb -nt b4v2/${id}_low.glb ] && { touch b4v2/done3_$id; echo "OK $id $(date +%T)"; } || echo "FAIL rig $id"
done
echo DRAGONSDONE
