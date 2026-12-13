// «نسر الليل» — شبحية: أسطح بزوايا حادة، ذيلين مايلين، حمولة داخلية، فوهات مسطحة. الطول ~17م
include <jetlib.scad>
part = "all";
$fn = 6; // مقاطع سداسية = حواف حادة (chines)

module skin() {
    loft([[8.6, 0.02, 0.02, -0.05], [7.8, 0.7, 0.36, -0.03], [6.4, 1.4, 0.7, 0.02], [4.6, 1.9, 0.95, 0.08],
          [2.4, 3.0, 1.0, 0.1], [0.0, 3.4, 0.95, 0.1], [-3.5, 3.3, 0.85, 0.08], [-6.0, 2.8, 0.7, 0.06], [-7.3, 2.4, 0.55, 0.05]], 6);
    // فتحات الهواء الجانبية المائلة
    pair() hull() {
        translate([1.25, 3.2, -0.05]) rotate([0, 0, 12]) cube([0.7, 0.05, 0.8], center = true);
        translate([1.25, 0.0, 0.0]) cube([0.9, 0.05, 0.75], center = true);
    }
    pair() {
        surf(1.4, 1.6, 7.2, 4.9, 5.0, 1.4, 0.03, -0.05, 0.05, sharp = true);   // جناح شبه منحرف
        surf(1.3, -4.9, 2.6, 2.9, 2.6, 1.0, 0.03, 0, 0.05, sharp = true);      // ذيل أفقي بنفس زوايا الجناح
        fin(1.1, 0.4, -3.4, 3.0, 2.8, 2.6, 1.0, 0.035, 26, sharp = true);       // ذيلين مايلين بقوة
    }
}
module details() {
    pair() translate([1.28, 3.24, -0.05]) rotate([0, 0, 12]) cube([0.6, 0.04, 0.7], center = true);  // فم فتحة الهواء
    translate([0, -0.5, -0.47]) cube([1.6, 3.6, 0.03], center = true);  // أبواب مخزن السلاح
}
module glass() {
    hull() { translate([0, 4.9, 0.5]) scale([0.42, 1.6, 0.45]) sphere(1, $fn = 20); translate([0, 3.6, 0.55]) scale([0.36, 0.8, 0.38]) sphere(1, $fn = 20); }
}
module dark() {
    pair() translate([0.75, -8.08, 0.06]) cube([0.95, 0.04, 0.32], center = true);  // فوهات مسطحة
    details();
}
module metal() {
    pair() hull() { translate([0.75, -7.2, 0.06]) cube([1.05, 0.05, 0.5], center = true); translate([0.75, -8.05, 0.06]) cube([1.05, 0.05, 0.38], center = true); }
}
module accent() {
    pair() translate([1.1, 0, 0.4]) rotate([0, 26, 0]) rotate([0, -90, 0]) intersection() {
        surf(0, -3.4, 3.0, 2.8, 2.6, 1.0, 0.045, sharp = true);
        translate([2.45, -9, -1]) cube([1, 9, 2]);
    }
}
module white() { } // الحمولة داخلية: ما فيه صواريخ ظاهرة
if (part == "skin" || part == "all") skin();
if (part == "glass" || part == "all") glass();
if (part == "dark" || part == "all") dark();
if (part == "metal" || part == "all") metal();
if (part == "accent" || part == "all") accent();
