#!/bin/bash
# Gate bosses (low priority): after the creature and beast queue. Sculpts are in b4/boss_*_raw.npz.
cd /home/claude
while pgrep -f "v2_all.sh|v2_redo.sh|v2_again.sh|yorn_mounts.sh|yorn_beasts.sh|yorn_props.sh" >/dev/null; do sleep 30; done
for id in boss_slag_colossus boss_drowned_abbot boss_rime_wyrm boss_rootmother boss_ossuary_colossus boss_breach_herald; do
  [ -f b4v2/done_$id ] && continue
  [ -f b4/${id}_raw.npz ] || python3 scripts/b4_misc_mesh.py $id
  timeout 7000 nice -n 5 bl/bin/python scripts/v2_build_sdf.py -- $id 16000 2048 2>&1 | grep -i "DONE\|Trace\|Error:"
  [ -f b4v2/${id}_low.glb ] || { echo "FAIL bake $id"; continue; }
  timeout 3000 bl/bin/python scripts/b4_gen_rig.py -- $id 16000 2>&1 | grep -i "verts\|Trace\|Error:\|no gen"
  [ godot_pack/assets/models/creatures/$id/$id.glb -nt b4v2/${id}_low.glb ] && touch b4v2/done_$id && echo "OK $id"
done
echo BOSSESDONE
