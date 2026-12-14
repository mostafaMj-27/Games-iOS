class_name SpyGuard
extends CharacterBody3D

signal guard_alerted(guard: SpyGuard, target_pos: Vector3)
signal guard_shot_player(damage: float)
signal body_discovered(guard: SpyGuard, pos: Vector3)

enum State { PATROL, SUSPICIOUS, SEARCH, ALERT, UNCONSCIOUS, DEAD }

const GRAVITY := 22.0

var state: State = State.PATROL
var role_tag: String = "merc"
var has_rfid_card: bool = false
var rfid_cloned: bool = false

var patrol_points: Array[Vector3] = []
var patrol_idx: int = 0
var wait_timer: float = 0.0
var investigate_pos: Vector3 = Vector3.ZERO
var search_timer: float = 0.0

var suspicion: float = 0.0
var hp: float = 100.0
var fire_cd: float = 0.0
var yaw: float = 0.0
var hidden_in_shadow: bool = false
var is_carried: bool = false

var visual: Node3D
var anim_tree: AnimationTree
var aim_mod: SkeletonModifier3D
var flash_mount: Node3D
var flash_beam: MeshInstance3D
var status_dot: MeshInstance3D
var col_shape: CollisionShape3D
var sfx: SpySfx

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2

	col_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.72
	col_shape.shape = cap
	col_shape.position = Vector3(0, 0.86, 0)
	add_child(col_shape)

	# الشخصية البشرية الحقيقية (بدون IK للحراس لتخفيف الحمل على معالج التابلت وضمان 60 FPS)
	var w_name := "pistol" if role_tag == "officer" else "rifle"
	visual = SpyModels.build_operative(role_tag, w_name, false, false)
	add_child(visual)
	anim_tree = visual.find_child("Tree", true, false) as AnimationTree
	aim_mod = visual.find_child("Aim", true, false) as SkeletonModifier3D
	if aim_mod:
		aim_mod.is_pistol = (w_name == "pistol")

	# كشاف الحارس بمخروط ضوء حجمي خفيف وسريع على GPU الموبايل
	flash_mount = Node3D.new()
	flash_mount.position = Vector3(0.20, 1.38, -0.32)
	add_child(flash_mount)

	flash_beam = SpyModels.build_light_beam(0.08, 1.45, 7.6, Color(0.85, 0.94, 1.0, 0.16))
	flash_beam.rotation_degrees.x = 90.0
	flash_beam.position = Vector3(0.0, 0.0, -3.85)
	flash_mount.add_child(flash_beam)

	status_dot = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.085
	sm.height = 0.17
	status_dot.mesh = sm
	status_dot.position = Vector3(0, 2.08, 0)
	status_dot.visible = false
	add_child(status_dot)

func setup_guard(points: Array[Vector3], start_yaw: float, role: String, rfid: bool, sfx_ref: SpySfx) -> void:
	role_tag = role
	has_rfid_card = rfid
	sfx = sfx_ref
	patrol_points = points
	if points.size() > 0:
		position = points[0]
	yaw = start_yaw
	rotation.y = yaw

func is_active() -> bool:
	return state != State.UNCONSCIOUS and state != State.DEAD

func is_incapacitated() -> bool:
	return state == State.UNCONSCIOUS or state == State.DEAD

func hear_noise(pos: Vector3, radius: float, kind: String) -> void:
	if not is_active():
		return
	var dist := global_position.distance_to(pos)
	if dist > radius:
		return
	investigate_pos = pos
	if kind == "coin" or kind == "step" or kind == "shot":
		if state == State.PATROL:
			state = State.SUSPICIOUS
			suspicion = maxf(suspicion, 0.45)
			search_timer = 9.0
		elif state == State.SUSPICIOUS or state == State.SEARCH:
			search_timer = 10.0

func alert_to_position(pos: Vector3) -> void:
	if not is_active():
		return
	investigate_pos = pos
	suspicion = 1.0
	state = State.ALERT
	search_timer = 14.0

func take_hit(damage: float, lethal: bool, attacker_pos: Vector3) -> bool:
	if not is_active():
		return false
	if not lethal:
		knock_out(false)
		return false
	hp -= damage
	if aim_mod:
		aim_mod.flinch = 0.9
		aim_mod.flinch_dir = 1.0
	if hp <= 0.0:
		knock_out(true)
		return true
	alert_to_position(attacker_pos)
	guard_alerted.emit(self, attacker_pos)
	return false

func knock_out(lethal: bool) -> void:
	state = State.DEAD if lethal else State.UNCONSCIOUS
	suspicion = 0.0
	flash_mount.visible = false
	status_dot.visible = false
	collision_layer = 0
	collision_mask = 1
	var gun := visual.find_child("Gun", true, false) as Node3D
	if gun:
		gun.visible = false
	if anim_tree:
		anim_tree.set("parameters/life/transition_request", "dead")
	else:
		visual.position = Vector3(0, 0.16, 0)
		visual.rotation_degrees = Vector3(-86.0, 0, 12.0)

func set_carried(carried: bool) -> void:
	is_carried = carried
	if carried:
		# وضعية واقعية على الظهر خلف الكتفين (الخصر ملتصق بالظهر وتحت مستوى الرأس تماماً)
		if anim_tree:
			anim_tree.set("parameters/life/transition_request", "alive")
			anim_tree.set("parameters/loco/transition_request", "crouch")
		# تدوير الجسم عرضياً 72° مع تعويض طول الخصر (0.92م) ليكون الوسط على الظهر مباشرة
		visual.rotation_degrees = Vector3(14.0, 0.0, 72.0)
		visual.position = Vector3(0.84, -0.26, 0.0)
	else:
		# استلقاء طبيعي على الأرض عند الإنزال
		visual.position = Vector3.ZERO
		visual.rotation_degrees = Vector3.ZERO
		if anim_tree:
			anim_tree.set("parameters/life/transition_request", "dead")

func tick_ai(delta: float, player: SpyPlayer, other_guards: Array, light_sources: Array) -> void:
	if not is_active():
		if is_carried:
			hidden_in_shadow = true
		else:
			hidden_in_shadow = _compute_light_at(global_position, light_sources) < 0.42
		return

	fire_cd = maxf(0.0, fire_cd - delta)

	var sees_player := _can_see_point(player.global_position + Vector3(0, 0.9 if player.is_crouching else 1.35, 0), player.light_exposure, player.is_crouching)
	if sees_player:
		var dist := global_position.distance_to(player.global_position)
		# نظام التنكّر الواقعي: إذا كان اللاعب متنكراً ومخفياً سلاحه ولا يحمل جثة، الحراس العاديون لا يشكّون به
		var disguise_safe := player.disguised and not player.is_aiming and player.dragged_guard == null and state != State.ALERT
		if disguise_safe and role_tag != "officer":
			suspicion = maxf(0.0, suspicion - delta * 0.18)
		else:
			var rate := lerpf(1.4, 0.25, clampf(dist / 17.0, 0.0, 1.0)) * (0.45 + player.light_exposure * 0.95)
			if disguise_safe and role_tag == "officer":
				rate *= 0.72 if dist < 9.5 else 0.0
			if rate > 0.0:
				suspicion = minf(1.0, suspicion + rate * delta)
				investigate_pos = player.global_position
				if suspicion >= 1.0:
					if state != State.ALERT:
						state = State.ALERT
						search_timer = 14.0
						player.break_disguise()
						if sfx:
							sfx.play("alert", -4.0)
						guard_alerted.emit(self, player.global_position)
				elif suspicion >= 0.28 and state == State.PATROL:
					state = State.SUSPICIOUS
					search_timer = 9.0
	else:
		if state == State.ALERT:
			search_timer -= delta
			if search_timer <= 0.0:
				state = State.SEARCH
				search_timer = 10.0
		elif state == State.SUSPICIOUS or state == State.SEARCH:
			suspicion = maxf(0.0, suspicion - delta * 0.14)
			search_timer -= delta
			if search_timer <= 0.0 and suspicion <= 0.05:
				state = State.PATROL
		else:
			suspicion = maxf(0.0, suspicion - delta * 0.22)

	if state == State.PATROL or state == State.SUSPICIOUS:
		for g in other_guards:
			if g == self or not g.is_incapacitated() or g.hidden_in_shadow:
				continue
			if global_position.distance_to(g.global_position) < 9.5:
				if _can_see_point(g.global_position + Vector3(0, 0.3, 0), 0.85, false):
					investigate_pos = g.global_position
					state = State.SEARCH
					suspicion = maxf(suspicion, 0.72)
					search_timer = 12.0
					body_discovered.emit(self, g.global_position)
					break

	var move_target := global_position
	var move_speed := 0.0
	match state:
		State.PATROL:
			if patrol_points.size() > 1:
				var pt := patrol_points[patrol_idx]
				if global_position.distance_to(pt) < 0.75:
					wait_timer += delta
					if wait_timer > 2.2:
						wait_timer = 0.0
						patrol_idx = (patrol_idx + 1) % patrol_points.size()
				else:
					move_target = pt
					move_speed = 1.65
		State.SUSPICIOUS:
			if global_position.distance_to(investigate_pos) > 1.35:
				move_target = investigate_pos
				move_speed = 2.15
		State.SEARCH:
			if global_position.distance_to(investigate_pos) > 1.5:
				move_target = investigate_pos
				move_speed = 2.55
			else:
				yaw += sin(search_timer * 1.8) * delta * 1.2
		State.ALERT:
			var to_p := player.global_position - global_position
			to_p.y = 0.0
			if to_p.length() > 0.1:
				yaw = lerp_angle(yaw, atan2(-to_p.x, -to_p.z), minf(1.0, delta * 9.0))
			if sees_player:
				if to_p.length() > 10.5:
					move_target = player.global_position
					move_speed = 3.1
				if fire_cd <= 0.0:
					fire_cd = randf_range(0.75, 1.15)
					if sfx:
						sfx.play("guard_shot", -4.0)
					var hit_chance := clampf(0.76 - to_p.length() * 0.025, 0.26, 0.76)
					if player.is_crouching:
						hit_chance *= 0.8
					if randf() < hit_chance:
						guard_shot_player.emit(28.0)
			else:
				if global_position.distance_to(investigate_pos) > 1.2:
					move_target = investigate_pos
					move_speed = 3.35

	var dir := move_target - global_position
	dir.y = 0.0
	if move_speed > 0.05 and dir.length() > 0.15:
		dir = dir.normalized()
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
		yaw = lerp_angle(yaw, atan2(-dir.x, -dir.z), minf(1.0, delta * 7.5))
	else:
		velocity.x = lerpf(velocity.x, 0.0, minf(1.0, delta * 10.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(1.0, delta * 10.0))

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	rotation.y = yaw

	var spd := Vector2(velocity.x, velocity.z).length()
	if anim_tree:
		anim_tree.set("parameters/loco/transition_request", "stand")
		anim_tree.set("parameters/move/blend_position", Vector2(0.0, clampf(spd / 2.2, 0.0, 1.55)))
		anim_tree.set("parameters/aim_upper/blend_amount", 0.9 if state == State.ALERT else 0.0)
	if aim_mod:
		aim_mod.weapon_align = 0.9 if state == State.ALERT else 0.0

	_update_visual_indicators()

func _update_visual_indicators() -> void:
	var bm := flash_beam.material_override as ShaderMaterial
	if state == State.ALERT:
		if bm: bm.set_shader_parameter("beam_color", Color(1.0, 0.24, 0.20, 0.26))
		status_dot.visible = true
		status_dot.material_override = SpyModels.make_flat_mat("dot_red", Color(1.0, 0.2, 0.2), 0.2, 0.0, Color(1.0, 0.2, 0.2), 3.4)
	elif state == State.SUSPICIOUS or state == State.SEARCH or suspicion > 0.18:
		if bm: bm.set_shader_parameter("beam_color", Color(1.0, 0.78, 0.26, 0.21))
		status_dot.visible = true
		status_dot.material_override = SpyModels.make_flat_mat("dot_amb", Color(1.0, 0.78, 0.2), 0.2, 0.0, Color(1.0, 0.78, 0.2), 2.8)
	else:
		if bm: bm.set_shader_parameter("beam_color", Color(0.84, 0.93, 1.0, 0.16))
		status_dot.visible = has_rfid_card and not rfid_cloned
		if status_dot.visible:
			status_dot.material_override = SpyModels.make_flat_mat("dot_rfid", Color(0.2, 0.85, 1.0), 0.2, 0.0, Color(0.2, 0.85, 1.0), 3.0)

func _can_see_point(target_pt: Vector3, light_exp: float, crouching: bool) -> bool:
	var eye := global_position + Vector3(0, 1.52, 0)
	var to_t := target_pt - eye
	var dist := to_t.length()
	var max_range := 16.5 * (0.42 + light_exp * 0.65)
	if crouching:
		max_range *= 0.82
	if dist > max_range:
		return false

	var fwd := -global_transform.basis.z.normalized()
	var dir := to_t / maxf(0.001, dist)
	var cos_ang := fwd.dot(dir)
	var fov_cos := 0.42 if dist < 4.5 else 0.62
	if cos_ang < fov_cos:
		return false

	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(eye, target_pt, 1)
	var hit := space.intersect_ray(q)
	return hit.is_empty()

static func _compute_light_at(pos: Vector3, light_sources: Array) -> float:
	var exp_val := 0.14
	for ls in light_sources:
		var d := pos.distance_to(ls["pos"])
		var r: float = ls["radius"]
		if d < r:
			exp_val = maxf(exp_val, 1.0 - (d / r) * 0.85)
	return clampf(exp_val, 0.1, 1.0)
