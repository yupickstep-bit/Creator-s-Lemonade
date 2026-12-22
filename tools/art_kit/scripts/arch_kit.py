"""Architecture kit, built in Blender (the game's own workspace, Dec 2026; owner: "make things look more architectural"):
   blender -b --python tools/art_kit/scripts/arch_kit.py -- <out_dir>          (normally assets/models/arch)
Writes <out_dir>/<name>.glb. Every piece is a small block of dressed stone (or a roof, or iron) that the game puts
together in code (scripts/arch_kit.gd): houses, kingdom walls and gates, Aldmoor, dungeons and ruins.
Units are metres, the game's +Y is up, a piece's origin is the middle of its foot, and its face looks along the
game's +Z (Blender -Y). Pieces that the game stretches (shafts, cornices, plinths, quoins) are made so a stretch
along their length reads right; the textures are world-projected (triplanar) in game, so nothing smears.
Material slots are only names: stone (the walling), trim (the dressed stone of mouldings), roof, iron, gold, glass.
The game puts each kingdom's own texture sets on them (data/arch.json), so one model serves every style.
  col_base, col_cap, col_shaft (+ _lo)   a column in three parts: base 0.3 m, capital 0.3 m, shaft 1 m tall (stretched)
  pil_base, pil_cap                      the same for a flat pilaster against a wall (its back at z = 0)
  arch_round, arch_pointed (+ _lo)       an arch ring over a 1 m opening, springing at y = 0; back face z = -0.15
  cornice, plinth                        mouldings 1 m long (x), backed on z = 0, projecting toward +z
  quoin                                  corner stones for a 3 m corner, alternating long and short
  win_frame                              a stone window surround for a 0.7 x 0.85 opening, centred on the opening
  dormer                                 a small gabled roof window, 1 m wide, its back long enough to sink into a roof
  finial                                 a gable-end spike, 0.7 m
  cap_cone, cap_dome, cap_pyramid        tower caps for a tower of radius 1 (stretched evenly to fit)
  battlement                             a ring of merlons for a round tower of radius 1
  merlon                                 one merlon with a sloped coping, 0.8 x 0.75 x 0.5
  buttress                               a stepped buttress 3 m tall, its back on z = 0"""
import bpy, bmesh, sys, os, math
from mathutils import Vector, Matrix

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/arch_kit"
os.makedirs(OUT, exist_ok=True)
SLOTS = ["stone", "trim", "roof", "iron", "gold", "glass"]


def clear():
    bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete()
    for m in list(bpy.data.meshes): bpy.data.meshes.remove(m)


def mat(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.diffuse_color = {"stone": (0.6, 0.58, 0.54, 1), "trim": (0.75, 0.72, 0.66, 1), "roof": (0.35, 0.2, 0.15, 1),
                           "iron": (0.2, 0.2, 0.22, 1), "gold": (0.8, 0.6, 0.2, 1), "glass": (0.1, 0.12, 0.15, 1)}[name]
    return m


class Mesh:
    """one bmesh with a face material per part; add parts, then write"""
    def __init__(self):
        self.bm = bmesh.new()
        self.used = []

    def _slot(self, m):
        if m not in self.used: self.used.append(m)
        return self.used.index(m)

    def _take(self, faces, m):
        i = self._slot(m)
        for f in faces: f.material_index = i

    def box(self, sx, sy, sz, cx, cy, cz, m="stone", bev=0.0):
        """a box sx (x) by sy (depth, Blender y) by sz (up), centred at (cx, cy, cz)"""
        for f in self.bm.faces: f.tag = True
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        vs = r["verts"]
        for v in vs:
            v.co.x = v.co.x * sx + cx; v.co.y = v.co.y * sy + cy; v.co.z = v.co.z * sz + cz
        if bev > 0:
            es = list({e for v in vs for e in v.link_edges})
            bmesh.ops.bevel(self.bm, geom=vs + es, offset=bev, segments=1, affect="EDGES")
        fs = [f for f in self.bm.faces if not f.tag]
        self._take(fs, m)

    def lathe(self, prof, segs, m="stone", cx=0.0, cy=0.0, cz=0.0, ry=1.0):
        """turn a profile [(radius, z)] about the vertical axis"""
        rings = []
        for i in range(segs):
            a = i / segs * math.tau
            rings.append([self.bm.verts.new((cx + math.cos(a) * r, cy + math.sin(a) * r * ry, cz + z)) for (r, z) in prof])
        fs = []
        for i in range(segs):
            A = rings[i]; B = rings[(i + 1) % segs]
            for j in range(len(prof) - 1):
                q = [A[j], B[j], B[j + 1], A[j + 1]]
                if len({v.index for v in q}) and len(set(q)) == 4: fs.append(self.bm.faces.new(q))
        if prof[0][0] > 0.001: fs.append(self.bm.faces.new([r[0] for r in reversed(rings)]))
        if prof[-1][0] > 0.001: fs.append(self.bm.faces.new([r[-1] for r in rings]))
        self._take(fs, m)

    def extrude_x(self, prof, length, m="trim", x0=None):
        """a moulding: profile [(depth y, z)] (y negative = toward the viewer) swept along x"""
        x0 = -length / 2.0 if x0 is None else x0
        a = [self.bm.verts.new((x0, y, z)) for (y, z) in prof]
        b = [self.bm.verts.new((x0 + length, y, z)) for (y, z) in prof]
        fs = []
        for j in range(len(prof) - 1):
            fs.append(self.bm.faces.new([a[j], a[j + 1], b[j + 1], b[j]]))
        fs.append(self.bm.faces.new(list(reversed(a)))); fs.append(self.bm.faces.new(b))
        self._take(fs, m)

    def poly(self, pts, m):
        vs = [self.bm.verts.new(p) for p in pts]
        self._take([self.bm.faces.new(vs)], m)

    def quad_strip(self, A, B, m):
        """faces between two point rows of the same length"""
        a = [self.bm.verts.new(p) for p in A]; b = [self.bm.verts.new(p) for p in B]
        fs = [self.bm.faces.new([a[i], a[i + 1], b[i + 1], b[i]]) for i in range(len(A) - 1)]
        self._take(fs, m)
        return a, b

    def write(self, name, smooth=False):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.0005)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
        for m in self.used: me.materials.append(mat(m))
        for p in me.polygons: p.use_smooth = smooth
        o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True,
                                  export_yup=True, export_apply=True, export_materials="EXPORT")
        print("wrote", name, len(me.polygons), "faces")
        clear()


def arch_curve(kind, ri, n):
    """points of an arch's inner curve over a 1 m opening, from the left springing to the right one"""
    pts = []
    for i in range(n + 1):
        t = i / n
        if kind == "round":
            a = math.pi * (1 - t); pts.append((math.cos(a) * ri, math.sin(a) * ri))
        else:   # two-centred pointed arch: each side an arc about the far springing point
            if t <= 0.5:
                a = math.radians(180 - 60 * (t / 0.5)); c = ri
                pts.append((c + math.cos(a) * 2 * ri, math.sin(a) * 2 * ri))
            else:
                a = math.radians(60 * ((1 - t) / 0.5)); c = -ri
                pts.append((c + math.cos(a) * 2 * ri, math.sin(a) * 2 * ri))
    return pts


def arch(name, kind, n, keystone=True):
    """an arch ring over a 1 m opening (inner radius 0.5), voussoirs 0.26 deep, spandrels filled square to the top,
    0.3 m thick; the keystone stands a little proud"""
    M = Mesh(); ri = 0.5; ro = 0.76; d = 0.3
    inner = arch_curve(kind, ri, n)
    outer = [(x * ro / ri, y * ro / ri) if kind == "round" else (x * ro / ri, y * (ro / ri) * 0.97 + 0.0) for (x, y) in inner]
    top = max(y for _, y in outer) + 0.1
    for side, yy in ((-d / 2, -d / 2), (d / 2, d / 2)):
        pass
    # the voussoir ring: front, back, soffit and extrados as strips; each voussoir split by a tiny groove is left to the texture
    F = [(x, -d / 2, y) for (x, y) in inner]; Fo = [(x, -d / 2, y) for (x, y) in outer]
    B = [(x, d / 2, y) for (x, y) in inner]; Bo = [(x, d / 2, y) for (x, y) in outer]
    M.quad_strip(F, Fo, "trim"); M.quad_strip(Bo, B, "trim"); M.quad_strip(B, F, "trim"); M.quad_strip(Fo, Bo, "trim")
    # spandrels: from the outer curve up to a flat top, both faces, as walling stone
    xL = -ro - 0.04; xR = ro + 0.04
    for yy in (-d / 2 + 0.02, d / 2 - 0.02):
        for i in range(len(outer) - 1):
            (x0, z0), (x1, z1) = outer[i], outer[i + 1]
            M.poly([(x0, yy, z0), (x1, yy, z1), (x1, yy, top), (x0, yy, top)] if yy < 0 else [(x0, yy, z0), (x0, yy, top), (x1, yy, top), (x1, yy, z1)], "stone")
    M.box(0.06, d - 0.04, top, xL + 0.03, 0, top / 2, "stone"); M.box(0.06, d - 0.04, top, xR - 0.03, 0, top / 2, "stone")
    M.box(xR - xL, d - 0.04, 0.06, 0, 0, top - 0.03, "stone")
    # imposts where the arch springs, and the keystone
    for s in (-1, 1): M.box(0.36, d + 0.08, 0.1, s * (ri + 0.13), 0, -0.05, "trim", 0.015)
    if keystone:
        ky = max(y for _, y in inner)
        M.box(0.18, d + 0.07, 0.36, 0, 0, ky + 0.14, "trim", 0.015)
    M.write(name)


def column_parts(lo):
    sfx = "_lo" if lo else ""
    seg = 8 if lo else 20
    # base: square plinth, then a torus and a scotia turned
    M = Mesh()
    M.box(0.52, 0.52, 0.1, 0, 0, 0.05, "trim", 0 if lo else 0.012)
    if lo: M.lathe([(0.24, 0.1), (0.2, 0.3)], seg, "trim")
    else: M.lathe([(0.25, 0.1), (0.255, 0.13), (0.245, 0.16), (0.215, 0.18), (0.2, 0.21), (0.215, 0.24), (0.22, 0.26), (0.205, 0.28), (0.19, 0.3)], seg, "trim")
    M.write("col_base" + sfx, smooth=not lo)
    # shaft: 1 m, a slight swell (entasis); on full detail 16 shallow flutes
    M = Mesh()
    if lo:
        M.lathe([(0.19, 0.0), (0.185, 0.5), (0.17, 1.0)], seg, "stone")
    else:
        rows = 6; fl = 16; vs = []
        bm = M.bm
        for r in range(rows + 1):
            z = r / rows; rad = 0.19 - 0.02 * z * z + 0.006 * math.sin(z * math.pi)
            ring = []
            for i in range(fl * 2):
                a = i / (fl * 2) * math.tau
                rr = rad - (0.012 if i % 2 == 1 else 0.0)
                ring.append(bm.verts.new((math.cos(a) * rr, math.sin(a) * rr, z)))
            vs.append(ring)
        fs = []
        for r in range(rows):
            for i in range(fl * 2):
                j = (i + 1) % (fl * 2)
                fs.append(bm.faces.new([vs[r][i], vs[r][j], vs[r + 1][j], vs[r + 1][i]]))
        fs.append(bm.faces.new(list(reversed(vs[0])))); fs.append(bm.faces.new(vs[-1]))
        M._take(fs, "stone")
    M.write("col_shaft" + sfx, smooth=not lo)
    # capital: necking ring, echinus swelling out, a square abacus on top
    M = Mesh()
    if lo: M.lathe([(0.17, 0.0), (0.26, 0.2)], seg, "trim")
    else: M.lathe([(0.17, 0.0), (0.185, 0.02), (0.185, 0.045), (0.172, 0.06), (0.2, 0.1), (0.24, 0.15), (0.27, 0.2)], seg, "trim")
    M.box(0.6, 0.6, 0.1, 0, 0, 0.25, "trim", 0 if lo else 0.012)
    M.write("col_cap" + sfx, smooth=not lo)


def pilaster_parts():
    for name, prof in (("pil_base", [(0.0, 0.0), (-0.16, 0.0), (-0.16, 0.12), (-0.12, 0.16), (-0.12, 0.22), (-0.09, 0.26), (-0.09, 0.3), (0.0, 0.3)]),
                       ("pil_cap", [(0.0, 0.0), (-0.09, 0.0), (-0.09, 0.05), (-0.12, 0.08), (-0.15, 0.18), (-0.18, 0.2), (-0.18, 0.3), (0.0, 0.3)])):
        M = Mesh(); M.extrude_x(prof, 0.56, "trim"); M.write(name)


def mouldings():
    # cornice: a fillet, a cavetto curving out, the corona and a small cyma on top (backed at y = 0)
    prof = [(0.0, 0.0), (-0.03, 0.0), (-0.03, 0.03)]
    for i in range(1, 6):
        a = i / 5 * math.pi / 2
        prof.append((-0.03 - 0.09 * (1 - math.cos(a)), 0.03 + 0.09 * math.sin(a)))
    prof += [(-0.14, 0.12), (-0.18, 0.12), (-0.18, 0.2), (-0.15, 0.22), (-0.13, 0.26), (0.0, 0.26)]
    M = Mesh(); M.extrude_x(prof, 1.0, "trim"); M.write("cornice")
    # plinth: a base course with a chamfered water table
    M = Mesh(); M.extrude_x([(0.0, 0.0), (-0.12, 0.0), (-0.12, 0.26), (-0.04, 0.36), (0.0, 0.36)], 1.0, "trim"); M.write("plinth")


def quoin():
    """corner stones up a 3 m corner: each course alternately long on one face and short on the other, standing 3 cm proud"""
    M = Mesh(); n = 6; hh = 3.0 / n
    for i in range(n):
        z = i * hh + hh / 2
        lx, ly = (0.62, 0.36) if i % 2 == 0 else (0.36, 0.62)
        M.box(lx, ly, hh - 0.025, lx / 2 - 0.03, -ly / 2 + 0.03, z, "trim", 0.012)
    M.write("quoin")


def win_frame():
    """a stone surround for a 0.7 x 0.85 window: jambs, a lintel with a keystone, a sill with drip; centred on the opening"""
    M = Mesh(); w = 0.7; h = 0.85; t = 0.12; d = 0.1
    for s in (-1, 1): M.box(t, d, h + 0.02, s * (w / 2 + t / 2), -d / 2, 0, "trim", 0.01)
    M.box(w + t * 2 + 0.1, d + 0.02, 0.16, 0, -d / 2 - 0.01, h / 2 + 0.08, "trim", 0.012)
    M.box(0.16, d + 0.05, 0.2, 0, -d / 2 - 0.02, h / 2 + 0.1, "trim", 0.01)
    M.box(w + t * 2 + 0.16, d + 0.08, 0.08, 0, -d / 2 - 0.03, -h / 2 - 0.05, "trim", 0.01)
    M.box(w + t * 2 + 0.04, d + 0.02, 0.05, 0, -d / 2 - 0.01, -h / 2 - 0.11, "trim")
    M.write("win_frame")


def dormer():
    """a dormer 1 m wide: cheeks, a gabled front with a window, its own little roof; the back runs 1.4 m into the roof"""
    M = Mesh(); w = 1.0; hw = 0.85; L = 1.4
    M.box(w, L, hw, 0, L / 2 - 0.05, hw / 2, "stone")
    M.box(0.5, 0.04, 0.55, 0, -0.06, hw * 0.48, "glass")
    for s in (-1, 1): M.box(0.08, 0.08, 0.6, s * 0.29, -0.07, hw * 0.48, "trim")
    M.box(0.66, 0.1, 0.08, 0, -0.08, hw * 0.48 - 0.32, "trim")
    rise = 0.5
    M.poly([(-w / 2, -0.0, hw), (w / 2, -0.0, hw), (0, -0.0, hw + rise)], "stone")
    M.poly([(-w / 2, L - 0.05, hw), (0, L - 0.05, hw + rise), (w / 2, L - 0.05, hw)], "stone")
    sl = math.hypot(w / 2 + 0.12, rise + 0.08)
    for s in (-1, 1):
        a = math.atan2(rise + 0.08, w / 2 + 0.12)
        cx = s * (w / 4 + 0.03); cz = hw + rise / 2 + 0.03
        bm = M.bm
        r = bmesh.ops.create_cube(bm, size=1.0)
        for v in r["verts"]:
            v.co.x *= sl; v.co.y *= L + 0.2; v.co.z *= 0.07
            v.co = Matrix.Rotation(s * a, 3, "Y") @ v.co   # down and out from the ridge (the other sign stood them up like an open V)
            v.co.x += cx; v.co.y += L / 2 - 0.12; v.co.z += cz
        M._take(list({f for v in r["verts"] for f in v.link_faces}), "roof")
    M.write("dormer")


def finial():
    M = Mesh()
    M.lathe([(0.0, 0.0), (0.07, 0.0), (0.07, 0.08), (0.04, 0.12), (0.05, 0.2), (0.09, 0.3), (0.05, 0.4), (0.025, 0.45), (0.02, 0.6), (0.0, 0.72)], 8, "iron")
    M.write("finial", smooth=True)


def caps():
    # a cone with flared eaves and a ball finial
    M = Mesh()
    M.lathe([(1.12, 0.0), (1.0, 0.1), (0.78, 0.55), (0.0, 2.4)], 16, "roof")
    M.lathe([(0.0, 2.3), (0.05, 2.32), (0.05, 2.6), (0.08, 2.66), (0.0, 2.74)], 8, "iron")
    M.lathe([(1.04, -0.12), (1.1, -0.04), (1.1, 0.02), (1.0, 0.04)], 16, "trim")
    M.write("cap_cone", smooth=True)
    # a drum, a dome and a little lantern on top
    M = Mesh()
    M.lathe([(1.0, 0.0), (1.02, 0.08), (0.92, 0.12), (0.92, 0.5), (1.0, 0.56), (0.95, 0.62)], 20, "trim")
    prof = [(0.95 * math.cos(a), 0.62 + 0.95 * math.sin(a) * 1.08) for a in [i / 8 * math.pi / 2 for i in range(9)]]
    M.lathe(prof, 20, "roof")
    M.lathe([(0.0, 1.62), (0.14, 1.62), (0.14, 1.85), (0.18, 1.88), (0.0, 2.05)], 8, "gold")
    M.write("cap_dome", smooth=True)
    # a four-sided spire with lucarnes' worth of kick at the eaves
    M = Mesh()
    M.lathe([(1.25, 0.0), (1.05, 0.15), (0.0, 2.9)], 4, "roof")
    M.lathe([(0.0, 2.8), (0.04, 2.8), (0.03, 3.25), (0.0, 3.3)], 6, "iron")
    M.write("cap_pyramid")


def battlement():
    """a parapet ring with eight merlons for a round tower of radius 1, standing on y = 0"""
    M = Mesh()
    M.lathe([(1.08, 0.0), (1.08, 0.12), (1.02, 0.18), (1.02, 0.6), (0.86, 0.6), (0.86, 0.0)], 24, "trim")
    for i in range(8):
        a = i / 8 * math.tau
        bm = M.bm; r = bmesh.ops.create_cube(bm, size=1.0)
        for v in r["verts"]:
            v.co.x *= 0.16; v.co.y *= 0.42; v.co.z *= 0.5
            v.co = Matrix.Rotation(a, 3, "Z") @ (v.co + Vector((0.94, 0, 0.85)))
        M._take(list({f for v in r["verts"] for f in v.link_faces}), "stone")
    M.write("battlement")


def merlon():
    M = Mesh()
    M.box(0.8, 0.5, 0.62, 0, 0, 0.31, "stone", 0.01)
    M.extrude_x([(-0.28, 0.62), (0.28, 0.62), (0.28, 0.66), (0.0, 0.76), (-0.28, 0.66)], 0.86, "trim")
    M.write("merlon")


def buttress():
    M = Mesh()
    M.box(0.6, 0.9, 1.4, 0, -0.45, 0.7, "stone", 0.01)
    M.box(0.56, 0.6, 1.1, 0, -0.3, 1.95, "stone", 0.01)
    M.box(0.66, 0.96, 0.1, 0, -0.48, 1.42, "trim", 0.01)
    # sloped weatherings
    M.poly([(-0.33, -0.96, 1.47), (0.33, -0.96, 1.47), (0.33, -0.62, 1.62), (-0.33, -0.62, 1.62)], "trim")
    M.box(0.6, 0.66, 0.1, 0, -0.33, 2.55, "trim", 0.01)
    M.poly([(-0.3, -0.66, 2.6), (0.3, -0.66, 2.6), (0.3, 0.0, 3.0), (-0.3, 0.0, 3.0)], "trim")
    M.write("buttress")


clear()
for lo in (False, True): column_parts(lo)
pilaster_parts()
arch("arch_round", "round", 12); arch("arch_pointed", "pointed", 12)
arch("arch_round_lo", "round", 6, False); arch("arch_pointed_lo", "pointed", 6, False)
mouldings(); quoin(); win_frame(); dormer(); finial(); caps(); battlement(); merlon(); buttress()
print("ARCH KIT DONE")
