class_name Mission
extends Node3D
## مرحلة واحدة: يبني الساحة، يحط اللاعب والحلفاء، ويمشي على خطوات القصة (أهداف + راديو).
## فيه نقاط حفظ: كل خطوة تبدأ = نقطة رجوع لو متّ.

signal finished(result: Dictionary)
signal pause_requested

var index := 0
var data: Dictionary
var level: Level
var player: Player
var hud: Hud
var soldiers: Array = []
var allies: Array = []
var groups := {}
var step_i := -1
var step: Dictionary = {}
var step_t := 0.0
var interact_p := 0.0
var checkpoint := {"step": 0, "pos": Vector3.INF, "yaw": 0.0}
var time := 0.0
var over := false
var pickups: Array = []
var _tracers: Array = []
var _tracer_i := 0
var _flash_light: OmniLight3D
var _flash_t := 0.0
var _props: Array = []
var _fx: Node3D
var _c4: Node3D
var _c4_led: MeshInstance3D
var _boom_t := -1.0
var _boom_p := Vector3.ZERO
static var _soft_tex: GradientTexture2D
var auto := "auto=1" in OS.get_cmdline_user_args()
var _cinema_cam: Camera3D
var _cinema_tw: Tween
var _war_t := 4.5
var squad_order := "follow"
var squad_beacon: Node3D = null
var _beacon_ring: MeshInstance3D = null
var _beacon_t := 0.0
var _shell_mesh: CylinderMesh
var _shell_mat: StandardMaterial3D
var dead_bodies: Array = [] # [pos, time] لاكتشاف الجثث من قِبل الدوريات
var _alert_radio_cd := 0.0
var _enemy_nade_cd := 9.0


func start(i: int, from_step := 0, at := Vector3.INF, at_yaw := 0.0) -> void:
	index = i
	data = Data.mission(i)
	seed(hash(data.title))
	level = Level.new()
	add_child(level)
	level.build(data)
	randomize()
	_fx = Node3D.new()
	add_child(_fx)
	# اللاعب
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.setup(self, data.weapons)
	player.suppressed = bool(data.get("stealth", false))
	var p := Vector3(data.player[0], 0, data.player[1]) if at == Vector3.INF else at
	var gy := level.ground_y(p.x, p.z)
	# عند العودة لنقطة حفظ (مثلاً فوق برج أو سطح)، نحافظ على الارتفاع الآمن بدل تنزيل اللاعب داخل هيكل المبنى!
	var spawn_y := gy + 0.28 if at == Vector3.INF else maxf(gy + 0.28, p.y + 0.18)
	player.global_position = Vector3(p.x, spawn_y, p.z)
	player.velocity = Vector3.ZERO
	player.reset_spawn_guard()
	player.yaw = float(data.get("player_yaw", 0.0)) if at == Vector3.INF else at_yaw
	player.died.connect(_on_player_died)
	if "god=1" in OS.get_cmdline_user_args():
		player.god = true
	player.cam.make_current()
	hud = Hud.new()
	add_child(hud)
	hud.setup(player, self)
	hud.pause_pressed.connect(func(): pause_requested.emit())
	# الحلفاء بأسمائهم التكتيكية الحقيقية (قابلين للأوامر والانتشار!)
	var extra_names := ["راشد", "خالد", "طارق"]
	var extra_i := 0
	for a in data.allies:
		var s := Soldier.new()
		add_child(s)
		s.setup(self, "ally", "follow", "chief" if a[0] == "sultan" else "ally")
		match str(a[0]):
			"sultan": s.callsign = "النقيب سلطان"
			"saif": s.callsign = "العريف سيف"
			_:
				s.callsign = extra_names[extra_i % extra_names.size()]
				extra_i += 1
		var ap := Vector3(a[1], 0, a[2]) if at == Vector3.INF else Vector3(p.x + 2.2, 0, p.z + 2.2)
		s.start(Vector3(ap.x, level.ground_y(ap.x, ap.z) + 0.25, ap.z), 0.0)
		allies.append(s)
	# ضوء الفوهة (مرة وحدة، نحركه) — بس في الجودة العالية
	if not Game.lite:
		_flash_light = OmniLight3D.new()
		_flash_light.light_color = Color(1.0, 0.7, 0.35)
		_flash_light.omni_range = 7.0
		_flash_light.light_energy = 0.0
		add_child(_flash_light)
	# نقطة البداية: نسترجع المجموعات اللي لازم تكون موجودة
	if from_step > 0:
		var later := {}
		for j in range(from_step, data.steps.size()):
			if data.steps[j].has("group"):
				later[data.steps[j].group] = true
			for g in data.steps[j].get("groups", []):
				later[g] = true
		for j in from_step:
			for g in data.steps[j].get("spawn", []):
				if later.has(g) or j == from_step - 1:
					_spawn_group(g)
	_begin_step(from_step, false)
	var skip_cine := auto or from_step > 0 or ("shot=" in " ".join(OS.get_cmdline_user_args()) and not "cine=1" in OS.get_cmdline_user_args())
	if not skip_cine:
		_play_intro_cinema()
	if not Game.mobile and not "touch=1" in OS.get_cmdline_user_args() and not "shot=" in " ".join(OS.get_cmdline_user_args()):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## مشهد افتتاحي سينمائي على أسلوب Call of Duty / PlayStation (كاميرا تحلّق فوق ساحة المعركة + أشرطة سوداء + بيانات المهمة)
func _play_intro_cinema() -> void:
	player.cinematic_lock = true
	_cinema_cam = Camera3D.new()
	_cinema_cam.fov = 56.0
	_cinema_cam.far = 900.0
	add_child(_cinema_cam)
	var p_pos := player.global_position
	var p_fwd := Vector3(-sin(deg_to_rad(player.yaw)), 0.0, -cos(deg_to_rad(player.yaw)))
	var look_pt := p_pos + p_fwd * 32.0 + Vector3(0.0, 3.5, 0.0)
	var start_pos := p_pos + p_fwd * 24.0 + Vector3(-34.0, 22.0, 0.0)
	var mid_pos := p_pos - p_fwd * 10.0 + Vector3(16.0, 11.0, 0.0)
	var end_pos := p_pos - p_fwd * 2.8 + Vector3(0.5, 2.0, 0.0)
	_cinema_cam.global_position = start_pos
	_cinema_cam.look_at(look_pt)
	_cinema_cam.make_current()
	var ords: Array = Data.CH_ORD
	var ch_idx: int = clampi(int(data.get("chapter", 0)), 0, ords.size() - 1)
	var ch_txt := "الفصل %s  —  %s" % [ords[ch_idx], Data.CHAPTERS[ch_idx]]
	var mode_tag := "تسلل فردي صامت" if data.get("solo", false) else ("مهمة تسلل صامت" if data.get("stealth", false) else ("حرب شاملة" if data.get("war", false) else ("عملية بحرية" if data.get("kind", "") == "port" else "عملية قتالية")))
	var clock_str: String = str(data.get("clock", "05:40"))
	var where_map := {"desert": "حدود الاتحاد", "canyon": "الوادي الأحمر", "mountain": "جبال الشمال", "port": "ميناء الاتحاد", "city": "العاصمة", "snow": "القمة الثلجية"}
	var meta_txt := "%s  •  %s  •  %s" % [clock_str, where_map.get(data.get("kind", ""), ""), mode_tag]
	hud.start_cinema(ch_txt, data.title, meta_txt, _end_intro_cinema)
	_cinema_tw = create_tween()
	_cinema_tw.tween_method(func(t: float):
		if _cinema_cam and is_instance_valid(_cinema_cam):
			var a := start_pos.lerp(mid_pos, t)
			var b := mid_pos.lerp(end_pos, t)
			_cinema_cam.global_position = a.lerp(b, t)
			var tgt := look_pt.lerp(p_pos + p_fwd * 8.0 + Vector3(0, 1.5, 0), clampf(t * 1.15, 0.0, 1.0))
			_cinema_cam.look_at(tgt), 0.0, 1.0, 4.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cinema_tw.tween_callback(_end_intro_cinema)


func _end_intro_cinema() -> void:
	if _cinema_tw and _cinema_tw.is_valid():
		_cinema_tw.kill()
		_cinema_tw = null
	if _cinema_cam and is_instance_valid(_cinema_cam):
		_cinema_cam.queue_free()
		_cinema_cam = null
	if player and is_instance_valid(player):
		player.cinematic_lock = false
		player.cam.make_current()
	if hud and is_instance_valid(hud):
		hud.end_cinema()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ---------------- الخطوات ----------------
func _begin_step(i: int, silent: bool) -> void:
	step_i = i
	interact_p = 0.0
	for pr in _props:
		if is_instance_valid(pr):
			pr.queue_free()
	_props.clear()
	if i >= data.steps.size():
		_win()
		return
	step = data.steps[i]
	step_t = 0.0
	if not silent:
		hud.radio(step.get("radio", []))
	for g in step.get("spawn", []):
		if not groups.has(g):
			_spawn_group(g)
	for j in i:
		if data.steps[j].get("label", "") == "زرع" and _c4 == null:
			_plant_c4(data.steps[j].at, j == i - 1)
	if step.has("boom"):
		var b: Array = step.boom
		_boom_p = Vector3(b[0], level.ground_y(b[0], b[1]) + 1.2, b[1])
		_boom_t = 6.0
	var ev: String = step.get("event", "")
	if ev != "" and not silent:
		_run_event(ev)
	hud.set_objective(step.obj)
	if i > 0:
		var cp_p := player.global_position
		var cp_gy := level.ground_y(cp_p.x, cp_p.z)
		cp_p.y = maxf(cp_p.y, cp_gy + 0.15)
		checkpoint = {"step": i, "pos": cp_p, "yaw": player.yaw}
	if step.type == "interact":
		_interact_prop()


## أقرب مكان فاضي (ما فيه جدار أو صندوق) حول النقطة، عشان ما يطلع جندي داخل مبنى
func free_spot(x: float, z: float) -> Vector2:
	var space := level.get_world_3d().direct_space_state
	var sh := CapsuleShape3D.new()
	sh.radius = 0.4
	sh.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.collision_mask = 1
	for r in [0.0, 1.5, 3.0, 4.5, 6.0, 8.0, 10.0]:
		var n := 1 if r == 0.0 else 10
		for k in n:
			var a := TAU * k / n
			var p := Vector2(x + cos(a) * r, z + sin(a) * r)
			q.transform = Transform3D(Basis(), Vector3(p.x, level.ground_y(p.x, p.y) + 1.15, p.y))
			if space.intersect_shape(q, 1).is_empty():
				return p
	return Vector2(x, z)


func _spawn_group(g: String) -> void:
	var list: Array = []
	for e in data.groups.get(g, []):
		var s := Soldier.new()
		add_child(s)
		var arch: String = String(e[4]) if e.size() > 4 else "normal"
		s.setup(self, "enemy", e[2], "", arch)
		s.group = g
		var yoff: float = float(e[3]) if e.size() > 3 else 0.0
		var xz := Vector2(e[0], e[1]) if yoff > 0.0 else free_spot(e[0], e[1])
		var y := level.ground_y(xz.x, xz.y) + yoff + 0.32
		var to := player.global_position - Vector3(xz.x, 0, xz.y)
		var base_face := atan2(-to.x, -to.z)
		# في وضع الحراسة والتسلل: الحراس لا يحدّقون جميعاً في نقطة بداية اللاعب، بل ينظرون حول محيطهم بشكل طبيعي!
		var face := base_face + (randf_range(-0.35, 0.35) if e[2] == "assault" else randf_range(-1.9, 1.9))
		s.start(Vector3(xz.x, y, xz.y), face)
		soldiers.append(s)
		list.append(s)
		if arch == "boss":
			hud.show_toast("الزعيم: %s دخل الميدان!" % data.get("boss_name", "«الثعلب»"), 3.5)
	groups[g] = list


func _run_event(ev: String) -> void:
	match ev:
		"sultan_falls":
			# سقوط النقيب سلطان الدرامي أثناء كمين الخيانة وهو يحمي فهد
			get_tree().create_timer(1.8).timeout.connect(func():
				if over:
					return
				for a in allies:
					if is_instance_valid(a) and not a.dead:
						Sfx.explosion(self, a.global_position + Vector3(2.5, 0.5, -2.0), 1.3)
						_fireball(a.global_position + Vector3(2.0, 0.5, -1.5), 2.4, 0.8)
						a.die_scripted()
						player.shake(0.85)
						hud.show_toast("سقط النقيب سلطان…", 3.5)
						break)
		"airstrike":
			# غارة جوية من طائرات «صقور السماء» لفك الحصار عن الميناء!
			hud.show_toast("صقور السماء في الأجواء — غارة جوية!", 3.2)
			for j in 2:
				var jet := Node3D.new()
				var body := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(1.8, 0.7, 9.5)
				body.mesh = bm
				body.material_override = level.mat("steel")
				jet.add_child(body)
				var wings := MeshInstance3D.new()
				var wm := BoxMesh.new()
				wm.size = Vector3(10.5, 0.18, 2.8)
				wings.mesh = wm
				wings.material_override = level.mat("steel")
				wings.position = Vector3(0, 0, 0.5)
				jet.add_child(wings)
				_fx.add_child(jet)
				var start_p := Vector3(-16.0 + j * 32.0, 34.0 + j * 4.0, 120.0)
				jet.global_position = start_p
				var tw := create_tween()
				tw.tween_property(jet, "global_position", Vector3(-16.0 + j * 32.0, 28.0 + j * 4.0, -180.0), 3.2)
				tw.tween_callback(jet.queue_free)
			for k in 4:
				get_tree().create_timer(0.6 + k * 0.45).timeout.connect(func():
					if over:
						return
					var target_p := Vector3(-18.0 + k * 12.0, level.ground_y(-18.0 + k * 12.0, 22.0) + 1.0, 22.0 + randf_range(-8, 8))
					explode(target_p, 18.0, 450.0, player, 2.5)
					player.shake(0.9))
		"emp_pulse":
			# نبضة كهرومغناطيسية من «سراب» تضيء سماء العاصمة بالأزرق!
			hud.show_toast("نبضة كهرومغناطيسية — انطفأت العاصمة!", 3.5)
			player.shake(1.1)
			var l := OmniLight3D.new()
			l.light_color = Color(0.25, 0.85, 1.0)
			l.omni_range = 160.0
			l.light_energy = 14.0
			l.position = player.global_position + Vector3(0, 24.0, -20.0)
			_fx.add_child(l)
			l.global_position = player.global_position + Vector3(0, 24.0, -20.0)
			Sfx.explosion(self, player.global_position + Vector3(0, 10, -15), 2.0)
			var tw := create_tween()
			tw.tween_property(l, "light_energy", 0.0, 2.4)
			tw.tween_callback(l.queue_free)
		"disable_sarab":
			level.disable_sarab()
			Sfx.play(self, Sfx.tick(), null, -4.0, 0.55)
			hud.show_toast("تم تعطيل مشروع «سراب» — أنقذت الاتحاد!", 4.0)


func _interact_prop() -> void:
	var at: Array = step.at
	var y_off: float = float(step.get("y_off", 0.0))
	var p := Vector3(at[0], level.ground_y(at[0], at[1]) + y_off, at[1])
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.05
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(UI.GOLD, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = m
	ring.position = p + Vector3.UP * 0.08
	add_child(ring)
	_props.append(ring)
	if step.label == "فتّش": # جثة قائدهم
		var body := Models.soldier("enemy")
		add_child(body)
		body.position = p
		var t: AnimationTree = body.find_child("Tree", true, false)
		t.set("parameters/life/transition_request", "dead")
		Models.hands(body, 0.0, 0.0)
		_props.append(body)
	elif step.label in ["خذ", "عطّل"]: # لابتوب أو وحدة تحكم سراب
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.9, 0.8, 0.7)
		box.mesh = bm
		box.material_override = level.mat("steel" if step.label == "عطّل" else "wood")
		box.position = p + Vector3.UP * 0.4
		add_child(box)
		var lap := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.42, 0.04, 0.30)
		lap.mesh = lm
		lap.material_override = level.mat("sarab_glow" if step.label == "عطّل" else "dark")
		lap.position = p + Vector3.UP * 0.82
		add_child(lap)
		_props.append(box)
		_props.append(lap)
	elif step.label in ["حرّر", "اقبض"]: # رهينة أو العميد وضّاح جاثياً للاستسلام
		var person := Models.soldier("ally" if step.label == "حرّر" else "chief")
		add_child(person)
		person.position = p
		var t2: AnimationTree = person.find_child("Tree", true, false)
		t2.set("parameters/loco/transition_request", "crouch")
		Models.hands(person, 0.0, 0.0)
		_props.append(person)
	elif step.label == "افحص": # صندوق الشحن الفارغ على سطح السفينة
		var cr := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.5, 0.9, 1.0)
		cr.mesh = bm
		cr.material_override = level.mat("steel")
		cr.position = p + Vector3.UP * 0.45
		add_child(cr)
		_props.append(cr)


func _step_done() -> bool:
	match step.type:
		"reach":
			var at: Array = step.at
			var d := Vector2(player.global_position.x - at[0], player.global_position.z - at[1]).length()
			var up := player.global_position.y - level.ground_y(at[0], at[1])
			return d < float(step.r) and up >= float(step.get("min_y", -99.0))
		"wait":
			return step_t >= float(step.secs) and hud.radio_queue.is_empty()
		"kill":
			return _remaining().is_empty() and step_t > 0.5
		"interact":
			return interact_p >= 1.0
	return true


func _remaining() -> Array:
	var gs: Array = step.groups if step.has("groups") else ([step.group] if step.has("group") else step.get("spawn", []))
	var out: Array = []
	if gs.is_empty():
		return enemies()
	for g in gs:
		for s in groups.get(g, []):
			if is_instance_valid(s) and not s.dead:
				out.append(s)
	return out


func _process(dt: float) -> void:
	if over or player == null:
		return
	time += dt
	step_t += dt
	_alert_radio_cd = maxf(0.0, _alert_radio_cd - dt)
	_enemy_nade_cd = maxf(0.0, _enemy_nade_cd - dt)
	# علامة الهدف
	hud.marker = Vector3.INF
	hud.marker_label = ""
	match step.get("type", ""):
		"reach", "interact":
			var at: Array = step.at
			hud.marker = Vector3(at[0], level.ground_y(at[0], at[1]) + float(step.get("y_off", 0.0)) + 2.0, at[1])
		"kill":
			var rem := _remaining()
			if rem.size() <= 3 and not rem.is_empty():
				var best: Node3D = rem[0]
				for s in rem:
					if s.global_position.distance_to(player.global_position) < best.global_position.distance_to(player.global_position):
						best = s
				hud.marker = best.global_position + Vector3.UP * 2.3
				hud.marker_label = "باقي %d" % rem.size()
			elif step.has("marker"):
				var mk: Array = step.marker
				hud.marker = Vector3(mk[0], level.ground_y(mk[0], mk[1]) + 1.5, mk[1])
	# التفاعل (ضغط مطوّل)
	hud.interact_p = -1.0
	if step.get("type", "") == "interact" and not player.dead:
		var at: Array = step.at
		var d := Vector2(player.global_position.x - at[0], player.global_position.z - at[1]).length()
		if d < 2.8:
			hud.interact_label = step.label
			var held := hud.interact_held or (not hud.touch and Input.is_physical_key_pressed(KEY_E))
			if held:
				interact_p = minf(1.0, interact_p + dt / float(step.get("hold", 1.0)))
			else:
				interact_p = maxf(0.0, interact_p - dt)
			hud.interact_p = interact_p
		else:
			interact_p = 0.0
	if auto:
		_autoplay()
	if not player.dead and _step_done():
		if auto:
			print("STEP %d done at %.1fs: %s" % [step_i, time, step.obj])
		_begin_step(step_i + 1, false)
	# ذخيرة من الجثث
	for pk in pickups.duplicate():
		if not is_instance_valid(pk):
			pickups.erase(pk)
			continue
		if pk.global_position.distance_to(player.global_position) < 1.8:
			player.add_ammo(0.6)
			if randf() < 0.35 and player.grenades < 4:
				player.grenades += 1
				hud.weapon_changed()
				hud.show_toast("+ ذخيرة وقنبلة", 1.2)
			else:
				hud.show_toast("+ ذخيرة", 1.0)
			Sfx.play(self, Sfx.tick(), null, -12.0, 1.2)
			pickups.erase(pk)
			pk.queue_free()
	if "hp=1" in OS.get_cmdline_user_args() and int(time * 2.0) != int((time - dt) * 2.0):
		print("T %.1f hp=%d enemies=%d" % [time, player.hp, enemies().size()])
	if Game.mobile and int(time / 3.0) != int((time - dt) / 3.0):
		var vs := get_viewport().get_visible_rect().size
		print("KATIBA_FPS=%.1f lite=%s res=%dx%d enemies=%d" % [Engine.get_frames_per_second(), str(Game.lite), int(vs.x), int(vs.y), enemies().size()])
	if _flash_light:
		_flash_t -= dt
		_flash_light.light_energy = 2.5 if _flash_t > 0.0 else 0.0
	_tick_c4(dt)
	_tick_war_ambiance(dt)
	_tick_squad_beacon(dt)


## أوامر القيادة التكتيكية للفرقة: اتبعني / انشرهم هنا / هجوم وتغطية / اثبت مكانك!
func command_squad(ord: String, aim_pos := Vector3.INF) -> void:
	var alive_allies: Array = allies.filter(func(s): return is_instance_valid(s) and not s.dead)
	if alive_allies.is_empty():
		hud.show_toast("لا يوجد جنود متاحون للأوامر الآن", 1.8)
		return
	squad_order = ord
	var target_p := aim_pos
	if target_p == Vector3.INF:
		target_p = player.global_position
	var slot := 0
	for a in alive_allies:
		a.set_order(ord, target_p, slot)
		slot += 1
	Sfx.play(self, Sfx.tick(), null, -12.0, 1.35 if ord == "deploy" else 1.1)
	if ord == "deploy":
		_show_squad_beacon(target_p)
	else:
		_clear_squad_beacon()
	var speaker := "sultan"
	var first_a: Soldier = alive_allies[0]
	if first_a.callsign == "العريف سيف":
		speaker = "saif"
	var toast_txt := ""
	var reply_txt := ""
	match ord:
		"deploy":
			toast_txt = "الفرقة: انتشار في الموقع المحدد!"
			reply_txt = "عُلم يا نمر! ننتشر ونمسك التغطية في الموقع الآن!"
		"attack":
			toast_txt = "الفرقة: هجوم وتغطية نارية!"
			reply_txt = "تقدّم يا شباب! نضغط على العدو ونغطّي بالنار!"
		"hold":
			toast_txt = "الفرقة: اثبت في مكانك!"
			reply_txt = "ثابتين في مواقعنا، خذ راحتك يا بطل!"
		_:
			toast_txt = "الفرقة: اتبعني!"
			reply_txt = "أمرك يا نمر! راجعين نغطّي ظهرك!"
	hud.show_toast(toast_txt, 2.2)
	if hud.radio_queue.is_empty() and hud.radio_left <= 0.0:
		hud.radio([[speaker, reply_txt]])
	hud.squad_order_changed(ord)


func _show_squad_beacon(pos: Vector3) -> void:
	_clear_squad_beacon()
	var gy := level.ground_y(pos.x, pos.z)
	var bp := Vector3(pos.x, maxf(pos.y, gy) + 0.08, pos.z)
	squad_beacon = Node3D.new()
	squad_beacon.position = bp
	add_child(squad_beacon)
	var tm := TorusMesh.new()
	tm.inner_radius = 1.45
	tm.outer_radius = 1.72
	tm.rings = 32
	tm.ring_segments = 8
	_beacon_ring = MeshInstance3D.new()
	_beacon_ring.mesh = tm
	_beacon_ring.material_override = _unshaded(Color(0.22, 1.0, 0.48, 0.85), true)
	_beacon_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	squad_beacon.add_child(_beacon_ring)
	# عمود ضوئي أخضر تكتيكي شفاف يحدد نقطة الانتشار بوضوح من بعيد
	var cm := CylinderMesh.new()
	cm.top_radius = 0.08
	cm.bottom_radius = 0.42
	cm.height = 7.5
	cm.radial_segments = 12
	var beam := MeshInstance3D.new()
	beam.mesh = cm
	beam.position = Vector3(0, 3.75, 0)
	beam.material_override = _unshaded(Color(0.22, 1.0, 0.48, 0.28), true)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	squad_beacon.add_child(beam)
	_beacon_t = 0.0


func _clear_squad_beacon() -> void:
	if squad_beacon and is_instance_valid(squad_beacon):
		squad_beacon.queue_free()
	squad_beacon = null
	_beacon_ring = null


func _tick_squad_beacon(dt: float) -> void:
	if squad_beacon == null or not is_instance_valid(squad_beacon):
		return
	_beacon_t += dt
	if _beacon_ring and is_instance_valid(_beacon_ring):
		var sc := 1.0 + sin(_beacon_t * 4.5) * 0.12
		_beacon_ring.scale = Vector3(sc, 1.0, sc)


func ally_spot_taken(p: Vector3, who: Node) -> bool:
	for a in allies:
		if a != who and is_instance_valid(a) and not a.dead and a.move_to.distance_to(p) < 2.2:
			return true
	return false


## أجواء الحرب الشاملة الحيّة (قصف مدفعي بعيد وهزّة أرض وطلقات مضيئة في السماء — مثل Battlefield / CoD!)
func _tick_war_ambiance(dt: float) -> void:
	if not data.get("war", false) or over:
		return
	_war_t -= dt
	if _war_t > 0.0:
		return
	_war_t = randf_range(4.2, 8.5)
	# قذيفة مدفعية تسقط بعيداً عن اللاعب (خارج دائرة الخطر 45-95م) لتشعل ساحة المعركة!
	var ang := randf() * TAU
	var dist := randf_range(48.0, 92.0)
	var bp := player.global_position + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
	bp.x = clampf(bp.x, -145.0, 145.0)
	bp.z = clampf(bp.z, -145.0, 145.0)
	bp.y = level.ground_y(bp.x, bp.z) + 0.8
	_fireball(bp, randf_range(2.6, 4.2), 1.0)
	Sfx.explosion(self, bp, 1.35)
	player.shake(clampf(0.42 - dist / 240.0, 0.08, 0.32))
	# خطوط نار مضيئة تعبر سماء المعركة
	for k in 2:
		var sa := bp + Vector3(randf_range(-30, 30), randf_range(12, 26), randf_range(-30, 30))
		var sb := sa + Vector3(randf_range(-40, 40), randf_range(-6, 12), randf_range(-40, 40))
		tracer(sa, sb, false)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE and not over:
		pause_requested.emit()


func _win() -> void:
	over = true
	hud.marker = Vector3.INF
	hud.show_toast("أُنجزت المهمة", 3.0)
	player.trigger = false
	get_tree().create_timer(3.0).timeout.connect(func(): finished.emit({"won": true, "stats": player.stats, "time": time}))


func _on_player_died() -> void:
	over = true
	hud.show_toast("سقطت…", 3.0)
	get_tree().create_timer(2.6).timeout.connect(func(): finished.emit({"won": false, "checkpoint": checkpoint}))


## اختبار آلي: يمشي الخطوات بنفسه (للتأكد إن كل مرحلة تنتهي)
func _autoplay() -> void:
	match step.type:
		"reach", "interact":
			var at: Array = step.at
			var y := level.ground_y(at[0], at[1]) + float(step.get("y_off", 0.0)) + (float(step.get("min_y", 0.0)) + 1.5 if step.has("min_y") else 0.25)
			player.global_position = Vector3(at[0] + 0.5, y, at[1] + 0.5)
			player.velocity = Vector3.ZERO
			if step.type == "interact":
				hud.interact_held = true
		"kill":
			if step_t > 1.2:
				for s in _remaining():
					s.hurt(999.0, player, true, Vector3.FORWARD)


# ---------------- للجنود ----------------
func enemies() -> Array:
	return soldiers.filter(func(s): return is_instance_valid(s) and not s.dead)


func targets_for(team: String) -> Array:
	if team == "enemy":
		var t: Array = allies.filter(func(s): return is_instance_valid(s) and not s.dead)
		if not player.dead:
			t.append(player)
		return t
	return enemies()


func cover_taken(p: Vector3, who: Node) -> bool:
	for s in soldiers:
		if s != who and is_instance_valid(s) and not s.dead and s.move_to.distance_to(p) < 1.6:
			return true
	return false


func noise(pos: Vector3, r: float, src: Node3D) -> void:
	for s in enemies():
		if s.global_position.distance_to(pos) < r:
			s.hear(pos, src)


func enemy_alerted(s: Node) -> void:
	if over or not (s is Soldier):
		return
	var src: Soldier = s as Soldier
	var alert_pos: Vector3 = src.last_seen if src.last_seen != Vector3.ZERO else src.global_position
	var tgt: Node3D = src.target if src.target else player
	# نشر الإنذار لبقية أفراد الفرقة القريبين (خلال 26م) فيتخذون ساتراً فوراً بدل الوقوف بغباء!
	for e in enemies():
		if e != src and e.global_position.distance_to(src.global_position) < 26.0:
			e.squad_alert(alert_pos, tgt)
	if _alert_radio_cd <= 0.0:
		_alert_radio_cd = 7.0
		var is_stealth: bool = bool(data.get("stealth", false))
		hud.show_toast("انكشفت! العدو أطلق الإنذار ويأخذ ساتراً!" if is_stealth else "العدو رصدك ويتوزّع خلف السواتر!", 2.4)
		if hud.radio_queue.is_empty() and hud.radio_left <= 0.0:
			hud.radio([["enemy", "انكشفوا! الكل يأخذ ساتر وغطّوا الأجنحة!"]])


func on_death(s: Soldier, _head: bool) -> void:
	if s.team != "enemy":
		return
	# تسجيل موقع الجثة لتكتشفها الدوريات إذا مرّت بجانبها
	dead_bodies.append([s.global_position, time])
	if dead_bodies.size() > 12:
		dead_bodies.pop_front()
	# ردة فعل رفاقه القريبين عند مقتله: ينكشف اللاعب ويتحرك الأعداء للساتر فوراً!
	var silent_kill: bool = s._stealth_killed or (player != null and player.suppressed)
	var witnesses := 0
	for e in enemies():
		if e == s:
			continue
		var d: float = e.global_position.distance_to(s.global_position)
		if not silent_kill:
			# قتل بصوت عالٍ: كل رفيق خلال 28م أو يراه خلال 42م ينتبه فوراً
			if d < 28.0 or (d < 42.0 and e.can_see(s)):
				e.on_comrade_killed(s.global_position, player)
				witnesses += 1
		else:
			# قتل صامت (سكين أو كاتم): ينكشف فقط من يرى الجندي يسقط أمامه أو كان ملاصقاً له (<6.5م)
			if d < 6.5 and e.can_see(s):
				e.on_comrade_killed(s.global_position, player)
				witnesses += 1
			elif d < 24.0 and e.can_see(s):
				var f: Vector3 = -e.global_basis.z
				var to_dead: Vector3 = (s.global_position - e.global_position).normalized()
				if f.dot(to_dead) > 0.12 or e.state == "combat":
					e.on_comrade_killed(s.global_position, player)
					witnesses += 1
	if witnesses > 0 and _alert_radio_cd <= 0.0:
		_alert_radio_cd = 6.5
		if silent_kill:
			hud.show_toast("انكشفت! أحد الحراس شاهد مقتل رفيقه!", 2.5)
			if hud.radio_queue.is_empty() and hud.radio_left <= 0.0:
				hud.radio([["enemy", "رصدت متسلل! صاحبنا مقتول — الكل يأخذ ساتر!"]])
		else:
			hud.show_toast("سقط أحدهم! الأعداء يستنفرون ويأخذون ساتراً!", 2.2)
			if hud.radio_queue.is_empty() and hud.radio_left <= 0.0:
				hud.radio([["enemy", "صاحبنا طاح! انبطحوا وخذوا ساتر وغطّوا النار!"]])
	if s.archetype == "boss":
		hud.show_toast("سقط %s!" % data.get("boss_name", "«الثعلب»"), 3.5)
	elif s.archetype == "heavy":
		hud.show_toast("تم القضاء على جندي مدرّع!", 1.8)
	if randf() < 0.65:
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.32, 0.18, 0.2)
		box.mesh = bm
		box.material_override = Models.mat("ally_gear")
		add_child(box)
		box.global_position = s.global_position + Vector3(0.6, 0.12, 0.3)
		pickups.append(box)


## القمع الناري التكتيكي: الرصاص القريب يجبر الأعداء على الانبطاح والاحتماء بالساتر بدل المشي كجدار!
func suppress_near(hit_pos: Vector3, shooter: Node3D) -> void:
	if over:
		return
	for e in enemies():
		if e.global_position.distance_to(hit_pos) < 5.0:
			e.on_suppressed(shooter)


## اكتشاف جثة رفيق من قِبل حارس دورية: يكشف اللاعب ويستنفر المنطقة!
func on_body_discovered(finder: Soldier, body_pos: Vector3) -> void:
	if over:
		return
	for e in enemies():
		if e != finder and e.global_position.distance_to(finder.global_position) < 26.0:
			e.squad_alert(player.global_position if player else body_pos, player)
	if _alert_radio_cd <= 0.0:
		_alert_radio_cd = 7.0
		hud.show_toast("انكشفت! دورية عثرت على جثة رفيقهم!", 2.6)
		if hud.radio_queue.is_empty() and hud.radio_left <= 0.0:
			hud.radio([["enemy", "لقينا جثة واحد من ربعنا! الكل في حالة تأهّب وخذوا ساتر!"]])


func can_enemy_throw_grenade() -> bool:
	return not over and _enemy_nade_cd <= 0.0 and player != null and not player.dead


## قنبلة تكتيكية يرميها العدو لإخراج اللاعب المختبئ خلف الساتر (مع تحذير واضح ووقت هروب عادل)
func enemy_throw_grenade(from_pos: Vector3, target_pos: Vector3, thrower: Node3D) -> void:
	if over:
		return
	_enemy_nade_cd = randf_range(13.0, 18.0)
	var g := RigidBody3D.new()
	g.collision_layer = 0
	g.collision_mask = 1
	g.mass = 0.42
	g.continuous_cd = true
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.06
	cs.shape = s
	g.add_child(cs)
	var mesh := Models.grenade(false)
	mesh.scale = Vector3.ONE * 1.25
	g.add_child(mesh)
	# مؤشر أحمر لامع خفيف فوق قنبلة العدو حتى يلاحظها اللاعب ويهرب منها
	var led := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	led.mesh = sm
	led.material_override = _unshaded(Color(1.0, 0.15, 0.10, 0.92), true)
	led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(led)
	g.position = from_pos
	add_child(g)
	g.global_position = from_pos
	# حساب قوس رمي دقيق نحو مكان اللاعب (مع هامش عشوائي بسيط لتكون عادلة ومثيرة)
	var aim_p := target_pos + Vector3(randf_range(-1.6, 1.6), 0.2, randf_range(-1.6, 1.6))
	var delta := aim_p - from_pos
	var flight := clampf(Vector2(delta.x, delta.z).length() / 13.5, 0.9, 1.9)
	var vx := delta.x / flight
	var vz := delta.z / flight
	var vy := (delta.y + 0.5 * 9.8 * flight * flight) / flight
	g.linear_velocity = Vector3(vx, clampf(vy, 4.5, 13.5), vz)
	g.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	Sfx.play(self, Sfx.tick(), null, -9.0, 1.75)
	hud.show_toast("انتبه! قنبلة عدو — تحرّك من مكانك!", 2.3)
	get_tree().create_timer(2.55).timeout.connect(func():
		if is_instance_valid(g):
			var gp := g.global_position
			g.queue_free()
			if not over:
				explode(gp, 7.2, 85.0, thrower if is_instance_valid(thrower) else null, 1.5))


# ---------------- مؤثرات ----------------
func _unshaded(c: Color, add := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func tracer(a: Vector3, b: Vector3, skip: bool) -> void:
	if skip or a.distance_to(b) < 1.0:
		return
	if _tracers.size() < 24:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.025, 0.025, 1.0)
		mi.mesh = bm
		mi.material_override = _unshaded(Color(1.0, 0.8, 0.4, 0.8))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fx.add_child(mi)
		_tracers.append(mi)
	var t: MeshInstance3D = _tracers[_tracer_i % _tracers.size()]
	_tracer_i += 1
	# خط قصير يمشي على المسار (يبان كأنه رصاصة)
	var len := minf(a.distance_to(b), 6.0)
	var dir := (b - a).normalized()
	var start := a + dir * randf_range(0.5, maxf(0.6, a.distance_to(b) - len))
	t.visible = true
	t.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT), start + dir * len / 2.0)
	t.scale = Vector3(1, 1, len)
	get_tree().create_timer(0.045).timeout.connect(func(): if is_instance_valid(t): t.visible = false)


func flash(p: Vector3, dir: Vector3, fp: bool) -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * (0.22 if fp else 0.4)
	mi.mesh = qm
	var m := _unshaded(Color(1.0, 0.75, 0.35, 0.95))
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx.add_child(mi)
	mi.global_position = p + dir * 0.05
	mi.rotation.z = randf() * TAU
	get_tree().create_timer(0.04).timeout.connect(mi.queue_free)
	if _flash_light and (fp or p.distance_to(player.global_position) < 30.0):
		_flash_light.global_position = p + dir * 0.3
		_flash_t = 0.05


func _puff(p: Vector3, n: Vector3, c: Color, amount: int, size: float, speed: float) -> void:
	var cp := CPUParticles3D.new()
	cp.one_shot = true
	cp.emitting = false
	cp.amount = amount
	cp.lifetime = 0.6
	cp.explosiveness = 0.95
	cp.direction = n
	cp.spread = 35.0
	cp.initial_velocity_min = speed * 0.4
	cp.initial_velocity_max = speed
	cp.gravity = Vector3(0, -3.0, 0)
	cp.damping_min = 3.0
	cp.damping_max = 5.0
	cp.scale_amount_min = size * 0.6
	cp.scale_amount_max = size
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * 0.35
	cp.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.albedo_texture = soft_tex()
	m.billboard_keep_scale = true
	cp.material_override = m
	var cr := Curve.new()
	cr.max_value = 4.0
	cr.add_point(Vector2(0, 0.4))
	cr.add_point(Vector2(1, 1.4))
	cp.scale_amount_curve = cr
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
	cp.color_ramp = gr
	cp.position = p + n * 0.05
	_fx.add_child(cp)
	cp.global_position = p + n * 0.05
	cp.emitting = true
	cp.restart()
	get_tree().create_timer(1.0).timeout.connect(cp.queue_free)


func impact(p: Vector3, n: Vector3) -> void:
	_puff(p, n, Color(0.75, 0.68, 0.55), 6, 1.0, 2.5)
	if not Game.lite:
		_sparks(p, n)


## شرر ناري واقعي يتطاير عند ارتطام الرصاص بالمعدن والخرسانة
func _sparks(p: Vector3, n: Vector3) -> void:
	var cp := CPUParticles3D.new()
	cp.one_shot = true
	cp.emitting = false
	cp.amount = 7
	cp.lifetime = 0.28
	cp.explosiveness = 0.96
	cp.direction = n
	cp.spread = 52.0
	cp.initial_velocity_min = 4.0
	cp.initial_velocity_max = 9.5
	cp.gravity = Vector3(0, -14.0, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.022, 0.022, 0.085)
	cp.mesh = bm
	cp.material_override = _unshaded(Color(1.0, 0.78, 0.28, 0.95), true)
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cp.position = p + n * 0.04
	_fx.add_child(cp)
	cp.global_position = p + n * 0.04
	cp.emitting = true
	cp.restart()
	get_tree().create_timer(0.45).timeout.connect(cp.queue_free)


## تطاير فارغ الطلقة النحاسي يمين السلاح أثناء الإطلاق
func eject_shell(p: Vector3, right_dir: Vector3) -> void:
	if Game.lite:
		return
	if _shell_mesh == null:
		_shell_mesh = CylinderMesh.new()
		_shell_mesh.top_radius = 0.008
		_shell_mesh.bottom_radius = 0.008
		_shell_mesh.height = 0.042
		_shell_mesh.radial_segments = 6
		_shell_mat = StandardMaterial3D.new()
		_shell_mat.albedo_color = Color(0.92, 0.74, 0.30)
		_shell_mat.metallic = 0.35
		_shell_mat.roughness = 0.32
	var sh := MeshInstance3D.new()
	sh.mesh = _shell_mesh
	sh.material_override = _shell_mat
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx.add_child(sh)
	sh.global_position = p
	var vel := right_dir * randf_range(1.6, 2.6) + Vector3(randf_range(-0.3, 0.3), randf_range(1.0, 1.8), randf_range(-0.3, 0.3))
	var dest := p + vel * 0.45 + Vector3(0, -1.25, 0)
	var tw := create_tween()
	tw.tween_property(sh, "global_position", dest, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(sh, "rotation", Vector3(randf_range(8, 16), randf_range(6, 14), randf_range(8, 16)), 0.42)
	tw.tween_callback(sh.queue_free)


## إسقاط ورمي المخزن الفارغ بفيزياء حقيقية على الأرض مع ارتداد وصوت ارتطام معدني!
func drop_mag(w: String, pos: Vector3, basis_g: Basis, extra_vel := Vector3.ZERO) -> void:
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.mass = 0.24
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.032, 0.15, 0.068) if w != "pistol" else Vector3(0.025, 0.10, 0.045)
	cs.shape = bs
	rb.add_child(cs)
	var mesh := Models.magazine(w, false)
	rb.add_child(mesh)
	_fx.add_child(rb)
	rb.global_transform = Transform3D(basis_g.orthonormalized(), pos)
	# حركة رمي وسقوط واقعية للأسفل ولليسار قليلاً مع دوران طبيعي
	rb.linear_velocity = extra_vel * 0.55 + Vector3.DOWN * 1.45 - basis_g.x * randf_range(0.65, 1.15) + basis_g.z * randf_range(-0.25, 0.35)
	rb.angular_velocity = Vector3(randf_range(-8.0, 8.0), randf_range(-6.0, 6.0), randf_range(-10.0, 10.0))
	get_tree().create_timer(0.38).timeout.connect(func():
		if is_instance_valid(rb):
			Sfx.play(self, Sfx.mag_drop(), rb.global_position, -10.0, randf_range(0.92, 1.08), 12.0))
	get_tree().create_timer(15.0).timeout.connect(func():
		if is_instance_valid(rb):
			rb.queue_free())


func blood(p: Vector3, n: Vector3) -> void:
	_puff(p, n, Color(0.55, 0.04, 0.03), 5, 0.8, 2.0)


# ---------------- المتفجرات ----------------
func _plant_c4(at: Array, fresh: bool) -> void:
	_c4 = Node3D.new()
	add_child(_c4)
	_c4.position = Vector3(at[0], level.ground_y(at[0], at[1]) + 0.02, at[1])
	_c4.rotation.y = randf() * TAU
	var olive := StandardMaterial3D.new()
	olive.albedo_color = Color(0.32, 0.33, 0.22)
	olive.roughness = 0.9
	for k in 3: # ثلاث قوالب مربوطة
		var blk := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.26, 0.07, 0.12)
		blk.mesh = bm
		blk.material_override = olive
		blk.position = Vector3(0, 0.035 + k * 0.07, 0)
		_c4.add_child(blk)
	var tape := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.05, 0.22, 0.13)
	tape.mesh = tm
	tape.material_override = level.mat("dark")
	tape.position = Vector3(0.06, 0.11, 0)
	_c4.add_child(tape)
	var box := MeshInstance3D.new() # جهاز التفجير
	var dm := BoxMesh.new()
	dm.size = Vector3(0.1, 0.04, 0.08)
	box.mesh = dm
	box.material_override = level.mat("dark")
	box.position = Vector3(-0.05, 0.23, 0)
	_c4.add_child(box)
	_c4_led = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.018
	sm.height = 0.036
	_c4_led.mesh = sm
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(1.0, 0.1, 0.05)
	_c4_led.material_override = lm
	_c4_led.position = Vector3(-0.05, 0.26, 0.02)
	_c4.add_child(_c4_led)
	var wire := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 0.006
	wm.bottom_radius = 0.006
	wm.height = 0.3
	wire.mesh = wm
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.7, 0.1, 0.08)
	wire.material_override = red
	wire.position = Vector3(0.0, 0.2, 0.07)
	wire.rotation.z = 1.2
	_c4.add_child(wire)
	if fresh:
		Sfx.play(self, Sfx.tick(), _c4.global_position, -4.0, 1.6)
		hud.show_toast("تم زرع المتفجرات", 2.0)


func _tick_c4(dt: float) -> void:
	if _c4 == null or not is_instance_valid(_c4):
		return
	var rate := 1.0 if _boom_t < 0.0 else (2.0 if _boom_t > 2.0 else 6.0)
	var was := fmod((time - dt) * rate, 1.0) < 0.3
	var on := fmod(time * rate, 1.0) < 0.3
	_c4_led.visible = on
	if _boom_t < 0.0:
		return
	if on and not was and _boom_t < 6.0:
		Sfx.play(self, Sfx.tick(), _c4.global_position, 2.0, 2.2)
	var before := ceili(_boom_t)
	_boom_t -= dt
	if ceili(_boom_t) != before and _boom_t > 0.0:
		hud.show_toast("التفجير بعد %d" % ceili(_boom_t), 1.1)
		Sfx.play(self, Sfx.tick(), null, -8.0, 1.8)
	if _boom_t <= 0.0:
		_boom_t = -1.0
		_c4.queue_free()
		_c4 = null
		big_explode(_boom_p)


func big_explode(p: Vector3) -> void:
	explode(p, 12.0, 320.0, player, 2.6)
	level.destroy_depot(Vector3(p.x, 0, p.z))
	var d := player.global_position.distance_to(p)
	player.shake(clampf(1.4 - d / 90.0, 0.25, 1.6))
	hud.show_toast("تدمّر المخزن!", 2.5)
	# كرات نار ثانوية متتالية
	for k in 5:
		var off := Vector3(randf_range(-4, 4), randf_range(0.5, 4.5), randf_range(-4, 4))
		get_tree().create_timer(0.12 + k * 0.16).timeout.connect(func(): _fireball(p + off, randf_range(2.5, 4.5), 0.9))
	get_tree().create_timer(0.5).timeout.connect(func(): Sfx.explosion(self, p + Vector3(3, 0, 2), 1.8))
	# موجة غبار أفقية
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.8
	tm.outer_radius = 1.0
	tm.rings = 32
	tm.ring_segments = 6
	ring.mesh = tm
	var rm := _unshaded(Color(0.8, 0.72, 0.58, 0.55), false)
	ring.material_override = rm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx.add_child(ring)
	ring.global_position = Vector3(p.x, p.y - 0.9, p.z)
	ring.scale = Vector3(1, 0.6, 1)
	var tw := create_tween()
	tw.tween_property(ring, "scale", Vector3(15, 2.0, 15), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(rm, "albedo_color:a", 0.0, 0.7)
	tw.tween_callback(ring.queue_free)
	# حطام يطير
	var dm := level.mat("concrete")
	for k in 16:
		var rb := RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = 1
		var sz := Vector3(randf_range(0.15, 0.6), randf_range(0.1, 0.35), randf_range(0.15, 0.5))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		mi.material_override = dm if k % 3 else level.mat("dark")
		rb.add_child(mi)
		_fx.add_child(rb)
		rb.global_position = p + Vector3(randf_range(-2, 2), randf_range(0, 2), randf_range(-2, 2))
		rb.linear_velocity = Vector3(randf_range(-1, 1), randf_range(0.8, 1.8), randf_range(-1, 1)).normalized() * randf_range(10, 22)
		rb.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		get_tree().create_timer(randf_range(7.0, 10.0)).timeout.connect(rb.queue_free)
	# نار ودخان يستمرون
	_fire_column(p + Vector3(0, -0.8, 0), 22.0)
	# ضوء الانفجار
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.25)
	l.omni_range = 45.0
	l.light_energy = 9.0
	l.shadow_enabled = false
	_fx.add_child(l)
	l.global_position = p + Vector3.UP * 3.0
	var lt := create_tween()
	lt.tween_property(l, "light_energy", 1.4, 1.6)
	lt.tween_property(l, "omni_range", 14.0, 0.5)
	lt.tween_interval(14.0)
	lt.tween_property(l, "light_energy", 0.0, 6.0)
	lt.tween_callback(l.queue_free)


func _fireball(p: Vector3, r: float, life: float) -> void:
	# ومضة قصيرة + كتلة لهب من جزيئات ناعمة تتحول لدخان
	var cp := _particles(22 if not Game.lite else 12, life, Color(1, 1, 1), false)
	cp.one_shot = true
	cp.explosiveness = 0.92
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cp.emission_sphere_radius = r * 0.25
	cp.direction = Vector3.UP
	cp.spread = 180.0
	cp.initial_velocity_min = r * 1.2
	cp.initial_velocity_max = r * 2.6
	cp.damping_min = r * 2.0
	cp.damping_max = r * 3.0
	cp.gravity = Vector3(0, 2.5, 0)
	cp.scale_amount_min = r * 0.7
	cp.scale_amount_max = r * 1.1
	var cr := Curve.new()
	cr.max_value = 4.0
	cr.add_point(Vector2(0, 0.6))
	cr.add_point(Vector2(0.25, 1.2))
	cr.add_point(Vector2(1, 1.6))
	cp.scale_amount_curve = cr
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(1.0, 0.95, 0.7, 1.0), Color(1.0, 0.6, 0.15, 0.95), Color(0.6, 0.2, 0.05, 0.85), Color(0.12, 0.1, 0.09, 0.6), Color(0.1, 0.09, 0.08, 0.0)])
	gr.offsets = PackedFloat32Array([0.0, 0.12, 0.3, 0.55, 1.0])
	cp.color_ramp = gr
	cp.emitting = false
	cp.position = p
	_fx.add_child(cp)
	cp.global_position = p
	cp.emitting = true
	cp.restart()
	get_tree().create_timer(life + 0.5).timeout.connect(cp.queue_free)
	_smoke(p + Vector3.UP * r * 0.4, 10, r * 1.4, 3.5 + life, Color(0.16, 0.14, 0.13), 2.5)


static func soft_tex() -> GradientTexture2D:
	if _soft_tex == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		_soft_tex = GradientTexture2D.new()
		_soft_tex.gradient = g
		_soft_tex.fill = GradientTexture2D.FILL_RADIAL
		_soft_tex.fill_from = Vector2(0.5, 0.5)
		_soft_tex.fill_to = Vector2(1.0, 0.5)
		_soft_tex.width = 64
		_soft_tex.height = 64
	return _soft_tex


func _particles(amount: int, life: float, c: Color, add: bool) -> CPUParticles3D:
	var cp := CPUParticles3D.new()
	cp.amount = amount
	cp.lifetime = life
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	cp.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.albedo_texture = soft_tex()
	m.billboard_keep_scale = true
	m.disable_receive_shadows = true
	cp.material_override = m
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return cp


## دخان بطيء يطلع ويتمدد
func _smoke(p: Vector3, amount: int, size: float, life: float, c: Color, rise: float) -> void:
	var cp := _particles(amount, life, c, false)
	cp.one_shot = true
	cp.explosiveness = 0.85
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cp.emission_sphere_radius = size * 0.3
	cp.direction = Vector3.UP
	cp.spread = 50.0
	cp.initial_velocity_min = rise * 0.5
	cp.initial_velocity_max = rise
	cp.gravity = Vector3(0.4, 0.6, 0)
	cp.damping_min = 1.0
	cp.damping_max = 2.0
	cp.scale_amount_min = size * 0.6
	cp.scale_amount_max = size
	var cr := Curve.new()
	cr.max_value = 4.0
	cr.add_point(Vector2(0, 0.5))
	cr.add_point(Vector2(1, 1.8))
	cp.scale_amount_curve = cr
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.0)])
	gr.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	cp.color_ramp = gr
	cp.emitting = false
	cp.position = p
	_fx.add_child(cp)
	cp.global_position = p
	cp.emitting = true
	cp.restart()
	get_tree().create_timer(life + 0.5).timeout.connect(cp.queue_free)


## نار مستمرة + عمود دخان أسود
func _fire_column(p: Vector3, secs: float) -> void:
	var fire := _particles(40 if not Game.lite else 14, 1.0, Color(1, 1, 1), false)
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fire.emission_box_extents = Vector3(3.0, 0.3, 2.5)
	fire.direction = Vector3.UP
	fire.spread = 12.0
	fire.initial_velocity_min = 1.5
	fire.initial_velocity_max = 3.5
	fire.gravity = Vector3(0, 1.0, 0)
	fire.scale_amount_min = 1.6
	fire.scale_amount_max = 3.2
	var fr := Curve.new()
	fr.add_point(Vector2(0, 1.0))
	fr.add_point(Vector2(1, 0.2))
	fire.scale_amount_curve = fr
	var fg := Gradient.new()
	fg.colors = PackedColorArray([Color(1, 0.75, 0.3, 0.9), Color(0.95, 0.35, 0.05, 0.75), Color(0.35, 0.08, 0.0, 0.0)])
	fire.color_ramp = fg
	fire.emitting = false
	fire.position = p
	_fx.add_child(fire)
	fire.global_position = p
	fire.emitting = true
	fire.restart()
	var smoke := _particles(60 if not Game.lite else 26, 9.0, Color(0.13, 0.12, 0.11), false)
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	smoke.emission_box_extents = Vector3(2.5, 0.5, 2.0)
	smoke.direction = Vector3.UP
	smoke.spread = 10.0
	smoke.initial_velocity_min = 1.6
	smoke.initial_velocity_max = 2.6
	smoke.damping_min = 0.05
	smoke.damping_max = 0.15
	smoke.gravity = Vector3(0.5, 0.15, 0.15) # ريح خفيفة تميل العمود
	smoke.scale_amount_min = 3.5
	smoke.scale_amount_max = 5.0
	var sr := Curve.new()
	sr.max_value = 4.0
	sr.add_point(Vector2(0, 0.5))
	sr.add_point(Vector2(1, 2.6))
	smoke.scale_amount_curve = sr
	var sg := Gradient.new()
	sg.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.0)])
	sg.offsets = PackedFloat32Array([0.0, 0.08, 0.6, 1.0])
	smoke.color_ramp = sg
	smoke.emitting = false
	smoke.position = p + Vector3.UP * 1.5
	_fx.add_child(smoke)
	smoke.global_position = p + Vector3.UP * 1.5
	smoke.emitting = true
	smoke.restart()
	get_tree().create_timer(secs).timeout.connect(func():
		if is_instance_valid(fire):
			fire.emitting = false
		if is_instance_valid(smoke):
			smoke.emitting = false)
	get_tree().create_timer(secs + 8.0).timeout.connect(func():
		if is_instance_valid(fire):
			fire.queue_free()
		if is_instance_valid(smoke):
			smoke.queue_free())


func explode(p: Vector3, radius: float, dmg: float, by: Node3D, size := 1.6) -> void:
	Sfx.explosion(self, p, size)
	var fb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 16
	sm.rings = 8
	fb.mesh = sm
	var m := _unshaded(Color(1.0, 0.85, 0.55, 0.9))
	fb.material_override = m
	fb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fb.position = p
	_fx.add_child(fb)
	fb.global_position = p
	fb.scale = Vector3.ONE * 0.3
	var tw := create_tween()
	tw.tween_property(fb, "scale", Vector3.ONE * radius * 0.3 * size / 1.6, 0.08)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.1)
	tw.tween_callback(fb.queue_free)
	_fireball(p, radius * 0.32 * size / 1.6, 1.4)
	_puff(p, Vector3.UP, Color(0.7, 0.6, 0.45), 12, 3.0 * size / 1.6, 10.0)
	_smoke(p, 14, 3.2 * size / 1.6, 4.0, Color(0.2, 0.18, 0.16), 2.5)
	_smoke(p + Vector3.DOWN * 0.8, 10, 2.2 * size / 1.6, 2.5, Color(0.62, 0.55, 0.44), 4.0) # غبار أرض
	if _flash_light:
		_flash_light.global_position = p + Vector3.UP
		_flash_t = 0.15
	var d := player.global_position.distance_to(p)
	player.shake(clampf(1.0 - d / 40.0, 0.0, 1.0) * 1.2)
	for s in enemies() + ([player] as Array):
		var dd: float = s.global_position.distance_to(p)
		if dd < radius:
			# قلب الانفجار (داخل 45% من المدى): ضرر كامل قاتل، وخارجه تدرج قوي وواقعي للشظايا!
			var core := radius * 0.45
			var fall := 1.0 if dd <= core else clampf(1.0 - (dd - core) / (radius - core), 0.0, 1.0)
			var final_dmg := dmg * pow(fall, 1.1)
			if s == player:
				final_dmg *= 0.65
			var killed: bool = s.hurt(final_dmg, by, false, (s.global_position - p).normalized())
			if by == player and s != player:
				if killed:
					player.stats.kills += 1
				hud.hit_marker(killed, false)
	noise(p, 70.0, by)
