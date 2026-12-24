"""cloth_drape.py <body_female.glb> <out folder> <garment.glb> ...: what a woman wears hangs over her chest.

The pack's clothes and armour are the bare body pushed outward, so mail and plate showed everything under them. This lays each piece
over the chest the way cloth lies: the hollows are spanned, small shapes are gone, the figure stays. It moves every piece by what the
body itself has there, seen through that piece's own thickness, so quilting, scales, straps and spikes stay, and one layer never
comes through another. Every body shape (morph target) has its own. Triangles, UVs and weights stay as they are. Run it once, on the
original models; a piece with nothing in front of the chest is left out. Needs numpy, no Blender.
"""
import os
import sys

import numpy as np

from boot_toes import dense, read, save

STEP = 0.0025
X = np.arange(-0.24, 0.2401, STEP)
Y = np.arange(0.95, 1.5501, STEP)
SPAN = 0.13                 # m: how tightly cloth is drawn over a hollow (the radius it still follows)
ROUND = 0.017               # m: shapes smaller than this are gone
LIFT = 0.0015
# scales, quilting and spikes: these keep their pattern where the others are smoothed
PATTERN = ("gambeson", "scale", "f_scalehauberk", "saelith_scale", "jade", "dragon", "tidecaller", "rosewraith", "thornhide")


def ease(a, b, v):
    t = np.clip((v - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def front(P, tris):
    """the body seen from the front: how far forward it comes at each place"""
    H = np.full((len(Y), len(X)), -1.0)
    T = P[tris]
    T = T[(np.abs(T[:, :, 0]).min(1) < 0.26) & (T[:, :, 1].max(1) > Y[0]) & (T[:, :, 1].min(1) < Y[-1])]
    for a, b, c in T:
        area = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if area <= 1e-12:
            continue                                 # its back
        lo, hi = np.minimum(np.minimum(a, b), c), np.maximum(np.maximum(a, b), c)
        i0, i1 = np.searchsorted(X, lo[0]), np.searchsorted(X, hi[0], "right")
        k0, k1 = np.searchsorted(Y, lo[1]), np.searchsorted(Y, hi[1], "right")
        if i0 >= i1 or k0 >= k1:
            continue
        gx, gy = np.meshgrid(X[i0:i1], Y[k0:k1])
        v = ((gx - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (gy - a[1])) / area
        w = ((b[0] - a[0]) * (gy - a[1]) - (gx - a[0]) * (b[1] - a[1])) / area
        z = np.where((v >= -1e-6) & (w >= -1e-6) & (v + w <= 1.0 + 1e-6), a[2] + v * (b[2] - a[2]) + w * (c[2] - a[2]), -1.0)
        H[k0:k1, i0:i1] = np.maximum(H[k0:k1, i0:i1], z)
    return H


def blur(H, s):
    r = np.arange(-int(3 * s / STEP) - 1, int(3 * s / STEP) + 2)
    k = np.exp(-0.5 * (r * STEP / s) ** 2)
    k /= k.sum()
    for ax in (0, 1):
        pad = [(len(r) // 2,) * 2 if a == ax else (0, 0) for a in (0, 1)]
        H = np.apply_along_axis(lambda v: np.convolve(v, k, "valid"), ax, np.pad(H, pad, "edge"))
    return H


def thicker(H, t):
    """the same body under something t thick"""
    n = int(t / STEP)
    out = H.copy()
    P = np.pad(H, n, constant_values=-1.0)
    for a in range(-n, n + 1):
        for b in range(-n, n + 1):
            r = (a * a + b * b) * STEP * STEP
            if r <= t * t:
                out = np.maximum(out, P[n + a:n + a + H.shape[0], n + b:n + b + H.shape[1]] + np.sqrt(t * t - r))
    return out


def spanned(H):
    """what a cloth laid over it from the front would look like"""
    for sign in (1.0, -1.0):                         # out over the hollows, and back in again
        for G, ax in ((X, 1), (Y, 0)):
            Q = (G[:, None] - G[None, :]) ** 2 / (2.0 * SPAN)
            V = sign * (H if ax == 1 else H.T)
            V = np.stack([(row[None, :] - Q).max(1) for row in V])
            H = sign * (V if ax == 1 else V.T)
    return H


def move_of(H, t):
    H = np.maximum(thicker(H, t), MID)                # (nothing there: the plane down the body's middle)
    H = blur(H, 0.0025)
    D = blur(spanned(H), ROUND) + LIFT - H
    away = -np.sign(X)[None, :] * np.gradient(blur(H, 0.008), STEP, axis=1)      # where the body turns to its side, cloth lies close
    w = ease(0.165, 0.135, np.abs(X))[None, :] * (ease(1.02, 1.1, Y) * ease(1.485, 1.42, Y))[:, None] * ease(1.7, 0.7, away)
    return np.minimum(D, 0.04) * blur(w, 0.008)


def at(F, P):
    u = np.clip((P[:, 0] - X[0]) / STEP, 0.0, len(X) - 1.001)
    v = np.clip((P[:, 1] - Y[0]) / STEP, 0.0, len(Y) - 1.001)
    i, k = u.astype(int), v.astype(int)
    a, b = u - i, v - k
    return F[k, i] * (1 - a) * (1 - b) + F[k, i + 1] * a * (1 - b) + F[k + 1, i] * (1 - a) * b + F[k + 1, i + 1] * a * b


def laid(P, N, D):
    """a piece's points and normals moved by D, front only"""
    dy, dx = np.gradient(D, STEP)
    f = ease(MID, MID + 0.03, P[:, 2])
    e = 1e-4
    df = (ease(MID, MID + 0.03, P[:, 2] + e) - ease(MID, MID + 0.03, P[:, 2] - e)) / (2 * e)
    d = at(D, P)
    P2 = P.copy()
    P2[:, 2] += d * f
    g = np.stack([at(dx, P) * f, at(dy, P) * f, d * df], 1)
    N2 = N - g * (N[:, 2] / np.maximum(1.0 + g[:, 2], 0.2))[:, None]
    return P2, N2 / (np.linalg.norm(N2, axis=1, keepdims=True) + 1e-9)


def bend(u, v):
    u, v = u / 0.04, v / 0.04
    return np.stack([np.ones_like(u), u, v, u * u, u * v, v * v], -1)


def frame(axis):
    side = np.cross([0.0, 1.0, 0.0], axis)
    side /= np.linalg.norm(side)
    return side, np.cross(axis, side), axis


def local(P, at_, F):
    d = P - at_
    return d @ F[0], d @ F[1], d @ F[2]


def ring_of(P, N, at_, F, r0=0.018, r1=0.042):
    """the curve (a second-degree surface) of what lies round a point, and how far off it everything stands"""
    u, v, w = local(P, at_, F)
    r = np.hypot(u, v)
    near = (r < r1) & (np.abs(w) < 0.06) & (N @ F[2] > 0.15)
    ring = near & (r > r0)
    if ring.sum() < 12:
        return None
    c = np.linalg.lstsq(bend(u[ring], v[ring]), w[ring], rcond=None)[0]
    return c, near, r, u, v, w, w - bend(u, v) @ c, float(np.std((w - bend(u, v) @ c)[ring]))


def tips(B, N):
    """the two points of the bare chest that no cloth shows (they stand out most from what lies round them)"""
    out = []
    for side in (1, -1):
        best = (0.0, -1)
        for i in np.where((B[:, 0] * side > 0.05) & (B[:, 0] * side < 0.15) & (B[:, 1] > 1.18) & (B[:, 1] < 1.38) & (B[:, 2] > MID + 0.02))[0]:
            q = ring_of(B, N, B[i], frame(N[i]), 0.014, 0.03)
            if q is not None and q[6][i] > best[0]:
                best = (q[6][i], i)
        out.append(best[1])
    return out


def soothed(P, N, at_, axis, plain):
    """a piece round one of those points: the bump is taken off (all of it on a plain piece; on scales or quilting only what they lie on)"""
    F = frame(axis)
    P2, N2 = P.copy(), N.copy()
    for _ in range(2):                               # (on a thick piece it stands a little further out: look for it, then once more)
        q = ring_of(P, N, at_, F)
        if q is None:
            return P2, N2, 0.0, 0.0
        c, near, r, u, v, w, off, rms = q
        inner = near & (r < 0.026)
        k = np.maximum(off, 0.0) * inner * np.exp(-0.5 * (r / 0.015) ** 2)
        if k.sum() > 1e-4:
            at_ = at_ + F[0] * (u * k).sum() / k.sum() + F[1] * (v * k).sum() / k.sum()
    c, near, r, u, v, w, off, rms = ring_of(P, N, at_, F)
    if plain:
        on = near & (r < 0.036)
        k = ease(0.036, 0.022, r[on])
        d = -off[on] * k
        m = np.stack([-(c[1] + 2 * c[3] * u[on] / 0.04 + c[4] * v[on] / 0.04) / 0.04, -(c[2] + c[4] * u[on] / 0.04 + 2 * c[5] * v[on] / 0.04) / 0.04, np.ones(on.sum())], 1)
        m /= np.linalg.norm(m, axis=1, keepdims=True)
        n = N[on] * (1 - k[:, None]) + (m @ np.stack(F)) * k[:, None]
    else:
        on = near & (r < 0.034)
        best = (1e9, 0.0, 0.01)
        for s in np.arange(0.006, 0.0141, 0.001):
            g = np.exp(-0.5 * (r[on] / s) ** 2)
            a = max(0.0, float((g @ off[on]) / (g @ g)))
            best = min(best, (float(((off[on] - a * g) ** 2).sum()), a, s))
        a, s = best[1], best[2]
        g = a * np.exp(-0.5 * (r[on] / s) ** 2)
        d = -g
        slope = (g / (s * s))[:, None] * (u[on][:, None] * F[0] + v[on][:, None] * F[1])
        n = N[on] - slope * (N[on] @ F[2])[:, None]
    P2[on] += d[:, None] * F[2]
    N2[on] = n / np.linalg.norm(n, axis=1, keepdims=True)
    return P2, N2, rms, float(np.abs(d).max())


def main(body, out, files):
    global MID
    j, blob = read(body)
    prim = j["meshes"][0]["primitives"][0]
    B, BN = dense(j, blob, prim["attributes"]["POSITION"]), dense(j, blob, prim["attributes"]["NORMAL"])
    tris = dense(j, blob, prim["indices"]).astype(int).reshape(-1, 3)
    names = j["meshes"][0]["extras"]["targetNames"]
    chest = (np.abs(B[:, 0]) < 0.12) & (B[:, 1] > 1.1) & (B[:, 1] < 1.4)
    MID = (B[chest, 2].min() + B[chest, 2].max()) / 2.0
    tip = tips(B, BN)
    shapes, bare = {"": front(B, tris)}, {"": (B, BN)}
    for n, t in zip(names, prim["targets"]):
        d = dense(j, blob, t["POSITION"])
        if np.abs(d[chest]).max() > 1e-4:
            shapes[n], bare[n] = front(B + d, tris), (B + d, BN + dense(j, blob, t["NORMAL"]))
    spots = {}
    for k, (b, n) in bare.items():                   # which way each of them faces: the mean of what lies round it
        spots[k] = []
        for i in tip:
            a = n[(np.linalg.norm(b - b[i], axis=1) < 0.03) & (b[:, 2] > MID)].sum(0)
            spots[k].append((b[i], a / np.linalg.norm(a)))
    print("they are at", [np.round(B[i], 3).tolist() for i in tip])
    for f in files:
        j, blob = read(f)
        new, told = {}, ""
        plain = os.path.basename(f).replace("_female.glb", "") not in PATTERN
        for mesh in j["meshes"]:
            keys = (mesh.get("extras") or {}).get("targetNames", [])
            for prim in mesh["primitives"]:
                A = prim["attributes"]
                P, N = dense(j, blob, A["POSITION"]), dense(j, blob, A["NORMAL"])
                on = (np.abs(P[:, 0]) < 0.11) & (P[:, 1] > 1.12) & (P[:, 1] < 1.42) & (P[:, 2] > MID + 0.03) & (N[:, 2] > 0.4)
                if on.sum() < 12:
                    continue
                gap = (P[on, 2] - at(shapes[""], P[on])) * N[on, 2]
                t = float(np.clip(np.median(gap), 0.012 if os.path.basename(f).startswith("hair") else 0.002, 0.03))     # (hair lies on the clothes)
                thick = t > 0.02                     # plate spans the hollows by itself
                D = {} if thick else {k: move_of(H, t) for k, H in shapes.items()}
                seen = []

                def lay(p, n, k):
                    if not thick:
                        p, n = laid(p, n, D[k])
                    for at_, axis in spots[k]:
                        p, n, rms, most = soothed(p, n, at_ + axis * t, axis, plain)
                        seen.append((rms * 1000, most * 1000))
                    return p, n

                P2, N2 = lay(P, N, "")
                new[A["POSITION"]], new[A["NORMAL"]] = P2, N2
                told += " %.1f mm thick, moved %.1f to %.1f mm; round the two: pattern %.2f %.2f, taken off %.1f %.1f" % (
                    t * 1000, (P2 - P)[:, 2].min() * 1000, (P2 - P)[:, 2].max() * 1000, seen[0][0], seen[1][0], seen[0][1], seen[1][1])
                for k, tg in zip(keys, prim.get("targets", [])):
                    if k not in shapes:
                        continue                     # (a shape of the face)
                    p, n = lay(P + dense(j, blob, tg["POSITION"]), N + dense(j, blob, tg["NORMAL"]), k)
                    new[tg["POSITION"]], new[tg["NORMAL"]] = p - P2, n - N2
        if new:
            save(j, blob, new, os.path.join(out, os.path.basename(f)))
        print("  ", os.path.basename(f), told or "nothing before the chest")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3:])
