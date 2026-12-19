"""Batch 4 group 2: one parametric sculpt for four-legged animals (canines, cats, deer and cattle, sheep, goats,
pigs and boars, bears, rats and rabbits). Same joint layout and rig as mount_horse (MountQuad), so they share the
animation code. Writes b4/<id>_raw.npz (v, f, col R coat / G long hair / B keratin, eye) + b4/<id>_joints.json.
python3 b4_quad_mesh.py <id> [...]"""
import sys, json, numpy as np
sys.path.insert(0, "/home/claude/scripts")
from b3_sdf import Sculpt
V3 = lambda *a: np.array(a, np.float32)

# H shoulder height, L shoulder-to-hip length, g girth, n neck (length, rise), snout length, head size, ears, tail, feet, extras
SP = {
 "wolf":        dict(H=0.85, L=0.62, g=0.13, n=(0.28, 0.25), snout=0.19, head=0.12, ears="pointed", tail="bushy", feet="paw", ruff=0.08, legw=0.035),
 "mount_wolf":  dict(H=1.5, L=1.1, g=0.24, n=(0.45, 0.25), snout=0.32, head=0.21, ears="pointed", tail="bushy", feet="paw", ruff=0.17, legw=0.065),
 "pet_wolf":    dict(H=0.7, L=0.5, g=0.11, n=(0.22, 0.3), snout=0.15, head=0.1, ears="pointed", tail="bushy", feet="paw", ruff=0.05, legw=0.03, collar=True),
 "fox":         dict(H=0.4, L=0.36, g=0.065, n=(0.14, 0.25), snout=0.1, head=0.06, ears="big", tail="brush", feet="paw", ruff=0.02, legw=0.014),
 "dog":         dict(H=0.65, L=0.5, g=0.12, n=(0.2, 0.3), snout=0.13, head=0.1, ears="drop", tail="thin", feet="paw", ruff=0.0, legw=0.032),
 "cat":         dict(H=0.3, L=0.3, g=0.06, n=(0.08, 0.45), snout=0.03, head=0.05, ears="cat", tail="long", feet="paw", ruff=0.0, legw=0.013, cat=True),
 "mount_panther": dict(H=1.3, L=1.15, g=0.21, n=(0.3, 0.35), snout=0.12, head=0.17, ears="cat", tail="long", feet="paw", ruff=0.0, legw=0.07, cat=True),
 "deer":        dict(H=1.2, L=0.8, g=0.16, n=(0.45, 0.75), snout=0.2, head=0.09, ears="deer", tail="short", feet="hoof", ruff=0.05, legw=0.03, antlers=0.55),
 "mount_stag":  dict(H=1.7, L=1.15, g=0.23, n=(0.62, 0.75), snout=0.27, head=0.13, ears="deer", tail="short", feet="hoof", ruff=0.12, legw=0.045, antlers=0.85),
 "cow":         dict(H=1.4, L=1.05, g=0.3, n=(0.3, 0.1), snout=0.25, head=0.15, ears="cow", tail="tuft", feet="hoof", ruff=0.0, legw=0.06, horns="cow", dewlap=True, hump=0.06),
 "sheep":       dict(H=0.75, L=0.6, g=0.2, n=(0.2, 0.4), snout=0.13, head=0.08, ears="cow", tail="short", feet="hoof", ruff=0.0, legw=0.025, horns="spiral", fleece=0.07),
 "goat":        dict(H=0.75, L=0.6, g=0.14, n=(0.25, 0.6), snout=0.13, head=0.075, ears="cow", tail="short", feet="hoof", ruff=0.0, legw=0.025, horns="goat", beard=True),
 "pig":         dict(H=0.7, L=0.75, g=0.24, n=(0.12, 0.05), snout=0.18, head=0.12, ears="pig", tail="curl", feet="hoof", ruff=0.0, legw=0.045),
 "boar":        dict(H=0.9, L=0.85, g=0.24, n=(0.12, 0.1), snout=0.25, head=0.14, ears="pointed", tail="thin", feet="hoof", ruff=0.1, legw=0.05, tusks=True),
 "bear":        dict(H=1.3, L=1.0, g=0.3, n=(0.25, 0.1), snout=0.18, head=0.17, ears="round", tail="stub", feet="bearpaw", ruff=0.1, legw=0.11, hump=0.12),
 "rat":         dict(H=0.55, L=0.5, g=0.12, n=(0.08, 0.2), snout=0.12, head=0.08, ears="round", tail="rat", feet="paw", ruff=0.0, legw=0.03),
 "rabbit":      dict(H=0.25, L=0.2, g=0.07, n=(0.04, 0.4), snout=0.04, head=0.05, ears="rabbit", tail="scut", feet="paw", ruff=0.0, legw=0.014, rabbit=True),
}

def sculpt(sid):
    p = SP[sid]; H, L, g, lw = p["H"], p["L"], p["g"], p["legw"]
    S = Sculpt(); J = {}
    zf, zh = L * 0.5, -L * 0.5          # shoulder and hip along the body
    yb = H * 0.95                       # top of the back
    cat = p.get("cat"); rab = p.get("rabbit")
    # trunk
    S.ell(V3(0, yb - g * 0.95, 0), V3(g, g * 1.05, L * 0.62), k=g * 0.3)
    S.ell(V3(0, yb - g * 0.85, zf * 0.85), V3(g * 0.95, g * 1.15, g * 1.1), k=g * 0.35)
    S.ell(V3(0, yb - g * 0.85 + (0.05 * H if rab else 0), zh * 0.9), V3(g * 1.0, g * 1.05, g * (1.4 if rab else 1.15)), k=g * 0.35)
    if p.get("hump"): S.ell(V3(0, yb - g * 0.4, zf * 0.75), V3(g * 0.55, p["hump"] + g * 0.35, g * 0.7), k=g * 0.3)
    if cat: S.ell(V3(0, yb - g * 1.3, 0), V3(g * 0.7, g * 0.5, L * 0.5), k=g * 0.3, cut=True)       # a cat's tuck-up waist
    if p.get("fleece"): S.ell(V3(0, yb - g * 0.9, 0), V3(g + p["fleece"], g * 1.05 + p["fleece"], L * 0.62 + p["fleece"]), k=0.03, tag="hair")
    # neck and head
    nl, nr = p["n"]; neck0 = V3(0, yb - g * 0.3, zf + g * 0.4)
    head0 = neck0 + V3(0, nl * nr, nl * (1 - nr * 0.5) + g * 0.2)
    S.cap(neck0, head0, g * 0.75, p["head"] * 0.85, k=g * 0.3)
    hs = p["head"]; S.ell(head0 + V3(0, hs * 0.2, hs * 0.2), V3(hs * 0.95, hs, hs * 1.1), k=hs * 0.4)
    sn = p["snout"]; tip = head0 + V3(0, -sn * 0.45 - hs * 0.1, hs * 0.9 + sn)
    S.cap(head0 + V3(0, 0, hs * 0.6), tip, hs * 0.62, hs * 0.38, k=hs * 0.3)
    S.ell(tip + V3(0, hs * 0.05, hs * 0.08), V3(hs * 0.25, hs * 0.2, hs * 0.2), k=hs * 0.1, tag="eye")    # nose leather (painted dark like the eyes)
    for s in (1, -1):
        S.ell(head0 + V3(hs * 0.62 * s, hs * 0.35, hs * 0.75), V3(hs * 0.16, hs * 0.13, hs * 0.13), k=hs * 0.05, tag="eye")
        ep = head0 + V3(hs * 0.55 * s, hs * 0.85, hs * 0.05); e = p["ears"]
        if e == "pointed": S.cap(ep, ep + V3(hs * 0.18 * s, hs * 0.8, -hs * 0.05), hs * 0.28, hs * 0.03, k=hs * 0.1)
        elif e == "big": S.cap(ep, ep + V3(hs * 0.3 * s, hs * 1.1, -hs * 0.05), hs * 0.4, hs * 0.04, k=hs * 0.1)
        elif e == "cat": S.cap(ep, ep + V3(hs * 0.15 * s, hs * 0.6, 0), hs * 0.3, hs * 0.03, k=hs * 0.1)
        elif e == "drop": S.cap(ep, ep + V3(hs * 0.35 * s, -hs * 0.7, hs * 0.05), hs * 0.25, hs * 0.18, k=hs * 0.08)
        elif e == "round": S.ell(ep + V3(0, hs * 0.1, 0), V3(hs * 0.22, hs * 0.22, hs * 0.1), k=hs * 0.08)
        elif e == "rabbit": S.cap(ep, ep + V3(hs * 0.2 * s, hs * 2.2, -hs * 0.4), hs * 0.25, hs * 0.18, k=hs * 0.1)
        elif e == "deer": S.cap(ep, ep + V3(hs * 0.9 * s, hs * 0.6, -hs * 0.1), hs * 0.3, hs * 0.1, k=hs * 0.08)
        elif e == "cow": S.cap(ep - V3(0, hs * 0.3, 0), ep + V3(hs * 0.9 * s, -hs * 0.2, -hs * 0.1), hs * 0.25, hs * 0.12, k=hs * 0.08)
        elif e == "pig": S.cap(ep, ep + V3(hs * 0.5 * s, hs * 0.3, hs * 0.5), hs * 0.32, hs * 0.08, k=hs * 0.08)
        hp = head0 + V3(hs * 0.45 * s, hs * 0.95, -hs * 0.1)
        if p.get("horns") == "cow": S.cap(hp, hp + V3(hs * 0.9 * s, hs * 0.35, hs * 0.2), hs * 0.15, hs * 0.04, k=hs * 0.05, tag="keratin")
        if p.get("horns") == "goat": S.cap(hp, hp + V3(hs * 0.25 * s, hs * 0.7, -hs * 0.9), hs * 0.14, hs * 0.03, k=hs * 0.05, tag="keratin")
        if p.get("horns") == "spiral":
            pts = [hp + V3(s * hs * (0.3 + 0.5 * np.sin(a)), hs * 0.5 * np.cos(a), -hs * 0.5 * np.sin(a)) for a in np.linspace(0, 4.2, 8)]
            for i in range(7): S.cap(pts[i], pts[i + 1], hs * (0.2 - i * 0.02), hs * (0.18 - i * 0.02), k=hs * 0.04, tag="keratin")
        if p.get("antlers"):
            A = p["antlers"]; b0 = hp; b1 = b0 + V3(s * A * 0.3, A * 0.55, -A * 0.25); b2 = b1 + V3(s * A * 0.2, A * 0.45, -A * 0.05)
            S.cap(b0, b1, hs * 0.12, hs * 0.08, k=0.01, tag="keratin"); S.cap(b1, b2, hs * 0.08, hs * 0.03, k=0.01, tag="keratin")
            for t, dz in ((0.3, 0.4), (0.6, 0.3), (0.85, 0.2)):
                q = b0 + (b2 - b0) * t; S.cap(q, q + V3(s * A * 0.05, A * 0.25, A * dz), hs * 0.05, hs * 0.015, k=0.01, tag="keratin")
        if p.get("tusks"): S.cap(tip + V3(hs * 0.25 * s, -hs * 0.1, -hs * 0.2), tip + V3(hs * 0.45 * s, hs * 0.25, -hs * 0.1), hs * 0.06, hs * 0.015, k=0.005, tag="keratin")
    jaw0 = head0 + V3(0, -hs * 0.35, hs * 0.2)
    if p.get("beard"): S.cap(jaw0 + V3(0, -hs * 0.2, sn * 0.6), jaw0 + V3(0, -hs * 1.1, sn * 0.5), hs * 0.15, hs * 0.05, k=0.01, tag="hair")
    if p.get("dewlap"): S.ell(neck0 + V3(0, -g * 0.5, g * 0.4), V3(g * 0.25, g * 0.6, g * 0.6), k=g * 0.2)
    if p.get("ruff"):
        r = p["ruff"]; S.cap(neck0 + V3(0, -g * 0.1, -g * 0.1), neck0 * 0.35 + head0 * 0.65, g * 0.6 + r * 0.6, p["head"] * 0.7 + r * 0.3, k=0.02, tag="hair")
    if p.get("collar"): S.cap(neck0 * 0.4 + head0 * 0.6 + V3(-g, 0, 0), neck0 * 0.4 + head0 * 0.6 + V3(g, 0, 0), g * 0.12, k=0.01, tag="keratin")
    # legs (digitigrade paws or hooves)
    for s, side in ((1, "l"), (-1, "r")):
        x = g * 0.55 * s; paw = p["feet"]
        sh, el, wr = V3(g * 0.65 * s, yb - g * 0.5, zf), V3(x, H * 0.52, zf - g * 0.25), V3(x, H * 0.17 if paw != "hoof" else H * 0.3, zf - g * 0.12)
        ft = V3(x, H * 0.04, zf - g * 0.05 + (lw * 1.2 if paw != "hoof" else 0)); toe = ft + V3(0, -H * 0.04, lw * 2.2)
        S.cap(sh, el, lw * 2.1, lw * 1.5, k=lw); S.cap(el, wr, lw * 1.25, lw * 0.85, k=lw * 0.5); S.cap(wr, ft, lw * 0.85, lw * 0.8, k=lw * 0.4)
        if paw == "hoof": S.cap(ft + V3(0, lw * 0.4, 0), ft + V3(0, -lw * 0.9, lw * 0.2), lw * 1.05, lw * 1.25, k=lw * 0.2, tag="keratin")
        else:
            big = 1.5 if paw == "bearpaw" else 1.0
            S.ell(ft + V3(0, -lw * 0.3, lw * 0.9), V3(lw * 1.3 * big, lw * 0.8, lw * 1.7 * big), k=lw * 0.4)
            for c in (-1, -0.33, 0.33, 1): S.cap(ft + V3(c * lw * 0.9 * big, -lw * 0.4, lw * 2.0 * big), ft + V3(c * lw * big, -lw * 0.8, lw * 2.8 * big), lw * 0.22, lw * 0.08, k=lw * 0.05, tag="keratin")
        J[f"f{side}"] = [sh.tolist(), el.tolist(), wr.tolist(), ft.tolist(), (ft + V3(0, -0.005, 0)).tolist(), toe.tolist()]
        hp_, st = V3(g * 0.6 * s, yb - g * 0.6, zh), V3(x * 1.1, H * 0.5, zh + g * 0.35)
        hk = V3(x, H * (0.3 if paw != "hoof" else 0.38) * (1.3 if rab else 1.0), zh - g * 0.45); ft2 = V3(x, H * 0.04, zh - g * 0.25 + (lw * 1.2 if paw != "hoof" else 0))
        S.ell(hp_ * 0.6 + st * 0.4, V3(g * 0.55, g * 0.9, g * 0.7), k=g * 0.35); S.cap(hp_, st, lw * 2.0, lw * 1.6, k=lw)
        S.cap(st, hk, lw * 1.6, lw * 0.9, k=lw * 0.5); S.cap(hk, ft2, lw * 0.85, lw * 0.8, k=lw * 0.4)
        if paw == "hoof": S.cap(ft2 + V3(0, lw * 0.4, 0), ft2 + V3(0, -lw * 0.9, lw * 0.2), lw * 1.05, lw * 1.25, k=lw * 0.2, tag="keratin")
        else:
            big = (1.5 if paw == "bearpaw" else 1.0) * (1.6 if rab else 1.0)
            S.ell(ft2 + V3(0, -lw * 0.3, lw * 0.9), V3(lw * 1.3 * big, lw * 0.8, lw * 1.7 * big), k=lw * 0.4)
            for c in (-1, -0.33, 0.33, 1): S.cap(ft2 + V3(c * lw * 0.9 * big, -lw * 0.4, lw * 2.0 * big), ft2 + V3(c * lw * big, -lw * 0.8, lw * 2.8 * big), lw * 0.22, lw * 0.08, k=lw * 0.05, tag="keratin")
        J[f"h{side}"] = [hp_.tolist(), st.tolist(), hk.tolist(), ft2.tolist(), (ft2 + V3(0, -0.005, 0)).tolist(), (ft2 + V3(0, -H * 0.04, lw * 2.2)).tolist()]
    # tail
    t0 = V3(0, yb - g * 0.4, zh - g * 1.0); tt = p["tail"]
    shapes = {"bushy": (V3(0, -H * 0.45, -H * 0.15), g * 0.25, g * 0.35, "hair"), "brush": (V3(0, -H * 0.35, -H * 0.35), g * 0.35, g * 0.5, "hair"),
              "thin": (V3(0, -H * 0.2, -H * 0.3), lw * 0.6, lw * 0.3, None), "long": (V3(0, -H * 0.5, -H * 0.55), lw * 0.7, lw * 0.5, None),
              "short": (V3(0, -H * 0.08, -H * 0.05), g * 0.15, g * 0.1, None), "tuft": (V3(0, -H * 0.55, -H * 0.05), lw * 0.4, lw * 0.6, None),
              "curl": (V3(0, H * 0.05, -H * 0.1), lw * 0.4, lw * 0.2, None), "stub": (V3(0, -H * 0.03, -H * 0.04), g * 0.12, g * 0.1, None),
              "rat": (V3(0, -H * 0.2, -H * 0.9), lw * 0.6, lw * 0.15, None), "scut": (V3(0, H * 0.02, -H * 0.06), g * 0.35, g * 0.3, "hair")}
    dv, r0, r1, tg = shapes[tt]
    tm = t0 + dv * 0.5 + V3(0, 0, dv[2] * 0.1); t1 = t0 + dv
    S.cap(t0, tm, r0, (r0 + r1) / 2, k=r0 * 0.5, tag=tg); S.cap(tm, t1, (r0 + r1) / 2, r1, k=r0 * 0.4, tag=tg)
    if tt == "tuft": S.ell(t1, V3(lw * 1.2, lw * 2.5, lw * 1.2), k=lw, tag="hair")
    J["spine"] = [[0, yb - g * 0.5, zh], [0, yb - g * 0.45, (zh + zf) * 0.5 - L * 0.05], [0, yb - g * 0.4, zf - L * 0.1], neck0.tolist()]
    J["neck"] = [neck0.tolist(), ((neck0 + head0) / 2).tolist(), head0.tolist()]
    J["head"] = [head0.tolist(), tip.tolist()]; J["jaw"] = [jaw0.tolist(), (tip + V3(0, -hs * 0.35, -sn * 0.1)).tolist()]
    J["tail"] = [t0.tolist(), (t0 + dv * 0.33).tolist(), (t0 + dv * 0.66).tolist(), t1.tolist()]
    J["ears"] = [[(head0 + V3(hs * 0.55 * s, hs * 0.85, hs * 0.05)).tolist(), (head0 + V3(hs * 0.65 * s, hs * 1.5, 0)).tolist()] for s in (1, -1)]
    J["meta"] = dict(H=H, L=L, g=g)
    return S, J

if __name__ == "__main__":
    for sid in sys.argv[1:]:
        S, J = sculpt(sid); H = SP[sid]["H"]; L = SP[sid]["L"]
        ext = max(H * 2.3, L * 2.6)
        lo = [-ext * 0.45, -0.05, -ext * 0.75]; hi = [ext * 0.45, H * 1.9 + SP[sid].get("antlers", 0), ext * 0.8]
        h = max(0.0035, H / 170)
        V, F = S.mesh(lo, hi, h, block=40)
        tag, names = S.tags(V, h * 1.2)
        col = np.zeros((len(V), 3), np.float32); col[:, 0] = 1
        for nm, ch in (("hair", 1), ("keratin", 2)):
            if nm in names: m = tag == names.index(nm); col[m] = 0; col[m, ch] = 1
        eye = tag == names.index("eye") if "eye" in names else np.zeros(len(V), bool)
        np.savez(f"/home/claude/b4/{sid}_raw.npz", v=V, f=F, col=col, eye=eye); json.dump(J, open(f"/home/claude/b4/{sid}_joints.json", "w"), indent=1)
        print(sid, len(V), len(F), flush=True)
