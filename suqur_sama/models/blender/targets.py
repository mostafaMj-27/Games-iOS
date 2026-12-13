"""الأهداف الأرضية بشكل واقعي (Blender): منصة صواريخ أرض-جو، رادار، شاحنة عسكرية، قلعة القيادة.
كل هدف GLB بأجزاء مسماة حسب الخامة (camo, cloth, concrete, metal, dark, glass, white, accent).
الجزء اللي يلف (الرأس) تحت Empty اسمه "head" — Godot يلفّه.
  BLENDER_EXE=... python ~/.claude/skills/blender-core/scripts/run_in_blender.py models/blender/targets.py [-- sam radar]
"""
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from jetlib import ROOT, Geo, R, S, T, box, box_pts, cyl, hull, loft_rings  # noqa: E402

PARTS = ["camo", "cloth", "concrete", "metal", "dark", "glass", "white", "accent", "navy"]


def rbox(sx, sy, sz, r, mat):
    """صندوق بحواف مشطوفة (غلاف محدب لصندوقين)"""
    return hull(box_pts(sx, sy - 2 * r, sz - 2 * r, mat) + box_pts(sx - 2 * r, sy, sz - 2 * r, mat)
                + box_pts(sx - 2 * r, sy - 2 * r, sz, mat))


def wheel(P, x, y, r=0.55, w=0.42, z=None):
    """عجلة: إطار أسود بنقشة + جنط معدني + صامولة"""
    z = r if z is None else z
    m = T((x, y, z)) @ R("Z", 90)  # المحور على X
    s = 1 if x > 0 else -1
    P["dark"].add(*loft_rings([(-w / 2, 1.7 * r, 1.7 * r, 0), (-w / 2 + 0.05, 2 * r, 2 * r, 0),
                               (w / 2 - 0.05, 2 * r, 2 * r, 0), (w / 2, 1.7 * r, 1.7 * r, 0)], 24), m)
    for k in range(12):  # نقشة الإطار
        a = 360 * k / 12
        P["dark"].add(*box(0.08, w * 0.8, 0.06), m @ R("Y", a) @ T((0, 0, r + 0.01)), flat=True)
    P["metal"].add(*cyl(r * 0.55, r * 0.55, 0.04, 16), m @ T((0, s * w / 2 - (0.02 if s > 0 else 0.02), 0))
                   @ R("Z", 0 if s > 0 else 180))
    P["dark"].add(*cyl(r * 0.16, r * 0.12, 0.09, 8), m @ T((0, s * (w / 2 + 0.02), 0)) @ R("Z", 0 if s > 0 else 180))


def fender(P, x, y, r, part="camo"):
    """رفرف فوق العجلة (نص أسطوانة)"""
    v, f = [], []
    n = 10
    for i in range(n + 1):
        a = math.pi * i / n
        for (dx, rr) in [(-0.25, r + 0.12), (0.25, r + 0.12), (0.25, r + 0.17), (-0.25, r + 0.17)]:
            v.append((dx, rr * math.cos(a), rr * math.sin(a)))
    for i in range(n):
        for k in range(4):
            a_, b_ = i * 4 + k, i * 4 + (k + 1) % 4
            f.append([a_, b_, b_ + 4, a_ + 4])
    f.append([0, 1, 2, 3][::-1])
    f.append([n * 4 + k for k in range(4)])
    P[part].add(v, f, T((x, y, r)), flat=True)


def cab(P, y, w=2.5, ln=2.1, h=1.9, z=1.1):
    """كابينة سائق بزجاج أمامي مايل وجانبي"""
    m = T((0, y, z + h / 2))
    pts = box_pts(w, ln, h * 0.55, T((0, y, z + h * 0.275))) + box_pts(w - 0.2, ln - 0.5, 0.1, T((0, y - 0.22, z + h)))
    P["camo"].add(*hull(pts), flat=True)
    # الزجاج الأمامي المايل
    gy = y + ln / 2 - 0.14
    P["glass"].add(*box(w - 0.35, 0.04, h * 0.36), T((0, gy, z + h * 0.74)) @ R("X", -22), flat=True)
    for s in (-1, 1):
        P["glass"].add(*box(0.04, ln * 0.4, h * 0.3), T((s * (w / 2 + 0.005), y + 0.15, z + h * 0.74)), flat=True)
        # مرايا
        P["dark"].add(*box(0.05, 0.12, 0.3), T((s * (w / 2 + 0.25), y + ln / 2 - 0.25, z + h * 0.75)), flat=True)
        P["dark"].add(*box(0.25, 0.04, 0.04), T((s * (w / 2 + 0.12), y + ln / 2 - 0.25, z + h * 0.75)), flat=True)
        # أنوار أمامية
        P["white"].add(*cyl(0.11, 0.11, 0.06, 12), T((s * (w / 2 - 0.35), y + ln / 2, z + 0.25)))
    # الشبك الأمامي + المصد
    for i in range(6):
        P["dark"].add(*box(w * 0.55, 0.04, 0.05), T((0, y + ln / 2 + 0.01, z + 0.18 + i * 0.09)), flat=True)
    P["metal"].add(*box(w + 0.1, 0.22, 0.25), T((0, y + ln / 2 + 0.12, z - 0.12)), flat=True)
    return m


# ---------------- منصة صواريخ أرض-جو على شاحنة 8×8 ----------------
def sam(P, H):
    # الشاسيه والعجلات
    P["dark"].add(*box(1.3, 9.6, 0.4), T((0, 0, 0.95)), flat=True)
    for y in [-3.6, -2.2, 1.6, 3.0]:
        for x in [-1.2, 1.2]:
            wheel(P, x, y, 0.6, 0.45)
            fender(P, x, y, 0.6)
    cab(P, 3.9, w=2.7, ln=2.2, h=1.9, z=1.2)
    # جسم الشاحنة الخلفي + صناديق جانبية + سلالم
    P["camo"].add(*rbox(2.7, 7.2, 0.7, 0.08, T((0, -0.9, 1.5))), flat=True)
    for s in (-1, 1):
        for y in [-3.0, -0.6]:
            P["camo"].add(*rbox(0.35, 1.5, 0.55, 0.05, T((s * 1.45, y, 1.55))), flat=True)
            P["metal"].add(*box(0.02, 1.2, 0.03), T((s * 1.63, y, 1.68)), flat=True)
        # أرجل تثبيت هيدروليك
        P["metal"].add(*cyl(0.09, 0.09, 1.2, 10), T((s * 1.3, -4.3, 0.45)) @ R("X", 90))
        P["dark"].add(*cyl(0.3, 0.3, 0.06, 12), T((s * 1.3, -4.3, 0.42)) @ R("X", 90))
    # مولد كهربا وخزان
    P["camo"].add(*rbox(2.2, 1.0, 1.0, 0.1, T((0, 2.2, 2.3))), flat=True)
    for i in range(7):
        P["dark"].add(*box(1.6, 0.02, 0.05), T((0, 2.71, 2.0 + i * 0.1)), flat=True)
    P["metal"].add(*cyl(0.08, 0.08, 1.0, 8), T((0.8, 2.4, 2.8)) @ R("X", 90))
    # قاعدة الدوران
    P["metal"].add(*cyl(1.15, 1.15, 0.3, 32), T((0, -2.3, 1.85)) @ R("X", 90))
    # ---- الرأس (القاذف) حول (0,-2.3,2.15) ----
    hp = Vector((0, -2.3, 2.15))
    hm = T(hp)
    H["camo"].add(*rbox(2.0, 2.4, 0.55, 0.06, hm @ T((0, 0, 0.28))), flat=True)
    tilt = hm @ T((0, -1.3, 0.75)) @ R("X", 55)  # المفصل ورا، والحاويات ترتفع لقدام
    for s in (-1, 1):  # ذراعين رفع
        H["camo"].add(*rbox(0.25, 2.0, 0.4, 0.04, hm @ T((s * 1.0, -0.6, 1.3)) @ R("X", 55)), flat=True)
        H["metal"].add(*cyl(0.09, 0.09, 2.2, 10), hm @ T((s * 0.75, 0.6, 0.5)) @ R("X", 150))  # مكبس الرفع
    # أربع حاويات صواريخ مربعة مع أطراف
    for x in (-0.45, 0.45):
        for zz in (0.0, 0.9):
            c = tilt @ T((x, 0, zz))
            H["camo"].add(*rbox(0.82, 6.4, 0.82, 0.05, c @ T((0, 3.2, 0))), flat=True)
            for yy in (0.6, 3.2, 5.6):  # أحزمة
                H["metal"].add(*box(0.86, 0.12, 0.86), c @ T((0, yy, 0)), flat=True)
            H["dark"].add(*box(0.7, 0.02, 0.7), c @ T((0, 6.41, 0)), flat=True)
            H["accent"].add(*box(0.3, 0.02, 0.3), c @ T((0, 6.42, 0)), flat=True)  # غطاء أحمر
    # حساس توجيه صغير
    H["white"].add(*cyl(0.25, 0.25, 0.4, 16), hm @ T((0.8, 0.9, 0.7)) @ R("X", 90))
    return hp


# ---------------- رادار على مقطورة ----------------
def radar(P, H):
    P["dark"].add(*box(1.4, 8.6, 0.35), T((0, 0, 0.95)), flat=True)
    for y in [-2.8, -1.5, 2.6]:
        for x in [-1.15, 1.15]:
            wheel(P, x, y, 0.55, 0.42)
            fender(P, x, y, 0.55)
    cab(P, 3.4, w=2.5, ln=1.9, h=1.8, z=1.1)
    # كابينة التشغيل (شلتر) بباب وسلم ومكيفات
    sh = T((0, -0.9, 2.45))
    P["camo"].add(*rbox(2.5, 4.4, 2.4, 0.08, sh), flat=True)
    P["dark"].add(*box(0.9, 0.04, 1.8), sh @ T((0, -2.21, -0.15)), flat=True)
    P["metal"].add(*box(0.06, 0.05, 0.15), sh @ T((0.35, -2.25, -0.1)), flat=True)
    for i in range(4):  # سلم
        P["metal"].add(*box(0.8, 0.25, 0.04), T((0, -3.35 - i * 0.1, 1.15 - i * 0.28)), flat=True)
    for s in (-1, 1):
        P["camo"].add(*rbox(0.4, 1.0, 0.8, 0.05, sh @ T((s * 1.45, 1.0, 0.4))), flat=True)
        for i in range(6):
            P["dark"].add(*box(0.02, 0.8, 0.04), sh @ T((s * 1.66, 1.0, 0.1 + i * 0.1)), flat=True)
        # أرجل تثبيت
        P["metal"].add(*cyl(0.09, 0.09, 1.3, 10), T((s * 1.7, -3.0, 0.3)) @ R("Z", 90) @ R("X", 90))
        P["metal"].add(*box(0.8, 0.15, 0.15), T((s * 1.3, -3.0, 0.95)), flat=True)
        P["dark"].add(*cyl(0.28, 0.28, 0.05, 12), T((s * 1.7, -3.0, 0.05)) @ R("X", 90))
    # هوائي اتصالات وضوء أحمر
    P["metal"].add(*cyl(0.03, 0.015, 3.0, 6), T((1.0, -2.7, 3.6)) @ R("X", 90))
    P["accent"].add(*cyl(0.08, 0.08, 0.1, 8), T((1.0, -2.7, 6.6)) @ R("X", 90))
    # برج الدوران
    P["metal"].add(*cyl(0.7, 0.6, 1.4, 20), T((0, -0.9, 3.65)) @ R("X", 90))
    # ---- الرأس: لوحة رادار (مصفوفة) على حامل ----
    hp = Vector((0, -0.9, 5.05))
    hm = T(hp)
    H["metal"].add(*cyl(0.75, 0.75, 0.3, 24), hm @ R("X", 90))
    for s in (-1, 1):
        H["camo"].add(*rbox(0.25, 0.6, 1.8, 0.04, hm @ T((s * 1.4, 0.2, 0.9))), flat=True)
    H["camo"].add(*box(2.9, 0.3, 0.3), hm @ T((0, 0.2, 0.35)), flat=True)
    panel = hm @ T((0, 0.45, 2.0)) @ R("X", -18)
    H["camo"].add(*rbox(5.6, 0.45, 3.2, 0.06, panel), flat=True)
    H["white"].add(*box(5.2, 0.05, 2.8), panel @ T((0, 0.24, 0)), flat=True)
    for i in range(1, 8):  # شبكة العناصر
        H["dark"].add(*box(0.03, 0.03, 2.8), panel @ T((-2.6 + i * 0.65, 0.27, 0)), flat=True)
    for i in range(1, 4):
        H["dark"].add(*box(5.2, 0.03, 0.03), panel @ T((0, 0.27, -1.4 + i * 0.7)), flat=True)
    # هوائي تعريف صغير فوق اللوحة
    H["camo"].add(*box(5.0, 0.25, 0.3), panel @ T((0, 0.0, 1.8)), flat=True)
    return hp


# ---------------- شاحنة عسكرية 6×6 بغطاء قماش ----------------
def truck(P, H):
    P["dark"].add(*box(1.2, 7.4, 0.35), T((0, 0, 0.9)), flat=True)
    for y in [-2.7, -1.4, 2.3]:
        for x in [-1.1, 1.1]:
            wheel(P, x, y, 0.52, 0.4)
    for x in [-1.1, 1.1]:
        fender(P, x, 2.3, 0.52)
    # غطاء المحرك + الكابينة
    P["camo"].add(*rbox(2.1, 1.4, 0.9, 0.12, T((0, 3.0, 1.5))), flat=True)
    cab(P, 1.75, w=2.4, ln=1.6, h=1.85, z=1.05)
    for i in range(7):
        P["dark"].add(*box(1.3, 0.03, 0.05), T((0, 3.71, 1.2 + i * 0.08)), flat=True)
    P["metal"].add(*cyl(0.07, 0.07, 1.6, 8), T((1.05, 1.1, 1.6)) @ R("X", 90))  # عادم
    # صندوق الحمولة
    P["camo"].add(*box(2.5, 4.4, 0.15), T((0, -1.6, 1.2)), flat=True)
    for s in (-1, 1):
        P["camo"].add(*box(0.06, 4.4, 0.5), T((s * 1.22, -1.6, 1.5)), flat=True)
        for k in range(8):
            P["camo"].add(*box(0.08, 0.06, 0.5), T((s * 1.26, -3.7 + k * 0.6, 1.5)), flat=True)
    P["camo"].add(*box(2.5, 0.06, 0.5), T((0, -3.8, 1.5)), flat=True)
    # غطاء القماش: أقواس + قماش مقوس
    v, f = [], []
    n = 12
    for j, y in enumerate([0.55, -3.75]):
        for i in range(n + 1):
            a = math.pi * i / n
            v.append((1.22 * math.cos(a), y, 1.75 + 0.6 * math.sin(a) + (1 - abs(math.cos(a))) * 0.35))
    for i in range(n):
        f.append([i, i + 1, n + 2 + i, n + 1 + i][::-1])
    f.append(list(range(n + 1)))
    f.append([n + 1 + i for i in range(n + 1)][::-1])
    # جوانب القماش العمودية
    P["cloth"].add(v, f)
    for s in (-1, 1):
        P["cloth"].add(*box(0.04, 4.3, 0.5), T((s * 1.22, -1.6, 1.5 + 0.25 + 0.0)), flat=True)
    for k in range(5):  # أحبال/أقواس بارزة
        y = 0.4 - k * 1.0
        av, af = [], []
        for i in range(n + 1):
            a = math.pi * i / n
            rr = 1.24
            av.append((rr * math.cos(a), y, 1.75 + 0.62 * math.sin(a) + (1 - abs(math.cos(a))) * 0.35))
            av.append((rr * math.cos(a), y - 0.06, 1.75 + 0.62 * math.sin(a) + (1 - abs(math.cos(a))) * 0.35))
        for i in range(n):
            af.append([2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1])
        P["cloth"].add(av, af + [fc[::-1] for fc in af])
    # عجلة احتياط + جركنات
    wheel(P, 1.35, 0.9, 0.45, 0.3, z=1.4)
    for k in range(2):
        P["camo"].add(*rbox(0.15, 0.35, 0.48, 0.03, T((-1.32, 0.6 - k * 0.4, 1.5))), flat=True)
    return None


# ---------------- قلعة القيادة (الزعيم) ----------------
def fortress(P, H):
    # منصة خرسانية مشطوفة + جدار سداسي مايل
    P["concrete"].add(*hull([(18 * math.cos(a), 18 * math.sin(a), z) for a in [i * math.pi / 3 + 0.5236 for i in range(6)]
                             for z in (0,)] + [(15 * math.cos(a), 15 * math.sin(a), 7.0) for a in
                                               [i * math.pi / 3 + 0.5236 for i in range(6)]]), flat=True)
    # فتحات إطلاق نار في الجدار + أبواب
    for i in range(6):
        a = i * math.pi / 3
        c = Vector((16.8 * math.cos(a), 16.8 * math.sin(a), 4.2))
        rot = R("Z", math.degrees(a) - 90) @ R("X", 22)
        P["dark"].add(*box(2.2, 0.3, 0.45), T(c) @ rot, flat=True)
        if i % 3 == 0:
            P["dark"].add(*box(3.0, 0.3, 2.6), T(Vector((17.4 * math.cos(a), 17.4 * math.sin(a), 1.3))) @ R("Z", math.degrees(a) - 90) @ R("X", 22), flat=True)
    # أكياس رمل حول القاعدة
    for k in range(48):
        a = 2 * math.pi * k / 48
        for row in range(2):
            aa = a + (math.pi / 48 if row else 0)
            P["cloth"].add(*rbox(1.6, 0.8, 0.45, 0.18, T((22 * math.cos(aa), 22 * math.sin(aa), 0.25 + row * 0.42)) @ R("Z", math.degrees(aa) + 90)), flat=True)
    # المبنى الثاني (برج القيادة) + شبابيك مراقبة
    P["concrete"].add(*hull([(9 * math.cos(a), 9 * math.sin(a), 7) for a in [i * math.pi / 4 for i in range(8)]]
                            + [(7.5 * math.cos(a), 7.5 * math.sin(a), 19) for a in [i * math.pi / 4 for i in range(8)]]), flat=True)
    for i in range(8):
        a = i * math.pi / 4 + math.pi / 8
        P["glass"].add(*box(3.2, 0.2, 1.1), T((7.75 * math.cos(a), 7.75 * math.sin(a), 17.0)) @ R("Z", math.degrees(a) - 90) @ R("X", 7), flat=True)
    P["concrete"].add(*cyl(8.4, 8.4, 0.8, 8), T((0, 0, 19.0)) @ R("X", 90) @ R("Y", 22.5))
    # قبة رادار بيضاء
    dome = []
    for i in range(0, 10):
        t = math.pi / 2 * i / 9
        for j in range(24):
            p = 2 * math.pi * j / 24
            dome.append((3.6 * math.cos(t) * math.cos(p), -9 + 3.6 * math.cos(t) * math.sin(p) + 13, 19.8 + 3.6 * math.sin(t)))
    P["white"].add(*hull(dome))
    # أبراج إنارة/هوائيات + أضواء حمراء
    for i in range(6):
        a = i * math.pi / 3 + 0.5236
        x, y = 13.5 * math.cos(a), 13.5 * math.sin(a)
        P["metal"].add(*cyl(0.25, 0.15, 9.0, 8), T((x, y, 8.5)) @ R("X", 90))
        P["accent"].add(*cyl(0.4, 0.4, 0.5, 10), T((x, y, 17.5)) @ R("X", 90))
    # مدفع رشاش مضاد طيران (رباعي) على الجدار
    for i in (1, 4):
        a = i * math.pi / 3 + 0.5236
        c = T((14.5 * math.cos(a), 14.5 * math.sin(a), 7.0))
        P["camo"].add(*cyl(1.0, 1.0, 0.6, 16), c @ R("X", 90))
        P["camo"].add(*rbox(1.4, 1.2, 0.9, 0.1, c @ T((0, 0, 1.0))), flat=True)
        for s in (-0.35, 0.35):
            for zz in (0.9, 1.25):
                P["dark"].add(*cyl(0.07, 0.07, 2.4, 8), c @ T((s, 0.5, zz)) @ R("X", -30))
    # ---- الرأس: صحن رادار كبير فوق البرج ----
    hp = Vector((0, -4.0, 19.8))
    hm = T(hp)
    H["metal"].add(*cyl(1.2, 0.9, 2.5, 16), hm @ R("X", 90))
    H["metal"].add(*box(4.5, 0.6, 0.6), hm @ T((0, 0, 2.8)), flat=True)
    dish = hm @ T((0, 0.6, 5.2)) @ R("X", -60)
    rings = []
    for i in range(9):
        r = 6.5 * i / 8
        rings.append((-(r * r) / 18.0, 2 * r + 0.01, 2 * r + 0.01, 0))
    dv, df = loft_rings(rings, 36, cap=False)
    H["white"].add(dv, df, dish @ R("X", 90))
    H["white"].add(dv, [fc[::-1] for fc in df], dish @ R("X", 90) @ T((0, -0.12, 0)))
    for k in range(3):  # حوامل المغذّي
        a = 2 * math.pi * k / 3
        H["metal"].add(*cyl(0.06, 0.06, 4.0, 6), dish @ T((4.8 * math.cos(a), 4.8 * math.sin(a), 0.4))
                       @ R("X", 0))
    H["dark"].add(*cyl(0.4, 0.4, 0.8, 12), dish @ T((0, 0, 3.8)) @ R("X", 90))
    H["accent"].add(*cyl(0.35, 0.35, 0.3, 10), hm @ T((0, 0, 3.3)) @ R("X", 90))
    return hp


# ---------------- مدمّرة بحرية ----------------
def ship(P, H):
    """سفينة حربية طولها 64 متر: هيكل بمقدمة حادة، جسر قيادة، مدخنة، مدفع، خلايا صواريخ، صاري برادار يلف"""
    nv = P["navy"]
    st = [(31.5, 0.3), (28, 3.6), (22, 6.4), (12, 7.8), (0, 8.0), (-20, 7.8), (-29, 7.0), (-31, 6.4)]
    deck = [3.6, 3.3, 3.0, 2.9, 2.9, 2.9, 3.0, 3.0]
    for k in range(len(st) - 1):
        pts = []
        for (y, w), dz in [(st[k], deck[k]), (st[k + 1], deck[k + 1])]:
            pts += [(w / 2, y, dz), (-w / 2, y, dz), (w * 0.3, y, -1.5), (-w * 0.3, y, -1.5)]
        nv.add(*hull(pts), flat=True)
    # خط الماء (أحمر غامق) وحافة السطح
    for k in range(len(st) - 1):
        (y0, w0), (y1, w1) = st[k], st[k + 1]
        P["dark"].add(*hull([(w0 * 0.42, y0, 0.25), (-w0 * 0.42, y0, 0.25), (w1 * 0.42, y1, 0.25), (-w1 * 0.42, y1, 0.25),
                             (w0 * 0.38, y0, -0.2), (-w0 * 0.38, y0, -0.2), (w1 * 0.38, y1, -0.2), (-w1 * 0.38, y1, -0.2)]), flat=True)
    # جسر القيادة والبرج
    nv.add(*rbox(7.0, 10.0, 3.0, 0.2, T((0, 6.0, 4.4))), flat=True)
    nv.add(*hull(box_pts(6.0, 6.0, 2.6, T((0, 7.0, 7.2))) + box_pts(5.2, 4.4, 0.2, T((0, 7.3, 8.6)))), flat=True)
    P["glass"].add(*box(5.0, 0.1, 0.8), T((0, 10.05, 7.5)) @ R("X", -12), flat=True)
    for s_ in (-1, 1):
        P["glass"].add(*box(0.1, 4.0, 0.7), T((s_ * 3.02, 7.2, 7.5)), flat=True)
    # الصاري
    P["metal"].add(*cyl(0.35, 0.2, 9.0, 8), T((0, 5.5, 8.6)) @ R("X", 90))
    for zz in (11.0, 13.5):
        P["metal"].add(*box(4.0, 0.2, 0.2), T((0, 5.5, zz)), flat=True)
    P["accent"].add(*cyl(0.2, 0.2, 0.3, 8), T((0, 5.5, 17.6)) @ R("X", 90))
    # المدخنة
    nv.add(*hull(box_pts(3.0, 4.5, 0.2, T((0, -4.0, 4.0))) + box_pts(2.4, 3.4, 0.2, T((0, -4.8, 9.0)))), flat=True)
    P["dark"].add(*box(2.0, 3.0, 0.1), T((0, -4.8, 9.12)), flat=True)
    # مبنى خلفي + منصة هليكوبتر
    nv.add(*rbox(6.6, 9.0, 3.0, 0.2, T((0, -11.5, 4.4))), flat=True)
    P["white"].add(*box(5.0, 0.3, 0.02), T((0, -24.0, 3.02)), flat=True)
    P["white"].add(*box(0.3, 5.0, 0.02), T((0, -24.0, 3.02)), flat=True)
    # مدفع أمامي (قبة + سبطانة)
    P["navy"].add(*cyl(1.9, 1.6, 0.6, 20), T((0, 20.0, 3.1)) @ R("X", 90))
    P["navy"].add(*hull([(1.6 * math.cos(a), 20.0 + 1.6 * math.sin(a), 3.7) for a in [i * math.tau / 16 for i in range(16)]]
                        + [(1.0 * math.cos(a), 20.6 + 1.0 * math.sin(a), 5.0) for a in [i * math.tau / 16 for i in range(16)]]), flat=True)
    P["dark"].add(*cyl(0.18, 0.14, 6.0, 10), T((0, 21.0, 4.4)) @ R("X", 4))
    # خلايا الصواريخ العمودية (قدام وورا)
    for (cy_, nx, ny) in [(14.5, 4, 2), (-17.0, 4, 3)]:
        P["metal"].add(*box(nx * 1.0 + 0.4, ny * 1.0 + 0.4, 0.3), T((0, cy_, 3.05)), flat=True)
        for i in range(nx):
            for j in range(ny):
                P["dark"].add(*box(0.8, 0.8, 0.05), T((-nx / 2 + 0.5 + i, cy_ - ny / 2 + 0.5 + j, 3.22)), flat=True)
    # قوارب نجاة
    for s_ in (-1, 1):
        P["white"].add(*rbox(1.2, 4.5, 1.0, 0.4, T((s_ * 3.9, -1.0, 5.0))), flat=True)
    # ---- الرأس: رادار مسطح يلف فوق الصاري ----
    hp = Vector((0, 5.5, 15.2))
    H["metal"].add(*cyl(0.4, 0.4, 0.5, 10), T(hp) @ R("X", 90))
    H["white"].add(*rbox(4.4, 0.4, 1.4, 0.1, T(hp) @ T((0, 0, 1.2))), flat=True)
    H["dark"].add(*box(4.0, 0.05, 1.0), T(hp) @ T((0, 0.22, 1.2)), flat=True)
    return hp


# ---------------- ملجأ طيارات خرساني (مطار العدو) ----------------
def hangar(P, H):
    """ملجأ مقوّس: قشرة خرسانية + باب أمامي معدني + جدار خلفي + أرضية"""
    W, D, Hh = 13.0, 34.0, 10.0
    n = 16
    v, f = [], []
    for j, y in enumerate([-D / 2, D / 2]):
        for i in range(n + 1):
            a = math.pi * i / n
            for r in (1.0, 1.09):
                v.append((W * r * math.cos(a), y, Hh * r * math.sin(a)))
    ring = (n + 1) * 2
    for i in range(n):
        o0, i0 = 2 * i + 1, 2 * i
        o1, i1 = 2 * (i + 1) + 1, 2 * (i + 1)
        f.append([o0, o1, o1 + ring, o0 + ring][::-1])  # خارج
        f.append([i0, i1, i1 + ring, i0 + ring])  # داخل
        f.append([i0, i1, o1, o0])  # الحافة الخلفية
        f.append([i0 + ring, o0 + ring, o1 + ring, i1 + ring])  # الأمامية
    P["concrete"].add(v, f)
    # الجدار الخلفي
    back = [(W * math.cos(math.pi * i / n), -D / 2, Hh * math.sin(math.pi * i / n)) for i in range(n + 1)]
    P["concrete"].add(*hull(back + [(x, y - 1.2, z) for (x, y, z) in back]), flat=True)
    # الباب الأمامي (نصين، مفتوح شوي)
    for s_ in (-1, 1):
        pts = [(s_ * x, D / 2 + 0.5, Hh * math.sin(math.acos(min(abs(x) / W, 1.0)))) for x in [1.6 + (W - 1.6) * k / 8 for k in range(9)]]
        pts += [(s_ * 1.6, D / 2 + 0.5, 0.0), (s_ * W, D / 2 + 0.5, 0.0)]
        pts += [(x, y + 0.8, z) for (x, y, z) in pts]
        P["metal"].add(*hull(pts), flat=True)
    # منحدر/أرضية أمامية
    P["concrete"].add(*box(2 * W + 6, 14.0, 0.3), T((0, D / 2 + 7.0, 0.0)), flat=True)
    # تراب وعشب فوق القشرة (تمويه)
    P["camo"].add(*hull([(W * 0.8 * math.cos(a), y, Hh * 1.1 * math.sin(a)) for a in [math.pi * i / 10 for i in range(11)] for y in (-D / 2 + 2, D / 2 - 6)]), flat=True)
    return None


TARGETS = {"sam": sam, "radar": radar, "truck": truck, "fortress": fortress, "ship": ship, "hangar": hangar}


def build_target(name):
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    P = {p: Geo() for p in PARTS}
    H = {p: Geo() for p in PARTS}
    hp = TARGETS[name](P, H)
    tris = 0
    for p, g in P.items():
        if g.v:
            ob = g.to_object(p)
            tris += len(ob.data.polygons)
    if hp is not None:
        head = bpy.data.objects.new("head", None)
        head.location = hp
        bpy.context.scene.collection.objects.link(head)
        for p, g in H.items():
            if g.v:
                # نخلي هندسة الرأس حول نقطة الدوران
                g.v = [(x - hp.x, y - hp.y, z - hp.z) for (x, y, z) in g.v]
                ob = g.to_object("head_" + p)
                ob.parent = head
                tris += len(ob.data.polygons)
    out = os.path.join(ROOT, "models", "glb", name + ".glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_apply=True,
                              export_materials="NONE")
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "models", "blender", name + ".blend"))
    return {"ok": True, "name": name, "bytes": os.path.getsize(out), "faces": tris}


if __name__ == "__main__" or True:
    names = (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) or list(TARGETS)
    for n in names:
        print("@@JSON@@" + json.dumps(build_target(n)), flush=True)
