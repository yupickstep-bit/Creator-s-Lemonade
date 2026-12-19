"""Yornlands banners: Varrowmark (red anvil on black) and Saelith (blue river-eye on white), worn heraldic cloth.
1024x2048 (tall banner) colour + normal + roughness + alpha (torn hem), plus a clean and a battle-worn variant each.
-> godot_pack/assets/textures/yorn/banners/<kingdom>_<state>/"""
import os, sys, math, numpy as np, cv2, cairocffi as cairo
sys.path.insert(0, "/home/claude/scripts")
import gate_tex as G
W, H = 1024, 2048
OUT = "/home/claude/godot_pack/assets/textures/yorn/banners"

def emblem_anvil(ctx, cx, cy, s):
    ctx.move_to(cx - 1.0 * s, cy - 0.35 * s); ctx.line_to(cx + 0.55 * s, cy - 0.35 * s)                 # face with a horn to the left
    ctx.curve_to(cx + 0.9 * s, cy - 0.35 * s, cx + 1.05 * s, cy - 0.2 * s, cx + 1.1 * s, cy - 0.05 * s)
    ctx.line_to(cx + 0.45 * s, cy - 0.05 * s); ctx.line_to(cx + 0.3 * s, cy + 0.2 * s); ctx.line_to(cx + 0.3 * s, cy + 0.45 * s)
    ctx.line_to(cx + 0.65 * s, cy + 0.62 * s); ctx.line_to(cx - 0.65 * s, cy + 0.62 * s); ctx.line_to(cx - 0.3 * s, cy + 0.45 * s)
    ctx.line_to(cx - 0.3 * s, cy + 0.2 * s); ctx.line_to(cx - 0.45 * s, cy - 0.05 * s); ctx.line_to(cx - 1.0 * s, cy - 0.12 * s); ctx.close_path()
    ctx.fill()
    # hammer above, striking sparks
    ctx.save(); ctx.translate(cx + 0.1 * s, cy - 0.9 * s); ctx.rotate(-0.5)
    ctx.rectangle(-0.06 * s, -0.05 * s, 0.12 * s, 0.75 * s); ctx.fill(); ctx.rectangle(-0.3 * s, -0.22 * s, 0.6 * s, 0.22 * s); ctx.fill(); ctx.restore()
    for i in range(7):
        a = -math.pi / 2 + (i - 3) * 0.32; ctx.move_to(cx + 0.15 * s * math.cos(a), cy - 0.45 * s + 0.15 * s * math.sin(a))
        ctx.line_to(cx + 0.45 * s * math.cos(a), cy - 0.45 * s + 0.45 * s * math.sin(a)); ctx.set_line_width(0.04 * s); ctx.stroke()

def emblem_rivereye(ctx, cx, cy, s):
    ctx.set_line_width(0.07 * s)
    ctx.move_to(cx - 1.0 * s, cy); ctx.curve_to(cx - 0.5 * s, cy - 0.7 * s, cx + 0.5 * s, cy - 0.7 * s, cx + 1.0 * s, cy)       # eye outline
    ctx.curve_to(cx + 0.5 * s, cy + 0.7 * s, cx - 0.5 * s, cy + 0.7 * s, cx - 1.0 * s, cy); ctx.stroke()
    ctx.arc(cx, cy, 0.32 * s, 0, 2 * math.pi); ctx.fill()                                                                      # iris
    for k in range(3):                                                                                                         # the river flowing out below
        y0 = cy + 0.75 * s + k * 0.28 * s; ctx.move_to(cx - 0.9 * s, y0)
        for j in range(8): x = cx - 0.9 * s + (j + 1) * 0.225 * s; ctx.curve_to(x - 0.15 * s, y0 - 0.12 * s, x - 0.08 * s, y0 + 0.12 * s, x, y0)
        ctx.stroke()
    for i in range(12):                                                                                                        # lashes as rays
        a = math.pi + i * math.pi / 11; ctx.move_to(cx + 1.05 * s * math.cos(a), cy + 0.62 * s * math.sin(a)); ctx.line_to(cx + 1.3 * s * math.cos(a), cy + 0.85 * s * math.sin(a)); ctx.stroke()

def banner(kingdom, worn):
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H); ctx = cairo.Context(surf)
    field, charge, trim = {"varrowmark": ((0.04, 0.035, 0.035), (0.62, 0.06, 0.05), (0.45, 0.35, 0.15)), "saelith": ((0.86, 0.85, 0.8), (0.12, 0.3, 0.62), (0.7, 0.66, 0.55))}[kingdom]
    ctx.set_source_rgb(*field); ctx.paint()
    ctx.set_source_rgb(*trim); ctx.set_line_width(26); ctx.rectangle(40, 40, W - 80, H - 330); ctx.stroke()                # border
    ctx.set_source_rgb(*charge); (emblem_anvil if kingdom == "varrowmark" else emblem_rivereye)(ctx, W / 2, H * 0.42, 330)
    # swallowtail hem
    ctx.set_source_rgba(0, 0, 0, 0); ctx.set_operator(cairo.OPERATOR_CLEAR); ctx.move_to(W * 0.5, H - 260); ctx.line_to(W * 0.18, H); ctx.line_to(W * 0.82, H); ctx.close_path(); ctx.fill()
    buf = np.frombuffer(surf.get_data(), np.uint8).reshape(H, W, 4).astype(np.float32) / 255
    col = buf[..., [2, 1, 0]].copy(); alpha = buf[..., 3].copy()
    G.N = 1024; weave = np.tile(G.pnoise(1024, 300, 7, 2), (2, 1)); fold = np.tile(G.pnoise(1024, 3, 8, 3), (2, 1))
    folds = np.sin(np.arange(W)[None, :] / W * 2 * np.pi * 3.0 + fold * 2) * 0.5 + 0.5
    col *= (0.82 + 0.12 * weave[..., None]) * (0.75 + 0.3 * folds[..., None])
    dirt = np.clip(np.tile(G.pnoise(1024, 4, 9, 4), (2, 1)) * 1.4 + (np.arange(H)[:, None] / H) * 0.6 - 0.4, 0, 1)
    col = col * (1 - 0.45 * dirt[..., None]) + np.array([0.12, 0.09, 0.06]) * 0.45 * dirt[..., None]
    if worn:
        holes = (np.tile(G.voronoi(1024, 9, 10)[0], (2, 1)) < 0.09) & (np.tile(G.pnoise(1024, 5, 11, 2), (2, 1)) > 0.35)
        tear = (np.arange(H)[:, None] > H - 420) & (np.tile(G.pnoise(1024, 6, 12, 3), (2, 1)) > 0.75 - 1.4 * (np.arange(H)[:, None] - (H - 420)) / 420)
        alpha[holes | tear] = 0; burn = cv2.GaussianBlur((holes | tear).astype(np.float32), (0, 0), 6)
        col = col * (1 - 0.8 * np.clip(burn * 2, 0, 1)[..., None])
    h = 0.6 * folds + 0.08 * weave
    nrm = G.norm_from_h(np.ascontiguousarray(h[:1024]), 6.0); nrm = np.vstack([nrm, G.norm_from_h(np.ascontiguousarray(h[1024:]), 6.0)])
    d = f"{OUT}/{kingdom}_{'worn' if worn else 'clean'}"; os.makedirs(d, exist_ok=True)
    rgba = np.dstack([np.clip(col, 0, 1) ** (1 / 1.0), alpha]); out = (rgba[..., [2, 1, 0, 3]] * 255).astype(np.uint8)
    cv2.imwrite(f"{d}/albedo.png", out)
    cv2.imwrite(f"{d}/normal.png", cv2.cvtColor(((nrm * 0.5 + 0.5) * 255).astype(np.uint8), cv2.COLOR_RGB2BGR))
    cv2.imwrite(f"{d}/roughness.png", (np.full((H, W), 0.88) * 255).astype(np.uint8))
    print(d)

for k in ("varrowmark", "saelith"):
    for w in (False, True): banner(k, w)
