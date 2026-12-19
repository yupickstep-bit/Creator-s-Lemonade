#!/bin/bash
# build every clothing piece for one sex that is older than /tmp/clmark (resumable)
sx=$1; cd /home/claude
names=$(python3 -c "
import sys,os;sys.path.insert(0,'scripts');import b3_clothes as C
for n in C.catalogue('$sx'):
    if '$sx'=='f' and n.startswith(('beard','moustache')): continue
    p=f'b3/cl_${sx}_{n}_raw.npz'
    if not os.path.exists(p) or os.path.getmtime(p) < os.path.getmtime('/tmp/clmark'): print(n)
")
SEXES=$sx python3 scripts/b3_clothes.py $names
echo DONE_$sx
