"""Contact sheet of texture sets: each shaded by its own normal/orm maps, with its name. Usage: godot_sheet.py OUT.jpg group [cols]"""
import sys, os, numpy as np, cv2, cairocffi as cairo
sys.path.insert(0, "/home/claude/scripts")
from godot_tex import preview, PACK
out, group = sys.argv[1], sys.argv[2]; cols = int(sys.argv[3]) if len(sys.argv) > 3 else 6
sets = sorted(d for d in os.listdir(f"{PACK}/{group}") if os.path.exists(f"{PACK}/{group}/{d}/high/albedo.webp"))
S = 220; rows = (len(sets) + cols - 1) // cols
sheet = np.full((rows * (S + 26), cols * S, 3), 24, np.uint8)
for i, nm in enumerate(sets):
    r, c = divmod(i, cols); im = preview(f"{group}/{nm}", S)
    sheet[r * (S + 26): r * (S + 26) + S, c * S:(c + 1) * S] = im
surf = cairo.ImageSurface(cairo.FORMAT_RGB24, sheet.shape[1], sheet.shape[0]); ctx = cairo.Context(surf)
buf = np.ndarray((sheet.shape[0], sheet.shape[1], 4), np.uint8, surf.get_data()); buf[..., :3] = sheet[..., ::-1]; buf[..., 3] = 255; surf.mark_dirty()
ctx.set_source_rgb(0.92, 0.88, 0.8); ctx.select_font_face("DejaVu Sans"); ctx.set_font_size(14)
for i, nm in enumerate(sets):
    r, c = divmod(i, cols); ctx.move_to(c * S + 6, r * (S + 26) + S + 18); ctx.show_text(nm.replace("_", " "))
surf.flush(); img = np.ndarray((sheet.shape[0], sheet.shape[1], 4), np.uint8, surf.get_data())[..., :3].copy()
cv2.imwrite(out, img, [cv2.IMWRITE_JPEG_QUALITY, 88]); print(out, len(sets))
