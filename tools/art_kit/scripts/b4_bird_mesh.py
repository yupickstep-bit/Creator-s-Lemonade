"""Batch 4 group 3: birds (hen, rooster, raven, owl, eagle, duck). Sculpted with the wings spread (rest pose), folded by
animation. Writes b4/<id>_raw.npz (col R body feathers, G flight feathers / tail / comb, B beak and legs; eye) and joints."""
import sys, json, numpy as np
sys.path.insert(0, "/home/claude/scripts")
from b3_sdf import Sculpt, _cap, _ell
V3 = lambda *a: np.array(a, np.float32)
SP = {
 "hen":     dict(H=0.42, span=0.75, body=(0.11, 0.12, 0.15), neck=0.07, head=0.035, beak=0.025, tail="hen", comb=0.6, legs=0.12),
 "rooster": dict(H=0.55, span=0.85, body=(0.12, 0.13, 0.16), neck=0.11, head=0.04, beak=0.03, tail="sickle", comb=1.0, legs=0.16, wattle=True),
 "raven":   dict(H=0.3, span=1.2, body=(0.07, 0.07, 0.14), neck=0.04, head=0.033, beak=0.05, tail="wedge", legs=0.07),
 "owl":     dict(H=0.45, span=1.0, body=(0.11, 0.15, 0.11), neck=0.0, head=0.065, beak=0.018, tail="short", legs=0.06, disc=True, tufts=False),
 "eagle":   dict(H=0.75, span=2.0, body=(0.15, 0.17, 0.26), neck=0.08, head=0.055, beak=0.06, tail="fan", legs=0.13, hook=True),
 "duck":    dict(H=0.34, span=0.9, body=(0.11, 0.09, 0.18), neck=0.09, head=0.035, beak=0.055, tail="short", legs=0.05, flat_bill=True, webbed=True),
}
def sculpt(sid):
    p = SP[sid]; H = p["H"]; bx, by, bz = p["body"]; S = Sculpt(); J = {}
    cy = p["legs"] + by * 0.9                                  # body centre height
    S.ell(V3(0, cy, 0), V3(bx, by, bz), k=0.02)
    S.ell(V3(0, cy + by * 0.25, bz * 0.45), V3(bx * 0.95, by * 0.85, bz * 0.6), k=0.03)         # breast
    neck0 = V3(0, cy + by * 0.55, bz * 0.7); head = neck0 + V3(0, p["neck"] + p["head"] * 0.6, p["neck"] * 0.2 + p["head"] * 0.2)
    S.cap(neck0, head, bx * 0.55, p["head"] * 0.75, k=0.02)
    hs = p["head"]
    if p.get("disc"): S.ell(head, V3(hs * 1.05, hs, hs * 0.85), k=0.02); S.ell(head + V3(0, 0, hs * 0.75), V3(hs * 0.9, hs * 0.85, hs * 0.25), k=0.02, cut=True)
    else: S.ell(head, V3(hs * 0.85, hs, hs * 1.05), k=0.015)
    bk = p["beak"]; b0 = head + V3(0, -hs * 0.1, hs * 0.85)
    if p.get("flat_bill"): S.ell(b0 + V3(0, -hs * 0.15, bk * 0.6), V3(hs * 0.45, hs * 0.18, bk * 0.7), k=0.005, tag="keratin")
    else:
        S.cap(b0, b0 + V3(0, -bk * (0.6 if p.get("hook") else 0.25), bk), hs * 0.38, hs * 0.04, k=0.006, tag="keratin")
    for s in (1, -1):
        S.ell(head + V3(hs * 0.62 * s, hs * 0.15, hs * (0.55 if p.get("disc") else 0.35)), V3(hs * 0.18, hs * 0.18, hs * 0.14), k=0.002, tag="eye")
    if p.get("comb"):
        for i in range(5): S.ell(head + V3(0, hs * (0.95 + 0.25 * np.sin(i * 0.8)), hs * (0.6 - i * 0.3)), V3(hs * 0.12, hs * 0.3 * p["comb"], hs * 0.22), k=0.01, tag="hair")
    if p.get("wattle"): S.ell(b0 + V3(0, -hs * 0.6, -hs * 0.1), V3(hs * 0.15, hs * 0.35, hs * 0.2), k=0.01, tag="hair")
    # tail
    t0 = V3(0, cy + by * 0.3, -bz * 0.85); tt = p["tail"]
    if tt == "sickle":
        for i, a in enumerate(np.linspace(-0.5, 0.5, 5)):
            pts = [t0 + V3(a * 0.05, H * 0.4 * np.sin(u * 2.2) + 0.02, -H * 0.45 * u) for u in np.linspace(0, 1, 5)]
            for j in range(4): S.cap(pts[j], pts[j + 1], 0.012 * (1 - j * 0.2), 0.01 * (1 - j * 0.2), k=0.008, tag="hair")
    else:
        L = {"hen": 0.6, "wedge": 1.0, "fan": 0.8, "short": 0.35}[tt] * bz * 1.4; up = {"hen": 0.8, "wedge": 0.0, "fan": 0.05, "short": 0.15}[tt]
        tip = t0 + V3(0, L * up, -L)
        for a in np.linspace(-0.6, 0.6, 7):
            S.cap(t0, tip + V3(L * 0.55 * a, 0, abs(a) * L * 0.2), bx * 0.25, bx * 0.12, k=0.015, tag="hair")
    # legs and feet
    for s, side in ((1, "l"), (-1, "r")):
        hip = V3(bx * 0.45 * s, cy - by * 0.5, bz * 0.05); ank = V3(bx * 0.45 * s, H * 0.025 + 0.01, bz * 0.1)
        S.cap(hip + V3(0, by * 0.2, 0), hip, bx * 0.35, bx * 0.22, k=0.015)
        S.cap(hip, ank, H * 0.018, H * 0.014, k=0.005, tag="keratin")
        for a in (-0.5, 0, 0.5):
            S.cap(ank, ank + V3(np.sin(a) * H * 0.09, -H * 0.02, np.cos(a) * H * 0.09), H * 0.012, H * 0.006, k=0.004, tag="keratin")
        S.cap(ank, ank + V3(0, -H * 0.02, -H * 0.06), H * 0.01, H * 0.005, k=0.004, tag="keratin")
        if p.get("webbed"): S.ell(ank + V3(0, -H * 0.02, H * 0.06), V3(H * 0.07, H * 0.006, H * 0.06), k=0.003, tag="keratin")
        J[f"leg_{side}"] = [hip.tolist(), ank.tolist(), (ank + V3(0, -H * 0.02, H * 0.09)).tolist()]
        # wing, spread: shoulder, elbow, wrist, tip
        sh = V3(bx * 0.85 * s, cy + by * 0.45, bz * 0.3); half = p["span"] / 2 - bx
        el = sh + V3(s * half * 0.3, 0, -0.01); wr = el + V3(s * half * 0.32, 0, 0.0); tp = wr + V3(s * half * 0.38, 0, -0.03)
        ch = min(p["span"] * 0.16, bz * 1.3)                    # chord
        for a, b, c0, c1 in ((sh, el, ch * 1.0, ch * 1.0), (el, wr, ch * 1.0, ch * 0.9), (wr, tp, ch * 0.9, ch * 0.35)):
            def panel(P, a=a, b=b, c0=c0, c1=c1):     # a thin feathered sheet behind the bone, chord c0 -> c1
                ab = b - a; L2 = float(ab @ ab); t = ((P - a) @ ab) / L2; tc = np.clip(t, 0, 1)
                base = a + tc[..., None] * ab; u = base[..., 2] - P[..., 2]; cw = c0 + (c1 - c0) * tc
                th = 0.004 + 0.006 * np.clip(1 - u / np.maximum(cw, 1e-3), 0, 1)
                along = np.maximum(-t, t - 1) * np.sqrt(L2)
                return np.maximum(np.maximum(np.abs(P[..., 1] - base[..., 1]) - th, np.maximum(-u - 0.005, u - cw)), along)
            S._push("add", panel, (a + b) / 2 + V3(0, 0, -c0 / 2), float(np.linalg.norm(b - a) / 2 + c0), 0.008, "hair")
            S.cap(a, b, ch * 0.12, ch * 0.08, k=0.02)                                          # leading edge (coverts)
        for i in range(6):                                                                   # primaries
            u = i / 5; q = wr + (tp - wr) * u
            S.cap(q, q + V3(s * ch * 0.25 * u, 0, -ch * (0.9 - 0.4 * u)), 0.006, 0.003, k=0.008, tag="hair")
        J[f"wing_{side}"] = [sh.tolist(), el.tolist(), wr.tolist(), tp.tolist()]
    J["spine"] = [[0, cy, -bz * 0.6], [0, cy + by * 0.1, bz * 0.1], neck0.tolist()]
    J["neck"] = [neck0.tolist(), ((neck0 + head) / 2).tolist(), head.tolist()]
    J["head"] = [head.tolist(), (b0 + V3(0, 0, bk)).tolist()]
    J["tail"] = [t0.tolist(), (t0 + V3(0, 0, -bz * 0.8)).tolist()]
    J["meta"] = dict(H=H, span=p["span"])
    return S, J
if __name__ == "__main__":
    for sid in sys.argv[1:]:
        S, J = sculpt(sid); H = SP[sid]["H"]; sp = SP[sid]["span"]
        V, F = S.mesh([-sp * 0.55, -0.02, -H * 1.3], [sp * 0.55, H * 1.6, H * 0.9], max(0.0016, H / 220), block=40)
        tag, names = S.tags(V, 0.004)
        col = np.zeros((len(V), 3), np.float32); col[:, 0] = 1
        for nm, ch in (("hair", 1), ("keratin", 2)):
            if nm in names: m = tag == names.index(nm); col[m] = 0; col[m, ch] = 1
        eye = tag == names.index("eye") if "eye" in names else np.zeros(len(V), bool)
        np.savez(f"/home/claude/b4/{sid}_raw.npz", v=V, f=F, col=col, eye=eye); json.dump(J, open(f"/home/claude/b4/{sid}_joints.json", "w"), indent=1)
        print(sid, len(V), len(F), flush=True)
