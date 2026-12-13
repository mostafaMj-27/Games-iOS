// شاحنة عسكرية 6×6 بغطاء قماش
include <common.scad>
part = "all";
module camo() {
    translate([0, 2.6, 1.9]) rbox([2.4, 2.0, 1.6], 0.2);           // الكابينة
    translate([0, 3.7, 1.45]) rbox([2.3, 0.4, 0.9], 0.15);          // الخشم
    translate([0, -1.2, 1.25]) cube([2.5, 5.2, 0.3], center = true); // أرضية الحمولة
    for (x = [-1.2, 1.2]) translate([x, -1.2, 1.7]) cube([0.08, 5.2, 0.6], center = true);
    for (y = [-2.6, 0.2, 2.6]) for (x = [-1.15, 1.15]) translate([x, y, 0.95]) cube([0.3, 1.4, 0.15], center = true); // رفارف
}
module cloth() { // غطاء القماش
    translate([0, -1.2, 2.0]) hull() {
        cube([2.45, 5.1, 0.1], center = true);
        translate([0, 0, 0.9]) scale([1, 1, 0.45]) rotate([90, 0, 0]) cylinder(r = 1.2, h = 5.1, center = true);
    }
}
module dark() {
    wheels([-1.05, 1.05], [2.6, -0.6, -2.2]);
    translate([0, 0, 0.75]) cube([1.0, 7.4, 0.35], center = true);  // الشاصي
    translate([0, 3.92, 1.45]) cube([1.8, 0.05, 0.6], center = true); // الشبك
}
module glass() { translate([0, 3.62, 2.25]) cube([2.0, 0.05, 0.6], center = true); }
if (part == "camo" || part == "all") camo();
if (part == "cloth" || part == "all") cloth();
if (part == "dark" || part == "all") dark();
if (part == "glass" || part == "all") glass();
