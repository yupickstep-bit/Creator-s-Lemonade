"""Render old box models next to the new ones, shaded the way the game does:
trees: bark l x1.55 x vertex colour where the vertex colour is reddish, leaf texture x vertex colour elsewhere;
cactus: cactus l x vertex colour x1.5; crystal: crystal l x vertex colour x1.35 plus glow.
Usage: bl/bin/python preview_models.py -- SET(trees|cc) OUT"""
import bpy, sys, math, json, base64, array
A = sys.argv[sys.argv.index("--") + 1:]; which, out = A[0], A[1]; NIGHT = len(A) > 2
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene
M = json.load(open("/home/claude/nature_meshes.json"))
NEW, OLD = "/home/claude/tex_new", "/home/claude/tex_orig"

def hexc(h, k=1.0):
    h = h.lstrip("#"); return [int(h[i:i + 2], 16) / 255 * k for i in (0, 2, 4)]

def mesh_from(P, U, C, name, loc):
    me = bpy.data.meshes.new(name); n = len(P) // 3
    verts = [(P[i * 3], -P[i * 3 + 2], P[i * 3 + 1]) for i in range(n)]
    me.from_pydata(verts, [], [(i, i + 1, i + 2) for i in range(0, n, 3)])
    uv = me.uv_layers.new(name="UV"); ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for i, l in enumerate(me.loops):
        v = l.vertex_index; uv.data[i].uv = (U[v * 2], U[v * 2 + 1]); ca.data[i].color = (C[v * 3], C[v * 3 + 1], C[v * 3 + 2], 1)
    me.update(); o = bpy.data.objects.new(name, me); S.collection.objects.link(o); o.location = loc
    for p in me.polygons: p.use_smooth = True
    return o

def dec(s): return list(array.array("f", base64.b64decode(s)))

def tbox(w, h, d, x, y, z, c, rz=0, rx=0, ry=0, top=None):
    """the game's box: returns (P, U, C) in game space (Y up)"""
    import mathutils
    hw, hh, hd = w / 2, h / 2, d / 2
    faces = [((1, 0, 0), [(hw, -hh, hd), (hw, -hh, -hd), (hw, hh, -hd), (hw, hh, hd)], (d, h)), ((-1, 0, 0), [(-hw, -hh, -hd), (-hw, -hh, hd), (-hw, hh, hd), (-hw, hh, -hd)], (d, h)),
             ((0, 1, 0), [(-hw, hh, hd), (hw, hh, hd), (hw, hh, -hd), (-hw, hh, -hd)], (w, d)), ((0, -1, 0), [(-hw, -hh, -hd), (hw, -hh, -hd), (hw, -hh, hd), (-hw, -hh, hd)], (w, d)),
             ((0, 0, 1), [(-hw, -hh, hd), (hw, -hh, hd), (hw, hh, hd), (-hw, hh, hd)], (w, h)), ((0, 0, -1), [(hw, -hh, -hd), (-hw, -hh, -hd), (-hw, hh, -hd), (hw, hh, -hd)], (w, h))]
    R = mathutils.Euler((rx, ry, rz), "XYZ").to_matrix()
    P, U, C = [], [], []
    cc, tc = hexc(c), hexc(top) if top else None
    for nrm, q, (a, b) in faces:
        ny = (R @ mathutils.Vector(nrm)).y
        k = tc if (tc and ny > .5) else cc
        v = 1.3 * (1.06 if ny > .5 else .62 if ny < -.5 else .9)
        uvq = [(0, 0), (1, 0), (1, 1), (0, 1)]
        for i in (0, 1, 2, 0, 2, 3):
            p = R @ mathutils.Vector(q[i]); P += [p.x + x, p.y + y, p.z + z]
            U += [uvq[i][0] * max(w, d) * 1.6, uvq[i][1] * h * 1.6]; C += [k[0] * v, k[1] * v, k[2] * v]
    return P, U, C

def merge(L):
    P, U, C = [], [], []
    for p, u, c in L: P += p; U += u; C += c
    return P, U, C

def mat_tree(d, leaf_dir):
    m = bpy.data.materials.new("tree" + d); m.use_nodes = True; nt = m.node_tree; N = nt.nodes; L = nt.links
    for x in list(N): N.remove(x)
    out_ = N.new("ShaderNodeOutputMaterial"); df = N.new("ShaderNodeBsdfDiffuse"); L.new(df.outputs[0], out_.inputs[0])
    col = N.new("ShaderNodeVertexColor"); col.layer_name = "Col"
    bark = N.new("ShaderNodeTexImage"); bark.image = bpy.data.images.load(f"{d}/nature/bark/l.webp")
    leaf = N.new("ShaderNodeTexImage"); leaf.image = bpy.data.images.load(f"{leaf_dir}/blender/tex/leaf/c.webp")
    sep = N.new("ShaderNodeSeparateColor"); L.new(col.outputs["Color"], sep.inputs[0])
    gt = N.new("ShaderNodeMath"); gt.operation = "MULTIPLY"; gt.inputs[1].default_value = 1.02; L.new(sep.outputs[1], gt.inputs[0])
    cmp = N.new("ShaderNodeMath"); cmp.operation = "GREATER_THAN"; L.new(sep.outputs[0], cmp.inputs[0]); L.new(gt.outputs[0], cmp.inputs[1])
    bk = N.new("ShaderNodeMix"); bk.data_type = "RGBA"; bk.blend_type = "MULTIPLY"; bk.inputs[0].default_value = 1
    L.new(bark.outputs["Color"], bk.inputs[6]); bk.inputs[7].default_value = (1.55, 1.55, 1.55, 1)
    sel = N.new("ShaderNodeMix"); sel.data_type = "RGBA"; L.new(cmp.outputs[0], sel.inputs[0]); L.new(leaf.outputs["Color"], sel.inputs[6]); L.new(bk.outputs[2], sel.inputs[7])
    uvn = N.new("ShaderNodeUVMap"); sepu = N.new("ShaderNodeSeparateXYZ"); L.new(uvn.outputs[0], sepu.inputs[0])
    isc = N.new("ShaderNodeMath"); isc.operation = "GREATER_THAN"; isc.inputs[1].default_value = 50; L.new(sepu.outputs[0], isc.inputs[0])
    card = N.new("ShaderNodeTexImage"); card.image = bpy.data.images.load(f"{d}/nature/leafcard/c.webp") if __import__("os").path.exists(f"{d}/nature/leafcard/c.webp") else leaf.image
    sel2 = N.new("ShaderNodeMix"); sel2.data_type = "RGBA"; L.new(isc.outputs[0], sel2.inputs[0]); L.new(sel.outputs[2], sel2.inputs[6]); L.new(card.outputs["Color"], sel2.inputs[7])
    mul = N.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 1
    L.new(sel2.outputs[2], mul.inputs[6]); L.new(col.outputs["Color"], mul.inputs[7]); L.new(mul.outputs[2], df.inputs["Color"])
    # alpha cut on cards
    a1 = N.new("ShaderNodeMath"); a1.operation = "SUBTRACT"; a1.inputs[0].default_value = 1; L.new(isc.outputs[0], a1.inputs[1])
    a2 = N.new("ShaderNodeMath"); a2.operation = "GREATER_THAN"; a2.inputs[1].default_value = 0.5; L.new(card.outputs["Alpha"], a2.inputs[0])
    a3 = N.new("ShaderNodeMath"); a3.operation = "MAXIMUM"; L.new(a1.outputs[0], a3.inputs[0]); L.new(a2.outputs[0], a3.inputs[1])
    tr = N.new("ShaderNodeBsdfTransparent"); mx = N.new("ShaderNodeMixShader")
    L.new(a3.outputs[0], mx.inputs[0]); L.new(tr.outputs[0], mx.inputs[1]); L.new(df.outputs[0], mx.inputs[2]); L.new(mx.outputs[0], out_.inputs[0])
    return m

def mat_simple(d, key, boost, glow=False):
    m = bpy.data.materials.new(key + d); m.use_nodes = True; nt = m.node_tree; N = nt.nodes; L = nt.links; b = N["Principled BSDF"]
    b.inputs["Roughness"].default_value = 0.85; b.inputs["Specular IOR Level"].default_value = 0.2
    col = N.new("ShaderNodeVertexColor"); col.layer_name = "Col"
    t = N.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(f"{d}/nature/{key}/l.webp")
    mul = N.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 1
    L.new(t.outputs["Color"], mul.inputs[6]); L.new(col.outputs["Color"], mul.inputs[7])
    k = N.new("ShaderNodeMix"); k.data_type = "RGBA"; k.blend_type = "MULTIPLY"; k.inputs[0].default_value = 1; k.inputs[7].default_value = (boost, boost, boost, 1)
    L.new(mul.outputs[2], k.inputs[6]); L.new(k.outputs[2], b.inputs["Base Color"])
    if glow:
        g = N.new("ShaderNodeTexImage"); g.image = bpy.data.images.load(f"{d}/nature/{key}/g.webp")
        gm = N.new("ShaderNodeMix"); gm.data_type = "RGBA"; gm.blend_type = "MULTIPLY"; gm.inputs[0].default_value = 1
        L.new(g.outputs["Color"], gm.inputs[6]); L.new(col.outputs["Color"], gm.inputs[7])
        L.new(gm.outputs[2], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 6.0
    return m

def new_mesh(key, extra=None):
    D = M[key]; P, U, C = dec(D["p"]), dec(D["uv"]), dec(D["c"])
    if extra: p2, u2, c2 = merge(extra); P += p2; U += u2; C += c2
    return P, U, C

objs = []
if which == "trees":
    CAN = {"oak": [tbox(1.7, 1.1, 1.7, 0, 2.1, 0, '#3a7a2a', top='#4a9a34'), tbox(1.1, .6, 1.1, .05, 2.9, -.05, '#428a30', top='#58ac3e'), tbox(.8, .7, .8, .75, 1.75, .35, '#346e26'), tbox(.7, .6, .7, -.6, 1.85, -.5, '#346e26')],
           "bigoak": [tbox(2.5, 1.4, 2.5, 0, 2.9, 0, '#24581c', top='#2f7024'), tbox(1.7, .9, 1.7, .1, 4, -.1, '#2a6420', top='#3a8a2e'), tbox(1.1, .9, 1.1, 1.25, 2.4, .6, '#1e4e18'), tbox(1, .8, 1, -1.2, 2.5, -.7, '#1e4e18')],
           "pine": [tbox(w, .6, w, 0, y, 0, '#3a7058' if i % 2 else '#2e664c', top='#eef4fa', ry=i * .4) for i, (w, y) in enumerate([[1.9, 1.4], [1.5, 2], [1.1, 2.6], [.7, 3.2]])] + [tbox(.3, .5, .3, 0, 3.7, 0, '#24503c', top='#ffffff')],
           "dead": [tbox(.1, .5, .1, .62, 2.75, 0, '#ff6a20', rz=-.3)]}
    OLDT = {"oak": [tbox(.3, 1.7, .3, 0, .85, 0, '#5a3a20')], "bigoak": [tbox(.5, 2.3, .5, 0, 1.15, 0, '#4a2e18'), tbox(.25, .8, .25, .5, 1.7, 0, '#4a2e18', rz=-.7)],
            "pine": [tbox(.26, 1.3, .26, 0, .65, 0, '#4a3020')], "dead": [tbox(.32, 2.8, .32, 0, 1.4, 0, '#241614'), tbox(.14, 1.2, .14, .42, 2.2, 0, '#241614', rz=-.8), tbox(.14, 1, .14, -.38, 1.7, 0, '#241614', rz=.75), tbox(.12, .9, .12, 0, 2.5, .35, '#241614', rx=.8)]}
    mo, mn = mat_tree(OLD, OLD), mat_tree(NEW, NEW)
    for i, k in enumerate(("oak", "bigoak", "pine", "dead")):
        x = (i - 1.5) * 4.6
        o = mesh_from(*merge(OLDT[k] + CAN[k]), "old" + k, (x - 1.15, 0, 0)); o.data.materials.append(mo)
        o = mesh_from(*(new_mesh("tree_" + k) if k != "dead" else new_mesh("trunk_dead", CAN["dead"])), "new" + k, (x + 1.15, 0, 0)); o.data.materials.append(mn)
    cam = ((0, -21, 3.2), 34, (math.radians(84), 0, 0)); res = (1600, 620)
elif which == "props":
    mo, mn = mat_tree(OLD, OLD), mat_tree(NEW, NEW)
    def rockmat(d):
        m = bpy.data.materials.new("rock" + d); m.use_nodes = True; nt = m.node_tree; N = nt.nodes; L = nt.links; b = N["Principled BSDF"]
        col = N.new("ShaderNodeVertexColor"); col.layer_name = "Col"; t = N.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(f"{d}/blender/tex/rock/c.webp")
        mul = N.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 1
        L.new(t.outputs["Color"], mul.inputs[6]); L.new(col.outputs["Color"], mul.inputs[7])
        k = N.new("ShaderNodeMix"); k.data_type = "RGBA"; k.blend_type = "MULTIPLY"; k.inputs[0].default_value = 1; k.inputs[7].default_value = (0.62, 0.58, 0.52, 1)
        L.new(mul.outputs[2], k.inputs[6]); L.new(k.outputs[2], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = 0.9; return m
    ro, rn = rockmat(OLD), rockmat(NEW)
    OLDP = {"pine": ([tbox(.26, 1.3, .26, 0, .65, 0, '#4a3020')] + [tbox(w, .6, w, 0, y, 0, '#3a7058' if i % 2 else '#2e664c', top='#eef4fa', ry=i * .4) for i, (w, y) in enumerate([[1.9, 1.4], [1.5, 2], [1.1, 2.6], [.7, 3.2]])] + [tbox(.3, .5, .3, 0, 3.7, 0, '#24503c', top='#ffffff')], mo),
            "rock": ([tbox(.95, .5, .85, 0, .25, 0, '#b4b4b6', top='#c6c6c8'), tbox(.62, .42, .6, .08, .68, -.05, '#a8a8aa', ry=.5, top='#c0c0c2'), tbox(.45, .35, .5, -.38, .2, .3, '#9c9c9e', ry=.3), tbox(.35, .28, .38, .4, .16, .36, '#a4a4a6', ry=.9)], ro),
            "bush": ([tbox(.72, .5, .72, 0, .25, 0, '#c4ccc0', top='#e4ece0'), tbox(.5, .42, .5, .24, .48, .08, '#bcc4b8', top='#dce4d8', ry=.4), tbox(.46, .36, .46, -.26, .36, -.14, '#c0c8bc', top='#d8e0d4', ry=.8), tbox(.36, .3, .36, .06, .62, -.22, '#c8d0c4', top='#e8f0e4', ry=.2)], mo),
            "log": ([tbox(1.25, .26, .26, 0, .13, 0, '#d8c4a8'), tbox(.04, .27, .27, .63, .13, 0, '#f0e0c0'), tbox(.04, .27, .27, -.63, .13, 0, '#f0e0c0'), tbox(.08, .22, .08, .2, .32, .05, '#c8b498', rz=.4), tbox(.3, .04, .24, -.2, .27, 0, '#8aa860')], mo),
            "peb": ([tbox(.3, .16, .26, 0, .08, 0, '#d4d4d4', top='#ececec'), tbox(.2, .12, .18, .22, .06, .12, '#c8c8c8', ry=.6, top='#e0e0e0'), tbox(.16, .1, .16, -.18, .05, -.1, '#cccccc', ry=.3)], ro)}
    TINT = {"bush": (0.45, 0.6, 0.35), "log": (0.6, 0.5, 0.4)}
    xs = {"pine": -5.2, "rock": -2.0, "bush": 0.6, "log": 3.1, "peb": 5.6}
    for k, (boxes, om) in OLDP.items():
        o = mesh_from(*merge(boxes), "o" + k, (xs[k] - 0.75 if k != "pine" else xs[k] - 1.1, 0, 0)); o.data.materials.append(om)
        o2 = mesh_from(*new_mesh("tree_pine" if k == "pine" else k), "n" + k, (xs[k] + 0.75 if k != "pine" else xs[k] + 1.1, 0, 0)); o2.data.materials.append(mn if om is mo else rn)
        if k in TINT:
            for ob in (o, o2):
                for i, l in enumerate(ob.data.color_attributes["Col"].data): c = l.color; l.color = (c[0] * TINT[k][0], c[1] * TINT[k][1], c[2] * TINT[k][2], 1)
    cam = ((0, -14.5, 2.4), 32, (math.radians(83), 0, 0)); res = (1600, 680)
else:
    G, Lc = '#3e8a3a', '#56a84a'
    OLDC = [tbox(.42, 2.6, .42, 0, 1.3, 0, G, top=Lc), tbox(.28, .9, .28, .42, 1.25, 0, G, rz=1.5708), tbox(.28, 1, .28, .62, 1.75, 0, G, top=Lc), tbox(.26, .7, .26, -.4, 1.6, 0, G, rz=1.5708), tbox(.26, .8, .26, -.6, 2, 0, G, top=Lc), tbox(.12, .12, .12, 0, 2.66, 0, '#ff6a8a')]
    OLDX = [tbox(.55, 3, .55, 0, 1.5, 0, '#a8e8ff', ry=.78, top='#e8faff'), tbox(.4, 1.9, .4, -.5, .95, .25, '#c8b0ff', ry=.5, rz=.25, top='#f0e8ff'), tbox(.38, 2.2, .38, .5, 1.1, -.2, '#fff0b0', ry=.3, rz=-.22, top='#fffbe0')]
    o = mesh_from(*merge(OLDC), "oc", (-4.2, 0, 0)); o.data.materials.append(mat_simple(OLD, "cactus", 1.5))
    o = mesh_from(*new_mesh("cactus"), "nc", (-1.9, 0, 0)); o.data.materials.append(mat_simple(NEW, "cactus", 1.5))
    o = mesh_from(*merge(OLDX), "ox", (1.9, 0, 0)); o.data.materials.append(mat_simple(OLD, "crystal", 1.35))
    o = mesh_from(*new_mesh("crystal"), "nx", (4.2, 0, 0)); o.data.materials.append(mat_simple(NEW, "crystal", 1.35, glow=True))
    cam = ((0, -13, 2.0), 34, (math.radians(86), 0, 0)); res = (1400, 640)
bpy.ops.mesh.primitive_plane_add(size=60); g = bpy.context.object
gm = bpy.data.materials.new("g"); gm.use_nodes = True; gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.05, 0.045, 0.04, 1); g.data.materials.append(gm)
bpy.ops.object.light_add(type="SUN", location=(0, 0, 10), rotation=(math.radians(50), 0, math.radians(-35))); bpy.context.object.data.energy = 0.25 if NIGHT else 3.2; bpy.context.object.data.color = (1, .9, .78)
bpy.ops.object.camera_add(location=cam[0], rotation=cam[2]); S.camera = bpy.context.object; S.camera.data.lens = cam[1]
w = bpy.data.worlds.new("W"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.09, 0.1, 0.13, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.15 if NIGHT else 1.4
S.render.engine = "CYCLES"; S.cycles.samples = 24; S.cycles.use_denoising = False; S.cycles.max_bounces = 3
S.view_settings.view_transform = "AgX"; S.render.resolution_x, S.render.resolution_y = res
S.render.image_settings.file_format = "JPEG"; S.render.filepath = out
bpy.ops.render.render(write_still=True)
