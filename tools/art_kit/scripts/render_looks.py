"""Render looks from godot_pack/data/looks.json (one idle pose each) and tile them: python3 render_looks.py OUT.jpg id id ..."""
import json, os, subprocess, sys, cv2, numpy as np
G = "/home/claude/godot_pack"; L = json.load(open(f"{G}/data/looks.json")); A = json.load(open(f"{G}/data/armour_items.json")); C = json.load(open(f"{G}/data/part_cover.json"))
out, ids = sys.argv[1], sys.argv[2:]; tiles = []
for i, lid in enumerate(ids):
    l = L[lid]; sx = "male" if l["sex"] == "m" else "female"; ex = []; tint = {}; tuck = hide = 0
    for p in l["parts"]:
        ex.append(f"{G}/assets/models/people/parts/{p['part']}_{sx}.glb"); tint[p["part"].split("_")[0]] = p["tint"]
        c = C["clothes"].get(p["part"], {}); tuck |= c.get("tuck", 0); hide |= c.get("hide", 0)
    for slot, key in l["armour"].items():
        if slot == "shield": continue      # held in the hand in game (BoneAttachment on forearm.L)
        it = A[key]; ex.append(f"{G}/assets/models/armour/{key}_{sx}.glb" if it["slot"] in ("chest", "legs") else f"{G}/assets/models/armour/{key}.glb")
        t = C["armour_tuck"].get(it["slot"], {}); tuck |= t.get(it["style"], t.get("_", 0)); hide |= C["armour_hide"].get(it["slot"], {}).get(it["style"], 0)
    h = l["skin"].lstrip("#"); skin = ",".join(str(round((int(h[k:k + 2], 16) / 255) ** 2.2, 3)) for k in (0, 2, 4))
    env = dict(os.environ, EXTRA=",".join(e for e in ex if os.path.exists(e)), SHAPE=",".join(f"{k}:{v}" for k, v in l["keys"].items()), SKIN=skin,
               TINT=json.dumps(tint), COVER=str(tuck), HIDE=str(hide), ENV=os.environ.get("ENV", "0.25"))
    f = f"/tmp/look_{i}.jpg"
    subprocess.run(["/home/claude/bl/bin/python", "/home/claude/scripts/render_people.py", "--", f, f"{G}/assets/models/people/body_{sx}.glb", "idle:1"], env=env, capture_output=True)
    im = cv2.imread(f); im = im[:, im.shape[1] // 4: im.shape[1] * 3 // 4]
    im = cv2.resize(im, (300, int(300 * im.shape[0] / im.shape[1])))
    cv2.putText(im, l["name"][:22], (8, im.shape[0] - 12), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (230, 230, 230), 1, cv2.LINE_AA); tiles.append(im); print(lid, flush=True)
cols = 6; h = max(t.shape[0] for t in tiles); tiles = [cv2.copyMakeBorder(t, 0, h - t.shape[0], 0, 0, cv2.BORDER_CONSTANT) for t in tiles]
while len(tiles) % cols: tiles.append(np.zeros_like(tiles[0]))
cv2.imwrite(out, np.vstack([np.hstack(tiles[r:r + cols]) for r in range(0, len(tiles), cols)]), [cv2.IMWRITE_JPEG_QUALITY, 88])
