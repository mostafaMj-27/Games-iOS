// منصة صواريخ أرض-جو على شاحنة 8×8: الرأس (القاذف) يلف باتجاه الطيارة
include <common.scad>
part = "all"; piece = "base";
module base_camo() {
    translate([0, 3.6, 1.9]) rbox([2.8, 1.8, 1.7], 0.25);
    translate([0, -0.6, 1.35]) rbox([2.8, 7.4, 0.7], 0.1);
    for (y = [-3.6, -1.7, 1.2, 3.0]) for (x = [-1.3, 1.3]) translate([x, y, 0.98]) cube([0.4, 1.4, 0.14], center = true);
    translate([0, -2.6, 2.1]) cylinder(r = 1.1, h = 0.4, $fn = 24);  // قاعدة الدوران
}
module base_dark() {
    wheels([-1.2, 1.2], [-3.6, -1.7, 1.2, 3.0], 0.6, 0.6);
    for (x = [-1.4, 1.4]) translate([x, -4.0, 1.0]) cylinder(r = 0.15, h = 0.9); // أرجل التثبيت
}
module base_glass() { translate([0, 4.5, 2.25]) cube([2.3, 0.05, 0.65], center = true); }
// الرأس: مركزه عند (0, -2.6) على ارتفاع 2.5
module head_camo() {
    translate([0, 0, 0]) rbox([1.8, 2.2, 0.6], 0.1);
    for (x = [-0.95, 0.95]) translate([x, -0.3, 0.6]) rotate([-35, 0, 0]) cube([0.2, 1.2, 1.6], center = true);
}
module head_metal() { // أربع حاويات صواريخ مرفوعة بزاوية
    translate([0, -0.6, 0.9]) rotate([55, 0, 0]) for (x = [-0.42, 0.42], z = [-0.42, 0.42])
        translate([x, z, 0]) cylinder(r = 0.38, h = 6.4, center = true, $fn = 16);
}
module head_dark() {
    translate([0, -0.6, 0.9]) rotate([55, 0, 0]) for (x = [-0.42, 0.42], z = [-0.42, 0.42])
        translate([x, z, 3.2]) cylinder(r = 0.3, h = 0.05, $fn = 16);
}
if (piece == "base") {
    if (part == "camo" || part == "all") base_camo();
    if (part == "dark" || part == "all") base_dark();
    if (part == "glass" || part == "all") base_glass();
} else {
    if (part == "camo" || part == "all") head_camo();
    if (part == "metal" || part == "all") head_metal();
    if (part == "dark" || part == "all") head_dark();
}
