class_name Soldier
extends CharacterBody3D
## جندي يتحكم فيه الكمبيوتر: عدو (الفيلق الأسود) أو حليف (النقيب سلطان).
## السلوك: guard (يحرس مكانه)، patrol (يدور حوالين مكانه)، assault (يتقدم من غطا لغطا)، follow (الحليف يلحق اللاعب).
## لما يشوف هدف: ينتظر رد فعل 0.35–0.7 ث، أول صلية تخطي عمداً، بعدين دقته حسب البعد ووضع الهدف.

const GRAV := 18.0
const SIGHT := 75.0
const RUN := 4.6
const WALK := 1.9

var team := "enemy"
var callsign := "جندي"
var behavior := "guard"
var archetype := "normal" # normal / heavy / sniper / boss
var squad_order := "follow" # follow / deploy / attack / hold (للحلفاء)
var order_pos := Vector3.ZERO
var _order_slot := 0
var group := ""
var hp := 100.0
var dead := false
var god := false
var perched := false # فوق برج/سطح: ما يمشي
var mission: Node
var home := Vector3.ZERO
var state := "idle" # idle / combat
var target: Node3D
var last_seen := Vector3.ZERO
var seen_at := -99.0
var visible_now := false
var react := 0.0
var early_miss := 0
var burst := 0
var burst_cd := 0.0
var shot_cd := 0.0
var mag := 30
var reload_left := 0.0
var move_to := Vector3.ZERO
var moving := false
var running := false
var hold_left := 0.0
var crouch := false
var accuracy := 1.0
var _think := 0.0
var _now := 0.0
var _yaw_goal := 0.0
var _look_timer := 0.0
var _blend_mv := Vector2.ZERO
var _kick := 0.0
var _void_rescues := 0
var awareness := 0.0 # 0 غافل -> 0.05..0.99 شاك (؟) -> 1.0 مكشوف (!)
var _alert_flash := 0.0
var _flashlight: Node3D
var _laser: MeshInstance3D
var tactical_role := "cover_shooter" # cover_shooter / flanker / suppressor
var _flank_side := 1.0
var _suppressed_t := 0.0
var _stealth_killed := false
var _in_cover := false
var _last_nade_check := 0.0

var model: Node3D
var tree: AnimationTree
var aim_mod: Node
var gun: Node3D
var agent: NavigationAgent3D
var shape: CapsuleShape3D
var col: CollisionShape3D


func setup(m: Node, t: String, beh: String, look := "", arch := "normal") -> void:
	mission = m
	team = t
	behavior = beh
	archetype = arch
	collision_layer = 4 if team == "enemy" else 8
	collision_mask = 1
	floor_max_angle = deg_to_rad(46)
	floor_snap_length = 0.5
	col = CollisionShape3D.new()
	shape = CapsuleShape3D.new()
	shape.radius = 0.36
	shape.height = 1.8
	col.shape = shape
	col.position.y = 0.9
	add_child(col)
	model = Models.soldier(look if look != "" else ("enemy" if team == "enemy" else "ally"), false)
	add_child(model)
	tree = model.find_child("Tree", true, false)
	aim_mod = model.find_child("Aim", true, false)
	var gun_kind := "sniper" if arch == "sniper" else "rifle"
	gun = Models.attach_weapon(model, gun_kind, not Game.mobile)
	if Game.mobile:
		for n_g in gun.find_children("*", "MeshInstance3D", true, false):
			(n_g as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if Game.lite and aim_mod:
			aim_mod.active = false
	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.9
	agent.target_desired_distance = 1.2
	agent.height = 1.8
	agent.radius = 0.4
	agent.path_max_distance = 4.0
	add_child(agent)
	_think = randf() * 0.25
	react = randf_range(0.0, 0.3)
	accuracy = 1.0 if team == "enemy" else 0.48
	match arch:
		"heavy":
			hp = 230.0
			model.scale = Vector3.ONE * 1.07
			accuracy = 1.15
		"sniper":
			hp = 110.0
			accuracy = 1.45
		"boss":
			hp = 480.0
			model.scale = Vector3.ONE * 1.10
			accuracy = 1.35
	# توزيع أدوار تكتيكية ذكية للأعداء: محتمي بالساتر / ملتف من الأجنحة / نار قمع
	if arch in ["sniper", "heavy", "boss"]:
		tactical_role = "suppressor"
	elif randf() < 0.50:
		tactical_role = "flanker"
		_flank_side = -1.0 if randf() < 0.5 else 1.0
	else:
		tactical_role = "cover_shooter"
	if team != "enemy":
		god = true
	else:
		# كشاف ضوئي لحراس الليل والعاصفة (مثل ألعاب التسلل على البلايستيشن!)
		var tm_str: String = str(mission.data.get("time", "")) if mission and mission.data else ""
		if (tm_str == "night" or tm_str == "storm") and behavior in ["guard", "patrol"] and arch != "sniper":
			_attach_flashlight()
		# شعاع ليزر أحمر واضح للقنّاصة لتعيش توتر ألعاب الشوتر الاحترافية!
		if arch == "sniper":
			_attach_sniper_laser()


func _attach_flashlight() -> void:
	if gun == null:
		return
	var fl := Node3D.new()
	fl.name = "Flashlight"
	fl.position = Vector3(0.0, 0.02, -0.42)
	gun.add_child(fl)
	_flashlight = fl
	if not Game.lite and not Game.mobile:
		var sp := SpotLight3D.new()
		sp.light_color = Color(1.0, 0.96, 0.86)
		sp.light_energy = 3.2
		sp.spot_range = 24.0
		sp.spot_angle = 26.0
		sp.shadow_enabled = false
		fl.add_child(sp)
	# مخروط ضوئي شفاف يظهر مدى رؤية الحارس في الظلام بوضوح!
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 1.65
	cm.height = 11.5
	cm.radial_segments = 12
	var cone := MeshInstance3D.new()
	cone.mesh = cm
	cone.position = Vector3(0, 0, -5.85)
	cone.rotation.x = PI * 0.5
	var mat_c := StandardMaterial3D.new()
	mat_c.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_c.albedo_color = Color(1.0, 0.95, 0.80, 0.11)
	mat_c.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_c.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_c.cull_mode = BaseMaterial3D.CULL_DISABLED
	cone.material_override = mat_c
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fl.add_child(cone)


func _attach_sniper_laser() -> void:
	if gun == null:
		return
	var bm := BoxMesh.new()
	bm.size = Vector3(0.014, 0.014, 48.0)
	var lm := MeshInstance3D.new()
	lm.mesh = bm
	lm.position = Vector3(0, 0.04, -24.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.08, 0.06, 0.65)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	lm.material_override = m
	lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gun.add_child(lm)
	_laser = lm


## اغتيال صامت بالسكين من الخلف: يقتل العدو فوراً بصمت تام وبدون تنبيه بقية الأعداء (إلا من يراه بعينه)!
func stealth_kill(_killer: Node3D) -> void:
	if dead:
		return
	_stealth_killed = true
	god = false
	hp = 0.0
	awareness = 0.0
	_die(true, -global_basis.z * 0.4)


func die_scripted() -> void:
	if dead:
		return
	god = false
	hp = 0.0
	_die(false, Vector3.BACK)


func start(pos: Vector3, facing: float) -> void:
	global_position = pos
	home = pos
	rotation.y = facing
	_yaw_goal = facing
	perched = pos.y - mission.level.ground_y(pos.x, pos.z) > 1.5
	if behavior == "assault":
		state = "combat"
		target = mission.player
		last_seen = mission.player.global_position
		seen_at = -99.0
		_pick_position()


func is_head(p: Vector3) -> bool:
	return p.y > global_position.y + (1.05 if crouch else 1.5)


func hurt(dmg: float, from: Node3D, head := false, dir := Vector3.ZERO) -> bool:
	if dead:
		return false
	if not god:
		hp -= dmg
	if from and from != self:
		_alert(from, true)
	if hp <= 0.0:
		_die(head, dir)
		return true
	# ردة فعل بشرية واضحة عند الإصابة (يهتز جذع الجندي للخلف ويضطرب تصويبه لحظياً بدل ما يوقف زي الآلي!)
	if aim_mod:
		aim_mod.flinch = 1.0
		aim_mod.flinch_dir = -1.0 if randf() < 0.5 else 1.0
	react = maxf(react, randf_range(0.18, 0.34))
	# يتفاجأ: ينكمش ويسارع لاتخاذ ساتر أقرب بدل الوقوف في العراء!
	if not perched and team == "enemy":
		_suppressed_t = maxf(_suppressed_t, randf_range(0.7, 1.3))
		if randf() < 0.65:
			hold_left = 0.0
			if not moving and not _in_cover:
				_pick_position()
	return false


func _die(head: bool, dir: Vector3) -> void:
	dead = true
	collision_layer = 0
	moving = false
	velocity = Vector3(dir.x, 0, dir.z) * 1.5
	tree.set("parameters/life/transition_request", "dead")
	aim_mod.pitch = 0.0
	aim_mod.active = false
	Models.hands(model, 0.0, 0.0)
	gun.visible = false
	if _flashlight:
		_flashlight.visible = false
	if _laser:
		_laser.visible = false
	awareness = 0.0
	mission.on_death(self, head)
	# إيقاف AnimationTree بعد انتهاء حركة السقوط (4.2ث) حتى لا تستهلك الجثث معالج التابلت!
	get_tree().create_timer(4.2).timeout.connect(func():
		if is_instance_valid(self) and tree:
			tree.active = false)
	get_tree().create_timer(45.0).timeout.connect(queue_free)


## يصير في وضع قتال ضد مصدر (صوت أو طلقة أو شافه)
func _alert(src: Node3D, know_pos: bool, propagate := true) -> void:
	if dead:
		return
	var newly_alerted := state != "combat"
	if newly_alerted:
		state = "combat"
		awareness = 1.0
		_alert_flash = 2.4
		react = randf_range(0.28, 0.58)
		early_miss = randi_range(1, 3)
		hold_left = randf_range(0.4, 1.2)
	if src and (src.get("team") != team):
		target = src
		if know_pos:
			last_seen = src.global_position
			seen_at = _now
	if newly_alerted and team == "enemy":
		if propagate and mission and mission.has_method("enemy_alerted"):
			mission.enemy_alerted(self)
		# بمجرد الإنذار: يركض فوراً لأقرب ساتر حقيقي بدل أن يقف كهدف مكشوف!
		if not perched and not moving:
			_pick_position()


## إنذار جماعي من رفيق في الفرقة (بدون تكرار البث)
func squad_alert(pos: Vector3, src: Node3D) -> void:
	if dead or team != "enemy":
		return
	var was_idle := state != "combat"
	if src and src.get("team") != team:
		target = src
	last_seen = pos
	seen_at = _now
	_alert(src if src else target, false, false)
	if was_idle and not perched:
		_pick_position()


## ردة فعل فورية عند سقوط رفيق قريب (ينكشف اللاعب ويتخذ العدو ساتراً فوراً!)
func on_comrade_killed(body_pos: Vector3, killer: Node3D) -> void:
	if dead or team != "enemy":
		return
	awareness = 1.0
	_alert_flash = 2.8
	if aim_mod:
		aim_mod.flinch = maxf(aim_mod.flinch, 0.55)
		aim_mod.flinch_dir = -1.0 if randf() < 0.5 else 1.0
	var threat_pos: Vector3 = killer.global_position if (killer != null and is_instance_valid(killer)) else body_pos
	last_seen = threat_pos
	seen_at = _now
	_alert(killer, true, false)
	if not perched:
		_pick_position()


## رد فعل ذكي على القمع الناري (رصاص يمر قربه): ينبطح خلف الساتر أو يركض فوراً لأقرب ساتر!
func on_suppressed(src: Node3D) -> void:
	if dead or team != "enemy":
		return
	if state != "combat":
		_alert(src, true, true)
	_suppressed_t = maxf(_suppressed_t, randf_range(1.3, 2.4))
	if aim_mod:
		aim_mod.flinch = maxf(aim_mod.flinch, 0.72)
		aim_mod.flinch_dir = -1.0 if randf() < 0.5 else 1.0
	if _in_cover and not moving:
		# خلف ساتر: ينبطح فوراً ويقطع رميه للحظات حتى تهدأ النار حوله
		crouch = true
		burst = 0
		burst_cd = maxf(burst_cd, randf_range(0.65, 1.35))
	elif not perched and not moving:
		# في العراء: لا يقف كجدار، يركض فوراً لأقرب ساتر!
		_pick_position()


func hear(pos: Vector3, src: Node3D) -> void:
	if state != "combat" and src.get("team") != team:
		last_seen = pos
		_alert(src, true)


# ---------------- التفكير ----------------
func _physics_process(dt: float) -> void:
	_now += dt
	if _suppressed_t > 0.0:
		_suppressed_t = maxf(0.0, _suppressed_t - dt)
	if not is_on_floor():
		velocity.y -= GRAV * dt
	if dead:
		velocity.x = move_toward(velocity.x, 0, dt * 6)
		velocity.z = move_toward(velocity.z, 0, dt * 6)
		move_and_slide()
		return
	# أثناء المشهد السينمائي الافتتاحي: لا يتحرك الأعداء ولا يكشفونك ولا يطلقون النار حتى تستلم التحكم!
	if mission and mission.player and mission.player.cinematic_lock:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		_animate(dt)
		return
	_think -= dt
	if _think <= 0.0:
		_think = 0.2
		_decide()
	_combat(dt)
	_move(dt)
	_animate(dt)


func _eye() -> Vector3:
	return global_position + Vector3.UP * (1.1 if crouch else 1.55)


func can_see(t: Node3D) -> bool:
	var to := t.global_position + Vector3.UP * 1.2
	var from := _eye()
	if from.distance_to(to) > SIGHT:
		return false
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func can_see_pos(pos: Vector3) -> bool:
	var to := pos + Vector3.UP * 0.45
	var from := _eye()
	if from.distance_to(to) > 22.0:
		return false
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _decide() -> void:
	# توفير معالج التابلت: الجنود البعيدون (>38م) على الجوال لا يحتاجون حساب IK وAimModifier في كل إطار!
	if Game.mobile and mission and mission.player:
		var near_p := global_position.distance_to(mission.player.global_position) < 38.0
		if aim_mod:
			aim_mod.active = near_p
		var sk := model.find_child("Skeleton3D", true, false) as Skeleton3D
		if sk:
			var ikl := sk.get_node_or_null("IKL") as SkeletonModifier3D
			if ikl:
				ikl.active = near_p
	if _alert_flash > 0.0:
		_alert_flash = maxf(0.0, _alert_flash - 0.2)
	# أقرب هدف ظاهر مع نظام التسلل والكشف التدريجي (؟ أصفر -> ! أحمر) مثل ألعاب البلايستيشن
	var best: Node3D = null
	var best_d := 1e9
	var is_stealth_m: bool = mission != null and mission.data.get("stealth", false)
	for t in mission.targets_for(team):
		# في مهام التسلل: الحلفاء لا يطلقون النار على أعداء غافلين حتى لا يفضحوا تسللك الصامت (إلا لو أمرتهم بالهجوم!)
		if is_stealth_m and team != "enemy" and squad_order != "attack" and t.get("state") != "combat":
			continue
		var d := global_position.distance_to(t.global_position)
		var eff_sight := SIGHT
		var tm_s: String = str(mission.data.get("time", "")) if mission and mission.data else ""
		if state != "combat":
			if is_stealth_m:
				eff_sight = 19.0 if t.get("crouch") else 32.0
			elif tm_s in ["night", "storm"]:
				eff_sight = 24.0 if t.get("crouch") else 38.0
			else:
				eff_sight = 28.0 if t.get("crouch") else 46.0
		if d > eff_sight:
			continue
		# في وضع الحراسة والتسلل: مجال رؤية أمامي فقط، واللاعب من الخلف (منحنياً) لا يُكشف أبداً حتى مسافة الاغتيال!
		if state != "combat":
			var f := -global_basis.z
			var to: Vector3 = (t.global_position - global_position).normalized()
			var facing_dot := f.dot(to)
			var close_sense := 1.6 if t.get("crouch") else 4.5
			if d > close_sense and facing_dot < cos(deg_to_rad(55.0 if is_stealth_m else 65.0)):
				continue
		if t == mission.player:
			d *= 0.8
		if d < best_d and can_see(t):
			best_d = d
			best = t
	var was := visible_now
	if team == "enemy" and state != "combat":
		if best != null:
			# تدرج الشك (awareness): كلما كان اللاعب أقرب أو واقفاً يمتلئ المؤشر أسرع!
			var rate := 0.55 if not is_stealth_m else (0.28 if best.get("crouch") else 0.52)
			rate *= clampf(22.0 / maxf(best_d, 4.0), 0.55, 2.4)
			awareness = minf(1.0, awareness + 0.2 * rate)
			# العدو يلتفت للتحقق من الاتجاه المشبوه بمجرد ما يبدأ يشك!
			var look_d := best.global_position - global_position
			_yaw_goal = atan2(-look_d.x, -look_d.z)
			if awareness >= 1.0:
				visible_now = true
				_alert(best, true)
				target = best
				last_seen = best.global_position
				seen_at = _now
				react = maxf(react, randf_range(0.28, 0.50))
			else:
				visible_now = false
		else:
			awareness = maxf(0.0, awareness - 0.08)
			visible_now = false
		if state != "combat":
			_idle_think()
			return
	visible_now = best != null
	if best:
		if state != "combat":
			_alert(best, true)
		target = best
		last_seen = best.global_position
		seen_at = _now
		if not was:
			react = maxf(react, randf_range(0.3, 0.55))
	if team != "enemy":
		_ally_think()
		return
	if state == "idle":
		_idle_think()
		return
	# قتال: نتحرك لموقع جديد إذا خلص وقت الثبات أو ما نشوف الهدف من زمان
	# وإذا اللاعب مختبئ خلف ساتر لم نعد نراه: قد يرمي العدو قنبلة تكتيكية لإخراجه!
	if state == "combat" and not visible_now and target == mission.player and not moving and reload_left <= 0.0 and _suppressed_t <= 0.0:
		if _now - seen_at > 2.2 and _now - seen_at < 9.5 and _now - _last_nade_check > 3.5:
			_last_nade_check = _now
			var dp := global_position.distance_to(last_seen)
			if dp > 10.0 and dp < 28.0 and randf() < 0.42 and mission.can_enemy_throw_grenade():
				tree.set("parameters/throw/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
				var from_g := _eye() + (-global_basis.z) * 0.45 + Vector3.UP * 0.25
				mission.enemy_throw_grenade(from_g, last_seen, self)
				hold_left = maxf(hold_left, 2.2)
				return
	if perched:
		return
	if not moving:
		hold_left -= 0.2
		if hold_left <= 0.0 or (_now - seen_at > 3.2 and not visible_now):
			_pick_position()


func _idle_think() -> void:
	# فحص ذكي: إذا شاهد الحارس جثة أحد رفاقه على الأرض (خلال 15م) ينكشف أمر اللاعب فوراً!
	if team == "enemy" and mission and not mission.dead_bodies.is_empty():
		var f := -global_basis.z
		for b in mission.dead_bodies:
			var bp: Vector3 = b[0]
			var bd := global_position.distance_to(bp)
			if bd < 15.0:
				var to_b := (bp - global_position).normalized()
				if (bd < 4.5 or f.dot(to_b) > 0.22) and can_see_pos(bp):
					on_comrade_killed(bp, mission.player)
					mission.on_body_discovered(self, bp)
					return
	if behavior == "patrol" and not perched:
		if not moving:
			hold_left -= 0.2
			if hold_left <= 0.0:
				var p := home + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))
				_go(p, false)
				hold_left = randf_range(2.0, 5.0)
	else:
		_look_timer -= 0.2
		if _look_timer <= 0.0:
			_look_timer = randf_range(2.5, 5.0)
			_yaw_goal = rotation.y + randf_range(-1.2, 1.2)


## تنفيذ أمر تكتيكي فوري من اللاعب (اتبعني / انشرهم هنا / هجوم وتغطية / اثبت مكانك)
func set_order(ord: String, pos: Vector3, slot: int) -> void:
	if dead or team == "enemy":
		return
	squad_order = ord
	_order_slot = slot
	accuracy = 0.62 if ord == "attack" else 0.48
	match ord:
		"hold":
			order_pos = global_position
			moving = false
			crouch = true
		"deploy":
			order_pos = pos
			var dest := _compute_deploy_spot(pos, slot)
			crouch = false
			_go(dest, true)
		"attack":
			order_pos = pos
			crouch = false
			hold_left = 0.0
			_ally_attack_move()
		_:
			squad_order = "follow"
			order_pos = Vector3.ZERO
			crouch = false


func _compute_deploy_spot(center: Vector3, slot: int) -> Vector3:
	var fwd := Vector3(center.x - mission.player.global_position.x, 0.0, center.z - mission.player.global_position.z)
	if fwd.length() < 0.5:
		fwd = -mission.player.global_basis.z
		fwd.y = 0.0
	fwd = fwd.normalized()
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	# توزيع تكتيكي على شكل قوس متباعد (المنتصف، الجناح الأيسر، الجناح الأيمن، المؤخرة)
	var slots: Array[Vector2] = [
		Vector2(0.0, -1.2),
		Vector2(-5.4, 1.4),
		Vector2(5.4, 1.4),
		Vector2(-3.2, 4.6),
		Vector2(3.2, 4.6),
	]
	var off := slots[slot % slots.size()]
	var want := center + right * off.x + fwd * off.y
	want.y = mission.level.ground_y(want.x, want.z)
	# إذا فيه غطاء حقيقي (أكياس رمل/جدار/صخور/حاوية) قريب من خانة الجندي خلال 6.5م يتمركز خلفه تلقائياً!
	var best_cov := want
	var best_d := 6.5
	for c in mission.level.cover:
		var cp: Vector3 = c[0]
		var cd := Vector2(cp.x - want.x, cp.z - want.z).length()
		if cd < best_d and not mission.ally_spot_taken(cp, self):
			best_d = cd
			best_cov = cp
	return best_cov


func _ally_attack_move() -> void:
	var en_list: Array = mission.enemies()
	if en_list.is_empty():
		return
	var nearest: Node3D = en_list[0]
	var best_d := global_position.distance_to(nearest.global_position)
	for e in en_list:
		var ed := global_position.distance_to(e.global_position)
		if ed < best_d:
			best_d = ed
			nearest = e
	var tgt := nearest.global_position
	var to_t := Vector3(tgt.x - global_position.x, 0.0, tgt.z - global_position.z)
	if to_t.length() < 12.0:
		moving = false
		return
	var fwd := to_t.normalized()
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var flank := (float(_order_slot % 3) - 1.0) * 5.0
	var want := global_position + fwd * minf(16.0, to_t.length() - 10.0) + right * flank
	want.y = mission.level.ground_y(want.x, want.z)
	# اختيار أقرب غطاء في اتجاه العدو
	var best_p := want
	var best_s := 9.0
	for c in mission.level.cover:
		var cp: Vector3 = c[0]
		var cd := Vector2(cp.x - want.x, cp.z - want.z).length()
		if cd < best_s and not mission.ally_spot_taken(cp, self):
			best_s = cd
			best_p = cp
	_go(best_p, true)
	hold_left = randf_range(2.2, 4.2)


func _ally_think() -> void:
	var p: Node3D = mission.player
	var idx: int = maxi(0, mission.allies.find(self))
	match squad_order:
		"hold":
			moving = false
			crouch = true
			if not visible_now:
				target = null
		"deploy":
			var d_ord := Vector2(global_position.x - move_to.x, global_position.z - move_to.z).length()
			if not moving and d_ord > 2.2:
				_go(move_to, d_ord > 5.0)
			crouch = not moving
			if not visible_now:
				target = null
		"attack":
			if not moving:
				hold_left -= 0.2
				if hold_left <= 0.0 or not visible_now:
					_ally_attack_move()
			crouch = not moving and visible_now and burst <= 0
			if not visible_now:
				target = null
		_:
			var offsets: Array[Vector3] = [Vector3(2.2, 0, 2.8), Vector3(-2.4, 0, 3.0), Vector3(4.2, 0, 4.4), Vector3(-4.2, 0, 4.4)]
			var behind: Vector3 = p.global_position + p.global_basis * offsets[idx % offsets.size()]
			var d := global_position.distance_to(behind)
			if d > 4.2 or (moving and d > 1.5):
				_go(behind, d > 7.5)
			elif moving and d <= 1.5:
				moving = false
			if not visible_now:
				target = null
			crouch = mission.player.crouch and not moving


## يختار غطا تكتيكي حقيقي: يأخذ سواتر (أكياس رمل/جدران/صخور/بيوت)، والمُلتف (flanker) يلتف من الأجنحة!
func _pick_position() -> void:
	var tgt := last_seen if target else home
	var here := global_position
	var to_tgt := Vector3(tgt.x - here.x, 0.0, tgt.z - here.z)
	var cur_d := to_tgt.length()
	var dir_t := to_tgt.normalized() if cur_d > 0.5 else -global_basis.z
	var right_t := Vector3(-dir_t.z, 0.0, dir_t.x)
	var want := maxf(11.0, cur_d - randf_range(8.0, 18.0)) if (behavior == "assault" or tactical_role == "flanker") else clampf(cur_d, 14.0, 32.0)
	var max_travel := 36.0 if (behavior == "assault" or tactical_role == "flanker") else 26.0
	var flank_anchor := tgt - dir_t * want + right_t * (_flank_side * 13.5)
	var best = null
	var best_s := 1e9
	for c in mission.level.cover:
		var cp: Vector3 = c[0]
		var travel := cp.distance_to(here)
		if travel < 1.6 or travel > max_travel:
			continue
		if behavior != "assault" and tactical_role != "flanker" and cp.distance_to(home) > 26.0:
			continue
		var to_t := Vector3(tgt.x - cp.x, 0, tgt.z - cp.z)
		if to_t.length() < 7.5:
			continue
		var faces: float = (c[1] as Vector3).dot(to_t.normalized())
		if faces < 0.20:
			continue
		if mission.cover_taken(cp, self):
			continue
		var s := absf(to_t.length() - want) + travel * 0.28 - faces * 6.5 + randf() * 3.2
		# الملتف يفضل السواتر الجانبية للالتفاف على اللاعب بدل التقدم وجهاً لوجه!
		if tactical_role == "flanker":
			s += Vector2(cp.x - flank_anchor.x, cp.z - flank_anchor.z).length() * 0.42
		if s < best_s:
			best_s = s
			best = cp
	_in_cover = (best != null)
	if best == null:
		# لو لم يوجد ساتر قريب: حركة التفاف جانبية ذكية بدل الوقوف كجدار!
		var side := right_t * (_flank_side * randf_range(5.0, 9.5))
		best = here + side + (dir_t * 6.0 if (behavior == "assault" or tactical_role == "flanker") and cur_d > 14.0 else Vector3.ZERO)
	_go(best, true)
	hold_left = randf_range(2.6, 5.2) if tactical_role == "flanker" else randf_range(3.5, 6.8)


func _go(p: Vector3, run: bool) -> void:
	move_to = p
	moving = true
	running = run
	agent.target_position = p


# ---------------- الحركة ----------------
func _move(dt: float) -> void:
	var want := Vector3.ZERO
	if moving:
		var next := move_to
		if NavigationServer3D.map_get_iteration_id(agent.get_navigation_map()) > 0:
			next = agent.get_next_path_position()
		var to := Vector3(next.x - global_position.x, 0, next.z - global_position.z)
		var left := Vector2(move_to.x - global_position.x, move_to.z - global_position.z).length()
		if left < 1.0 or agent.is_navigation_finished():
			moving = false
		elif to.length() > 0.05:
			want = to.normalized() * (RUN if running else WALK)
	var acc := 10.0
	velocity.x = move_toward(velocity.x, want.x, acc * dt * 4.0)
	velocity.z = move_toward(velocity.z, want.z, acc * dt * 4.0)
	if perched:
		velocity.x = 0.0
		velocity.z = 0.0
	move_and_slide()
	# شبكة أمان مطلقة للجنود: يمنع سقوط أي عدو تحت الخريطة أو خارج الساحة فتعلق المهمة!
	if mission and mission.level:
		var floor_h: float = mission.level.ground_y(global_position.x, global_position.z)
		if global_position.y < floor_h - 1.5 or Vector2(global_position.x, global_position.z).length() > 195.0:
			_void_rescues += 1
			if _void_rescues <= 3:
				var safe_p := Vector2(global_position.x, global_position.z).limit_length(160.0)
				# نزيح الجندي قليلاً نحو المركز لتفادي الصخرة/العائق الذي أوقعه
				safe_p = safe_p.lerp(Vector2.ZERO, 0.12)
				global_position = Vector3(safe_p.x, mission.level.ground_y(safe_p.x, safe_p.y) + 0.55, safe_p.y)
				velocity = Vector3.ZERO
			elif team == "enemy":
				_die(false, Vector3.ZERO)
				return
	# الاتجاه: للهدف وقت القتال، وإلا لاتجاه المشي
	var face := _yaw_goal
	if state == "combat" and target and (visible_now or not moving):
		var d := last_seen - global_position
		face = atan2(-d.x, -d.z)
	elif want.length() > 0.1:
		face = atan2(-want.x, -want.z)
	elif team != "enemy" and target == null:
		if squad_order == "follow":
			face = mission.player.rotation.y
		else:
			var ens: Array = mission.enemies()
			if not ens.is_empty():
				var ne: Node3D = ens[0]
				var nd := global_position.distance_to(ne.global_position)
				for e in ens:
					var dd := global_position.distance_to(e.global_position)
					if dd < nd:
						nd = dd
						ne = e
				var ed := ne.global_position - global_position
				face = atan2(-ed.x, -ed.z)
			else:
				face = mission.player.rotation.y
	rotation.y = lerp_angle(rotation.y, face, minf(1.0, dt * (8.0 if visible_now else 4.0)))
	# الانحناء التكتيكي خلف الساتر: ينبطح عند القمع الناري أو التعشيق أو بين الصليات، ويطل للحظات ليطلق النار ثم يعود للساتر!
	if team == "enemy":
		var duck_for_cover := _suppressed_t > 0.0 or reload_left > 0.0 or (burst <= 0 and burst_cd > 0.18) or not visible_now
		crouch = state == "combat" and not moving and not perched and (_in_cover or _suppressed_t > 0.0 or reload_left > 0.0) and duck_for_cover
	shape.height = move_toward(shape.height, 1.25 if crouch else 1.8, dt * 3.8)
	col.position.y = shape.height / 2.0


func _animate(dt: float) -> void:
	var local_v := global_basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
	var hv := Vector2(velocity.x, velocity.z).length()
	var st := "stand"
	if crouch:
		st = "crouch_walk" if hv > 0.35 else "crouch"
	if tree.get("parameters/loco/current_state") != st:
		tree.set("parameters/loco/transition_request", st)
	var target_blend := Vector2(clampf(local_v.x / WALK, -1.0, 1.0), clampf(-local_v.z / WALK, -1.0, 1.90))
	_blend_mv = _blend_mv.lerp(target_blend, minf(1.0, dt * 8.5))
	tree.set("parameters/move/blend_position", _blend_mv)
	if st == "crouch_walk":
		tree.set("parameters/speed/scale", clampf(hv / 1.75, 0.70, 1.25))
	elif st == "stand" and hv > 0.25:
		tree.set("parameters/speed/scale", clampf(hv / (4.35 if hv > 3.1 else 2.15), 0.75, 1.25))
	else:
		tree.set("parameters/speed/scale", 1.0)
	_kick = move_toward(_kick, 0.0, dt * 10.0)
	if target and state == "combat":
		var d := target.global_position - global_position
		aim_mod.pitch = -atan2(d.y, Vector2(d.x, d.z).length())
	else:
		aim_mod.pitch = lerpf(aim_mod.pitch, 0.0, minf(1.0, dt * 6.0))
	aim_mod.lean = lerpf(aim_mod.lean, clampf(-local_v.x / WALK, -1.0, 1.0) * 0.07, minf(1.0, dt * 8.0))
	aim_mod.recoil = _kick * 0.065


# ---------------- الإطلاق ----------------
func _combat(dt: float) -> void:
	if reload_left > 0.0:
		reload_left -= dt
		if reload_left <= 0.0:
			mag = 30
			Models.set_gun_mag(gun, true)
			Models.held_mag(model, "", false)
			Models.hands(model, 1.0, 1.0)
		return
	if react > 0.0:
		react -= dt
		return
	burst_cd -= dt
	# تحت القمع الناري خلف الساتر: يظل منخفضاً ولا يطل برأسه حتى تهدأ النيران حوله!
	if team == "enemy" and _suppressed_t > 0.45 and _in_cover and not moving:
		burst = 0
		return
	if target == null or not visible_now or (moving and team == "enemy") or state != "combat":
		burst = 0
		return
	if not is_instance_valid(target) or target.get("dead"):
		target = null
		return
	if burst <= 0:
		if burst_cd <= 0.0:
			burst = randi_range(3, 5) if team == "enemy" else randi_range(2, 4)
			shot_cd = 0.0
		return
	shot_cd -= dt
	if shot_cd > 0.0:
		return
	shot_cd = randf_range(0.1, 0.14)
	burst -= 1
	if burst <= 0:
		burst_cd = randf_range(0.7, 1.6) if team == "enemy" else randf_range(0.5, 1.1)
	mag -= 1
	if mag <= 0:
		reload_left = 2.2
		tree.set("parameters/reload_speed/scale", 3.70 / 2.2)
		tree.set("parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		Models.hands(model, 0.0, 1.0)
		var g_kind := "sniper" if archetype == "sniper" else "rifle"
		Models.set_gun_mag(gun, false)
		Models.held_mag(model, g_kind, true)
		if mission and gun:
			mission.drop_mag(g_kind, Models.mag_world_pos(gun, g_kind), gun.global_basis, velocity)
	_shoot()


func _shoot() -> void:
	var mz := gun.find_child("muzzle", true, false) as Node3D
	var from: Vector3 = mz.global_position if mz else _eye()
	var low: bool = target.get("crouch") and not target.get("peeking")
	var aim := target.global_position + Vector3.UP * (0.9 if low else 1.25)
	var d := from.distance_to(aim)
	var p := lerpf(0.52, 0.14, clampf((d - 8.0) / 55.0, 0.0, 1.0)) * accuracy
	if low:
		p *= 0.45
	elif target.get("peeking"):
		p *= 0.7
	var tv: Vector3 = target.get("velocity") if target.get("velocity") != null else Vector3.ZERO
	if Vector2(tv.x, tv.z).length() > 4.0:
		p *= 0.65
	if early_miss > 0:
		early_miss -= 1
		p = 0.0
	var hit := randf() < p
	var end := aim
	if hit:
		if team == "enemy":
			target.hurt(randf_range(10.0, 14.0), self)
		else:
			target.hurt(randf_range(14.0, 20.0), self) # الحليف: إسناد، مو هو اللي يخلّص المعركة
	else:
		var miss := Vector3(randf_range(-1, 1), randf_range(-0.6, 1.0), randf_range(-1, 1)).normalized() * randf_range(0.5, 1.6)
		end = aim + miss + (aim - from).normalized() * 6.0
		# صوت صفير رصاصة أسرع من الصوت لما تمر الطلقة جنب رأس اللاعب!
		if team == "enemy" and target == mission.player and randf() < 0.45:
			Sfx.play(mission, Sfx.whiz(), null, -12.0, randf_range(0.88, 1.15))
	mission.tracer(from, end, false)
	mission.flash(from, (end - from).normalized(), false)
	_kick = 1.0
	Sfx.play(mission, Sfx.far_gun(), from, -8.0, randf_range(0.9, 1.05), 14.0)
	if team != "enemy":
		mission.noise(global_position, 40.0, self)
