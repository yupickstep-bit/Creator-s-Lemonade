#!/bin/bash
# resumable: sculpt + rig each humanoid monster
cd /home/claude
for s in "$@"; do
  g=godot_pack/assets/models/creatures/$s/$s.glb
  [ -f $g ] && [ $g -nt scripts/b4_hum_mesh.py ] && continue
  python3 scripts/b4_hum_mesh.py $s
  bl/bin/python scripts/b4_hum_rig.py -- $s $(python3 -c "print({'troll':12000,'ogre':12000,'minotaur':12000,'demon':12000,'golem':9000,'orc':10000}.get('$s',8000))") 2>&1 | grep -v "^Info\|INFO\|Draco\|MeshOpt\|Deprecat\|WARN\|^$"
done
echo ALLDONE
