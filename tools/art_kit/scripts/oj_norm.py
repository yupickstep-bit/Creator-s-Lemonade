"""Normalise a downloaded model (untrusted data, imported only) for re-rigging:
bl/bin/python oj_norm.py -- <id> <uid> <height_m> [yaw_deg]
- joins all meshes (pose applied), removes its armature and animations, faces +Z (source), feet on y=0, scaled to height
- textures downscaled to 2048 and packed; writes b4x/<id>_norm.glb
- reads joint guesses from the model's own skeleton if it has one (Mixamo-style and common names) -> b4x/<id>_auto.json
- renders front and side orthographic views with a 10 cm grid -> b4x/<id>_grid.jpg (for checking or placing joints)"""
import bpy, sys, os, json, math, re
from mathutils import Vector, Matrix
A = sys.argv[sys.argv.index("--") + 1:]; ID, UID, HT = A[0], A[1], float(A[2]); YAW = float(A[3]) if len(A) > 3 else 0.0
OUT = "/home/claude/b4x"; os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=f"/home/claude/ext/objaverse/glb/{UID}.glb")
for o in list(S.objects):
    if o.name.startswith("Icosphere"): bpy.data.objects.remove(o)
bpy.context.view_layer.update()
# joints from an existing skeleton (world space, Blender Z-up), before it is removed
PAT = {"hips": r"hips|pelvis", "spine": r"^spine$|spine_?0?1$|spine1?$", "chest": r"spine_?0?2|spine2|chest", "neck": r"neck", "head": r"^head$|head$", "head_top": r"headtop|head_?end|headtop_end",
       "shoulder": r"(left|l_|_l|\.l)?.*(upperarm|upper_arm|^arm|leftarm|rightarm|arm_?l|arm_?r)$", "elbow": r"forearm|lowerarm|lower_arm", "wrist": r"hand$|hand_?[lr]$|hand\.[lr]$|lefthand$|righthand$",
       "thigh": r"upleg|thigh|upperleg", "knee": r"(?<!up)leg$|calf|shin|lowerleg|knee", "ankle": r"foot$|foot_?[lr]$|foot\.[lr]$|ankle", "toe": r"toe(base)?$|toe_?[lr]$|ball"}
auto = {}
MIX = {"hips": "hips", "spine": "spine", "chest": "spine2", "neck": "neck", "head": "head", "head_top": "headtop_end", "clav": "shoulder", "shoulder": "arm",
       "elbow": "forearm", "wrist": "hand", "thigh": "upleg", "knee": "leg", "ankle": "foot", "toe": "toebase", "toe_end": "toe_end", "fingers": "handmiddle1", "hand_end": "handmiddle4", "thumb": "handthumb1"}
for a in [o for o in S.objects if o.type == "ARMATURE"]:
    for b in a.data.bones:
        m = re.match(r"^(?:.*:)?(left|right)?([a-z0-9_]+?)(?:_\d+)?$", b.name.lower())
        if b.name.lower().startswith("mixamorig") and m:
            sd, core = m.group(1), m.group(2)
            for key, mx in MIX.items():
                if core == mx:
                    nm = key if not sd else f"{key}_{1 if sd == 'left' else -1}"
                    auto[nm] = list(a.matrix_world @ a.pose.bones[b.name].head)
    if auto: continue
    for b in a.data.bones:
        n = re.sub(r"^.*:", "", b.name).lower().replace(" ", "")
        side = 1 if re.search(r"left|(^|[_.])l($|[_.])|_l\b|\.l\b|^l_", n) else -1 if re.search(r"right|(^|[_.])r($|[_.])|_r\b|\.r\b|^r_", n) else 0
        core = re.sub(r"left|right|(^|[_.])[lr]($|[_.])", "", n)
        for key, pat in PAT.items():
            if re.search(pat, core if key not in ("spine", "chest", "neck", "head", "hips", "head_top") else n):
                w = a.matrix_world @ a.pose.bones[b.name].head
                nm = key if side == 0 else f"{key}_{side}"
                if key in ("shoulder", "elbow", "wrist", "thigh", "knee", "ankle", "toe") and side == 0: continue
                if nm not in auto: auto[nm] = list(w)
                break
# apply armature deformation, then drop armatures and animations
for o in [o for o in S.objects if o.type == "MESH"]:
    bpy.context.view_layer.objects.active = o
    for m in list(o.modifiers):
        try: bpy.ops.object.modifier_apply(modifier=m.name)
        except Exception: o.modifiers.remove(m)
    o.shape_key_clear() if o.data.shape_keys else None
for o in list(S.objects):
    if o.type == "MESH":
        mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw
for o in list(S.objects):
    if o.type != "MESH": bpy.data.objects.remove(o)
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
meshes = [o for o in S.objects if o.type == "MESH"]
for o in meshes: o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1: bpy.ops.object.join()
ob = bpy.context.view_layer.objects.active; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
# orientation (yaw), scale and placement
R = Matrix.Rotation(math.radians(YAW), 4, "Z"); ob.data.transform(R)
V = [v.co for v in ob.data.vertices]
lo = Vector((min(v.x for v in V), min(v.y for v in V), min(v.z for v in V))); hi = Vector((max(v.x for v in V), max(v.y for v in V), max(v.z for v in V)))
s = HT / max(hi.z - lo.z, 1e-6); off = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
T = Matrix.Scale(s, 4) @ Matrix.Translation(-off); ob.data.transform(T); ob.data.update()
M = T @ R
auto = {k: list(M @ Vector(v)) for k, v in auto.items()}
# to Y-up source coordinates (x, z, -y)
autoY = {k: [v[0], v[2], -v[1]] for k, v in auto.items()}
json.dump(autoY, open(f"{OUT}/{ID}_auto.json", "w"), indent=1)
for img in bpy.data.images:
    if img.size[0] > 2048 or img.size[1] > 2048:
        f = 2048 / max(img.size); img.scale(int(img.size[0] * f), int(img.size[1] * f))
    try: img.pack()
    except Exception: pass
bpy.ops.export_scene.gltf(filepath=f"{OUT}/{ID}_norm.glb", export_format="GLB", export_animations=False, export_skins=False, export_yup=True)
print("NORM", ID, len(ob.data.polygons), "faces", "auto joints", len(autoY))
# grid views
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); S.collection.objects.link(cam); S.camera = cam; cam.data.type = "ORTHO"
cam.data.ortho_scale = HT * 1.25
for loc in ((1, -1, 1.5), (-1, -0.5, 0.8)):
    L = bpy.data.objects.new("l", bpy.data.lights.new("l", "SUN")); L.data.energy = 3; S.collection.objects.link(L); L.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler()
w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.12, 0.12, 0.13, 1)
S.render.engine = "BLENDER_WORKBENCH"; S.render.resolution_x = S.render.resolution_y = 800; S.render.image_settings.file_format = "PNG"
outs = []
for nm, loc, rot in (("front", (0, -20, HT / 2), (math.pi / 2, 0, 0)), ("side", (20, 0, HT / 2), (math.pi / 2, 0, math.pi / 2))):
    cam.location = loc; cam.rotation_euler = rot; S.render.filepath = f"/tmp/{ID}_{nm}.png"; bpy.ops.render.render(write_still=True); outs.append(S.render.filepath)
import subprocess
subprocess.run(["python3", "-c", f"""
import cv2, numpy as np, json
H={HT}; ims=[]
J=json.load(open('{OUT}/{ID}_auto.json'))
for k,f in enumerate({outs!r}):
    im=cv2.imread(f); n=im.shape[0]; sc=n/(H*1.25)
    X=lambda x: int(n/2 + x*sc); Y=lambda y: int(n/2 - (y-H/2)*sc)
    for g in np.arange(-H, H*1.3, 0.1):
        c=(90,90,90) if abs(g*10-round(g*10))<1e-6 and round(g*10)%5 else (150,150,60)
        cv2.line(im,(X(g),0),(X(g),n),c,1); cv2.line(im,(0,Y(g)),(n,Y(g)),c,1)
    for g in np.arange(0, H*1.3, 0.5): cv2.putText(im,f'{{g:.1f}}',(3,Y(g)-3),0,0.45,(0,255,255),1)
    for g in np.arange(-H/2, H/2+0.01, 0.5): cv2.putText(im,f'{{g:.1f}}',(X(g)+2,n-6),0,0.45,(0,255,255),1)
    for nm,p in J.items():
        x = p[0] if k==0 else -p[2]
        cv2.circle(im,(X(x),Y(p[1])),4,(0,0,255),-1)
    ims.append(im)
cv2.imwrite('{OUT}/{ID}_grid.jpg', np.hstack(ims))
"""])
