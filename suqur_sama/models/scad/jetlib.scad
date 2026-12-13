// أدوات مشتركة لنحت الطيارات. X يمين، Y قدام (الخشم)، Z فوق. الوحدة متر.
// مقطع رقيق عند y (عرض w، ارتفاع h، إزاحة z). sides: عدد الأضلاع (قليل = حواف حادة للشبحية)
module ring(y, w, h, z, sides = 0) {
    translate([0, y, z]) rotate([90, 0, 0])
        scale([max(w, 0.01) / 2, max(h, 0.01) / 2, 1])
            cylinder(r = 1, h = 0.01, center = true, $fn = sides > 0 ? sides : $fn);
}
// جسم منحوت: hull بين كل مقطعين متتاليين. st: [[y, w, h, z], ...]
module loft(st, sides = 0) {
    for (i = [0 : len(st) - 2])
        hull() { ring(st[i][0], st[i][1], st[i][2], st[i][3], sides); ring(st[i+1][0], st[i+1][1], st[i+1][2], st[i+1][3], sides); }
}
// مقطع جناح NACA 00xx
function th(x) = 5 * (0.2969 * sqrt(x) - 0.126 * x - 0.3516 * x * x + 0.2843 * pow(x, 3) - 0.1036 * pow(x, 4));
function foil(t) = concat(
    [for (i = [0 : 14]) let(x = (1 - cos(180 * i / 14)) / 2) [x, th(x) * t]],
    [for (i = [13 : -1 : 1]) let(x = (1 - cos(180 * i / 14)) / 2) [x, -th(x) * t]]);
// مقطع حاد (معيّن) للأسطح الشبحية
function flat(t) = [[0, 0], [0.5, t / 2], [1, 0], [0.5, -t / 2]];
module section(x, y_le, chord, t, z, sharp = false) {
    multmatrix([[0, 0, 1, x], [-chord, 0, 0, y_le], [0, chord, 0, z], [0, 0, 0, 1]])
        linear_extrude(0.01) polygon(sharp ? flat(t) : foil(t));
}
// سطح رافع من الجذر (x=rx، الحافة الأمامية le، وتر chord) للطرف (بعد span، رجوع sweep، وتر tip)
module surf(rx, le, chord, span, sweep, tip, t, dz = 0, z = 0, sharp = false) {
    hull() { section(rx, le, chord, t, z, sharp); section(rx + span, le - sweep, tip, t, z + dz, sharp); }
}
// ذيل عمودي عند x، يميل للخارج بزاوية cant (درجات)
module fin(x, z, le, chord, span, sweep, tip, t, cant = 0, sharp = false) {
    translate([x, 0, z]) rotate([0, cant, 0]) rotate([0, -90, 0]) surf(0, le, chord, span, sweep, tip, t, sharp = sharp);
}
module pair() { children(); mirror([1, 0, 0]) children(); }
// صاروخ جو-جو، مقدمته +Y
module missile(len = 2.8, r = 0.1) {
    rotate([-90, 0, 0]) {
        cylinder(r = r, h = len - 0.35, $fn = 16);
        translate([0, 0, len - 0.35]) cylinder(r1 = r, r2 = 0.01, h = 0.35, $fn = 16);
    }
    for (a = [0, 90]) rotate([0, a, 0]) {
        hull() { translate([0, 0.1, 0]) cube([r * 5, 0.35, 0.02], center = true); translate([0, 0.45, 0]) cube([r * 2, 0.01, 0.02], center = true); }
        hull() { translate([0, len - 0.9, 0]) cube([r * 3.2, 0.2, 0.02], center = true); translate([0, len - 0.65, 0]) cube([0.05, 0.01, 0.02], center = true); }
    }
}
// قنبلة موجّهة
module bomb(len = 2.4, r = 0.17) {
    rotate([-90, 0, 0]) {
        cylinder(r = r * 0.6, h = 0.4, $fn = 16);
        translate([0, 0, 0.4]) cylinder(r1 = r * 0.6, r2 = r, h = 0.3, $fn = 16);
        translate([0, 0, 0.7]) cylinder(r = r, h = len - 1.2, $fn = 16);
        translate([0, 0, len - 0.5]) scale([1, 1, 2]) sphere(r = r * 0.99, $fn = 16);
    }
    for (a = [45, 135]) rotate([0, a, 0]) hull() { translate([0, 0.15, 0]) cube([r * 4, 0.4, 0.02], center = true); translate([0, 0.5, 0]) cube([r * 2, 0.01, 0.02], center = true); }
}
// حامل تحت الجناح
module pylon(x, y, z, len = 1.8) { translate([x, y, z]) cube([0.1, len, 0.28], center = true); }
// فوهة محرك: أنبوب معدني يضيق للخلف، مركز طرفه عند (x, y, z)
module nozzle(x, y, z, r = 0.5, len = 1.2, sides = 16) {
    translate([x, y, z]) rotate([90, 0, 0]) translate([0, 0, -len]) cylinder(r1 = r * 1.06, r2 = r, h = len, $fn = sides);
}
module nozzle_core(x, y, z, r = 0.45, sides = 16) { translate([x, y - 0.03, z]) rotate([90, 0, 0]) cylinder(r = r, h = 0.04, center = true, $fn = sides); }
