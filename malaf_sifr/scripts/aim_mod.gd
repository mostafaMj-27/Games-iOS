extends SkeletonModifier3D
## تنعيم حركة الجذع العلوي والصدر والرأس بسلاسة بشرية على هيكل Mixamo الواقعي + ميلان PUBG Peek بدقة فضاء الجندي

var pitch := 0.0
var yaw_offset := 0.0
var weapon_align := 0.0 # 0..1: محاذاة تلقائية لماسورة السلاح نحو الهدف (تعوّض التواء الحوض في walk_b وغيرها!)
var is_pistol := false
var lean := 0.0
var peek := 0.0 # -1 ميلان يسار، +1 ميلان يمين (PUBG Peek & Fire)
var recoil := 0.0
var flinch := 0.0 # ردة فعل وارتعاش الجندي عند إصابته بطلقة!
var flinch_dir := 0.0
var _sm_pitch := 0.0
var _sm_yaw := 0.0
var _sm_align := 0.0
var _sm_lean := 0.0
var _sm_peek := 0.0
var _sm_recoil := 0.0
var _sm_flinch := 0.0
var _t := 0.0
var _spine := -1
var _spine1 := -1
var _spine2 := -1
var _head := -1
var _right_hand := -1


func _apply_model_rot(sk: Skeleton3D, idx: int, q_model: Quaternion) -> void:
	if idx < 0:
		return
	var gb := sk.get_bone_global_pose(idx).basis.orthonormalized()
	# نحوّل الدوران المطلوب في فضاء الجندي (+X يمين، +Y فوق، -Z أمام) إلى فضاء العظمة المحلي بدقة!
	var q_local := (gb.inverse() * Basis(q_model) * gb).get_rotation_quaternion()
	sk.set_bone_pose_rotation(idx, (sk.get_bone_pose_rotation(idx) * q_local).normalized())


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _spine2 < 0:
		_spine = sk.find_bone("Spine")
		_spine1 = sk.find_bone("Spine1")
		_spine2 = sk.find_bone("Spine2")
		_head = sk.find_bone("Head")
		_right_hand = sk.find_bone("RightHand")
	if _spine2 < 0:
		return
	var dt := clampf(get_process_delta_time(), 0.001, 0.05)
	_t += dt
	var k := minf(1.0, dt * 12.0)
	_sm_pitch = lerpf(_sm_pitch, clampf(pitch, -1.15, 1.15), k)
	_sm_align = lerpf(_sm_align, clampf(weapon_align, 0.0, 1.0), minf(1.0, dt * 14.0))
	_sm_lean = lerpf(_sm_lean, clampf(lean, -0.25, 0.25), minf(1.0, dt * 9.5))
	_sm_peek = lerpf(_sm_peek, clampf(peek, -1.0, 1.0), minf(1.0, dt * 12.5))
	_sm_recoil = lerpf(_sm_recoil, recoil, minf(1.0, dt * 22.0))
	flinch = move_toward(flinch, 0.0, dt * 4.2)
	_sm_flinch = lerpf(_sm_flinch, flinch, minf(1.0, dt * 26.0))

	# تحويل محاور الجندي (+X يمين، +Y فوق، -Z أمام) تلقائياً لفضاء Skeleton3D (يعالج دوران الهيكل 180° بدقة 100%)
	var to_sk := Basis.IDENTITY
	var n: Node = sk
	while n != null and n != sk.owner and n.name != "Body":
		if n is Node3D:
			to_sk = (n as Node3D).transform.basis.orthonormalized().inverse() * to_sk
		n = n.get_parent()
	var ax_right := (to_sk * Vector3.RIGHT).normalized()
	var ax_up := (to_sk * Vector3.UP).normalized()
	var ax_fwd := (to_sk * Vector3.FORWARD).normalized()

	# قياس الانحراف الفعلي لماسورة السلاح عن الاتجاه الأمامي (مثلاً التواء الحوض 58° في walk_b) وتعويضه تلقائياً!
	var want_yaw := yaw_offset
	if _sm_align > 0.01 and _right_hand >= 0:
		var barrel_local := (Vector3(-0.04, 0.97, 0.22) if is_pistol else Vector3(-0.05, 0.92, 0.39)).normalized()
		var rh_gb := sk.get_bone_global_pose(_right_hand).basis.orthonormalized()
		var barrel_body := to_sk.inverse() * (rh_gb * barrel_local)
		var raw_gun_yaw := atan2(-barrel_body.x, -barrel_body.z)
		var aligned_yaw := wrapf(yaw_offset - raw_gun_yaw, -PI, PI)
		want_yaw = lerpf(yaw_offset, aligned_yaw, _sm_align)
	# نطاق التفاف كافٍ (~78°) لتثبيت السلاح تماماً للأمام حتى مع التواء الحوض أثناء الرجوع للخلف والمشي القطري
	_sm_yaw = lerpf(_sm_yaw, clampf(want_yaw, -1.36, 1.36), minf(1.0, dt * 16.0))

	# ميلان الرأس والجذع بأسلوب PUBG الحقيقي:
	# بقاعدة اليد اليمنى حول ax_fwd (أمام الجندي -Z): موجب يميل الجذع والصدر والسلاح والراس نحو يمين الجندي (+X)!
	# وسالب يميل نحو يسار الجندي (-X)!
	var peek_roll := _sm_peek * 0.66 # ~38° ميلان تكتيكي واضح ومطابق لببجي
	var breath := sin(_t * 2.1) * 0.010
	var sway := sin(_t * 1.1) * 0.006
	# aim_mod.pitch سالب عند النظر للأعلى -> نستخدم -total_pitch حول ax_right ليرفع السلاح للأعلى!
	var pitch_ang := -(_sm_pitch - _sm_recoil - _sm_flinch * 0.48)
	var fl_roll := _sm_flinch * flinch_dir * 0.36

	# توزيع طبيعي وناعم عبر الفقرات الثلاث بمجموع 1.00 بالضبط (0.28 + 0.34 + 0.38) لتوجيه السلاح نحو النيشان بدقة 0°!
	var q0 := Quaternion(ax_up, _sm_yaw * 0.28) * Quaternion(ax_right, pitch_ang * 0.24 + breath * 0.3) * Quaternion(ax_fwd, _sm_lean * 0.35 + peek_roll * 0.30 + fl_roll * 0.3 + sway)
	var q1 := Quaternion(ax_up, _sm_yaw * 0.34) * Quaternion(ax_right, pitch_ang * 0.32 + breath * 0.5) * Quaternion(ax_fwd, _sm_lean * 0.35 + peek_roll * 0.36 + fl_roll * 0.4)
	var q2 := Quaternion(ax_up, _sm_yaw * 0.38) * Quaternion(ax_right, pitch_ang * 0.34 + breath * 0.6) * Quaternion(ax_fwd, _sm_lean * 0.30 + peek_roll * 0.34 + fl_roll * 0.3 - sway * 0.5)
	_apply_model_rot(sk, _spine, q0)
	_apply_model_rot(sk, _spine1, q1)
	_apply_model_rot(sk, _spine2, q2)
	if _head >= 0:
		var qh := Quaternion(ax_up, clampf(yaw_offset - _sm_yaw, -0.45, 0.45) * 0.5) * Quaternion(ax_right, pitch_ang * 0.14 - breath * 0.5) * Quaternion(ax_fwd, -_sm_lean * 0.45 + peek_roll * 0.10)
		_apply_model_rot(sk, _head, qh)
