import glob, os, sys
mark = os.path.getmtime(sys.argv[1]); pre = sys.argv[2]; out = []
for p in sorted(glob.glob(f"/home/claude/b3/{pre}_*_raw.npz")):
    if os.path.getmtime(p) < mark: continue
    nm = os.path.basename(p)[:-8]; part = nm.split("_", 2)[2]
    dec = p.replace("_raw", "_dec")
    if os.path.exists(dec) and os.path.getmtime(dec) > os.path.getmtime(p): continue
    if pre == "cl":
        t = 6000 if part.startswith("hair") else 4000 if part.startswith(("beard", "moustache")) else 3000 if part in ("gloves", "belt", "bracers", "cap", "sash", "scarf", "shoes") else \
            12000 if part in ("gambeson", "robe", "dress", "cloak", "tunic") else 9000
    else:
        import json; it = json.load(open("/home/claude/b3/armour_items.json"))[part]
        t = {"chest": 10000, "legs": 7000, "head": 5000, "feet": 4000, "shield": 3000}[it["slot"]]
    out.append(f"{nm}:{t}")
print(" ".join(out))
