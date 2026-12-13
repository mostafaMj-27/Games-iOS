class_name Hud
extends CanvasLayer
## الواجهة أثناء اللعب: نيشان، علامات إصابة، اتجاه الضرر، علامة الهدف، ترجمة الراديو،
## منظار القنّاصة، الذخيرة، وأزرار اللمس (عصا يسار، سحب يمين للنظر، أزرار).

signal pause_pressed

var player: Player
var mission: Node
var touch := false
var draw: Control # كل الرسم الخفيف هنا
var obj_label: Label
var obj_flash := 0.0
var ammo_label: Label
var wep_label: Label
var nade_label: Label
var radio_box: PanelContainer
var radio_name: Label
var radio_text: Label
var radio_queue: Array = []
var radio_left := 0.0
var toast: Label
var toast_left := 0.0
var hurt_rect: TextureRect
var scope: Control
var marker := Vector3.INF
var marker_label := ""
var hit_t := 0.0
var hit_kill := false
var hit_head := false
var dmg_dirs: Array = [] # [زاوية، وقت]
var interact_label := ""
var interact_p := -1.0 # -1 = ما فيه تفاعل
var interact_held := false

# اللمس وتخصيص أماكن الأزرار
var buttons := {} # id -> [pos, r, text]
var fingers := {} # index -> "stick" / "look" / زر
var stick_origin := Vector2.ZERO
var stick_pos := Vector2.ZERO
var stick_finger := -1
var hp_fill: ColorRect
var edit_mode := false
var _edit_selected := "fire"
var _edit_drag := ""
var _edit_bar: PanelContainer
var _edit_title: Label
var _edit_size_slider: HSlider
var _edit_done_cb: Callable
# أشرطة وعناوين المشهد السينمائي الافتتاحي (مثل ألعاب البلايستيشن!)
var cinema_active := false
var cinema_skip_cb: Callable
var _cinema_root: Control
var _cinema_top: ColorRect
var _cinema_bot: ColorRect
var _cinema_ch: Label
var _cinema_title: Label
var _cinema_meta: Label
var _hud_root: Control
var squad_panel: PanelContainer
var squad_label: Label
var squad_menu_open := false


func setup(p: Player, m: Node) -> void:
	player = p
	mission = m
	touch = Game.mobile or "touch=1" in OS.get_cmdline_user_args()
	player.touch = touch
	player.hud = self
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UI.theme()
	add_child(root)
	_hud_root = root
	# طبقة المشهد السينمائي الافتتاحي (أشرطة سوداء + بيانات المهمة بأسلوب Call of Duty / PlayStation)
	_cinema_root = Control.new()
	_cinema_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinema_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinema_root.theme = UI.theme()
	_cinema_root.visible = false
	add_child(_cinema_root)
	_cinema_top = ColorRect.new()
	_cinema_top.color = Color(0, 0, 0, 0.96)
	_cinema_top.anchor_right = 1.0
	_cinema_top.offset_bottom = 86.0
	_cinema_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinema_root.add_child(_cinema_top)
	_cinema_bot = ColorRect.new()
	_cinema_bot.color = Color(0, 0, 0, 0.96)
	_cinema_bot.anchor_top = 1.0
	_cinema_bot.anchor_right = 1.0
	_cinema_bot.anchor_bottom = 1.0
	_cinema_bot.offset_top = -102.0
	_cinema_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinema_root.add_child(_cinema_bot)
	var cv := VBoxContainer.new()
	cv.anchor_left = 0.25
	cv.anchor_right = 1.0
	cv.anchor_top = 1.0
	cv.anchor_bottom = 1.0
	cv.offset_right = -48.0
	cv.offset_top = -235.0
	cv.offset_bottom = -112.0
	cv.add_theme_constant_override("separation", 4)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinema_root.add_child(cv)
	_cinema_ch = UI.label("", 20, Color(0.82, 0.85, 0.92), HORIZONTAL_ALIGNMENT_RIGHT)
	_cinema_title = UI.label("", 48, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_cinema_meta = UI.label("", 22, Color(0.95, 0.95, 0.96), HORIZONTAL_ALIGNMENT_RIGHT)
	for cl in [_cinema_ch, _cinema_title, _cinema_meta]:
		cl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		cl.add_theme_constant_override("outline_size", 7)
		cv.add_child(cl)
	var skip_l := UI.label("اضغط في أي مكان للتخطي", 17, Color(0.75, 0.78, 0.85), HORIZONTAL_ALIGNMENT_LEFT)
	skip_l.anchor_top = 1.0
	skip_l.anchor_bottom = 1.0
	skip_l.offset_left = 36.0
	skip_l.offset_top = -62.0
	skip_l.offset_right = 340.0
	skip_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinema_root.add_child(skip_l)
	# وميض الضرر (أحمر على الأطراف)
	hurt_rect = TextureRect.new()
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.05, 0.5)
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gr.colors = PackedColorArray([Color(0.6, 0, 0, 0), Color(0.6, 0, 0, 0.15), Color(0.5, 0, 0, 0.85)])
	g.gradient = gr
	hurt_rect.texture = g
	hurt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_rect.stretch_mode = TextureRect.STRETCH_SCALE
	hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hurt_rect.visible = false
	root.add_child(hurt_rect)
	# منظار القنّاصة
	scope = Control.new()
	scope.set_anchors_preset(Control.PRESET_FULL_RECT)
	scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scope.draw.connect(_draw_scope)
	scope.visible = false
	root.add_child(scope)
	draw = Control.new()
	draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw.draw.connect(_draw)
	root.add_child(draw)
	# الهدف (ثابت فوق يمين حتى مع لغة Android العربية RTL عشان ما يتداخل مع زر الإيقاف يسار!)
	var op := PanelContainer.new()
	op.layout_direction = Control.LAYOUT_DIRECTION_LTR
	op.add_theme_stylebox_override("panel", _panel(Color(0, 0, 0, 0.38)))
	op.position = Vector2(0, 18)
	op.anchor_left = 1.0
	op.anchor_right = 1.0
	op.offset_left = -450
	op.offset_right = -18
	op.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(op)
	var ov := VBoxContainer.new()
	op.add_child(ov)
	ov.add_child(UI.label("الهدف", 16, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT))
	obj_label = UI.label("", 22, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
	ov.add_child(obj_label)
	# بطاقة حالة وأوامر الفرقة التكتيكية (أعلى يسار الشاشة)
	squad_panel = PanelContainer.new()
	squad_panel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	squad_panel.add_theme_stylebox_override("panel", _panel(Color(0.03, 0.08, 0.06, 0.56)))
	squad_panel.position = Vector2(96 if touch else 18, 18)
	squad_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(squad_panel)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 2)
	sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	squad_panel.add_child(sv)
	squad_label = UI.label("الفرقة • اتبعني", 18, Color(0.45, 0.96, 0.62), HORIZONTAL_ALIGNMENT_LEFT)
	squad_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	squad_label.add_theme_constant_override("outline_size", 4)
	sv.add_child(squad_label)
	if not touch:
		var keys_l := UI.label("[1] اتبعني  [2] انشر هنا  [3] هجوم  [4] اثبت", 14, Color(0.84, 0.90, 0.88), HORIZONTAL_ALIGNMENT_LEFT)
		keys_l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		keys_l.add_theme_constant_override("outline_size", 3)
		sv.add_child(keys_l)
	# بطاقة الذخيرة والصحة والقنابل (واضحة جداً أسفل منتصف الشاشة في التابلت، وأسفل يسار في الكمبيوتر!)
	var ammo_panel := PanelContainer.new()
	ammo_panel.add_theme_stylebox_override("panel", _panel(Color(0.04, 0.05, 0.07, 0.68)))
	ammo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if touch:
		ammo_panel.anchor_left = 0.5
		ammo_panel.anchor_right = 0.5
		ammo_panel.anchor_top = 1.0
		ammo_panel.anchor_bottom = 1.0
		ammo_panel.offset_left = -160
		ammo_panel.offset_right = 160
		ammo_panel.offset_top = -108
		ammo_panel.offset_bottom = -14
	else:
		ammo_panel.anchor_top = 1.0
		ammo_panel.anchor_bottom = 1.0
		ammo_panel.offset_left = 24
		ammo_panel.offset_right = 285
		ammo_panel.offset_top = -124
		ammo_panel.offset_bottom = -18
	root.add_child(ammo_panel)
	var ab := VBoxContainer.new()
	ab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ab.add_theme_constant_override("separation", 3)
	ammo_panel.add_child(ab)
	var align := HORIZONTAL_ALIGNMENT_CENTER if touch else HORIZONTAL_ALIGNMENT_LEFT
	ammo_label = UI.label("", 32, Color.WHITE, align)
	wep_label = UI.label("", 17, Color(0.88, 0.90, 0.96), align)
	nade_label = UI.label("", 16, UI.GOLD, align)
	for l in [ammo_label, wep_label, nade_label]:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("outline_size", 5)
	ab.add_child(ammo_label)
	var info_row := HBoxContainer.new()
	info_row.alignment = BoxContainer.ALIGNMENT_CENTER if touch else BoxContainer.ALIGNMENT_BEGIN
	info_row.add_theme_constant_override("separation", 14)
	info_row.add_child(wep_label)
	info_row.add_child(nade_label)
	ab.add_child(info_row)
	# شريط الصحة (HP Bar — اتجاه LTR ثابت عشان ينقص من اليمين لليسار بشكل طبيعي على Android العربي)
	var hp_bg := ColorRect.new()
	hp_bg.layout_direction = Control.LAYOUT_DIRECTION_LTR
	hp_bg.color = Color(1, 1, 1, 0.16)
	hp_bg.custom_minimum_size = Vector2(0, 8)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ab.add_child(hp_bg)
	hp_fill = ColorRect.new()
	hp_fill.color = Color(0.32, 0.88, 0.42)
	hp_fill.anchor_bottom = 1.0
	hp_fill.anchor_right = 1.0
	hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bg.add_child(hp_fill)
	# الراديو (فوق بطاقة الذخيرة بوضوح بدون ما يغطي على الطلق أو الأزرار)
	radio_box = PanelContainer.new()
	radio_box.add_theme_stylebox_override("panel", _panel(Color(0, 0, 0, 0.58)))
	radio_box.anchor_left = 0.5
	radio_box.anchor_right = 0.5
	radio_box.anchor_top = 1.0
	radio_box.anchor_bottom = 1.0
	radio_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	radio_box.offset_left = -270
	radio_box.offset_right = 270
	radio_box.offset_top = -175 if touch else -140
	radio_box.offset_bottom = -120 if touch else -24
	radio_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radio_box.visible = false
	root.add_child(radio_box)
	var rv := VBoxContainer.new()
	radio_box.add_child(rv)
	radio_name = UI.label("", 18, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	radio_text = UI.label("", 23, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
	rv.add_child(radio_name)
	rv.add_child(radio_text)
	# رسائل وسط الشاشة
	toast = UI.label("", 30, UI.GOLD)
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.offset_top = 150
	toast.offset_left = -400
	toast.offset_right = 400
	toast.visible = false
	root.add_child(toast)
	if not touch:
		var pb := UI.button("II", func(): pause_pressed.emit(), UI.PANEL, 20)
		pb.position = Vector2(14, 14)
		pb.visible = false
		root.add_child(pb)
	weapon_changed()


func _panel(c: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(10)
	b.content_margin_left = 16
	b.content_margin_right = 16
	b.content_margin_top = 8
	b.content_margin_bottom = 8
	return b


func _default_buttons(s: Vector2) -> Dictionary:
	# التوزيع الافتراضي المريح للتابلت بأسلوب PUBG Mobile + أزرار ميلان الرأس + السكين التكتيكية / الاغتيال الصامت
	var jtxt := "تسلّق" if (player and player.can_vault_now and not edit_mode) else "قفز"
	var ktxt := "اغتيال" if (player and player.stealth_target_now != null and not edit_mode) else "سكين"
	return {
		"fire": [Vector2(s.x - 165, s.y - 205), 74.0, "نار"],
		"fire2": [Vector2(130, s.y - 385), 48.0, "نار"],
		"peek_l": [Vector2(120, s.y - 490), 38.0, "ميل ◄"],
		"peek_r": [Vector2(215, s.y - 490), 38.0, "► ميل"],
		"aim": [Vector2(s.x - 305, s.y - 105), 52.0, "تصويب"],
		"knife": [Vector2(s.x - 320, s.y - 365), 42.0, ktxt],
		"jump": [Vector2(s.x - 72, s.y - 200), 44.0, jtxt],
		"crouch": [Vector2(s.x - 72, s.y - 88), 44.0, "انحناء"],
		"reload": [Vector2(s.x - 310, s.y - 245), 40.0, "تعبئة"],
		"nade": [Vector2(s.x - 205, s.y - 345), 40.0, "قنبلة"],
		"swap": [Vector2(s.x - 86, s.y - 325), 40.0, "تبديل"],
		"eye": [Vector2(s.x - 220, 195), 36.0, "نظر"],
		"view": [Vector2(s.x - 70, 195), 36.0, "منظور"],
		"squad": [Vector2(145, 130), 38.0, "أوامر"],
		"pause": [Vector2(50, 48), 30.0, "II"],
	}


func _layout_buttons(s: Vector2) -> void:
	buttons = _default_buttons(s)
	# تطبيق الأماكن والأحجام المخصصة المحفوظة من محرر الأزرار!
	for id in buttons:
		if Game.hud_layout.has(id):
			var cfg = Game.hud_layout[id]
			if typeof(cfg) == TYPE_ARRAY and cfg.size() >= 3:
				var b: Array = buttons[id]
				b[0] = Vector2(clampf(float(cfg[0]) * s.x, 42.0, s.x - 42.0), clampf(float(cfg[1]) * s.y, 42.0, s.y - 42.0))
				b[1] = b[1] * clampf(float(cfg[2]), 0.65, 1.55)
	if interact_p >= 0.0 and not edit_mode:
		buttons["use"] = [Vector2(s.x / 2.0, s.y - 230), 60.0, interact_label]
	if squad_menu_open and not edit_mode and buttons.has("squad"):
		var base_p: Vector2 = buttons["squad"][0]
		var row_y: float = clampf(base_p.y, 92.0, s.y - 160.0)
		var start_x: float = clampf(base_p.x + 86.0, 110.0, s.x - 360.0)
		buttons["cmd_follow"] = [Vector2(start_x, row_y), 37.0, "اتبعني"]
		buttons["cmd_deploy"] = [Vector2(start_x + 84.0, row_y), 37.0, "انشر هنا"]
		buttons["cmd_attack"] = [Vector2(start_x + 168.0, row_y), 37.0, "هجوم"]
		buttons["cmd_hold"] = [Vector2(start_x + 252.0, row_y), 37.0, "اثبت"]


## فتح محرر تخصيص أماكن وأحجام الأزرار بالسحب والإفلات (مثل PUBG!)
func open_layout_editor(on_done: Callable) -> void:
	edit_mode = true
	_edit_done_cb = on_done
	_edit_drag = ""
	_edit_selected = "aim"
	process_mode = Node.PROCESS_MODE_ALWAYS
	release_all()
	_build_edit_bar()
	draw.queue_redraw()


func _build_edit_bar() -> void:
	if _edit_bar and is_instance_valid(_edit_bar):
		_edit_bar.queue_free()
	_edit_bar = PanelContainer.new()
	_edit_bar.add_theme_stylebox_override("panel", _panel(Color(0.05, 0.06, 0.09, 0.92)))
	_edit_bar.anchor_left = 0.5
	_edit_bar.anchor_right = 0.5
	_edit_bar.offset_left = -350
	_edit_bar.offset_right = 350
	_edit_bar.offset_top = 14
	_edit_bar.theme = UI.theme()
	add_child(_edit_bar)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_edit_bar.add_child(vb)
	_edit_title = UI.label("اسحب أي زر لتغيير مكانه — المحدد: تصويب", 19, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(_edit_title)
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	vb.add_child(r1)
	_edit_size_slider = HSlider.new()
	_edit_size_slider.min_value = 0.65
	_edit_size_slider.max_value = 1.55
	_edit_size_slider.step = 0.05
	_edit_size_slider.value = _get_btn_scale(_edit_selected)
	_edit_size_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit_size_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_edit_size_slider.value_changed.connect(func(v):
		_set_btn_scale(_edit_selected, v)
		draw.queue_redraw())
	r1.add_child(_edit_size_slider)
	r1.add_child(UI.label("حجم الزر", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT))
	var al_sl := HSlider.new()
	al_sl.min_value = 0.35
	al_sl.max_value = 1.0
	al_sl.step = 0.05
	al_sl.value = Game.hud_alpha
	al_sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	al_sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	al_sl.value_changed.connect(func(v):
		Game.hud_alpha = v
		draw.queue_redraw())
	r1.add_child(al_sl)
	r1.add_child(UI.label("الشفافية", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT))
	var r2 := HBoxContainer.new()
	r2.alignment = BoxContainer.ALIGNMENT_CENTER
	r2.add_theme_constant_override("separation", 12)
	vb.add_child(r2)
	r2.add_child(UI.button("افتراضي", func():
		Game.hud_layout.clear()
		Game.hud_alpha = 0.88
		_edit_size_slider.value = 1.0
		draw.queue_redraw(), UI.PANEL, 18))
	r2.add_child(UI.button("حفظ وإغلاق", _close_layout_editor, UI.GOLD, 20))


func _get_btn_scale(id: String) -> float:
	if Game.hud_layout.has(id) and typeof(Game.hud_layout[id]) == TYPE_ARRAY and Game.hud_layout[id].size() >= 3:
		return float(Game.hud_layout[id][2])
	return 1.0


func _set_btn_scale(id: String, sc: float) -> void:
	var s := draw.size
	if s.x < 10.0 or s.y < 10.0:
		return
	var defs := _default_buttons(s)
	if not defs.has(id):
		return
	var cur_p: Vector2 = buttons[id][0] if buttons.has(id) else defs[id][0]
	Game.hud_layout[id] = [cur_p.x / s.x, cur_p.y / s.y, sc]


func _close_layout_editor() -> void:
	edit_mode = false
	_edit_drag = ""
	process_mode = Node.PROCESS_MODE_INHERIT
	if _edit_bar and is_instance_valid(_edit_bar):
		_edit_bar.queue_free()
		_edit_bar = null
	Game.save_game()
	draw.queue_redraw()
	if _edit_done_cb.is_valid():
		_edit_done_cb.call()


# ---------------- واجهة للمهمة ----------------
func set_objective(t: String) -> void:
	obj_label.text = t
	obj_flash = 2.5
	show_toast("هدف جديد: " + t, 3.0)


func show_toast(t: String, secs := 2.5) -> void:
	toast.text = t
	toast.visible = true
	toast_left = secs


func radio(lines: Array) -> void:
	for l in lines:
		radio_queue.append(l)


func start_cinema(ch_txt: String, title_txt: String, meta_txt: String, on_skip: Callable) -> void:
	cinema_active = true
	cinema_skip_cb = on_skip
	_cinema_ch.text = ch_txt
	_cinema_title.text = title_txt
	_cinema_meta.text = meta_txt
	_cinema_root.visible = true
	if _hud_root:
		_hud_root.visible = false
	release_all()


func end_cinema() -> void:
	cinema_active = false
	_cinema_root.visible = false
	if _hud_root:
		_hud_root.visible = true


func weapon_changed() -> void:
	if player == null:
		return
	var sup_tag := "  • كاتم صوت" if player.suppressed else ""
	wep_label.text = player.w().name + sup_tag
	nade_label.text = "قنابل: %d" % player.grenades


func squad_order_changed(_ord: String) -> void:
	_refresh_squad_label()


func _refresh_squad_label() -> void:
	if squad_panel == null or mission == null:
		return
	var alive_n := 0
	for a in mission.allies:
		if is_instance_valid(a) and not a.dead:
			alive_n += 1
	squad_panel.visible = alive_n > 0
	if alive_n <= 0:
		return
	var names := {"follow": "اتبعني", "deploy": "انتشار ميداني", "attack": "هجوم وتغطية", "hold": "ثبات في الموقع"}
	var ord_s: String = str(mission.get("squad_order")) if mission.get("squad_order") != null else "follow"
	squad_label.text = "الفرقة (%d) • %s" % [alive_n, names.get(ord_s, "اتبعني")]


func hit_marker(kill: bool, head: bool) -> void:
	hit_t = 0.25 if not kill else 0.5
	hit_kill = kill
	hit_head = head
	Sfx.play(self, Sfx.tick(), null, -18.0 if not kill else -12.0, 1.3 if not kill else 0.9)
	if kill and head:
		show_toast("طلقة راس!", 1.2)


func hurt(from: Vector3, src: Node3D = null) -> void:
	# دمج الطلقات المتتالية من نفس المصدر/الاتجاه وتحديث المؤشر بدل تكديس عدة أقواس فوق بعض
	for d in dmg_dirs:
		var same_src: bool = (src != null and d[3] == src)
		var near_pos: bool = (d[0] as Vector3).distance_to(from) < 4.5
		if same_src or near_pos:
			d[0] = from
			d[1] = 1.85
			d[2] = 1.0 # نبضة فلاش فورية
			d[3] = src
			return
	dmg_dirs.append([from, 1.85, 1.0, src])
	if dmg_dirs.size() > 6:
		dmg_dirs.pop_front()


# ---------------- كل إطار ----------------
func _process(dt: float) -> void:
	if player == null:
		return
	var a: int = player.mag[player.wname()]
	# علامة LTR تمنع قلب رقم المخزن والاحتياطي في Android العربي (تظهر دائماً 30 / 150)
	ammo_label.text = "\u200E%d / %d" % [a, player.reserve[player.wname()]]
	ammo_label.add_theme_color_override("font_color", Color(1, 0.35, 0.3) if a <= player.w().mag / 5 else Color.WHITE)
	if hp_fill:
		var hp_f := clampf(player.hp / 100.0, 0.0, 1.0)
		hp_fill.anchor_right = hp_f
		hp_fill.color = Color(0.32, 0.88, 0.42) if hp_f > 0.5 else (Color(0.95, 0.75, 0.2) if hp_f > 0.25 else Color(0.95, 0.25, 0.2))
	var hv := 1.0 - player.hp / 100.0
	hurt_rect.visible = hv > 0.02
	hurt_rect.modulate.a = clampf(hv * 1.3, 0.0, 1.0)
	scope.visible = player.wname() == "sniper" and player.aim_t > 0.85
	if obj_flash > 0.0:
		obj_flash -= dt
		obj_label.modulate = Color(1, 1, 1).lerp(UI.GOLD, absf(sin(obj_flash * 6.0)))
	if toast_left > 0.0:
		toast_left -= dt
		toast.visible = toast_left > 0.0
	# الراديو: سطر سطر
	if radio_left > 0.0:
		radio_left -= dt
		if radio_left <= 0.0:
			radio_box.visible = false
	if radio_left <= 0.0 and not radio_queue.is_empty():
		var l: Array = radio_queue.pop_front()
		var sp: Array = Data.SPEAKERS.get(l[0], [l[0], Color.WHITE])
		radio_name.text = sp[0]
		radio_name.add_theme_color_override("font_color", sp[1])
		radio_text.text = l[1]
		radio_box.visible = true
		radio_left = clampf(1.2 + l[1].length() * 0.065, 2.4, 6.5)
		if l[0] != "fahd":
			Sfx.play(self, Sfx.tick(), null, -22.0, 0.7)
	hit_t = maxf(0.0, hit_t - dt)
	_refresh_squad_label()
	for d in dmg_dirs:
		d[1] -= dt
		d[2] = maxf(0.0, float(d[2]) - dt * 5.0)
		if d[3] != null and is_instance_valid(d[3]):
			d[0] = (d[3] as Node3D).global_position
	dmg_dirs = dmg_dirs.filter(func(d): return float(d[1]) > 0.0)
	draw.queue_redraw()
	if scope.visible:
		scope.queue_redraw()


func _draw() -> void:
	var s := draw.size
	var c := s / 2.0
	# النيشان (يختفي بسلاسة عند فتح سكوب المنظور الأول أو سكوب المنظور الثالث مثل PUBG!)
	if not player.dead and not (player.wname() == "sniper" and player.aim_t > 0.85):
		var px := tan(deg_to_rad(player.spread())) / tan(deg_to_rad(player.cam.fov) / 2.0) * s.y / 2.0
		var gap := maxf(px, 4.0)
		var al := 1.0 - player.aim_t * 0.95
		var col := Color(1, 1, 1, 0.85 * al)
		if al > 0.05:
			for v in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				draw.draw_line(c + v * gap, c + v * (gap + 11.0), Color(0, 0, 0, 0.5 * al), 4.0)
				draw.draw_line(c + v * gap, c + v * (gap + 11.0), col, 2.0)
	# مؤشر التعشيق الدائري حول النيشان بالمنظورين (أول وثالث)
	if not player.dead and player.reload_left > 0.0:
		var r_tot: float = maxf(float(player.w().reload), 0.1)
		var r_p := clampf(1.0 - player.reload_left / r_tot, 0.0, 1.0)
		_ring(c, 26.0, r_p)
		draw.draw_string(ThemeDB.fallback_font, c + Vector2(-70, 48), "جاري التعشيق...", HORIZONTAL_ALIGNMENT_CENTER, 140, 16, UI.GOLD)
	# علامة الإصابة
	if hit_t > 0.0:
		var hc := Color(1, 0.25, 0.2) if hit_kill else Color.WHITE
		hc.a = clampf(hit_t * 4.0, 0.0, 1.0)
		for v in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw.draw_line(c + v * 7.0, c + v * 16.0, hc, 3.0 if hit_kill else 2.0)
	# مؤشر اتجاه الرصاص والضربات التكتيكي (دقيق 100% ويدور حياً مع التفات الكاميرا مثل CoD / PUBG!)
	if not dmg_dirs.is_empty() and player != null:
		var cam_f := -player.cam.global_basis.z
		cam_f.y = 0.0
		if cam_f.length_squared() < 0.001:
			cam_f = -player.global_basis.z
			cam_f.y = 0.0
		cam_f = cam_f.normalized()
		var cam_r := cam_f.cross(Vector3.UP).normalized()
		var arc_r := minf(s.x, s.y) * 0.215
		for d in dmg_dirs:
			var src_p: Vector3 = d[0]
			var t_left: float = float(d[1])
			var pulse: float = float(d[2])
			var to_src := Vector3(src_p.x - player.global_position.x, 0.0, src_p.z - player.global_position.z)
			var scr_ang := -PI * 0.5
			if to_src.length_squared() > 0.001:
				to_src = to_src.normalized()
				var sx := to_src.dot(cam_r) # +يمين / -يسار
				var sy := -to_src.dot(cam_f) # -أمام (أعلى) / +خلف (أسفل)
				scr_ang = atan2(sy, sx)
			var al2 := clampf(t_left / 0.85, 0.0, 1.0)
			_draw_dmg_arc(c, arc_r, scr_ang, 0.42, 16.0, al2, pulse)
	# علامة الهدف
	if marker != Vector3.INF and not player.dead:
		var cam := player.cam
		var behind := cam.is_position_behind(marker)
		var sp := cam.unproject_position(marker)
		if behind:
			sp = c - (sp - c) * 10.0
		var m := 60.0
		var clamped := Vector2(clampf(sp.x, m, s.x - m), clampf(sp.y, m + 60, s.y - 140.0))
		var dist := player.global_position.distance_to(marker)
		var mc := UI.GOLD
		draw.draw_colored_polygon(PackedVector2Array([clamped + Vector2(0, -12), clamped + Vector2(10, 0), clamped + Vector2(0, 12), clamped + Vector2(-10, 0)]), mc)
		var font := ThemeDB.fallback_font
		var txt := "%d م" % int(dist)
		if marker_label != "":
			txt = marker_label + " • " + txt
		draw.draw_string(font, clamped + Vector2(-70, 34), txt, HORIZONTAL_ALIGNMENT_CENTER, 140, 18, Color.WHITE)
	# علامات الجنود الحلفاء (الكتيبة السابعة) + منارة نقطة الانتشار الخضراء!
	if mission and not player.dead and not cinema_active:
		var cam_a := player.cam
		var f_a := ThemeDB.fallback_font
		var ord_tags := {"follow": "", "deploy": " • انتشار", "attack": " • هجوم", "hold": " • ثابت"}
		for a in mission.allies:
			if not is_instance_valid(a) or a.dead:
				continue
			var wp_a: Vector3 = a.global_position + Vector3.UP * 2.15
			var dist_a := player.global_position.distance_to(a.global_position)
			if cam_a.is_position_behind(wp_a) or dist_a > 95.0:
				continue
			var sp_a := cam_a.unproject_position(wp_a)
			var ac := Color(0.28, 0.98, 0.54, 0.96)
			draw.draw_colored_polygon(PackedVector2Array([sp_a + Vector2(0, -8), sp_a + Vector2(7, 0), sp_a + Vector2(0, 8), sp_a + Vector2(-7, 0)]), ac)
			var cs: String = str(a.get("callsign")) if a.get("callsign") != null else "حليف"
			var ao: String = str(a.get("squad_order")) if a.get("squad_order") != null else "follow"
			var lbl_a := "%s%s" % [cs, ord_tags.get(ao, "")]
			draw.draw_rect(Rect2(sp_a + Vector2(-62, -31), Vector2(124, 20)), Color(0.02, 0.05, 0.04, 0.62))
			draw.draw_string(f_a, sp_a + Vector2(-78, -15), lbl_a, HORIZONTAL_ALIGNMENT_CENTER, 156, 14, Color(0.84, 1.0, 0.90, 0.98))
		var bcn: Node3D = mission.get("squad_beacon")
		if bcn != null and is_instance_valid(bcn):
			var bpos := bcn.global_position + Vector3.UP * 1.8
			if not cam_a.is_position_behind(bpos):
				var bsp := cam_a.unproject_position(bpos)
				var bc := Color(0.28, 1.0, 0.56, 0.98)
				draw.draw_arc(bsp, 12.0, 0, TAU, 24, Color(0, 0, 0, 0.55), 5.0)
				draw.draw_arc(bsp, 12.0, 0, TAU, 24, bc, 2.5)
				draw.draw_rect(Rect2(bsp + Vector2(-72, -36), Vector2(144, 21)), Color(0.02, 0.08, 0.04, 0.72))
				draw.draw_string(f_a, bsp + Vector2(-76, -20), "نقطة الانتشار • %d م" % int(player.global_position.distance_to(bcn.global_position)), HORIZONTAL_ALIGNMENT_CENTER, 152, 14, bc)
	# مؤشرات التسلل والكشف فوق رؤوس الأعداء (؟ أصفر عند الشك -> ! أحمر عند الانكشاف، مثل Call of Duty / Far Cry!)
	if mission and not player.dead and not cinema_active:
		var cam_s := player.cam
		var f_s := ThemeDB.fallback_font
		for e in mission.enemies():
			var aw: float = float(e.get("awareness")) if e.get("awareness") != null else 0.0
			var fl: float = float(e.get("_alert_flash")) if e.get("_alert_flash") != null else 0.0
			if aw <= 0.06 and fl <= 0.0:
				continue
			var wp: Vector3 = e.global_position + Vector3.UP * 2.15
			if cam_s.is_position_behind(wp) or wp.distance_to(player.global_position) > 55.0:
				continue
			var sp2 := cam_s.unproject_position(wp)
			if fl > 0.0:
				draw.draw_string(f_s, sp2 + Vector2(-16, 0), "!", HORIZONTAL_ALIGNMENT_CENTER, 32, 28, Color(1.0, 0.2, 0.15))
			elif e.get("state") != "combat":
				draw.draw_rect(Rect2(sp2 + Vector2(-20, -28), Vector2(40, 5)), Color(0, 0, 0, 0.55))
				draw.draw_rect(Rect2(sp2 + Vector2(-20, -28), Vector2(40.0 * clampf(aw, 0.0, 1.0), 5)), Color(1.0, 0.82, 0.15))
				draw.draw_string(f_s, sp2 + Vector2(-16, -32), "؟", HORIZONTAL_ALIGNMENT_CENTER, 32, 22, Color(1.0, 0.85, 0.2))
	# تفاعل (الكمبيوتر) أو تنبيه الاغتيال الصامت بالسكين
	if interact_p >= 0.0 and not touch:
		var font2 := ThemeDB.fallback_font
		draw.draw_string(font2, c + Vector2(-200, 120), "اضغط مطوّل E: " + interact_label, HORIZONTAL_ALIGNMENT_CENTER, 400, 24, Color.WHITE)
		_ring(c + Vector2(0, 160), 20.0, interact_p)
	elif player.stealth_target_now != null and not touch and not cinema_active:
		var font3 := ThemeDB.fallback_font
		draw.draw_string(font3, c + Vector2(-220, 130), "[F] اغتيال صامت بالسكين", HORIZONTAL_ALIGNMENT_CENTER, 440, 24, Color(1.0, 0.82, 0.22))
	if touch or edit_mode:
		_draw_touch()


func _ring(p: Vector2, r: float, t: float) -> void:
	draw.draw_arc(p, r, 0, TAU, 32, Color(1, 1, 1, 0.3), 5.0)
	if t > 0.0:
		draw.draw_arc(p, r, -PI / 2, -PI / 2 + TAU * t, 32, UI.GOLD, 5.0)


func _draw_touch() -> void:
	_layout_buttons(draw.size)
	var font := ThemeDB.fallback_font
	var al_mul := 1.0 if edit_mode else Game.hud_alpha
	if edit_mode:
		draw.draw_rect(Rect2(Vector2.ZERO, draw.size), Color(0, 0, 0, 0.42))
	for id in buttons:
		if not edit_mode and id == "swap" and player.weapons.size() < 2:
			continue
		if not edit_mode and id == "eye" and player.fps:
			continue
		if not edit_mode and id == "squad" and (mission == null or mission.allies.filter(func(a): return is_instance_valid(a) and not a.dead).is_empty()):
			continue
		var b: Array = buttons[id]
		var held: bool = fingers.values().has(id) or (edit_mode and _edit_drag == id)
		var cur_ord: String = str(mission.get("squad_order")) if (mission and mission.get("squad_order") != null) else "follow"
		var active: bool = (id == "aim" and player.aiming) or (id == "crouch" and player.crouch) or (id == "eye" and player.free_looking) or (id == "jump" and player.can_vault_now and not edit_mode) or (id == "peek_l" and player.peek_dir == -1) or (id == "peek_r" and player.peek_dir == 1) or (id == "knife" and player.stealth_target_now != null and not edit_mode) or (id == "squad" and squad_menu_open) or (id == "cmd_follow" and cur_ord == "follow") or (id == "cmd_deploy" and cur_ord == "deploy") or (id == "cmd_attack" and cur_ord == "attack") or (id == "cmd_hold" and cur_ord == "hold")
		var fill := Color(0.06, 0.08, 0.12, (0.48 if held else 0.30) * al_mul)
		if id == "squad" or id.begins_with("cmd_"):
			fill = Color(0.08, 0.28, 0.16, (0.64 if held else 0.44) * al_mul)
		if active:
			var act_c := Color(0.95, 0.25, 0.15) if id == "knife" else (Color(0.22, 0.85, 0.46) if (id == "squad" or id.begins_with("cmd_")) else UI.GOLD)
			fill = Color(act_c, 0.68 * al_mul)
		if id == "fire" or id == "fire2":
			fill = Color(0.85, 0.2, 0.15, (0.52 if held else 0.32) * al_mul)
		if edit_mode and id == _edit_selected:
			fill = Color(UI.GOLD, 0.45)
		draw.draw_circle(b[0], b[1], fill)
		var border_col := UI.GOLD if (edit_mode and id == _edit_selected) else Color(1, 1, 1, 0.58 * al_mul)
		draw.draw_arc(b[0], b[1], 0, TAU, 40, border_col, 3.5 if (edit_mode and id == _edit_selected) else 2.0)
		if id == "peek_l" or id == "peek_r":
			# أيقونة PUBG الشهيرة: شخص مائل لليسار أو اليمين + سهم واضح!
			var dir_s := -1.0 if id == "peek_l" else 1.0
			var ic := Color(1, 1, 1, 0.96 * al_mul)
			var ctr: Vector2 = b[0]
			var rr_s: float = b[1]
			var hip := ctr + Vector2(0.0, rr_s * 0.42)
			var sh := ctr + Vector2(dir_s * rr_s * 0.26, -rr_s * 0.08)
			var hd := ctr + Vector2(dir_s * rr_s * 0.36, -rr_s * 0.34)
			draw.draw_line(hip, sh, ic, 4.5)
			draw.draw_line(sh + Vector2(-dir_s * rr_s * 0.22, rr_s * 0.08), sh + Vector2(dir_s * rr_s * 0.22, -rr_s * 0.06), ic, 3.5)
			draw.draw_circle(hd, rr_s * 0.16, ic)
			# خط الغطاء العمودي تحت الجندي
			draw.draw_line(ctr + Vector2(-dir_s * rr_s * 0.36, rr_s * 0.48), ctr + Vector2(-dir_s * rr_s * 0.36, -rr_s * 0.05), Color(UI.GOLD if active else Color.WHITE, 0.65 * al_mul), 2.5)
		else:
			var fs := int(clampf(b[1] * 0.42, 15.0, 26.0))
			draw.draw_string(font, b[0] + Vector2(-b[1], fs * 0.35), b[2], HORIZONTAL_ALIGNMENT_CENTER, b[1] * 2.0, fs, Color(1, 1, 1, 0.95 * al_mul))
		if id == "use":
			_ring(b[0], b[1] + 8.0, interact_p)
	# العصا + دائرة قفل الركض التلقائي فوق العصا (أسلوب PUBG Mobile!)
	if stick_finger >= 0:
		draw.draw_circle(stick_origin, 85.0, Color(1, 1, 1, 0.1))
		draw.draw_arc(stick_origin, 85.0, 0, TAU, 40, Color(1, 1, 1, 0.35), 2.0)
		var lock_p := stick_origin + Vector2(0, -130.0)
		var locked := player.sprint_lock
		draw.draw_circle(lock_p, 24.0, Color(UI.GOLD, 0.55 if locked else 0.15))
		draw.draw_arc(lock_p, 24.0, 0, TAU, 28, Color(UI.GOLD if locked else Color.WHITE, 0.75 if locked else 0.35), 2.0)
		draw.draw_string(font, lock_p + Vector2(-24, 6), "ركض", HORIZONTAL_ALIGNMENT_CENTER, 48, 13, Color.WHITE)
		draw.draw_circle(stick_origin + (stick_pos - stick_origin).limit_length(85.0), 34.0, Color(UI.GOLD if locked else Color.WHITE, 0.5))
	else:
		var hint := Vector2(170, draw.size.y - 170)
		draw.draw_arc(hint, 85.0, 0, TAU, 40, Color(1, 1, 1, 0.18), 2.0)
		draw.draw_circle(hint, 34.0, Color(UI.GOLD if player.sprint_lock else Color.WHITE, 0.35 if player.sprint_lock else 0.15))
		if player.sprint_lock:
			draw.draw_string(font, hint + Vector2(-50, -100), "ركض تلقائي", HORIZONTAL_ALIGNMENT_CENTER, 100, 15, UI.GOLD)


func _draw_scope() -> void:
	var s := scope.size
	var c := s / 2.0
	var r := s.y * 0.46
	var black := Color(0, 0, 0)
	# رسم الحواف السوداء بحلقة سميكة نظيفة + مستطيلين جانبيين (بدون مضلعات متداخلة أو أخطاء triangulation!)
	scope.draw_rect(Rect2(0, 0, maxf(0.0, c.x - r + 2.0), s.y), black)
	scope.draw_rect(Rect2(c.x + r - 2.0, 0, maxf(0.0, s.x - c.x - r + 2.0), s.y), black)
	scope.draw_rect(Rect2(0, 0, s.x, maxf(0.0, c.y - r + 2.0)), black)
	scope.draw_rect(Rect2(0, c.y + r - 2.0, s.x, maxf(0.0, s.y - c.y - r + 2.0)), black)
	scope.draw_arc(c, r + r * 0.35, 0, TAU, 96, black, r * 0.72)
	scope.draw_arc(c, r, 0, TAU, 64, Color(0.05, 0.05, 0.05), 6.0)
	scope.draw_line(Vector2(c.x - r, c.y), Vector2(c.x + r, c.y), Color(0, 0, 0, 0.85), 1.5)
	scope.draw_line(Vector2(c.x, c.y - r), Vector2(c.x, c.y + r), Color(0, 0, 0, 0.85), 1.5)
	for k in range(1, 5):
		scope.draw_line(Vector2(c.x - 6, c.y + k * 22.0), Vector2(c.x + 6, c.y + k * 22.0), Color(0, 0, 0, 0.8), 1.5)
	scope.draw_circle(c, 2.0, Color(1, 0.15, 0.1))


# ---------------- اللمس ----------------
func _input(e: InputEvent) -> void:
	if cinema_active:
		if (e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed) or (e is InputEventKey and e.pressed and e.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]):
			if cinema_skip_cb.is_valid():
				cinema_skip_cb.call()
		return
	if edit_mode:
		_edit_input(e)
		return
	if not touch or player == null or get_tree().paused:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_press(e.index, e.position)
		else:
			_release(e.index)
	elif e is InputEventScreenDrag:
		var f = fingers.get(e.index)
		if f == "stick":
			stick_pos = e.position
			var diff_s := stick_pos - stick_origin
			var v: Vector2 = diff_s / 85.0
			player.move_vec = Vector2(v.x, -v.y).limit_length(1.0)
			# دفع العصا للأعلى فوق الدائرة يقفل الركض التلقائي مثل ببجي!
			if diff_s.y < -112.0 and absf(diff_s.x) < 52.0:
				player.sprint_lock = true
			elif diff_s.y > -75.0:
				player.sprint_lock = false
		elif f == "eye":
			player.free_look_drag(e.relative)
		elif f == "look" or f == "fire" or f == "fire2" or f == "aim" or f == "peek_l" or f == "peek_r":
			player.look(e.relative, true)


func _edit_input(e: InputEvent) -> void:
	if _edit_bar and is_instance_valid(_edit_bar) and (e is InputEventScreenTouch or e is InputEventMouseButton):
		if _edit_bar.get_global_rect().has_point(e.position):
			return
	var s := draw.size
	if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		if e.pressed:
			_layout_buttons(s)
			for id in buttons:
				var b: Array = buttons[id]
				if e.position.distance_to(b[0]) <= b[1] + 14.0:
					_edit_selected = id
					_edit_drag = id
					if _edit_title:
						_edit_title.text = "اسحب أي زر لتغيير مكانه — المحدد: " + str(b[2])
					if _edit_size_slider:
						_edit_size_slider.set_value_no_signal(_get_btn_scale(id))
					draw.queue_redraw()
					return
		else:
			_edit_drag = ""
			draw.queue_redraw()
	elif (e is InputEventScreenDrag or (e is InputEventMouseMotion and _edit_drag != "")) and _edit_drag != "":
		var p := Vector2(clampf(e.position.x, 42.0, s.x - 42.0), clampf(e.position.y, 130.0, s.y - 42.0))
		Game.hud_layout[_edit_drag] = [p.x / s.x, p.y / s.y, _get_btn_scale(_edit_drag)]
		draw.queue_redraw()


func _press(i: int, p: Vector2) -> void:
	for id in buttons:
		var b: Array = buttons[id]
		if p.distance_to(b[0]) <= b[1] + 10.0:
			fingers[i] = id
			match id:
				"fire", "fire2": player.trigger = true
				"aim": player.toggle_aim()
				"peek_l": player.toggle_peek(-1)
				"peek_r": player.toggle_peek(1)
				"jump": player.jump()
				"knife": player.knife_attack()
				"reload": player.reload()
				"nade": player.throw_grenade()
				"crouch": player.toggle_crouch()
				"swap": player.switch_weapon()
				"view": player.toggle_view()
				"eye": player.free_looking = true
				"squad": squad_menu_open = not squad_menu_open
				"cmd_follow":
					player.issue_squad_order("follow")
					squad_menu_open = false
				"cmd_deploy":
					player.issue_squad_order("deploy")
					squad_menu_open = false
				"cmd_attack":
					player.issue_squad_order("attack")
					squad_menu_open = false
				"cmd_hold":
					player.issue_squad_order("hold")
					squad_menu_open = false
				"pause": pause_pressed.emit()
				"use": interact_held = true
			return
	if p.x < draw.size.x * 0.42 and stick_finger < 0:
		fingers[i] = "stick"
		stick_finger = i
		stick_origin = p
		stick_pos = p
		player.sprint_lock = false
	else:
		fingers[i] = "look"


func _release(i: int) -> void:
	var f = fingers.get(i)
	fingers.erase(i)
	if f == "stick":
		stick_finger = -1
		player.move_vec = Vector2.ZERO
	elif f == "eye":
		player.free_looking = false
	elif f == "fire" or f == "fire2":
		if not fingers.values().has("fire") and not fingers.values().has("fire2"):
			player.trigger = false
	elif f == "use":
		interact_held = false


func release_all() -> void:
	fingers.clear()
	stick_finger = -1
	interact_held = false
	if player:
		player.move_vec = Vector2.ZERO
		player.sprint_lock = false
		player.free_looking = false
		player.trigger = false


## قوس اتجاهي تكتيكي مقوّس (أسلوب Call of Duty / PUBG) يشير بدقة لمصدر الرصاصة مع نبضة فلاش
func _draw_dmg_arc(center: Vector2, r: float, ang: float, half_span: float, thick: float, al: float, pulse: float) -> void:
	var segs := 10
	var glow_pts := PackedVector2Array()
	var main_pts := PackedVector2Array()
	var glow_in := PackedVector2Array()
	var main_in := PackedVector2Array()
	var r_push := r + pulse * 10.0
	for i in range(segs + 1):
		var u := float(i) / float(segs) # 0..1
		var a := ang - half_span + u * (half_span * 2.0)
		var dir := Vector2(cos(a), sin(a))
		# استدقاق أنيق: أعرض في المنتصف (تجاه المصدر) ومستدق عند الأطراف
		var w_fac := sin(u * PI)
		var th_main := thick * (0.14 + 0.96 * pow(w_fac, 0.72))
		var th_glow := th_main + 9.0 * w_fac + 3.0
		glow_pts.append(center + dir * (r_push + th_glow * 0.58))
		glow_in.append(center + dir * (r_push - th_glow * 0.42))
		main_pts.append(center + dir * (r_push + th_main * 0.55))
		main_in.append(center + dir * (r_push - th_main * 0.45))
	for i in range(segs, -1, -1):
		glow_pts.append(glow_in[i])
		main_pts.append(main_in[i])
	draw.draw_colored_polygon(glow_pts, Color(0.75, 0.02, 0.02, al * (0.34 + pulse * 0.22)))
	var core_col := Color(1.0, 0.12 + pulse * 0.32, 0.08 + pulse * 0.24, al * 0.94)
	draw.draw_colored_polygon(main_pts, core_col)
	# رأس سهم حاد في قمة القوس يشير مباشرة لمكان مطلق النار
	var tip_dir := Vector2(cos(ang), sin(ang))
	var tip_perp := Vector2(-tip_dir.y, tip_dir.x)
	var base_p := center + tip_dir * (r_push + thick * 0.42)
	var arrow := PackedVector2Array([
		base_p + tip_dir * (16.0 + pulse * 5.0),
		base_p + tip_perp * 11.0,
		base_p - tip_perp * 11.0,
	])
	draw.draw_colored_polygon(arrow, Color(1.0, 0.25 + pulse * 0.55, 0.20 + pulse * 0.45, al * 0.98))
