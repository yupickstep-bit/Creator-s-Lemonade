"""Batch 3a step 2 (Blender): decimate b3/<name>_raw.npz to a triangle budget -> b3/<name>_dec.npz. Args: name:tris ..."""
import bpy, sys, os, numpy as np
for a in sys.argv[sys.argv.index("--") + 1:]:
    nm, tgt = a.split(":"); bpy.ops.wm.read_factory_settings(use_empty=True)
    d = np.load(f"/home/claude/b3/{nm}_raw.npz"); me = bpy.data.meshes.new(nm); me.from_pydata(d["v"].tolist(), [], d["f"].tolist())
    o = bpy.data.objects.new(nm, me); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=0.00005)
    # drop tiny loose bits (stray specks from the distance field), keep every part with at least 1.5% of the faces
    import bmesh
    bm = bmesh.from_edit_mesh(o.data); bm.faces.ensure_lookup_table(); seen = set(); comps = []
    for f0 in bm.faces:
        if f0.index in seen: continue
        stack = [f0]; comp = []; seen.add(f0.index)
        while stack:
            f = stack.pop(); comp.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g.index not in seen: seen.add(g.index); stack.append(g)
        comps.append(comp)
    tot = len(bm.faces)
    small = [f for c in comps if len(c) < 0.015 * tot for f in c]
    if small: bmesh.ops.delete(bm, geom=small, context="FACES")
    bmesh.update_edit_mesh(o.data)
    bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    m = o.modifiers.new("d", "DECIMATE"); m.ratio = int(tgt) / len(d["f"]); m.use_collapse_triangulate = True; m.use_symmetry = os.environ.get("NOSYM") is None; m.symmetry_axis = "X"
    bpy.ops.object.modifier_apply(modifier="d"); me = o.data; me.calc_loop_triangles()
    V = np.array([v.co[:] for v in me.vertices], np.float32); F = np.array([t.vertices[:] for t in me.loop_triangles], np.int32)
    np.savez(f"/home/claude/b3/{nm}{os.environ.get('SUF', '')}_dec.npz", v=V, f=F); print(nm, len(d["f"]), "->", len(F), flush=True)
