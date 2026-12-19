"""Anatomical sculpts built as Blender metaballs. Same API as b3_sdf.Sculpt (ell, cap, box; tag; cut), so the
muscle-level anatomy scripts (v2_quad.py and the species in bl_species.py) run unchanged, but every primitive becomes a
Blender metaball element (ellipsoids, capsules, cubes; negative elements for cuts) that Blender blends and polygonises.
Tags (G long fur, B keratin, eye) are kept as a nearest-element lookup after meshing.
After meshing: Blender voxel remesh for even topology and a light smooth."""
import bpy, bmesh, math
import numpy as np
from mathutils import Vector, Quaternion
def bl(P): P = np.asarray(P, np.float64); return np.stack([P[..., 0], -P[..., 2], P[..., 1]], -1)
def gm(P): P = np.asarray(P, np.float64); return np.stack([P[..., 0], P[..., 2], -P[..., 1]], -1)
STIFF = 3.0; THRESH = 0.6
# radius of the surface of a lone element of radius 1 at this stiffness/threshold (Blender field: s*(1-(d/R)^2)^3 >= t)
R0 = math.sqrt(1 - (THRESH / STIFF) ** (1 / 3))

class MetaSculpt:
    def __init__(s, name="meta", res=0.01):
        s.mb = bpy.data.metaballs.new(name); s.mb.resolution = res; s.mb.render_resolution = res; s.mb.threshold = THRESH
        s.ob = bpy.data.objects.new(name, s.mb); bpy.context.scene.collection.objects.link(s.ob)
        s.tags_ = []      # (kind, params, tag) for region lookup
    def _el(s, kind, co, rad, size, rot=None, neg=False, k=0.01):
        e = s.mb.elements.new(type=kind); e.co = Vector(tuple(bl(np.asarray(co))))
        # blend width: wider k -> softer element (lower stiffness keeps more influence outside the surface)
        e.radius = float(rad) / R0; e.stiffness = STIFF
        if kind in ("ELLIPSOID", "CAPSULE", "CUBE"): e.size_x, e.size_y, e.size_z = size
        if rot is not None: e.rotation = rot
        e.use_negative = neg; return e
    def ell(s, c, r, k=0.01, tag=None, cut=False):
        c = np.asarray(c, np.float64); r = np.asarray(r, np.float64); m = float(r.max())
        rb = bl(r[None])[0]; sz = (abs(rb[0]) / m, abs(rb[1]) / m, abs(rb[2]) / m)
        s._el("ELLIPSOID", c, m, sz, neg=cut, k=k); s.tags_.append(("ell", (c, r), tag, cut))
    def cap(s, a, b, r1, r2=None, k=0.01, tag=None, cut=False):
        a = np.asarray(a, np.float64); b = np.asarray(b, np.float64); r2 = r1 if r2 is None else r2
        L = np.linalg.norm(b - a); n = int(math.ceil(abs(r1 - r2) / max(0.04 * max(r1, r2), 1e-6))) if abs(r1 - r2) > 0.03 * max(r1, r2) else 1
        n = max(1, min(n, 14, int(L / max(0.25 * min(r1, r2), 1e-6)) + 1))      # many short steps: no rings on tapered limbs
        for i in range(n):   # a tapered capsule is a short chain of capsules
            t0, t1 = i / n, (i + 1) / n; p0 = a + (b - a) * t0; p1 = a + (b - a) * t1; rr = r1 + (r2 - r1) * (t0 + t1) / 2
            c = (p0 + p1) / 2; d = bl((p1 - p0)[None])[0]; Ls = np.linalg.norm(d)
            q = Vector((1, 0, 0)).rotation_difference(Vector(tuple(d / Ls))) if Ls > 1e-9 else Quaternion()
            e = s._el("CAPSULE", c, rr, (1, 1, 1), rot=q, neg=cut, k=k); e.size_x = Ls / 2   # capsule size is absolute
        s.tags_.append(("cap", (a, b, r1, r2), tag, cut))
    def box(s, c, h, r=0.005, k=0.01, tag=None, cut=False):
        c = np.asarray(c, np.float64); h = np.asarray(h, np.float64); m = float(min(h)) + r
        hb = np.abs(bl(h[None])[0]); rr = max(r, 0.2 * float(min(h))); s._el("CUBE", c, rr, tuple(np.maximum(hb - rr, 1e-4)), neg=cut, k=k); s.tags_.append(("box", (c, h), tag, cut))
    def _push(s, *a, **kw): pass                      # custom SDF ops have no metaball form (only used for grip rings)

    def tag_of(s, P):
        """per point: the tag of the last tagged primitive the point lies on (same rule as Sculpt.tags)"""
        out = np.zeros(len(P), np.int32); names = [None]
        for kind, prm, tag, cut in s.tags_:
            if tag is None: continue
            if tag not in names: names.append(tag)
            if kind == "ell":
                c, r = prm; d = np.linalg.norm((P - c) / r, axis=1) - 1.0; d *= r.min()
            elif kind == "cap":
                a, b, r1, r2 = prm; ba = b - a; t = np.clip(((P - a) @ ba) / max(ba @ ba, 1e-12), 0, 1); d = np.linalg.norm(P - (a + t[:, None] * ba), axis=1) - (r1 + (r2 - r1) * t)
            else:
                c, h = prm; q = np.abs(P - c) - h; d = np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0)
            rmin = r.min() if kind == "ell" else (min(prm[2], prm[3]) if kind == "cap" else float(min(prm[1])))
            out[d < min(0.004, 0.25 * rmin) + 0.06 * rmin] = names.index(tag)
        return out, names

    def mesh(s, voxel, smooth=4):
        """polygonise in Blender, voxel-remesh for clean even topology, smooth; returns V (game coords), F"""
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(s.ob.evaluated_get(dg))
        o = bpy.data.objects.new("body", me); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o
        bpy.data.objects.remove(s.ob)
        rm = o.modifiers.new("rm", "REMESH"); rm.mode = "VOXEL"; rm.voxel_size = voxel; bpy.ops.object.modifier_apply(modifier="rm")
        if smooth: sm = o.modifiers.new("sm", "SMOOTH"); sm.factor = 0.5; sm.iterations = smooth; bpy.ops.object.modifier_apply(modifier="sm")
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.triangulate(bm, faces=bm.faces); bm.verts.ensure_lookup_table()
        V = np.array([v.co[:] for v in bm.verts]); F = np.array([[v.index for v in f.verts] for f in bm.faces]); bm.free()
        bpy.data.objects.remove(o)
        return gm(V).astype(np.float32), F.astype(np.int32)
