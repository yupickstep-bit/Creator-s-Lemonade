#!/bin/bash
# build every armour mesh older than /tmp/armark (resumable); args: list of "sx:key"
cd /home/claude
python3 - <<'PY'
import sys, os, json
sys.path.insert(0, "scripts"); import numpy as np
import b3_armour as A
mark = os.path.getmtime("/tmp/armark")
json.dump({k: {"name": v["n"], "slot": v["slot"], "style": v["style"], "materials": [A.M[m] for m in v["mats"]], "details": v["o"]} for k, v in A.I.items()},
          open("/home/claude/b3/armour_items.json", "w"), indent=1)
part = os.environ.get("PART", "0/1"); a, b = [int(x) for x in part.split("/")]
jobs = []
for key, it in A.I.items():
    for sx in ("mf" if it["slot"] in ("chest", "legs") else "m"):
        jobs.append((key, sx))
for n, (key, sx) in enumerate(jobs):
    if n % b != a: continue
    if A.I[key]["slot"] == "shield": continue      # held shields do not depend on the body
    p = f"/home/claude/b3/ar_{sx}_{key}_raw.npz"
    if os.path.exists(p) and os.path.getmtime(p) > mark: continue
    it = A.I[key]; pc, _ = A.build(key, sx)
    box = ([-0.4, -0.7, -0.2], [0.4, 0.7, 0.2]) if it["slot"] == "shield" else ([-0.45, -0.02, -0.25], [0.45, 1.95, 0.27])
    V, F = pc.mesh(box[0], box[1], 0.004 if it["slot"] in ("head", "shield") else 0.005, block=40)
    np.savez(p, v=V, f=F); print(sx, key, len(F), flush=True)
print("DONE", flush=True)
PY
