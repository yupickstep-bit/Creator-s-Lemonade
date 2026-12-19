"""render a before/after preview of a world material and label it"""
import sys, subprocess, cv2
key, mode = sys.argv[1], sys.argv[2]; extra = sys.argv[3:4]
out = f"/home/claude/previews/{key}.jpg"
import os; os.makedirs("/home/claude/previews", exist_ok=True)
r = subprocess.run(["/home/claude/bl/bin/python", "/home/claude/scripts/preview_world.py", "--", key, mode, out] + extra, capture_output=True, text=True)
if not os.path.exists(out): print(r.stdout[-2000:], r.stderr[-2000:]); sys.exit(1)
im = cv2.imread(out); h, w = im.shape[:2]
for txt, x in (("BEFORE", 20), ("AFTER", w // 2 + 20)):
    cv2.putText(im, txt, (x, 40), cv2.FONT_HERSHEY_DUPLEX, 1.0, (0, 0, 0), 4, cv2.LINE_AA)
    cv2.putText(im, txt, (x, 40), cv2.FONT_HERSHEY_DUPLEX, 1.0, (235, 235, 235), 1, cv2.LINE_AA)
cv2.putText(im, key, (20, h - 20), cv2.FONT_HERSHEY_DUPLEX, 0.8, (235, 235, 235), 1, cv2.LINE_AA)
cv2.imwrite(out, im, [cv2.IMWRITE_JPEG_QUALITY, 88]); print(out)
