// «صقر» — مقاتلة خفيفة بمحرك واحد (تصميم خاص باللعبة)
// الإحداثيات: X يمين، Y للأمام (الخشم)، Z لفوق. الوحدة متر، الطول ~15م
// تصدير جزء واحد:  openscad -D part="skin" -o skin.stl saqr.scad
part = "all";   // skin | glass | dark | metal | accent | white | all

$fn = 56;

// ---------- أدوات ----------
// مقطع بيضاوي رقيق عند y (عرض w، ارتفاع h، إزاحة z)
module ring(y, w, h, z) {
    translate([0, y, z]) rotate([90, 0, 0])
        scale([max(w, 0.01) / 2, max(h, 0.01) / 2, 1]) cylinder(r = 1, h = 0.01, center = true);
}
// جسم منحوت: hull بين كل مقطعين متتاليين
module loft(st) {
    for (i = [0 : len(st) - 2])
        hull() { ring(st[i][0], st[i][1], st[i][2], st[i][3]); ring(st[i+1][0], st[i+1][1], st[i+1][2], st[i+1][3]); }
}

// سماكة مقطع جناح NACA 00xx
function th(x) = 5 * (0.2969 * sqrt(x) - 0.126 * x - 0.3516 * x * x + 0.2843 * pow(x, 3) - 0.1036 * pow(x, 4));
function foil(t) = concat(
    [for (i = [0 : 14]) let(x = (1 - cos(180 * i / 14)) / 2) [x, th(x) * t]],
    [for (i = [13 : -1 : 1]) let(x = (1 - cos(180 * i / 14)) / 2) [x, -th(x) * t]]);

// مقطع جناح عند x، حافته الأمامية عند y_le، يمتد للخلف بطول chord
module section(x, y_le, chord, t, z) {
    multmatrix([[0, 0, 1, x], [-chord, 0, 0, y_le], [0, chord, 0, z], [0, 0, 0, 1]])
        linear_extrude(0.01) polygon(foil(t));
}
// سطح رافع: من الجذر للطرف
module surf(rx, le, chord, span, sweep, tip, t, dz = 0, z = 0) {
    hull() { section(rx, le, chord, t, z); section(rx + span, le - sweep, tip, t, z + dz); }
}
module pair() { children(); mirror([1, 0, 0]) children(); }

// ---------- الأجزاء ----------
fus = [
    [7.6, 0.02, 0.02, -0.12], [7.1, 0.32, 0.28, -0.1], [6.3, 0.62, 0.56, -0.05], [5.2, 0.84, 0.8, 0],
    [4.2, 0.96, 0.95, 0.05], [3.0, 1.06, 1.05, 0.08], [1.8, 1.36, 1.05, 0.05], [0.4, 1.56, 1.0, 0],
    [-1.2, 1.5, 0.98, 0], [-2.8, 1.36, 0.95, 0.02], [-4.3, 1.16, 0.9, 0.05], [-5.6, 0.98, 0.85, 0.06],
    [-6.4, 0.9, 0.82, 0.06]];

module skin() {
    loft(fus);
    // حدبة الظهر خلف القمرة
    loft([[3.0, 0.5, 0.2, 0.55], [2.2, 0.78, 0.52, 0.6], [-0.5, 0.72, 0.46, 0.55], [-3.5, 0.36, 0.26, 0.45], [-4.6, 0.04, 0.04, 0.4]]);
    // فتحة الهواء تحت الجسم
    loft([[2.4, 1.0, 0.56, -0.6], [1.6, 1.02, 0.62, -0.62], [-1.0, 0.92, 0.5, -0.55], [-2.2, 0.3, 0.2, -0.42]]);
    // الأجنحة + امتدادها الأمامي (LERX)
    pair() {
        surf(0.55, 2.2, 5.2, 4.6, 2.9, 1.5, 0.045, -0.12, -0.05);
        surf(0.5, 4.2, 2.6, 0.5, 1.8, 0.8, 0.04, 0, 0);
        // الذيل الأفقي
        surf(0.45, -4.2, 2.3, 2.5, 1.4, 0.8, 0.05, -0.25, -0.05);
        // حامل الصاروخ تحت الجناح
        translate([2.8, -0.3, -0.22]) cube([0.1, 2.0, 0.25], center = true);
    }
    // الذيل العمودي
    translate([0, 0, 0.35]) rotate([0, -90, 0]) surf(0, -2.6, 3.3, 3.0, 2.3, 1.1, 0.05);
    // زعانف بطنية صغيرة
    pair() translate([0.45, 0, -0.35]) rotate([0, 55, 0]) surf(0, -3.6, 1.4, 0.6, 0.5, 0.7, 0.05);
}

module details() {
    // أنبوب قياس السرعة في الخشم
    translate([0, 7.55, -0.12]) rotate([-90, 0, 0]) cylinder(r1 = 0.03, r2 = 0.012, h = 0.55, $fn = 10);
    // فتحة المدفع جنب القمرة
    translate([-0.5, 2.9, 0.25]) rotate([-90, 0, 0]) cylinder(r = 0.07, h = 0.6, $fn = 10);
    // هوائيات
    translate([0, 1.0, -0.66]) rotate([20, 0, 0]) cube([0.04, 0.12, 0.35], center = true);
    translate([0, -1.6, 0.85]) rotate([-25, 0, 0]) cube([0.04, 0.1, 0.3], center = true);
    // شفة فتحة الهواء
    translate([0, 2.38, -0.6]) rotate([90, 0, 0]) difference() {
        scale([0.52, 0.31, 1]) cylinder(r = 1, h = 0.12, center = true);
        scale([0.46, 0.25, 1]) cylinder(r = 1, h = 0.2, center = true);
    }
}

module glass() {
    hull() {
        translate([0, 3.75, 0.5]) scale([0.36, 1.25, 0.42]) sphere(1);
        translate([0, 2.9, 0.55]) scale([0.32, 0.6, 0.34]) sphere(1);
    }
}

module dark() {
    // فم فتحة الهواء
    translate([0, 2.42, -0.6]) rotate([90, 0, 0]) scale([0.46, 0.25, 1]) cylinder(r = 1, h = 0.04, center = true);
    // داخل فوهة المحرك
    translate([0, -7.62, 0.06]) rotate([90, 0, 0]) cylinder(r = 0.47, h = 0.04, center = true);
    // إطار القمرة
    translate([0, 3.05, 0.6]) rotate([90, 0, 0]) scale([0.34, 0.38, 1]) cylinder(r = 1, h = 0.06, center = true);
}

module metal() {
    // فوهة المحرك (بتلات)
    translate([0, -6.3, 0.06]) rotate([90, 0, 0]) cylinder(r1 = 0.45, r2 = 0.42, h = 1.25, $fn = 12);
}

module accent() {
    // طرف الذيل العمودي ملوّن
    translate([0, 0, 0.35]) rotate([0, -90, 0]) intersection() {
        surf(0, -2.6, 3.3, 3.0, 2.3, 1.1, 0.058);
        translate([2.55, -6, -1]) cube([1, 6, 2]);
    }
}

module missile(len = 2.8) {
    r = 0.1;
    rotate([-90, 0, 0]) {
        cylinder(r = r, h = len - 0.35, $fn = 16);
        translate([0, 0, len - 0.35]) cylinder(r1 = r, r2 = 0.01, h = 0.35, $fn = 16);
    }
    for (a = [0, 90]) rotate([0, a, 0]) {
        hull() { translate([0, 0.1, 0]) cube([0.5, 0.35, 0.02], center = true); translate([0, 0.45, 0]) cube([0.2, 0.01, 0.02], center = true); }
        hull() { translate([0, len - 0.9, 0]) cube([0.32, 0.2, 0.02], center = true); translate([0, len - 0.65, 0]) cube([0.05, 0.01, 0.02], center = true); }
    }
}
module white() {
    pair() {
        translate([2.8, -1.2, -0.44]) missile(2.8);
        translate([5.2, -1.6, -0.18]) missile(2.6);
    }
}

if (part == "skin" || part == "all") skin();
if (part == "glass" || part == "all") glass();
if (part == "dark" || part == "all") { dark(); details(); }
if (part == "metal" || part == "all") metal();
if (part == "accent" || part == "all") accent();
if (part == "white" || part == "all") white();
