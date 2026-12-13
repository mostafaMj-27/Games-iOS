extends Node
## يدير الشاشات: الرئيسية، خريطة المهمات، الحظيرة، والمهمة نفسها

const HUD := preload("res://scripts/hud.gd")
const MISSION := preload("res://scripts/mission.gd")

var showroom: Node3D # خلفية ثري دي للقوائم: الطيارة تلف ببطء
var show_plane: Node3D
var ui: CanvasLayer
var mission: Node3D
var hud: CanvasLayer
var mission_index := 0
var map_zone := 0
var hangar_index := 0


func _ready() -> void:
	_setup_input()
	show_home()
	_debug_shots()


## للتجربة من سطر الأوامر فقط: -- shot=<مسار> screen=home|map|hangar|mission=N wait=ثواني
func _debug_shots() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if not args.has("shot"):
		return
	var screen: String = args.get("screen", "home")
	if screen == "map":
		show_map(0)
	elif screen == "hangar":
		show_hangar()
	elif screen == "model": # لقطة قريبة للمجسم بدون واجهة
		show_home()
		ui.visible = false
		set_process(false)
		if args.has("plane"):
			_set_show_plane(Data.plane(args.plane))
		show_plane.rotation.y = deg_to_rad(float(args.get("rot", "35")))
		if args.has("enemy"): # لقطة لطيارة عدو (single/twin/bomber)
			for c in show_plane.get_children():
				c.queue_free()
			show_plane.add_child(Models.plane(args.enemy, Color(0.62, 0.6, 0.52) if args.enemy != "bomber" else Color(0.5, 0.5, 0.48), Color(0.8, 0.15, 0.1), true))
		if args.has("obj"): # لقطة لهدف أرضي بدل الطيارة
			for c in show_plane.get_children():
				c.queue_free()
			var built: Array = {"radar": Models.radar, "sam": Models.sam, "truck": Models.truck, "fortress": Models.fortress, "ship": Models.ship, "hangar": Models.hangar}[args.obj].call()
			show_plane.add_child(built[0])
			built[0].position.y = -float(args.get("oy", "3"))
		var c := get_viewport().get_camera_3d()
		c.position = Vector3(0, 40 + float(args.get("cy", "3")), float(args.get("dist", "13")))
		c.look_at(Vector3(0, 40, 0), Vector3.UP)
	elif screen.begins_with("mission"):
		if args.has("plane"):
			Game.plane_id = args.plane
		start_mission(int(args.get("m", "0")))
		mission.stick = Vector2(float(args.get("sx", "0")), float(args.get("sy", "0")))
		if args.has("fire"):
			Input.action_press("fire")
		if args.has("alt"):
			mission.player.position.y = float(args.alt)
		if args.has("cockpit"):
			mission.toggle_view()
		if args.has("missile"):
			get_tree().create_timer(float(args.missile)).timeout.connect(mission.fire_missile)
		if args.has("flare"):
			get_tree().create_timer(float(args.flare)).timeout.connect(mission.fire_flares)
		if args.has("sam"): # صاروخ معادي من ورا الطيارة
			get_tree().create_timer(float(args.sam)).timeout.connect(func():
				mission._enemy_rocket(mission.player.position + mission.player.global_transform.basis.z * float(args.get("samd", "500")) + Vector3(40, -40, 0)))
		if args.has("near"): # نقرّب الطيارة من أول هدف أرضي (للتجربة)
			var t: Dictionary = mission.targets[int(args.near)]
			mission.player.position = t.node.position + Vector3(float(args.get("nx", "45")), float(args.get("nh", "45")), float(args.get("nd", "140")))
			mission.yaw = 0.0
			mission.cam.position = mission.player.position + Vector3(0, 6, 20)
		if args.has("boom"): # انفجار قدام الطيارة للتجربة
			get_tree().create_timer(0.3).timeout.connect(func():
				Models.explosion(mission, mission.player.position - mission.player.global_transform.basis.z * 70.0 + Vector3(12, -6, 0), float(args.boom)))
		if args.has("god"):
			mission.hp = 99999.0
	await get_tree().create_timer(float(args.get("wait", "2"))).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args.shot)
	get_tree().quit()


func _setup_input() -> void:
	var keys := {
		"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN],
		"missile": [KEY_SPACE], "evade": [KEY_SHIFT], "fire": [KEY_J, KEY_CTRL, KEY_F], "view": [KEY_V, KEY_C], "flare": [KEY_X, KEY_R],
	}
	for a in keys:
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a)
		for k in keys[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)


func _process(delta: float) -> void:
	if show_plane:
		show_plane.rotation.y += delta * 0.4


# ---------------- الخلفية ----------------
func _ensure_showroom() -> void:
	if showroom:
		return
	showroom = Node3D.new()
	add_child(showroom)
	var built := World.build(Data.ZONES[0], [Vector3.ZERO], RandomNumberGenerator.new())
	showroom.add_child(built[0])
	var cam := Camera3D.new()
	cam.position = Vector3(0, 46, 30)
	cam.fov = 50
	showroom.add_child(cam)
	cam.look_at(Vector3(0, 40, 0), Vector3.UP)
	cam.current = true


func _set_show_plane(p: Dictionary) -> void:
	_ensure_showroom()
	var rot := 0.6
	if show_plane:
		rot = show_plane.rotation.y
		show_plane.queue_free()
	show_plane = Node3D.new()
	show_plane.position = Vector3(0, 40, 0)
	show_plane.rotation.y = rot
	showroom.add_child(show_plane)
	var model := Models.plane(p.shape, p.body, p.accent)
	model.rotation.z = 0.15
	show_plane.add_child(model)


func _clear_ui() -> void:
	if ui:
		ui.queue_free()
	ui = CanvasLayer.new()
	add_child(ui)


func _screen() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.theme = UI.theme()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.layout_direction = Control.LAYOUT_DIRECTION_RTL
	ui.add_child(c)
	return c


func _top_bar(parent: Control, title: String, back: Callable) -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 20
	bar.offset_right = -20
	bar.offset_top = 14
	bar.add_theme_constant_override("separation", 14)
	parent.add_child(bar)
	if back.is_valid():
		bar.add_child(UI.button("→ رجوع", back, Color(0, 0, 0, 0.5), 22))
	var t := UI.label(title, 34, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	t.add_theme_constant_override("outline_size", 6)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(t)
	bar.add_child(_chip("⭐ %d" % Game.total_stars()))
	bar.add_child(_chip("💰 %d" % Game.coins))


func _chip(text: String) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.5)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(UI.label(text, 24))
	return p


# ---------------- الرئيسية ----------------
func show_home() -> void:
	_end_mission()
	_set_show_plane(Game.current_plane())
	_clear_ui()
	var s := _screen()
	_top_bar(s, "", Callable())
	var title := UI.label("صقور السماء", 72, Color.WHITE)
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.1, 0.2, 0.8))
	title.add_theme_constant_override("outline_size", 14)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_left = -400
	title.offset_right = 400
	title.offset_top = 60
	s.add_child(title)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.anchor_left = 1.0
	col.anchor_right = 1.0
	col.anchor_top = 1.0
	col.anchor_bottom = 1.0
	col.offset_left = -400
	col.offset_right = -40
	col.offset_top = -300
	col.offset_bottom = -40
	s.add_child(col)
	var all_done := Game.reached >= Data.mission_count()
	var next := mini(Game.reached, Data.mission_count() - 1)
	var m := Data.mission(next)
	col.add_child(UI.button("طير! • %s" % ("أعد آخر مهمة" if all_done else "المهمة %d" % (next + 1)),
		func(): _brief(next), UI.GOLD, 32))
	col.add_child(UI.button("🗺 خريطة المهمات", func(): show_map(int(m.zone)), Color(0.15, 0.2, 0.3)))
	col.add_child(UI.button("🛩 الحظيرة والتطوير", show_hangar, Color(0.15, 0.2, 0.3)))
	if Game.mobile or Game.lite or Game.high:
		col.offset_top -= 80
		col.add_child(UI.button("🎨 الرسوميات: %s" % ("عالية" if Game.high else "عادية"), func():
			Game.toggle_quality()
			get_tree().reload_current_scene(), Color(0.2, 0.18, 0.3), 24))

	var info := UI.label("%s • %s" % [Data.ZONES[m.zone].name, m.title], 24, Color(1, 1, 1, 0.9))
	info.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	info.offset_left = 40
	info.offset_right = 600
	info.offset_top = -70
	info.offset_bottom = -30
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	info.add_theme_constant_override("outline_size", 6)
	s.add_child(info)


# ---------------- خريطة المهمات ----------------
func show_map(zone := -1) -> void:
	_end_mission()
	if zone >= 0:
		map_zone = zone
	_set_show_plane(Game.current_plane())
	_clear_ui()
	var s := _screen()
	_top_bar(s, "خريطة المهمات", show_home)

	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.07, 0.12, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.offset_top = 90
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(dim)

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 100
	v.offset_left = 40
	v.offset_right = -40
	v.offset_bottom = -20
	v.add_theme_constant_override("separation", 18)
	s.add_child(v)

	# تبويبات المناطق
	var tabs := GridContainer.new() # صفين: 4 مناطق بكل صف
	tabs.columns = 4
	tabs.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tabs.add_theme_constant_override("h_separation", 10)
	tabs.add_theme_constant_override("v_separation", 8)
	v.add_child(tabs)
	for z in Data.ZONES.size():
		var first := z * Data.MISSIONS_PER_ZONE
		var open := Game.is_unlocked(first)
		var name: String = Data.ZONES[z].name if open else "🔒 " + Data.ZONES[z].name
		var color := UI.GOLD if z == map_zone else Color(0.15, 0.2, 0.3)
		var b := UI.button(name, func(): show_map(z), color, 22)
		b.disabled = not open
		tabs.add_child(b)

	var got := 0
	for k in Data.MISSIONS_PER_ZONE:
		got += Game.stars_of(map_zone * Data.MISSIONS_PER_ZONE + k)
	v.add_child(UI.label("⭐ %d من %d" % [got, Data.MISSIONS_PER_ZONE * 3], 22, Color(1, 1, 1, 0.85)))

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(grid)
	for k in Data.MISSIONS_PER_ZONE:
		var i := map_zone * Data.MISSIONS_PER_ZONE + k
		var m := Data.mission(i)
		var open := Game.is_unlocked(i)
		var current := i == Game.reached
		var label := "%d\n%s" % [k + 1, m.title]
		if open and not current:
			label += "\n" + UI.stars_text(Game.stars_of(i))
		elif current:
			label += "\nطير ▶"
		else:
			label = "🔒\n%s" % m.title
		var color := UI.GOLD if current else (Color(0.92, 0.94, 0.97) if open else Color(0.2, 0.22, 0.28))
		var b := UI.button(label, func(): _brief(i), color, 22)
		b.custom_minimum_size = Vector2(250, 132)
		b.disabled = not open
		grid.add_child(b)


## نافذة تفاصيل المهمة قبل الطيران
func _brief(i: int) -> void:
	var m := Data.mission(i)
	var host := ui.get_child(0) as Control
	var reward := "المكافأة: %d عملة" % m.reward if i >= Game.reached else "نجومك: %s • كل نجمة زيادة بـ %d عملة" % [UI.stars_text(Game.stars_of(i)), Data.STAR_COINS]
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	row.add_child(UI.button("انطلق ✈", start_mission.bind(i), UI.GOLD, 30))
	row.add_child(UI.button("لاحقاً", _close_brief, Color(0.3, 0.33, 0.4)))
	_brief_dlg = UI.dialog(host, [
		UI.label("%s • المهمة %d" % [Data.ZONES[m.zone].name, m.step + 1], 22, Color(0.8, 0.85, 0.95)),
		UI.label(m.title, 38, UI.GOLD),
		UI.label(Data.briefing(m), 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true),
		UI.label(reward, 20, Color(1, 1, 1, 0.8)),
		UI.label("نصيحة: الرادار يوجّه صواريخ العدو، دمّره أول" if m.sams > 0 and (m.radars > 0 or m.boss) else "نصيحة: لما تقفل على الهدف اضغط صاروخ", 18, Color(0.7, 0.85, 1.0)),
		row,
	], 620)


var _brief_dlg: PanelContainer


func _close_brief() -> void:
	UI.close_dialog(_brief_dlg)


# ---------------- الحظيرة ----------------
func show_hangar() -> void:
	_end_mission()
	var p: Dictionary = Data.PLANES[hangar_index]
	_set_show_plane(p)
	_clear_ui()
	var s := _screen()
	_top_bar(s, "الحظيرة", show_home)

	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -520
	panel.offset_right = -24
	panel.offset_top = 96
	panel.offset_bottom = -20
	s.add_child(panel)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)

	var nav := HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_child(UI.button("▶", func(): _hangar_step(-1), Color(0.2, 0.25, 0.35), 24))
	var name := UI.label(p.name, 36, UI.GOLD)
	name.custom_minimum_size.x = 260
	nav.add_child(name)
	nav.add_child(UI.button("◀", func(): _hangar_step(1), Color(0.2, 0.25, 0.35), 24))
	v.add_child(nav)
	var about := UI.label(p.about, 18, Color(0.85, 0.88, 0.95), HORIZONTAL_ALIGNMENT_CENTER, true)
	v.add_child(about)
	var stt := Game.stats(p)
	v.add_child(UI.stat_bar("السرعة", stt.speed / 110.0))
	v.add_child(UI.stat_bar("الدرع", stt.hp / 260.0))
	v.add_child(UI.stat_bar("المناورة", stt.turn / 1.3))
	v.add_child(UI.stat_bar("الصواريخ", stt.missiles / 9.0))

	var owned: bool = p.id in Game.owned
	if p.id == Game.plane_id:
		v.add_child(UI.label("✔ هذي طيارتك", 24, Color(0.5, 1, 0.6)))
	elif owned:
		v.add_child(UI.button("اختارها", _select_plane.bind(p.id)))
	else:
		var b := UI.button("اشترها بـ %d عملة" % p.price, _buy_plane.bind(p.id))
		b.disabled = Game.coins < int(p.price)
		v.add_child(b)

	v.add_child(UI.label("تطوير (لكل الطيارات)", 22, Color.WHITE))
	for kind in ["speed", "armor", "missiles"]:
		var names := {"speed": "المحرك (+سرعة)", "armor": "الدرع (+تحمّل)", "missiles": "الحمولة (+صاروخ)"}
		var row := HBoxContainer.new()
		var lv: int = Game.upgrades[kind]
		var l := UI.label("%s  %s" % [names[kind], "■".repeat(lv) + "□".repeat(Game.MAX_UPGRADE - lv)], 19,
			Color(0.9, 0.92, 1), HORIZONTAL_ALIGNMENT_RIGHT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if lv < Game.MAX_UPGRADE:
			var b := UI.button("%d عملة" % Game.upgrade_cost(kind), _buy_upgrade.bind(kind), UI.GOLD, 20)
			b.disabled = Game.coins < Game.upgrade_cost(kind)
			row.add_child(b)
		v.add_child(row)


func _select_plane(id: String) -> void:
	Game.select_plane(id)
	show_hangar()


func _buy_plane(id: String) -> void:
	if Game.buy_plane(id):
		show_hangar()


func _buy_upgrade(kind: String) -> void:
	if Game.buy_upgrade(kind):
		show_hangar()


func _hangar_step(d: int) -> void:
	hangar_index = posmod(hangar_index + d, Data.PLANES.size())
	show_hangar()


# ---------------- المهمة ----------------
func start_mission(i: int) -> void:
	_end_mission()
	if showroom:
		showroom.queue_free()
		showroom = null
		show_plane = null
	if ui:
		ui.queue_free()
		ui = null
	mission_index = i
	mission = MISSION.new()
	mission.setup(i)
	add_child(mission)
	hud = HUD.new(mission)
	mission.hud = hud
	add_child(hud)
	mission.ended.connect(_on_mission_ended)
	hud.quit_to_map.connect(func(): show_map(int(Data.mission(mission_index).zone)))
	hud.retry.connect(func(): start_mission(mission_index))
	hud.next_mission.connect(func(): start_mission(mission_index + 1))


func _on_mission_ended(won: bool) -> void:
	if not won:
		hud.show_lost()
		return
	var stars: int = mission.earned_stars()
	var before := Game.stars_of(mission_index)
	var was_replay := mission_index < Game.reached
	var gain := Game.complete_mission(mission_index, stars)
	var has_next := mission_index + 1 < Data.mission_count() and Game.is_unlocked(mission_index + 1)
	hud.show_won(stars, before if was_replay else 0, gain, has_next)


func _end_mission() -> void:
	get_tree().paused = false
	if mission:
		mission.queue_free()
		mission = null
	if hud:
		hud.queue_free()
		hud = null
