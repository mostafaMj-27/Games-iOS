class_name Cockpit
extends Node3D
## غرفة القيادة من الداخل: مجسم Blender (models/glb/cockpit.glb) + شاشات حية ترسم قراءات الطيارة:
## الأفق الصناعي، الرادار، المحرك، الارتفاع والسرعة، الأسلحة، وزجاج HUD أخضر.
## تنضاف كابن للكاميرا (العين عند 0,0,0) وتظهر بس في منظور الطيار.

const GLB := "res://models/glb/cockpit.glb"
const GREEN := Color(0.35, 1.0, 0.45)
const AMBER := Color(1.0, 0.7, 0.15)
const RED := Color(1.0, 0.22, 0.15)
const CYAN := Color(0.4, 0.85, 1.0)
const RADAR_RANGE := 1600.0

var m: Node3D # المهمة
var font: Font
var screens := {} # الاسم → [SubViewport, Screen]
var rpm := 95.0
var egt := 640.0
var _t := 0.0


func _init(mission: Node3D) -> void:
	m = mission
	name = "Cockpit"
	position = Vector3(0, 0.08, 0.06) # العين أوطى شوي: اللوحة تبان أكثر والـ HUD قدام العين


static func available() -> bool:
	return ResourceLoader.exists(GLB)


func _ready() -> void:
	font = ThemeDB.fallback_font
	var scene: Node3D = (load(GLB) as PackedScene).instantiate()
	add_child(scene)
	var colors := {
		"body": [Color(0.12, 0.13, 0.14), 0.7, 0.15],
		"frame": [Color(0.08, 0.085, 0.09), 0.5, 0.5],
		"buttons": [Color(0.22, 0.23, 0.24), 0.6, 0.2],
		"grip": [Color(0.05, 0.05, 0.05), 0.9, 0.0],
	}
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var c: Array = colors.get(String(mi.name).get_slice(".", 0), colors.body)
		mi.material_override = _mat(c[0], c[1], c[2])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sname in ["scr_up", "scr_l", "scr_r", "scr_c", "scr_b", "hud"]:
		var anchor := scene.find_child(sname, true, false) as Node3D
		if anchor:
			_add_screen(sname, anchor)
	# إضاءة خفيفة داخل القمرة عشان اللوحة ما تطلع سودا
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.85, 0.9, 1.0)
	lamp.light_energy = 0.5
	lamp.omni_range = 1.6
	lamp.position = Vector3(0, 0.15, -0.1)
	add_child(lamp)
	set_active(false)


func _mat(c: Color, rough: float, metal: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/cockpit.gdshader")
	sm.set_shader_parameter("albedo", c)
	sm.set_shader_parameter("roughness", rough)
	sm.set_shader_parameter("metallic", metal)
	return sm


func _add_screen(sname: String, anchor: Node3D) -> void:
	var s := anchor.scale
	var px := 640.0 if sname == "hud" else 512.0
	var size := Vector2i(int(px), int(px * s.y / s.x)) if s.x >= s.y else Vector2i(int(px * s.x / s.y), int(px))
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = sname == "hud"
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var scr := Screen.new()
	scr.kind = sname
	scr.cockpit = self
	scr.size = Vector2(size)
	vp.add_child(scr)
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	quad.mesh = qm
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	if sname == "hud":
		sm.shader = preload("res://shaders/cockpit_hud.gdshader")
		sm.set_shader_parameter("hud_tex", vp.get_texture())
	else:
		sm.shader = preload("res://shaders/cockpit.gdshader")
		sm.set_shader_parameter("screen", true)
		sm.set_shader_parameter("screen_tex", vp.get_texture())
	quad.material_override = sm
	anchor.add_child(quad)
	screens[sname] = [vp, scr]


func set_active(on: bool) -> void:
	visible = on
	for k in screens:
		(screens[k][0] as SubViewport).render_target_update_mode = \
			SubViewport.UPDATE_ALWAYS if on and not Game.lite else SubViewport.UPDATE_DISABLED


var _tick := 0


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	# المحرك: يدور ~90% شغال، ولما يطفي يهبط لدوران الريح
	var want_rpm := 78.0 + 22.0 * clampf(m.speed / float(m.st.speed), 0.0, 1.3) * 0.8 if m.engine_on else 12.0
	if m.evade_t > 0 and m.engine_on:
		want_rpm = 104.0
	rpm = move_toward(rpm, want_rpm, delta * (25.0 if m.engine_on else 9.0))
	egt = move_toward(egt, 380.0 + rpm * 4.2 if m.engine_on else 160.0, delta * 60.0)
	_tick += 1
	for k in screens:
		if Game.lite: # الجوال: كل شاشة تتحدث كل 3 فريمات بالتناوب (الـ HUD كل فريم)
			if k != "hud" and (_tick + k.length()) % 3 != 0:
				continue
			(screens[k][0] as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
		(screens[k][1] as Control).queue_redraw()


# ---------------- قراءات ----------------
func heading() -> float:
	return wrapf(-rad_to_deg(m.yaw), 0.0, 360.0)


func agl() -> float:
	return m.player.position.y - World.height_at(m.hills, m.player.position)


func kmh() -> float:
	return m.speed * 3.6


func blink(rate := 3.0) -> bool:
	return int(_t * rate) % 2 == 0


func text(c: Control, pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	c.draw_string(font, pos, s, align, width, size, col)


# ---------------- الشاشات ----------------
class Screen extends Control:
	var kind := ""
	var cockpit: Cockpit

	func _draw() -> void:
		match kind:
			"scr_l": cockpit.draw_adi(self)
			"scr_r": cockpit.draw_radar(self)
			"scr_c": cockpit.draw_engine(self)
			"scr_up": cockpit.draw_upfront(self)
			"scr_b": cockpit.draw_weapons(self)
			"hud": cockpit.draw_hud(self)


func _frame(c: Control, title: String) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.01, 0.02, 0.015))
	c.draw_rect(Rect2(Vector2(4, 4), c.size - Vector2(8, 8)), Color(0.25, 0.3, 0.28), false, 2.0)
	if title != "":
		text(c, Vector2(14, 30), title, 20, Color(0.6, 0.75, 0.65))


## الأفق الصناعي + اتجاه البوصلة
func draw_adi(c: Control) -> void:
	var sz := c.size
	var ctr := Vector2(sz.x / 2, sz.y * 0.46)
	var r := sz.x * 0.38
	var pxdeg := r / 32.0
	var pitch := rad_to_deg(m.pitch)
	var roll: float = m.roll
	c.draw_rect(Rect2(Vector2.ZERO, sz), Color.BLACK)
	c.draw_set_transform(ctr, roll, Vector2.ONE)
	var off := pitch * pxdeg
	c.draw_rect(Rect2(-r * 2, off - r * 4, r * 4, r * 4), Color(0.16, 0.45, 0.85))
	c.draw_rect(Rect2(-r * 2, off, r * 4, r * 4), Color(0.5, 0.32, 0.15))
	c.draw_line(Vector2(-r * 2, off), Vector2(r * 2, off), Color.WHITE, 3.0)
	for p in [-30, -20, -10, -5, 5, 10, 20, 30]:
		var y: float = off - p * pxdeg
		var w := r * (0.18 if abs(p) == 5 else 0.42)
		c.draw_line(Vector2(-w, y), Vector2(w, y), Color.WHITE, 2.0)
		if abs(p) >= 10:
			text(c, Vector2(w + 6, y + 7), str(abs(p)), 18, Color.WHITE)
	c.draw_set_transform(Vector2.ZERO)
	# نخفي خارج الدائرة
	c.draw_arc(ctr, r + sz.x * 0.4, 0, TAU, 64, Color.BLACK, sz.x * 0.8)
	c.draw_arc(ctr, r, 0, TAU, 64, Color(0.7, 0.7, 0.7), 3.0)
	# مؤشر الميلان فوق
	for a in [-60, -45, -30, -20, -10, 0, 10, 20, 30, 45, 60]:
		var ang := deg_to_rad(a - 90)
		var l := 14.0 if a % 30 == 0 else 8.0
		c.draw_line(ctr + Vector2.from_angle(ang) * r, ctr + Vector2.from_angle(ang) * (r + l), Color.WHITE, 2.0)
	var pa := -roll - PI / 2
	var tip := ctr + Vector2.from_angle(pa) * (r - 4)
	c.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2.from_angle(pa + 2.6) * 16, tip + Vector2.from_angle(pa - 2.6) * 16]), AMBER)
	# رمز الطيارة الثابت
	var y0 := ctr.y
	c.draw_line(Vector2(ctr.x - r * 0.55, y0), Vector2(ctr.x - r * 0.18, y0), AMBER, 6.0)
	c.draw_line(Vector2(ctr.x + r * 0.18, y0), Vector2(ctr.x + r * 0.55, y0), AMBER, 6.0)
	c.draw_circle(ctr, 6, AMBER)
	# البوصلة تحت
	var hdg := heading()
	var by := sz.y - 52.0
	c.draw_rect(Rect2(10, by - 6, sz.x - 20, 46), Color(0.03, 0.04, 0.04))
	for k in range(-40, 41, 5):
		var h := int(round(hdg / 5.0)) * 5 + k
		var x := sz.x / 2 + (h - hdg) * 5.0
		if x < 16 or x > sz.x - 16:
			continue
		var big := posmod(h, 10) == 0
		c.draw_line(Vector2(x, by), Vector2(x, by + (14 if big else 7)), Color.WHITE, 2.0)
		if posmod(h, 30) == 0:
			var names := {0: "N", 90: "E", 180: "S", 270: "W"}
			var lbl: String = names.get(posmod(h, 360), str(posmod(h, 360) / 10))
			text(c, Vector2(x - 20, by + 36), lbl, 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 40)
	c.draw_colored_polygon(PackedVector2Array([Vector2(sz.x / 2, by + 2), Vector2(sz.x / 2 - 9, by - 12), Vector2(sz.x / 2 + 9, by - 12)]), AMBER)
	text(c, Vector2(sz.x / 2 - 40, 34), "%03d°" % int(hdg), 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 80)


## الرادار: الأعداء حولك (فوق = قدام)
func draw_radar(c: Control) -> void:
	_frame(c, "RDR %.1f KM" % (RADAR_RANGE / 1000.0))
	var sz := c.size
	var own := Vector2(sz.x / 2, sz.y * 0.86)
	var sc := sz.y * 0.74 / RADAR_RANGE
	var gc := Color(0.2, 0.7, 0.35, 0.6)
	for k in [1, 2, 3, 4]:
		c.draw_arc(own, RADAR_RANGE * sc * k / 4.0, PI * 1.15, PI * 1.85, 48, gc, 1.5)
	c.draw_line(own, own + Vector2.from_angle(PI * 1.15) * RADAR_RANGE * sc, gc, 1.5)
	c.draw_line(own, own + Vector2.from_angle(PI * 1.85) * RADAR_RANGE * sc, gc, 1.5)
	# خط المسح يلف
	var sweep := PI * 1.15 + fmod(_t * 0.9, 1.0) * PI * 0.7
	c.draw_line(own, own + Vector2.from_angle(sweep) * RADAR_RANGE * sc, Color(0.4, 1, 0.5, 0.5), 3.0)
	var b: Basis = m.player.global_transform.basis
	var right := Vector3(b.x.x, 0, b.x.z).normalized()
	var fwd := Vector3(-b.z.x, 0, -b.z.z).normalized()
	var count := 0
	for e in m.all_enemies():
		var n: Node3D = e.node
		if not is_instance_valid(n) or not n.visible:
			continue
		var rel: Vector3 = n.global_position - m.player.position
		var p := own + Vector2(rel.dot(right), -rel.dot(fwd)) * sc
		if p.y > sz.y - 8 or p.x < 8 or p.x > sz.x - 8 or p.y < 40:
			continue
		count += 1
		var col := RED if e == m.lock else AMBER
		if e in m.fighters:
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -10), p + Vector2(-8, 7), p + Vector2(8, 7)]), col)
		else:
			c.draw_rect(Rect2(p - Vector2(7, 7), Vector2(14, 14)), col, false, 3.0)
	for r in m.rockets:
		if r.mine or not is_instance_valid(r.node):
			continue
		var rel2: Vector3 = r.node.global_position - m.player.position
		var p2 := own + Vector2(rel2.dot(right), -rel2.dot(fwd)) * sc
		if blink(6.0):
			c.draw_circle(p2, 6, RED)
	c.draw_colored_polygon(PackedVector2Array([own + Vector2(0, -12), own + Vector2(-9, 9), own + Vector2(9, 9)]), CYAN)
	text(c, Vector2(sz.x - 120, 30), "TGT %d" % count, 20, GREEN)


## المحرك: دوران و حرارة
func draw_engine(c: Control) -> void:
	_frame(c, "")
	var sz := c.size
	var bars := [["RPM", rpm / 110.0, "%d" % int(rpm), rpm > 100.0], ["EGT", egt / 950.0, "%d" % int(egt), egt > 860.0]]
	var bw := sz.x * 0.26
	for i in 2:
		var x := sz.x * (0.13 + i * 0.47)
		var top := 70.0
		var h := sz.y - 170.0
		var bar: Array = bars[i]
		c.draw_rect(Rect2(x, top, bw, h), Color(0.06, 0.08, 0.07))
		var f := clampf(bar[1], 0.0, 1.0)
		var col: Color = AMBER if bar[3] else GREEN
		if not m.engine_on:
			col = RED
		c.draw_rect(Rect2(x, top + h * (1.0 - f), bw, h * f), col)
		c.draw_rect(Rect2(x, top, bw, h), Color(0.5, 0.55, 0.5), false, 2.0)
		text(c, Vector2(x - 10, 50), bar[0], 22, Color(0.7, 0.8, 0.75), HORIZONTAL_ALIGNMENT_CENTER, bw + 20)
		text(c, Vector2(x - 20, top + h + 40), bar[2], 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, bw + 40)
	var st := "ENG ON" if m.engine_on else "ENG OUT"
	if m.engine_on or blink():
		text(c, Vector2(0, sz.y - 30), st, 24, GREEN if m.engine_on else RED, HORIZONTAL_ALIGNMENT_CENTER, sz.x)


## اللوحة العلوية: الارتفاع والسرعة + لمبات التحذير
func draw_upfront(c: Control) -> void:
	_frame(c, "")
	var sz := c.size
	var y: float = m.player.position.y
	var vals := [["ALT", "%04d M" % int(y)], ["SPD", "%04d" % int(kmh())], ["AGL", "%04d M" % int(agl())]]
	for i in 3:
		var x := sz.x * (0.03 + i * 0.33)
		text(c, Vector2(x, sz.y * 0.48), vals[i][0], 22, Color(0.6, 0.75, 0.65))
		text(c, Vector2(x + 56, sz.y * 0.48), vals[i][1], 30, GREEN)
	# لمبات
	var lights := [
		["ENG", not m.engine_on, RED],
		["MSL", m.incoming > 0, RED],
		["ALT", y > 540.0 or agl() < 60.0, AMBER],
		["DMG", m.hp < m.st.hp * 0.35, RED],
		["LOCK", m.is_locked(), GREEN],
	]
	var lw := (sz.x - 40) / lights.size()
	for i in lights.size():
		var L: Array = lights[i]
		var on: bool = L[1] and (L[2] == GREEN or blink(4.0))
		var r := Rect2(20 + i * lw + 6, sz.y * 0.6, lw - 12, sz.y * 0.32)
		var col: Color = L[2]
		c.draw_rect(r, col if on else Color(0.12, 0.12, 0.12))
		c.draw_rect(r, col.darkened(0.3), false, 2.0)
		text(c, r.position + Vector2(0, r.size.y * 0.72), L[0], 24, Color.BLACK if on else col.darkened(0.45), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


## الأسلحة والدرع
func draw_weapons(c: Control) -> void:
	_frame(c, "")
	var sz := c.size
	text(c, Vector2(16, sz.y * 0.62), "MSL", 24, Color(0.6, 0.75, 0.65))
	var n: int = m.missiles_left
	if n > 4:
		text(c, Vector2(76 + 4 * 22.0, sz.y * 0.62), "+%d" % (n - 4), 20, Color.WHITE)
	for i in mini(n, 4):
		var x := 76.0 + i * 22.0
		c.draw_rect(Rect2(x, sz.y * 0.3, 10, sz.y * 0.42), Color.WHITE)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x, sz.y * 0.3), Vector2(x + 10, sz.y * 0.3), Vector2(x + 5, sz.y * 0.18)]), Color.WHITE)
	var gx := sz.x * 0.36
	text(c, Vector2(gx, sz.y * 0.62), "GUN", 24, AMBER if m.firing else Color(0.6, 0.75, 0.65))
	var fx := sz.x * 0.48
	text(c, Vector2(fx, sz.y * 0.62), "FLR %d" % m.flares_left, 24, AMBER if m.flare_cd > 0 else (GREEN if m.flares_left > 0 else RED))
	var ax := sz.x * 0.62
	text(c, Vector2(ax, sz.y * 0.62), "ARM", 24, Color(0.6, 0.75, 0.65))
	var f := clampf(m.hp / float(m.st.hp), 0.0, 1.0)
	var bar := Rect2(ax + 70, sz.y * 0.3, sz.x - ax - 90, sz.y * 0.4)
	c.draw_rect(bar, Color(0.08, 0.08, 0.08))
	c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * f, bar.size.y)), GREEN if f > 0.35 else RED)


## زجاج الـ HUD: سلّم الميلان، رمز مسار الطيران، السرعة والارتفاع والاتجاه
func draw_hud(c: Control) -> void:
	var sz := c.size
	var ctr := sz / 2.0
	var col := Color(0.3, 1.0, 0.4, 0.95)
	var pxdeg := sz.y / 26.0
	var pitch := rad_to_deg(m.pitch)
	c.draw_set_transform(ctr, m.roll, Vector2.ONE)
	for p in range(-30, 35, 5):
		var yy := (pitch - p) * pxdeg
		if absf(yy) > sz.y * 0.42:
			continue
		if p == 0:
			c.draw_line(Vector2(-sz.x * 0.45, yy), Vector2(-sz.x * 0.1, yy), col, 2.5)
			c.draw_line(Vector2(sz.x * 0.1, yy), Vector2(sz.x * 0.45, yy), col, 2.5)
			continue
		var w := sz.x * 0.16
		var dashed := p < 0
		for sgn in [-1, 1]:
			var a := Vector2(sgn * sz.x * 0.07, yy)
			var b := Vector2(sgn * (sz.x * 0.07 + w), yy)
			if dashed:
				c.draw_dashed_line(a, b, col, 2.0, 8.0)
			else:
				c.draw_line(a, b, col, 2.0)
			c.draw_line(b, b + Vector2(0, 10 if p > 0 else -10), col, 2.0)
		text(c, Vector2(sz.x * 0.25, yy + 7), str(p), 18, col)
	c.draw_set_transform(Vector2.ZERO)
	# رمز الطيارة
	c.draw_arc(ctr, 9, 0, TAU, 20, col, 2.5)
	c.draw_line(ctr + Vector2(-26, 0), ctr + Vector2(-9, 0), col, 2.5)
	c.draw_line(ctr + Vector2(9, 0), ctr + Vector2(26, 0), col, 2.5)
	c.draw_line(ctr + Vector2(0, -9), ctr + Vector2(0, -18), col, 2.5)
	# السرعة يسار والارتفاع يمين
	var bx := Rect2(14, ctr.y - 20, 110, 40)
	c.draw_rect(bx, col, false, 2.0)
	text(c, bx.position + Vector2(0, 30), "%d" % int(kmh()), 28, col, HORIZONTAL_ALIGNMENT_CENTER, bx.size.x)
	var ax := Rect2(sz.x - 124, ctr.y - 20, 110, 40)
	c.draw_rect(ax, col, false, 2.0)
	text(c, ax.position + Vector2(0, 30), "%d" % int(m.player.position.y), 28, col, HORIZONTAL_ALIGNMENT_CENTER, ax.size.x)
	text(c, Vector2(14, ctr.y + 50), "KM/H", 16, col)
	text(c, Vector2(sz.x - 124, ctr.y + 50), "ALT M", 16, col)
	# الاتجاه فوق
	var hdg := heading()
	for k in range(-30, 31, 5):
		var h := int(round(hdg / 5.0)) * 5 + k
		var x := ctr.x + (h - hdg) * 6.0
		if x < 150 or x > sz.x - 150:
			continue
		c.draw_line(Vector2(x, 26), Vector2(x, 26 + (12 if posmod(h, 10) == 0 else 6)), col, 2.0)
		if posmod(h, 10) == 0:
			text(c, Vector2(x - 20, 60), "%02d" % (posmod(h, 360) / 10), 16, col, HORIZONTAL_ALIGNMENT_CENTER, 40)
	c.draw_line(Vector2(ctr.x, 20), Vector2(ctr.x, 8), col, 2.5)
	# تحذيرات
	if not m.engine_on and blink():
		text(c, Vector2(0, sz.y - 40), "ENGINE OUT", 30, Color(1, 0.4, 0.3), HORIZONTAL_ALIGNMENT_CENTER, sz.x)
	elif m.incoming > 0 and blink(5.0):
		text(c, Vector2(0, sz.y - 40), "MISSILE", 30, Color(1, 0.4, 0.3), HORIZONTAL_ALIGNMENT_CENTER, sz.x)
	text(c, Vector2(14, sz.y - 18), "MSL %d   FLR %d" % [m.missiles_left, m.flares_left], 20, col)
	if m.is_locked():
		text(c, Vector2(sz.x - 110, sz.y - 18), "LOCK", 22, col)
