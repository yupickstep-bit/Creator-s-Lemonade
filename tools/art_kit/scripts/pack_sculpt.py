"""Pack the decimated sculpts for the game: normals and ambient occlusion from the exact SDF, a lips mask,
positions in the game's canonical units. Writes chars/sculpt/<name>.json (preview) and chars/sculpt_data.js."""
import sys, json, base64, numpy as np
sys.path.insert(0, "/home/claude/scripts")
import sculpt_heads as SH, sculpt_monsters as SM
OUT = "/home/claude/chars/sculpt"; import os; os.makedirs(OUT, exist_ok=True)
b64 = lambda a: base64.b64encode(np.ascontiguousarray(a).tobytes()).decode()

def sdf_for(nm):
    if nm.startswith("mon_"): return SM.sdf(nm[4:])
    if nm.startswith("hand_"): return SM.sdf(nm[5:])
    return (lambda P: SH.hand(P)) if nm == "hand" else (lambda P, v=SH.FACES[nm]: SH.head(P, v))

def pack(nm):
    d = np.load(f"/home/claude/chars/sculpt_raw/{nm}_dec.npz"); V, F = d["v"].astype(np.float32), d["f"]
    f = sdf_for(nm); e = 0.0006
    def F_(P): return f(P.reshape(-1, 1, 1, 3)).reshape(-1)
    g = np.stack([F_(V + [e, 0, 0]) - F_(V - [e, 0, 0]), F_(V + [0, e, 0]) - F_(V - [0, e, 0]), F_(V + [0, 0, e]) - F_(V - [0, 0, e])], 1)
    N = g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
    ao = np.zeros(len(V), np.float32)
    for s in range(1, 5):
        dd = 0.006 * s; ao += (dd - F_(V + N * dd)) / 2 ** s
    occ = np.clip(1 - ao * 9, 0.45, 1)
    eye = None
    if nm.startswith(("mon_", "hand_")): lips, eye = SM.mats(nm.split("_", 1)[1], V)
    else: lips = SH.lips_mask(V, SH.FACES[nm]) if nm != "hand" else np.zeros(len(V), bool)
    json.dump({"p": V.ravel().round(5).tolist(), "i": F.ravel().tolist()}, open(f"{OUT}/{nm}.json", "w"))
    return {"n": int(len(V)), "p": b64(V.astype(np.float32)), "nr": b64((N * 127).round().astype(np.int8)), "a": b64((occ * 255).round().astype(np.uint8)),
            "l": b64(lips.astype(np.uint8)), "i": b64(F.astype(np.uint16)), **({"eye": [round(float(x), 5) for x in eye]} if eye else {})}

data = {nm: pack(nm) for nm in ["m_gaunt", "m_broad", "m_old", "f_young", "f_hard", "hand"] + ["mon_" + k for k in SM.HEADS] + ["hand_" + k for k in SM.HANDS]}
js = "const SCULPT = " + json.dumps(data, separators=(",", ":")) + ";"
open("/home/claude/chars/sculpt_data.js", "w").write(js)
print({k: v["n"] for k, v in data.items()}, len(js) // 1024, "KB")
