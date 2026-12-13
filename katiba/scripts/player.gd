class_name Player
extends CharacterBody3D
## اللاعب (الملازم فهد «نمر»): منظور أول/ثالث، أسلحة، تصويب، قنابل، صحة تتجدد.
## التحكم: لمس (من hud.gd: move_vec / look() / trigger / أزرار) أو كيبورد وماوس.

signal died

const WALK := 2.65
const RUN := 5.0
const CROUCH := 1.85
const ADS_MOVE := 2.00
const GRAV := 19.0
const EYE := 1.62
const EYE_CROUCH := 1.08
const HIP_FOV := 74.0
const SPRINT_FOV := 80.0
const HIP_POS := {"rifle": Vector3(0.19, -0.23, -0.52), "sniper": Vector3(0.19, -0.23, -0.48), "pistol": Vector3(0.16, -0.17, -0.42)}
const ADS_POS := {"rifle": Vector3(0, -0.135, -0.16), "sniper": Vector3(0, -0.152, -0.1), "pistol": Vector3(0, -0.079, -0.27)}

var team := "ally"
var mission: Node
var hud: Node
var hp := 100.0
var dead := false
var god := false
var fps := true
var yaw := 0.0
var pitch := 0.0
var crouch := false
var aiming := false
var aim_t := 0.0 # 0 ورك → 1 تصويب كامل
var move_vec := Vector2.ZERO # من اللمس
var trigger := false
var touch := false
var weapons: Array = []
var cur := 0
var mag := {}
var reserve := {}
var grenades := 3
var reload_left := 0.0
var swap_left := 0.0
var next_shot := 0.0
var shot_idx := 0
var last_fire := -9.0
var recoil := Vector2.ZERO # إزاحة (درجات) تتلاشى
var kick := 0.0
var last_hurt := -9.0
var stats := {"shots": 0, "hits": 0, "heads": 0, "kills": 0}
var _was_trigger := false
var peeking := false
var _bob := 0.0
var _sway := Vector2.ZERO
var _eye := EYE
var _now := 0.0
var _shake := 0.0
var _blend_mv := Vector2.ZERO
var _lean := 0.0
var _sprint_t := 0.0
var _land_dip := 0.0
var _was_floor := true
var _prev_vy := 0.0
var _step_acc := 0.0
var _body_yaw := 0.0
var _body_init := false
var _turn_step := 0.0
var _spawn_grace := 0.0
var _throw_t := 0.0
var _throw_released := false
var _vm_grenade: Node3D
var sprint_lock := false # قفل الركض التلقائي مثل ببجي موبايل
var free_looking := false # زر العين (النظر الحر 360° أثناء الجري)
var _free_yaw := 0.0
var _free_pitch := 0.0
var _turn_bank := 0.0
# نظام التسلق والقفز فوق الأسوار (PUBG Vault & Climb)
var _vaulting := false
var _vault_t := 0.0
var _vault_dur := 0.45
var _vault_p0 := Vector3.ZERO
var _vault_pm := Vector3.ZERO
var _vault_p1 := Vector3.ZERO
var can_vault_now := false
# ميلان الرأس والضرب حول الغطاء (PUBG Peek: -1 يسار، 0 عادي، +1 يمين)
var peek_dir := 0
var _peek_t := 0.0
var _reload_click_done := false
var _rl_ejected := false
var _rl_fresh := false
var _rl_inserted := false
var _rl_racked := false
var _vm_left_arm: Node3D
var _vm_held_mag: Node3D
var _cam_punch := Vector2.ZERO
var _step_bob := 0.0
var _probe_t := 0.0
var _bolt_t := 0.0
var _vm_recoil_pos := Vector3.ZERO
var _vm_recoil_rot := Vector3.ZERO
var _in_ads_fp := false
var _cam_lag := Vector3.ZERO
var suppressed := false # كاتم صوت في مهام التسلل الصامت
var cinematic_lock := false # قفل التحكم أثناء المشهد السينمائي الافتتاحي
var _knife_t := 0.0
var _knife_stealth := false
var _knife_target: Node3D
var _vm_knife: Node3D
var stealth_target_now: Node3D = null # العدو الجاهز للاغتيال الصامت بالسكين حالياً

var pivot: Node3D
var arm: SpringArm3D
var cam: Camera3D
var vm: Node3D # يد السلاح (منظور أول)
var vm_gun: Node3D
var body_model: Node3D
var tp_gun: Node3D
var tree: AnimationTree
var aim_mod: Node
var shape: CapsuleShape3D
var col: CollisionShape3D


func setup(m: Node, loadout: Array) -> void:
	mission = m
	weapons = loadout.duplicate()
	for w in weapons:
		mag[w] = Data.WEAPONS[w].mag
		reserve[w] = Data.WEAPONS[w].reserve
	collision_layer = 2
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
	body_model = Models.soldier("ally")
	body_model.name = "Body"
	add_child(body_model)
	for mi in body_model.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 2 # الكاميرا في المنظور الأول ما تشوف جسمك (بس الظل يبان)
	tree = body_model.find_child("Tree", true, false)
	aim_mod = body_model.find_child("Aim", true, false)
	pivot = Node3D.new()
	pivot.position.y = EYE
	add_child(pivot)
	arm = SpringArm3D.new()
	arm.collision_mask = 1
	var sph := SphereShape3D.new()
	sph.radius = 0.18
	arm.shape = sph
	arm.add_excluded_object(get_rid())
	pivot.add_child(arm)
	cam = Camera3D.new()
	cam.near = 0.04
	cam.far = 900.0
	cam.fov = HIP_FOV
	arm.add_child(cam)
	vm = Node3D.new()
	cam.add_child(vm)
	set_view(Game.fps_view)
	_equip(0, true)


func set_view(first: bool) -> void:
	fps = first
	_apply_view_visibility()


func _apply_view_visibility() -> void:
	# في المنظور الثالث: فور فتح السكوب (aim_t > 0.52) تتحول الكاميرا لمنظور السلاح الأول بالضبط مثل PUBG!
	_in_ads_fp = fps or (aim_t > 0.52 and not dead)
	cam.cull_mask = 0xFFFFF & ~2 if _in_ads_fp else 0xFFFFF
	vm.visible = _in_ads_fp
	if tp_gun:
		tp_gun.visible = not dead and _throw_t <= 0.0 and _knife_t <= 0.0


func toggle_view() -> void:
	set_view(not fps)
	Game.fps_view = fps
	Game.save_game()


# ---------------- الأسلحة ----------------
func wname() -> String:
	return weapons[cur]


func w() -> Dictionary:
	return Data.WEAPONS[weapons[cur]]


func reset_spawn_guard() -> void:
	_spawn_grace = 0.14
	_was_floor = true
	_prev_vy = 0.0
	_body_init = false


func _equip(i: int, instant := false) -> void:
	cur = i
	reload_left = 0.0
	if tree:
		tree.set("parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	if body_model:
		Models.hands(body_model, 1.0, 1.0)
		Models.held_mag(body_model, "", false)
	swap_left = 0.0 if instant else 0.25
	shot_idx = 0
	tp_gun = Models.attach_weapon(body_model, wname())
	for mi in tp_gun.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 2 # سلاح الجسم ما يبان في المنظور الأول (عندك سلاح اليد بداله)
	if vm_gun:
		vm_gun.queue_free()
	vm_gun = Models.weapon(wname(), true)
	vm.add_child(vm_gun)
	vm_gun.position = HIP_POS[wname()]
	_arms(vm_gun)
	if hud:
		hud.weapon_changed()


## أيدي وقفازات المنظور الأول المنحوتة في Blender مع ذراع يسرى متحركة ومخزن جديد جاهز للتعشيق!
func _arms(g: Node3D) -> void:
	var a := Models.fp_arms(wname())
	g.add_child(a)
	_vm_left_arm = a.find_child("LeftArm", true, false) as Node3D
	_vm_held_mag = null
	if _vm_left_arm:
		var mg := _vm_left_arm.find_child("MagGrip", true, false) as Node3D
		if mg:
			_vm_held_mag = Models.magazine(wname(), true)
			_vm_held_mag.visible = false
			mg.add_child(_vm_held_mag)


func _along(d: Vector3) -> Basis:
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))


func switch_weapon() -> void:
	if weapons.size() > 1 and not dead:
		_equip((cur + 1) % weapons.size())
		aiming = false


func _reset_reload_visuals() -> void:
	Models.set_gun_mag(tp_gun, true)
	Models.set_gun_mag(vm_gun, true)
	if body_model:
		Models.held_mag(body_model, "", false)
	if _vm_held_mag and is_instance_valid(_vm_held_mag):
		_vm_held_mag.visible = false
	if _vm_left_arm and is_instance_valid(_vm_left_arm):
		_vm_left_arm.position = Vector3.ZERO
		_vm_left_arm.rotation = Vector3.ZERO
	if tp_gun and is_instance_valid(tp_gun) and tp_gun.has_meta("base_xf"):
		tp_gun.transform = tp_gun.get_meta("base_xf")


func reload() -> void:
	if reload_left > 0.0 or dead or _throw_t > 0.0 or _knife_t > 0.0 or mag[wname()] >= w().mag or reserve[wname()] <= 0:
		return
	var dur: float = float(w().reload)
	reload_left = dur
	_reload_click_done = false
	_rl_ejected = false
	_rl_fresh = false
	_rl_inserted = false
	_rl_racked = false
	aiming = false
	# ضبط سرعة حركة التعشيق (3.70ث أصلية) لتتطابق 100% مع مدة تعشيق كل سلاح بدون تداخل أو تعليق!
	tree.set("parameters/reload_speed/scale", 3.70 / maxf(dur, 0.5))
	tree.set("parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	Models.hands(body_model, 0.0, 1.0)
	Sfx.play(self, Sfx.tick(), null, -18.0, 0.9)


func _finish_reload() -> void:
	var need: int = w().mag - mag[wname()]
	var take := mini(need, reserve[wname()])
	mag[wname()] += take
	reserve[wname()] -= take
	if tree:
		tree.set("parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_reset_reload_visuals()
	Models.hands(body_model, 1.0, 1.0)


func add_ammo(frac: float) -> void:
	for x in weapons:
		reserve[x] = mini(reserve[x] + int(Data.WEAPONS[x].mag * frac), Data.WEAPONS[x].reserve * 2)


func toggle_aim() -> void:
	if reload_left <= 0.0 and swap_left <= 0.0:
		aiming = not aiming


func toggle_crouch() -> void:
	crouch = not crouch
	if crouch:
		sprint_lock = false


func toggle_peek(dir: int) -> void:
	if dead or _vaulting:
		return
	peek_dir = 0 if peek_dir == dir else dir
	if peek_dir != 0:
		sprint_lock = false


func jump() -> void:
	if dead or _vaulting:
		return
	# أولاً: إذا كان أمام اللاعب سور أو سياج أو أكياس رمل أو صندوق قابل للتسلق، يتسلّقه أو يقفز فوقه مباشرة!
	var v := _probe_vault()
	if not v.is_empty():
		_start_vault(v)
		return
	if crouch:
		crouch = false
		return
	if is_on_floor():
		velocity.y = 6.6
		crouch = false


## يفحص إذا كان أمام الجندي حاجز/سور/سياج/صندوق (حتى ارتفاع 2.65م) يمكن القفز فوقه أو تسلقه بأمان تام
func _probe_vault() -> Dictionary:
	var space := get_world_3d().direct_space_state
	if space == null:
		return {}
	var fwd := -transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		return {}
	fwd = fwd.normalized()
	var base := global_position
	var hit_wall: Dictionary = {}
	# فحص على 3 ارتفاعات للالتقاط الدقيق لأكياس الرمل والجدران والسياج
	for h in [0.55, 1.15, 1.75]:
		var q := PhysicsRayQueryParameters3D.create(base + Vector3.UP * h, base + Vector3.UP * h + fwd * 1.25, 1, [get_rid()])
		var r := space.intersect_ray(q)
		if not r.is_empty() and absf(r.normal.y) < 0.45:
			hit_wall = r
			break
	if hit_wall.is_empty():
		return {}
	# نبحث عن سطح الحاجز العلوي عند 8سم ثم 24سم (عشان يلتقط السياج الرفيع 20سم والجدران 50سم بدقة!)
	var wall_pt := Vector3.ZERO
	var top_r: Dictionary = {}
	for depth in [0.08, 0.24, 0.42]:
		var wp: Vector3 = hit_wall.position + fwd * depth
		var tq := PhysicsRayQueryParameters3D.create(Vector3(wp.x, base.y + 2.85, wp.z), Vector3(wp.x, base.y + 0.35, wp.z), 1, [get_rid()])
		var tr := space.intersect_ray(tq)
		if not tr.is_empty() and tr.normal.y > 0.72:
			wall_pt = wp
			top_r = tr
			break
	if top_r.is_empty():
		return {}
	var top_y: float = top_r.position.y
	var rel_h := top_y - base.y
	if rel_h < 0.42 or rel_h > 2.65:
		return {}
	# التأكد أن الممر فوق الحاجز مفتوح تماماً بدون سقف أو عائق
	var head_q := PhysicsRayQueryParameters3D.create(Vector3(wall_pt.x, top_y + 0.12, wall_pt.z), Vector3(wall_pt.x, top_y + 1.65, wall_pt.z), 1, [get_rid()])
	if not space.intersect_ray(head_q).is_empty():
		return {}
	# هل هو سور/سياج/أكياس رمل نقدر نقفز للجهة الثانية منها؟ نفحص خلف الحاجز بـ 1.35م
	var far_pt: Vector3 = hit_wall.position + fwd * 1.35
	var far_q := PhysicsRayQueryParameters3D.create(Vector3(far_pt.x, top_y + 0.45, far_pt.z), Vector3(far_pt.x, base.y - 3.0, far_pt.z), 1, [get_rid()])
	var far_r := space.intersect_ray(far_q)
	var end_pos: Vector3
	var mid_pos: Vector3
	var is_over := false
	if not far_r.is_empty() and far_r.normal.y > 0.65 and far_r.position.y < top_y - 0.35:
		# قفز كامل فوق السور/السياج/الأكياس للجهة الثانية!
		is_over = true
		end_pos = Vector3(far_pt.x, far_r.position.y + 0.10, far_pt.z)
		mid_pos = Vector3(wall_pt.x, top_y + 0.28, wall_pt.z)
	else:
		# تسلق والصعود فوق الصندوق أو السطح (نتأكد أن فوقه مساحة صافية ليست خيمة مغلقة!)
		var on_pt: Vector3 = hit_wall.position + fwd * 0.68
		var on_q := PhysicsRayQueryParameters3D.create(Vector3(on_pt.x, top_y + 1.65, on_pt.z), Vector3(on_pt.x, top_y - 0.25, on_pt.z), 1, [get_rid()])
		var on_r := space.intersect_ray(on_q)
		if on_r.is_empty() or on_r.normal.y < 0.72 or absf(on_r.position.y - top_y) > 0.25:
			return {}
		end_pos = Vector3(on_pt.x, on_r.position.y + 0.10, on_pt.z)
		mid_pos = Vector3(hit_wall.position.x - fwd.x * 0.10, top_y + 0.26, hit_wall.position.z - fwd.z * 0.10)
	# فحص أمان أخير: التأكد أن المسار الأفقي فوق القمة خالٍ وأن نقطة الهبوط تتسع لكبسولة اللاعب بالكامل بدون تداخل مع أي جدار أو شجرة!
	var clear_top := PhysicsRayQueryParameters3D.create(Vector3(base.x, top_y + 0.35, base.z), Vector3(end_pos.x, top_y + 0.35, end_pos.z), 1, [get_rid()])
	if not space.intersect_ray(clear_top).is_empty():
		return {}
	var clear_end := PhysicsRayQueryParameters3D.create(end_pos + Vector3.UP * 0.15, end_pos + Vector3.UP * 1.65, 1, [get_rid()])
	if not space.intersect_ray(clear_end).is_empty():
		return {}
	var sq := PhysicsShapeQueryParameters3D.new()
	var test_cap := CapsuleShape3D.new()
	test_cap.radius = 0.30
	test_cap.height = 1.65
	sq.shape = test_cap
	sq.transform = Transform3D(Basis.IDENTITY, end_pos + Vector3.UP * 0.92)
	sq.collision_mask = 1
	sq.exclude = [get_rid()]
	if not space.intersect_shape(sq, 1).is_empty():
		return {}
	return {"mid": mid_pos, "end": end_pos, "h": rel_h, "over": is_over}


func _start_vault(v: Dictionary) -> void:
	_vaulting = true
	_vault_t = 0.0
	_vault_p0 = global_position
	_vault_pm = v.mid
	_vault_p1 = v.end
	_vault_dur = clampf(0.34 + float(v.h) * 0.12 + (0.08 if v.over else 0.0), 0.38, 0.62)
	crouch = false
	aiming = false
	sprint_lock = false
	peek_dir = 0
	velocity = Vector3.ZERO
	col.disabled = true
	Sfx.play(self, Sfx.thud(), null, -14.0, 1.15)


func free_look_drag(rel: Vector2) -> void:
	if dead or fps:
		return
	var k := 0.22 * Game.sens
	_free_yaw = wrapf(_free_yaw - rel.x * k, -180.0, 180.0)
	_free_pitch = clampf(_free_pitch - rel.y * k, -55.0, 55.0)


func spread() -> float:
	var ww := w()
	var s: float = ww.spread
	var hv := Vector2(velocity.x, velocity.z).length()
	s += ww.move_spread * clampf(hv / RUN, 0.0, 1.0)
	s += minf(shot_idx, 8) * 0.18 * (1.0 if ww.auto else 0.5)
	if not is_on_floor():
		s += 3.0
	if crouch:
		s *= 0.7 if not peeking else 0.8
	return s * lerpf(1.0, 0.18 if wname() != "sniper" else 0.0, aim_t)


func _fire() -> void:
	var ww := w()
	mag[wname()] -= 1
	stats.shots += 1
	last_fire = _now
	var sp := deg_to_rad(spread())
	var r := sqrt(randf()) * sp
	var a := randf() * TAU
	var cb := cam.global_basis
	var dir := (cb * Vector3(tan(r * cos(a)), tan(r * sin(a)), -1.0)).normalized()
	var from := cam.global_position
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * float(ww.range), 1 | 4, [get_rid()])
	var res := space.intersect_ray(q)
	var muzzle := _muzzle()
	if not _in_ads_fp and res: # المنظور الثالث بدون سكوب: الطلقة تطلع من الفوهة، فالغطا قدام السلاح يصدّها
		var q2 := PhysicsRayQueryParameters3D.create(muzzle, res.position + dir * 0.05, 1 | 4, [get_rid()])
		var r2 := space.intersect_ray(q2)
		if r2 and r2.position.distance_to(res.position) > 0.3:
			res = r2
	var end: Vector3 = res.position if res else from + dir * float(ww.range)
	if res:
		var c: Object = res.collider
		if c is Soldier and c.team != team:
			var head: bool = c.is_head(res.position)
			var dist := from.distance_to(res.position)
			var fall := lerpf(1.0, 0.6, clampf((dist - ww.range * 0.35) / (ww.range * 0.65), 0.0, 1.0))
			var dmg: float = ww.dmg * (ww.head if head else 1.0) * fall
			var killed: bool = c.hurt(dmg, self, head, dir)
			stats.hits += 1
			if head:
				stats.heads += 1
			if killed:
				stats.kills += 1
			if hud:
				hud.hit_marker(killed, head)
			mission.blood(res.position, -dir)
		elif res.collider is Node and res.collider.has_meta("explosive_barrel"):
			var bp: Vector3 = res.collider.global_position
			res.collider.queue_free()
			mission.explode(bp, 10.5, 240.0, self, 2.2)
			if hud:
				hud.show_toast("انفجار برميل!", 1.4)
		else:
			mission.impact(res.position, res.normal)
	mission.suppress_near(end, self)
	mission.tracer(muzzle, end, _in_ads_fp and shot_idx % 2 == 1)
	mission.flash(muzzle, -cam.global_basis.z if _in_ads_fp else (end - muzzle).normalized(), _in_ads_fp)
	mission.eject_shell(muzzle - cam.global_basis.z * -0.28 + cam.global_basis.x * 0.06, cam.global_basis.x)
	var pitch_s: float = {"rifle": 1.0, "sniper": 0.62, "pistol": 1.25}[wname()]
	if suppressed:
		Sfx.play(self, Sfx.tick(), null, -14.0, 2.1 * randf_range(0.92, 1.08))
		Sfx.play(self, Sfx.thud(), null, -20.0, 1.45)
	else:
		Sfx.play(self, Sfx.rifle(), null, -11.0 if wname() != "sniper" else -6.0, pitch_s * randf_range(0.94, 1.06))
	# ارتداد حي وسريع مع ضربة كاميرا محسوسة (مثل Modern Warfare / PUBG)
	var rc: float = ww.recoil * (0.55 if aiming else 1.0) * (0.72 if crouch else 1.0)
	recoil.x += rc * (1.0 if shot_idx < 6 else 0.55)
	recoil.y += rc * 0.35 * (sin(shot_idx * 0.9) * 0.8 + 0.25)
	_cam_punch += Vector2(rc * (0.48 if wname() != "sniper" else 0.85), randf_range(-0.28, 0.28) * rc)
	_shake = maxf(_shake, 0.065 if wname() != "sniper" else 0.24)
	kick = 1.0
	var k_mul := 0.55 if aiming else 1.0
	_vm_recoil_pos += Vector3(randf_range(-0.003, 0.003), 0.004 * k_mul, (0.028 if wname() != "sniper" else 0.055) * k_mul)
	_vm_recoil_rot += Vector3((0.065 if wname() != "sniper" else 0.12) * k_mul, randf_range(-0.02, 0.02) * k_mul, randf_range(-0.04, 0.04) * k_mul)
	if wname() == "sniper":
		_bolt_t = 0.58
	shot_idx += 1
	mission.noise(global_position, 11.0 if suppressed else 55.0, self)


func _muzzle() -> Vector3:
	var g := vm_gun if _in_ads_fp else tp_gun
	var mz := g.find_child("muzzle", true, false) as Node3D
	return mz.global_position if mz else cam.global_position


## البحث عن عدو قريب جاهز للاغتيال الصامت بالسكين (غافل أو ظهره مقابل لك خلال 2.8م)
func _find_stealth_target() -> Node3D:
	if mission == null or dead:
		return null
	var best: Node3D = null
	var best_d := 2.9
	var my_fwd := -transform.basis.z
	for e in mission.enemies():
		var to: Vector3 = e.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d > best_d or absf(e.global_position.y - global_position.y) > 1.4:
			continue
		if d > 0.25 and my_fwd.dot(to.normalized()) < 0.25:
			continue
		# إما عدو غافل (تسلل) أو تقترب من ظهره مباشرة
		var en_fwd: Vector3 = -e.global_basis.z
		var from_behind: bool = en_fwd.dot(to.normalized()) > 0.15
		if e.get("state") != "combat" or from_behind:
			best_d = d
			best = e
	return best


## ضربة سكين تكتيكية أو اغتيال صامت من الخلف بدون أي صوت وإنذار!
func knife_attack() -> void:
	if dead or cinematic_lock or _knife_t > 0.0 or _throw_t > 0.0 or _vaulting:
		return
	aiming = false
	if reload_left > 0.0:
		reload_left = 0.0
		tree.set("parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		_reset_reload_visuals()
	var st := _find_stealth_target()
	_knife_stealth = st != null
	_knife_target = st
	_knife_t = 0.52 if _knife_stealth else 0.40
	tree.set("parameters/throw/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	Models.hands(body_model, 0.0, 0.0)
	Models.held_knife(body_model, true)
	# تجهيز مجسم السكين التكتيكية للمنظور الأول
	if _vm_knife == null:
		_vm_knife = Node3D.new()
		var kn := Models.knife(true)
		kn.scale = Vector3.ONE * 1.15
		_vm_knife.add_child(kn)
		var palm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.075, 0.085)
		palm.mesh = bm
		palm.material_override = Models.mat("black")
		palm.position = Vector3(0.0, -0.02, 0.05)
		palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vm_knife.add_child(palm)
		vm.add_child(_vm_knife)
	_vm_knife.visible = true
	if _knife_stealth and is_instance_valid(_knife_target):
		# اندفاع سريع ناعم خلف العدو واغتيال صامت فوري (بدون إثارة صوت!)
		var en_pos: Vector3 = _knife_target.global_position
		var to_e := (en_pos - global_position)
		to_e.y = 0.0
		if to_e.length() > 0.05:
			yaw = rad_to_deg(atan2(-to_e.x, -to_e.z))
			global_position = en_pos - to_e.normalized() * 0.85
			global_position.y = maxf(global_position.y, mission.level.ground_y(global_position.x, global_position.z) + 0.15)
		Sfx.play(self, Sfx.thud(), null, -14.0, 1.9)
		_knife_target.stealth_kill(self)
		stats.kills += 1
		stats.heads += 1
		mission.blood(en_pos + Vector3.UP * 1.35, -transform.basis.z)
		_shake = maxf(_shake, 0.18)
		if hud:
			hud.hit_marker(true, true)
			hud.show_toast("اغتيال صامت بالسكين!", 1.8)
	else:
		# طعنة قريبة سريعة في القتال القريب (85 ضرر)
		Sfx.play(self, Sfx.thud(), null, -16.0, 2.2)
		var best_e: Node3D = null
		var best_d := 2.65
		var fwd := -cam.global_basis.z
		for e in mission.enemies():
			var to: Vector3 = (e.global_position + Vector3.UP * 1.1) - cam.global_position
			if to.length() < best_d and fwd.dot(to.normalized()) > 0.55:
				best_d = to.length()
				best_e = e
		if best_e:
			var killed: bool = best_e.hurt(85.0, self, false, fwd)
			mission.blood(best_e.global_position + Vector3.UP * 1.2, -fwd)
			if killed:
				stats.kills += 1
			if hud:
				hud.hit_marker(killed, false)


func throw_grenade() -> void:
	if grenades <= 0 or dead or _throw_t > 0.0:
		return
	grenades -= 1
	aiming = false
	if reload_left > 0.0:
		reload_left = 0.0
		tree.set("parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		_reset_reload_visuals()
	_throw_t = 1.15
	_throw_released = false
	# تشغيل حركة أخذ القنبلة ورميها باليد اليمين (الـ IK لليد اليمين ينفك، والقنبلة تظهر داخل يده!)
	tree.set("parameters/throw/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	Models.hands(body_model, 0.0, 0.0)
	Models.held_grenade(body_model, true)
	Sfx.play(self, Sfx.tick(), null, -12.0, 1.4) # صوت سحب مسمار الأمان
	# في المنظور الأول: إظهار يد الجندي وهي تسحب القنبلة لترميها
	if _vm_grenade == null:
		_vm_grenade = Node3D.new()
		var gr := Models.grenade(true)
		gr.scale = Vector3.ONE * 1.15
		_vm_grenade.add_child(gr)
		# كف وقفاز يمسك القنبلة
		var palm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.08, 0.08)
		palm.mesh = bm
		palm.material_override = Models.mat("black")
		palm.position = Vector3(0.03, -0.02, 0.02)
		palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vm_grenade.add_child(palm)
		var arm_m := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.042
		cm.height = 0.42
		arm_m.mesh = cm
		arm_m.material_override = Models.mat("ally_uniform")
		arm_m.position = Vector3(0.09, -0.18, 0.22)
		arm_m.basis = _along(Vector3(0.14, -0.35, 0.45))
		arm_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vm_grenade.add_child(arm_m)
		vm.add_child(_vm_grenade)
	_vm_grenade.visible = true
	if hud:
		hud.weapon_changed()


func _release_grenade() -> void:
	_throw_released = true
	Models.held_grenade(body_model, false)
	if _vm_grenade:
		_vm_grenade.visible = false
	Sfx.play(self, Sfx.thud(), null, -14.0, 1.55) # صوت الرمي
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
	mesh.scale = Vector3.ONE * 1.15
	g.add_child(mesh)
	mission.add_child(g)
	var d := -cam.global_basis.z
	# تنطلق القنبلة من يد الجندي اليمين الفعلية (مو من فوق الكاميرا!)
	var hand_p := Models.hand_r_pos(body_model)
	if fps:
		g.global_position = cam.global_position + cam.global_basis * Vector3(0.22, -0.06, -0.42)
	else:
		g.global_position = hand_p + d * 0.12
	g.linear_velocity = d * 18.0 + Vector3.UP * 4.8 + velocity * 0.45
	g.angular_velocity = Vector3(randf_range(-10, 10), randf_range(-6, 6), randf_range(-10, 10))
	get_tree().create_timer(2.2).timeout.connect(func():
		if is_instance_valid(g):
			mission.explode(g.global_position, 11.5, 260.0, self, 2.2)
			g.queue_free())


# ---------------- الضرر ----------------
func is_head(p: Vector3) -> bool:
	return p.y > global_position.y + (_eye - 0.15)


func hurt(dmg: float, from: Node3D, _head := false, _dir := Vector3.ZERO) -> bool:
	if dead or god:
		return false
	hp -= dmg
	last_hurt = _now
	_shake = maxf(_shake, 0.25)
	if hud:
		if from and is_instance_valid(from) and from != self:
			hud.hurt(from.global_position, from)
		elif _dir.length_squared() > 0.001:
			hud.hurt(global_position - _dir.normalized() * 12.0, null)
	Sfx.play(self, Sfx.thud(), null, -12.0, randf_range(0.85, 1.0))
	if hp <= 0.0:
		hp = 0.0
		dead = true
		_throw_t = 0.0
		Models.held_grenade(body_model, false)
		if _vm_grenade:
			_vm_grenade.visible = false
		tree.set("parameters/life/transition_request", "dead")
		Models.hands(body_model, 0.0, 0.0)
		tp_gun.visible = false
		set_view(false)
		died.emit()
		return true
	return false


func shake(a: float) -> void:
	_shake = maxf(_shake, a)


# ---------------- الإدخال ----------------
func look(rel: Vector2, from_touch: bool) -> void:
	if dead:
		return
	var base_s := Game.ads_sens if aiming else Game.sens
	var k := (0.20 if from_touch else 0.125) * base_s
	# حساسية التصويب تتناسب مع الزوم عشان الهدف يتحرك بنفس السرعة على الشاشة
	k *= tan(deg_to_rad(cam.fov) / 2.0) / tan(deg_to_rad(HIP_FOV) / 2.0)
	if from_touch:
		k *= _assist_friction()
	yaw -= rel.x * k
	pitch = clampf(pitch - rel.y * k, -80.0, 80.0)
	_sway += Vector2(rel.x, rel.y) * 0.00035


func _unhandled_input(e: InputEvent) -> void:
	if touch or dead or get_tree().paused:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(e.relative, false)
	elif e is InputEventMouseButton:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			if e.pressed:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if e.button_index == MOUSE_BUTTON_LEFT:
			trigger = e.pressed
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			toggle_aim()
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			switch_weapon()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			switch_weapon()
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_R: reload()
			KEY_C, KEY_CTRL: toggle_crouch()
			KEY_G: throw_grenade()
			KEY_F: knife_attack()
			KEY_Q: switch_weapon()
			KEY_1: issue_squad_order("follow")
			KEY_2: issue_squad_order("deploy")
			KEY_3: issue_squad_order("attack")
			KEY_4: issue_squad_order("hold")
			KEY_V: toggle_view()
			KEY_Z: toggle_peek(-1)
			KEY_X: toggle_peek(1)
			KEY_SPACE:
				jump()


## إصدار أمر تكتيكي مباشر للفرقة (1: اتبعني / 2: انشرهم عند النيشان / 3: هجوم / 4: اثبت)
func issue_squad_order(ord: String) -> void:
	if dead or cinematic_lock or mission == null:
		return
	var target_p := global_position
	if ord == "deploy":
		var from := cam.global_position
		var dir := -cam.global_basis.z
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 88.0, 1, [get_rid()])
		var res := space.intersect_ray(q)
		if not res.is_empty():
			target_p = res.position
		else:
			var flat_dir := Vector3(dir.x, 0.0, dir.z)
			if flat_dir.length() < 0.1:
				flat_dir = -transform.basis.z
			target_p = global_position + flat_dir.normalized() * 22.0
			target_p.y = mission.level.ground_y(target_p.x, target_p.z)
	mission.command_squad(ord, target_p)


func _desktop_move() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W): v.y += 1
	if Input.is_physical_key_pressed(KEY_S): v.y -= 1
	if Input.is_physical_key_pressed(KEY_D): v.x += 1
	if Input.is_physical_key_pressed(KEY_A): v.x -= 1
	return v.limit_length(1.0)


## مساعدة التصويب باللمس: تبطّئ الحركة لما يكون عدو قريب من النيشان، وتسحب شوي أثناء التصويب
func _closest_enemy() -> Array:
	var best: Node3D = null
	var best_a := 999.0
	var f := -cam.global_basis.z
	for e in mission.enemies():
		var to: Vector3 = (e.global_position + Vector3.UP * 1.25) - cam.global_position
		var dd := to.length()
		if dd > w().range:
			continue
		var ang := rad_to_deg(f.angle_to(to))
		if ang < best_a:
			best_a = ang
			best = e
	return [best, best_a]


func _assist_friction() -> float:
	var c := _closest_enemy()
	return 0.55 if c[0] and c[1] < 4.0 else 1.0


func _assist_pull(dt: float) -> void:
	if not (aiming or trigger):
		return
	var c := _closest_enemy()
	if c[0] == null or c[1] > 5.0 or c[1] < 0.3:
		return
	var to: Vector3 = (c[0].global_position + Vector3.UP * 1.25) - cam.global_position
	var want_yaw := rad_to_deg(atan2(-to.x, -to.z))
	var want_pitch := rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length()))
	var k: float = dt * (5.0 if aiming else 2.0) * (1.0 - float(c[1]) / 5.0)
	yaw += wrapf(want_yaw - yaw, -180.0, 180.0) * k
	pitch += (want_pitch - pitch) * k


# ---------------- كل إطار ----------------
func _physics_process(dt: float) -> void:
	_now += dt
	if cinematic_lock:
		velocity = Vector3.ZERO
		_anim(dt, Vector2.ZERO, false)
		return
	if dead:
		if _vaulting:
			_vaulting = false
			col.disabled = false
		velocity.x = move_toward(velocity.x, 0, dt * 10)
		velocity.z = move_toward(velocity.z, 0, dt * 10)
		velocity.y -= GRAV * dt
		move_and_slide()
		pivot.rotation.x = lerpf(pivot.rotation.x, deg_to_rad(-35), dt * 2)
		arm.spring_length = lerpf(arm.spring_length, 4.0, dt * 2)
		return
	# تنفيذ حركة التسلق / القفز فوق السور بسلاسة (منحنى Bézier ناعم)
	if _vaulting:
		_vault_t += dt / _vault_dur
		var t := clampf(_vault_t, 0.0, 1.0)
		var u := t * t * (3.0 - 2.0 * t)
		var a := _vault_p0.lerp(_vault_pm, u)
		var b := _vault_pm.lerp(_vault_p1, u)
		global_position = a.lerp(b, u)
		rotation.y = deg_to_rad(yaw)
		pivot.position.y = lerpf(pivot.position.y, EYE - sin(u * PI) * 0.16, minf(1.0, dt * 16.0))
		pivot.rotation.x = deg_to_rad(pitch)
		if tree.get("parameters/loco/current_state") != "air":
			tree.set("parameters/loco/transition_request", "air")
		if t >= 1.0:
			_vaulting = false
			col.disabled = false
			velocity = Vector3.ZERO
			_land_dip = 0.08
			Sfx.play(self, Sfx.thud(), null, -18.0, 0.85)
		return
	if touch:
		_assist_pull(dt)
	else:
		# نظر بالأسهم (لاب توب: ويندوز يطفي التاتش باد وقت الضغط على الكيبورد)
		var kl := Vector2.ZERO
		if Input.is_physical_key_pressed(KEY_LEFT): kl.x -= 1
		if Input.is_physical_key_pressed(KEY_RIGHT): kl.x += 1
		if Input.is_physical_key_pressed(KEY_UP): kl.y -= 1
		if Input.is_physical_key_pressed(KEY_DOWN): kl.y += 1
		if kl != Vector2.ZERO:
			look(kl * dt * 1400.0, false)
	var mv := move_vec if touch else _desktop_move()
	# إلغاء قفل الركض التلقائي لو سحب اللاعب العصا للخلف أو صوّب أو رمى أو انحنى
	if sprint_lock and (aiming or trigger or crouch or reload_left > 0.0 or mv.y < -0.15):
		sprint_lock = false
	if sprint_lock and mv.length() < 0.2:
		mv = Vector2(0.0, 1.0)
	var run_key := Input.is_physical_key_pressed(KEY_SHIFT) if not touch else (sprint_lock or (mv.length() > 0.84 and mv.y > 0.35))
	var combat_mode := aiming or trigger or (_now - last_fire < 0.72) or (_throw_t > 0.0)
	var running := run_key and (mv.y > 0.30 or (not fps and not combat_mode and mv.length() > 0.85)) and not aiming and not crouch and reload_left <= 0.0 and is_on_floor()
	var base_speed := RUN if running else (CROUCH if crouch else (ADS_MOVE if aiming else WALK))
	# حركة مشي تكتيكية طبيعية: سرعة متزنة للأمام، وأبطأ قليلاً للخلف والجنب لمطابقة خطوات القدم 1:1 بدون انزلاق!
	var dir_mult := 1.0
	if not running and mv.length() > 0.05:
		if mv.y < -0.2:
			dir_mult = 0.78
		elif absf(mv.x) > 0.4 and absf(mv.y) < 0.35:
			dir_mult = 0.86
	var speed := base_speed * dir_mult
	rotation.y = deg_to_rad(yaw)
	var wish := (transform.basis * Vector3(mv.x, 0, -mv.y)) * speed
	var accelerating := wish.length_squared() > 0.01
	# تسارع وتوقف بوزن بشري سلس (بدون انطلاق أو توقف آلي فوري!)
	var acc := (8.5 if accelerating else 11.5) if is_on_floor() else 4.0
	velocity.x = move_toward(velocity.x, wish.x, acc * maxf(speed, WALK) * dt)
	velocity.z = move_toward(velocity.z, wish.z, acc * maxf(speed, WALK) * dt)
	_prev_vy = velocity.y
	if _spawn_grace > 0.0:
		_spawn_grace -= dt
		velocity.y = maxf(velocity.y, 0.0)
	elif not is_on_floor():
		velocity.y -= GRAV * dt
	move_and_slide()
	# شبكة أمان مطلقة ضد السقوط تحت الخريطة (سواء بعد نقطة الحفظ أو أي جلتش تصادم)
	if mission and mission.level:
		var floor_h: float = mission.level.ground_y(global_position.x, global_position.z)
		if global_position.y < floor_h - 1.8:
			global_position.y = floor_h + 0.45
			velocity.y = 0.0
	var on_floor := is_on_floor()
	# امتصاص الهبوط بعد القفز أو النزول من مرتفع
	if on_floor and not _was_floor and _prev_vy < -3.0:
		var impact := clampf(-_prev_vy / 12.0, 0.25, 1.0)
		_land_dip = maxf(_land_dip, impact * 0.12)
		_shake = maxf(_shake, impact * 0.10)
		Sfx.play(self, Sfx.thud(), null, -20.0 + impact * 6.0, randf_range(0.75, 0.9))
	_was_floor = on_floor
	_land_dip = lerpf(_land_dip, 0.0, minf(1.0, dt * 13.0))
	# إيقاع خطوات الأقدام الواقعي (صوت حذاء عسكري على التراب + نبضة خفيفة للكاميرا تعطي إحساس وزن بشري!)
	var hv := Vector2(velocity.x, velocity.z).length()
	if on_floor and hv > 0.6:
		var stride_len := 2.05 if running else (1.08 if crouch else 1.24)
		_step_acc += hv * dt
		if _step_acc >= stride_len:
			_step_acc -= stride_len
			var vol := -15.0 if running else (-25.0 if crouch else -19.0)
			Sfx.play(self, Sfx.step(), null, vol, randf_range(0.88, 1.08) if running else randf_range(0.82, 1.0))
			_step_bob = 0.022 if running else (0.008 if crouch else 0.014)
	else:
		_step_acc = 0.0
	_step_bob = lerpf(_step_bob, 0.0, minf(1.0, dt * 11.0))
	_cam_punch = _cam_punch.lerp(Vector2.ZERO, minf(1.0, dt * 14.0))
	# فحص هل أمام اللاعب سور/صندوق للتسلق أو عدو جاهز للاغتيال الصامت (8 مرات/ث بدل 60 لتوفير مئات أشعة التصادم على التابلت!)
	_probe_t -= dt
	if _probe_t <= 0.0:
		_probe_t = 0.12
		can_vault_now = on_floor and not _probe_vault().is_empty()
		stealth_target_now = _find_stealth_target()
	elif not on_floor:
		can_vault_now = false
	# الجندي يقدر يصوّب ويطلق وهو جالس بدون ما يوقف تلقائياً! (مثل PUBG)
	peeking = false
	var want_eye := EYE_CROUCH if crouch else EYE
	_eye = move_toward(_eye, want_eye, dt * 6.5)
	shape.height = lerpf(1.25, 1.8, (_eye - EYE_CROUCH) / (EYE - EYE_CROUCH))
	col.position.y = shape.height / 2.0
	# ارتداد يتلاشى بسرعة وخفة
	recoil = recoil.lerp(Vector2.ZERO, minf(1.0, dt * (9.5 if _now - last_fire > 0.10 else 3.5)))
	kick = move_toward(kick, 0.0, dt * 13.5)
	if _now - last_fire > 0.35:
		shot_idx = 0
	# تصويب سريع وخفيف + إلغاء الميلان عند الركض السريع
	if running or reload_left > 0.0:
		aiming = false
	if running:
		peek_dir = 0
	_peek_t = lerpf(_peek_t, float(peek_dir), minf(1.0, dt * 11.0))
	aim_t = move_toward(aim_t, 1.0 if aiming else 0.0, dt * (11.0 if wname() != "sniper" else 8.2))
	_sprint_t = move_toward(_sprint_t, 1.0 if (running and hv > 3.9) else 0.0, dt * 7.0)
	_apply_view_visibility()
	var zoom: float = w().zoom
	var base_fov := lerpf(HIP_FOV, SPRINT_FOV, _sprint_t)
	# فتحة السكوب في المنظور الثالث تعطي نفس الزوم والمنظار بالضبط مثل المنظور الأول!
	cam.fov = lerpf(base_fov, zoom, aim_t)
	# الكاميرا (مع إزاحة ميلان الرأس PUBG Peek وفحص الجدران لمنع اختراق الكاميرا)
	if not free_looking:
		_free_yaw = lerpf(_free_yaw, 0.0, minf(1.0, dt * 11.0))
		_free_pitch = lerpf(_free_pitch, 0.0, minf(1.0, dt * 11.0))
	var peek_x := _peek_t * 0.46
	if absf(peek_x) > 0.02:
		var side_dir := transform.basis.x * signf(peek_x)
		var pq := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * _eye, global_position + Vector3.UP * _eye + side_dir * (absf(peek_x) + 0.22), 1, [get_rid()])
		var pr := get_world_3d().direct_space_state.intersect_ray(pq)
		if not pr.is_empty():
			var safe_d := maxf(0.0, pr.position.distance_to(global_position + Vector3.UP * _eye) - 0.22)
			peek_x = signf(peek_x) * minf(absf(peek_x), safe_d)
	var bob_k := 1.0 if _in_ads_fp else 0.45
	pivot.position.x = lerpf(pivot.position.x, peek_x, minf(1.0, dt * 15.0))
	pivot.position.y = lerpf(pivot.position.y, _eye - _land_dip - _step_bob * bob_k - absf(_peek_t) * 0.10, minf(1.0, dt * 18.0))
	pivot.rotation.x = deg_to_rad(clampf(pitch + recoil.x + _cam_punch.x + (_free_pitch if not _in_ads_fp else 0.0), -78.0, 78.0))
	pivot.rotation.y = deg_to_rad(recoil.y + _cam_punch.y + (_free_yaw if not _in_ads_fp else 0.0))
	# في PUBG: الكاميرا تميل ~13° في السكوب/المنظور الأول و ~6° في المنظور الثالث مع نقل الكاميرا للكتف اليسار عند الميلان لليسار!
	var cam_roll := -_peek_t * deg_to_rad(13.0 if _in_ads_fp else 6.0)
	cam.rotation.z = lerpf(cam.rotation.z, cam_roll, minf(1.0, dt * 13.0))
	if fps:
		arm.position = Vector3.ZERO
		arm.spring_length = 0.0
		_cam_lag = Vector3.ZERO
	else:
		# منظور ثالث على أسلوب PUBG Mobile: إطار كتف متقن + ارتداد كاميرا مرن خفيف مع التسارع والالتفاف + تبديل كتف عند الـ Peek!
		var local_cam_v := transform.basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
		var want_lag := Vector3(clampf(-local_cam_v.x * 0.016, -0.09, 0.09), 0.0, clampf(local_cam_v.z * 0.014, -0.08, 0.10)) * (1.0 - aim_t)
		_cam_lag = _cam_lag.lerp(want_lag, minf(1.0, dt * 6.5))
		var base_sh_x := lerpf(0.42, 0.56, maxf(0.0, _peek_t))
		if _peek_t < 0.0:
			base_sh_x = lerpf(0.42, -0.56, -_peek_t)
		var base_sh_y := 0.02 if crouch else 0.06
		var sh := (Vector3(base_sh_x, base_sh_y, 0.0) + _cam_lag).lerp(Vector3.ZERO, clampf(aim_t * 1.6, 0.0, 1.0))
		arm.position = arm.position.lerp(sh, minf(1.0, dt * 13.0))
		var hip_len := lerpf(2.38 if not crouch else 2.18, 2.78, _sprint_t)
		var want_len := lerpf(hip_len, 0.0, clampf(aim_t * 1.45, 0.0, 1.0))
		arm.spring_length = lerpf(arm.spring_length, want_len, minf(1.0, dt * 15.0))
	_shake = move_toward(_shake, 0.0, dt * 1.2)
	cam.h_offset = randf_range(-1, 1) * _shake * 0.06
	cam.v_offset = randf_range(-1, 1) * _shake * 0.06
	_viewmodel(dt, hv, running)
	_anim(dt, mv, running)
	# التعبئة والتبديل ورمي القنبلة
	if swap_left > 0.0:
		swap_left -= dt
	if _knife_t > 0.0:
		_knife_t -= dt
		if _knife_t <= 0.0:
			_knife_t = 0.0
			Models.held_knife(body_model, false)
			if _vm_knife:
				_vm_knife.visible = false
			Models.hands(body_model, 1.0, 1.0)
	if _throw_t > 0.0:
		_throw_t -= dt
		var elapsed := 1.15 - _throw_t
		if not _throw_released and elapsed >= 0.48:
			_release_grenade()
		if _throw_t <= 0.0:
			_throw_t = 0.0
			Models.held_grenade(body_model, false)
			if _vm_grenade:
				_vm_grenade.visible = false
			Models.hands(body_model, 1.0, 1.0)
	if reload_left > 0.0:
		reload_left -= dt
		var r_prog := clampf(1.0 - reload_left / maxf(float(w().reload), 0.1), 0.0, 1.0)
		# 1) سحب المخزن الفارغ ورميه يسقط بفيزياء حقيقية على الأرض!
		if r_prog >= 0.20 and not _rl_ejected:
			_rl_ejected = true
			Models.set_gun_mag(tp_gun, false)
			Models.set_gun_mag(vm_gun, false)
			var src_gun := vm_gun if _in_ads_fp else tp_gun
			if mission and src_gun and is_instance_valid(src_gun):
				var mp := Models.mag_world_pos(src_gun, wname())
				mission.drop_mag(wname(), mp, src_gun.global_basis, velocity)
			Sfx.play(self, Sfx.mag_out(), null, -10.0, randf_range(0.94, 1.06))
			_cam_punch += Vector2(-0.55, 0.35)
		# 2) اليد اليسرى تأخذ مخزناً جديداً من سترة الذخيرة!
		if r_prog >= 0.42 and not _rl_fresh:
			_rl_fresh = true
			Models.held_mag(body_model, wname(), true)
			if _vm_held_mag and is_instance_valid(_vm_held_mag):
				_vm_held_mag.visible = true
		# 3) تركيب وطرق المخزن الجديد داخل البندقية بصوت معدني واضح وهزة خفيفة!
		if r_prog >= 0.68 and not _rl_inserted:
			_rl_inserted = true
			Models.held_mag(body_model, "", false)
			if _vm_held_mag and is_instance_valid(_vm_held_mag):
				_vm_held_mag.visible = false
			Models.set_gun_mag(tp_gun, true)
			Models.set_gun_mag(vm_gun, true)
			Sfx.play(self, Sfx.mag_in(), null, -8.5, randf_range(0.95, 1.05))
			_cam_punch += Vector2(1.15, -0.45)
			_shake = maxf(_shake, 0.07)
		# 4) سحب ذراع الترباس / التلقيم (CHICK-CHACK) وتجهيز الطلقة!
		if r_prog >= 0.84 and not _rl_racked:
			_rl_racked = true
			Sfx.play(self, Sfx.bolt_rack(), null, -9.0, randf_range(0.95, 1.05))
			_cam_punch += Vector2(-0.65, 0.55)
		# تصحيح زاوية السلاح بالمنظور الثالث وقت التعشيق عشان يبقى قريباً ومضموم الصدر بدل ما يرتفع للسماء!
		if tp_gun and is_instance_valid(tp_gun) and tp_gun.has_meta("base_xf"):
			var bxf: Transform3D = tp_gun.get_meta("base_xf")
			var tuck_u := clampf(r_prog / 0.16, 0.0, 1.0) if r_prog < 0.82 else clampf((1.0 - r_prog) / 0.18, 0.0, 1.0)
			var fix_rot := Basis(Vector3(0, 0, 1), -0.46 * tuck_u) * Basis(Vector3(1, 0, 0), -0.32 * tuck_u)
			tp_gun.transform = Transform3D(bxf.basis * fix_rot, bxf.origin)
		if reload_left <= 0.0:
			reload_left = 0.0
			_finish_reload()
	# الإطلاق على ساعة مجدولة (ما يتأثر بسرعة الإطارات)
	if _throw_t <= 0.0 and _knife_t <= 0.0:
		_shoot_clock()
	_was_trigger = trigger
	# صحة تتجدد
	if _now - last_hurt > 4.0 and hp < 100.0:
		hp = minf(100.0, hp + 28.0 * dt)


func _shoot_clock() -> void:
	var ww := w()
	if swap_left > 0.0 or reload_left > 0.0:
		return
	if trigger and mag[wname()] <= 0:
		if not _was_trigger:
			Sfx.play(self, Sfx.tick(), null, -14.0, 1.5)
		reload()
		return
	var interval := 1.0 / float(ww.rate)
	if trigger and (ww.auto or not _was_trigger):
		if next_shot < _now - interval:
			next_shot = _now
		while next_shot <= _now and mag[wname()] > 0:
			_fire()
			next_shot += interval
			if not ww.auto:
				break


func _viewmodel(dt: float, hv: float, running: bool) -> void:
	if not _in_ads_fp or vm_gun == null:
		return
	var n := wname()
	_bob += dt * hv * (2.5 if running else 2.8)
	var bob_amt := clampf(hv / RUN, 0.0, 1.0) * (1.0 - aim_t * 0.88)
	_sway = _sway.lerp(Vector2.ZERO, minf(1.0, dt * 14.0))
	_vm_recoil_pos = _vm_recoil_pos.lerp(Vector3.ZERO, minf(1.0, dt * 18.0))
	_vm_recoil_rot = _vm_recoil_rot.lerp(Vector3.ZERO, minf(1.0, dt * 16.0))
	if _bolt_t > 0.0:
		_bolt_t = maxf(0.0, _bolt_t - dt)

	var p: Vector3 = HIP_POS[n].lerp(ADS_POS[n], aim_t)
	# حركة مشي احترافية على شكل رقم 8 (Figure-8 FPS Shooter Walk Bob)
	p += Vector3(sin(_bob) * 0.011, -absf(cos(_bob)) * 0.013 + sin(_bob * 2.0) * 0.004, 0.0) * bob_amt
	p += Vector3(-_sway.x, _sway.y, 0.0).limit_length(0.022) * (1.0 - aim_t * 0.7)
	# تنفس حي لطيف
	var br := Time.get_ticks_msec() * 0.001
	var calm := (1.0 - aim_t * 0.85) * (1.0 - bob_amt * 0.5)
	p += Vector3(sin(br * 1.0) * 0.0022, sin(br * 2.0) * 0.0032, 0.0) * calm
	# وزن القفز والهبوط + ارتداد الإطلاق الحي
	var air_off := clampf(-velocity.y * 0.006, -0.035, 0.035) if not is_on_floor() else 0.0
	p.y += air_off - _land_dip * 0.30
	p += _vm_recoil_pos
	# حركة ركض تكتيكي احترافية (انخفاض وميلان السلاح عبر الصدر بإيقاع الجري)
	var sp_f := _sprint_t * (1.0 - aim_t)
	p += Vector3(-0.045, -0.055 + sin(_bob * 2.0) * 0.014, 0.03) * sp_f

	# سحب ورفع السلاح عند التبديل (منحنى ناعم مع استقرار)
	var sw_u := clampf(swap_left / 0.25, 0.0, 1.0)
	p.y -= sw_u * sw_u * 0.16
	p.x += sw_u * 0.04

	# زوايا السلاح الاحترافية: في السكوب السلاح يميل مع الكاميرا بتطابق تام عشان النقطة الحمراء تبقى مستقيمة وواضحة!
	var rr := Vector3(
		sin(br * 2.0) * 0.005 * calm - sw_u * 0.45,
		-_sway.x * 1.4 * (1.0 - aim_t * 0.75),
		sin(_bob) * 0.035 * bob_amt + sin(br * 1.0) * 0.006 * calm - _peek_t * (0.0 if aiming else 0.10)
	)
	rr += _vm_recoil_rot
	rr += Vector3(-0.14 + cos(_bob * 2.0) * 0.04, 0.52 + sin(_bob) * 0.06, 0.26) * sp_f

	# حركة تدوير المزلاج للقنّاصة بعد كل طلقة (Bolt-Action feel!)
	if n == "sniper" and _bolt_t > 0.0:
		var bu := sin((1.0 - _bolt_t / 0.58) * PI)
		p += Vector3(-0.018, -0.015, 0.025) * bu
		rr += Vector3(0.08, -0.06, 0.28) * bu

	# تعشيق واقعي كامل بالمنظور الأول: اليد اليسرى تسحب المخزن الفارغ وترميه، تنزل للصدر، وترفع مخزناً جديداً وتركّبه وتسحب الترباس!
	if reload_left > 0.0:
		var t := clampf(1.0 - reload_left / float(w().reload), 0.0, 1.0)
		var cant_u := clampf(t / 0.16, 0.0, 1.0) if t < 0.86 else clampf((1.0 - t) / 0.14, 0.0, 1.0)
		var mag_out := sin(clampf((t - 0.16) / 0.14, 0.0, 1.0) * PI) if (t > 0.16 and t < 0.30) else 0.0
		var mag_in := sin(clampf((t - 0.64) / 0.14, 0.0, 1.0) * PI) if (t > 0.64 and t < 0.78) else 0.0
		var bolt_slap := sin(clampf((t - 0.80) / 0.13, 0.0, 1.0) * PI) if (t > 0.80 and t < 0.93) else 0.0
		p += Vector3(-0.020 * cant_u, -0.042 * cant_u - 0.018 * mag_out + 0.036 * mag_in, -0.032 * cant_u - 0.022 * bolt_slap)
		rr += Vector3(0.14 * cant_u + 0.11 * mag_in, 0.16 * cant_u, -0.34 * cant_u + 0.14 * bolt_slap)
		if _vm_left_arm and is_instance_valid(_vm_left_arm):
			var mag_at := Vector3(0.012, -0.092, 0.225) if n == "rifle" else (Vector3(0.012, -0.074, 0.246) if n == "sniper" else Vector3(0.010, -0.045, 0.024))
			var pouch_at := Vector3(-0.075, -0.34, 0.24) if n != "pistol" else Vector3(-0.075, -0.32, 0.05)
			var bolt_at := Vector3(-0.022, 0.058, 0.275) if n != "pistol" else Vector3(-0.010, 0.042, -0.04)
			var la_p := Vector3.ZERO
			var la_r := Vector3.ZERO
			if t < 0.20:
				var u := smoothstep(0.0, 1.0, t / 0.20)
				la_p = Vector3.ZERO.lerp(mag_at, u)
				la_r = Vector3(0.18 * u, 0.0, -0.25 * u)
			elif t < 0.42:
				var u := smoothstep(0.0, 1.0, (t - 0.20) / 0.22)
				la_p = mag_at.lerp(pouch_at, u)
				la_r = Vector3(0.18, 0.0, -0.25).lerp(Vector3(0.55, 0.15, -0.45), u)
			elif t < 0.68:
				var u := smoothstep(0.0, 1.0, (t - 0.42) / 0.26)
				la_p = pouch_at.lerp(mag_at + Vector3(0, -0.025, 0), u)
				la_r = Vector3(0.55, 0.15, -0.45).lerp(Vector3(0.12, 0.0, -0.20), u)
			elif t < 0.76:
				var u := smoothstep(0.0, 1.0, (t - 0.68) / 0.08)
				la_p = (mag_at + Vector3(0, -0.025, 0)).lerp(mag_at + Vector3(0, 0.012, 0), u)
				la_r = Vector3(0.12, 0.0, -0.20)
			elif t < 0.88:
				var u := smoothstep(0.0, 1.0, (t - 0.76) / 0.12)
				la_p = (mag_at + Vector3(0, 0.012, 0)).lerp(bolt_at, u)
				la_r = Vector3(0.12, 0.0, -0.20).lerp(Vector3(-0.15, 0.10, -0.10), u)
			else:
				var u := smoothstep(0.0, 1.0, (t - 0.88) / 0.12)
				la_p = bolt_at.lerp(Vector3.ZERO, u)
				la_r = Vector3(-0.15, 0.10, -0.10).lerp(Vector3.ZERO, u)
			_vm_left_arm.position = la_p
			_vm_left_arm.rotation = la_r
	elif _vm_left_arm and is_instance_valid(_vm_left_arm):
		_vm_left_arm.position = _vm_left_arm.position.lerp(Vector3.ZERO, minf(1.0, dt * 16.0))
		_vm_left_arm.rotation = _vm_left_arm.rotation.lerp(Vector3.ZERO, minf(1.0, dt * 16.0))

	if _knife_t > 0.0:
		var dur_k := 0.52 if _knife_stealth else 0.40
		var u := clampf(1.0 - _knife_t / dur_k, 0.0, 1.0)
		p.y -= sin(u * PI) * 0.34
		if _vm_knife:
			_vm_knife.visible = true
			# حركة سحب وقطع خاطفة بالسكين التكتيكية عبر الشاشة (مثل Call of Duty!)
			var sw := sin(u * PI)
			_vm_knife.position = Vector3(0.32 - u * 0.52, -0.14 + sw * 0.08, -0.34 - sw * 0.16)
			_vm_knife.rotation = Vector3(-0.35 + sw * 0.65, 0.55 - u * 1.45, -0.85 + u * 1.15)
	elif _vm_knife:
		_vm_knife.visible = false
	if _throw_t > 0.0:
		var el := 1.15 - _throw_t
		var dip := clampf(el / 0.16, 0.0, 1.0) if el < 0.72 else clampf((1.15 - el) / 0.43, 0.0, 1.0)
		p.y -= dip * 0.28
		p.x -= dip * 0.08
		if _vm_grenade and not _throw_released:
			_vm_grenade.visible = true
			if el < 0.30:
				var u := el / 0.30
				_vm_grenade.position = Vector3(0.26, -0.30, -0.32).lerp(Vector3(0.32, 0.06, -0.22), u)
				_vm_grenade.rotation = Vector3(0.2, 0.0, -0.25).lerp(Vector3(-0.65, 0.2, -0.35), u)
			else:
				var u := clampf((el - 0.30) / 0.18, 0.0, 1.0)
				_vm_grenade.position = Vector3(0.32, 0.06, -0.22).lerp(Vector3(0.18, -0.02, -0.52), u)
				_vm_grenade.rotation = Vector3(-0.65, 0.2, -0.35).lerp(Vector3(0.55, -0.1, 0.1), u)
	elif _vm_grenade:
		_vm_grenade.visible = false
	vm_gun.position = p
	vm_gun.rotation = vm_gun.rotation.lerp(rr, minf(1.0, dt * 18.0))
	# القنّاصة: نخفي اليد ونعرض المنظار الدائري عند فتح السكوب الكامل
	vm_gun.visible = not (n == "sniper" and aim_t > 0.85)


func _anim(dt: float, _mv: Vector2, running: bool) -> void:
	var aim_rad := deg_to_rad(yaw)
	if not _body_init:
		_body_yaw = aim_rad
		_body_init = true
	var hv := Vector2(velocity.x, velocity.z).length()
	var diff := wrapf(aim_rad - _body_yaw, -PI, PI)
	var combat_mode := aiming or trigger or (_now - last_fire < 0.72) or (_throw_t > 0.0) or _in_ads_fp or (peek_dir != 0)

	# حركة مشي قطري وركض بأسلوب الألعاب الكبيرة (PUBG / Ghost Recon / TLOU):
	# - عند المشي للأمام+يمين أو أمام+يسار (قطري): نوجّه الأرجل والحوض مباشرة باتجاه الحركة القطرية (~45°) لتلعب حركة walk صافية 100%
	#   بدون تداخل أقدام، بينما aim_mod يثبّت الصدر والذراعين والسلاح تماماً نحو النيشان!
	# - وعند المشي للخلف+جنب: نوجه الأرجل بعكس الزاوية (~38°) لتلعب walk_b صافية بدون خلط مشوّه!
	# - وعند الركض السريع (Shift): يلتف كامل الجسم 360° نحو اتجاه الجري مع ميلان طبيعي في المنعطفات.
	var turn_vel := 0.0
	var free_move := running and (not combat_mode) and hv > 0.5
	var diag_fwd := false
	var diag_back := false
	if hv > 0.25:
		var move_yaw := atan2(-velocity.x, -velocity.z)
		var prev_b := _body_yaw
		var md := wrapf(move_yaw - aim_rad, -PI, PI)
		var abs_md := absf(md)
		if free_move:
			_body_yaw = lerp_angle(_body_yaw, move_yaw, minf(1.0, dt * 10.0))
		else:
			var want_body := aim_rad
			if peek_dir == 0 and abs_md < deg_to_rad(68.0):
				# أمامي أو قطري أمامي (W أو W+A أو W+D): الأرجل تتبع اتجاه الخطوة الحقيقي تماماً، والصدر يبقى للنيشان!
				want_body = aim_rad + clampf(md, -deg_to_rad(54.0), deg_to_rad(54.0))
				diag_fwd = true
			elif peek_dir == 0 and abs_md > deg_to_rad(118.0):
				# خلفي أو قطري خلفي (S أو S+A أو S+D): الأرجل تصطف بعكس خطوة الرجوع، وأثناء القتال نقلل زاوية التواء الحوض ليبقى الجندي مواجهاً للهدف بثبات!
				var back_off := wrapf(md - (PI if md > 0.0 else -PI), -PI, PI)
				var max_back := deg_to_rad(24.0) if combat_mode else deg_to_rad(40.0)
				want_body = aim_rad + clampf(back_off, -max_back, max_back)
				diag_back = true
			_body_yaw = lerp_angle(_body_yaw, want_body, minf(1.0, dt * (12.5 if aiming else 10.5)))
		turn_vel = wrapf(_body_yaw - prev_b, -PI, PI) / maxf(dt, 0.001)
		_turn_bank = lerpf(_turn_bank, clampf(turn_vel * 0.042, -0.13, 0.13), minf(1.0, dt * 7.5))
		_turn_step = lerpf(_turn_step, 0.0, minf(1.0, dt * 9.0))
	else:
		# أثناء الوقوف: إذا فعّل اللاعب الميلان (Peek) يستدير الجسم فوراً باتجاه النيشان عشان يميل بشكل صحيح 100% نحو الزاوية!
		var max_twist := 0.04 if peek_dir != 0 else (0.22 if combat_mode else 0.62)
		if absf(diff) > max_twist:
			var step_speed := 15.0 if peek_dir != 0 else (10.0 if combat_mode else 6.0)
			var prev_b := _body_yaw
			_body_yaw = lerp_angle(_body_yaw, aim_rad, minf(1.0, dt * step_speed))
			turn_vel = wrapf(_body_yaw - prev_b, -PI, PI) / maxf(dt, 0.001)
		_turn_bank = lerpf(_turn_bank, 0.0, minf(1.0, dt * 8.5))
		_turn_step = lerpf(_turn_step, clampf(-turn_vel * 0.14, -0.45, 0.45), minf(1.0, dt * 8.5))

	var body_rel := wrapf(_body_yaw - aim_rad, -PI, PI)
	body_model.rotation.y = body_rel
	var body_basis := Basis(Vector3.UP, _body_yaw)
	var local_v := body_basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)

	var st := "stand"
	if not is_on_floor():
		st = "air"
	elif crouch and not peeking:
		st = "crouch_walk" if hv > 0.25 else "crouch"
	if tree.get("parameters/loco/current_state") != st:
		tree.set("parameters/loco/transition_request", st)

	# مزج 1:1 صافي بدون أي تضارب بين walk وstrafe أثناء المشي القطري!
	var target_blend := Vector2(clampf(local_v.x / WALK, -1.0, 1.0), clampf(-local_v.z / WALK, -1.0, 1.90))
	if free_move:
		var b_y := lerpf(1.0, 1.90, clampf((hv - WALK) / maxf(RUN - WALK, 0.1), 0.0, 1.0)) if hv >= WALK else clampf(hv / WALK, 0.0, 1.0)
		target_blend = Vector2(0.0, b_y)
	elif diag_fwd:
		# مشي قطري أمامي صافي 100% على محور walk بدون خلط مشوّه مع strafe!
		target_blend = Vector2(0.0, clampf(hv / WALK, 0.0, 1.15))
	elif diag_back:
		# مشي قطري خلفي صافي 100% على محور walk_b!
		target_blend = Vector2(0.0, -clampf(hv / WALK, 0.0, 0.95))
	elif hv <= 0.25 and absf(_turn_step) > 0.05:
		target_blend.x = _turn_step
	_blend_mv = _blend_mv.lerp(target_blend, minf(1.0, dt * 9.0))
	tree.set("parameters/move/blend_position", _blend_mv)
	# مطابقة 1:1 بين سرعة حركة الأرجل وسرعة الجندي على الأرض لمنع أي انزلاق (Zero Foot-Sliding!)
	if st == "crouch_walk":
		tree.set("parameters/speed/scale", clampf(hv / 1.75, 0.72, 1.22))
	elif st == "stand" and hv > 0.22:
		var spd := 1.0
		if free_move:
			spd = clampf(hv / 4.45, 0.88, 1.22)
		elif diag_back or local_v.z > 0.25:
			spd = clampf(hv / 1.80, 0.75, 1.22) # خطو خلفي / قطري خلفي
		elif diag_fwd:
			spd = clampf(hv / 2.25, 0.78, 1.22) # مشي أمامي / قطري أمامي صافي
		elif absf(local_v.x) > absf(local_v.z) * 0.85:
			spd = clampf(hv / 2.05, 0.78, 1.22) # خطو جانبي خالص
		else:
			spd = clampf(hv / 2.25, 0.78, 1.22)
		tree.set("parameters/speed/scale", spd)
	else:
		tree.set("parameters/speed/scale", 1.0)
	var strafe_lean := clampf(-local_v.x / WALK, -1.0, 1.0) * 0.055 if (not free_move and not diag_fwd and not diag_back) else 0.0
	_lean = lerpf(_lean, strafe_lean + _turn_bank, minf(1.0, dt * 8.5))
	# تثبيت الجزء العلوي (الصدر والذراعان والسلاح) في وضعية التصويب المستقيمة للأمام أثناء الإطلاق أو التصويب أو الرجوع للخلف!
	# (بدل أن تميل حركة walk_b أو strafe السلاح للجنب!) — وينفك بسلاسة عند الركض الحر أو الانحناء
	var want_aim_up := 0.0
	if st == "stand" and not free_move and reload_left <= 0.0 and _throw_t <= 0.0 and _knife_t <= 0.0:
		if combat_mode:
			want_aim_up = 1.0
		elif diag_back or local_v.z > 0.25:
			want_aim_up = 0.92
		elif hv > 0.25:
			want_aim_up = 0.55
	var cur_aim_up: float = float(tree.get("parameters/aim_upper/blend_amount"))
	tree.set("parameters/aim_upper/blend_amount", lerpf(cur_aim_up, want_aim_up, minf(1.0, dt * 14.0)))
	# أثناء الركض الحر يبقى الجذع مستقيماً، وأثناء المشي/الرجوع/القتال نحاذي ماسورة السلاح تلقائياً مع النيشان بدقة 0°!
	aim_mod.pitch = deg_to_rad(pitch) * -1.0 if combat_mode else (0.0 if running else deg_to_rad(clampf(pitch * 0.42, -24.0, 24.0)) * -1.0)
	aim_mod.yaw_offset = clampf(-body_rel * 0.35, -0.45, 0.45) if free_move else -body_rel
	aim_mod.is_pistol = (wname() == "pistol")
	var can_align := not free_move and reload_left <= 0.0 and _throw_t <= 0.0 and _knife_t <= 0.0 and st != "air"
	aim_mod.weapon_align = (1.0 if (combat_mode or diag_back or local_v.z > 0.25) else 0.75) if can_align else 0.0
	aim_mod.lean = _lean
	aim_mod.peek = _peek_t
	aim_mod.recoil = kick * 0.055
