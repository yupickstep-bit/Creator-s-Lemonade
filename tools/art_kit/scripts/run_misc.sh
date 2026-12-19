#!/bin/bash
# resumable: sculpt + rig each small monster (b4_misc_mesh.py + b4_gen_rig.py)
cd /home/claude
while pgrep -f run_hums.sh >/dev/null; do sleep 20; done
for s in "$@"; do
  g=godot_pack/assets/models/creatures/$s/$s.glb
  [ -f $g ] && [ $g -nt scripts/b4_misc_mesh.py ] && [ $g -nt scripts/b4_gen_rig.py ] && continue
  [ b4/${s}_raw.npz -nt scripts/b4_misc_mesh.py ] || python3 scripts/b4_misc_mesh.py $s
  bl/bin/python scripts/b4_gen_rig.py -- $s $(python3 -c "print({'spiderq':12000,'worm':9000,'gazer':9000,'spider':9000}.get('$s',6000))") 2>&1 | grep "verts\|no gen\|Error\|error"
done
echo ALLDONE
