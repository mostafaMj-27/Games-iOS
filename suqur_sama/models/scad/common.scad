// أدوات مشتركة لمجسمات الأهداف. X يمين، Y قدام، Z فوق. الوحدة متر.
$fn = 24;
module rbox(s, r = 0.15) { // صندوق بحواف مدوّرة
    hull() for (x = [-1, 1], y = [-1, 1], z = [-1, 1])
        translate([x * (s[0] / 2 - r), y * (s[1] / 2 - r), z * (s[2] / 2 - r)]) sphere(r, $fn = 8);
}
module wheel(r = 0.55, w = 0.4) { rotate([0, 90, 0]) cylinder(r = r, h = w, center = true, $fn = 20); }
module wheels(xs, ys, r = 0.55, z = 0.55) { for (x = xs, y = ys) translate([x, y, z]) wheel(r); }
