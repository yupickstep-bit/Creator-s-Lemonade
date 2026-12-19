"""Animals sculpted as Blender metaballs (bl_meta.MetaSculpt) from the muscle-level anatomy in anatomy.py
(and v2_quad.py for the wolf and horses). Writes b4v2/<id>_hi.npz + b4v2/<id>_joints.json for v2_build_sdf.py and the rigs.
Size: the old shoulder height (b4/<id>_joints.json meta H) is kept so nothing in the game changes scale.
Run: bl/bin/python bl_species.py -- <id> ..."""
import bpy, sys, os, json, numpy as np
sys.path.insert(0, "/home/claude/scripts")
import bl_meta, anatomy
A = sys.argv[sys.argv.index("--") + 1:]
def run_dragon(sid):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    import importlib.util
    spec = importlib.util.spec_from_file_location("dm", "/home/claude/scripts/b4_dragon_mesh.py")
    src = open("/home/claude/scripts/b4_dragon_mesh.py").read(); i0 = src.index("DR = {"); i1 = src.index("\n}\n", i0) + 3
    ns = {}; exec(src[i0:i1], ns); D = ns["DR"].get(sid, {})
    J = json.load(open(f"/home/claude/b4/{sid}_joints.json")); H = J["meta"]["H"]
    anatomy.Sculpt = lambda: bl_meta.MetaSculpt(sid, res=H / 150)
    S, mem = anatomy.dragon(sid, J, D.get("feats", ()), D.get("body", 1.0))
    V, F = S.mesh(H / 300, smooth=3)
    tag, names = S.tag_of(V.astype(np.float64))
    col = np.zeros((len(V), 3), np.float32); col[:, 0] = 1
    for nm, ch in (("G", 1), ("B", 2)):
        if nm in names: m = tag == names.index(nm); col[m] = 0; col[m, ch] = 1
    eye = tag == names.index("eye") if "eye" in names else np.zeros(len(V), bool)
    if mem is not None:
        mv, mf = mem; mc = np.zeros((len(mv), 3), np.float32); mc[:, 1] = 1
        F = np.concatenate([F, mf + len(V)]); V = np.concatenate([V, mv]); col = np.concatenate([col, mc]); eye = np.concatenate([eye, np.zeros(len(mv), bool)])
    np.savez(f"/home/claude/b4v2/{sid}_hi.npz", v=V, f=F, col=col, eye=eye); json.dump(J, open(f"/home/claude/b4v2/{sid}_joints.json", "w"), indent=1)
    print("META", sid, "H", H, len(V), flush=True)

def run(sid):
    if os.path.exists(f"/home/claude/b4/{sid}_joints.json") and "bones" in json.load(open(f"/home/claude/b4/{sid}_joints.json")) and json.load(open(f"/home/claude/b4/{sid}_joints.json")).get("template") == "dragon":
        return run_dragon(sid)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    H = json.load(open(f"/home/claude/b4/{sid}_joints.json"))["meta"]["H"] if os.path.exists(f"/home/claude/b4/{sid}_joints.json") else None
    if sid in anatomy.CARN: fn = anatomy.carnivore; H = H or anatomy.CARN[sid]["H"]
    elif sid in anatomy.UNG: fn = anatomy.ungulate; H = H or anatomy.UNG[sid]["H"]
    else: fn = anatomy.bird; H = H or anatomy.BRD[sid]["H"]
    anatomy.Sculpt = lambda: bl_meta.MetaSculpt(sid, res=H / 170)
    S, J = fn(sid, H)
    V, F = S.mesh(H / 320, smooth=3)
    tag, names = S.tag_of(V.astype(np.float64))
    col = np.zeros((len(V), 3), np.float32); col[:, 0] = 1
    for nm, ch in (("G", 1), ("B", 2)):
        if nm in names: m = tag == names.index(nm); col[m] = 0; col[m, ch] = 1
    eye = tag == names.index("eye") if "eye" in names else np.zeros(len(V), bool)
    np.savez(f"/home/claude/b4v2/{sid}_hi.npz", v=V, f=F, col=col, eye=eye); json.dump(J, open(f"/home/claude/b4v2/{sid}_joints.json", "w"), indent=1)
    print("META", sid, "H", round(H, 3), len(V), flush=True)
if __name__ == "__main__":
    for sid in A: run(sid)
