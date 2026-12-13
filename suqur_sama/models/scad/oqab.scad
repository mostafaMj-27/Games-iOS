// «عُقاب» — طيارة هجوم أرضي مدرّعة: جناح مستقيم، محركين في جوانب الجسم، مدفع ثقيل، حمولة كبيرة. الطول ~15.5م
include <jetlib.scad>
part = "all";
$fn = 40;

module skin() {
    loft([[7.8, 0.02, 0.02, -0.1], [7.3, 0.4, 0.4, -0.1], [6.2, 0.85, 0.85, -0.02], [4.8, 1.15, 1.15, 0.08],
          [3.0, 1.3, 1.3, 0.12], [0.0, 1.3, 1.25, 0.1], [-3.5, 1.1, 1.1, 0.12], [-6.2, 0.7, 0.8, 0.3], [-7.6, 0.4, 0.5, 0.45]]);
    // نسيلات المحركين على جانبي الجسم
    pair() translate([1.45, 0, 0.07]) loft([[2.4, 0.05, 0.05, 0.0], [2.2, 0.95, 1.0, 0.0], [1.6, 1.05, 1.1, 0.0], [-2.5, 1.0, 1.05, 0.05], [-4.4, 0.9, 0.9, 0.1]]);
    pair() hull() { translate([0.6, 1.5, 0.05]) cube([0.1, 1.0, 0.7], center = true); translate([1.1, 1.5, 0.05]) cube([0.1, 1.0, 0.7], center = true); }
    pair() {
        surf(0.6, 1.2, 3.6, 6.8, 1.0, 2.0, 0.07, 0.25, -0.15);  // جناح مستقيم سميك
        surf(0.4, -5.4, 2.0, 2.6, 0.9, 1.1, 0.05, 0, 0.35);      // الذيل الأفقي
        for (x = [2.2, 3.6, 5.0, 6.3]) pylon(x, -0.3, -0.48 + x * 0.035, 1.6);
        surf(7.35, 0.9, 2.2, 0.5, 0.5, 1.2, 0.04, 0.35, 0.1);   // نهاية الجناح مثنية
    }
    fin(0, 0.5, -3.9, 3.4, 3.1, 2.0, 1.6, 0.055);                // ذيل واحد كبير
}
module details() {
    translate([0, 7.7, -0.35]) rotate([-90, 0, 0]) cylinder(r = 0.09, h = 1.3, $fn = 12); // سبطانة المدفع
    translate([0, 7.0, -0.35]) rotate([-90, 0, 0]) cylinder(r = 0.16, h = 0.8, $fn = 12);
    pair() translate([1.45, 2.25, 0.07]) rotate([90, 0, 0]) scale([0.42, 0.46, 1]) cylinder(r = 1, h = 0.04, center = true);
}
module glass() {
    hull() { translate([0, 4.4, 0.75]) scale([0.45, 1.1, 0.5]) sphere(1); translate([0, 3.4, 0.75]) scale([0.42, 0.6, 0.45]) sphere(1); }
}
module dark() { pair() nozzle_core(1.45, -5.0, 0.07, 0.38); details(); }
module metal() { pair() nozzle(1.45, -5.0, 0.07, 0.42, 0.8); }
module accent() { // خط ملوّن على الخشم + طرف الذيل
    translate([0, 0, 0.5]) rotate([0, -90, 0]) intersection() { surf(0, -3.9, 3.4, 3.1, 2.0, 1.6, 0.065); translate([2.6, -9, -1]) cube([1, 9, 2]); }
    loft([[6.45, 0.82, 0.82, -0.02], [6.1, 0.88, 0.88, -0.01]]);
}
module white() {
    pair() {
        translate([2.2, -1.4, -0.82]) bomb(2.6);
        translate([3.6, -1.4, -0.77]) bomb(2.4);
        translate([5.0, -1.2, -0.70]) missile(2.4, 0.13);
        translate([6.3, -1.2, -0.66]) missile(2.2, 0.1);
    }
}
if (part == "skin" || part == "all") skin();
if (part == "glass" || part == "all") glass();
if (part == "dark" || part == "all") dark();
if (part == "metal" || part == "all") metal();
if (part == "accent" || part == "all") accent();
if (part == "white" || part == "all") white();
