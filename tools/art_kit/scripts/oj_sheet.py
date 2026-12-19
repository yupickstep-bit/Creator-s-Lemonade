"""fetch, preview and tile candidates: python3 oj_sheet.py OUT.jpg uid [uid ...]"""
import sys, subprocess, os, json, cv2, numpy as np
out, uids = sys.argv[1], sys.argv[2:]
D = json.load(open("/home/claude/ext/objaverse/ok.json"))
subprocess.run(["/home/claude/scripts/oj_fetch.sh"] + uids)
tiles = []; info = {}
os.makedirs("/home/claude/ext/objaverse/prev", exist_ok=True)
for u in uids:
    g = f"/home/claude/ext/objaverse/glb/{u}.glb"; f = f"/home/claude/ext/objaverse/prev/{u}.jpg"
    if not os.path.exists(f) and os.path.exists(g):
        r = subprocess.run(["/home/claude/bl/bin/python", "/home/claude/scripts/oj_preview.py", "--", f, g], capture_output=True, text=True, timeout=600)
        for l in r.stdout.splitlines():
            if l.startswith(("INFO", "IMPORTFAIL", "NOMESH")): info[u] = l; print(u[:8], l, flush=True)
    im = cv2.imread(f) if os.path.exists(f) else np.zeros((420, 420, 3), np.uint8)
    T = np.zeros((460, 420, 3), np.uint8); T[:420] = im
    cv2.putText(T, u[:8] + " " + D[u]["n"][:30], (6, 448), cv2.FONT_HERSHEY_SIMPLEX, 0.45, (230, 230, 230), 1, cv2.LINE_AA); tiles.append(T)
c = 4
while len(tiles) % c: tiles.append(np.zeros_like(tiles[0]))
cv2.imwrite(out, np.vstack([np.hstack(tiles[r:r + c]) for r in range(0, len(tiles), c)]), [cv2.IMWRITE_JPEG_QUALITY, 85])
