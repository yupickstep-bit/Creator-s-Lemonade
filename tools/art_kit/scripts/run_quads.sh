#!/bin/bash
cd /home/claude
for s in "$@"; do
  [ -f godot_pack/assets/models/creatures/$s/$s.glb ] && [ godot_pack/assets/models/creatures/$s/$s.glb -nt scripts/b4_quad_rig.py ] && continue
  [ -f b4/${s}_raw.npz ] || python3 scripts/b4_quad_mesh.py $s; bl/bin/python scripts/b4_quad_rig.py -- $s $(python3 -c "print({'mount_wolf':9000,'mount_panther':9000,'mount_stag':9000,'bear':9000,'cow':8000}.get('$s',6000))") 2>&1 | grep -v "^Info\|INFO\|Draco\|MeshOpt\|Deprecat\|use_nodes\|WARN"
done
echo ALLDONE
