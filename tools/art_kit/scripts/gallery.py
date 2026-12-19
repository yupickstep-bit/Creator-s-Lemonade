"""Tile single-pose creature renders into a labelled sheet: python3 gallery.py OUT.jpg cols id[:coat][@clip:frame] ..."""
import sys, os, json, subprocess, cv2, numpy as np
out, cols, items = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
G = "/home/claude/godot_pack"; A = json.load(open(f"{G}/data/animals.json")); A.update({k: v for k, v in json.load(open(f"{G}/data/monsters.json")).items() if not k.startswith("_")})
BIRDS = {"hen": ("#6a4024", "#3a2414", "#d8a030"), "rooster": ("#8a3a14", "#1a2a1a", "#d8a030"), "raven": ("#141418", "#0c0c10", "#202020"),
         "owl": ("#7a5a3a", "#5a4028", "#c8b080"), "eagle": ("#3a2a1c", "#2a2016", "#d8b030"), "duck": ("#5a4a3a", "#1e4a2a", "#e08020")}
tiles = []
for it in items:
    clip = "idle:1"
    if "@" in it: it, clip = it.split("@")
    sid, coat = (it.split(":") + [""])[:2]
    if sid in A:
        D = A[sid]; tints = D["coats"].get(coat) or list(D["coats"].values())[0]; sets = D["sets"]; glb = D["model"].replace("res://", G + "/"); eye = D.get("eye", "#140c08")
    else:
        sets = ["creatures/coat_short", "creatures/fur", "creatures/keratin"]; tints = BIRDS[sid]; glb = f"{G}/assets/models/creatures/{sid}/{sid}.glb"; eye = "#e0a020"
    f = f"/tmp/gal_{sid}_{coat}.jpg"
    env = dict(os.environ, EYE=eye, TURN=os.environ.get("TURN", "70"))
    subprocess.run(["/home/claude/bl/bin/python", "/home/claude/scripts/render_creature.py", "--", f, glb, ",".join(f"{s}:{t}" for s, t in zip(sets, tints)), clip], env=env, capture_output=True)
    im = cv2.imread(f); m = im.max(2) > 60
    ys, xs = np.nonzero(np.abs(im.astype(np.int16) - im[0, 0].astype(np.int16)).max(2) > 12)
    if len(xs): im = im[max(0, ys.min() - 20):ys.max() + 20, max(0, xs.min() - 20):xs.max() + 20]
    s = 360 / max(im.shape[:2]); im = cv2.resize(im, (int(im.shape[1] * s), int(im.shape[0] * s)))
    T = np.full((400, 400, 3), im[0, 0], np.uint8); y0 = (380 - im.shape[0]) // 2; x0 = (400 - im.shape[1]) // 2; T[y0:y0 + im.shape[0], x0:x0 + im.shape[1]] = im
    cv2.putText(T, (sid + (" " + coat if coat else "")).replace("_", " "), (10, 392), cv2.FONT_HERSHEY_SIMPLEX, 0.55, (220, 220, 220), 1, cv2.LINE_AA)
    tiles.append(T); print(sid, coat, flush=True)
while len(tiles) % cols: tiles.append(np.full_like(tiles[0], tiles[0][0, 0]))
cv2.imwrite(out, np.vstack([np.hstack(tiles[r:r + cols]) for r in range(0, len(tiles), cols)]), [cv2.IMWRITE_JPEG_QUALITY, 85])
