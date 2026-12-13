"""غرفة القيادة (مشتركة لكل الطيارات). عين الطيار عند (0,0,0)، Y للأمام، Z فوق، بالمتر.
الشاشات = Empty بأسماء scr_* و hud: مكانها واتجاهها (وجهها -Y نحو الطيار) وحجمها في scale (x=العرض، z=الارتفاع).
Godot يحط فوقها شاشات حية (SubViewport).
  BLENDER_EXE=... python ~/.claude/skills/blender-core/scripts/run_in_blender.py models/blender/cockpit.py
"""
import json
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from jetlib import ROOT, Geo, R, T, Vector, box, box_pts, cyl, hull  # noqa: E402

# اللوحة الرئيسية: مركزها ومَيلها (أعلاها مايل نحو الطيار)
PANEL = T((0, 0.8, -0.42)) @ R("X", 20)
FACE_Y = -0.121  # وجه اللوحة (محلي)
# الشاشات على وجه اللوحة: (x, z محلي، العرض، الارتفاع)
SCREENS = {
    "scr_up": (0.0, 0.165, 0.27, 0.07),
    "scr_l": (-0.215, -0.02, 0.17, 0.17),
    "scr_r": (0.215, -0.02, 0.17, 0.17),
    "scr_c": (0.0, -0.02, 0.11, 0.17),
    "scr_b": (0.0, -0.165, 0.30, 0.06),
}


def arch(g, y, rx, z0, height, t=0.022, d=0.03, n=28):
    """قوس إطار القمرة من حافة لحافة فوق الرأس (مقطع مستطيل)"""
    v, f = [], []
    for i in range(n + 1):
        a = math.pi * i / n
        c, s = math.cos(a), math.sin(a)
        for (dr, dy) in [(0, -d / 2), (0, d / 2), (t, d / 2), (t, -d / 2)]:
            v.append(((rx + dr) * c, y + dy, z0 + (height + dr) * s))
    for i in range(n):
        for k in range(4):
            a, b = i * 4 + k, i * 4 + (k + 1) % 4
            f.append([a, b, b + 4, a + 4])
    g.add(v, f, flat=True)


def build(P):
    body, frame, btn, grip = P["body"], P["frame"], P["buttons"], P["grip"]
    # اللوحة: كتلة مشطوفة الحواف
    pts = box_pts(0.8, 0.22, 0.46, PANEL) + box_pts(0.72, 0.24, 0.5, PANEL)
    body.add(*hull(pts), flat=True)
    # مظلة فوق اللوحة (تحجب الشمس عن الشاشات) بحافة مدوّرة
    shade = []
    for i in range(9):
        a = math.pi * i / 8
        for x in (-0.38, 0.38):
            shade.append((x, 0.6 + 0.035 * math.sin(a), -0.175 + 0.035 * math.cos(a)))
    shade += box_pts(0.8, 0.3, 0.05, T((0, 0.78, -0.17)))
    body.add(*hull(shade), flat=True)
    # الحامل تحت اللوحة + الكونسولات الجانبية
    body.add(*box(0.28, 0.4, 0.35), T((0, 0.66, -0.78)), flat=True)
    for side in (-1, 1):
        body.add(*hull(box_pts(0.17, 0.95, 0.1, T((0.43 * side, 0.08, -0.47)) @ R("Y", 8 * side))
                       + box_pts(0.17, 0.95, 0.02, T((0.45 * side, 0.08, -0.6)))), flat=True)
        # أزرار ومفاتيح على الكونسول
        for row in range(5):
            for col in range(3):
                x = 0.43 * side + (col - 1) * 0.045
                y = -0.25 + row * 0.13
                btn.add(*cyl(0.011, 0.009, 0.018, 10), T((x, y, -0.425)) @ R("X", 90))
        # لوحات صغيرة فوق الكونسول
        for k in range(3):
            body.add(*box(0.13, 0.08, 0.008), T((0.43 * side, 0.3 + k * 0.1 - 0.5, -0.418)), flat=True)
        # سكة حافة القمرة
        frame.add(*box(0.05, 1.7, 0.06), T((0.5 * side, 0.15, -0.33)), flat=True)
    # ذراع الدفع (يسار) وعصا التحكم (وسط)
    grip.add(*box(0.035, 0.05, 0.13), T((-0.4, 0.0, -0.36)) @ R("X", -15), flat=True)
    grip.add(*hull(box_pts(0.06, 0.09, 0.05, T((-0.4, 0.02, -0.29)) @ R("X", -15))), flat=True)
    grip.add(*cyl(0.016, 0.016, 0.2, 12), T((0, 0.36, -0.78)) @ R("X", 80))
    grip.add(*hull(box_pts(0.05, 0.06, 0.1, T((0, 0.4, -0.55)) @ R("X", -12))
                   + box_pts(0.04, 0.03, 0.03, T((0, 0.42, -0.5)))), flat=True)
    btn.add(*cyl(0.009, 0.009, 0.015, 8), T((0, 0.43, -0.49)) @ R("X", 90))
    # قوس القمرة الأمامي + إطار جانبي
    arch(frame, 0.56, 0.5, -0.33, 0.62)
    arch(frame, -0.35, 0.52, -0.33, 0.66)
    # الـ HUD: عمودين وإطار فوق المظلة
    for side in (-1, 1):
        frame.add(*box(0.014, 0.014, 0.17), T((0.12 * side, 0.6, -0.08)) @ R("X", -10), flat=True)
    frame.add(*box(0.26, 0.016, 0.014), T((0, 0.6, 0.0)), flat=True)

    # إطارات الشاشات وأزرارها الجانبية
    for name, (x, z, w, h) in SCREENS.items():
        m = PANEL @ T((x, FACE_Y, z))
        for (bx, bz, sx, sz) in [(0, h / 2 + 0.008, w + 0.03, 0.014), (0, -h / 2 - 0.008, w + 0.03, 0.014),
                                 (w / 2 + 0.008, 0, 0.014, h + 0.016), (-w / 2 - 0.008, 0, 0.014, h + 0.016)]:
            btn.add(*box(sx, 0.012, sz), m @ T((bx, -0.004, bz)), flat=True)
        if name in ("scr_l", "scr_r"):
            for k in range(5):
                zz = -h / 2 + h * (k + 0.5) / 5
                for sx in (-1, 1):
                    btn.add(*box(0.014, 0.012, 0.016), m @ T((sx * (w / 2 + 0.026), -0.006, zz)), flat=True)


def run():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    parts = {p: Geo() for p in ["body", "frame", "buttons", "grip"]}
    build(parts)
    tris = {}
    for p, g in parts.items():
        ob = g.to_object(p)
        tris[p] = sum(len(f.vertices) - 2 for f in ob.data.polygons)
    # أماكن الشاشات
    def empty(name, mat, w, h):
        e = bpy.data.objects.new(name, None)
        loc, rot, _ = mat.decompose()
        e.location = loc
        e.rotation_mode = "QUATERNION"
        e.rotation_quaternion = rot
        e.scale = (w, 1, h)
        bpy.context.scene.collection.objects.link(e)
    for name, (x, z, w, h) in SCREENS.items():
        empty(name, PANEL @ T((x, FACE_Y - 0.003, z)), w, h)
    empty("hud", T((0, 0.6, -0.075)) @ R("X", -10), 0.23, 0.15)
    out = os.path.join(ROOT, "models", "glb", "cockpit.glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_apply=True,
                              export_materials="NONE")
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "models", "blender", "cockpit.blend"))
    return {"ok": True, "glb": out, "bytes": os.path.getsize(out), "tris": tris}


print("@@JSON@@" + json.dumps(run()))
