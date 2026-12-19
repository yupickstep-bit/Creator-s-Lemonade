"""The 10 item texture sets that weapon_parts.json asks for: assets/textures/items/<set>/{high,medium,low} + set.json.
Seamless, made at 2048 (N set below)."""
import sys, numpy as np, cv2
sys.path.insert(0, "/home/claude/scripts")
import gate_tex as G
from gate_tex import pnoise, voronoi, norm_from_h, ao_from_h, pal, lerp, vblur, wrapblur
from godot_tex import write_set
N = 2048
G.N = N
y, x = np.mgrid[0:N, 0:N].astype(np.float32) / N

def nrm(h, s): return norm_from_h(h, s * N / 1024)
def u(a): return np.clip(a, 0, 1)

def blackened_steel():
    lines = wrapblur(pnoise(N, 400, 11, 1) * 0.5, 0.6) * 0.0 + np.sin((x * 1.0 + pnoise(N, 3, 12, 2) * 0.02) * 2 * np.pi * 300) * 0.5   # fine grinding lines along x
    f = pnoise(N, 6, 13, 4); pits = (pnoise(N, 120, 14, 2) > 0.55).astype(np.float32)
    h = 0.5 + 0.02 * lines + 0.05 * f - 0.08 * pits
    col = lerp(pal([0.035, 0.036, 0.04]), pal([0.07, 0.072, 0.08]), u(0.5 + 0.6 * f))
    rough = u(0.42 + 0.12 * f + 0.05 * lines + 0.2 * pits)
    write_set("items/blackened_steel", col, nrm(h, 3), rough, ao_from_h(h), metal=np.full((N, N), 0.95, np.float32), uv_metres=0.4,
              notes="Heat-blackened steel, satin with fine grinding lines along X (along the blade). Grey enough to tint.")

def runed_steel():
    lines = np.sin((x + pnoise(N, 3, 22, 2) * 0.02) * 2 * np.pi * 360) * 0.5
    f = pnoise(N, 5, 23, 4); blue = u(pnoise(N, 2, 24, 3) * 0.8 + 0.4)
    col = lerp(pal([0.06, 0.065, 0.075]), pal([0.05, 0.07, 0.11]), blue) * (0.85 + 0.3 * (0.5 + 0.5 * f))[..., None]
    h = 0.5 + 0.015 * lines + 0.04 * f
    write_set("items/runed_steel", col, nrm(h, 3), u(0.32 + 0.1 * f + 0.04 * lines), ao_from_h(h), metal=np.full((N, N), 1.0, np.float32), uv_metres=0.4,
              notes="Blackened, faintly blued steel with fine grinding lines; pairs with rune_emission.")

def rune_emission():
    """angular rune strokes on black, tiled in a band (rows of glyphs)"""
    rng = np.random.default_rng(31); img = np.zeros((N, N), np.uint8)
    rows, cols = 8, 16; cw, ch = N // cols, N // rows
    for r in range(rows):
        for c in range(cols):
            x0, y0 = c * cw + cw // 6, r * ch + ch // 6; w_, h_ = cw * 2 // 3, ch * 2 // 3
            pts = [(x0 + rng.integers(0, 3) * w_ // 2, y0 + rng.integers(0, 3) * h_ // 2) for _ in range(rng.integers(3, 6))]
            cv2.line(img, (x0 + w_ // 2, y0), (x0 + w_ // 2, y0 + h_), 255, max(3, cw // 22), cv2.LINE_AA)   # stave
            for a, b in zip(pts[:-1], pts[1:]): cv2.line(img, a, b, 255, max(3, cw // 22), cv2.LINE_AA)
    glow = img.astype(np.float32) / 255; soft = u(cv2.GaussianBlur(glow, (0, 0), N / 400) * 1.6)
    em = np.dstack([u(glow + soft * 0.6)] * 3)
    h = 0.5 - 0.3 * glow
    write_set("items/rune_emission", np.full((N, N, 3), 0.02, np.float32), nrm(h, 4), np.full((N, N), 0.5, np.float32), ao_from_h(h), emission=em,
              uv_metres=0.25, notes="Emission-only rune strokes (white on black). Tinted per element in rune_glow.gdshader.", emission_energy=2.0)

def obsidian():
    vo, ed, cid = voronoi(N, 14, 41, jitter=0.9)
    per = (np.sin(cid * 12.9898) * 43758.5) % 1
    ripple = np.sin(vo * 90 + per * 6) * 0.5 * np.exp(-vo * 4)      # conchoidal ripples from each flake centre
    h = 0.5 + 0.25 * vo + 0.04 * ripple - 0.15 * u(1 - ed * 40)
    f = pnoise(N, 4, 42, 3)
    col = lerp(pal([0.012, 0.01, 0.012]), pal([0.04, 0.025, 0.03]), u(0.5 + 0.7 * f))
    col = col + pal([0.06, 0.005, 0.0]) * u(1 - ed * 30)[..., None] * 0.6    # ember tint at flake ridges
    write_set("items/obsidian", col, nrm(h, 5), u(0.06 + 0.05 * u(1 - ed * 20) + 0.03 * f), ao_from_h(h), uv_metres=0.3,
              notes="Black volcanic glass with conchoidal flake scars, very glossy, faint red at ridges.")

def ash_wood():
    warp = pnoise(N, 3, 51, 3) * 0.03
    grain = np.sin((x + warp) * 2 * np.pi * 90 + pnoise(N, 8, 52, 2) * 2) * 0.5 + 0.5
    fine = pnoise(N, 200, 53, 2)
    held = u(0.5 + pnoise(N, 2, 54, 2) * 0.8)
    col = lerp(pal([0.36, 0.25, 0.15]), pal([0.24, 0.15, 0.08]), grain ** 2)
    col = col * (0.9 + 0.1 * fine[..., None]); col = lerp(col, pal([0.12, 0.08, 0.05]), held * 0.35)
    h = 0.5 + 0.08 * grain + 0.02 * fine
    write_set("items/ash_wood", col, nrm(h, 3), u(0.62 - 0.15 * held + 0.05 * fine), ao_from_h(h), uv_metres=0.5,
              notes="Straight-grained ash haft wood (grain along X), oiled, darker where held.")

def wrap(rows, rough0, base, dark, seed, fibre=0.3):
    t = (y * rows) % 1; s = np.sin(t * np.pi)
    fib = pnoise(N, 300, seed, 2) * fibre
    h = 0.3 + 0.6 * s + 0.08 * fib
    col = lerp(pal(dark), pal(base), u(s ** 0.6 + 0.2 * fib))
    return col, h, u(rough0 + 0.05 * fib)

def sinew():
    col, h, r = wrap(26, 0.7, [0.48, 0.36, 0.18], [0.16, 0.1, 0.04], 61, 0.6)
    lump = pnoise(N, 12, 62, 3); col = col * (0.85 + 0.25 * (0.5 + 0.5 * lump))[..., None]; h = h + 0.06 * lump
    write_set("items/sinew", col, nrm(h, 5), r, ao_from_h(h), uv_metres=0.1, notes="Dried yellow-brown sinew lashing, fibrous; wraps along Y.")

def waxed_cord():
    col, h, r = wrap(48, 0.45, [0.42, 0.36, 0.28], [0.12, 0.1, 0.07], 71, 0.2)
    twist = np.sin((x * 120 + y * 48 * 6) * 2 * np.pi) * 0.5 + 0.5; h = h + 0.08 * twist; col = col * (0.9 + 0.15 * twist[..., None])
    write_set("items/waxed_cord", col, nrm(h, 5), r, ao_from_h(h), uv_metres=0.1, notes="Waxed linen cord wound in tight rows (rows along Y). Grey-beige: tint for dyed cord.")

def wire_steel():
    t = (y * 64) % 1; s = np.sin(t * np.pi)
    twist = np.sin((x * 200 + y * 64 * 3) * 2 * np.pi) * 0.5 + 0.5
    h = 0.3 + 0.5 * s + 0.15 * twist * s
    col = lerp(pal([0.05, 0.05, 0.055]), pal([0.5, 0.5, 0.52]), u(s * (0.6 + 0.4 * twist)))
    write_set("items/wire_steel", col, nrm(h, 5), u(0.3 + 0.2 * (1 - s)), ao_from_h(h), metal=np.full((N, N), 1.0, np.float32), uv_metres=0.08,
              notes="Twisted steel wire wrap (rows along Y).")

def antler():
    gro = np.sin((x + pnoise(N, 4, 81, 3) * 0.05) * 2 * np.pi * 40) * 0.5 + 0.5
    bur = u(pnoise(N, 30, 82, 3) * 2 - 0.4); f = pnoise(N, 3, 83, 3)
    h = 0.5 + 0.08 * gro + 0.2 * bur
    col = lerp(pal([0.55, 0.47, 0.35]), pal([0.24, 0.17, 0.1]), u(0.4 * (1 - gro) + 0.5 * bur + 0.3 * f))
    write_set("items/antler", col, nrm(h, 5), u(0.55 - 0.15 * gro), ao_from_h(h), uv_metres=0.15, notes="Antler: long grooves along X with burrs, cream to brown.")

def garnet_glass():
    vo, ed, cid = voronoi(N, 6, 91, jitter=0.6)
    facet = (np.sin(cid * 7.13) * 43758.5) % 1
    col = pal([0.25, 0.01, 0.02]) * (0.5 + 0.9 * facet)[..., None]
    h = 0.5 + 0.3 * vo
    em = np.dstack([u(facet * 0.15), facet * 0.0, facet * 0.0])
    write_set("items/garnet_glass", col, nrm(h, 2), np.full((N, N), 0.05, np.float32), np.ones((N, N), np.float32), emission=em, uv_metres=0.05,
              notes="Deep red faceted gem/glass for cabochons and pommel gems; tiny emission (raise at rarity 5+).", emission_energy=0.5)

if __name__ == "__main__" and len(sys.argv) == 1:
    for fn in (blackened_steel, runed_steel, rune_emission, obsidian, ash_wood, sinew, waxed_cord, wire_steel, antler, garnet_glass):
        print(fn.__name__, flush=True); fn()

def forged_iron():
    """hand-forged iron for weapon parts: small shallow hammer facets, light pitting, faint grinding; no big dents"""
    vo, ed, cid = voronoi(N, 60, 101, jitter=0.9)
    per = (np.sin(cid * 12.9898) * 43758.5) % 1
    facet = 0.5 + 0.06 * vo + 0.02 * per
    grind = np.sin((x + pnoise(N, 4, 102, 2) * 0.01) * 2 * np.pi * 220) * 0.5
    f = pnoise(N, 5, 103, 4); pits = u(pnoise(N, 150, 104, 2) * 3 - 1.6)
    h = facet + 0.006 * grind - 0.05 * pits
    col = lerp(pal([0.2, 0.205, 0.215]), pal([0.12, 0.122, 0.13]), u(0.5 + 0.7 * f)) * (0.95 + 0.1 * per)[..., None]
    col = lerp(col, pal([0.18, 0.09, 0.04]), pits * 0.5)
    write_set("items/forged_iron", col, nrm(h, 2.2), u(0.42 + 0.12 * f + 0.25 * pits), ao_from_h(h), metal=np.full((N, N), 0.95, np.float32), uv_metres=0.35,
              notes="Hand-forged iron for weapon parts: fine hammer facets, light pitting and grinding; much finer than world/iron.")
if __name__ == "__main__" and len(sys.argv) > 1 and sys.argv[1] == "forged": forged_iron()
