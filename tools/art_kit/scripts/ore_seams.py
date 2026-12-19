"""Gate ore seams, built in Blender: 6 ores x 3 states (full, half, spent) -> assets/models/gate/ore/<ore>_<state>.glb (+ _potato.glb).
Rock ~1.1 m wide, 0.9 m tall, base at y=0. One mesh, one material; veins + nuggets glow in the ore's colour (emission map)."""
import bpy, bmesh, sys, os, math, numpy as np, cv2
from mathutils import Vector, noise
OUT = "/home/claude/godot_pack/assets/models/gate/ore"; os.makedirs(OUT, exist_ok=True); TMP = "/tmp/ore"; os.makedirs(TMP, exist_ok=True)
ORES = {"iron": ("#c8703a", 1.2), "silver": ("#dfe6f0", 1.4), "mithril": ("#7fe0e8", 2.2), "runestone": ("#5a6cff", 3.0), "adamant": ("#2fbf6a", 2.4), "starmetal": ("#d8b8ff", 3.2)}
STATES = {"full": dict(zs=1.0, bites=0, nug=9, vein=0.040, rubble=0), "half": dict(zs=0.86, bites=3, nug=4, vein=0.024, rubble=4), "spent": dict(zs=0.5, bites=5, nug=1, vein=0.010, rubble=9)}
def hexc(h): return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255
def rock(name, rad, seed, sub=4, rough=0.22, facets=0.25):
    me = bpy.data.meshes.new(name); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    for v in bm.verts:
        p = v.co.normalized(); n = noise.noise(p * 1.3 + Vector((seed, 0, 0))) * rough + noise.noise(p * 3.1 + Vector((0, seed, 0))) * rough * 0.4
        c = noise.cell(p * 2.2 + Vector((0, 0, seed))) * facets * 0.35                   # chiselled steps
        v.co = Vector((p.x * rad[0], p.y * rad[1], p.z * rad[2])) * (1 + n + c)
    bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); return o
def apply(o, m):
    bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier=m.name)
def build(state):
    P = STATES[state]; rng = np.random.default_rng({"full": 3, "half": 5, "spent": 8}[state])
    body = rock("seam", (0.49, 0.38, 0.50 * P["zs"]), 1.7)
    body.location = (0, 0, 0.36 * P["zs"])
    for i in range(P["bites"]):                                                        # pick-axe bites out of the rock
        a = rng.uniform(0, 2 * math.pi); r = rng.uniform(0.2, 0.3); cut = rock(f"cut{i}", (r, r, r), 9.0 + i, sub=2, rough=0.3)
        cut.location = (0.52 * math.cos(a), 0.4 * math.sin(a) * 0.9, (0.3 + 0.5 * rng.random()) * P["zs"] + 0.1)
        m = body.modifiers.new("b", "BOOLEAN"); m.operation = "DIFFERENCE"; m.object = cut; m.solver = "EXACT"; apply(body, m); bpy.data.objects.remove(cut)
    bpy.context.view_layer.update()
    # flatten the base onto the floor
    me = body.data; M = body.matrix_world
    for v in me.vertices:
        w = M @ v.co
        if w.z < 0.0: w.z = 0.0; v.co = M.inverted() @ w
    m = body.modifiers.new("d", "DECIMATE"); m.ratio = 1400 / max(len(me.polygons), 1); apply(body, m)
    col = body.data.color_attributes.new("ore", "FLOAT_COLOR", "POINT")
    for d in col.data: d.color = (0, 0, 0, 1)
    parts = [body]
    dg = bpy.context.evaluated_depsgraph_get()
    def surface(a, zf):
        org = Vector((1.5 * math.cos(a), 1.5 * math.sin(a), zf)); hit, loc, nor, _ = body.ray_cast(body.matrix_world.inverted() @ org, (Vector((0, 0, zf * 0.8)) - org).normalized())
        return (body.matrix_world @ loc, nor) if hit else (None, None)
    for i in range(P["nug"]):                                                          # ore nuggets set into the face
        loc, nor = surface(rng.uniform(0, 2 * math.pi), rng.uniform(0.15, 0.75) * P["zs"])
        if loc is None: continue
        s = rng.uniform(0.05, 0.1); n = rock(f"nug{i}", (s, s * rng.uniform(0.7, 1.1), s * rng.uniform(0.8, 1.4)), 20.0 + i, sub=1, rough=0.35, facets=0.6)
        n.location = loc - nor * s * 0.25; n.rotation_euler = rng.uniform(0, 3, 3)
        c = n.data.color_attributes.new("ore", "FLOAT_COLOR", "POINT")
        for d in c.data: d.color = (1, 1, 1, 1)
        parts.append(n)
    for i in range(P["rubble"]):                                                       # broken rock lying around the base
        a = rng.uniform(0, 2 * math.pi); s = rng.uniform(0.04, 0.09); r = rock(f"rub{i}", (s, s * 0.8, s * 0.6), 40.0 + i, sub=1, rough=0.4)
        r.location = (rng.uniform(0.5, 0.68) * math.cos(a), rng.uniform(0.42, 0.55) * math.sin(a), s * 0.4); r.rotation_euler = (0, 0, rng.uniform(0, 3))
        c = r.data.color_attributes.new("ore", "FLOAT_COLOR", "POINT"); v_ = 1.0 if i % 4 == 0 else 0.0
        for d in c.data: d.color = (v_, v_, v_, 1)
        parts.append(r)
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts: p.select_set(True)
    bpy.context.view_layer.objects.active = body; bpy.ops.object.join(); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for p in body.data.polygons: p.use_smooth = False
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02); bpy.ops.object.mode_set(mode="OBJECT")
    return body
def bake_mat(o, state):
    """procedural rock + vein mask, baked to images"""
    P = STATES[state]; mat = bpy.data.materials.new("bake"); mat.use_nodes = True; nt = mat.node_tree; N = nt.nodes; L = nt.links; N.clear()
    out = N.new("ShaderNodeOutputMaterial"); em = N.new("ShaderNodeEmission"); L.new(em.outputs[0], out.inputs[0])
    tc = N.new("ShaderNodeTexCoord"); no1 = N.new("ShaderNodeTexNoise"); no1.inputs["Scale"].default_value = 6; no1.inputs["Detail"].default_value = 8; no1.inputs["Roughness"].default_value = 0.65
    L.new(tc.outputs["Object"], no1.inputs["Vector"])
    vo = N.new("ShaderNodeTexVoronoi"); vo.feature = "DISTANCE_TO_EDGE"; vo.inputs["Scale"].default_value = 4.2; 
    warp = N.new("ShaderNodeVectorMath"); warp.operation = "ADD"; sc = N.new("ShaderNodeVectorMath"); sc.operation = "SCALE"; sc.inputs["Scale"].default_value = 0.35
    L.new(no1.outputs["Color"], sc.inputs[0]); L.new(tc.outputs["Object"], warp.inputs[0]); L.new(sc.outputs[0], warp.inputs[1]); L.new(warp.outputs[0], vo.inputs["Vector"])
    vein = N.new("ShaderNodeMapRange"); vein.inputs["From Min"].default_value = P["vein"]; vein.inputs["From Max"].default_value = P["vein"] * 0.35; vein.inputs["To Min"].default_value = 0; vein.inputs["To Max"].default_value = 1
    L.new(vo.outputs["Distance"], vein.inputs["Value"])
    no2 = N.new("ShaderNodeTexNoise"); no2.inputs["Scale"].default_value = 1.6; L.new(tc.outputs["Object"], no2.inputs["Vector"])                # veins come in patches
    patch = N.new("ShaderNodeMapRange"); patch.inputs["From Min"].default_value = 0.42 if state != "spent" else 0.55; patch.inputs["From Max"].default_value = 0.6 if state != "spent" else 0.7
    L.new(no2.outputs["Fac"], patch.inputs["Value"]); mul = N.new("ShaderNodeMath"); mul.operation = "MULTIPLY"; L.new(vein.outputs[0], mul.inputs[0]); L.new(patch.outputs[0], mul.inputs[1])
    vc = N.new("ShaderNodeVertexColor"); vc.layer_name = "ore"; mx = N.new("ShaderNodeMath"); mx.operation = "MAXIMUM"; L.new(mul.outputs[0], mx.inputs[0]); L.new(vc.outputs["Color"], mx.inputs[1])
    # rock colour: worn grey-brown stone, darker in cracks, dusty on top
    ramp = N.new("ShaderNodeValToRGB"); ramp.color_ramp.elements[0].color = (0.035, 0.032, 0.03, 1); ramp.color_ramp.elements[1].color = (0.19, 0.175, 0.16, 1); L.new(no1.outputs["Fac"], ramp.inputs[0])
    crack = N.new("ShaderNodeMapRange"); crack.inputs["From Min"].default_value = 0.0; crack.inputs["From Max"].default_value = 0.09; crack.inputs["To Min"].default_value = 0.45; crack.inputs["To Max"].default_value = 1.0
    L.new(vo.outputs["Distance"], crack.inputs["Value"]); rk = N.new("ShaderNodeMixRGB"); rk.blend_type = "MULTIPLY"; rk.inputs[0].default_value = 1; L.new(ramp.outputs[0], rk.inputs[1]); L.new(crack.outputs[0], rk.inputs[2])
    img = {}
    def bake(name, sock, kind="EMIT", size=1024):
        im = bpy.data.images.new(name, size, size, alpha=False, float_buffer=(kind != "NORMAL")); tn = N.new("ShaderNodeTexImage"); tn.image = im; N.active = tn
        if kind == "EMIT":
            for l in list(em.inputs[0].links): L.remove(l)
            L.new(sock, em.inputs[0]); bpy.ops.object.bake(type="EMIT", margin=8)
        else: bpy.ops.object.bake(type="NORMAL", margin=8)
        a = np.array(im.pixels[:], np.float32).reshape(size, size, 4)[::-1]; N.remove(tn); bpy.data.images.remove(im); return a
    o.data.materials.clear(); o.data.materials.append(mat)
    S = bpy.context.scene; S.render.engine = "CYCLES"; S.cycles.samples = 4; S.cycles.use_denoising = False
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    rockc = bake("rock", rk.outputs[0])[..., :3]; mask = bake("mask", mx.outputs[0])[..., 0]
    # normal: bump from the noise + cracks through a Principled shader
    N.remove(em); bs = N.new("ShaderNodeBsdfPrincipled"); L.new(bs.outputs[0], out.inputs[0]); bump = N.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.6; bump.inputs["Distance"].default_value = 0.02
    hsum = N.new("ShaderNodeMath"); hsum.operation = "ADD"; L.new(no1.outputs["Fac"], hsum.inputs[0]); L.new(crack.outputs[0], hsum.inputs[1]); L.new(hsum.outputs[0], bump.inputs["Height"]); L.new(bump.outputs[0], bs.inputs["Normal"])
    nrm = bake("nrm", None, "NORMAL")[..., :3]
    return rockc, np.clip(mask, 0, 1), nrm
def lin2srgb(a): a = np.clip(a, 0, 1); return np.where(a < 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)
def final_mat(o, alb, emi, nrm, energy, potato=False):
    mat = bpy.data.materials.new("ore_seam"); mat.use_nodes = True; nt = mat.node_tree; bs = nt.nodes["Principled BSDF"]; bs.inputs["Roughness"].default_value = 0.82
    def tex(path, cs, sock):
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(path); t.image.colorspace_settings.name = cs; return t
    t = tex(alb, "sRGB", None); nt.links.new(t.outputs[0], bs.inputs["Base Color"])
    if not potato:
        t = tex(emi, "sRGB", None); nt.links.new(t.outputs[0], bs.inputs["Emission Color"]); bs.inputs["Emission Strength"].default_value = energy
        t = tex(nrm, "Non-Color", None); nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(t.outputs[0], nm.inputs["Color"]); nt.links.new(nm.outputs[0], bs.inputs["Normal"])
    o.data.materials.clear(); o.data.materials.append(mat)
for state in STATES:
    bpy.ops.wm.read_factory_settings(use_empty=True); o = build(state); rockc, mask, nrm = bake_mat(o, state)
    cv2.imwrite(f"{TMP}/{state}_n.png", (nrm[..., ::-1] * 255).clip(0, 255).astype(np.uint8))
    d = o.dimensions; print("ORE", state, len(o.data.polygons), "tris", [round(x, 2) for x in d], flush=True)
    for ore, (hx, energy) in ORES.items():
        c = hexc(hx); m = mask[..., None]; glowm = cv2.GaussianBlur(mask, (0, 0), 2.0)[..., None]
        alb = lin2srgb(rockc) * (1 - m) + (c * 0.95) * m + c * glowm * 0.12          # a little colour bleeding around the veins
        emi = c * (m * 0.9 + glowm * 0.25)
        pa, pe = f"{TMP}/{ore}_{state}_a.png", f"{TMP}/{ore}_{state}_e.png"
        cv2.imwrite(pa, (alb[..., ::-1] * 255).clip(0, 255).astype(np.uint8)); cv2.imwrite(pe, (emi[..., ::-1] * 255).clip(0, 255).astype(np.uint8))
        o.name = f"ore_{ore}_{state}"; final_mat(o, pa, pe, f"{TMP}/{state}_n.png", energy)
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=f"{OUT}/{ore}_{state}.glb", export_format="GLB", use_selection=True, export_yup=True, export_image_format="JPEG", export_jpeg_quality=90, export_materials="EXPORT")
    # potato: light mesh, 256 px colour with the veins painted bright, no glow or normal map
    m_ = o.modifiers.new("d", "DECIMATE"); m_.ratio = 0.3; bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier="d")
    for ore, (hx, energy) in ORES.items():
        a = cv2.imread(f"{TMP}/{ore}_{state}_a.png").astype(np.float32); e = cv2.imread(f"{TMP}/{ore}_{state}_e.png").astype(np.float32)
        pp = f"{TMP}/{ore}_{state}_p.png"; cv2.imwrite(pp, cv2.resize(np.clip(a + e * 0.6, 0, 255).astype(np.uint8), (256, 256), interpolation=cv2.INTER_AREA))
        o.name = f"ore_{ore}_{state}_potato"; final_mat(o, pp, None, None, 0, potato=True)
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=f"{OUT}/{ore}_{state}_potato.glb", export_format="GLB", use_selection=True, export_yup=True, export_image_format="JPEG", export_jpeg_quality=88, export_materials="EXPORT")
print("OREDONE")
