"""Assemble weapons from part .glb files in Blender (same socket rules as WeaponBuilder) and render them:
inventory icons or contact-sheet previews.
  bl/bin/python wp_assemble.py -- icons [item ids ...]          -> godot_pack/assets/icons/weapons/<old_id>.png (+ _256)
  PK=<the game's folder> OUT=<folder> blender -b --python wp_assemble.py -- icons w1 w13   -> OUT/<old_id>_256.png, for icon_bolden.py
  bl/bin/python wp_assemble.py -- sheet out.png recipe.json      -> one image of several recipes (list of {head, guard, grip, charms})
Materials: each surface slot (primary / secondary / accent) gets the part's first existing texture set, with the UVs in
metres scaled by the set's uv_metres; Runed parts glow through the rune mask on UV2 in the element colour."""
import bpy, sys, os, json, math
import numpy as np
from mathutils import Vector, Matrix
PK = os.environ.get("PK", "/home/claude/godot_pack"); TEX = f"{PK}/assets/textures"
W = json.load(open(f"{PK}/data/weapon_parts.json")); P = {p["id"]: p for p in W["parts"]}
C = json.load(open(f"{PK}/data/items_catalog.json"))["items"]
ELEM = {"none": "#9ec8ff", "fire": "#ff6a2a", "frost": "#7fd8ff", "poison": "#8be04e", "shock": "#ffe14d", "holy": "#fff3b0", "void": "#b07cff", "anelse": "#fff3a0"}
STYLE_TINT = {"Iron": None, "Runed": None, "Bone": None, "Obsidian": None, "Gilded": None}

def hexc(h, lin=True):
    h = h.lstrip("#"); c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x ** 2.2 for x in c] if lin else c

def first_set(lst):
    for s in lst or []:
        if os.path.exists(f"{TEX}/{s}/set.json"): return s
    return None

DYES = {"people/leather": (0.61, 0.55, 0.45), "people/linen": (0.85, 0.8, 0.7)}   # stored near white: the same dyes as item_materials.gd
MATC = {}
def set_material(setname, glow=None, mask=None):
    key = (setname, glow, mask)
    if key in MATC: return MATC[key]
    m = bpy.data.materials.new(f"{setname}"); m.use_nodes = True; nt = m.node_tree; N = nt.nodes; L = nt.links
    b = N["Principled BSDF"]
    if setname:
        info = json.load(open(f"{TEX}/{setname}/set.json")); s = 1.0 / info.get("uv_metres", 1.0)
        uvn = N.new("ShaderNodeUVMap"); uvn.uv_map = "UVMap"; mp = N.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (s, s, s); L.new(uvn.outputs[0], mp.inputs[0])
        d = f"{TEX}/{setname}/medium"
        def img(n, cs):
            p = f"{d}/{n}.webp" if os.path.exists(f"{d}/{n}.webp") else f"{d}/{n}.png"
            if not os.path.exists(p): return None
            t = N.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(p, check_existing=True); t.image.colorspace_settings.name = cs; L.new(mp.outputs[0], t.inputs[0]); return t
        a = img("albedo", "sRGB"); n = img("normal", "Non-Color"); o = img("orm", "Non-Color")
        if a and setname in DYES:
            dy = N.new("ShaderNodeMix"); dy.data_type = "RGBA"; dy.blend_type = "MULTIPLY"; dy.inputs[0].default_value = 1.0
            L.new(a.outputs[0], dy.inputs[6]); dy.inputs[7].default_value = (*[x ** 2.2 for x in DYES[setname]], 1); L.new(dy.outputs[2], b.inputs["Base Color"])
        elif a: L.new(a.outputs[0], b.inputs["Base Color"])
        if n:
            nm = N.new("ShaderNodeNormalMap"); L.new(n.outputs[0], nm.inputs["Color"]); L.new(nm.outputs[0], b.inputs["Normal"])
        if o:
            sp = N.new("ShaderNodeSeparateColor"); L.new(o.outputs[0], sp.inputs[0]); L.new(sp.outputs[1], b.inputs["Roughness"]); L.new(sp.outputs[2], b.inputs["Metallic"])
        e = img("emission", "sRGB")
        if e: L.new(e.outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = info.get("emission_energy", 1.0)
    else:
        b.inputs["Base Color"].default_value = (0.4, 0.4, 0.42, 1); b.inputs["Metallic"].default_value = 0.8; b.inputs["Roughness"].default_value = 0.45
    if glow and mask and os.path.exists(mask):
        uv2 = N.new("ShaderNodeUVMap"); uv2.uv_map = "UV2"; t = N.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(mask, check_existing=True)
        t.image.colorspace_settings.name = "Non-Color"; L.new(uv2.outputs[0], t.inputs[0])
        mul = N.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 1.0
        L.new(t.outputs[0], mul.inputs[6]); mul.inputs[7].default_value = (*hexc(glow), 1)
        L.new(mul.outputs[2], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 4.0
    MATC[key] = m; return m

def model_path(p, low=False):
    for k in (("low_model",) if low else ()) + ("style_model", "model"):
        if k in p and os.path.exists(f"{PK}/{p[k]}"): return f"{PK}/{p[k]}"
    return None

def import_part(pid, at, elem):
    p = P[pid]; path = model_path(p)
    if not path: return {}, []
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    socks = {}
    for o in new:
        o.location = o.location + Vector(at)
        if o.type == "EMPTY" and o.name.split(".")[0].startswith("socket_"): socks[o.name.split(".")[0]] = Vector(o.location)
    glow = ELEM.get(elem or "none") if p.get("rune_glow") else None
    mask = f"{PK}/assets/textures/items/rune_masks/{p['shape']}.png"
    for o in new:
        if o.type != "MESH": continue
        for i, ms in enumerate(o.data.materials):
            slot = ms.name.split(".")[0] if ms else "primary"
            st = first_set(p["materials"].get(slot) or p["materials"].get("primary"))
            o.data.materials[i] = set_material(st, glow if slot == "primary" else None, mask if slot == "primary" else None)
    return socks, new

def assemble(rec, elem=None, offset=(0, 0, 0)):
    objs = []; base = Vector(offset)
    gs, o = import_part(rec["grip"], base, elem) if rec.get("grip") else ({"socket_guard": base, "socket_pommel": base}, [])
    objs += o
    head_at = gs.get("socket_guard", base)
    if rec.get("guard"):
        g, o = import_part(rec["guard"], gs.get("socket_guard", base), elem); objs += o; head_at = g.get("socket_head", head_at); cs = g
    else: cs = {}
    if rec.get("head"):
        h, o = import_part(rec["head"], head_at, elem); objs += o
    hang = [cs.get("socket_charm_1"), cs.get("socket_charm_2")]
    for cid in rec.get("charms", []) or []:
        if cid not in P: continue
        if P[cid]["attach"]["parent_socket"] == "socket_pommel" and rec.get("grip"): at = gs.get("socket_pommel", base)
        elif P[cid]["attach"]["parent_socket"] == "socket_pommel": at = base
        else:
            at = next((h_ for h_ in hang if h_ is not None), None)
            if at is None:
                if rec.get("grip") or rec.get("guard"): continue
                at = base
            if at in hang: hang.remove(at)
        c, o = import_part(cid, at, elem); objs += o
        if "socket_charm_3" in c: hang.append(c["socket_charm_3"])
    return [o for o in objs if o.type == "MESH"]

def stage(res=256, transparent=True):
    bpy.ops.wm.read_factory_settings(use_empty=True); MATC.clear(); S = bpy.context.scene
    S.render.engine = "CYCLES"; S.cycles.samples = 48; S.cycles.use_denoising = True; S.render.film_transparent = transparent
    S.render.resolution_x = S.render.resolution_y = res; S.view_settings.view_transform = "AgX"; S.view_settings.look = "AgX - Punchy"
    w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.16, 0.17, 0.2, 1)
    for nm, rot, e, col in (("key", (0.9, 0.0, -0.8), 4.0, (1, 0.85, 0.69)), ("cold", (1.9, 0, 2.6), 5.0, (0.44, 0.71, 1.0)), ("ember", (1.6, 0, -2.6), 2.0, (1, 0.48, 0.23))):
        Lo = bpy.data.objects.new(nm, bpy.data.lights.new(nm, "SUN")); Lo.data.energy = e; Lo.data.color = col; Lo.rotation_euler = rot; S.collection.objects.link(Lo)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); cam.data.type = "ORTHO"; S.collection.objects.link(cam); S.camera = cam
    return S, cam

def frame(S, cam, meshes, diag=True):
    """pommel lower-left to tip upper-right: rotate the weapon about the view axis, ortho fit"""
    pivot = bpy.data.objects.new("pivot", None); S.collection.objects.link(pivot)
    for o in meshes:
        if o.parent is None: o.parent = pivot
    for o in S.objects:
        if o.type == "EMPTY" and o.name.startswith("socket_") and o.parent is None: o.parent = pivot
    pivot.rotation_euler = (math.radians(-10), math.radians(28), math.radians(-45 if diag else 0))   # Blender: weapon along +Z
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in meshes for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))); hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    c = (lo + hi) / 2; cam.location = (c.x, c.y - 5, c.z); cam.rotation_euler = (math.radians(90), 0, 0)
    cam.data.ortho_scale = max(hi.x - lo.x, hi.z - lo.z) * 1.08

if __name__ == "__main__":
    A = sys.argv[sys.argv.index("--") + 1:]
    if A[0] == "sheet":
        out, recs = A[1], json.load(open(A[2])); n = len(recs); res = 320; tiles = []
        import cv2
        for i, r in enumerate(recs):
            S, cam = stage(res, False); ms = assemble(r, r.get("element"))
            if not ms: continue
            frame(S, cam, ms); S.render.filepath = f"/tmp/wp_tile_{i}.png"; bpy.ops.render.render(write_still=True)
            im = cv2.imread(f"/tmp/wp_tile_{i}.png"); cv2.putText(im, r.get("label", "")[:40], (6, res - 8), 0, 0.42, (230, 230, 230), 1, cv2.LINE_AA); tiles.append(im)
        while len(tiles) % 6: tiles.append(np.zeros_like(tiles[0]))
        cv2.imwrite(out, np.vstack([np.hstack(tiles[k:k + 6]) for k in range(0, len(tiles), 6)]))
    elif A[0] == "icons":
        OUTD = os.environ.get("OUT", f"{PK}/assets/icons/weapons"); os.makedirs(OUTD, exist_ok=True)
        ids = A[1:]
        items = [(k, x) for k, x in C.items() if x.get("recipe") and (not ids or k in ids or x["old_id"] in ids)]
        for k, x in items:
            fn = f"{OUTD}/{x['old_id']}"
            if os.path.exists(fn + "_256.png") and not ids: continue
            S, cam = stage(256, True); ms = assemble(x["recipe"], (x.get("elems") or [None])[0])
            if not ms: print("EMPTY", k); continue
            frame(S, cam, ms); S.render.filepath = fn + "_256.png"; bpy.ops.render.render(write_still=True)
            print("ICON", k, flush=True)

# ------------------------------------------------------------------ icons of bespoke item models (materials rebuilt from their names)
def named_material(nm, rune_col):
    base = nm.split(".")[0]
    if base.startswith("tex__"): return set_material(base[5:].replace("__", "/"))
    m = bpy.data.materials.new(base); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    if base.startswith("gem__"):
        c = hexc("#" + base[5:]); b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = 0.04; b.inputs["Transmission Weight"].default_value = 0.55
        b.inputs["IOR"].default_value = 1.75; b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = 0.15
    elif base.startswith("glow__") or base == "rune":
        c = hexc("#" + base[6:]) if base != "rune" else hexc(rune_col); b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = 5.0
    else: return None
    return m
CAT_DIR = {"weapon": "weapons", "held_kind": "weapons", "forge_blueprint": "weapons", "wand": "wands", "gem": "gems", "ring": "rings", "trinket": "trinkets", "movement_gear": "gear",
           "tool": "tools", "other": "misc", "mythic": "mythic"}
def item_icon(key, x, out):
    S, cam = stage(256, True)
    path = f"{PK}/{x['model']}"
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=path); new = [o for o in bpy.data.objects if o not in before]
    rune_col = (x.get("gun_redesign") or {}).get("rune_color") or ELEM.get(((x.get("elems") or ["none"])[0]), "#9ec8ff")
    for o in new:
        if o.type != "MESH": continue
        for i, ms in enumerate(o.data.materials):
            nm = named_material(ms.name if ms else "", rune_col)
            if nm: o.data.materials[i] = nm
    ms = [o for o in new if o.type == "MESH"]
    diag = x["cat"] in ("weapon", "held_kind", "forge_blueprint", "wand", "tool") or (x["cat"] == "mythic" and x["old_id"] in ("rift", "storm", "hook"))
    frame(S, cam, ms, diag)
    gun = bool(x.get("gun_redesign")) or x["old_id"] in ("pistol", "rifle", "shotgun", "blaster", "cannon", "xbow")
    if gun: diag = False
    if not diag:
        piv = bpy.data.objects["pivot"]
        if gun: piv.rotation_euler = (math.radians(12), math.radians(90), math.radians(-18))
        elif x["cat"] == "gem": piv.rotation_euler = (math.radians(-62), 0, math.radians(20))
        else: piv.rotation_euler = (math.radians(22), math.radians(-30), 0)
        bpy.context.view_layer.update()
        pts = [o.matrix_world @ Vector(c) for o in ms for c in o.bound_box]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))); hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        c = (lo + hi) / 2; cam.location = (c.x, c.y - 5, c.z); cam.data.ortho_scale = max(hi.x - lo.x, hi.z - lo.z) * 1.12
    S.render.filepath = out + "_256.png"; bpy.ops.render.render(write_still=True)
    if os.environ.get("OUT"): return   # icon_bolden.py makes both sizes from this one
    import cv2
    im = cv2.imread(out + "_256.png", cv2.IMREAD_UNCHANGED); cv2.imwrite(out + ".png", cv2.resize(im, (128, 128), interpolation=cv2.INTER_AREA))

if __name__ == "__main__" and sys.argv[sys.argv.index("--") + 1] == "itemicons":
    ids = sys.argv[sys.argv.index("--") + 2:]
    for k, x in C.items():
        if x.get("recipe") or x["cat"] not in CAT_DIR or not x.get("model") or not os.path.exists(f"{PK}/{x['model']}"): continue
        if ids and k not in ids and x["old_id"] not in ids and x["cat"] not in ids: continue
        d = os.environ.get("OUT") or f"{PK}/assets/icons/{CAT_DIR[x['cat']]}"; os.makedirs(d, exist_ok=True); out = f"{d}/{x['old_id']}"
        if os.path.exists(out + "_256.png") and not ids: continue
        try: item_icon(k, x, out); print("ICON", k, flush=True)
        except Exception as e: print("FAIL", k, e, flush=True)
