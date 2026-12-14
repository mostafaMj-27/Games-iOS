class_name SpyHud
extends CanvasLayer

signal start_mission_requested(mission_id: int)
signal resume_requested()
signal restart_requested()
signal back_to_menu_requested()
signal action_pressed(action_name: String)
signal ending_chosen(ending_key: String)

var _menu_root: Control
var _briefing_root: Control
var _play_root: Control
var _pause_root: Control
var _end_root: Control
var _finale_root: Control

var _selected_mission_id: int = 1
var _mission_list_box: VBoxContainer

# عناصر الإحاطة
var _br_code: Label
var _br_title: Label
var _br_meta: Label
var _br_body: Label

# عناصر اللعب
var _obj_label: Label
var _stealth_label: Label
var _hp_bar: ProgressBar
var _ammo_label: Label
var _status_banner: Label
var _radio_panel: PanelContainer
var _radio_speaker: Label
var _radio_text: Label
var _radio_timer: float = 0.0
var _context_btn: Button
var _context_action: String = ""
var _progress_panel: PanelContainer
var _progress_label: Label
var _progress_bar: ProgressBar
var _crosshair: Control
var _damage_vignette: ColorRect
var _radar: Control
var _jam_btn: Button
var _coin_btn: Button
var _heal_btn: Button
var _crouch_btn: Button
var _aim_btn: Button

# عناصر شاشة النهاية
var _end_title: Label
var _end_rank: Label
var _end_stats: Label
var _end_story: Label
var _end_next_btn: Button

# تحكم اللمس
var joy_vec: Vector2 = Vector2.ZERO
var _joy_touch_id: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _look_touch_id: int = -1
var _joy_ring: ColorRect
var _joy_knob: ColorRect

# بيانات الرادار
var radar_player_pos: Vector3 = Vector3.ZERO
var radar_player_yaw: float = 0.0
var radar_guards: Array = []
var radar_cameras: Array = []
var radar_target_pos: Vector3 = Vector3.ZERO
var radar_has_target: bool = false

func _ready() -> void:
	layer = 10
	_build_menu_ui()
	_build_briefing_ui()
	_build_play_ui()
	_build_pause_ui()
	_build_end_ui()
	_build_finale_ui()
	show_menu()

func _style_box(bg: Color, border: Color = Color(0.22, 0.35, 0.48, 0.6), radius: int = 8, bw: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

func _make_btn(text: String, accent: Color, min_sz: Vector2 = Vector2(120, 44), font_sz: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _style_box(Color(accent.r * 0.22, accent.g * 0.22, accent.b * 0.26, 0.88), accent, 10, 2))
	b.add_theme_stylebox_override("hover", _style_box(Color(accent.r * 0.35, accent.g * 0.35, accent.b * 0.40, 0.95), accent, 10, 2))
	b.add_theme_stylebox_override("pressed", _style_box(Color(accent.r * 0.50, accent.g * 0.50, accent.b * 0.55, 1.0), accent, 10, 2))
	b.focus_mode = Control.FOCUS_NONE
	return b

func _build_menu_ui() -> void:
	_menu_root = Control.new()
	_menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_menu_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.045, 0.07, 0.92)
	_menu_root.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	_menu_root.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 32)
	margin.add_child(hbox)

	# العمود الأيسر: العنوان والهوية الاستخباراتية
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 12)
	hbox.add_child(left)

	var stamp := Label.new()
	stamp.text = "● سري للغاية — الشعبة 4 للرصد الخارجي"
	stamp.add_theme_font_size_override("font_size", 15)
	stamp.add_theme_color_override("font_color", Game.COL_AMBER)
	left.add_child(stamp)

	var title := Label.new()
	title.text = "الملف الصفر"
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", Game.COL_TEXT)
	left.add_child(title)

	var sub := Label.new()
	sub.text = "بلا اسم… بلا أثر\nتسلل واستخبارات واقعية — منظور ثالث خلف الكتف"
	sub.add_theme_font_size_override("font_size", 19)
	sub.add_theme_color_override("font_color", Game.COL_CYAN)
	left.add_child(sub)

	var controls_hint := Label.new()
	controls_hint.text = "التحكم: اللمس على الجوال | الكمبيوتر: WASD حركة، C انحناء، كليك يمين تصويب،\nكليك يسار إطلاق، E إخضاع/تفاعل، F سحب حارس، X تشويش كاميرا، G عملة، H ضمادة"
	controls_hint.add_theme_font_size_override("font_size", 13)
	controls_hint.add_theme_color_override("font_color", Game.COL_MUTED)
	left.add_child(controls_hint)

	# العمود الأيمن: ملفات العمليات
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(540, 0)
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _style_box(Game.COL_PANEL, Game.COL_CYAN, 12, 1))
	hbox.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	right_panel.add_child(rv)

	var hdr_row := HBoxContainer.new()
	rv.add_child(hdr_row)

	var hdr := Label.new()
	hdr.text = "ملفات العمليات (12 مهمة — 4 فصول)"
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", Game.COL_CYAN)
	hdr_row.add_child(hdr)

	var unlock_b := _make_btn("فتح الكل", Game.COL_AMBER, Vector2(104, 36), 14)
	unlock_b.pressed.connect(func() -> void:
		Game.unlock_all_missions()
		_refresh_mission_list()
	)
	hdr_row.add_child(unlock_b)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(scroll)

	_mission_list_box = VBoxContainer.new()
	_mission_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mission_list_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_mission_list_box)

func _refresh_mission_list() -> void:
	for c in _mission_list_box.get_children():
		c.queue_free()
	for m in MissionData.get_missions():
		var mid: int = int(m["id"])
		var playable: bool = bool(m["playable"])
		var unlocked: bool = playable and (mid <= Game.unlocked_mission)
		var rank: String = str(Game.best_ranks.get(str(mid), ""))
		var txt := "%s  |  %s\n%s" % [m["code"], m["title"], m["location"]]
		if rank != "":
			txt += "  —  التصنيف: %s" % rank
		elif not playable:
			txt += "  —  (قريباً)"
		elif not unlocked:
			txt += "  —  (مغلق)"

		var col := Game.COL_CYAN if unlocked else Color(0.35, 0.38, 0.44)
		var b := _make_btn(txt, col, Vector2(0, 74), 16)
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.disabled = not unlocked
		b.pressed.connect(func() -> void: show_briefing(mid))
		_mission_list_box.add_child(b)

func _build_briefing_ui() -> void:
	_briefing_root = Control.new()
	_briefing_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_briefing_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.025, 0.038, 0.058, 0.96)
	_briefing_root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_briefing_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 480)
	panel.add_theme_stylebox_override("panel", _style_box(Game.COL_PANEL, Game.COL_AMBER, 12, 2))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	_br_code = Label.new()
	_br_code.add_theme_font_size_override("font_size", 15)
	_br_code.add_theme_color_override("font_color", Game.COL_AMBER)
	v.add_child(_br_code)

	_br_title = Label.new()
	_br_title.add_theme_font_size_override("font_size", 32)
	_br_title.add_theme_color_override("font_color", Game.COL_TEXT)
	v.add_child(_br_title)

	_br_meta = Label.new()
	_br_meta.add_theme_font_size_override("font_size", 16)
	_br_meta.add_theme_color_override("font_color", Game.COL_CYAN)
	v.add_child(_br_meta)

	_br_body = Label.new()
	_br_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_br_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_br_body.add_theme_font_size_override("font_size", 19)
	_br_body.add_theme_color_override("font_color", Game.COL_TEXT)
	v.add_child(_br_body)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)

	var back_b := _make_btn("رجوع", Color(0.5, 0.55, 0.62), Vector2(140, 48), 18)
	back_b.pressed.connect(show_menu)
	row.add_child(back_b)

	var go_b := _make_btn("بدء العملية ▶", Game.COL_GREEN, Vector2(210, 48), 20)
	go_b.pressed.connect(func() -> void: start_mission_requested.emit(_selected_mission_id))
	row.add_child(go_b)

func _build_play_ui() -> void:
	_play_root = Control.new()
	_play_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_play_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_play_root)

	# وميض الإصابة الأحمر على الحواف
	_damage_vignette = ColorRect.new()
	_damage_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_vignette.color = Color(0.85, 0.08, 0.08, 0.0)
	_play_root.add_child(_damage_vignette)

	# مؤشر التصويب في المنتصف
	_crosshair = Control.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(_draw_crosshair)
	_play_root.add_child(_crosshair)

	# الرادار التكتيكي المصغّر أعلى اليسار
	_radar = Control.new()
	_radar.position = Vector2(18, 18)
	_radar.custom_minimum_size = Vector2(132, 132)
	_radar.size = Vector2(132, 132)
	_radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radar.draw.connect(_draw_radar)
	_play_root.add_child(_radar)

	# شريط الصحة والظل والذخيرة بجانب الرادار
	var top_left := PanelContainer.new()
	top_left.position = Vector2(162, 18)
	top_left.custom_minimum_size = Vector2(265, 96)
	top_left.add_theme_stylebox_override("panel", _style_box(Color(0.04, 0.06, 0.09, 0.78), Game.COL_CYAN, 8, 1))
	_play_root.add_child(top_left)

	var tlv := VBoxContainer.new()
	tlv.add_theme_constant_override("separation", 4)
	top_left.add_child(tlv)

	_stealth_label = Label.new()
	_stealth_label.text = "● مخفي في الظل"
	_stealth_label.add_theme_font_size_override("font_size", 15)
	_stealth_label.add_theme_color_override("font_color", Game.COL_GREEN)
	tlv.add_child(_stealth_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.min_value = 0
	_hp_bar.max_value = 100
	_hp_bar.value = 100
	_hp_bar.custom_minimum_size = Vector2(0, 14)
	_hp_bar.show_percentage = false
	tlv.add_child(_hp_bar)

	_ammo_label = Label.new()
	_ammo_label.text = "كاتم صوت: 10 / 20"
	_ammo_label.add_theme_font_size_override("font_size", 15)
	_ammo_label.add_theme_color_override("font_color", Game.COL_TEXT)
	tlv.add_child(_ammo_label)

	# صندوق الهدف أعلى اليمين + زر الإيقاف
	var top_right := HBoxContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -450
	top_right.offset_right = -18
	top_right.offset_top = 18
	top_right.offset_bottom = 86
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 10)
	_play_root.add_child(top_right)

	var obj_panel := PanelContainer.new()
	obj_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	obj_panel.add_theme_stylebox_override("panel", _style_box(Color(0.04, 0.06, 0.09, 0.80), Game.COL_AMBER, 8, 1))
	top_right.add_child(obj_panel)

	_obj_label = Label.new()
	_obj_label.text = "الهدف الحالي"
	_obj_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_obj_label.add_theme_font_size_override("font_size", 15)
	_obj_label.add_theme_color_override("font_color", Game.COL_TEXT)
	obj_panel.add_child(_obj_label)

	var pause_b := _make_btn("❚❚", Color(0.55, 0.62, 0.7), Vector2(54, 54), 18)
	pause_b.pressed.connect(func() -> void: action_pressed.emit("pause"))
	top_right.add_child(pause_b)

	# بانر تنبيه سريع أعلى المنتصف (مثل: إنذار / تم نسخ البطاقة)
	_status_banner = Label.new()
	_status_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_status_banner.offset_left = -240
	_status_banner.offset_right = 240
	_status_banner.offset_top = 86
	_status_banner.offset_bottom = 122
	_status_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_banner.add_theme_font_size_override("font_size", 18)
	_status_banner.add_theme_color_override("font_color", Game.COL_AMBER)
	_play_root.add_child(_status_banner)

	# شريط تقدم الاختراق / نسخ بطاقة RFID
	_progress_panel = PanelContainer.new()
	_progress_panel.set_anchors_preset(Control.PRESET_CENTER)
	_progress_panel.offset_left = -170
	_progress_panel.offset_right = 170
	_progress_panel.offset_top = 60
	_progress_panel.offset_bottom = 128
	_progress_panel.visible = false
	_progress_panel.add_theme_stylebox_override("panel", _style_box(Game.COL_PANEL, Game.COL_CYAN, 10, 2))
	_play_root.add_child(_progress_panel)

	var pv := VBoxContainer.new()
	_progress_panel.add_child(pv)
	_progress_label = Label.new()
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_label.add_theme_font_size_override("font_size", 15)
	_progress_label.add_theme_color_override("font_color", Game.COL_CYAN)
	pv.add_child(_progress_label)
	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.show_percentage = false
	pv.add_child(_progress_bar)

	# زر تفاعل سياقي كبير في أسفل المنتصف (إخضاع / اختراق / سحب)
	_context_btn = _make_btn("تفاعل [E]", Game.COL_AMBER, Vector2(260, 52), 18)
	_context_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_context_btn.offset_left = -130
	_context_btn.offset_right = 130
	_context_btn.offset_top = -172
	_context_btn.offset_bottom = -118
	_context_btn.visible = false
	_context_btn.pressed.connect(func() -> void:
		if _context_action != "":
			action_pressed.emit(_context_action)
	)
	_play_root.add_child(_context_btn)

	# صندوق الراديو أسفل المنتصف
	_radio_panel = PanelContainer.new()
	_radio_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_radio_panel.offset_left = -330
	_radio_panel.offset_right = 330
	_radio_panel.offset_top = -104
	_radio_panel.offset_bottom = -16
	_radio_panel.visible = false
	_radio_panel.add_theme_stylebox_override("panel", _style_box(Color(0.03, 0.05, 0.08, 0.90), Game.COL_CYAN, 10, 1))
	_play_root.add_child(_radio_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 3)
	_radio_panel.add_child(rv)
	_radio_speaker = Label.new()
	_radio_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_radio_speaker.add_theme_font_size_override("font_size", 14)
	rv.add_child(_radio_speaker)
	_radio_text = Label.new()
	_radio_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_radio_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio_text.add_theme_font_size_override("font_size", 16)
	_radio_text.add_theme_color_override("font_color", Game.COL_TEXT)
	rv.add_child(_radio_text)

	# مؤشر عصا اللمس اليسرى
	_joy_ring = ColorRect.new()
	_joy_ring.size = Vector2(116, 116)
	_joy_ring.color = Color(0.25, 0.75, 0.90, 0.16)
	_joy_ring.visible = false
	_joy_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_root.add_child(_joy_ring)

	_joy_knob = ColorRect.new()
	_joy_knob.size = Vector2(44, 44)
	_joy_knob.color = Color(0.25, 0.85, 0.96, 0.55)
	_joy_knob.visible = false
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_root.add_child(_joy_knob)

	# أزرار اللمس التكتيكية (أسفل اليمين)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grid.offset_left = -224
	grid.offset_right = -18
	grid.offset_top = -222
	grid.offset_bottom = -18
	_play_root.add_child(grid)

	_aim_btn = _make_btn("تصويب", Game.COL_CYAN, Vector2(96, 56), 15)
	_aim_btn.pressed.connect(func() -> void: action_pressed.emit("aim"))
	grid.add_child(_aim_btn)

	var fire_b := _make_btn("إطلاق", Game.COL_RED, Vector2(96, 56), 16)
	fire_b.pressed.connect(func() -> void: action_pressed.emit("fire"))
	grid.add_child(fire_b)

	_crouch_btn = _make_btn("انحناء", Game.COL_GREEN, Vector2(96, 54), 15)
	_crouch_btn.pressed.connect(func() -> void: action_pressed.emit("crouch"))
	grid.add_child(_crouch_btn)

	_jam_btn = _make_btn("تشويش", Game.COL_CYAN, Vector2(96, 54), 15)
	_jam_btn.pressed.connect(func() -> void: action_pressed.emit("jammer"))
	grid.add_child(_jam_btn)

	_coin_btn = _make_btn("عملة (5)", Game.COL_AMBER, Vector2(96, 52), 14)
	_coin_btn.pressed.connect(func() -> void: action_pressed.emit("coin"))
	grid.add_child(_coin_btn)

	_heal_btn = _make_btn("ضمادة (2)", Game.COL_GREEN, Vector2(96, 52), 14)
	_heal_btn.pressed.connect(func() -> void: action_pressed.emit("heal"))
	grid.add_child(_heal_btn)

func _build_pause_ui() -> void:
	_pause_root = Control.new()
	_pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_root.visible = false
	add_child(_pause_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.03, 0.05, 0.78)
	_pause_root.add_child(bg)

	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_root.add_child(c)

	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(360, 290)
	p.add_theme_stylebox_override("panel", _style_box(Game.COL_PANEL, Game.COL_CYAN, 12, 2))
	c.add_child(p)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)

	var t := Label.new()
	t.text = "إيقاف مؤقت"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 28)
	v.add_child(t)

	var b1 := _make_btn("متابعة العملية", Game.COL_GREEN, Vector2(240, 48), 18)
	b1.pressed.connect(func() -> void: resume_requested.emit())
	v.add_child(b1)

	var b2 := _make_btn("إعادة المهمة", Game.COL_AMBER, Vector2(240, 48), 18)
	b2.pressed.connect(func() -> void: restart_requested.emit())
	v.add_child(b2)

	var b3 := _make_btn("القائمة الرئيسية", Color(0.55, 0.6, 0.68), Vector2(240, 48), 18)
	b3.pressed.connect(func() -> void: back_to_menu_requested.emit())
	v.add_child(b3)

func _build_end_ui() -> void:
	_end_root = Control.new()
	_end_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_root.visible = false
	add_child(_end_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.035, 0.055, 0.94)
	_end_root.add_child(bg)

	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_root.add_child(c)

	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(760, 470)
	p.add_theme_stylebox_override("panel", _style_box(Game.COL_PANEL, Game.COL_CYAN, 14, 2))
	c.add_child(p)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 32)
	v.add_child(_end_title)

	_end_rank = Label.new()
	_end_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_rank.add_theme_font_size_override("font_size", 22)
	_end_rank.add_theme_color_override("font_color", Game.COL_AMBER)
	v.add_child(_end_rank)

	_end_stats = Label.new()
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_stats.add_theme_font_size_override("font_size", 16)
	_end_stats.add_theme_color_override("font_color", Game.COL_CYAN)
	v.add_child(_end_stats)

	_end_story = Label.new()
	_end_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_story.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_end_story.add_theme_font_size_override("font_size", 18)
	_end_story.add_theme_color_override("font_color", Game.COL_TEXT)
	v.add_child(_end_story)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)

	var r_btn := _make_btn("إعادة المهمة", Game.COL_AMBER, Vector2(170, 48), 18)
	r_btn.pressed.connect(func() -> void: restart_requested.emit())
	row.add_child(r_btn)

	_end_next_btn = _make_btn("المهمة التالية ▶", Game.COL_GREEN, Vector2(200, 48), 18)
	_end_next_btn.pressed.connect(func() -> void: show_briefing(_selected_mission_id + 1))
	row.add_child(_end_next_btn)

	var m_btn := _make_btn("ملفات العمليات", Color(0.55, 0.6, 0.68), Vector2(170, 48), 18)
	m_btn.pressed.connect(func() -> void: back_to_menu_requested.emit())
	row.add_child(m_btn)

func _build_finale_ui() -> void:
	_finale_root = Control.new()
	_finale_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finale_root.visible = false
	add_child(_finale_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.03, 0.05, 0.95)
	_finale_root.add_child(bg)

	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finale_root.add_child(c)

	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(760, 400)
	p.add_theme_stylebox_override("panel", _style_box(Game.COL_PANEL, Game.COL_AMBER, 14, 2))
	c.add_child(p)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	p.add_child(v)

	var t := Label.new()
	t.text = "القرار الأخير — مصير «الملف الصفر»"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 30)
	t.add_theme_color_override("font_color", Game.COL_AMBER)
	v.add_child(t)

	var desc := Label.new()
	desc.text = "سقط المستشار عادل الصفدي وأُوقف البثّ… و«الملف الصفر» الذي يثبت أنك الرائد طارق المنصور الآن بين يديك.\n\nما الذي تختاره لنهاية قصتك؟"
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 19)
	desc.add_theme_color_override("font_color", Game.COL_TEXT)
	v.add_child(desc)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)

	var b_ret := _make_btn("استعادة الاسم\n(تسليم الملف والعودة لعائلتك)", Game.COL_GREEN, Vector2(310, 82), 17)
	b_ret.pressed.connect(func() -> void: ending_chosen.emit("return"))
	row.add_child(b_ret)

	var b_gh := _make_btn("البقاء شبحاً\n(حرق الملف وملاحقة فروع الحلقة)", Game.COL_CYAN, Vector2(310, 82), 17)
	b_gh.pressed.connect(func() -> void: ending_chosen.emit("ghost"))
	row.add_child(b_gh)

func show_finale_choice() -> void:
	_play_root.visible = false
	_pause_root.visible = false
	_end_root.visible = false
	_finale_root.visible = true
	joy_vec = Vector2.ZERO

func show_menu() -> void:
	_refresh_mission_list()
	_menu_root.visible = true
	_briefing_root.visible = false
	_play_root.visible = false
	_pause_root.visible = false
	_end_root.visible = false
	if _finale_root: _finale_root.visible = false
	joy_vec = Vector2.ZERO

func show_briefing(mission_id: int) -> void:
	_selected_mission_id = mission_id
	var m := MissionData.get_mission(mission_id)
	_br_code.text = "%s  —  %s" % [m["code"], m["chapter"]]
	_br_title.text = str(m["title"])
	_br_meta.text = "الموقع: %s  |  الطقس: %s" % [m["location"], m["weather"]]
	_br_body.text = str(m["briefing"])
	_menu_root.visible = false
	_briefing_root.visible = true
	_play_root.visible = false
	_pause_root.visible = false
	_end_root.visible = false

func show_play() -> void:
	_menu_root.visible = false
	_briefing_root.visible = false
	_play_root.visible = true
	_pause_root.visible = false
	_end_root.visible = false

func show_pause(paused: bool) -> void:
	_pause_root.visible = paused
	joy_vec = Vector2.ZERO

func show_mission_end(success: bool, mission_id: int, rank: String, stats_text: String, story_text: String) -> void:
	_selected_mission_id = mission_id
	_end_title.text = "تمت العملية بنجاح" if success else "فشلت العملية"
	_end_title.add_theme_color_override("font_color", Game.COL_GREEN if success else Game.COL_RED)
	_end_rank.text = ("التصنيف الاستخباراتي: " + rank) if success else "تم كشفك أو تصفيتك"
	_end_stats.text = stats_text
	_end_story.text = story_text
	var has_next := success and mission_id < Game.TOTAL_MISSIONS
	_end_next_btn.visible = has_next
	_play_root.visible = false
	_pause_root.visible = false
	if _finale_root: _finale_root.visible = false
	_end_root.visible = true
	joy_vec = Vector2.ZERO

func show_radio(speaker: String, role: String, col: Color, text: String, duration: float = 5.5) -> void:
	_radio_speaker.text = "📡 %s (%s)" % [speaker, role]
	_radio_speaker.add_theme_color_override("font_color", col)
	_radio_text.text = text
	_radio_panel.visible = true
	_radio_timer = duration

func set_context_prompt(visible_flag: bool, text: String = "", action_name: String = "") -> void:
	_context_btn.visible = visible_flag
	if visible_flag:
		_context_btn.text = text
		_context_action = action_name
	else:
		_context_action = ""

func set_progress(visible_flag: bool, text: String = "", pct: float = 0.0) -> void:
	_progress_panel.visible = visible_flag
	if visible_flag:
		_progress_label.text = text
		_progress_bar.value = clampf(pct * 100.0, 0.0, 100.0)

func update_hud(delta: float, player: SpyPlayer, obj_text: String, status_text: String, status_col: Color) -> void:
	if _radio_timer > 0.0:
		_radio_timer -= delta
		if _radio_timer <= 0.0:
			_radio_panel.visible = false

	_obj_label.text = obj_text
	_status_banner.text = status_text
	_status_banner.add_theme_color_override("font_color", status_col)
	_hp_bar.value = player.hp

	if player.disguised:
		_stealth_label.text = "🎭 متنكّر (%s)" % player.disguise_name
		_stealth_label.add_theme_color_override("font_color", Game.COL_CYAN)
	elif player.light_exposure < 0.35:
		_stealth_label.text = "● مخفي في الظل (%d%%)" % int(player.light_exposure * 100)
		_stealth_label.add_theme_color_override("font_color", Game.COL_GREEN)
	elif player.light_exposure < 0.68:
		_stealth_label.text = "◐ شبه مكشوف (%d%%)" % int(player.light_exposure * 100)
		_stealth_label.add_theme_color_override("font_color", Game.COL_AMBER)
	else:
		_stealth_label.text = "◉ تحت الضوء مباشرة (%d%%)" % int(player.light_exposure * 100)
		_stealth_label.add_theme_color_override("font_color", Game.COL_RED)

	var w_lbl := "تخدير صامت" if player.non_lethal_mode else "كاتم صوت"
	_ammo_label.text = "%s: %d / %d" % [w_lbl, player.ammo_mag, player.ammo_reserve]

	_crouch_btn.text = "وقوف" if player.is_crouching else "انحناء"
	_aim_btn.text = "إلغاء" if player.is_aiming else "تصويب"
	_jam_btn.text = "تشويش" if player.jammer_cooldown <= 0.0 else ("%ds" % int(ceil(player.jammer_cooldown)))
	_coin_btn.text = "عملة (%d)" % player.coins
	_heal_btn.text = "علاج..." if player.heal_timer > 0.0 else ("ضمادة (%d)" % player.medkits)

	var low_hp_alpha := clampf((45.0 - player.hp) / 110.0, 0.0, 0.38)
	_damage_vignette.color.a = maxf(player.hit_flash * 0.45, low_hp_alpha)

	_crosshair.visible = not player._in_ads_fp
	_crosshair.queue_redraw()
	_radar.queue_redraw()

func handle_touch_input(event: InputEvent, player: SpyPlayer) -> void:
	if not _play_root.visible:
		return
	var vp_w := get_viewport().get_visible_rect().size.x
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < vp_w * 0.45 and _joy_touch_id == -1:
				_joy_touch_id = event.index
				_joy_origin = event.position
				_joy_ring.position = _joy_origin - _joy_ring.size * 0.5
				_joy_knob.position = _joy_origin - _joy_knob.size * 0.5
				_joy_ring.visible = true
				_joy_knob.visible = true
			elif event.position.x >= vp_w * 0.45 and _look_touch_id == -1:
				_look_touch_id = event.index
		else:
			if event.index == _joy_touch_id:
				_joy_touch_id = -1
				joy_vec = Vector2.ZERO
				_joy_ring.visible = false
				_joy_knob.visible = false
			elif event.index == _look_touch_id:
				_look_touch_id = -1
	elif event is InputEventScreenDrag:
		if event.index == _joy_touch_id:
			var d: Vector2 = event.position - _joy_origin
			var max_r := 52.0
			if d.length() > max_r:
				d = d.normalized() * max_r
			_joy_knob.position = _joy_origin + d - _joy_knob.size * 0.5
			joy_vec = Vector2(d.x / max_r, -d.y / max_r)
		elif event.index == _look_touch_id:
			player.add_look_delta(event.relative.x * 1.35, event.relative.y * 1.15)

func _draw_crosshair() -> void:
	var c := Color(0.22, 0.90, 1.0, 0.85)
	_crosshair.draw_line(Vector2(-9, 0), Vector2(-3, 0), c, 1.6)
	_crosshair.draw_line(Vector2(3, 0), Vector2(9, 0), c, 1.6)
	_crosshair.draw_line(Vector2(0, -9), Vector2(0, -3), c, 1.6)
	_crosshair.draw_line(Vector2(0, 3), Vector2(0, 9), c, 1.6)
	_crosshair.draw_circle(Vector2.ZERO, 1.5, c)

func _draw_radar() -> void:
	var sz := _radar.size
	var center := sz * 0.5
	var rad := sz.x * 0.47
	_radar.draw_circle(center, rad, Color(0.03, 0.06, 0.09, 0.82))
	_radar.draw_arc(center, rad, 0, TAU, 36, Color(0.18, 0.78, 0.88, 0.7), 1.8)
	_radar.draw_arc(center, rad * 0.5, 0, TAU, 24, Color(0.18, 0.78, 0.88, 0.25), 1.0)

	var scale_f := rad / 32.0
	var cs := cos(-radar_player_yaw)
	var sn := sin(-radar_player_yaw)

	# رسم الهدف
	if radar_has_target:
		var rel := radar_target_pos - radar_player_pos
		var rx := (rel.x * cs - rel.z * sn) * scale_f
		var ry := (rel.x * sn + rel.z * cs) * scale_f
		var p := Vector2(rx, ry)
		if p.length() > rad - 6.0:
			p = p.normalized() * (rad - 6.0)
		_radar.draw_circle(center + p, 4.5, Game.COL_AMBER)

	# رسم الكاميرات
	for cam in radar_cameras:
		if not is_instance_valid(cam):
			continue
		var rel: Vector3 = cam.global_position - radar_player_pos
		var p := Vector2((rel.x * cs - rel.z * sn) * scale_f, (rel.x * sn + rel.z * cs) * scale_f)
		if p.length() < rad - 4.0:
			var cc := Game.COL_CYAN if cam.jammed_timer > 0.0 else Game.COL_GREEN
			_radar.draw_rect(Rect2(center + p - Vector2(3, 3), Vector2(6, 6)), cc)

	# رسم الحراس
	for g in radar_guards:
		if not is_instance_valid(g) or not g.is_active():
			continue
		var rel: Vector3 = g.global_position - radar_player_pos
		var p := Vector2((rel.x * cs - rel.z * sn) * scale_f, (rel.x * sn + rel.z * cs) * scale_f)
		if p.length() < rad - 4.0:
			var gc := Game.COL_RED if g.state == SpyGuard.State.ALERT else (Game.COL_AMBER if g.state != SpyGuard.State.PATROL else Color(0.9, 0.35, 0.35))
			if g.has_rfid_card and not g.rfid_cloned:
				gc = Game.COL_CYAN
			_radar.draw_circle(center + p, 3.6, gc)

	# رسم اللاعب بالمنتصف
	_radar.draw_circle(center, 4.0, Color.WHITE)
	_radar.draw_line(center, center + Vector2(0, -10), Game.COL_CYAN, 2.0)
