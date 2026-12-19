"""A quick look at a folder of .glb models, side by side (workbench render):
   blender -b --python tools/art_kit/scripts/glb_sheet.py -- <folder> <out.png> [spacing]"""
import bpy, sys, os, math
a = sys.argv[sys.argv.index("--") + 1:]
folder, out = a[0], a[1]; gap = float(a[2]) if len(a) > 2 else 2.0
bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete()
names = sorted(f for f in os.listdir(folder) if f.endswith(".glb") and not f.endswith("_potato.glb"))
cols = math.ceil(math.sqrt(len(names) * 1.6)); rows = math.ceil(len(names) / cols)
for i, f in enumerate(names):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(folder, f))
    for o in set(bpy.data.objects) - before:
        if o.parent is None: o.location.x += (i % cols) * gap; o.location.y -= (i // cols) * gap * 1.2
bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -2.5))
cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); bpy.context.collection.objects.link(co)
cx = (cols - 1) * gap / 2; cy = -(rows - 1) * gap * 1.2 / 2
co.location = (cx, cy - max(cols, rows) * gap * 1.5, max(cols, rows) * gap * 0.75); 
d = (cx - co.location.x, cy - co.location.y, 0.3 - co.location.z)
co.rotation_euler = (math.atan2(math.hypot(d[0], d[1]), -d[2]), 0, 0)
bpy.context.scene.camera = co
sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 12; sc.cycles.device = "CPU"; sc.render.resolution_x = 1600; sc.render.resolution_y = 900
sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); bpy.context.collection.objects.link(sun); sun.rotation_euler = (0.9, 0.2, 0.6); sun.data.energy = 3.0
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
sc.render.filepath = out; bpy.ops.render.render(write_still=True)
