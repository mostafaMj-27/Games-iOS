class_name SpyPlayer
extends CharacterBody3D

signal noise_emitted(pos: Vector3, radius: float, kind: String)
signal shot_fired(origin: Vector3, dir: Vector3, non_lethal: bool)
signal jammer_pulse(pos: Vector3, radius: float)
signal player_died()

const GRAVITY := 22.0
const WALK_SPEED := 3.7
const CROUCH_SPEED := 2.25
const SPRINT_SPEED := 5.9
const DRAG_SPEED := 1.85
const HIP_FOV := 68.0
const ADS_FOV := 52.0
const FP_HIP_POS := Vector3(0.16, -0.17, -0.42)
const FP_ADS_POS := Vector3(0.0, -0.079, -0.27)

var yaw: float = 0.0
var pitch: float = -0.16

var is_crouching: bool = true
var is_sprinting: bool = false
var is_aiming: bool = false
var aim_t: float = 0.0
var _in_ads_fp: bool = false
var _kick: float = 0.0
var non_lethal_mode: bool = false

var hp: float = 100.0
var max_hp: float = 100.0
var ammo_mag: int = 10
var ammo_mag_size: int = 10
var ammo_reserve: int = 20
var medkits: int = 2
var coins: int = 5
var jammer_cooldown: float = 0.0
var fire_cooldown: float = 0.0
var heal_timer: float = 0.0
var hit_flash: float = 0.0

var light_exposure: float = 0.2
var disguised: bool = false
var disguise_name: String = ""
var dragged_guard: SpyGuard = null
var _carry_bob: float = 0.0
var _pickup_dip: float = 0.0

var touch_move: Vector2 = Vector2.ZERO
var _step_timer: float = 0.0
var _recoil: float = 0.0

var visual: Node3D
var gun_node: Node3D
var vm: Node3D
var anim_tree: AnimationTree
var aim_mod: SkeletonModifier3D
var cam_pivot: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D
var col_shape: CollisionShape3D
var rain_fx: GPUParticles3D
var muzzle_light: OmniLight3D
var _muzzle_timer: float = 0.0
var sfx: SpySfx

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4

	col_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.72
	col_shape.shape = cap
	col_shape.position = Vector3(0, 0.86, 0)
	add_child(col_shape)

	# الشخصية البشرية ثلاثية الأبعاد الحقيقية على الطبقة 2 حتى تختفي تلقائياً عند فتح تصويب المنظور الأول
	visual = SpyModels.build_operative("player", "pistol", true, true)
	for mi in visual.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 2
	add_child(visual)
	gun_node = visual.find_child("Gun", true, false) as Node3D
	anim_tree = visual.find_child("Tree", true, false) as AnimationTree
	aim_mod = visual.find_child("Aim", true, false) as SkeletonModifier3D
	if aim_mod:
		aim_mod.is_pistol = true

	muzzle_light = OmniLight3D.new()
	muzzle_light.position = Vector3(0.28, 1.38, -0.75)
	muzzle_light.light_color = Color(0.55, 0.82, 1.0)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 4.5
	visual.add_child(muzzle_light)

	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3(0.0, 1.52, 0.0)
	add_child(cam_pivot)

	spring_arm = SpringArm3D.new()
	spring_arm.collision_mask = 1
	spring_arm.spring_length = 2.45
	spring_arm.margin = 0.22
	cam_pivot.add_child(spring_arm)

	camera = Camera3D.new()
	camera.near = 0.04
	camera.fov = HIP_FOV
	camera.far = 260.0
	camera.current = true
	spring_arm.add_child(camera)

	# مجسم اليدين والمسدس بالكاتم لتصويب الكتيبة السابعة (منظور النيشان الأول عند الضغط على تصويب)
	vm = SpyModels.build_fp_pistol_rig(true)
	vm.position = FP_ADS_POS
	vm.visible = false
	camera.add_child(vm)

	rain_fx = SpyModels.build_rain_particles()
	rain_fx.position = Vector3(0, 12.0, 0)
	add_child(rain_fx)

func setup_mission(start_pos: Vector3, start_yaw: float, no_kill: bool, sfx_ref: SpySfx) -> void:
	sfx = sfx_ref
	global_position = start_pos
	yaw = start_yaw
	pitch = -0.15
	hp = max_hp
	is_crouching = true
	is_aiming = false
	is_sprinting = false
	dragged_guard = null
	disguised = false
	disguise_name = ""
	_set_body_tint(Color(0.55, 0.64, 0.78))
	if gun_node:
		gun_node.visible = true
	non_lethal_mode = no_kill
	if no_kill:
		ammo_mag_size = 5
		ammo_mag = 5
		ammo_reserve = 5
	else:
		ammo_mag_size = 10
		ammo_mag = 10
		ammo_reserve = 20
	medkits = 2
	coins = 5
	jammer_cooldown = 0.0
	fire_cooldown = 0.0
	heal_timer = 0.0
	hit_flash = 0.0
	_recoil = 0.0
	if anim_tree:
		anim_tree.set("parameters/life/transition_request", "alive")
	visual.rotation.y = yaw
	_apply_camera_rot(1.0)

func add_look_delta(dx: float, dy: float) -> void:
	var sens := 0.0042 * Game.sensitivity
	if is_aiming:
		sens *= 0.55
	yaw -= dx * sens
	pitch = clampf(pitch - dy * sens, -0.78, 0.52)

func toggle_crouch() -> void:
	if dragged_guard != null:
		return
	is_crouching = not is_crouching
	if is_crouching:
		is_sprinting = false

func apply_disguise(label: String, tint: Color) -> void:
	disguised = true
	disguise_name = label
	is_aiming = false
	_set_body_tint(tint)
	if gun_node:
		gun_node.visible = false

func break_disguise() -> void:
	if not disguised:
		return
	disguised = false
	disguise_name = ""
	if gun_node and dragged_guard == null:
		gun_node.visible = true

func _set_body_tint(tint: Color) -> void:
	if visual == null:
		return
	for mi in visual.find_children("*", "MeshInstance3D", true, false):
		var mesh_i := mi as MeshInstance3D
		if String(mesh_i.name).begins_with("Soldier_head"):
			continue
		if mesh_i.material_override is StandardMaterial3D:
			var dup := (mesh_i.material_override as StandardMaterial3D).duplicate()
			dup.albedo_color = tint
			mesh_i.material_override = dup

func toggle_aim() -> void:
	if dragged_guard != null:
		return
	is_aiming = not is_aiming
	if is_aiming:
		is_sprinting = false
		if gun_node:
			gun_node.visible = true
	elif disguised and gun_node:
		gun_node.visible = false

func try_fire() -> void:
	if hp <= 0.0 or fire_cooldown > 0.0 or dragged_guard != null:
		return
	if ammo_mag <= 0:
		try_reload()
		return
	ammo_mag -= 1
	fire_cooldown = 0.34
	_recoil = 0.22
	_kick = 1.0
	_muzzle_timer = 0.055
	muzzle_light.light_energy = 1.6
	if sfx:
		sfx.play("silenced_shot", -4.0, 1.15 if non_lethal_mode else 1.0)
	pitch = clampf(pitch + 0.022, -0.78, 0.52)
	var origin := camera.global_position
	var dir := -camera.global_transform.basis.z.normalized()
	shot_fired.emit(origin, dir, non_lethal_mode)
	noise_emitted.emit(global_position, 4.5, "shot")

func try_reload() -> void:
	if ammo_mag >= ammo_mag_size or ammo_reserve <= 0:
		return
	var need := ammo_mag_size - ammo_mag
	var take := mini(need, ammo_reserve)
	ammo_mag += take
	ammo_reserve -= take
	fire_cooldown = 0.7
	if sfx:
		sfx.play("reload", -5.0)

func try_throw_coin() -> void:
	if coins <= 0 or hp <= 0.0:
		return
	coins -= 1
	var forward := -Vector3(sin(yaw), 0.0, cos(yaw))
	var land_pos := global_position + forward * 7.5
	if sfx:
		sfx.play("coin", -3.0)
	noise_emitted.emit(land_pos, 14.0, "coin")

func try_jammer() -> void:
	if jammer_cooldown > 0.0 or hp <= 0.0:
		return
	jammer_cooldown = 18.0
	if sfx:
		sfx.play("jammer", -3.0)
	jammer_pulse.emit(global_position, 16.0)

func try_heal() -> void:
	if medkits <= 0 or hp >= max_hp or heal_timer > 0.0:
		return
	medkits -= 1
	heal_timer = 1.6
	if sfx:
		sfx.play("reload", -8.0, 0.8)

func take_damage(amount: float) -> void:
	if hp <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	hit_flash = 0.75
	if aim_mod:
		aim_mod.flinch = 0.85
		aim_mod.flinch_dir = 1.0 if randf() > 0.5 else -1.0
	if hp <= 0.0:
		if anim_tree:
			anim_tree.set("parameters/life/transition_request", "dead")
		player_died.emit()

func get_move_input() -> Vector2:
	var kb := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		kb.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		kb.y -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb.x -= 1.0
	var combined := kb + touch_move
	if combined.length() > 1.0:
		combined = combined.normalized()
	return combined

func set_carry_guard(g: SpyGuard) -> void:
	if g != null:
		dragged_guard = g
		is_aiming = false
		is_sprinting = false
		is_crouching = false
		_pickup_dip = 0.32
		if gun_node:
			gun_node.visible = false
		g.set_carried(true)
	else:
		if dragged_guard != null and is_instance_valid(dragged_guard):
			var fwd := -Vector3(sin(visual.rotation.y), 0.0, cos(visual.rotation.y))
			var drop_pos := global_position + fwd * 0.85
			drop_pos.y = global_position.y
			dragged_guard.global_position = drop_pos
			dragged_guard.rotation.y = visual.rotation.y
			dragged_guard.set_carried(false)
		dragged_guard = null
		_pickup_dip = 0.25
		if gun_node:
			gun_node.visible = true

func _physics_process(delta: float) -> void:
	if hp <= 0.0:
		return

	jammer_cooldown = maxf(0.0, jammer_cooldown - delta)
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	hit_flash = maxf(0.0, hit_flash - delta * 2.2)
	_recoil = move_toward(_recoil, 0.0, delta * 2.6)
	_kick = move_toward(_kick, 0.0, delta * 12.5)
	_pickup_dip = move_toward(_pickup_dip, 0.0, delta)
	aim_t = move_toward(aim_t, 1.0 if is_aiming else 0.0, delta * 11.0)
	if _muzzle_timer > 0.0:
		_muzzle_timer -= delta
		if _muzzle_timer <= 0.0:
			muzzle_light.light_energy = 0.0

	if heal_timer > 0.0:
		heal_timer -= delta
		if heal_timer <= 0.0:
			hp = minf(max_hp, hp + 55.0)

	is_sprinting = Input.is_key_pressed(KEY_SHIFT) and not is_aiming and dragged_guard == null
	if is_sprinting:
		is_crouching = false

	var inp := get_move_input()
	var fwd := -Vector3(sin(yaw), 0.0, cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var move_dir := (fwd * inp.y + right * inp.x)
	if move_dir.length() > 0.01:
		move_dir = move_dir.normalized()

	var spd := WALK_SPEED
	if dragged_guard != null:
		spd = 2.15
		is_crouching = false
	elif is_aiming:
		spd = CROUCH_SPEED * 0.92
	elif is_crouching:
		spd = CROUCH_SPEED
	elif is_sprinting:
		spd = SPRINT_SPEED

	velocity.x = lerpf(velocity.x, move_dir.x * spd, minf(1.0, delta * 12.0))
	velocity.z = lerpf(velocity.z, move_dir.z * spd, minf(1.0, delta * 12.0))
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	move_and_slide()

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if is_aiming:
		visual.rotation.y = lerp_angle(visual.rotation.y, yaw, minf(1.0, delta * 16.0))
	elif horiz_speed > 0.15:
		var target_y := atan2(-move_dir.x, -move_dir.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, target_y, minf(1.0, delta * 11.0))

	# تثبيت الجثة المحمولة على ظهر اللاعب خلف الكتفين (تحت مستوى الرأس تماماً)
	if dragged_guard != null and is_instance_valid(dragged_guard):
		if horiz_speed > 0.15:
			_carry_bob += delta * horiz_speed * 3.8
		var bob_y := sin(_carry_bob) * 0.035
		var dip := sin((_pickup_dip / 0.32) * PI) * 0.42 if _pickup_dip > 0.0 else 0.0
		var body_basis := Basis(Vector3.UP, visual.rotation.y)
		var back_offset := body_basis * Vector3(0.0, 1.16 + bob_y - dip, 0.34)
		dragged_guard.global_position = dragged_guard.global_position.lerp(global_position + back_offset, minf(1.0, delta * 18.0))
		dragged_guard.rotation.y = visual.rotation.y

	# تحديث أنيميشن Motion Capture الحقيقي
	if anim_tree:
		if _pickup_dip > 0.08:
			anim_tree.set("parameters/loco/transition_request", "crouch")
		elif is_crouching:
			anim_tree.set("parameters/loco/transition_request", "crouch_walk" if horiz_speed > 0.25 else "crouch")
			anim_tree.set("parameters/speed/scale", clampf(horiz_speed / 2.2, 0.75, 1.35) if horiz_speed > 0.25 else 1.0)
		else:
			anim_tree.set("parameters/loco/transition_request", "stand")
			if is_aiming:
				var local_v := visual.global_transform.basis.inverse() * Vector3(velocity.x, 0, velocity.z)
				var bx := clampf(local_v.x / WALK_SPEED, -1.0, 1.0)
				var by := clampf(-local_v.z / WALK_SPEED, -1.0, 1.2)
				anim_tree.set("parameters/move/blend_position", Vector2(bx, by))
			else:
				var ny := clampf(horiz_speed / WALK_SPEED, 0.0, 1.9)
				anim_tree.set("parameters/move/blend_position", Vector2(0.0, ny))
			anim_tree.set("parameters/speed/scale", 0.85 if dragged_guard != null else 1.0)
		anim_tree.set("parameters/aim_upper/blend_amount", 0.92 if is_aiming else 0.0)

	if aim_mod:
		aim_mod.pitch = -pitch if is_aiming else (-0.12 if dragged_guard != null else -pitch * 0.25)
		aim_mod.lean = -0.14 if dragged_guard != null else 0.0
		aim_mod.weapon_align = 1.0 if is_aiming else 0.0
		aim_mod.recoil = _recoil

	if horiz_speed > 0.4 and is_on_floor():
		_step_timer -= delta
		var interval := 0.56 if is_crouching else (0.30 if is_sprinting else 0.42)
		if _step_timer <= 0.0:
			_step_timer = interval
			if sfx:
				var vol := -19.0 if is_crouching else (-7.0 if is_sprinting else -13.0)
				sfx.play("step", vol)
			if is_sprinting:
				noise_emitted.emit(global_position, 10.5, "step")
			elif not is_crouching:
				noise_emitted.emit(global_position, 4.2, "step")

	_apply_camera_rot(delta)

func _apply_camera_rot(delta: float = 0.016) -> void:
	# تصويب مطابق للكتيبة السابعة: عند aim_t > 0.52 يتحول لمنظور النيشان الأول ويخفي جسم اللاعب (طبقة 2)
	_in_ads_fp = aim_t > 0.52 and hp > 0.0
	camera.cull_mask = (0xFFFFF & ~2) if _in_ads_fp else 0xFFFFF
	if vm:
		vm.visible = _in_ads_fp
		if _in_ads_fp:
			var base_p := FP_HIP_POS.lerp(FP_ADS_POS, clampf((aim_t - 0.52) / 0.48, 0.0, 1.0))
			vm.position = base_p + Vector3(0.0, _kick * 0.012, _kick * 0.045)
			vm.rotation_degrees.x = _kick * 7.5

	var eye_y := 1.08 if is_crouching else 1.56
	cam_pivot.position = cam_pivot.position.lerp(Vector3(0.0, eye_y, 0.0), minf(1.0, delta * 14.0))
	cam_pivot.rotation = Vector3(pitch, yaw, 0.0)

	var sh := Vector3(0.42, 0.04, 0.0).lerp(Vector3.ZERO, clampf(aim_t * 1.6, 0.0, 1.0))
	spring_arm.position = spring_arm.position.lerp(sh, minf(1.0, delta * 14.0))
	var hip_len := 2.22 if is_crouching else 2.55
	spring_arm.spring_length = lerpf(hip_len, 0.0, clampf(aim_t * 1.5, 0.0, 1.0))
	camera.fov = lerpf(HIP_FOV, ADS_FOV, aim_t)
