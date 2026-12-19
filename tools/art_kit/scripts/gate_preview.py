"""lit 2x2-tiled preview of gate textures: python3 gate_preview.py OUT.jpg theme"""
import sys, os, cv2, numpy as np
out, th = sys.argv[1], sys.argv[2]; D = f"/home/claude/godot_pack/assets/textures/gate/{th}"
tiles = []
for s in ("wall_1", "wall_2", "wall_3", "floor", "floor_damaged", "ceiling"):
    a = cv2.imread(f"{D}/{s}/albedo.png")[..., ::-1].astype(np.float32) / 255; n = cv2.imread(f"{D}/{s}/normal.png")[..., ::-1].astype(np.float32) / 127.5 - 1
    r = cv2.imread(f"{D}/{s}/roughness.png", 0).astype(np.float32) / 255
    L = np.array([-0.5, 0.6, 0.62]); L /= np.linalg.norm(L); nd = np.clip((n * L).sum(-1), 0, 1)
    hv = (L + np.array([0, 0, 1])); hv /= np.linalg.norm(hv); spec = np.clip((n * hv).sum(-1), 0, 1) ** (2 + 60 * (1 - r) ** 2) * (1 - r) * 0.8
    c = a * (0.12 + 1.1 * nd[..., None]) * np.array([1.0, 0.85, 0.7]) + spec[..., None] * np.array([0.8, 0.8, 0.75])
    c = c * 1.0
    if os.path.exists(f"{D}/{s}/emissive.png"): c += cv2.imread(f"{D}/{s}/emissive.png")[..., ::-1].astype(np.float32) / 255 * 1.2
    t = np.tile(np.clip(c, 0, 1), (2, 2, 1))[..., ::-1].copy(); t = cv2.resize((t * 255).astype(np.uint8), (512, 512), interpolation=cv2.INTER_AREA)
    cv2.putText(t, s, (8, 22), 0, 0.6, (255, 255, 255), 1, cv2.LINE_AA); tiles.append(t)
cv2.imwrite(out, np.vstack([np.hstack(tiles[:3]), np.hstack(tiles[3:])]), [cv2.IMWRITE_JPEG_QUALITY, 85])
