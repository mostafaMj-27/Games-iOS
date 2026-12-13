// محطة رادار: قاعدة خرسانية + كبينة معدات + سارية، والرأس هوائي مصفوفة يلف
include <common.scad>
part = "all"; piece = "base";
module base_concrete() {
    translate([0, 0, 0.3]) cube([9, 9, 0.6], center = true);
    for (a = [0 : 90 : 270]) rotate([0, 0, a]) translate([0, 4.4, 1.0]) cube([9, 0.3, 0.8], center = true); // سور منخفض
}
module base_camo() {
    translate([-2.2, -2.0, 1.85]) rbox([3.2, 4.4, 2.5], 0.12);   // كبينة المعدات
    translate([2.6, -2.4, 1.4]) rbox([2.0, 2.4, 1.6], 0.12);      // مولد كهرباء
}
module base_metal() {
    translate([1.2, 1.2, 0.6]) cylinder(r1 = 0.7, r2 = 0.45, h = 6.2);   // السارية
    translate([-2.2, -2.0, 3.1]) for (x = [-0.8, 0.8]) translate([x, 0, 0]) cylinder(r = 0.25, h = 0.5); // مراوح
}
module base_dark() {
    translate([-0.58, -2.0, 1.6]) cube([0.05, 1.0, 2.0], center = true); // باب
    translate([2.6, -1.18, 1.4]) cube([1.2, 0.05, 0.8], center = true);
}
// الرأس: مركزه فوق السارية (1.2, 1.2, 6.8)
module head_metal() {
    cylinder(r = 0.6, h = 0.6);
    translate([0, 0, 1.9]) rotate([-15, 0, 0]) difference() {
        cube([6.0, 0.35, 3.0], center = true);
    }
    translate([0, 0.5, 0.9]) rotate([-60, 0, 0]) cylinder(r = 0.12, h = 1.2);
}
module head_dark() { // وجه المصفوفة
    translate([0, 0, 1.9]) rotate([-15, 0, 0]) translate([0, 0.18, 0]) cube([5.7, 0.04, 2.7], center = true);
}
if (piece == "base") {
    if (part == "concrete" || part == "all") base_concrete();
    if (part == "camo" || part == "all") base_camo();
    if (part == "metal" || part == "all") base_metal();
    if (part == "dark" || part == "all") base_dark();
} else {
    if (part == "metal" || part == "all") head_metal();
    if (part == "dark" || part == "all") head_dark();
}
