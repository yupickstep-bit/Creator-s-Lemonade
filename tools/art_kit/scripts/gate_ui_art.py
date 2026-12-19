"""Elite modifier marks (64 + 256 px) and the GATE CLEARED banner (900x160, one per rank). Drawn with cairo."""
import cairocffi as cairo, math, numpy as np, cv2, os
OUT = "/home/claude/godot_pack/assets/"
rng = np.random.default_rng(7)
def surf(w, h): s = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h); return s, cairo.Context(s)
def arr(s): return np.ndarray((s.get_height(), s.get_width(), 4), np.uint8, s.get_data()).copy()       # BGRA premultiplied
def save(a, p, size=None):
    a = a.astype(np.float32); al = a[..., 3:4] / 255.0; a[..., :3] = np.where(al > 0, a[..., :3] / np.maximum(al, 1e-4), 0)
    a = np.clip(a, 0, 255).astype(np.uint8)
    if size: a = cv2.resize(a, size, interpolation=cv2.INTER_AREA)
    cv2.imwrite(p, a)
def grain(a, amt=10):
    n = cv2.GaussianBlur(rng.normal(0, 1, a.shape[:2]).astype(np.float32), (0, 0), 1.2) * amt
    b = cv2.GaussianBlur(rng.normal(0, 1, a.shape[:2]).astype(np.float32), (0, 0), 9) * amt * 2.5
    al = a[..., 3:4].astype(np.float32) / 255; a = a.astype(np.float32); a[..., :3] += (n + b)[..., None] * al; return np.clip(a, 0, 255).astype(np.uint8)
def glow(a, col, sigma, gain):
    al = a[..., 3].astype(np.float32) / 255; g = cv2.GaussianBlur(al, (0, 0), sigma) * gain
    o = np.zeros(a.shape, np.float32); g = np.clip(g, 0, 1)
    for i, c in enumerate(col[::-1]): o[..., i] = c * 255 * g
    o[..., 3] = g * 255
    A = a.astype(np.float32); ia = 1 - A[..., 3:4] / 255; return np.clip(A + o * ia, 0, 255).astype(np.uint8)       # premultiplied under-composite

# ---------------------------------------------------------------- elite marks
def plate(c, S, col):
    c.arc(S / 2, S / 2, S * 0.40, 0, 2 * math.pi); g = cairo.RadialGradient(S * 0.42, S * 0.36, S * 0.05, S / 2, S / 2, S * 0.42)
    g.add_color_stop_rgb(0, 0.17, 0.16, 0.16); g.add_color_stop_rgb(1, 0.05, 0.05, 0.06); c.set_source(g); c.fill_preserve()
    c.set_source_rgb(*[x * 0.55 for x in col]); c.set_line_width(S * 0.035); c.stroke()
    c.arc(S / 2, S / 2, S * 0.345, 0, 2 * math.pi); c.set_source_rgba(*col, 0.35); c.set_line_width(S * 0.008); c.stroke()
    for i in range(8):                                                # chisel notches on the rim
        a = i * math.pi / 4 + 0.39; c.move_to(S / 2 + S * 0.385 * math.cos(a), S / 2 + S * 0.385 * math.sin(a)); c.line_to(S / 2 + S * 0.415 * math.cos(a), S / 2 + S * 0.415 * math.sin(a))
    c.set_source_rgb(0.02, 0.02, 0.02); c.set_line_width(S * 0.012); c.stroke()
def fillg(c, S, col, dark=0.45):
    g = cairo.LinearGradient(0, S * 0.22, 0, S * 0.8); g.add_color_stop_rgb(0, *[min(1, x * 1.15 + 0.12) for x in col]); g.add_color_stop_rgb(1, *[x * dark for x in col]); c.set_source(g)
def armored(c, S, col):
    x, y = S / 2, S / 2
    def sh(k):
        c.move_to(x - S * 0.19 * k, y - S * 0.2 * k); c.line_to(x + S * 0.19 * k, y - S * 0.2 * k)
        c.curve_to(x + S * 0.2 * k, y + S * 0.04 * k, x + S * 0.12 * k, y + S * 0.18 * k, x, y + S * 0.25 * k); c.curve_to(x - S * 0.12 * k, y + S * 0.18 * k, x - S * 0.2 * k, y + S * 0.04 * k, x - S * 0.19 * k, y - S * 0.2 * k); c.close_path()
    sh(1); fillg(c, S, col); c.fill_preserve(); c.set_source_rgb(0.03, 0.03, 0.04); c.set_line_width(S * 0.02); c.stroke()
    sh(0.72); c.set_source_rgba(0, 0, 0, 0.35); c.set_line_width(S * 0.014); c.stroke()
    c.move_to(x, y - S * 0.2); c.line_to(x, y + S * 0.25); c.set_source_rgba(0, 0, 0, 0.3); c.stroke()
    for dx, dy in ((-0.13, -0.15), (0.13, -0.15), (0, 0.16)): c.arc(x + S * dx, y + S * dy, S * 0.017, 0, 7); c.set_source_rgb(0.9, 0.92, 0.95); c.fill()
def swift(c, S, col):
    for i in range(3):
        x0 = S * (0.25 + 0.15 * i); k = 1 - 0.12 * (2 - i)
        c.move_to(x0, S * (0.5 - 0.2 * k)); c.line_to(x0 + S * 0.17 * k, S * 0.5); c.line_to(x0, S * (0.5 + 0.2 * k)); c.line_to(x0 + S * 0.06, S * 0.5); c.close_path()
        c.set_source_rgba(*[min(1, v * (0.6 + 0.25 * i)) for v in col], 0.55 + 0.22 * i); c.fill_preserve(); c.set_source_rgb(0.03, 0.03, 0.03); c.set_line_width(S * 0.012); c.stroke()
def brutal(c, S, col):
    for i in range(3):                                               # three claw slashes
        x0 = S * (0.34 + 0.13 * i)
        c.move_to(x0 + S * 0.08, S * 0.24); c.curve_to(x0 + S * 0.1, S * 0.42, x0 + S * 0.0, S * 0.6, x0 - S * 0.1, S * 0.76)
        c.curve_to(x0 - S * 0.03, S * 0.58, x0 + S * 0.02, S * 0.42, x0 + S * 0.08, S * 0.24); c.close_path()
        fillg(c, S, col, 0.35); c.fill_preserve(); c.set_source_rgb(0.05, 0.0, 0.0); c.set_line_width(S * 0.012); c.stroke()
def regen(c, S, col):
    x, y = S / 2, S * 0.52; k = S * 0.21
    c.move_to(x, y + k); c.curve_to(x - k * 1.6, y - k * 0.1, x - k * 0.9, y - k * 1.25, x, y - k * 0.45); c.curve_to(x + k * 0.9, y - k * 1.25, x + k * 1.6, y - k * 0.1, x, y + k); c.close_path()
    fillg(c, S, col); c.fill_preserve(); c.set_source_rgb(0.02, 0.05, 0.02); c.set_line_width(S * 0.02); c.stroke()
    c.set_source_rgb(0.92, 1.0, 0.9); c.set_line_width(S * 0.05); c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.move_to(x, y - k * 0.42); c.line_to(x, y + k * 0.38); c.move_to(x - k * 0.4, y - k * 0.02); c.line_to(x + k * 0.4, y - k * 0.02); c.stroke()
def explosive(c, S, col):
    x, y = S / 2, S / 2; n = 9
    for i in range(2 * n):
        a = i * math.pi / n - 1.2; r = S * (0.29 if i % 2 == 0 else 0.13) * (1 + 0.12 * math.sin(i * 2.3))
        (c.move_to if i == 0 else c.line_to)(x + r * math.cos(a), y + r * math.sin(a))
    c.close_path(); g = cairo.RadialGradient(x, y, S * 0.02, x, y, S * 0.3); g.add_color_stop_rgb(0, 1, 0.95, 0.7); g.add_color_stop_rgb(0.5, *col); g.add_color_stop_rgb(1, col[0] * 0.5, col[1] * 0.25, 0)
    c.set_source(g); c.fill_preserve(); c.set_source_rgb(0.08, 0.02, 0); c.set_line_width(S * 0.014); c.stroke()
    c.arc(x, y, S * 0.07, 0, 7); c.set_source_rgb(0.06, 0.04, 0.04); c.fill()
MARKS = {"armored": (armored, (0.62, 0.72, 0.85)), "swift": (swift, (0.95, 0.9, 0.4)), "brutal": (brutal, (0.92, 0.16, 0.12)),
         "regenerating": (regen, (0.3, 0.85, 0.35)), "explosive": (explosive, (1.0, 0.5, 0.1))}
def marks():
    S = 512; tiles = []
    for name, (fn, col) in MARKS.items():
        s, c = surf(S, S); plate(c, S, col); a0 = arr(s)
        s2, c2 = surf(S, S); fn(c2, S, col); sym = arr(s2)
        symg = glow(sym, col, S * 0.03, 1.3)                         # glow under the symbol, over the plate
        A = a0.astype(np.float32); B = symg.astype(np.float32); o = B + A * (1 - B[..., 3:4] / 255)
        o = grain(np.clip(o, 0, 255).astype(np.uint8), 7); o = glow(o, col, S * 0.035, 0.9)                      # outer aura
        for px, suf in ((64, ""), (256, "_256")): save(o, f"{OUT}icons/elite/{name}{suf}.png", (px, px))
        tiles.append(o)
    sheet = np.concatenate(tiles, 1); bg = np.full(sheet.shape[:2] + (3,), 22, np.float32); al = sheet[..., 3:4] / 255.0
    cv2.imwrite("/home/claude/out/Elite_marks.png", cv2.resize((sheet[..., :3] + bg * (1 - al)).clip(0, 255).astype(np.uint8), (1280, 256), interpolation=cv2.INTER_AREA))

# ---------------------------------------------------------------- GATE CLEARED banner
RANKS = {"E": "#9a9aa4", "D": "#3fbf5a", "C": "#3a7bff", "B": "#a24cff", "A": "#ffc23a", "S": "#ff3030"}
hexc = lambda h: tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))
def banner(rank, col, K=2):
    W, H = 900 * K, 160 * K; s, c = surf(W, H); my = H / 2
    def body(inset):                                                 # iron bar with pointed, notched ends
        x0, x1 = W * 0.06 + inset, W * 0.94 - inset; y0, y1 = H * 0.24 + inset, H * 0.76 - inset; t = H * 0.2
        c.move_to(x0 + t, y0); c.line_to(x1 - t, y0); c.line_to(x1, my); c.line_to(x1 - t, y1); c.line_to(x0 + t, y1); c.line_to(x0, my); c.close_path()
    body(0); g = cairo.LinearGradient(0, H * 0.24, 0, H * 0.76); g.add_color_stop_rgb(0, 0.16, 0.15, 0.15); g.add_color_stop_rgb(0.5, 0.07, 0.07, 0.08); g.add_color_stop_rgb(1, 0.03, 0.03, 0.035)
    c.set_source(g); c.fill_preserve(); c.set_source_rgb(0.01, 0.01, 0.01); c.set_line_width(3 * K); c.stroke()
    body(5 * K); c.set_source_rgba(*col, 0.75); c.set_line_width(1.6 * K); c.stroke()
    body(9 * K); c.set_source_rgba(*col, 0.22); c.set_line_width(1.0 * K); c.stroke()
    for sx in (-1, 1):                                               # rank diamonds at the ends + flourish lines
        cx = W / 2 + sx * W * 0.385; r = H * 0.2
        c.move_to(cx, my - r); c.line_to(cx + r, my); c.line_to(cx, my + r); c.line_to(cx - r, my); c.close_path()
        g = cairo.LinearGradient(0, my - r, 0, my + r); g.add_color_stop_rgb(0, *[min(1, v * 1.1 + 0.1) for v in col]); g.add_color_stop_rgb(1, *[v * 0.4 for v in col]); c.set_source(g); c.fill_preserve()
        c.set_source_rgb(0.02, 0.02, 0.02); c.set_line_width(2.5 * K); c.stroke()
        c.select_font_face("DejaVu Serif", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD); c.set_font_size(H * 0.21)
        e = c.text_extents(rank); c.move_to(cx - e[2] / 2 - e[0], my + e[3] / 2); c.set_source_rgb(0.04, 0.03, 0.03); c.show_text(rank)
        x_in = cx - sx * r * 1.35; x_tx = W / 2 + sx * W * 0.275
        for dy in (-1, 1): c.move_to(x_in, my + dy * H * 0.03); c.line_to(x_tx, my + dy * H * 0.03)
        c.set_source_rgba(*col, 0.5); c.set_line_width(1.2 * K); c.stroke()
    # title: letter-spaced serif capitals, pale metal with a rank-coloured glow
    c.select_font_face("DejaVu Serif", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD); c.set_font_size(H * 0.30); txt = "GATE CLEARED"; sp = H * 0.045
    wd = sum(c.text_extents(ch)[4] + sp for ch in txt) - sp; x = W / 2 - wd / 2; base = my + H * 0.105
    s2, c2 = surf(W, H); c2.select_font_face("DejaVu Serif", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD); c2.set_font_size(H * 0.30)
    for ch in txt:
        c2.move_to(x, base); c2.text_path(ch); x += c2.text_extents(ch)[4] + sp
    g = cairo.LinearGradient(0, my - H * 0.12, 0, my + H * 0.12); g.add_color_stop_rgb(0, 0.97, 0.95, 0.9); g.add_color_stop_rgb(0.55, 0.8, 0.77, 0.7); g.add_color_stop_rgb(1, *[0.45 + 0.4 * v for v in col])
    c2.set_source(g); c2.fill_preserve(); c2.set_source_rgba(0, 0, 0, 0.8); c2.set_line_width(1.0 * K); c2.stroke()
    plate_ = grain(arr(s), 6); t = glow(arr(s2), col, 5 * K, 1.5)
    A = plate_.astype(np.float32); B = t.astype(np.float32); o = np.clip(B + A * (1 - B[..., 3:4] / 255), 0, 255).astype(np.uint8)
    o = glow(o, col, 9 * K, 0.85)
    save(o, f"{OUT}ui/gate/gate_cleared_{rank}.png", (900, 160)); return o
def banners():
    rows = []
    for r, h in RANKS.items():
        o = banner(r, hexc(h)); bg = np.full(o.shape[:2] + (3,), 18, np.float32); al = o[..., 3:4] / 255.0
        rows.append(cv2.resize((o[..., :3] + bg * (1 - al)).clip(0, 255).astype(np.uint8), (900, 160), interpolation=cv2.INTER_AREA))
    cv2.imwrite("/home/claude/out/Gate_cleared_banners.png", np.concatenate(rows, 0))
if __name__ == "__main__": marks(); banners(); print("ok")
