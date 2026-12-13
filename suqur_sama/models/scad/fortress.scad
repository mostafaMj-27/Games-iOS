// القلعة: مركز قيادة محصّن بسور وأبراج، وقبة رادار، والرأس هوائي كبير يلف فوق البرج
include <common.scad>
part = "all"; piece = "base";
module base_concrete() {
    difference() { // السور
        linear_extrude(5) offset(r = 2) square([44, 44], center = true);
        translate([0, 0, 1]) linear_extrude(10) square([42, 42], center = true);
        translate([0, -24, 0]) cube([8, 8, 9], center = true); // البوابة
    }
    for (x = [-23, 23], y = [-23, 23]) translate([x, y, 0]) cylinder(r = 3.2, h = 8, $fn = 8); // أبراج الزوايا
    translate([0, 4, 0]) hull() { // مبنى القيادة المحصّن (مائل)
        translate([0, 0, 0.1]) cube([22, 16, 0.2], center = true);
        translate([0, 0, 9]) cube([16, 10, 0.2], center = true);
    }
    translate([0, 4, 9]) cylinder(r1 = 4, r2 = 3, h = 14, $fn = 16); // برج الهوائي
}
module base_white() { translate([-12, -9, 0]) cylinder(r = 3.4, h = 2.5); translate([-12, -9, 2.5]) sphere(3.4); } // قبة رادار
module base_camo() {
    for (x = [-14, 14]) translate([x, -12, 1.5]) rbox([5, 7, 3], 0.2); // مخازن
}
module base_dark() {
    translate([0, -4.1, 3]) cube([10, 0.1, 1.2], center = true); // شبابيك المراقبة
    for (x = [-23, 23], y = [-23, 23]) translate([x, y, 8]) cylinder(r = 3.4, h = 0.6, $fn = 8);
}
// الرأس: فوق البرج (0, 4, 23)
module head_metal() {
    cylinder(r = 1.2, h = 1.5);
    translate([0, 0, 4]) rotate([-12, 0, 0]) cube([14, 0.6, 5], center = true);
}
module head_dark() { translate([0, 0, 4]) rotate([-12, 0, 0]) translate([0, 0.32, 0]) cube([13.4, 0.05, 4.4], center = true); }
if (piece == "base") {
    if (part == "concrete" || part == "all") base_concrete();
    if (part == "white" || part == "all") base_white();
    if (part == "camo" || part == "all") base_camo();
    if (part == "dark" || part == "all") base_dark();
} else {
    if (part == "metal" || part == "all") head_metal();
    if (part == "dark" || part == "all") head_dark();
}
