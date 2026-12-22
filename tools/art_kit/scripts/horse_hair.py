"""The horses' tails and manes were repainted as hair (horse_tail.py, horse_mane.py), but under that paint the normal and
roughness maps still held the old body's wrinkles, so the hair shone in bars like plastic feathers. This gives those maps
fine strands that follow the painted ones, and a dull sheen. Safe to run again.
  python3 horse_hair.py <model.glb> [...]      edits the .glb and the <name>_normal.png / _orm.png beside it"""
import io, json, os, struct, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

CT = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def fix(path):
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); base = 28 + n
    V = [bytes(b[base + v.get("byteOffset", 0): base + v.get("byteOffset", 0) + v["byteLength"]]) for v in j["bufferViews"]]
    def acc(i):
        a = j["accessors"][i]; c = NC[a["type"]]
        return np.frombuffer(V[a["bufferView"]], dtype=CT[a["componentType"]], count=a["count"] * c, offset=a.get("byteOffset", 0)).reshape(-1, c)
    view = lambda what: next(i for i in j["images"] if i["name"].endswith(what))["bufferView"]
    pic = lambda what: Image.open(io.BytesIO(V[view(what)])).convert("RGB")
    pr = j["meshes"][0]["primitives"][0]; A = pr["attributes"]; uv = acc(A["TEXCOORD_0"]); W = acc(A["WEIGHTS_0"]).astype(float); W /= W.sum(1, keepdims=True)
    T = [i for i, k in enumerate(j["skins"][0]["joints"]) if j["nodes"][k]["name"].startswith("tail")]; tail = (np.isin(acc(A["JOINTS_0"]), T) * W).sum(1) > 0.75
    alb = pic("albedo"); w, h = alb.size; m = Image.new("L", (w, h)); d = ImageDraw.Draw(m)
    for q in acc(pr["indices"]).reshape(-1, 3):
        if tail[q].all(): d.polygon([(uv[v][0] * w, uv[v][1] * h) for v in q], fill=255)
    m = np.array(m.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(2))).astype(np.float32)[..., None] / 255
    L = np.array(alb).astype(np.float32).mean(2); L /= np.array(alb.convert("L").filter(ImageFilter.GaussianBlur(24))) + 1.0   # the strands, whatever the hair's colour
    nx = np.clip(-(np.roll(L, -1, 1) - np.roll(L, 1, 1)) * 0.5, -0.45, 0.45); hair = np.stack([nx, np.zeros_like(nx), np.sqrt(1 - nx ** 2)], 2) * 127.5 + 127.5
    for what, paint in (("normal", hair), ("orm", np.float32([255, 222, 0])[None, None])):   # orm: open to the light, rough 0.87, no metal
        out = np.array(pic(what)).astype(np.float32) * (1 - m) + paint * m; f = io.BytesIO(); Image.fromarray(np.clip(out + 0.5, 0, 255).astype(np.uint8)).save(f, "PNG", optimize=True); V[view(what)] = f.getvalue()
        png = path[:-4] + "_%s.png" % what
        if os.path.exists(png): open(png, "wb").write(f.getvalue())
    buf = bytearray()
    for v, data in zip(j["bufferViews"], V):
        buf += b"\0" * (-len(buf) % 4); v["byteOffset"] = len(buf); v["byteLength"] = len(data); buf += data
    buf += b"\0" * (-len(buf) % 4); j["buffers"][0]["byteLength"] = len(buf); js = json.dumps(j, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
    open(path, "wb").write(b"glTF" + struct.pack("<II", 2, 28 + len(js) + len(buf)) + struct.pack("<I", len(js)) + b"JSON" + js + struct.pack("<I", len(buf)) + b"BIN\0" + bytes(buf))
    print(os.path.basename(path), "hair covers %.1f%% of the skin, file %.1f MB" % (m.mean() * 100, os.path.getsize(path) / 1e6))


for p in sys.argv[1:]: fix(p)
