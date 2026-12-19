"""Blender: decimate raw sculpts to game budgets. bl/bin/python decimate_sculpt.py -- name:tris ..."""
import bpy, sys, numpy as np
A = sys.argv[sys.argv.index("--") + 1:]
for a in A:
    nm, tgt = a.split(":"); tgt = int(tgt)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    d = np.load(f"/home/claude/chars/sculpt_raw/{nm}.npz"); V, F = d["v"], d["f"]
    me = bpy.data.meshes.new(nm); me.from_pydata(V.tolist(), [], F.tolist()); o = bpy.data.objects.new(nm, me); bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    m = o.modifiers.new("d", "DECIMATE"); m.ratio = tgt / len(F); m.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="d")
    me = o.data; me.calc_loop_triangles()
    V2 = np.array([v.co[:] for v in me.vertices], np.float32); F2 = np.array([t.vertices[:] for t in me.loop_triangles], np.int32)
    np.savez_compressed(f"/home/claude/chars/sculpt_raw/{nm}_dec.npz", v=V2, f=F2); print(nm, len(F), "->", len(F2))
