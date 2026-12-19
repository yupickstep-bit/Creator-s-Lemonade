"""Seamless 1024 textures for the kingdom building kits (Varrowmark and Saelith), plus burned variants.
-> godot_pack/assets/textures/yorn/kit/<name>/{albedo,normal,roughness,ao,potato_512}.png"""
import sys, os, numpy as np
sys.path.insert(0, "/home/claude/scripts")
import gate_tex as G
from gate_tex import pnoise, voronoi, blocks, stone, lerp, pal, save, wrapblur, vblur, N
OUT = "/home/claude/godot_pack/assets/textures/yorn/kit"

def char(col, h, rough, seed):
    """burned: soot gradients, blackened patches, ember-brown edges"""
    s = np.clip(pnoise(N, 3, seed, 4) * 1.6 + 0.3, 0, 1); col = lerp(col, pal([0.03, 0.025, 0.02]), s * 0.85)
    edge = np.clip(1 - np.abs(pnoise(N, 3, seed, 4) * 1.6 + 0.3 - 0.5) * 6, 0, 1); col = lerp(col, pal([0.18, 0.08, 0.03]), edge * 0.5)
    return col, h - 0.05 * s, np.clip(rough + 0.15 * s, 0, 1)

def mk(name, fn):
    for burned in (False, True):
        col, h, r, ns = fn()
        if burned: col, h, r = char(col, h, r, hash(name) % 1000)
        save(f"{OUT}", name + ("_burned" if burned else ""), col, h, r, nstr=ns);

def basalt():
    H, ID, E = blocks(N, 5, (3, 4), 801, mortar=0.004, bevel=0.012, jitter=0.3)
    col, mort, st = stone(H, ID, E, 801, (0.12, 0.115, 0.12), (0.07, 0.068, 0.072), (0.03, 0.03, 0.03), stain=(0.05, 0.045, 0.04), wear=(0.22, 0.21, 0.21))
    f = pnoise(N, 70, 802, 3); h = H + 0.06 * f * H
    vo = voronoi(N, 60, 803)[0]; pits = np.clip(1 - vo / 0.15, 0, 1) * (pnoise(N, 8, 804, 2) > 0.2); h -= 0.08 * pits      # vesicles
    return col, h, np.clip(0.8 + 0.1 * f, 0, 1), 9
def basalt_floor():
    H, ID, E = blocks(N, 4, (2, 3), 811, mortar=0.006, bevel=0.01, jitter=0.4)
    col, mort, st = stone(H, ID, E, 811, (0.13, 0.125, 0.13), (0.08, 0.078, 0.082), (0.04, 0.035, 0.03), wear=(0.25, 0.24, 0.23))
    return col, H, np.clip(0.75 + 0.1 * pnoise(N, 60, 812, 2), 0, 1), 7
def forged_iron():
    f = pnoise(N, 30, 821, 4); g = pnoise(N, 4, 822, 3); h = 0.5 + 0.12 * f
    y, x = np.mgrid[0:N, 0:N] / N; plates = ((np.abs(((y * 4) % 1) - 0.5) > 0.47) | (np.abs(((x * 2) % 1) - 0.5) > 0.47)).astype(np.float32)
    rivet = np.clip(1 - voronoi(N, 16, 823, jitter=0.0)[0] / 0.12, 0, 1) * (np.abs(((y * 4) % 1) - 0.5) > 0.4)
    h = h - 0.25 * plates + 0.4 * rivet; col = lerp(pal([0.13, 0.13, 0.14]), pal([0.08, 0.075, 0.07]), np.clip(0.5 + 0.5 * g, 0, 1))
    rust = np.clip(pnoise(N, 8, 824, 3) * 1.8 - 0.3, 0, 1); col = lerp(col, pal([0.3, 0.13, 0.05]), rust * 0.6)
    return col, h, np.clip(0.4 + 0.3 * rust + 0.1 * f, 0, 1), 8
def timber(dark):
    y, x = np.mgrid[0:N, 0:N] / N; planks = np.floor(x * 6); off = (np.sin(planks * 12.9) * 43758.5) % 1
    grain = pnoise(N, 6, 831, 3) * 0.3 + np.sin((x * 6 % 1) * 30 + pnoise(N, 3, 832, 3) * 6) * 0.2
    gap = np.clip(np.abs((x * 6 % 1) - 0.5) * 2 - 0.94, 0, 1) * 16; h = 0.6 + 0.15 * grain - 0.5 * gap
    base = pal([0.16, 0.11, 0.07]) if dark else pal([0.42, 0.34, 0.24]); col = base * (0.8 + 0.4 * off[..., None]) * (0.85 + 0.3 * grain[..., None])
    return col, h, np.clip(0.8 + 0.1 * grain, 0, 1), 6
def slate_roof():
    H, ID, E = blocks(N, 12, 7, 841, mortar=0.003, bevel=0.004, jitter=0.15)
    y = np.mgrid[0:N, 0:N][0] / N; overlap = (y * 12) % 1
    col, mort, st = stone(H, ID, E, 841, (0.1, 0.1, 0.11), (0.06, 0.06, 0.07), (0.02, 0.02, 0.02), wear=(0.2, 0.2, 0.22))
    return col, H * (0.5 + 0.5 * overlap), np.full((N, N), 0.6, np.float32), 8
def riverstone():
    vo, ed, cid = voronoi(N, 10, 851, jitter=0.9); per = (np.sin(cid * 12.9) * 43758.5) % 1
    H = np.clip(ed * 6, 0, 1) ** 0.5 * (0.8 + 0.2 * per); E = ed * 0.08
    ID = cid
    col, mort, st = stone(H, ID, E, 851, (0.74, 0.72, 0.66), (0.58, 0.56, 0.52), (0.4, 0.38, 0.33), stain=(0.45, 0.42, 0.36), wear=(0.85, 0.83, 0.78))
    return col, H + 0.04 * pnoise(N, 60, 852, 2), np.clip(0.7 + 0.1 * pnoise(N, 30, 853, 2), 0, 1), 8
def plaster():
    f = pnoise(N, 12, 861, 4); g = pnoise(N, 3, 862, 3); h = 0.5 + 0.08 * f
    col = lerp(pal([0.82, 0.8, 0.74]), pal([0.66, 0.63, 0.56]), np.clip(0.5 + 0.6 * g, 0, 1))
    crack = np.clip(1 - voronoi(N, 6, 863)[1] / 0.015, 0, 1) * (pnoise(N, 4, 864, 2) > 0.3); h -= 0.2 * crack; col *= (1 - 0.5 * crack)[..., None]
    drip = np.clip(vblur((pnoise(N, 20, 865, 2) > 0.5).astype(np.float32), 50) * 2, 0, 1); col = lerp(col, pal([0.45, 0.42, 0.36]), drip * 0.4)
    return col, h, np.clip(0.85 + 0.05 * f, 0, 1), 5
def reed_thatch():
    y, x = np.mgrid[0:N, 0:N] / N
    strands = vblur(np.clip(pnoise(N, 120, 871, 2) * 0.5 + 0.5, 0, 1), 30); layers = (y * 8) % 1
    h = 0.4 + 0.4 * strands + 0.3 * layers; col = lerp(pal([0.55, 0.47, 0.3]), pal([0.32, 0.27, 0.17]), np.clip(1 - layers + 0.4 * pnoise(N, 4, 872, 3), 0, 1))
    col *= (0.75 + 0.5 * strands[..., None])
    return col, h, np.full((N, N), 0.9, np.float32), 9
def pale_dome():
    y, x = np.mgrid[0:N, 0:N] / N; seams = (np.abs((x * 8 % 1) - 0.5) > 0.48).astype(np.float32)
    f = pnoise(N, 10, 881, 3); col = lerp(pal([0.5, 0.62, 0.58]), pal([0.36, 0.48, 0.45]), np.clip(0.5 + 0.6 * f, 0, 1))      # weathered copper-green
    col = lerp(col, pal([0.62, 0.4, 0.22]), np.clip(pnoise(N, 6, 882, 2) - 0.4, 0, 1))
    return col, 0.5 + 0.3 * seams + 0.05 * f, np.clip(0.45 + 0.2 * f, 0, 1), 6
def cloth(rgb):
    w = pnoise(N, 300, 891, 2); f = pnoise(N, 4, 892, 3); col = pal(rgb) * (0.75 + 0.2 * w[..., None]) * (0.8 + 0.25 * f[..., None])
    return col, 0.5 + 0.1 * w + 0.2 * f, np.full((N, N), 0.9, np.float32), 4

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for n, fn in (("varrow_basalt", basalt), ("varrow_basalt_floor", basalt_floor), ("varrow_iron", forged_iron), ("varrow_timber", lambda: timber(True)),
                  ("varrow_slate", slate_roof), ("varrow_cloth", lambda: cloth([0.45, 0.04, 0.03])), ("saelith_riverstone", riverstone), ("saelith_plaster", plaster),
                  ("saelith_thatch", reed_thatch), ("saelith_timber", lambda: timber(False)), ("saelith_dome", pale_dome), ("saelith_cloth", lambda: cloth([0.12, 0.25, 0.55]))):
        print(n, flush=True); mk(n, fn)
