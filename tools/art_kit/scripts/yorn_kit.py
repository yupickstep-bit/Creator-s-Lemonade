"""Kingdom building kits (Varrowmark and Saelith): modular pieces on a 2 m grid, each under 2k triangles, with intact,
damaged and burned versions. Materials are named after the kit textures (varrow_basalt, saelith_thatch, ...);
scripts/yorn/yorn_kit.gd swaps them for triplanar materials at load. -> godot_pack/assets/models/yorn/kit/<piece>_<state>.glb
Run: bl/bin/python yorn_kit.py"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix
OUT = "/home/claude/godot_pack/assets/models/yorn/kit"; os.makedirs(OUT, exist_ok=True)
MATS = {}
def mat(name):
    if name not in MATS:
        m = bpy.data.materials.new(name); m.use_nodes = True; MATS[name] = m
    return MATS[name]
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()
def box(name, size, loc, m, rot=(0, 0, 0), bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot); o = bpy.context.object; o.name = name; o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel:
        b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = 1; bpy.ops.object.modifier_apply(modifier="b")
    o.data.materials.append(mat(m)); return o
def cyl(name, r, h, loc, m, verts=12, rot=(0, 0, 0), r2=None):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r if r2 is None else r2, depth=h, location=loc, rotation=rot)
    o = bpy.context.object; o.name = name; o.data.materials.append(mat(m)); return o
def dome(name, r, loc, m, seg=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=seg // 2, radius=r, location=loc); o = bpy.context.object; o.name = name
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.01], context="VERTS"); bm.to_mesh(o.data); bm.free()
    o.data.materials.append(mat(m)); return o
def roof(name, w, d, h, loc, m, over=0.25):
    """gable roof along x"""
    me = bpy.data.meshes.new(name); x, y = w / 2 + over, d / 2 + over
    V = [(-x, -y, 0), (x, -y, 0), (x, y, 0), (-x, y, 0), (-x, 0, h), (x, 0, h)]
    F = [(0, 1, 5, 4), (2, 3, 4, 5), (0, 4, 3), (1, 2, 5), (0, 3, 2, 1)]
    me.from_pydata(V, [], F); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); o.location = loc
    s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = 0.12; bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier="s")
    o.data.materials.append(mat(m)); return o
def merlons(n, length, y, z, m, prefix="m", x0=0.0, depth=0.5):
    for i in range(n):
        box(f"{prefix}{i}", (length / (2 * n), depth, 0.5), (x0 + (i + 0.5) * length / n - length / 2, y, z), m)

# ---------------- Varrowmark ----------------
def v_wall():          box("wall", (2.0, 1.0, 4.0), (0, 0, 2.0), "varrow_basalt", bevel=0.03); box("plinth", (2.05, 1.2, 0.5), (0, 0, 0.25), "varrow_basalt"); merlons(2, 2.0, 0, 4.25, "varrow_basalt")
def v_corner():        box("pier", (1.4, 1.4, 4.6), (0, 0, 2.3), "varrow_basalt", bevel=0.04); merlons(2, 1.4, 0.45, 4.85, "varrow_basalt"); merlons(2, 1.4, -0.45, 4.85, "varrow_basalt")
def v_gate():
    for sx in (-1, 1): box(f"t{sx}", (1.6, 2.0, 6.0), (sx * 2.2, 0, 3.0), "varrow_basalt", bevel=0.04); merlons(2, 1.6, 0, 6.25, "varrow_basalt", f"m{sx}", x0=sx * 2.2, depth=2.0)
    box("lintel", (2.8, 1.8, 1.4), (0, 0, 4.6), "varrow_basalt"); box("door", (2.8, 0.25, 3.9), (0, 0.6, 1.95), "varrow_iron")
    for i in range(5): box(f"bar{i}", (0.08, 0.3, 3.9), (-1.2 + i * 0.6, 0.45, 1.95), "varrow_iron")
    box("banner", (1.0, 0.05, 2.2), (0, -0.95, 4.0), "varrow_cloth")
def v_tower():
    cyl("tower", 2.0, 9.0, (0, 0, 4.5), "varrow_basalt", 16, r2=1.8); cyl("top", 2.2, 0.6, (0, 0, 9.3), "varrow_basalt", 16)
    for i in range(8): a = i * math.pi / 4; box(f"mer{i}", (0.5, 0.5, 0.6), (2.0 * math.cos(a), 2.0 * math.sin(a), 9.9), "varrow_basalt", rot=(0, 0, a))
    for z in (3.0, 6.0): box(f"slit{z}", (0.12, 0.3, 0.9), (0, -1.95, z), "varrow_iron")
def v_house():
    box("lower", (4.0, 4.0, 3.0), (0, 0, 1.5), "varrow_basalt", bevel=0.03); box("upper", (3.2, 3.6, 2.4), (0, 0.2, 4.2), "varrow_timber")
    roof("roof", 3.2, 3.6, 2.0, (0, 0.2, 5.4), "varrow_slate"); box("door", (1.0, 0.15, 2.0), (0, -2.02, 1.0), "varrow_timber")
    box("chimney", (0.6, 0.6, 2.6), (1.1, 1.2, 6.0), "varrow_basalt")
def v_forge_palace():
    box("hall", (8.0, 8.0, 6.0), (0, 0, 3.0), "varrow_basalt", bevel=0.05); roof("roof", 8.0, 8.0, 3.5, (0, 0, 6.0), "varrow_slate", 0.4)
    for sx in (-1, 1): box(f"buttress{sx}", (0.8, 8.4, 4.5), (sx * 4.2, 0, 2.25), "varrow_basalt")
    cyl("chimney", 0.8, 6.0, (2.5, 2.5, 8.5), "varrow_basalt", 10); cyl("chimney_cap", 1.0, 0.4, (2.5, 2.5, 11.6), "varrow_iron", 10)
    box("doors", (3.0, 0.3, 4.0), (0, -4.05, 2.0), "varrow_iron"); box("banner_l", (1.2, 0.05, 3.0), (-2.6, -4.1, 4.0), "varrow_cloth"); box("banner_r", (1.2, 0.05, 3.0), (2.6, -4.1, 4.0), "varrow_cloth")
def v_bridge():
    box("deck", (2.0, 6.0, 0.3), (0, 0, 0.0), "varrow_timber")
    for sx in (-1, 1):
        for i in range(12): a = i / 11; cyl(f"ch{sx}{i}", 0.06, 0.5, (sx * 0.95, -3 + 6 * a, 1.2 - 0.6 * math.sin(math.pi * a)), "varrow_iron", 6, rot=(math.pi / 2, 0, 0))
        for e in (-3, 3): box(f"post{sx}{e}", (0.3, 0.3, 1.6), (sx * 0.95, e, 0.8), "varrow_iron")
def v_barracks():
    box("long", (10.0, 4.0, 3.0), (0, 0, 1.5), "varrow_basalt", bevel=0.03); roof("roof", 10.0, 4.0, 2.0, (0, 0, 3.0), "varrow_slate")
    for i in range(4): box(f"win{i}", (0.5, 0.1, 0.8), (-3.6 + i * 2.4, -2.02, 1.8), "varrow_iron")
    box("door", (1.2, 0.15, 2.2), (4.0, -2.02, 1.1), "varrow_timber")
def v_farm():
    box("soil", (6.0, 6.0, 0.15), (0, 0, 0.0), "varrow_basalt_floor")
    for i in range(8): box(f"row{i}", (5.6, 0.25, 0.18), (0, -2.6 + i * 0.75, 0.12), "varrow_timber")
    for i in range(13):
        for sx in (-1, 1): box(f"fx{sx}{i}", (0.12, 0.12, 1.0), (-3 + i * 0.5, sx * 3.0, 0.5), "varrow_timber")
# ---------------- Saelith ----------------
def s_wall():
    for i in range(8): cyl(f"stake{i}", 0.13, 3.2 + 0.4 * ((i * 37) % 5) / 5, (-0.875 + i * 0.25, 0, 1.6), "saelith_timber", 7)
    for z in (1.0, 2.4): box(f"rail{z}", (2.0, 0.12, 0.15), (0, 0.15, z), "saelith_timber")
def s_corner():        cyl("post", 0.35, 4.0, (0, 0, 2.0), "saelith_timber", 10); cyl("cap", 0.0, 0.6, (0, 0, 4.3), "saelith_timber", 10, r2=0.0) if False else None
def s_gate():
    for sx in (-1, 1): cyl(f"post{sx}", 0.4, 5.0, (sx * 2.0, 0, 2.5), "saelith_timber", 10); cyl(f"top{sx}", 0.6, 0.8, (sx * 2.0, 0, 5.3), "saelith_dome", 10, r2=0.05)
    box("beam", (4.6, 0.4, 0.4), (0, 0, 4.6), "saelith_timber"); box("banner", (1.0, 0.05, 2.0), (0, -0.3, 3.4), "saelith_cloth")
    for sx in (-1, 1): box(f"door{sx}", (1.8, 0.12, 3.2), (sx * 0.95, 0, 1.6), "saelith_timber")
def s_watchtower():
    for sx in (-1, 1):
        for sy in (-1, 1): cyl(f"leg{sx}{sy}", 0.15, 8.0, (sx * 1.0, sy * 1.0, 4.0), "saelith_timber", 6)
    box("deck", (3.0, 3.0, 0.25), (0, 0, 8.0), "saelith_timber"); box("hut", (2.2, 2.2, 1.6), (0, 0, 8.9), "saelith_plaster")
    roof("roof", 2.4, 2.4, 1.4, (0, 0, 9.7), "saelith_thatch", 0.3); box("ladder", (0.5, 0.1, 8.0), (0, -1.2, 4.0), "saelith_timber", rot=(0.12, 0, 0))
def s_stilt_house():
    for sx in (-1.5, 1.5):
        for sy in (-1.5, 1.5): cyl(f"stilt{sx}{sy}", 0.14, 2.0, (sx, sy, 1.0), "saelith_timber", 6)
    box("floor", (4.0, 4.0, 0.2), (0, 0, 2.0), "saelith_timber"); box("walls", (3.6, 3.6, 2.4), (0, 0, 3.3), "saelith_plaster")
    roof("roof", 3.6, 3.6, 2.0, (0, 0, 4.5), "saelith_thatch", 0.4); box("door", (0.9, 0.12, 1.9), (0, -1.82, 3.05), "saelith_timber")
    box("steps", (0.9, 1.2, 0.1), (0, -2.6, 1.0), "saelith_timber", rot=(0.7, 0, 0))
def s_dome_house():   cyl("drum", 2.0, 2.6, (0, 0, 1.3), "saelith_riverstone", 16); dome("dome", 2.0, (0, 0, 2.6), "saelith_dome", 16); box("door", (1.0, 0.2, 2.0), (0, -1.98, 1.0), "saelith_timber")
def s_river_palace():
    box("base", (10.0, 8.0, 1.0), (0, 0, 0.5), "saelith_riverstone"); box("hall", (7.0, 5.0, 4.5), (0, 0, 3.25), "saelith_plaster")
    dome("dome_main", 3.0, (0, 0, 5.5), "saelith_dome", 16); cyl("drum_main", 3.0, 0.6, (0, 0, 5.8), "saelith_riverstone", 16)
    for sx in (-1, 1): cyl(f"tower{sx}", 1.0, 7.0, (sx * 4.2, -2.8, 3.5), "saelith_riverstone", 12); dome(f"td{sx}", 1.0, (sx * 4.2, -2.8, 7.0), "saelith_dome", 12)
    for i in range(6): cyl(f"col{i}", 0.25, 3.5, (-3.0 + i * 1.2, -3.0, 2.75), "saelith_riverstone", 8)
    box("banner", (1.2, 0.05, 2.6), (0, -2.55, 3.6), "saelith_cloth")
def s_stables():
    box("barn", (8.0, 4.0, 2.8), (0, 0, 1.4), "saelith_timber"); roof("roof", 8.0, 4.0, 2.0, (0, 0, 2.8), "saelith_thatch", 0.5)
    for i in range(4): box(f"stall{i}", (1.6, 0.1, 1.2), (-3.0 + i * 2.0, -2.02, 0.6), "saelith_timber")
def s_reed_farm():
    box("water", (6.0, 6.0, 0.1), (0, 0, 0.0), "saelith_riverstone")
    random.seed(4)
    for i in range(40): cyl(f"reed{i}", 0.05, 1.6 + random.random(), (random.uniform(-2.7, 2.7), random.uniform(-2.7, 2.7), 0.9), "saelith_thatch", 4)

PIECES = {"varrow_wall": v_wall, "varrow_wall_corner": v_corner, "varrow_gate": v_gate, "varrow_tower": v_tower, "varrow_house": v_house,
          "varrow_forge_palace": v_forge_palace, "varrow_chain_bridge": v_bridge, "varrow_barracks": v_barracks, "varrow_farm_plot": v_farm,
          "saelith_palisade": s_wall, "saelith_palisade_corner": s_corner, "saelith_gate": s_gate, "saelith_watchtower": s_watchtower,
          "saelith_stilt_house": s_stilt_house, "saelith_dome_house": s_dome_house, "saelith_river_palace": s_river_palace, "saelith_stables": s_stables,
          "saelith_reed_farm": s_reed_farm}

def damage(burned):
    """knock chunks out of walls and roofs (random boxes), drop rubble; burned also swaps to the _burned textures"""
    random.seed(11)
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    lo = Vector((min(min((o.matrix_world @ Vector(c)).x for c in o.bound_box) for o in obs), min(min((o.matrix_world @ Vector(c)).y for c in o.bound_box) for o in obs), 0))
    hi = Vector((max(max((o.matrix_world @ Vector(c)).x for c in o.bound_box) for o in obs), max(max((o.matrix_world @ Vector(c)).y for c in o.bound_box) for o in obs), max(max((o.matrix_world @ Vector(c)).z for c in o.bound_box) for o in obs)))
    cutters = []
    for i in range(3):
        c = Vector((random.uniform(lo.x, hi.x), random.uniform(lo.y, hi.y), random.uniform(hi.z * 0.45, hi.z)))
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=random.uniform(0.6, 1.3), location=c); cutters.append(bpy.context.object)
    for o in obs:
        if len(o.data.polygons) > 400: continue
        for c in cutters:
            b = o.modifiers.new("cut", "BOOLEAN"); b.object = c; b.operation = "DIFFERENCE"; b.solver = "EXACT"
            bpy.context.view_layer.objects.active = o
            try: bpy.ops.object.modifier_apply(modifier="cut")
            except Exception: o.modifiers.remove(b)
    for c in cutters: bpy.data.objects.remove(c)
    for i in range(10):
        m = obs[0].data.materials[0].name if obs[0].data.materials else "varrow_basalt"
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=random.uniform(0.15, 0.4), location=(random.uniform(lo.x, hi.x), random.uniform(lo.y - 0.6, hi.y + 0.6), 0.1))
        r = bpy.context.object; r.data.materials.append(mat(m))
    if burned:
        for o in bpy.context.scene.objects:
            if o.type == "MESH":
                for i, ms in enumerate(o.data.materials):
                    if ms and not ms.name.endswith("_burned") and not ms.name.endswith("_cloth"): o.data.materials[i] = mat(ms.name + "_burned")

if __name__ == "__main__":
    for name, fn in PIECES.items():
        for state in ("intact", "damaged", "burned"):
            reset(); fn()
            if state != "intact": damage(state == "burned")
            for o in bpy.context.scene.objects: o.select_set(o.type == "MESH")
            bpy.context.view_layer.objects.active = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
            bpy.ops.object.join(); ob = bpy.context.object; ob.name = f"{name}_{state}"
            tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
            if tris > 1900:
                d = ob.modifiers.new("d", "DECIMATE"); d.ratio = 1900 / tris; bpy.ops.object.modifier_apply(modifier="d")
            bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}_{state}.glb", export_format="GLB", use_selection=True, export_materials="EXPORT")
            print(name, state, sum(len(p.vertices) - 2 for p in ob.data.polygons), "tris", flush=True)
