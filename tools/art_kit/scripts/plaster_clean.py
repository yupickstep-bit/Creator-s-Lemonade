#!/usr/bin/env python3
"""Fade the bare brown patches in the houses' plaster (assets/textures/world/timber_plaster albedo): from inside a room
they read as big brown blotches. The patch keeps its edge and grain at a third of its old strength; beams are untouched.
Run once per fresh texture (a second run fades what is left again): python3 plaster_clean.py [keep 0..1]"""
import sys, os
import numpy as np, cv2
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/textures/world/timber_plaster")
KEEP = float(sys.argv[1]) if len(sys.argv) > 1 else 0.3

def beams(n):   # the same frame b2a_world.py painted in, a little wider
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n; b = 0.057
    m = ((xx < b) | (xx > 1 - b) | (yy < b) | (yy > 1 - b) | (np.abs(yy - 0.5) < b * 0.82)
         | (np.abs(xx - yy) < b * 0.93) & (yy < 0.5) | (np.abs(xx + yy - 1) < b * 0.93) & (yy >= 0.5)).astype(np.float32)
    return cv2.GaussianBlur(m, (0, 0), n / 700)

for tier, fn, args in (("high", "albedo.webp", [cv2.IMWRITE_WEBP_QUALITY, 88]), ("medium", "albedo.webp", [cv2.IMWRITE_WEBP_QUALITY, 86]), ("low", "albedo.png", [])):
    p = os.path.join(D, tier, fn); im = cv2.imread(p).astype(np.float32) / 255; n = im.shape[0]; was = os.path.getsize(p)
    wall = 1 - beams(n)
    low = cv2.resize(im, (512, 512), interpolation=cv2.INTER_AREA) if n > 512 else im
    for _ in range(3): low = cv2.bilateralFilter(low, 0, 0.05, 7 * low.shape[0] / 512)
    low = cv2.resize(low, (n, n), interpolation=cv2.INTER_CUBIC)
    clean = np.median(im[(wall > 0.99) & (im.mean(2) > np.percentile(im.mean(2)[wall > 0.99], 45))], axis=0)   # the plaster itself
    k = np.clip(clean / np.maximum(low, 0.02), 1.0, 3.0) ** (1 - KEEP)
    out = im * (1 + (k - 1) * wall[..., None])
    cv2.imwrite(p, np.clip(out * 255 + 0.5, 0, 255).astype(np.uint8), args)
    print(tier, n, was, "->", os.path.getsize(p))
