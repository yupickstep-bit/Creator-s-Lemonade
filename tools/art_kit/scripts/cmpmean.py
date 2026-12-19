import sys, cv2
for k in sys.argv[1:]:
    a = cv2.imread(f"/home/claude/tex_orig/blender/tex/{k}/c.webp"); b = cv2.imread(f"/home/claude/tex_new/blender/tex/{k}/c.webp")
    print(k, "orig mean", a.mean().round(1), "new mean", b.mean().round(1), "ratio", (b.mean() / a.mean()).round(2))
