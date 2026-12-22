"""Fix the horses' tails in their finished files: the sculpted tail was a hoop-striped tube as thick as a leg and dragging
on the ground (the hair mask had bands of coat in it). It is painted hair all the way, narrowed to a hanging switch and
ended above the hocks' foot. Bones, weights and clips are untouched.
The Duskmane's hair is violet and glows, so for it the hair is the bright half of the bands and its glow map is painted too.
  python3 horse_tail.py <model.glb> [...]      edits the .glb and the <name>_albedo.png beside it. Run ONCE on a model."""
import io, json, os, struct, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

CT = {5120: ("i1", 1), 5121: ("u1", 1), 5122: ("<i2", 2), 5123: ("<u2", 2), 5125: ("<u4", 4), 5126: ("<f4", 4)}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def fix(path):
    dusk = "duskmane" in path
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); base = 20 + n + 8
    V = [bytearray(b[base + v.get("byteOffset", 0): base + v.get("byteOffset", 0) + v["byteLength"]]) for v in j["bufferViews"]]
    def acc(i):
        a = j["accessors"][i]; t, s = CT[a["componentType"]]; c = NC[a["type"]]
        return np.frombuffer(V[a["bufferView"]], dtype=t, count=a["count"] * c, offset=a.get("byteOffset", 0)).reshape(-1, c)
    pr = j["meshes"][0]["primitives"][0]; A = pr["attributes"]
    pos = acc(A["POSITION"]); W = acc(A["WEIGHTS_0"]).astype(float); W /= W.sum(1, keepdims=True); uv = acc(A["TEXCOORD_0"])
    names = [j["nodes"][k]["name"] for k in j["skins"][0]["joints"]]; T = [i for i, x in enumerate(names) if x.startswith("tail")]
    tw = (np.isin(acc(A["JOINTS_0"]), T) * W).sum(1); tri = acc(pr["indices"]).reshape(-1, 3)
    # ---- shape: narrower and flatter round its own middle, tapering to the tip, the tip lifted off the ground
    s = tw > 0.5; P = pos[s]; top = P[:, 1].max(); low = P[:, 1].min(); H = top - low
    ys = np.linspace(low, top, 24); mid = np.array([P[np.abs(P[:, 1] - y) < H / 16][:, 2].mean() for y in ys]); mid = np.convolve(np.pad(mid, 2, "edge"), np.ones(5) / 5, "valid")
    y = pos[:, 1]; t = np.clip((top - y) / H, 0, 1)                      # 0 at the dock, 1 at the tip
    k = np.interp(t, [0, 0.2, 0.4, 0.6, 0.85, 0.95, 1], [1.0, 0.92, 0.66, 0.7, 0.72, 0.55, 0.3])
    w = np.clip((tw - 0.5) / 0.4, 0, 1) * np.clip((t - 0.2) / 0.15, 0, 1)   # the dock stays put: the rump is open behind it
    zc = np.interp(y, ys, mid); kx = 1 + (k - 1) * w; new = pos.copy()
    new[:, 0] = pos[:, 0] * kx; new[:, 2] = zc + (pos[:, 2] - zc) * (1 + (k * 0.9 - 1) * w)
    new[:, 1] = y + np.maximum(0, top - 0.2 * H - y) * 0.3 * w
    a = j["accessors"][A["POSITION"]]; o = a.get("byteOffset", 0); V[a["bufferView"]][o:o + new.nbytes] = new.astype("<f4").tobytes()
    a["min"] = [float(x) for x in new.min(0)]; a["max"] = [float(x) for x in new.max(0)]
    # ---- paint: hair colour over the coat's bands
    ii = next(i for i, im in enumerate(j["images"]) if im["name"].endswith("albedo")); bv = j["images"][ii]["bufferView"]
    im = Image.open(io.BytesIO(bytes(V[bv]))).convert("RGB"); w2, h2 = im.size
    m = Image.new("L", im.size); d = ImageDraw.Draw(m)
    hang = (tw > 0.75) & (t > 0.13)
    for q in tri[hang[tri].all(1)]: d.polygon([(uv[v][0] * w2, uv[v][1] * h2) for v in q], fill=255)
    m = np.array(m.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(2))).astype(np.float32) / 255
    px = np.array(im).astype(np.float32); lum = px.mean(2); ins = m > 0.9
    dark = ins & ((lum > np.percentile(lum[ins], 75)) if dusk else (lum < np.percentile(lum[ins], 50))); hair = px[dark].mean(0)
    R = np.random.default_rng(7); st = R.random((h2 // 16 + 2, w2)); yy = np.arange(h2) / 16.0; y0 = yy.astype(int); f = (yy - y0)[:, None]
    st = st[y0] * (1 - f) + st[y0 + 1] * f                                # long strands down the tail
    paint = hair[None, None] * ((0.12 + 0.9 * st ** 1.5) if dusk else (0.7 + 0.75 * st))[..., None]
    def put(px, paint, m, what):
        out = px * (1 - m[..., None]) + paint * m[..., None]; bv = j["images"][next(i for i, im in enumerate(j["images"]) if im["name"].endswith(what))]["bufferView"]
        im = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)); f2 = io.BytesIO(); im.save(f2, "PNG", optimize=True); V[bv] = bytearray(f2.getvalue())
        png = path[:-4] + "_%s.png" % what
        if os.path.exists(png): open(png, "wb").write(f2.getvalue())
    if dusk:                                                              # the glow: only the bright strands; the tufts at the hooves too
        e = Image.open(io.BytesIO(bytes(V[j["images"][next(i for i, im in enumerate(j["images"]) if im["name"].endswith("emission"))]["bufferView"]]))).convert("RGB")
        ex = np.array(e).astype(np.float32); L = [i for i, x in enumerate(names) if x.startswith("leg")]; lw = (np.isin(acc(A["JOINTS_0"]), L) * W).sum(1); lm = Image.new("L", e.size); d = ImageDraw.Draw(lm)
        for q in tri[(lw[tri] > 0.5).all(1)]: d.polygon([(uv[v][0] * e.size[0], uv[v][1] * e.size[1]) for v in q], fill=255)
        lm = ((np.array(lm) > 0) & (ex.sum(2) > 60)).astype(np.float32); m = np.maximum(m, np.array(Image.fromarray(lm).resize(im.size)))
        me = np.array(Image.fromarray(m).resize(e.size)); se = np.array(Image.fromarray(st.astype(np.float32)).resize(e.size, Image.BOX)); on = (me > 0.9) & (ex.sum(2) > 60)
        put(ex, ex[on].mean(0)[None, None] * (0.08 + 0.9 * se ** 2.2)[..., None], me, "emission")
    put(px, paint, m, "albedo")
    # ---- write it back
    buf = bytearray()
    for v, data in zip(j["bufferViews"], V):
        while len(buf) % 4: buf += b"\0"
        v["byteOffset"] = len(buf); v["byteLength"] = len(data); buf += data
    while len(buf) % 4: buf += b"\0"
    j["buffers"][0]["byteLength"] = len(buf); js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    open(path, "wb").write(b"glTF" + struct.pack("<II", 2, 12 + 8 + len(js) + 8 + len(buf)) + struct.pack("<I", len(js)) + b"JSON" + js + struct.pack("<I", len(buf)) + b"BIN\0" + bytes(buf))
    print(os.path.basename(path), "tail now %.2f m off the ground" % new[s][:, 1].min(), "file %.1f MB" % (os.path.getsize(path) / 1e6))


for p in sys.argv[1:]: fix(p)
