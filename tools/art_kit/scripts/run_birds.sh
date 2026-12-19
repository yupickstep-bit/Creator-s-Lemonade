#!/bin/bash
cd /home/claude
for s in hen rooster raven owl duck; do python3 scripts/b4_bird_mesh.py $s && bl/bin/python scripts/b4_bird_rig.py -- $s 5000 2>&1 | grep "verts\|no gen"; done; echo ALLDONE
