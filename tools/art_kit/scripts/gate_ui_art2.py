"""Second gate handoff, 2D art: gate break tear sprites, clear card + Journal rows + rank pips, map markers."""
import sys; sys.path.insert(0, "/home/claude/scripts")
from gate_ui_art import *
RK = dict(RANKS); RK["red"] = "#c01010"
def tear_path(c, W, H, k, seed, open_=1.0):
    r = np.random.default_rng(seed); n = 22; L = []; R = []
    for i in range(n + 1):
        t = i / n; y = H * (0.06 + 0.88 * t); w = W * 0.5 * k * open_ * math.sin(math.pi * t) ** 0.7 * (0.55 + 0.45 * r.random()); cx = W / 2 + W * 0.05 * math.sin(t * 7 + seed) + W * 0.03 * r.normal()
        L.append((cx - w * (1.25 if i % 2 else 0.7), y)); R.append((cx + w * (0.7 if i % 2 else 1.25), y + H * 0.012))
    c.move_to(*L[0])
    for p in L[1:]: c.line_to(*p)
    for p in R[::-1]: c.line_to(*p)
    c.close_path()
def tear(rank, col, K=2):
    W, H = 256 * K, 512 * K
    s, c = surf(W, H); tear_path(c, W, H, 0.42, 5); c.set_source_rgba(*col, 1); c.fill(); rim = arr(s)                # coloured body
    s, c = surf(W, H); tear_path(c, W, H, 0.27, 5); c.set_source_rgba(0.015, 0.0, 0.03, 1); c.fill()                    # void core
    for i in range(14):                                                                                                # stars / motes inside the void
        r = np.random.default_rng(i); c.arc(W * (0.42 + 0.16 * r.random()), H * (0.2 + 0.6 * r.random()), K * (0.8 + 1.5 * r.random()), 0, 7); c.set_source_rgba(1, 1, 1, 0.7); c.fill()
    core = arr(s)
    hot = glow(rim, (1, 1, 1), 2 * K, 0.0); A = rim.astype(np.float32)
    A[..., :3] = np.minimum(255, A[..., :3] * 1.0 + 70 * (A[..., 3:4] / 255))                                           # hot edge
    o = core.astype(np.float32) + A * (1 - core[..., 3:4].astype(np.float32) / 255); o = np.clip(o, 0, 255).astype(np.uint8)
    o = glow(o, col, 7 * K, 1.4); o = glow(o, col, 22 * K, 0.6)
    s, c = surf(W, H); r = np.random.default_rng(3)                                                                    # leaking wisps
    for i in range(26):
        y = H * (0.12 + 0.76 * r.random()); sx = 1 if r.random() > 0.5 else -1; x0 = W / 2 + sx * W * 0.08; ln = W * (0.12 + 0.22 * r.random())
        c.move_to(x0, y); c.curve_to(x0 + sx * ln * 0.4, y - H * 0.01, x0 + sx * ln * 0.7, y - H * 0.03 * r.random(), x0 + sx * ln, y - H * (0.02 + 0.05 * r.random()))
        c.set_source_rgba(*col, 0.25 + 0.3 * r.random()); c.set_line_width(K * (0.8 + 1.6 * r.random())); c.stroke()
    w = arr(s); w = cv2.GaussianBlur(w, (0, 0), 1.2 * K); out = o.astype(np.float32) + w.astype(np.float32) * (1 - o[..., 3:4].astype(np.float32) / 255)
    save(np.clip(out, 0, 255).astype(np.uint8), f"{OUT}textures/gate/_tear/tear_{rank}.png", (256, 512)); return np.clip(out, 0, 255).astype(np.uint8)
def on_bg(o, size, v=18):
    bg = np.full(o.shape[:2] + (3,), v, np.float32); al = o[..., 3:4] / 255.0; return cv2.resize((o[..., :3] + bg * (1 - al)).clip(0, 255).astype(np.uint8), size, interpolation=cv2.INTER_AREA)
def rivet(c, x, y, r):
    g = cairo.RadialGradient(x - r * 0.3, y - r * 0.3, r * 0.1, x, y, r); g.add_color_stop_rgb(0, 0.42, 0.4, 0.38); g.add_color_stop_rgb(1, 0.07, 0.07, 0.07); c.arc(x, y, r, 0, 7); c.set_source(g); c.fill()
def card(rank, col, K=2):
    W, H = 560 * K, 320 * K; s, c = surf(W, H); m = 6 * K
    def rr(x, y, w, h, r):
        c.new_sub_path(); c.arc(x + w - r, y + r, r, -math.pi / 2, 0); c.arc(x + w - r, y + h - r, r, 0, math.pi / 2); c.arc(x + r, y + h - r, r, math.pi / 2, math.pi); c.arc(x + r, y + r, r, math.pi, 1.5 * math.pi); c.close_path()
    rr(m, m, W - 2 * m, H - 2 * m, 10 * K); g = cairo.LinearGradient(0, 0, 0, H); g.add_color_stop_rgb(0, 0.15, 0.145, 0.14); g.add_color_stop_rgb(1, 0.06, 0.06, 0.065); c.set_source(g); c.fill_preserve()
    c.set_source_rgb(0.01, 0.01, 0.01); c.set_line_width(3 * K); c.stroke()
    rr(m + 5 * K, m + 5 * K, W - 2 * m - 10 * K, H - 2 * m - 10 * K, 7 * K); c.set_source_rgba(*col, 0.8); c.set_line_width(1.6 * K); c.stroke()
    # inner worn parchment panel
    rr(m + 22 * K, m + 58 * K, W - 2 * m - 44 * K, H - 2 * m - 80 * K, 4 * K); g = cairo.LinearGradient(0, m + 58 * K, 0, H); g.add_color_stop_rgb(0, 0.30, 0.26, 0.19); g.add_color_stop_rgb(1, 0.2, 0.17, 0.125); c.set_source(g); c.fill_preserve()
    c.set_source_rgba(0, 0, 0, 0.7); c.set_line_width(2 * K); c.stroke()
    # header strip in the rank colour
    rr(m + 22 * K, m + 16 * K, W - 2 * m - 44 * K, 32 * K, 4 * K); g = cairo.LinearGradient(0, m + 16 * K, 0, m + 48 * K); g.add_color_stop_rgb(0, *[v * 0.55 for v in col]); g.add_color_stop_rgb(1, *[v * 0.22 for v in col]); c.set_source(g); c.fill_preserve()
    c.set_source_rgba(0, 0, 0, 0.8); c.set_line_width(1.5 * K); c.stroke()
    for x, y in ((m + 12 * K, m + 12 * K), (W - m - 12 * K, m + 12 * K), (m + 12 * K, H - m - 12 * K), (W - m - 12 * K, H - m - 12 * K)): rivet(c, x, y, 4.5 * K)
    o = grain(arr(s), 7); save(o, f"{OUT}ui/gate/gate_card_{rank}.png", (560, 320)); return o
def row(name, sel, K=2):
    W, H = 560 * K, 56 * K; s, c = surf(W, H); m = 3 * K
    c.rectangle(m, m, W - 2 * m, H - 2 * m); g = cairo.LinearGradient(0, 0, 0, H)
    a, b = ((0.36, 0.31, 0.22), (0.27, 0.23, 0.16)) if sel else ((0.13, 0.125, 0.12), (0.075, 0.075, 0.08)); g.add_color_stop_rgb(0, *a); g.add_color_stop_rgb(1, *b); c.set_source(g); c.fill_preserve()
    c.set_source_rgb(0.01, 0.01, 0.01); c.set_line_width(2 * K); c.stroke()
    c.rectangle(m + 4 * K, m + 4 * K, W - 2 * m - 8 * K, H - 2 * m - 8 * K); c.set_source_rgba(0.85, 0.75, 0.5, 0.55 if sel else 0.14); c.set_line_width(1 * K); c.stroke()
    c.move_to(56 * K, 10 * K); c.line_to(56 * K, H - 10 * K); c.set_source_rgba(0, 0, 0, 0.5); c.set_line_width(1.5 * K); c.stroke()        # divider after the rank pip
    o = grain(arr(s), 6); save(o, f"{OUT}ui/gate/{name}.png", (560, 56)); return o
def pip(rank, col, px=28, K=8):
    S = px * K; s, c = surf(S, S); x = y = S / 2; r = S * 0.42
    c.move_to(x, y - r); c.line_to(x + r, y); c.line_to(x, y + r); c.line_to(x - r, y); c.close_path()
    g = cairo.LinearGradient(0, y - r, 0, y + r); g.add_color_stop_rgb(0, *[min(1, v * 1.1 + 0.1) for v in col]); g.add_color_stop_rgb(1, *[v * 0.4 for v in col]); c.set_source(g); c.fill_preserve(); c.set_source_rgb(0.02, 0.02, 0.02); c.set_line_width(S * 0.05); c.stroke()
    if rank != "red":
        c.select_font_face("DejaVu Serif", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD); c.set_font_size(S * 0.44); e = c.text_extents(rank); c.move_to(x - e[2] / 2 - e[0], y + e[3] / 2); c.set_source_rgb(0.04, 0.03, 0.03); c.show_text(rank)
    o = arr(s); save(o, f"{OUT}ui/gate/rank_pip_{rank}.png", (px, px)); return o
def marker(rank, col, K=16):
    S = 24 * K; s, c = surf(S, S)
    def rip(k):
        pts = [(0.5, 0.04), (0.62, 0.3), (0.5 + 0.3 * k, 0.42), (0.6, 0.55), (0.5 + 0.22 * k, 0.72), (0.5, 0.96), (0.4, 0.7), (0.5 - 0.3 * k, 0.58), (0.4, 0.45), (0.5 - 0.22 * k, 0.28)]
        c.move_to(pts[0][0] * S, pts[0][1] * S)
        for p in pts[1:]: c.line_to(p[0] * S, p[1] * S)
        c.close_path()
    rip(1.0); c.set_source_rgb(*col); c.fill_preserve(); c.set_source_rgb(0.02, 0.01, 0.01); c.set_line_width(S * 0.085); c.set_line_join(cairo.LINE_JOIN_ROUND); c.stroke()
    rip(1.0); c.set_source_rgb(*col); c.fill(); rip(0.38); c.set_source_rgb(1, 0.97, 0.9); c.fill()
    o = arr(s)
    for px in (16, 24): save(o, f"{OUT}ui/map/gate_break{'' if rank == 'red' else '_' + rank}_{px}.png", (px, px))
    return o
tears = [on_bg(tear(r, hexc(h)), (256, 512), 10) for r, h in RK.items()]; cv2.imwrite("/home/claude/out/Gate_tear_sprites.png", np.concatenate(tears, 1))
cards = [on_bg(card(r, hexc(h)), (560, 320)) for r, h in RANKS.items()]
r1 = on_bg(row("gate_row", False), (560, 56)); r2 = on_bg(row("gate_row_selected", True), (560, 56))
pips = [pip(r, hexc(h)) for r, h in RK.items()]; mk = [marker(r, hexc(h)) for r, h in RK.items()]
sheet = np.full((320 * 2 + 56 * 2 + 150, 560 * 2, 3), 18, np.uint8); sheet[:320, :560] = cards[1]; sheet[:320, 560:] = cards[4]; sheet[320:640, :560] = cards[5]; sheet[320:640, 560:] = cards[0]
sheet[640:696, :560] = r1; sheet[640:696, 560:] = r2
for i, p in enumerate(pips): sheet[700:756, 20 + i * 70:76 + i * 70] = on_bg(p, (56, 56))
for i, p in enumerate(mk): sheet[700:748, 560 + i * 70:608 + i * 70] = on_bg(p, (48, 48)); sheet[764:788, 572 + i * 70:596 + i * 70] = on_bg(p, (24, 24)); sheet[800:816, 576 + i * 70:592 + i * 70] = on_bg(p, (16, 16))
cv2.imwrite("/home/claude/out/Gate_ui_card_rows_markers.png", sheet); print("ok2")
