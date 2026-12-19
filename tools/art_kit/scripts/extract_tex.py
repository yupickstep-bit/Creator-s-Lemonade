"""Pull every embedded base64 image out of the game's JS data files.
Saves each under a path built from its JSON key path, and writes an index."""
import sys, os, re, json, base64

APP, OUT = sys.argv[1], sys.argv[2]
FILES = ["blender.js", "chars.js", "nature.js", "deco.js", "sky.js", "fx.js", "hand.js", "ui.js"]
pat = re.compile(r'data:image/(webp|png|jpeg);base64,([A-Za-z0-9+/=]+)')
index = []

def walk(node, path, src):
    if isinstance(node, dict):
        for k, v in node.items(): walk(v, path + [str(k)], src)
    elif isinstance(node, list):
        for i, v in enumerate(node): walk(v, path + [str(i)], src)
    elif isinstance(node, str):
        m = pat.fullmatch(node)
        if m:
            ext = "jpg" if m.group(1) == "jpeg" else m.group(1)
            rel = os.path.join(src.replace(".js", ""), *path) + "." + ext
            dst = os.path.join(OUT, rel)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            data = base64.b64decode(m.group(2))
            open(dst, "wb").write(data)
            index.append({"file": src, "key": path, "out": rel, "bytes": len(data)})

for f in FILES:
    txt = open(os.path.join(APP, f), encoding="utf-8").read()
    # the data object is the first {...} assigned to window.XXXX
    m = re.search(r'window\.\w+\s*=\s*\{', txt)
    if not m:
        print(f, "no data object"); continue
    start = m.end() - 1
    dec = json.JSONDecoder()
    try:
        obj, end = dec.raw_decode(txt[start:])
    except json.JSONDecodeError as e:
        print(f, "json fail", e); continue
    n0 = len(index); walk(obj, [], f)
    # non-image metadata (sizes, uv info) is useful too
    meta = json.loads(json.dumps(obj, default=str))
    def strip(o):
        if isinstance(o, dict): return {k: strip(v) for k, v in o.items()}
        if isinstance(o, list): return [strip(v) for v in o]
        if isinstance(o, str) and o.startswith("data:"): return "<img>"
        return o
    json.dump(strip(meta), open(os.path.join(OUT, f.replace(".js", "_meta.json")), "w"), indent=1)
    print(f"{f}: {len(index) - n0} images, rest of file after data: {len(txt) - start - end} chars")

json.dump(index, open(os.path.join(OUT, "index.json"), "w"), indent=1)
