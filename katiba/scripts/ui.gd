class_name UI
## أدوات الواجهة: الخط العربي والأزرار واللوحات بنفس الشكل في كل اللعبة

const GOLD := Color(1.0, 0.78, 0.24)
const INK := Color(0.1, 0.12, 0.16)
const PANEL := Color(0.08, 0.11, 0.17, 0.92)

static var _theme: Theme


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Noto Naskh Arabic", "Noto Sans Arabic", "Tahoma", "Segoe UI", "Arial"])
	f.font_weight = 700
	t.default_font = f
	t.default_font_size = 26
	t.set_stylebox("normal", "Button", _box(GOLD))
	t.set_stylebox("hover", "Button", _box(GOLD.lightened(0.12)))
	t.set_stylebox("pressed", "Button", _box(GOLD.darkened(0.15)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", _box(Color(0.45, 0.45, 0.45)))
	for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(s, "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(0.2, 0.2, 0.2))
	t.set_stylebox("panel", "PanelContainer", _box(PANEL, 22))
	t.set_color("font_color", "Label", Color.WHITE)
	t.set_constant("outline_size", "Label", 0)
	_theme = t
	return t


static func _box(c: Color, r := 18) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(r)
	b.content_margin_left = 22
	b.content_margin_right = 22
	b.content_margin_top = 10
	b.content_margin_bottom = 10
	return b


static func label(text: String, size := 26, color := Color.WHITE, align := HORIZONTAL_ALIGNMENT_CENTER,
		wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, cb: Callable, color := GOLD, size := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	if color != GOLD:
		b.add_theme_stylebox_override("normal", _box(color))
		b.add_theme_stylebox_override("hover", _box(color.lightened(0.12)))
		b.add_theme_stylebox_override("pressed", _box(color.darkened(0.15)))
		b.add_theme_color_override("font_color", Color.WHITE if color.get_luminance() < 0.5 else INK)
		b.add_theme_color_override("font_hover_color", Color.WHITE if color.get_luminance() < 0.5 else INK)
	b.pressed.connect(cb)
	return b


## لوحة وسط الشاشة فيها عمود عناصر
static func dialog(parent: Node, children: Array, width := 560) -> PanelContainer:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = width
	center.add_child(p)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 26)
	p.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	for c in children:
		v.add_child(c)
	p.set_meta("dim", dim)
	return p


static func close_dialog(p: PanelContainer) -> void:
	(p.get_meta("dim") as Node).queue_free()


static func stars_text(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(3 - n)


## شريط أرقام (للطيارة في الحظيرة)
static func stat_bar(name: String, value: float) -> Control:
	var h := HBoxContainer.new()
	var l := label(name, 20, Color(0.85, 0.88, 0.95), HORIZONTAL_ALIGNMENT_RIGHT)
	l.custom_minimum_size.x = 110
	h.add_child(l)
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 1
	bar.value = clampf(value, 0.05, 1.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(220, 16)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD
	fill.set_corner_radius_all(8)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.15)
	bg.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", bg)
	bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	h.add_child(bar)
	return h
