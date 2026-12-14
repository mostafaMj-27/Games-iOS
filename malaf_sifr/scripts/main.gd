extends Node3D

var sfx: SpySfx
var level: SpyLevel
var player: SpyPlayer
var hud: SpyHud

var playing: bool = false
var paused: bool = false
var mission_id: int = 1
var mission_cfg: Dictionary = {}

# حالة التقدم داخل المهمة
var main_obj_done: bool = false
var has_rfid_card: bool = false
var rfid_progress: float = 0.0
var hack_progress: float = 0.0
var hacking_active: bool = false
var alerts_count: int = 0
var takedowns_count: int = 0
var kills_count: int = 0
var elapsed_time: float = 0.0

var _radio_queue: Array = []
var _radio_delay: float = 0.0
var _banner_text: String = ""
var _banner_color: Color = Color.WHITE
var _banner_timer: float = 0.0

func _ready() -> void:
	sfx = SpySfx.new()
	add_child(sfx)

	level = SpyLevel.new()
	add_child(level)

	player = SpyPlayer.new()
	add_child(player)
	player.visible = false
	player.set_physics_process(false)

	hud = SpyHud.new()
	add_child(hud)

	# ربط إشارات اللاعب
	player.noise_emitted.connect(_on_player_noise)
	player.shot_fired.connect(_on_player_shot)
	player.jammer_pulse.connect(_on_jammer_pulse)
	player.player_died.connect(_on_player_died)

	# ربط إشارات الواجهة
	hud.start_mission_requested.connect(_start_mission)
	hud.resume_requested.connect(_toggle_pause)
	hud.restart_requested.connect(func() -> void: _start_mission(mission_id))
	hud.back_to_menu_requested.connect(_return_to_menu)
	hud.action_pressed.connect(_on_hud_action)
	hud.ending_chosen.connect(_on_ending_chosen)

	# خلفية ليلية حية أثناء القائمة الرئيسية
	level.build_mission(1, sfx)
	sfx.start_rain(true)

func _exit_tree() -> void:
	SpyModels.clear_cache()

func _start_mission(mid: int) -> void:
	mission_id = mid
	mission_cfg = MissionData.get_mission(mid)
	Game.current_mission = mid

	main_obj_done = false
	has_rfid_card = not bool(mission_cfg.get("has_rfid", false))
	rfid_progress = 0.0
	hack_progress = 0.0
	hacking_active = false
	alerts_count = 0
	takedowns_count = 0
	kills_count = 0
	elapsed_time = 0.0
	_radio_queue.clear()
	_radio_delay = 0.6

	level.build_mission(mid, sfx)
	for g in level.guards:
		g.guard_alerted.connect(_on_guard_alerted)
		g.guard_shot_player.connect(_on_guard_shot_player)
		g.body_discovered.connect(_on_body_discovered)
	for cam in level.cameras:
		cam.camera_spotted_player.connect(_on_camera_spotted)

	player.visible = true
	player.set_physics_process(true)
	player.setup_mission(level.player_start, level.player_yaw, bool(mission_cfg["no_kill"]), sfx)
	if player.rain_fx:
		player.rain_fx.visible = not level.is_indoor
	sfx.start_rain(not level.is_indoor)

	for msg in mission_cfg.get("intro_radio", []):
		_radio_queue.append(msg)

	playing = true
	paused = false
	get_tree().paused = false
	hud.show_play()
	sfx.start_rain(true)
	_set_banner("بدأت العملية — " + str(mission_cfg["title"]), Game.COL_CYAN, 3.5)

func _return_to_menu() -> void:
	playing = false
	paused = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.visible = false
	player.set_physics_process(false)
	sfx.set_tension(0.0)
	hud.show_menu()

func _toggle_pause() -> void:
	if not playing:
		return
	paused = not paused
	hud.show_pause(paused)
	if paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		sfx.set_tension(0.0)

func _set_banner(txt: String, col: Color, dur: float = 2.8) -> void:
	_banner_text = txt
	_banner_color = col
	_banner_timer = dur

func _unhandled_input(event: InputEvent) -> void:
	if not playing:
		return

	hud.handle_touch_input(event, player)

	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				_toggle_pause()
			KEY_C:
				player.toggle_crouch()
			KEY_Q:
				player.toggle_aim()
			KEY_R:
				player.try_reload()
			KEY_G:
				player.try_throw_coin()
				_set_banner("تم رمي عملة معدنية لتشتيت الحارس", Game.COL_AMBER, 2.0)
			KEY_X:
				_on_hud_action("jammer")
			KEY_H:
				player.try_heal()
			KEY_E:
				_try_context_primary()
			KEY_F:
				_try_toggle_drag()

	if paused:
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			player.toggle_aim()
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				player.try_fire()
			else:
				# قفل الماوس للتصويب على الكمبيوتر فقط (اللمس على الجوال لا يتأثر)
				if not DisplayServer.is_touchscreen_available():
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.add_look_delta(event.relative.x, event.relative.y)

func _on_hud_action(action_name: String) -> void:
	if not playing:
		return
	match action_name:
		"pause":
			_toggle_pause()
		"aim":
			player.toggle_aim()
		"fire":
			player.try_fire()
		"crouch":
			player.toggle_crouch()
		"jammer":
			if player.jammer_cooldown <= 0.0:
				player.try_jammer()
			else:
				_set_banner("جهاز التشويش يعيد الشحن...", Game.COL_CYAN, 1.5)
		"coin":
			player.try_throw_coin()
			_set_banner("تم رمي عملة لتشتيت الحراس", Game.COL_AMBER, 1.8)
		"heal":
			player.try_heal()
		"takedown":
			_perform_silent_takedown()
		"interact":
			_perform_interact()
		"disguise":
			_perform_disguise()
		"drag":
			_try_toggle_drag()

func _process(delta: float) -> void:
	if not playing or paused:
		return

	elapsed_time += delta
	player.touch_move = hud.joy_vec
	player.light_exposure = level.compute_light_exposure(player.global_position, player.is_crouching)

	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_banner_text = ""

	# تشغيل طابور رسائل الراديو بالتسلسل
	if _radio_queue.size() > 0:
		_radio_delay -= delta
		if _radio_delay <= 0.0:
			var msg: Dictionary = _radio_queue.pop_front()
			sfx.play("radio", -5.0)
			hud.show_radio(msg["speaker"], msg["role"], msg["color"], msg["text"], 5.8)
			_radio_delay = 6.2

	# تحديث الحراس والكاميرات + حساب التوتر
	var max_tension := 0.0
	for g in level.guards:
		g.tick_ai(delta, player, level.guards, level.light_sources)
		if g.is_active():
			max_tension = maxf(max_tension, g.suspicion)
	for cam in level.cameras:
		cam.tick_camera(delta, player)
		max_tension = maxf(max_tension, cam.alert_level)
	sfx.set_tension(max_tension)

	# منطق نسخ بطاقة RFID تلقائياً عند الاقتراب من ضابط المناوبة (المهمة 2)
	_tick_rfid_cloner(delta)

	# منطق الاختراق / استلام الحقيبة
	_tick_hacking(delta)

	# فحص الوصول لنقطة الإخلاء بعد إتمام الهدف الرئيسي
	if main_obj_done and player.global_position.distance_to(level.extract_pos) < 2.6:
		_finish_mission(true)
		return

	# تحديث الزر السياقي والهدف والرادار
	_update_context_prompt()
	var target_info := _get_current_objective_and_target()
	var dist_m := int(round(player.global_position.distance_to(target_info["pos"])))
	var obj_str := "%s (%dم)" % [target_info["text"], dist_m]

	hud.radar_player_pos = player.global_position
	hud.radar_player_yaw = player.yaw
	hud.radar_guards = level.guards
	hud.radar_cameras = level.cameras
	hud.radar_target_pos = target_info["pos"]
	hud.radar_has_target = true

	hud.update_hud(delta, player, obj_str, _banner_text, _banner_color)

func _tick_rfid_cloner(delta: float) -> void:
	if has_rfid_card:
		return
	var officer: SpyGuard = null
	for g in level.guards:
		if g.has_rfid_card and not g.rfid_cloned:
			officer = g
			break
	if officer == null:
		has_rfid_card = true
		return

	var d := player.global_position.distance_to(officer.global_position)
	if d < 3.9:
		rfid_progress = minf(1.0, rfid_progress + delta * 0.40)
		hud.set_progress(true, "جاري نسخ بطاقة الضابط عبر RFID…", rfid_progress)
		if int(rfid_progress * 10) != int((rfid_progress - delta * 0.40) * 10):
			sfx.play("rfid", -6.0, 0.9 + rfid_progress * 0.4)
		if rfid_progress >= 1.0:
			officer.rfid_cloned = true
			has_rfid_card = true
			hud.set_progress(false)
			sfx.play("radio", -3.0, 1.25)
			_set_banner("تم نسخ بطاقة الدخول RFID بنجاح! توجّه لغرفة المراقبة", Game.COL_GREEN, 4.0)
	else:
		if rfid_progress > 0.0:
			rfid_progress = maxf(0.0, rfid_progress - delta * 0.25)
			hud.set_progress(rfid_progress > 0.02, "اقترب أكثر لإكمال نسخ RFID…", rfid_progress)

func _tick_hacking(delta: float) -> void:
	if not hacking_active:
		return
	var item := _find_nearby_interactable(3.2)
	if item.is_empty():
		hacking_active = false
		hack_progress = 0.0
		hud.set_progress(false)
		return
	hack_progress = minf(1.0, hack_progress + delta * 0.36)
	hud.set_progress(true, str(item["label"]) + "…", hack_progress)
	if hack_progress >= 1.0:
		hacking_active = false
		hack_progress = 0.0
		hud.set_progress(false)
		item["done"] = true
		if is_instance_valid(item["node"]):
			item["node"].visible = false
		main_obj_done = true
		level.extract_marker.visible = true
		sfx.play("radio", -3.0, 1.3)
		_set_banner("تم إتمام الهدف! انسحب الآن إلى نقطة الإخلاء الخضراء", Game.COL_GREEN, 4.5)
		for msg in mission_cfg.get("mid_radio", []):
			_radio_queue.append(msg)
		_radio_delay = 0.4

func _find_takedown_target() -> SpyGuard:
	var best: SpyGuard = null
	var best_d := 2.35
	for g in level.guards:
		if not g.is_active():
			continue
		var d := player.global_position.distance_to(g.global_position)
		if d < best_d:
			best_d = d
			best = g
	return best

func _find_drag_target() -> SpyGuard:
	var best: SpyGuard = null
	var best_d := 2.2
	for g in level.guards:
		if not g.is_incapacitated():
			continue
		var d := player.global_position.distance_to(g.global_position)
		if d < best_d:
			best_d = d
			best = g
	return best

func _find_nearby_interactable(max_dist: float) -> Dictionary:
	for item in level.interactables:
		if item["done"]:
			continue
		if player.global_position.distance_to(item["pos"]) < max_dist:
			return item
	return {}

func _find_nearby_disguise(max_dist: float) -> Dictionary:
	for sp in level.disguise_spots:
		if sp["used"]:
			continue
		if player.global_position.distance_to(sp["pos"]) < max_dist:
			return sp
	return {}

func _update_context_prompt() -> void:
	if player.dragged_guard != null:
		hud.set_context_prompt(true, "إنزال الجثة في الظل [F]", "drag")
		return
	var td := _find_takedown_target()
	if td != null:
		hud.set_context_prompt(true, "إخضاع صامت [E]", "takedown")
		return
	var dsp := _find_nearby_disguise(2.6)
	if not dsp.is_empty():
		hud.set_context_prompt(true, str(dsp["label"]) + " [E]", "disguise")
		return
	var item := _find_nearby_interactable(2.8)
	if not item.is_empty():
		if item["requires_rfid"] and not has_rfid_card:
			hud.set_context_prompt(true, "مغلق — تحتاج نسخ بطاقة الضابط RFID أولاً", "")
		else:
			hud.set_context_prompt(true, str(item["label"]) + " [E]", "interact")
		return
	var dg := _find_drag_target()
	if dg != null:
		hud.set_context_prompt(true, "حمل الجثة على الظهر [F]", "drag")
		return
	hud.set_context_prompt(false)

func _try_context_primary() -> void:
	if _find_takedown_target() != null:
		_perform_silent_takedown()
	elif not _find_nearby_disguise(2.6).is_empty():
		_perform_disguise()
	else:
		_perform_interact()

func _perform_disguise() -> void:
	var dsp := _find_nearby_disguise(2.6)
	if dsp.is_empty():
		return
	dsp["used"] = true
	if is_instance_valid(dsp["node"]):
		dsp["node"].visible = false
	player.apply_disguise("متخفّي", dsp["tint"])
	sfx.play("reload", -6.0, 0.9)
	_set_banner("🎭 تم ارتداء الزي! الحراس العاديون لن يشكّوا بك (تجنّب الضباط واخفِ السلاح)", Game.COL_CYAN, 4.2)

func _perform_silent_takedown() -> void:
	var g := _find_takedown_target()
	if g == null:
		return
	g.knock_out(false)
	takedowns_count += 1
	sfx.play("takedown", -3.0)
	if g.has_rfid_card and not g.rfid_cloned:
		g.rfid_cloned = true
		has_rfid_card = true
		_set_banner("تم إخضاع الضابط بصمت وأخذ بطاقة الدخول RFID!", Game.COL_GREEN, 3.5)
	else:
		_set_banner("إخضاع صامت — اسحبه للظل [F] حتى لا تكتشفه الدورية", Game.COL_CYAN, 3.0)

func _perform_interact() -> void:
	var item := _find_nearby_interactable(2.8)
	if item.is_empty():
		return
	if item["requires_rfid"] and not has_rfid_card:
		_set_banner("تحتاج نسخ بطاقة ضابط المناوبة (الشارة الصفراء) أولاً!", Game.COL_AMBER, 3.0)
		return
	hacking_active = true
	hack_progress = 0.0
	sfx.play("rfid", -5.0)

func _try_toggle_drag() -> void:
	if player.dragged_guard != null:
		var g := player.dragged_guard
		player.set_carry_guard(null)
		sfx.play("takedown", -10.0, 0.8)
		var exp_val := level.compute_light_exposure(g.global_position, false)
		if exp_val < 0.42:
			_set_banner("✓ تم إنزال وإخفاء الجثة في الظل", Game.COL_GREEN, 2.6)
		else:
			_set_banner("⚠️ الجثة في منطقة مضاءة — احملها للظل خلف الحاوية", Game.COL_AMBER, 3.0)
		return
	var dg := _find_drag_target()
	if dg != null:
		player.set_carry_guard(dg)
		sfx.play("takedown", -9.0, 0.72)
		_set_banner("تحمل الجثة على كتفك — انقلها للظل بعيداً عن الدوريات", Game.COL_CYAN, 2.8)

func _get_current_objective_and_target() -> Dictionary:
	if main_obj_done:
		return {"text": "الانسحاب إلى نقطة الإخلاء الخضراء", "pos": level.extract_pos}
	if bool(mission_cfg.get("has_rfid", false)) and not has_rfid_card:
		for g in level.guards:
			if g.has_rfid_card and not g.rfid_cloned:
				return {"text": "اقترب من الضابط (الشارة الصفراء) لنسخ RFID", "pos": g.global_position}
	for item in level.interactables:
		if not item["done"]:
			return {"text": str(item["label"]), "pos": item["pos"]}
	return {"text": "تقدّم نحو الهدف", "pos": level.extract_pos}

func _on_player_noise(pos: Vector3, radius: float, kind: String) -> void:
	for g in level.guards:
		g.hear_noise(pos, radius, kind)

func _on_player_shot(origin: Vector3, dir: Vector3, non_lethal: bool) -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 75.0, 1 | 4)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var collider = hit["collider"]
	if collider is SpyGuard:
		var g: SpyGuard = collider
		var hit_y: float = hit["position"].y - g.global_position.y
		var dmg := 120.0 if hit_y > 1.38 else 55.0
		var died := g.take_hit(dmg, not non_lethal, player.global_position)
		if non_lethal:
			takedowns_count += 1
			_set_banner("إصابة مخدّرة صامتة!", Game.COL_GREEN, 2.0)
		elif died:
			kills_count += 1
			_set_banner("تم تحييد الهدف بكاتم الصوت", Game.COL_CYAN, 2.0)

func _on_jammer_pulse(pos: Vector3, radius: float) -> void:
	var count := 0
	for cam in level.cameras:
		if cam.global_position.distance_to(pos) <= radius:
			cam.jam(15.0)
			count += 1
	if count > 0:
		_set_banner("تم تشويش %d كاميرا لمدة 15 ثانية!" % count, Game.COL_CYAN, 3.0)
	else:
		_set_banner("نبضة تشويش — لا توجد كاميرا ضمن المدى", Game.COL_AMBER, 2.2)

func _on_guard_alerted(guard: SpyGuard, target_pos: Vector3) -> void:
	alerts_count += 1
	_set_banner("⚠️ تم كشفك! خذ ساتراً أو ابتعد عن خط الرؤية", Game.COL_RED, 3.5)
	for other in level.guards:
		if other != guard and other.is_active() and other.global_position.distance_to(guard.global_position) < 16.0:
			other.hear_noise(target_pos, 25.0, "shot")

func _on_guard_shot_player(damage: float) -> void:
	player.take_damage(damage)

func _on_body_discovered(_guard: SpyGuard, _pos: Vector3) -> void:
	_set_banner("⚠️ اكتشف حارس زميله المغمى عليه وبدأ بالتفتيش!", Game.COL_AMBER, 3.5)

func _on_camera_spotted(_cam: SpyCamera, player_pos: Vector3) -> void:
	alerts_count += 1
	sfx.play("alert", -3.0)
	_set_banner("🚨 رصدتك كاميرا المراقبة! الحراس في طريقهم", Game.COL_RED, 3.5)
	for g in level.guards:
		if g.is_active() and g.global_position.distance_to(player_pos) < 22.0:
			g.alert_to_position(player_pos)

func _on_player_died() -> void:
	_finish_mission(false)

func _finish_mission(success: bool) -> void:
	playing = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	sfx.set_tension(0.0)
	var rank := "مكشوف"
	if success:
		if alerts_count == 0:
			rank = "شبح"
		elif alerts_count <= 2:
			rank = "محترف"
		Game.record_mission_complete(mission_id, rank)
		# في المهمة 12 (النهاية) نظهر شاشة القرار الحاسم للنهايتين!
		if bool(mission_cfg.get("is_finale", false)):
			hud.show_finale_choice()
			return
	var mins := int(elapsed_time) / 60
	var secs := int(elapsed_time) % 60
	var stats := "الوقت: %02d:%02d  |  التنبيهات: %d  |  إخضاع صامت: %d  |  قتل: %d" % [mins, secs, alerts_count, takedowns_count, kills_count]
	var story := str(mission_cfg.get("outro_scene", "")) if success else "استخدم الظلال، الانحناء، العملة المعدنية للتشتيت، وجهاز تشويش الكاميرات لتنفيذ العملية بصمت."
	hud.show_mission_end(success, mission_id, rank, stats, story)

func _on_ending_chosen(ending_key: String) -> void:
	Game.story_choices["ending"] = ending_key
	Game.save_game()
	var rank := "شبح" if alerts_count == 0 else ("محترف" if alerts_count <= 2 else "مكشوف")
	var mins := int(elapsed_time) / 60
	var secs := int(elapsed_time) % 60
	var stats := "اكتملت حملة «الملف الصفر»! | الوقت: %02d:%02d | التنبيهات: %d" % [mins, secs, alerts_count]
	var story: String = str(mission_cfg.get("ending_return" if ending_key == "return" else "ending_ghost", ""))
	hud.show_mission_end(true, mission_id, rank, stats, story)
