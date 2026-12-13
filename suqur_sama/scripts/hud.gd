extends CanvasLayer
## واجهة الطيران: عصا التحكم، زر الصاروخ والمناورة، الأهداف والعلامات، ونوافذ آخر المهمة

signal quit_to_map
signal retry
signal next_mission

var mission: Node3D
var root: Control
var top_label: Label
var hp_bar: ProgressBar
var missile_btn: TouchButton
var evade_btn: TouchButton
var flare_btn: TouchButton
var gun_btn: TouchButton
var view_btn: TouchButton
var warn: Label
var msg: Label
var markers: Markers
var hurt_rect: ColorRect
var danger: ColorRect # احمرار أطراف الشاشة كل ما قرب الصاروخ
var beep: AudioStreamPlayer
var _beep_t := 0.0
var _danger := 0.0
var _msg_t := 0.0


func _init(m: Node3D) -> void:
	mission = m
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UI.theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# التحكم ما ينعكس: العصا دائماً يسار تحت الإبهام
	root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	add_child(root)

	hurt_rect = ColorRect.new()
	hurt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_rect.color = Color(0.9, 0.1, 0.05, 0.0)
	hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hurt_rect)
	danger = ColorRect.new()
	danger.set_anchors_preset(Control.PRESET_FULL_RECT)
	danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float strength = 0.0;
void fragment() {
	float d = length((UV - 0.5) * vec2(1.4, 1.0));
	COLOR = vec4(1.0, 0.05, 0.02, strength * (0.12 + smoothstep(0.25, 0.85, d) * 0.85));
}"""
	var dm := ShaderMaterial.new()
	dm.shader = sh
	danger.material = dm
	root.add_child(danger)
	beep = AudioStreamPlayer.new()
	beep.stream = _make_beep()
	add_child(beep)

	markers = Markers.new()
	markers.mission = mission
	markers.set_anchors_preset(Control.PRESET_FULL_RECT)
	markers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(markers)

	# الشريط العلوي
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 20
	top.offset_right = -20
	top.offset_top = 12
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	var pause := UI.button("⏸", _pause, Color(0, 0, 0, 0.45), 24)
	top.add_child(pause)
	top_label = UI.label("", 24)
	top_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	top_label.add_theme_constant_override("outline_size", 7)
	top.add_child(top_label)
	var hp_box := VBoxContainer.new()
	hp_box.add_child(UI.label("الدرع", 18, Color(0.85, 0.9, 1.0)))
	hp_bar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(220, 18)
	hp_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.3, 0.85, 0.45)
	fill.set_corner_radius_all(9)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.45)
	bg.set_corner_radius_all(9)
	hp_bar.add_theme_stylebox_override("fill", fill)
	hp_bar.add_theme_stylebox_override("background", bg)
	hp_box.add_child(hp_bar)
	top.add_child(hp_box)

	# عصا التحكم يسار تحت
	var stick := Joystick.new()
	stick.mission = mission
	stick.anchor_top = 1.0
	stick.anchor_bottom = 1.0
	stick.offset_left = 30
	stick.offset_top = -300
	stick.offset_right = 330
	stick.offset_bottom = -20
	root.add_child(stick)

	# الأزرار يمين تحت
	missile_btn = TouchButton.new()
	missile_btn.title = "صاروخ"
	missile_btn.radius = 78
	missile_btn.color = Color(0.92, 0.3, 0.2)
	missile_btn.pressed.connect(func(): mission.fire_missile())
	_place_right(missile_btn, 250, 170, 150)
	missile_btn.radius = 66
	gun_btn = TouchButton.new()
	gun_btn.title = "رشاش"
	gun_btn.radius = 86
	gun_btn.color = Color(0.95, 0.65, 0.15)
	_place_right(gun_btn, 50, 50, 190)
	evade_btn = TouchButton.new()
	evade_btn.title = "مناورة"
	evade_btn.radius = 58
	evade_btn.color = Color(0.25, 0.55, 0.95)
	evade_btn.pressed.connect(func(): mission.evade())
	_place_right(evade_btn, 290, 30, 120)
	view_btn = TouchButton.new()
	view_btn.title = "منظور"
	view_btn.radius = 42
	view_btn.color = Color(0.3, 0.3, 0.38, 0.85)
	view_btn.pressed.connect(func(): mission.toggle_view())
	_place_right(view_btn, 95, 270, 96)
	flare_btn = TouchButton.new()
	flare_btn.title = "شعلة"
	flare_btn.radius = 50
	flare_btn.color = Color(0.78, 0.32, 0.85)
	flare_btn.pressed.connect(func(): mission.fire_flares())
	_place_right(flare_btn, 425, 40, 104)
	layout(false)

	warn = UI.label("⚠ صاروخ يلاحقك! سوّ مناورة", 30, Color(1, 0.35, 0.3))
	warn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	warn.offset_top = 70
	warn.offset_left = -300
	warn.offset_right = 300
	warn.visible = false
	root.add_child(warn)

	msg = UI.label("", 34, UI.GOLD)
	msg.set_anchors_preset(Control.PRESET_CENTER)
	msg.offset_left = -500
	msg.offset_right = 500
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.offset_top = -200
	msg.offset_bottom = -60
	msg.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	msg.add_theme_constant_override("outline_size", 8)
	root.add_child(msg)

	var m: Dictionary = mission.mission
	flash("%s\n%s" % [m.title, Data.briefing(m)], 3.5)


func _place_right(b: Control, right: float, bottom: float, size: float) -> void:
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	_set_box(b, right, bottom, size)
	root.add_child(b)


func _set_box(b: Control, right: float, bottom: float, size: float) -> void:
	b.offset_left = -right - size
	b.offset_right = -right
	b.offset_top = -bottom - size
	b.offset_bottom = -bottom


## ترتيب الأزرار: برا الطيارة عادي، وداخل القمرة نلمّها في الزاوية عشان ما تغطي الشاشات
func layout(cockpit: bool) -> void:
	# [زر، يمين، تحت، الحجم، نصف القطر]
	var L := [
		[gun_btn, 30, 30, 170, 78], [missile_btn, 205, 36, 128, 60], [evade_btn, 38, 214, 112, 52],
		[flare_btn, 178, 188, 102, 46], [view_btn, 52, 344, 82, 38],
	] if cockpit else [
		[gun_btn, 50, 50, 190, 86], [missile_btn, 250, 170, 150, 66], [evade_btn, 290, 30, 120, 58],
		[flare_btn, 425, 40, 104, 50], [view_btn, 95, 270, 96, 42],
	]
	for row in L:
		var b: TouchButton = row[0]
		_set_box(b, row[1], row[2], row[3])
		b.radius = row[4]
		b.modulate.a = 0.78 if cockpit else 1.0
		b.queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("missile"):
		mission.fire_missile()
	elif e.is_action_pressed("view"):
		mission.toggle_view()
	elif e.is_action_pressed("evade"):
		mission.evade()
	elif e.is_action_pressed("flare"):
		mission.fire_flares()
	elif e.is_action_pressed("ui_cancel") and not get_tree().paused:
		_pause()


func refresh(m: Node3D) -> void:
	m.firing = gun_btn.held or Input.is_action_pressed("fire")
	gun_btn.ready_glow = m.aim != null
	top_label.text = m.objective_text() + "   |   ↕ %d م%s" % [int(m.player.position.y), "" if m.engine_on else "  🔻 المحرك طافي"]
	hp_bar.max_value = m.st.hp
	hp_bar.value = m.hp
	missile_btn.title = "صاروخ %d" % m.missiles_left
	missile_btn.enabled = m.missiles_left > 0
	missile_btn.ready_glow = m.is_locked()
	evade_btn.enabled = m.evade_cd <= 0 and m.engine_on
	flare_btn.title = "شعلة %d" % m.flares_left
	flare_btn.enabled = m.flares_left > 0 and m.flare_cd <= 0
	flare_btn.ready_glow = m.incoming > 0 and m.flares_left > 0
	warn.visible = m.incoming > 0 and int(m.time * 4) % 2 == 0
	if m.out_of_bounds:
		warn.text = "ارجع لمنطقة المهمة ↩"
		warn.visible = true
	else:
		warn.text = "⚠ صاروخ يلاحقك! ارمِ شعلة أو سوّ مناورة"
	markers.queue_redraw()
	var dt := get_process_delta_time()
	if _msg_t > 0:
		_msg_t -= dt
		if _msg_t <= 0:
			msg.text = ""
	hurt_rect.color.a = maxf(0.0, hurt_rect.color.a - dt * 1.5)
	hurt_rect.visible = hurt_rect.color.a > 0.001 # طبقة كاملة الشاشة: لا نرسمها وهي شفافة
	_warning(m, dt)


## صوت "بيب" قصير نولّده بالكود (موجة جيبية 1100 هرتز)
func _make_beep() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.07)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var env := minf(1.0, minf(i / 200.0, (n - i) / 400.0))
		var v := int(sin(TAU * 1100.0 * i / rate) * 26000.0 * env)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


## تحذير الصاروخ: كل ما قرب زاد الصوت وسرعة البيب والاحمرار
func _warning(m: Node3D, dt: float) -> void:
	var t: float = m.threat if m.alive else 0.0
	_danger = lerpf(_danger, t * 0.75, minf(1.0, dt * 6.0))
	danger.material.set_shader_parameter("strength", _danger)
	danger.visible = _danger > 0.001
	if t <= 0.0:
		_beep_t = 0.0
		return
	_beep_t -= dt
	if _beep_t <= 0.0:
		_beep_t = lerpf(0.9, 0.07, t)
		beep.volume_db = lerpf(-26.0, 0.0, t)
		beep.pitch_scale = lerpf(0.9, 1.35, t)
		beep.play()


func flash(text: String, secs := 1.6) -> void:
	msg.text = text
	_msg_t = secs


func hurt() -> void:
	hurt_rect.color.a = 0.35
	hurt_rect.visible = true


func _pause() -> void:
	if get_tree().paused:
		return
	get_tree().paused = true
	_dlg = UI.dialog(root, [
		UI.label("استراحة ⏸", 34, UI.GOLD),
		UI.button("كمّل الطيران", _resume),
		UI.button("انسحب للخريطة", _quit, Color(0.3, 0.33, 0.4)),
	], 440)


var _dlg: PanelContainer
var _gain := 0
var _coins_label: Label
var _double_btn: Button


func _resume() -> void:
	get_tree().paused = false
	UI.close_dialog(_dlg)


func _quit() -> void:
	get_tree().paused = false
	quit_to_map.emit()


func _retry() -> void:
	retry.emit()


func _next() -> void:
	next_mission.emit()


## نافذة الخسارة: فرصة بإعلان (مرة وحدة) أو إعادة
func show_lost() -> void:
	var title := "فشلت المهمة ❌" if mission.objective_failed else ("تحطّمت طيارتك 💥" if mission.crashed else "انضربت طيارتك 💥")
	var items: Array = [UI.label(title, 34, Color(1, 0.45, 0.35)),
		UI.label(mission.objective_text(), 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)]
	if not mission.revived:
		items.append(UI.button("📺 كمّل بإعلان", _revive_ad))
	items.append(UI.button("أعد المهمة", _retry, Color(0.95, 0.95, 0.95)))
	items.append(UI.button("الخريطة", _quit, Color(0.3, 0.33, 0.4)))
	_dlg = UI.dialog(root, items, 480)


func _revive_ad() -> void:
	var ok: bool = await Ads.show_rewarded()
	if ok:
		UI.close_dialog(_dlg)
		mission.revive()


## نافذة الفوز: النجوم والمكافأة
func show_won(stars: int, before: int, gain: int, has_next: bool) -> void:
	_gain = gain
	var items: Array = [UI.label("المهمة نجحت! 🎖", 36, UI.GOLD), UI.label(UI.stars_text(stars), 54, UI.GOLD)]
	if before > 0:
		var note := "كانت %d نجوم وصارت %d" % [before, stars] if stars > before else "جيب نجوم أكثر: خلّص المهمة بدرع أكثر"
		items.append(UI.label(note, 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true))
	_coins_label = UI.label("+%d 💰" % gain if gain > 0 else "", 32)
	items.append(_coins_label)
	if gain > 0:
		_double_btn = UI.button("📺 ضاعف المكافأة", _double_ad, Color(0.25, 0.55, 0.95))
		items.append(_double_btn)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	if has_next:
		row.add_child(UI.button("المهمة التالية", _next))
	row.add_child(UI.button("الخريطة", _quit, Color(0.3, 0.33, 0.4)))
	items.append(row)
	_dlg = UI.dialog(root, items, 520)


func _double_ad() -> void:
	var ok: bool = await Ads.show_rewarded()
	if ok and is_instance_valid(_double_btn):
		Game.add_coins(_gain)
		_coins_label.text = "+%d 💰" % (_gain * 2)
		_double_btn.queue_free()


# ================= عصا التحكم =================
class Joystick extends Control:
	var mission: Node3D
	var touch := -1
	var knob := Vector2.ZERO
	const R := 110.0

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventScreenTouch:
			if e.pressed and touch == -1:
				touch = e.index
				_move(e.position)
			elif not e.pressed and e.index == touch:
				touch = -1
				knob = Vector2.ZERO
				mission.stick = Vector2.ZERO
				queue_redraw()
		elif e is InputEventScreenDrag and e.index == touch:
			_move(e.position)

	func _move(p: Vector2) -> void:
		knob = (p - size / 2.0).limit_length(R)
		mission.stick = knob / R
		queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		draw_circle(c, R + 10, Color(0, 0, 0, 0.25))
		draw_arc(c, R + 10, 0, TAU, 48, Color(1, 1, 1, 0.5), 3.0)
		draw_circle(c + knob, 46, Color(1, 1, 1, 0.75 if touch != -1 else 0.45))


# ================= زر لمس (يشتغل مع أكثر من إصبع) =================
class TouchButton extends Control:
	signal pressed
	var title := ""
	var radius := 70.0
	var color := Color.RED
	var enabled := true:
		set(v):
			if v != enabled:
				enabled = v
				queue_redraw()
	var ready_glow := false:
		set(v):
			if v != ready_glow:
				ready_glow = v
				queue_redraw()
	var _down := false
	var held: bool:
		get:
			return _down and enabled

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventScreenTouch:
			_down = e.pressed
			if e.pressed and enabled:
				pressed.emit()
			queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var col := color if enabled else Color(0.4, 0.4, 0.4)
		if ready_glow and enabled:
			draw_circle(c, radius + 12, Color(1, 0.85, 0.3, 0.45))
		draw_circle(c, radius, col.darkened(0.2) if _down else col)
		draw_arc(c, radius, 0, TAU, 48, Color(1, 1, 1, 0.7), 4.0)
		var f := get_theme_default_font()
		var fs := 24
		var w := f.get_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		draw_string(f, c + Vector2(-w / 2.0, fs * 0.35), title, HORIZONTAL_ALIGNMENT_CENTER, -1, fs, Color.WHITE)


# ================= علامات الأهداف =================
class Markers extends Control:
	var mission: Node3D

	func _draw() -> void:
		if mission == null or mission.cam == null:
			return
		var cam: Camera3D = mission.cam
		var rect := get_viewport_rect()
		var center := rect.size / 2.0
		# علامة التصويب
		draw_arc(center, 22, 0, TAU, 32, Color(1, 1, 1, 0.55), 2.0)
		for e in mission.all_enemies():
			var p: Vector3 = e.node.global_position + Vector3.UP * 4.0
			var is_fighter: bool = e in mission.fighters
			var col := Color(1, 0.3, 0.25) if is_fighter else Color(1, 0.65, 0.2)
			var locked: bool = e == mission.lock
			var behind := cam.is_position_behind(p)
			var s := cam.unproject_position(p)
			if behind:
				s = center - (s - center) * 10.0
			var inside := not behind and rect.grow(-30).has_point(s)
			if inside:
				var r := 16.0
				var pts := PackedVector2Array([s + Vector2(0, -r), s + Vector2(r, 0), s + Vector2(0, r), s + Vector2(-r, 0), s + Vector2(0, -r)])
				draw_polyline(pts, col, 3.0)
				if locked:
					var lc := Color(1, 0.2, 0.2) if mission.is_locked() else Color(1, 1, 1, 0.8)
					draw_rect(Rect2(s - Vector2(28, 28), Vector2(56, 56)), lc, false, 3.0)
				# شريط حياة صغير
				var frac: float = clampf(e.hp / e["max"], 0.0, 1.0)
				draw_rect(Rect2(s + Vector2(-20, 22), Vector2(40, 5)), Color(0, 0, 0, 0.5))
				draw_rect(Rect2(s + Vector2(-20, 22), Vector2(40 * frac, 5)), col)
			else:
				# سهم على طرف الشاشة باتجاه الهدف
				var dir := (s - center).normalized()
				var k := minf((center.x - 50) / maxf(absf(dir.x), 0.001), (center.y - 50) / maxf(absf(dir.y), 0.001))
				var edge := center + dir * k
				var a := edge + dir * 16
				var side := Vector2(-dir.y, dir.x) * 11
				draw_colored_polygon(PackedVector2Array([a, edge - dir * 6 + side, edge - dir * 6 - side]), col)
