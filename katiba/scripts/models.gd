class_name Models
## تحميل الجندي والأسلحة، الخامات الواقعية (PBR مع تمويه ونسيج وملمس مطفي)، وشجرة الأنيميشن ثنائية الاتجاه (BlendSpace2D)

const UPPER := [
	"Spine", "Spine1", "Spine2", "Neck", "Neck1", "Head",
	"LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
	"LeftHandThumb1", "LeftHandThumb2", "LeftHandThumb3",
	"LeftHandIndex1", "LeftHandIndex2", "LeftHandIndex3",
	"LeftHandMiddle1", "LeftHandMiddle2", "LeftHandMiddle3",
	"LeftHandRing1", "LeftHandRing2", "LeftHandRing3",
	"LeftHandPinky1", "LeftHandPinky2", "LeftHandPinky3",
	"RightShoulder", "RightArm", "RightForeArm", "RightHand",
	"RightHandThumb1", "RightHandThumb2", "RightHandThumb3",
	"RightHandIndex1", "RightHandIndex2", "RightHandIndex3",
	"RightHandMiddle1", "RightHandMiddle2", "RightHandMiddle3",
	"RightHandRing1", "RightHandRing2", "RightHandRing3",
	"RightHandPinky1", "RightHandPinky2", "RightHandPinky3",
]
const LOOPS := ["idle", "walk", "walk_b", "strafe_l", "strafe_r", "jog", "run", "crouch", "crouch_walk", "air"]

static var _scenes := {}
static var _mats := {}
static var _norms := {}
static var _tex := {}


static func _load_tex(p: String) -> Texture2D:
	if not _tex.has(p):
		_tex[p] = load(p)
	return _tex[p]


static func _scene(p: String) -> PackedScene:
	if not _scenes.has(p):
		_scenes[p] = load(p)
	return _scenes[p]


## تمويه عسكري متعدد الدرجات
static func camo(cols: Array, seed := 1, scale := 0.14) -> Texture2D:
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.36, 0.56, 0.74])
	g.colors = PackedColorArray(cols)
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = scale
	n.fractal_octaves = 3
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.noise = n
	t.color_ramp = g
	t.generate_mipmaps = true
	return t


## خريطة نتوءات (Normal Map) ناعمة تعطي ملمس قماش/بوليمر/معدن واقعي تحت الإضاءة
static func _micro_normal(key: String, freq: float, bump: float, seed := 11) -> Texture2D:
	if _norms.has(key):
		return _norms[key]
	var n := FastNoiseLite.new()
	n.seed = seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = freq
	n.fractal_octaves = 3
	var t := NoiseTexture2D.new()
	t.width = 128
	t.height = 128
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = bump
	t.noise = n
	t.generate_mipmaps = true
	_norms[key] = t
	return t


static func mat(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.roughness = 0.85
	match key:
		"ally_uniform":
			m.albedo_texture = camo([Color(0.56, 0.48, 0.35), Color(0.44, 0.37, 0.26), Color(0.34, 0.32, 0.22), Color(0.64, 0.56, 0.42)], 3, 0.14)
			m.normal_enabled = true
			m.normal_texture = _micro_normal("fabric", 0.35, 2.2, 5)
			m.normal_scale = 0.45
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 2.4
			m.roughness = 0.92
		"ally_gear":
			m.albedo_color = Color(0.36, 0.34, 0.24)
			m.normal_enabled = true
			m.normal_texture = _micro_normal("cordura", 0.5, 2.8, 7)
			m.normal_scale = 0.55
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 3.5
			m.roughness = 0.90
		"ally_helmet":
			m.albedo_color = Color(0.49, 0.42, 0.30)
			m.normal_enabled = true
			m.normal_texture = _micro_normal("polymer", 0.6, 1.5, 13)
			m.normal_scale = 0.3
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 4.0
			m.roughness = 0.74
		"ally_boots":
			m.albedo_color = Color(0.38, 0.29, 0.20)
			m.normal_enabled = true
			m.normal_texture = _micro_normal("cordura", 0.5, 2.8, 7)
			m.normal_scale = 0.5
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 3.0
			m.roughness = 0.94
		"chief_gear":
			m.albedo_color = Color(0.34, 0.38, 0.27)
			m.normal_enabled = true
			m.normal_texture = _micro_normal("cordura", 0.5, 2.8, 7)
			m.normal_scale = 0.55
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 3.5
			m.roughness = 0.86
		"enemy_uniform":
			m.albedo_texture = camo([Color(0.16, 0.16, 0.17), Color(0.22, 0.22, 0.23), Color(0.11, 0.11, 0.12), Color(0.27, 0.27, 0.28)], 9, 0.14)
			m.normal_enabled = true
			m.normal_texture = _micro_normal("fabric", 0.35, 2.2, 5)
			m.normal_scale = 0.45
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 2.4
			m.roughness = 0.88
		"enemy_gear":
			m.albedo_color = Color(0.10, 0.10, 0.11)
			m.normal_enabled = true
			m.normal_texture = _micro_normal("cordura", 0.5, 2.8, 7)
			m.normal_scale = 0.5
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 3.5
			m.roughness = 0.82
		"enemy_helmet":
			m.albedo_color = Color(0.13, 0.13, 0.14)
			m.roughness = 0.55
			m.metallic = 0.12
		"enemy_boots":
			m.albedo_color = Color(0.09, 0.09, 0.10)
			m.roughness = 0.78
		"goggles":
			m.albedo_color = Color(0.05, 0.07, 0.09)
			m.metallic = 0.65
			m.roughness = 0.14
		"skin":
			m.albedo_color = Color(0.67, 0.48, 0.35)
			m.roughness = 0.68
		"hair":
			m.albedo_color = Color(0.14, 0.10, 0.08)
			m.roughness = 0.98
		"mask": # لثام المرتزقة
			m.albedo_color = Color(0.10, 0.10, 0.11)
			m.roughness = 0.94
		"black":
			m.albedo_color = Color(0.08, 0.08, 0.09)
			m.roughness = 0.72
		"gun_dark":
			m.albedo_color = Color(0.10, 0.10, 0.115)
			m.metallic = 0.52
			m.roughness = 0.42
			m.normal_enabled = true
			m.normal_texture = _micro_normal("polymer", 0.6, 1.5, 13)
			m.normal_scale = 0.25
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 6.0
		"gun_metal":
			m.albedo_color = Color(0.32, 0.33, 0.35)
			m.metallic = 0.88
			m.roughness = 0.30
		"gun_tan":
			m.albedo_color = Color(0.44, 0.36, 0.25)
			m.metallic = 0.08
			m.roughness = 0.72
			m.normal_enabled = true
			m.normal_texture = _micro_normal("polymer", 0.6, 1.5, 13)
			m.normal_scale = 0.35
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 6.0
		"gun_rubber":
			m.albedo_color = Color(0.07, 0.07, 0.075)
			m.roughness = 0.92
		"gun_glass":
			m.albedo_color = Color(0.06, 0.14, 0.18)
			m.metallic = 0.85
			m.roughness = 0.08
		"gun_reticle":
			m.albedo_color = Color(1.0, 0.15, 0.08)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.emission_enabled = true
			m.emission = Color(1.0, 0.18, 0.08)
			m.emission_energy_multiplier = 3.5
		"gun_tritium":
			m.albedo_color = Color(0.25, 1.0, 0.35)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.emission_enabled = true
			m.emission = Color(0.25, 1.0, 0.35)
			m.emission_energy_multiplier = 3.0
	_mats[key] = m
	return m


## خامة PBR واقعية لجسم/رأس الجندي الحقيقي لكل فصيل (مع خرائط النتوءات الطبيعية)
static func _soldier_mat(team: String, is_head: bool) -> StandardMaterial3D:
	var key := "sol_%s_%s_%d" % [team, "head" if is_head else "body", 1 if Game.lite else 0]
	if _mats.has(key):
		return _mats[key]
	var t := team if team in ["ally", "chief", "enemy"] else "ally"
	var m := StandardMaterial3D.new()
	m.albedo_texture = _load_tex("res://models/tex/soldier_%s_%s.png" % [t, "head" if is_head else "body"])
	if not Game.lite:
		m.normal_enabled = true
		m.normal_texture = _load_tex("res://models/tex/soldier_%s_normal.png" % ("head" if is_head else "body"))
		m.normal_scale = 0.85 if not is_head else 0.65
	m.roughness = 0.72 if is_head else 0.88
	m.metallic = 0.04
	m.metallic_specular = 0.25
	_mats[key] = m
	return m


## team: "ally" أو "enemy" أو "chief" (النقيب سلطان). full_props=true للاعب فقط لتخفيف الحمل على التابلت!
static func soldier(team: String, full_props := true) -> Node3D:
	var use_mob := (Game.mobile or "mob=1" in OS.get_cmdline_user_args()) and ResourceLoader.exists("res://models/glb/soldier_mobile.glb")
	var s: Node3D = _scene("res://models/glb/soldier_mobile.glb" if use_mob else "res://models/glb/soldier.glb").instantiate()
	var m_body := _soldier_mat(team, false)
	var m_head := _soldier_mat(team, true)
	for n_mi in s.find_children("*", "MeshInstance3D", true, false):
		var mi := n_mi as MeshInstance3D
		var nm := String(mi.name)
		if nm.begins_with("Soldier_head"):
			var sc: int = mi.get_surface_override_material_count()
			for idx in sc:
				var orig: Material = mi.mesh.surface_get_material(idx) if mi.mesh else null
				var is_h: bool = (orig != null and orig.resource_name.to_lower().find("head") >= 0) or (sc > 1 and idx == 1)
				mi.set_surface_override_material(idx, m_head if is_h else m_body)
		else:
			mi.material_override = m_body
	var ap: AnimationPlayer = s.find_child("AnimationPlayer", true, false)
	for a in LOOPS:
		if ap.has_animation(a):
			ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	var sk: Skeleton3D = s.find_child("Skeleton3D", true, false)
	var aim := SkeletonModifier3D.new()
	aim.set_script(load("res://scripts/aim_mod.gd"))
	aim.name = "Aim"
	sk.add_child(aim)
	if full_props or not Game.mobile:
		var hm := BoneAttachment3D.new()
		hm.name = "HandRMount"
		hm.bone_name = "RightHand"
		sk.add_child(hm)
		var hg := grenade()
		hg.name = "HeldGrenade"
		var inv_s := _bone_inv_scale(sk)
		hg.scale = Vector3.ONE * inv_s
		hg.position = Vector3(0.02, 0.08, 0.03) * inv_s
		hg.visible = false
		hm.add_child(hg)
		var hk := knife()
		hk.name = "HeldKnife"
		hk.scale = Vector3.ONE * inv_s * 1.15
		hk.position = Vector3(0.02, 0.09, 0.02) * inv_s
		hk.rotation_degrees = Vector3(-75, 0, 90)
		hk.visible = false
		hm.add_child(hk)
		var hl := BoneAttachment3D.new()
		hl.name = "HandLMount"
		hl.bone_name = "LeftHand"
		sk.add_child(hl)
		for wm in ["rifle", "sniper", "pistol"]:
			var mg := magazine(wm)
			mg.name = "HeldMag_" + wm
			mg.scale = Vector3.ONE * inv_s * 0.92
			mg.position = Vector3(-0.01, 0.08, 0.02) * inv_s
			mg.rotation_degrees = Vector3(0, 90, 82)
			mg.visible = false
			hl.add_child(mg)
	_tree(s, ap)
	return s


static func _bone_inv_scale(sk: Skeleton3D) -> float:
	var s := sk.global_basis.get_scale().x if sk.is_inside_tree() else sk.scale.x
	var p := sk.get_parent() as Node3D
	if not sk.is_inside_tree():
		while p != null:
			s *= p.scale.x
			p = p.get_parent() as Node3D
	return 1.0 / maxf(absf(s), 0.0001)


static func _tree(s: Node3D, ap: AnimationPlayer) -> void:
	var bt := AnimationNodeBlendTree.new()

	# فضاء مزج ثنائي الأبعاد للحركة أثناء الوقوف: نقاط مطابقة 1:1 لسرعة المشي التكتيكي ثم الهرولة ثم الركض!
	var bs := AnimationNodeBlendSpace2D.new()
	bs.min_space = Vector2(-1.2, -1.2)
	bs.max_space = Vector2(1.2, 2.0)
	var pts := [
		["idle", Vector2(0.0, 0.0)],
		["walk", Vector2(0.0, 1.0)],
		["jog", Vector2(0.0, 1.45)],
		["walk_b", Vector2(0.0, -0.88)],
		["strafe_l", Vector2(-0.92, 0.0)],
		["strafe_r", Vector2(0.92, 0.0)],
		["run", Vector2(0.0, 1.90)],
	]
	for p in pts:
		if ap.has_animation(p[0]):
			var an := AnimationNodeAnimation.new()
			an.animation = p[0]
			bs.add_blend_point(an, p[1], -1, p[0])
	bt.add_node("move", bs)

	var loco := AnimationNodeTransition.new()
	loco.xfade_time = 0.16
	for st in ["stand", "crouch", "crouch_walk", "air"]:
		loco.add_input(st)
	bt.add_node("loco", loco)
	bt.connect_node("loco", 0, "move")
	for idx in 3:
		var nm: String = ["crouch", "crouch_walk", "air"][idx]
		var an := AnimationNodeAnimation.new()
		an.animation = nm if ap.has_animation(nm) else "idle"
		bt.add_node(nm, an)
		bt.connect_node("loco", idx + 1, nm)

	var ts := AnimationNodeTimeScale.new()
	bt.add_node("speed", ts)
	bt.connect_node("speed", 0, "loco")

	# طبقة تثبيت الجزء العلوي (Upper Body Aim Overlay):
	# عند التصويب أو إطلاق النار أو الرجوع للخلف، تبقى الأرجل تتحرك بحركة المشي/الرجوع الطبيعية 100%،
	# بينما يثبت الصدر والكتفان والذراعان والسلاح في وضعية التصويب الأمامية المستقيمة (بدل ميل السلاح للجنب)!
	var aim_up := AnimationNodeBlend2.new()
	aim_up.filter_enabled = true
	if ap.has_animation("idle"):
		var ida := ap.get_animation("idle")
		for i in ida.get_track_count():
			var p := ida.track_get_path(i)
			if p.get_subname_count() > 0 and String(p.get_subname(0)) in UPPER:
				aim_up.set_filter_path(p, true)
	bt.add_node("aim_upper", aim_up)
	var aim_a := AnimationNodeAnimation.new()
	aim_a.animation = "idle"
	bt.add_node("aim_pose", aim_a)
	bt.connect_node("aim_upper", 0, "speed")
	bt.connect_node("aim_upper", 1, "aim_pose")

	var shot := AnimationNodeOneShot.new()
	shot.fadein_time = 0.14
	shot.fadeout_time = 0.18
	shot.filter_enabled = true
	if ap.has_animation("reload"):
		var rl := ap.get_animation("reload")
		for i in rl.get_track_count():
			var p := rl.track_get_path(i)
			if p.get_subname_count() > 0 and String(p.get_subname(0)) in UPPER:
				shot.set_filter_path(p, true)
	bt.add_node("reload", shot)
	var ra := AnimationNodeAnimation.new()
	ra.animation = "reload"
	bt.add_node("reload_anim", ra)
	var rts := AnimationNodeTimeScale.new()
	bt.add_node("reload_speed", rts)
	bt.connect_node("reload_speed", 0, "reload_anim")
	bt.connect_node("reload", 0, "aim_upper")
	bt.connect_node("reload", 1, "reload_speed")

	# حركة رمي القنبلة بالجزء العلوي (تشتغل حتى وأنت تمشي أو تركض!)
	var th := AnimationNodeOneShot.new()
	th.fadein_time = 0.10
	th.fadeout_time = 0.16
	th.filter_enabled = true
	if ap.has_animation("throw"):
		var ta := ap.get_animation("throw")
		for i in ta.get_track_count():
			var p := ta.track_get_path(i)
			if p.get_subname_count() > 0 and String(p.get_subname(0)) in UPPER:
				th.set_filter_path(p, true)
	bt.add_node("throw", th)
	var tha := AnimationNodeAnimation.new()
	tha.animation = "throw" if ap.has_animation("throw") else "reload"
	bt.add_node("throw_anim", tha)
	bt.connect_node("throw", 0, "reload")
	bt.connect_node("throw", 1, "throw_anim")

	var life := AnimationNodeTransition.new()
	life.xfade_time = 0.15
	life.add_input("alive")
	life.add_input("dead")
	bt.add_node("life", life)
	var da := AnimationNodeAnimation.new()
	da.animation = "die"
	bt.add_node("die", da)
	bt.connect_node("life", 0, "throw")
	bt.connect_node("life", 1, "die")
	bt.connect_node("output", 0, "life")

	var at := AnimationTree.new()
	at.name = "Tree"
	at.tree_root = bt
	s.add_child(at)
	at.anim_player = at.get_path_to(ap)
	at.active = true
	at.set("parameters/loco/transition_request", "stand")
	at.set("parameters/move/blend_position", Vector2.ZERO)
	at.set("parameters/speed/scale", 1.0)
	at.set("parameters/aim_upper/blend_amount", 0.0)
	at.set("parameters/reload_speed/scale", 1.85)
	at.set("parameters/life/transition_request", "alive")


## سلاح. view=true: نسخة اليد (منظور أول) بدون ظل
static func weapon(w: String, view := false) -> Node3D:
	var n: Node3D = _scene("res://models/glb/%s.glb" % w).instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var part := String(mi.name).split(".")[0].split("_")[0]
		mi.material_override = mat("gun_" + part)
		if view:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## أيدي وقفازات المنظور الأول المنحوتة في Blender خصيصاً لكل سلاح
static func fp_arms(w: String) -> Node3D:
	var n: Node3D = _scene("res://models/glb/fp_arms_%s.glb" % w).instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var part := String(mi.name).split(".")[0].split("_")[0]
		match part:
			"uniform": mi.material_override = mat("ally_uniform")
			"gear": mi.material_override = mat("ally_gear")
			_: mi.material_override = mat("black")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## قنبلة يدوية ثلاثية الأبعاد واقعية
static func grenade(view := false) -> Node3D:
	var n: Node3D = _scene("res://models/glb/grenade.glb").instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var part := String(mi.name).split(".")[0].split("_")[0]
		match part:
			"tan": mi.material_override = mat("chief_gear")
			"metal": mi.material_override = mat("gun_metal")
			_: mi.material_override = mat("gun_dark")
		if view:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## مخزن رصاص ثلاثي الأبعاد مستقل (للرمي على الأرض عند التفريغ وللمسك باليد اليسار عند تركيب الجديد!)
static func magazine(w: String, view := false) -> Node3D:
	var path := "res://models/glb/mag_%s.glb" % w
	if not ResourceLoader.exists(path):
		path = "res://models/glb/mag_rifle.glb"
	var n: Node3D = _scene(path).instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var part := String(mi.name).split(".")[0].split("_")[0]
		mi.material_override = mat("gun_" + part)
		if view:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## إظهار/إخفاء مخزن السلاح داخل بيت المخزن (يُخفى لحظة سحب المخزن الفارغ ويُظهر لحظة تركيب الجديد!)
static func set_gun_mag(gun_node: Node3D, show: bool) -> void:
	if gun_node == null or not is_instance_valid(gun_node):
		return
	var mg := gun_node.find_child("Mag", true, false) as Node3D
	if mg:
		mg.visible = show


## موقع بيت المخزن الفعلي في العالم (عشان المخزن الفارغ ينفصل ويطيح من مكانه بالضبط!)
static func mag_world_pos(gun_node: Node3D, w: String) -> Vector3:
	if gun_node == null or not is_instance_valid(gun_node):
		return Vector3.ZERO
	var local_c := Vector3(0.0, -0.068, -0.168)
	if w == "sniper":
		local_c = Vector3(0.0, -0.024, -0.164)
	elif w == "pistol":
		local_c = Vector3(0.0, -0.034, 0.008)
	return gun_node.to_global(local_c)


## إظهار/إخفاء المخزن الجديد في يد الجندي اليسار أثناء التعشيق
static func held_mag(s: Node3D, w: String, show: bool) -> void:
	if s == null or not is_instance_valid(s):
		return
	var hl := s.find_child("HandLMount", true, false) as Node3D
	if hl == null:
		return
	for c in hl.get_children():
		if c is Node3D:
			(c as Node3D).visible = show and c.name == ("HeldMag_" + w)


## سكين قتال تكتيكية ثلاثية الأبعاد
static func knife(view := false) -> Node3D:
	var n: Node3D = _scene("res://models/glb/knife.glb").instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var part := String(mi.name).split(".")[0].split("_")[0]
		match part:
			"metal": mi.material_override = mat("gun_metal")
			"rubber": mi.material_override = mat("gun_rubber")
			_: mi.material_override = mat("gun_dark")
		if view:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## إظهار/إخفاء السكين داخل يد الجندي اليمين وقت الاغتيال أو الطعن
static func held_knife(s: Node3D, show: bool) -> void:
	var hk := s.find_child("HeldKnife", true, false) as Node3D
	if hk:
		hk.visible = show


## إظهار/إخفاء القنبلة داخل يد الجندي اليمين
static func held_grenade(s: Node3D, show: bool) -> void:
	var hg := s.find_child("HeldGrenade", true, false) as Node3D
	if hg:
		hg.visible = show


## موقع اليد اليمين الفعلي في العالم (عشان القنبلة تنطلق من يد الجندي بالضبط!)
static func hand_r_pos(s: Node3D) -> Vector3:
	var hm := s.find_child("HandRMount", true, false) as Node3D
	if hm:
		return hm.global_position
	return s.global_position + Vector3.UP * 1.45


## نقاط مسك اليد اليسار على الواقي الأمامي لكل سلاح (المقاس في فضاء السلاح بالأمتار)
const GRIPS := {
	"rifle": [Vector3(0.0, -0.02, 0.0), Vector3(-0.015, -0.015, -0.29)],
	"sniper": [Vector3(0.0, -0.02, 0.0), Vector3(-0.015, 0.005, -0.32)],
	"pistol": [Vector3(0.0, -0.02, 0.0), Vector3(-0.018, -0.025, -0.01)],
}
## إزاحة السلاح داخل كف اليد اليمين (بالمتر قبل تعويض مقياس Mixamo)
## في RightHand: +Y للأمام على امتداد الماسورة، +X للأعلى، +Z لليسار نحو اليد اليسرى
const GUN_OFFSETS := {
	"rifle": Vector3(0.028, 0.072, 0.015),
	"sniper": Vector3(0.032, 0.082, 0.018),
	"pistol": Vector3(0.024, 0.062, 0.014),
}
const GUN_SCALES := {"rifle": 0.92, "sniper": 0.88, "pistol": 0.92}


## يركّب السلاح مباشرة داخل كف اليد اليمين (RightHand) بمحاذاة دقيقة مع اتجاه اليد اليسار في حركات الموشن كابتشر،
## ويضبط اليد اليسار على الواقي الأمامي للسلاح بـ TwoBoneIK3D مرن لانثناء كوع بشري طبيعي!
static func attach_weapon(s: Node3D, w: String, with_ik := true) -> Node3D:
	var sk: Skeleton3D = s.find_child("Skeleton3D", true, false)
	var ba: BoneAttachment3D = sk.get_node_or_null("GunMount")
	if ba == null:
		ba = BoneAttachment3D.new()
		ba.name = "GunMount"
		ba.bone_name = "RightHand"
		sk.add_child(ba)
	for c in ba.get_children():
		ba.remove_child(c)
		c.queue_free()
	var g := weapon(w)
	g.name = "Gun"
	var inv_s := _bone_inv_scale(sk)
	var sc: float = GUN_SCALES.get(w, 0.92) * inv_s
	var off: Vector3 = GUN_OFFSETS.get(w, Vector3(0.032, 0.095, 0.022)) * inv_s
	var barrel_dir := (Vector3(-0.05, 0.92, 0.39) if w != "pistol" else Vector3(-0.04, 0.97, 0.22)).normalized()
	var up_hint := Vector3(0.985, 0.06, 0.15).normalized()
	var gun_z := -barrel_dir
	var gun_x := up_hint.cross(gun_z).normalized()
	var gun_y := gun_z.cross(gun_x).normalized()
	var gun_basis := Basis(gun_x, gun_y, gun_z)
	g.transform = Transform3D(gun_basis * Basis.from_scale(Vector3.ONE * sc), off)
	g.set_meta("base_xf", g.transform)
	ba.add_child(g)
	if not with_ik:
		return g
	var tr_l := Node3D.new()
	tr_l.name = "GripL"
	tr_l.position = GRIPS[w][1]
	g.add_child(tr_l)
	# تثبيت نقطة توجيه الكوع الأيسر (PoleL) على الصدر العلوي (Spine2) ليبقى الكوع مثنياً للأسفل بشكل بشري طبيعي
	var cm: BoneAttachment3D = sk.get_node_or_null("ChestPoleMount")
	if cm == null:
		cm = BoneAttachment3D.new()
		cm.name = "ChestPoleMount"
		cm.bone_name = "Spine2"
		sk.add_child(cm)
	var ik: TwoBoneIK3D = sk.get_node_or_null("IKL")
	if ik == null:
		ik = TwoBoneIK3D.new()
		ik.name = "IKL"
		sk.add_child(ik)
		var pole := Node3D.new()
		pole.name = "PoleL"
		cm.add_child(pole)
		# في فضاء Spine2: (-X/-Z لليسار وللأسفل -Y) يوجّه الكوع الأيسر لأسفل الصدر بوضوح
		pole.position = Vector3(0.28, -0.32, 0.24) * inv_s
		ik.setting_count = 1
		ik.set_root_bone_name(0, "LeftArm")
		ik.set_middle_bone_name(0, "LeftForeArm")
		ik.set_end_bone_name(0, "LeftHand")
		ik.set_pole_node(0, ik.get_path_to(pole))
	ik.set_target_node(0, ik.get_path_to(tr_l))
	ik.influence = 0.85
	return g


## يد يسار حرة وقت التعبئة أو رمي القنبلة أو الموت
static func hands(s: Node3D, left: float, _right: float) -> void:
	var sk: Skeleton3D = s.find_child("Skeleton3D", true, false)
	var l: SkeletonModifier3D = sk.get_node_or_null("IKL")
	if l:
		l.influence = left * 0.85
