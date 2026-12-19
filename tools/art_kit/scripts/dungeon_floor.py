"""Dark-fantasy pass over a scanned flagstone set. Every filter wraps at the
edges so the result still tiles. Outputs 8-bit maps for a game engine."""
import sys, os
import numpy as np, cv2

SRC, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
W = cv2.BORDER_WRAP
rng = np.random.default_rng(7)

def load(name, color=False):
    i = cv2.imread(os.path.join(SRC, name), cv2.IMREAD_UNCHANGED).astype(np.float32) / 65535.0
    return i[..., ::-1].copy() if color else i  # BGR -> RGB

def _wblur(x, s):  # pad by wrapping, blur, crop: keeps the tile seamless
    p = int(s * 3) + 1
    big = cv2.copyMakeBorder(x, p, p, p, p, W)
    return cv2.GaussianBlur(big, (0, 0), s)[p:-p, p:-p]

def blur(x, s):  # wide radii at quarter size
    if s > 8:
        h, w = x.shape[:2]
        sm = cv2.resize(x, (w // 4, h // 4), interpolation=cv2.INTER_AREA)
        sm = _wblur(sm, s / 4)
        sm = cv2.copyMakeBorder(sm, 2, 2, 2, 2, W)  # wrap before upscaling too
        up = cv2.resize(sm, (w + 16, h + 16), interpolation=cv2.INTER_CUBIC)
        return up[8:-8, 8:-8]
    return _wblur(x, s)

def tnoise(n, scale, octaves=4):  # periodic fBm via FFT-filtered white noise
    out, amp, tot = np.zeros((n, n), np.float32), 1.0, 0.0
    fy = np.fft.fftfreq(n)[:, None]; fx = np.fft.fftfreq(n)[None, :]
    f = np.sqrt(fx * fx + fy * fy)
    for o in range(octaves):
        c = scale * 2 ** o
        spec = np.fft.fft2(rng.standard_normal((n, n)))
        layer = np.real(np.fft.ifft2(spec * np.exp(-(f * n / c) ** 2))).astype(np.float32)
        layer /= layer.std() + 1e-8
        out += amp * layer; tot += amp; amp *= 0.5
    out /= tot
    return (out - out.min()) / (out.max() - out.min())

def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1); return t * t * (3 - 2 * t)

col = load("Diffuse.png", True)       # sRGB-encoded albedo
nrm = load("nor_gl.png", True)
rough = load("Rough.png"); ao = load("AO.png"); h = load("Displacement.png")
N = col.shape[0]

# --- masks -------------------------------------------------------------
hn = (h - h.min()) / (h.max() - h.min())
local = hn - blur(hn, 24)                       # >0 raised, <0 recessed
crev = smooth(-0.02, -0.12, local) * smooth(0.9, 0.5, ao)
lo, mid_h = np.percentile(hn, 12), np.percentile(hn, 30)
crev = np.maximum(crev, smooth(mid_h, lo, hn))
crev = blur(crev, 2)
tops = smooth(0.03, 0.12, local)                # worn high points
big = tnoise(N, 3, 3); mid = tnoise(N, 10, 4); fine = tnoise(N, 60, 2)
damp = smooth(0.48, 0.72, big * 0.7 + mid * 0.3) * (0.5 + 0.5 * smooth(0.7, 0.3, hn))
moss = crev * smooth(0.42, 0.62, mid * 0.6 + big * 0.4) * (0.6 + 0.4 * fine)

# --- albedo ------------------------------------------------------------
lin = col ** 2.2
lum = (lin @ np.array([0.2126, 0.7152, 0.0722], np.float32))[..., None]
lin = lum + (lin - lum) * 0.65                  # desaturate
lin *= np.array([0.92, 0.95, 1.0], np.float32)   # cold dungeon cast
lin = 0.62 * lin ** 1.12 / (np.percentile(lin, 50) ** 0.12)
grime_c = np.array([0.018, 0.015, 0.012], np.float32)
lin = lin * (1 - 0.7 * crev[..., None]) + grime_c * 0.7 * crev[..., None]
lin *= (1 - 0.35 * damp)[..., None]
moss_c = np.array([0.035, 0.045, 0.018], np.float32) * (0.7 + 0.6 * fine)[..., None]
lin = lin * (1 - moss[..., None]) + moss_c * moss[..., None]
lin *= (1 + 0.18 * tops)[..., None]             # foot-polished tops
lin *= (0.9 + 0.2 * mid)[..., None]             # break up repetition
albedo = np.clip(lin, 0, 1) ** (1 / 2.2)

# --- roughness / ao / height --------------------------------------------
r = rough.copy()
r = r * (1 - 0.45 * damp) + 0.0                 # damp = glossier
r = r * (1 - 0.25 * tops)
r = np.maximum(r, crev * 0.92)                  # dry grime is matte
r = r * (1 - moss) + 0.95 * moss
r = np.clip(r, 0.08, 1)
ao2 = np.clip(ao * (1 - 0.25 * crev), 0, 1)
h2 = np.clip(hn + 0.04 * moss, 0, 1)

# --- write --------------------------------------------------------------
u8 = lambda x: np.clip(x * 255 + 0.5, 0, 255).astype(np.uint8)
cv2.imwrite(f"{OUT}/T_DungeonFloor_BaseColor.png", u8(albedo)[..., ::-1])
cv2.imwrite(f"{OUT}/T_DungeonFloor_Normal.png", u8(nrm)[..., ::-1])
orm = np.dstack([ao2, r, np.zeros_like(r)])      # R=AO G=Rough B=Metal (glTF)
cv2.imwrite(f"{OUT}/T_DungeonFloor_ORM.png", u8(orm)[..., ::-1])
cv2.imwrite(f"{OUT}/T_DungeonFloor_Height.png", u8(h2))
cv2.imwrite(f"{OUT}/_mask_crev_moss_damp.png", u8(np.dstack([damp, moss, crev])))
print("done")
