extends Node
## القوائم: الرئيسية (خلفية ثلاثية الأبعاد)، الحملة، الإيجاز قبل المهمة، الإيقاف، السقوط، والتقرير بعد المهمة.
## وسائط للتجربة: m=رقم المهمة، step=خطوة، shot=مسار صورة، wait=ثواني، screen=home/campaign/brief/debrief،
## view=fp/tp، at=x,z,yaw,pitch، lite=1، touch=1، god=1

const ORD := Data.CH_ORD
const PER_PAGE := 5
var camp_page := -1 # صفحة الفصول المعروضة (5 فصول بالصفحة)

var ui: Control
var mission: Mission
var backdrop: Node3D
var args := {}
var _dialog: PanelContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("view"):
		Game.fps_view = args.view == "fp"
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.theme = UI.theme()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	if args.has("m"):
		var sp := Vector3.INF
		if args.has("spawn"): # spawn=x,z يبدأ اللاعب هناك مباشرة
			var v: PackedStringArray = args.spawn.split(",")
			sp = Vector3(float(v[0]), 0, float(v[1]))
		_play(int(args.m), int(args.get("step", "0")), sp)
	else:
		match args.get("screen", "home"):
			"campaign": _campaign()
			"brief": _brief(int(args.get("i", "0")))
			"debrief": _debrief(int(args.get("i", "0")), {"won": true, "stats": {"shots": 120, "hits": 52, "heads": 6, "kills": 14}, "time": 312.0})
			_: _home()
	if args.has("shot"):
		_shot()


func _shot() -> void:
	while args.has("m") and (mission == null or mission.player == null):
		await get_tree().process_frame
	if mission and args.has("crouch"):
		mission.player.crouch = true
	if mission and args.has("peek"):
		mission.player.peek_dir = int(args.peek)
	if mission and args.has("w"):
		mission.player._equip(int(args.w), true)
	if mission and args.has("reload"):
		mission.player.mag[mission.player.wname()] = 10
		mission.player.reload()
	if mission and args.has("cmd"):
		await get_tree().create_timer(0.8).timeout
		mission.player.issue_squad_order(str(args.cmd))
		if args.has("open_squad") and mission.hud:
			mission.hud.squad_menu_open = true
	await get_tree().create_timer(float(args.get("wait", "3"))).timeout
	if mission and args.has("aim"):
		mission.player.aiming = true
		await get_tree().create_timer(0.6).timeout
	if mission and args.has("mv"):
		var mv_s: PackedStringArray = str(args.mv).split(",")
		mission.player.cinematic_lock = false
		mission.player.touch = true
		mission.player.move_vec = Vector2(float(mv_s[0]), float(mv_s[1]))
		if args.has("fire"):
			mission.player.trigger = true
		await get_tree().create_timer(0.65).timeout
		var p_n := mission.player
		var sk_n := p_n.body_model.find_child("Skeleton3D", true, false) as Skeleton3D
		if sk_n and p_n.tp_gun:
			var hi := sk_n.find_bone("Hips")
			var gz := (-p_n.tp_gun.global_basis.z)
			var pf := (-p_n.global_basis.z)
			var gun_yaw_err := rad_to_deg(atan2(gz.x, gz.z) - atan2(pf.x, pf.z))
			print("POSE_CHECK gun_fwd=", gz.snapped(Vector3.ONE * 0.01), " player_fwd=", pf.snapped(Vector3.ONE * 0.01), " err_deg=", snappedf(wrapf(gun_yaw_err, -180.0, 180.0), 0.1), " hips_rot=", sk_n.get_bone_global_pose(hi).basis.get_euler().snapped(Vector3.ONE * 0.01))
	if args.has("at") and mission:
		var v: PackedStringArray = args.at.split(",")
		var p := mission.player
		p.global_position = Vector3(float(v[0]), mission.level.ground_y(float(v[0]), float(v[1])) + 0.1, float(v[1]))
		p.yaw = float(v[2]) if v.size() > 2 else p.yaw
		p.pitch = float(v[3]) if v.size() > 3 else 0.0
		await get_tree().create_timer(float(args.get("wait2", "0.6"))).timeout
	if mission:
		for e in mission.enemies():
			print("EN ", e.global_position.snapped(Vector3.ONE * 0.1), " ", e.state, " moving=", e.moving, " to=", e.move_to.snapped(Vector3.ONE), " vis=", e.visible_now, " v=", e.velocity.snapped(Vector3.ONE * 0.1))
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args.shot)
	print("SHOT ", args.shot, " fps=", Engine.get_frames_per_second())
	get_tree().quit()


func _clear() -> void:
	for c in ui.get_children():
		c.queue_free()
	_dialog = null


# ---------------- خلفية القوائم ----------------
func _backdrop() -> void:
	if backdrop:
		return
	backdrop = Node3D.new()
	add_child(backdrop)
	var lv := Level.new()
	backdrop.add_child(lv)
	lv.build({"title": "menu", "kind": "desert", "time": "dusk", "player": [0, 0],
		"map": [["sandbags", 0, -3, 7, 0], ["truck", -6, -9, 25], ["crates", 4, -7], ["barrels", 6, -3], ["tower", -12, -20], ["rocks", 20, -40], ["house", 14, -18, 8, 6, 3.2, 200]]}, false)
	var y := lv.ground_y(0, 0)
	var a := Models.soldier("chief")
	backdrop.add_child(a)
	a.position = Vector3(-0.8, y, -1.2)
	a.rotation.y = deg_to_rad(160)
	Models.attach_weapon(a, "rifle")
	var b := Models.soldier("ally")
	backdrop.add_child(b)
	b.position = Vector3(1.0, y, -1.8)
	b.rotation.y = deg_to_rad(200)
	Models.attach_weapon(b, "sniper")
	(b.find_child("Tree", true, false) as AnimationTree).set("parameters/loco/transition_request", "crouch")
	var cam := Camera3D.new()
	cam.fov = 50
	backdrop.add_child(cam)
	cam.position = Vector3(2.2, y + 1.5, 3.6)
	cam.look_at(Vector3(-0.2, y + 1.1, -1.5))
	cam.make_current()
	var tw := cam.create_tween().set_loops()
	tw.tween_property(cam, "position:x", -1.2, 14.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(cam, "position:x", 2.2, 14.0).set_trans(Tween.TRANS_SINE)


func _drop_backdrop() -> void:
	if backdrop:
		backdrop.queue_free()
		backdrop = null


# ---------------- الشاشات ----------------
func _home() -> void:
	_clear()
	_backdrop()
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.0)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(shade)
	var v := VBoxContainer.new()
	v.anchor_left = 1.0
	v.anchor_right = 1.0
	v.anchor_top = 0.0
	v.anchor_bottom = 1.0
	v.offset_left = -520
	v.offset_right = -60
	v.offset_top = 70
	v.add_theme_constant_override("separation", 12)
	ui.add_child(v)
	var t := UI.label("الكتيبة السابعة", 64, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	t.add_theme_constant_override("outline_size", 10)
	v.add_child(t)
	var sub := UI.label("حملة: ظل الذيب", 26, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	sub.add_theme_constant_override("outline_size", 6)
	v.add_child(sub)
	v.add_child(Control.new())
	var nxt := mini(Game.reached, Data.MISSIONS.size() - 1)
	var cont := UI.button(("ابدأ الحملة" if Game.reached == 0 else "تابع: " + Data.mission(nxt).title), func(): _brief(nxt), UI.GOLD, 30)
	v.add_child(cont)
	v.add_child(UI.button("المهمات", _campaign, UI.PANEL, 26))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var vb := UI.button("", func(): pass, UI.PANEL, 22)
	vb.text = "المنظور: " + ("أول" if Game.fps_view else "ثالث")
	vb.pressed.connect(func():
		Game.fps_view = not Game.fps_view
		Game.save_game()
		vb.text = "المنظور: " + ("أول" if Game.fps_view else "ثالث"))
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(vb)
	var qb := UI.button("الرسوميات: " + ("عالية" if Game.high else "عادية"), func():
		Game.high = not Game.high
		Game.apply_quality()
		Models._mats.clear()
		Game.save_game()
		get_tree().reload_current_scene(), UI.PANEL, 22)
	qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(qb)
	var sr := HBoxContainer.new()
	v.add_child(sr)
	var sl := HSlider.new()
	sl.min_value = 0.4
	sl.max_value = 2.0
	sl.step = 0.1
	sl.value = Game.sens
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.value_changed.connect(func(x):
		Game.sens = x
		Game.save_game())
	sr.add_child(sl)
	var sll := UI.label("الحساسية", 20, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	sll.custom_minimum_size.x = 110
	sr.add_child(sll)


func _campaign() -> void:
	_clear()
	_backdrop()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(dim)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 24
	v.offset_right = -24
	v.offset_top = 24
	v.offset_bottom = -18
	v.add_theme_constant_override("separation", 10)
	ui.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	top.add_child(UI.button("رجوع", _home, UI.PANEL, 20))
	if Game.reached < Data.MISSIONS.size() - 1:
		top.add_child(UI.button("فتح كل المراحل", func():
			Game.reached = Data.MISSIONS.size() - 1
			Game.save_game()
			_campaign(), Color(0.22, 0.42, 0.28), 18))
	var pages := ceili(Data.CHAPTERS.size() / float(PER_PAGE))
	if camp_page < 0: # افتح على صفحة آخر مرحلة وصلها اللاعب
		camp_page = clampi(int(Data.mission(Game.reached).chapter) / PER_PAGE, 0, pages - 1)
	if pages > 1:
		for pg in pages:
			var lo := pg * PER_PAGE
			var hi := mini(lo + PER_PAGE, Data.CHAPTERS.size())
			var pb := UI.button("الفصول %d-%d" % [lo + 1, hi], func():
				camp_page = pg
				_campaign(), UI.GOLD if pg == camp_page else UI.PANEL, 18)
			top.add_child(pb)
	var tl := UI.label("الحملة (%d مرحلة)" % Data.MISSIONS.size(), 34, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tl)
	v.add_child(top)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 10)
	cols.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(cols)
	for ch in range(camp_page * PER_PAGE, mini((camp_page + 1) * PER_PAGE, Data.CHAPTERS.size())):
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 8)
		cols.add_child(col)
		col.add_child(UI.label("الفصل " + ORD[ch], 16, Color(0.8, 0.82, 0.9), HORIZONTAL_ALIGNMENT_RIGHT))
		col.add_child(UI.label(Data.CHAPTERS[ch], 24, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT))
		var any := false
		for i in Data.MISSIONS.size():
			var m: Dictionary = Data.MISSIONS[i]
			if m.chapter != ch:
				continue
			any = true
			var open := i <= Game.reached
			var st: int = Game.stars[i] if i < Game.stars.size() else 0
			var tag := " • تسلل فردي" if m.get("solo", false) else (" • تسلل" if m.get("stealth", false) else (" • حرب" if m.get("war", false) else ""))
			var b := UI.button("%d. %s%s %s" % [i + 1, m.title, tag, UI.stars_text(st)] if open else "%d. %s (مقفلة)" % [i + 1, m.title], func(): _brief(i), UI.PANEL if open else Color(0.2, 0.2, 0.22), 16)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.clip_text = true
			b.disabled = not open
			col.add_child(b)
		if not any:
			col.add_child(UI.label("قريباً…", 20, Color(0.6, 0.62, 0.7), HORIZONTAL_ALIGNMENT_RIGHT))


func _brief(i: int) -> void:
	_clear()
	_backdrop()
	var m := Data.mission(i)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(dim)
	var v := VBoxContainer.new()
	v.anchor_left = 0.5
	v.anchor_right = 1.0
	v.anchor_bottom = 1.0
	v.offset_right = -60
	v.offset_top = 60
	v.offset_left = -80
	v.add_theme_constant_override("separation", 12)
	ui.add_child(v)
	v.add_child(UI.label("الفصل %s — %s" % [ORD[m.chapter], Data.CHAPTERS[m.chapter]], 20, Color(0.8, 0.82, 0.9), HORIZONTAL_ALIGNMENT_RIGHT))
	v.add_child(UI.label(m.title, 52, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT))
	var when: String = {"dawn": "الفجر", "day": "الظهر", "dusk": "المغرب", "night": "الليل", "storm": "العاصفة", "snow_day": "نهار ثلجي"}.get(m.time, m.time)
	var where: String = {"desert": "الصحراء", "canyon": "الوادي الأحمر", "mountain": "جبال الشمال", "port": "ميناء الاتحاد", "city": "العاصمة", "snow": "القمة الثلجية"}.get(m.kind, "")
	v.add_child(UI.label("%s — %s" % [where, when], 20, Color(0.85, 0.85, 0.85), HORIZONTAL_ALIGNMENT_RIGHT))
	v.add_child(UI.label(m.brief, 25, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true))
	var ws: Array = m.weapons.map(func(x): return Data.WEAPONS[x].name)
	v.add_child(UI.label("العتاد: " + "، ".join(ws) + "، 3 قنابل", 20, Color(0.8, 0.85, 0.75), HORIZONTAL_ALIGNMENT_RIGHT))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 12)
	row.add_child(UI.button("رجوع", _campaign, UI.PANEL, 24))
	row.add_child(UI.button("انطلق", func(): _play(i, 0), UI.GOLD, 30))
	v.add_child(row)
	var help := "التحكم: WASD حركة، الماوس نظر، يسار نار، يمين تصويب، R تعبئة، C انحناء، G قنبلة، Q تبديل، V المنظور، E تفاعل" if not Game.mobile else "يسار الشاشة: مشي — يمين: سحب للنظر — زر نار تقدر تسحب عليه للنظر بعد"
	v.add_child(UI.label(help, 16, Color(0.7, 0.72, 0.78), HORIZONTAL_ALIGNMENT_RIGHT, true))


func _play(i: int, from_step: int, at := Vector3.INF, at_yaw := 0.0) -> void:
	_clear()
	var l := UI.label("جاري التحميل…", 34, UI.GOLD)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.06)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(bg)
	ui.add_child(l)
	await get_tree().process_frame
	await get_tree().process_frame
	_drop_backdrop()
	if mission:
		mission.queue_free()
		await get_tree().process_frame
	get_tree().paused = false
	mission = Mission.new()
	mission.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(mission)
	var t0 := Time.get_ticks_msec()
	mission.start(i, from_step, at, at_yaw)
	print("LOAD ms=", Time.get_ticks_msec() - t0)
	mission.finished.connect(_on_finished)
	if args.has("auto"):
		mission.finished.connect(func(r): print("FINISHED won=", r.won, " t=", r.get("time")); get_tree().quit())
	mission.pause_requested.connect(_pause)
	_clear()


func _sens_row(lbl: String, val: float, mn: float, mx: float, cb: Callable) -> HBoxContainer:
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 10)
	var vl := UI.label("%d٪" % int(round(val * 100.0)), 18, UI.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	vl.custom_minimum_size.x = 58
	sr.add_child(vl)
	var sl := HSlider.new()
	sl.min_value = mn
	sl.max_value = mx
	sl.step = 0.05
	sl.value = val
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.value_changed.connect(func(x):
		vl.text = "%d٪" % int(round(x * 100.0))
		cb.call(x)
		Game.save_game())
	sr.add_child(sl)
	var tl := UI.label(lbl, 18, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	tl.custom_minimum_size.x = 135
	sr.add_child(tl)
	return sr


func _pause() -> void:
	if _dialog or mission == null or mission.over or (mission.hud and mission.hud.edit_mode):
		return
	get_tree().paused = true
	mission.hud.release_all()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_dialog = UI.dialog(ui, [
		UI.label("متوقف", 34, UI.GOLD),
		UI.label(mission.data.title + " — " + mission.step.get("obj", ""), 18, Color(0.85, 0.85, 0.9), HORIZONTAL_ALIGNMENT_CENTER, true),
		_sens_row("حساسية اللمس", Game.sens, 0.3, 2.5, func(x): Game.sens = x),
		_sens_row("حساسية التصويب", Game.ads_sens, 0.3, 2.0, func(x): Game.ads_sens = x),
		UI.button("كمّل", _resume, UI.GOLD, 24),
		UI.button("تخصيص أماكن الأزرار", _open_hud_editor, UI.PANEL, 22),
		UI.button("من آخر نقطة", func(): _retry(true), UI.PANEL, 22),
		UI.button("أعد المهمة", func(): _retry(false), UI.PANEL, 22),
		UI.button("القائمة", _quit_mission, UI.PANEL, 22),
	], 520)


func _open_hud_editor() -> void:
	if _dialog:
		UI.close_dialog(_dialog)
		_dialog = null
	if mission and mission.hud:
		mission.hud.open_layout_editor(_resume)


func _resume() -> void:
	if _dialog:
		UI.close_dialog(_dialog)
		_dialog = null
	get_tree().paused = false
	if not Game.mobile and not "touch=1" in OS.get_cmdline_user_args():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _retry(from_cp: bool) -> void:
	var cp: Dictionary = mission.checkpoint
	var i := mission.index
	if from_cp and cp.step > 0:
		_play(i, cp.step, cp.pos, cp.yaw)
	else:
		_play(i, 0)


func _quit_mission() -> void:
	get_tree().paused = false
	if mission:
		mission.queue_free()
		mission = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_home()


func _on_finished(r: Dictionary) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not r.won:
		mission.hud.release_all()
		_dialog = UI.dialog(ui, [
			UI.label("سقطت في الميدان", 36, Color(1, 0.45, 0.4)),
			UI.label("«قوم يا نمر… الكتيبة تحتاجك.»", 22, Color(0.9, 0.9, 0.9)),
			UI.button("من آخر نقطة", func(): _retry(true), UI.GOLD, 26),
			UI.button("أعد المهمة", func(): _retry(false), UI.PANEL, 24),
			UI.button("القائمة", _quit_mission, UI.PANEL, 24),
		], 460)
		return
	var i := mission.index
	mission.queue_free()
	mission = null
	_debrief(i, r)


func _debrief(i: int, r: Dictionary) -> void:
	_clear()
	_backdrop()
	var s: Dictionary = r.stats
	var acc := float(s.hits) / maxf(1.0, s.shots)
	var stars := 1 + (1 if acc >= 0.3 else 0) + (1 if s.heads >= 3 else 0)
	if not (args.has("auto") or args.has("god")): # تجارب الاختبار ما تلمس حفظ اللاعب
		Game.complete(i, stars)
	var m := Data.mission(i)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(dim)
	var v := VBoxContainer.new()
	v.anchor_left = 0.42
	v.anchor_right = 1.0
	v.anchor_bottom = 1.0
	v.offset_right = -60
	v.offset_top = 50
	v.add_theme_constant_override("separation", 12)
	ui.add_child(v)
	v.add_child(UI.label("أُنجزت المهمة", 22, Color(0.6, 0.95, 0.6), HORIZONTAL_ALIGNMENT_RIGHT))
	v.add_child(UI.label(m.title, 46, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT))
	v.add_child(UI.label(UI.stars_text(stars), 40, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT))
	v.add_child(UI.label(m.after, 24, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true))
	var t: float = r.time
	v.add_child(UI.label("الوقت %d:%02d   —   قتلى %d   —   دقة %d٪   —   طلقات راس %d" % [int(t) / 60, int(t) % 60, s.kills, int(acc * 100), s.heads], 20, Color(0.85, 0.87, 0.92), HORIZONTAL_ALIGNMENT_RIGHT))
	v.add_child(UI.label("النجوم: إنجاز المهمة + دقة 30٪ + 3 طلقات راس", 16, Color(0.65, 0.67, 0.72), HORIZONTAL_ALIGNMENT_RIGHT))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 12)
	row.add_child(UI.button("القائمة", _home, UI.PANEL, 24))
	if i + 1 < Data.MISSIONS.size():
		row.add_child(UI.button("المهمة التالية", func(): _brief(i + 1), UI.GOLD, 28))
	else:
		v.add_child(UI.label("أتممت حملة «الكتيبة السابعة: ظل الذيب» بالكامل!", 24, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT))
	v.add_child(row)
