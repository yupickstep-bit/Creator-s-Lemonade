#!/bin/bash
# resumable: sculpt + rig each dragon (b4_dragon_mesh.py + b4_gen_rig.py)
cd /home/claude
for s in "$@"; do
  g=godot_pack/assets/models/creatures/$s/$s.glb
  [ -f $g ] && [ $g -nt scripts/b4_dragon_mesh.py ] && [ $g -nt scripts/b4_gen_rig.py ] && continue
  [ b4/${s}_raw.npz -nt scripts/b4_dragon_mesh.py ] || python3 scripts/b4_dragon_mesh.py $s
  bl/bin/python scripts/b4_gen_rig.py -- $s $(python3 -c "print(18000 if '$s'.startswith('w_god') or 'hydra5' in '$s' else 14000)") 2>&1 | grep "verts\|no gen\|Error\|error"
done
echo ALLDONE
