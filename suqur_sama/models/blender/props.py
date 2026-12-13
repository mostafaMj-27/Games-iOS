"""قطع الطبيعة اللي تنرش على الأرض: صخور، شجيرات صحراوية، نخلة، بيوت طين، خيمة.
كلها في models/glb/props.glb كأجسام مستقلة بأسمائها (Godot يستخدمها في MultiMesh).
  BLENDER_EXE=... python ~/.claude/skills/blender-core/scripts/run_in_blender.py models/blender/props.py
"""
import json
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from jetlib import ROOT, Geo, R, T, box, cyl, hull, loft_rings  # noqa: E402


def rock(name, seed, size, flat=1.0, sharp=0.6):
    """صخرة: كرة مقسمة + إزاحة بالضوضاء + قص القاعدة"""
    random.seed(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    off = Vector((seed * 3.1, seed * 1.7, seed * 2.3))
    for v in bm.verts:
        p = v.co.copy()
        d = noise.fractal(p * 1.3 + off, 0.6, 2.0, 4) * 0.35 + noise.ridged_multi_fractal(p * 2.2 + off, 0.8, 2.0, 3, 0.4, 1.0) * 0.12 * sharp
        p *= 1.0 + d
        p.z *= flat
        if p.z < -0.15:
            p.z = -0.15 - (p.z + 0.15) * 0.15  # قاعدة شبه مسطحة مدفونة
        v.co = p * size
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for pl in me.polygons:
        pl.use_smooth = False
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def geo_obj(name, g):
    return g.to_object(name)


def bush(name, seed):
    """شجيرة صحراوية: كتل صغيرة غير منتظمة"""
    random.seed(seed)
    g = Geo()
    for k in range(7):
        a = random.random() * math.tau
        r = random.uniform(0.0, 0.9)
        s = random.uniform(0.5, 0.95)
        c = Vector((math.cos(a) * r, math.sin(a) * r, s * 0.55))
        pts = []
        for i in range(14):
            u = Vector((random.gauss(0, 1), random.gauss(0, 1), random.gauss(0, 0.8))).normalized()
            pts.append(tuple(c + u * s * random.uniform(0.75, 1.0)))
        g.add(*hull(pts), flat=True)
    return geo_obj(name, g)


def palm(name):
    """نخلة: جذع مقوس بحلقات + سعف متدلي"""
    trunk, leaves = Geo(), Geo()
    rings = []
    for i in range(13):
        t = i / 12
        rings.append((t * 9.0, 0.62 - 0.25 * t + (0.06 if i % 2 else 0), 0.62 - 0.25 * t + (0.06 if i % 2 else 0), 0.0))
    v, f = loft_rings(rings, 10)
    # الجذع على Z: نقلب محور Y لـ Z ونقوسه شوي
    v = [(x + 0.04 * y * y * 0.12, 0.0 + z, y) for (x, y, z) in v]
    trunk.add(v, f)
    top = Vector((0.04 * 81 * 0.12, 0, 9.0))
    for k in range(11):
        a = math.tau * k / 11 + (0.3 if k % 2 else 0)
        droop = 0.35 + (k % 3) * 0.15
        pts_v, pts_f = [], []
        n = 8
        for i in range(n + 1):
            t = i / n
            L = 4.2 * t
            w = 0.55 * math.sin(math.pi * min(t * 1.1, 1.0)) + 0.03
            h = math.sin(0.6) * L - droop * L * L * 0.18
            cx, cy = math.cos(a) * L * 0.9, math.sin(a) * L * 0.9
            nx, ny = -math.sin(a), math.cos(a)
            pts_v += [(cx + nx * w, cy + ny * w, h - w * 0.25), (cx, cy, h + 0.06), (cx - nx * w, cy - ny * w, h - w * 0.25)]
        for i in range(n):
            b = i * 3
            pts_f += [[b, b + 3, b + 4, b + 1], [b + 1, b + 4, b + 5, b + 2]]
        leaves.add(pts_v, pts_f, T(top))
        leaves.add(pts_v, [fc[::-1] for fc in pts_f], T(top) @ T((0, 0, -0.03)))
    for i in range(6):  # بلح
        a = math.tau * i / 6
        leaves.add(*hull([(top.x + math.cos(a) * 0.35 + dx, math.sin(a) * 0.35 + dy, 8.5 + dz)
                          for dx in (-0.15, 0.15) for dy in (-0.15, 0.15) for dz in (-0.3, 0.1)]), flat=True)
    return geo_obj(name + "_trunk", trunk), geo_obj(name + "_leaves", leaves)


def house(name, w, d, h, seed):
    """بيت طين/حجر بسطح مستوي وحاجز، باب وشبابيك"""
    random.seed(seed)
    wall, dark = Geo(), Geo()
    wall.add(*box(w, d, h), T((0, 0, h / 2)), flat=True)
    for s in (-1, 1):  # حاجز السطح
        wall.add(*box(w, 0.25, 0.6), T((0, s * (d / 2 - 0.125), h + 0.3)), flat=True)
        wall.add(*box(0.25, d - 0.5, 0.6), T((s * (w / 2 - 0.125), 0, h + 0.3)), flat=True)
    dark.add(*box(1.1, 0.06, 2.1), T((random.uniform(-w / 4, w / 4), -d / 2 - 0.02, 1.05)), flat=True)
    for k in range(2):
        dark.add(*box(0.8, 0.06, 0.8), T((-w / 2 + 1.2 + k * (w - 2.4), d / 2 + 0.02, h * 0.6)), flat=True)
        dark.add(*box(0.06, 0.8, 0.8), T((w / 2 + 0.02, -d / 4 + k * d / 2, h * 0.6)), flat=True)
    # مزاريب
    for k in range(2):
        dark.add(*box(0.15, 0.5, 0.12), T((-w / 3 + k * w / 1.5, -d / 2 - 0.25, h - 0.1)), flat=True)
    # خزان ماء على السطح
    wall.add(*cyl(0.6, 0.6, 1.2, 12), T((w / 4, d / 4, h)) @ R("X", 90))
    return geo_obj(name + "_wall", wall), geo_obj(name + "_dark", dark)


def tent(name):
    g = Geo()
    v = [(-3, -2, 0), (3, -2, 0), (3, 2, 0), (-3, 2, 0), (-3, 0, 2.2), (3, 0, 2.2)]
    f = [[0, 1, 5, 4], [2, 3, 4, 5], [0, 4, 3], [1, 2, 5], [3, 2, 1, 0]]
    g.add(v, f, flat=True)
    return geo_obj(name, g)


def run():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    made = []
    made.append(rock("rock_a", 1, 2.2, 0.7))
    made.append(rock("rock_b", 2, 3.5, 0.55, 1.0))
    made.append(rock("rock_c", 3, 1.4, 0.9))
    made.append(rock("boulder", 4, 7.0, 0.5, 1.0))
    made.append(bush("bush_a", 5))
    made.append(bush("bush_b", 6))
    made += list(palm("palm"))
    made += list(house("house_a", 7.0, 6.0, 3.2, 8))
    made += list(house("house_b", 10.0, 7.0, 3.6, 9))
    made.append(tent("tent"))
    # كل جسم في مكانه (0,0,0) — Godot ياخذ الـ mesh بس
    out = os.path.join(ROOT, "models", "glb", "props.glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_apply=True,
                              export_materials="NONE")
    return {"ok": True, "bytes": os.path.getsize(out),
            "tris": {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in made}}


print("@@JSON@@" + json.dumps(run()))
