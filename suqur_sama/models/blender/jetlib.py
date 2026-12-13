"""أدوات بناء الطيارات في Blender: نفس مقاسات ملفات OpenSCAD لكن بأسطح ناعمة + UV + خامات مطبوعة (bake).
الإحداثيات: X يمين، Y للأمام (الخشم)، Z فوق — تصدير glTF يحوّلها لـ Godot (-Z للأمام).
"""
import math
import os
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
NAME = ""
TEX = 2048
SIDES = 40


def run(name, build):
    global NAME
    NAME = name
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    parts = {p: Geo() for p in ["skin", "glass", "dark", "metal", "accent", "white"]}
    build(parts)
    objs = {}
    for p, g in parts.items():
        if g.v:
            objs[p] = g.to_object(p)
    skin = objs["skin"]
    unwrap(skin)
    if os.environ.get("NOBAKE"):
        pass
    elif os.environ.get("REBAKE") or not os.path.exists(os.path.join(ROOT, "models", "tex", NAME + "_normal.png")):
        bake(skin)
    os.makedirs(os.path.join(ROOT, "models", "glb"), exist_ok=True)
    out = os.path.join(ROOT, "models", "glb", NAME + ".glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_apply=True,
                              export_materials="NONE")
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "models", "blender", NAME + ".blend"))
    return {"ok": True, "glb": out, "bytes": os.path.getsize(out),
            "tris": {p: sum(len(f.vertices) - 2 for f in o.data.polygons) for p, o in objs.items()},
            "dims": [round(d, 2) for d in skin.dimensions]}


# ---------------- هندسة ----------------
class Geo:
    def __init__(self):
        self.v, self.f, self.flat = [], [], []

    def add(self, verts, faces, mat=None, mirror=False, flat=False):
        mat = mat or Matrix.Identity(4)
        # القطع المغلقة لازم وجوهها للخارج: لو الحجم سالب نقلب الترتيب
        vol = 0.0
        for fc in faces:
            a = Vector(verts[fc[0]])
            for i in range(1, len(fc) - 1):
                vol += a.dot(Vector(verts[fc[i]]).cross(Vector(verts[fc[i + 1]])))
        edges = {}
        for fc in faces:
            for i in range(len(fc)):
                e = tuple(sorted((fc[i], fc[(i + 1) % len(fc)])))
                edges[e] = edges.get(e, 0) + 1
        closed = all(c == 2 for c in edges.values())
        if closed and vol * mat.to_3x3().determinant() < 0:
            faces = [fc[::-1] for fc in faces]
        for m in ([1, -1] if mirror else [1]):
            base = len(self.v)
            for p in verts:
                q = mat @ Vector(p)
                self.v.append((q.x * m, q.y, q.z))
            for fc in faces:
                fc = [i + base for i in fc]
                self.f.append(fc if m == 1 else fc[::-1])
                self.flat.append(flat)

    def to_object(self, name):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.v, [], self.f)
        me.validate()
        me.polygons.foreach_set("use_smooth", [not fl for fl in self.flat])
        me.set_sharp_from_angle(angle=math.radians(38))
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def catmull(pts, n):
    """يعيد أخذ عينات منحنى ناعم يمر بالنقاط"""
    pts = [np.array(p, float) for p in pts]
    out = []
    seg = len(pts) - 1
    for k in range(n):
        t = k / (n - 1) * seg
        i = min(int(t), seg - 1)
        u = t - i
        p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, seg)]
        out.append(0.5 * (2 * p1 + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u + (-p0 + 3 * p1 - 3 * p2 + p3) * u ** 3))
    return out


def loft_rings(rings, sides=SIDES, cap=True):
    """rings: [y, w, h, z] → أنبوب بيضاوي مغلق"""
    v, f = [], []
    for y, w, h, z in rings:
        hw, hh = max(w, 0.004) / 2, max(h, 0.004) / 2
        if sides == 4:  # مستطيل (فتحات الهواء والفوهات المسطحة)
            v += [(hw, y, z + hh), (-hw, y, z + hh), (-hw, y, z - hh), (hw, y, z - hh)]
            continue
        for s in range(sides):
            a = 2 * math.pi * s / sides
            v.append((hw * math.cos(a), y, z + hh * math.sin(a)))
    n = len(rings)
    for i in range(n - 1):
        for s in range(sides):
            a, b = i * sides + s, i * sides + (s + 1) % sides
            f.append([a, b, b + sides, a + sides])
    if cap:
        f.append(list(range(sides))[::-1])
        f.append([(n - 1) * sides + s for s in range(sides)])
    # الاتجاه: الحلقات من الأمام للخلف → نقلب لو لزم
    if rings[0][0] > rings[-1][0]:
        f = [fc[::-1] for fc in f]
    return v, f


def smooth_loft(st, n, sides=SIDES):
    return loft_rings([tuple(p) for p in catmull(st, n)], sides)


def th(x):
    return 5 * (0.2969 * math.sqrt(x) - 0.126 * x - 0.3516 * x * x + 0.2843 * x ** 3 - 0.1036 * x ** 4)


def foil(t, sharp=False, n=16):
    if sharp:  # مقطع حاد (معيّن) للأسطح الشبحية
        return [(0, 0), (0.5, t / 2), (1, 0), (0.5, -t / 2)]
    xs = [(1 - math.cos(math.pi * i / n)) / 2 for i in range(n + 1)]
    top = [(x, th(x) * t) for x in xs]
    bot = [(x, -th(x) * t) for x in reversed(xs[1:-1])]
    return top + bot


def section(x, y_le, chord, t, z, sharp=False):
    return [(x, y_le - chord * px, z + chord * py) for px, py in foil(t, sharp)]


def surf(rx, le, chord, span, sweep, tip, t, dz=0.0, z=0.0, steps=6, f0=0.0, f1=1.0, sharp=False):
    """سطح رافع بين مقطعين، مقسوم على طول الجناح (عشان الخامة)"""
    secs = []
    for k in range(steps + 1):
        f = f0 + (f1 - f0) * k / steps
        secs.append(section(rx + span * f, le - sweep * f, chord + (tip - chord) * f, t, z + dz * f, sharp))
    m = len(secs[0])
    v = [p for s in secs for p in s]
    faces = []
    for i in range(steps):
        for j in range(m):
            a, b = i * m + j, i * m + (j + 1) % m
            faces.append([a, a + m, b + m, b])
    faces.append(list(range(m)))
    faces.append([steps * m + j for j in range(m)][::-1])
    return v, faces


def cyl(r1, r2, length, seg, cap=True):
    """أسطوانة على محور +Y من 0 إلى length"""
    return loft_rings([(0, 2 * r1, 2 * r1, 0), (length, 2 * r2, 2 * r2, 0)], seg, cap)


def box(sx, sy, sz):
    v = [(x * sx / 2, y * sy / 2, z * sz / 2) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    f = [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
    return v, f


T = Matrix.Translation


def R(axis, deg):
    return Matrix.Rotation(math.radians(deg), 4, axis)


def S(x, y, z):
    return Matrix.Diagonal((x, y, z, 1))


def fin_mat(x, z, cant):
    """مصفوفة ذيل عمودي عند x يميل للخارج بزاوية cant (مثل fin في jetlib.scad)"""
    return T((x, 0, z)) @ R("Y", cant) @ R("Y", -90)


def missile(g, mat, ln=2.8, r=0.1, mirror=True):
    """صاروخ مقدمته +Y يبدأ من مكان mat"""
    g.add(*cyl(r, r, ln - 0.35, 16), mat, mirror=mirror)
    g.add(*cyl(r, 0.004, 0.35, 16, cap=False), mat @ T((0, ln - 0.35, 0)), mirror=mirror)
    for a in (0, 90):
        g.add(*box(r * 5, 0.3, 0.02), mat @ R("Y", a) @ T((0, 0.2, 0)), mirror=mirror, flat=True)
        g.add(*box(r * 3.2, 0.18, 0.02), mat @ R("Y", a) @ T((0, ln - 0.8, 0)), mirror=mirror, flat=True)


def bomb(g, mat, ln=2.4, r=0.17, mirror=True):
    """قنبلة موجّهة: ذيل ضيق ثم جسم ثم رأس بيضاوي"""
    rings = [(0, r * 1.2, r * 1.2, 0), (0.4, r * 1.2, r * 1.2, 0), (0.7, 2 * r, 2 * r, 0), (ln - 0.5, 2 * r, 2 * r, 0)]
    for k in range(1, 7):
        a = k / 6 * math.pi / 2
        rings.append((ln - 0.5 + 2 * r * math.sin(a), 2 * r * math.cos(a) + 0.004, 2 * r * math.cos(a) + 0.004, 0))
    g.add(*loft_rings(rings, 16), mat, mirror=mirror)
    for a in (45, 135):
        g.add(*box(r * 4, 0.4, 0.02), mat @ R("Y", a) @ T((0, 0.25, 0)), mirror=mirror, flat=True)


def pylon(g, x, y, z, ln=1.8, mirror=True):
    g.add(*box(0.1, ln, 0.28), T((x, y, z)), mirror=mirror, flat=True)


def nozzle(g, x, y, z, r=0.5, ln=1.2, sides=16, mirror=True):
    """فوهة: أنبوب معدني يضيق للخلف، طرفه الخلفي عند y"""
    g.add(*cyl(r, r * 1.06, ln, sides, cap=False), T((x, y, z)), mirror=mirror)


def nozzle_core(g, x, y, z, r=0.45, sides=16, mirror=True):
    g.add(*cyl(r, r, 0.04, sides), T((x, y - 0.05, z)), mirror=mirror)


def hull(points):
    """غلاف محدب لنقاط (مثل hull في OpenSCAD)"""
    import bmesh
    bm = bmesh.new()
    for p in points:
        bm.verts.new(p)
    bmesh.ops.convex_hull(bm, input=bm.verts)
    bm.verts.index_update()
    for vtx in [vv for vv in bm.verts if not vv.link_faces]:
        bm.verts.remove(vtx)
    bm.verts.index_update()
    v = [tuple(vv.co) for vv in bm.verts]
    f = [[vv.index for vv in fc.verts] for fc in bm.faces]
    bm.free()
    return v, f


def box_pts(sx, sy, sz, mat):
    return [tuple(mat @ Vector(p)) for p in box(sx, sy, sz)[0]]


def canopy(ellipsoids, n=32, sides=36):
    """قمرة = اتحاد بيضاويات (cx, cy, cz, rx, ry, rz) كحلقات ناعمة"""
    y0 = min(e[1] - e[4] for e in ellipsoids) + 0.02
    y1 = max(e[1] + e[4] for e in ellipsoids) - 0.01
    rings = []
    for y in np.linspace(y0, y1, n):
        best = None
        for cx, cy, cz, rx, ry, rz in ellipsoids:
            s = 1 - ((y - cy) / ry) ** 2
            if s <= 0:
                continue
            q = math.sqrt(s)
            cur = (rx * q, cz + rz * q, cz - rz * q)
            best = cur if best is None else (max(best[0], cur[0]), max(best[1], cur[1]), min(best[2], cur[2]))
        if best:
            rings.append((y, 2 * best[0], best[1] - best[2], (best[1] + best[2]) / 2))
    # الزجاج نفسه = غلاف محدب للبيضاويات (مثل hull في OpenSCAD) عشان ما يطلع شكل فول سوداني
    pts = []
    for cx, cy, cz, rx, ry, rz in ellipsoids:
        for i in range(1, 18):
            th_ = math.pi * i / 18
            for j in range(sides):
                ph = 2 * math.pi * j / sides
                pts.append((cx + rx * math.sin(th_) * math.cos(ph), cy + ry * math.cos(th_), cz + rz * math.sin(th_) * math.sin(ph)))
        pts += [(cx, cy + ry, cz), (cx, cy - ry, cz)]
    return hull(pts), rings


# ---------------- UV + الخامة ----------------
def unwrap(ob):
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    with bpy.context.temp_override(object=ob, active_object=ob, selected_objects=[ob], selected_editable_objects=[ob]):
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004, correct_aspect=True)
        bpy.ops.object.mode_set(mode="OBJECT")


def panel_image(n=1024):
    """صورة خطوط ألواح + مسامير (تنطبع على الجسم من ثلاث جهات)"""
    rng = np.random.default_rng(7)
    img = np.ones((n, n), np.float32)
    cells = 6
    c = n // cells
    for cy in range(cells):
        for cx in range(cells):
            img[cy * c:(cy + 1) * c, cx * c:(cx + 1) * c] = 0.9 + rng.random() * 0.1
    for i in range(cells):
        p = i * c
        img[:, p:p + 4] = 0.25
        img[p:p + 4, :] = 0.25
        # مسامير على طول الخطوط
        for k in range(0, n, 16):
            img[p + 9:p + 12, k:k + 3] = 0.45
            img[k:k + 3, p + 9:p + 12] = 0.45
    for _ in range(30):  # أبواب صيانة صغيرة
        x, y = rng.integers(40, n - 140, 2)
        w, h = rng.integers(40, 110, 2)
        img[y:y + h, x:x + 3] = 0.35
        img[y:y + h, x + w:x + w + 3] = 0.35
        img[y:y + 3, x:x + w] = 0.35
        img[y + h:y + h + 3, x:x + w + 3] = 0.35
    im = bpy.data.images.new("panels", n, n, alpha=False)
    im.colorspace_settings.name = "Non-Color"  # قبل البكسلات: تغييره بعدها يمسحها
    rgba = np.stack([img[::-1], img[::-1], img[::-1], np.ones_like(img)], -1)
    im.pixels.foreach_set(rgba.ravel())
    im.pack()
    return im


def bake(ob):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 24
    mat = bpy.data.materials.new(f"M_{NAME}_skin")
    ob.data.materials.append(mat)
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (0.3, 0.3, 0.3)
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = panel_image()
    tex.projection = "BOX"
    tex.projection_blend = 0.3
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], tex.inputs["Vector"])
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 16
    ao.inputs["Distance"].default_value = 1.2
    mix = nt.nodes.new("ShaderNodeMath")
    mix.operation = "MULTIPLY_ADD"
    mix.inputs[1].default_value = 0.55
    mix.inputs[2].default_value = 0.45
    nt.links.new(ao.outputs["AO"], mix.inputs[0])
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs["Factor"].default_value = 1.0
    nt.links.new(tex.outputs["Color"], mul.inputs[6])
    nt.links.new(mix.outputs["Value"], mul.inputs[7])
    nt.links.new(mul.outputs[2], bsdf.inputs["Base Color"])
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 1.0
    bump.inputs["Distance"].default_value = 0.006
    nt.links.new(tex.outputs["Color"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    tex_dir = os.path.join(ROOT, "models", "tex")
    os.makedirs(tex_dir, exist_ok=True)
    target = nt.nodes.new("ShaderNodeTexImage")
    for kind, fname, cs in [("DIFFUSE", "detail", "sRGB"), ("NORMAL", "normal", "Non-Color")]:
        img = bpy.data.images.new(f"{NAME}_{fname}", TEX, TEX, alpha=False)
        img.colorspace_settings.name = cs
        target.image = img
        nt.nodes.active = target
        with bpy.context.temp_override(object=ob, active_object=ob, selected_objects=[ob], selected_editable_objects=[ob]):
            if kind == "DIFFUSE":
                r = bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, margin=12, use_clear=True)
            else:
                r = bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", margin=12, use_clear=True)
        assert r == {"FINISHED"}, r
        img.filepath_raw = os.path.join(tex_dir, f"{NAME}_{fname}.png")
        img.file_format = "PNG"
        img.save()


