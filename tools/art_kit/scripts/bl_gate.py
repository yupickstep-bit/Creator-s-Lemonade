"""Build gate monsters in Blender (metaballs): bl/bin/python bl_gate.py -- <id> ...   (ids like gm_rime_hound, gm_rime_hound_elder)
Writes b4v2/<id>_hi.npz + joints (and the b4/ copies the generic rig reads), the paint recipe and the creatures.json entry."""
import bpy, sys, os, json, numpy as np
sys.path.insert(0, "/home/claude/scripts")
import bl_meta, gate_monsters as GM
A = sys.argv[sys.argv.index("--") + 1:]
def run(sid):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    p = sid.split("_"); theme, kind, elder = p[1], p[2], len(p) > 3
    Hn = {"thrall": 2.0, "hound": 1.0, "crawler": 1.0, "floater": 1.5}[kind] * (1.3 if elder else 1.0)
    mk = lambda: bl_meta.MetaSculpt(sid, res=Hn / 150)
    GM.Sculpt = mk
    S, J, rig = GM.BUILD[kind](theme, elder)
    V, F = S.mesh(Hn / 280, smooth=3)
    tag, names = S.tag_of(V.astype(np.float64))
    col = np.zeros((len(V), 3), np.float32); col[:, 0] = 1
    for nm, ch in (("G", 1), ("B", 2)):
        if nm in names: m = tag == names.index(nm); col[m] = 0; col[m, ch] = 1
    eye = tag == names.index("eye") if "eye" in names else np.zeros(len(V), bool)
    for d in ("b4v2", "b4"):
        np.savez(f"/home/claude/{d}/{sid}_{'hi' if d == 'b4v2' else 'raw'}.npz", v=V, f=F, col=col, eye=eye); json.dump(J, open(f"/home/claude/{d}/{sid}_joints.json", "w"), indent=1)
    R = json.load(open("/home/claude/scripts/v2_recipes.json")); P = dict(GM.PAINT[theme]); P.update(fur=0, long=0, saddle_amt=0.4)
    R[sid] = P; json.dump(R, open("/home/claude/scripts/v2_recipes.json", "w"), indent=1)
    CP = "/home/claude/godot_pack/data/creatures.json"; C = json.load(open(CP))
    C["creatures"][sid] = {"group": "gate_monster", "subgroup": theme, "element": None, "name": GM.NAMES[(theme, kind)] + (" Elder" if elder else ""), "anatomy_family": kind,
                           "height_m": round(float(J["meta"]["H"]), 2), "elder": elder, "design_brief": f"{theme} gate {kind}", "animations": ["idle", "walk", "attack", "hit", "die"]}
    json.dump(C, open(CP, "w"), indent=1)
    print("GATE", sid, rig, len(V), flush=True)
if __name__ == "__main__":
    for sid in A: run(sid)
