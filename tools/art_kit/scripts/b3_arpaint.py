"""Add armour material weights (R main, G secondary, B trim) to the decimated armour meshes."""
import sys, glob, os, numpy as np
sys.path.insert(0, "/home/claude/scripts"); import b3_armour as A
for p in sorted(glob.glob("/home/claude/b3/ar_*_dec.npz")):
    sx, key = os.path.basename(p)[3:-8].split("_", 1)
    d = dict(np.load(p)); d["mat"] = A.paint(key, sx, d["v"]); np.savez(p, **d)
    print(key, sx, np.round(d["mat"].mean(0), 2), flush=True)
