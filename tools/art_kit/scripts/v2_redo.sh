#!/bin/bash
# after the main queue: redo items with improved scripts, then render a gallery sheet
cd /home/claude
while pgrep -f v2_all.sh >/dev/null; do sleep 30; done
echo "redo start $(date +%T)"
timeout 7000 bl/bin/python scripts/v2_build_sdf.py -- kobold 12000 1024 2>&1 | grep -v "^Info\|INFO\|WARN\|Draco\|MeshOpt" | tail -5
[ -f b4v2/kobold_low.glb ] && timeout 3000 bl/bin/python scripts/b4_hum_rig.py -- kobold 12000 2>&1 | grep -i "verts\|Trace" && touch b4v2/done_kobold
timeout 7000 bl/bin/python scripts/v2_build_sdf.py -- mount_horse 10000 2048 2>&1 | grep -i "DONE\|Trace"
timeout 3000 bl/bin/python scripts/b4_horse_rig.py 2>&1 | grep -i "verts\|Trace"
timeout 7000 bl/bin/python scripts/v2_build_sdf.py -- dr_great 16000 2048 2>&1 | grep -i "DONE\|Trace"
timeout 3000 bl/bin/python scripts/b4_gen_rig.py -- dr_great 16000 2>&1 | grep -i "verts\|Trace"
echo REDODONE $(date +%T)
