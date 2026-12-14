class_name SpyModels
extends RefCounted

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

const GRIPS := {
	"rifle": [Vector3(0.0, -0.02, 0.0), Vector3(-0.015, -0.015, -0.29)],
	"pistol": [Vector3(0.0, -0.02, 0.0), Vector3(-0.018, -0.025, -0.01)],
}
const GUN_OFFSETS := {
	"rifle": Vector3(0.028, 0.072, 0.015),
	"pistol": Vector3(0.024, 0.062, 0.014),
}
const GUN_SCALES := {"rifle": 0.92, "pistol": 0.94}

static var _mat_cache: Dictionary = {}
static var _scene_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _shader_cache: Dictionary = {}
static var _kit_root: Node3D = null

static func clear_cache() -> void:
	_mat_cache.clear()
	_scene_cache.clear()
	_tex_cache.clear()
	_shader_cache.clear()
	if _kit_root != null and is_instance_valid(_kit_root):
		_kit_root.queue_free()
	_kit_root = null

static func get_kit_mesh(part_name: String) -> Mesh:
	if _kit_root == null or not is_instance_valid(_kit_root):
		var sc := _load_scene("res://models/glb/kit.glb")
		if sc:
			_kit_root = sc.instantiate()
	if _kit_root == null:
		return null
	var mi := _kit_root.find_child(part_name, true, false) as MeshInstance3D
	return mi.mesh if mi else null

static func _load_tex(p: String) -> Texture2D:
	if not _tex_cache.has(p) and ResourceLoader.exists(p):
		_tex_cache[p] = load(p)
	return _tex_cache.get(p, null)

static func _load_scene(p: String) -> PackedScene:
	if not _scene_cache.has(p) and ResourceLoader.exists(p):
		_scene_cache[p] = load(p)
	return _scene_cache.get(p, null)

static func _load_shader(p: String) -> Shader:
	if not _shader_cache.has(p) and ResourceLoader.exists(p):
		_shader_cache[p] = load(p)
	return _shader_cache.get(p, null)

static func make_pbr_mat(key: String, diff_path: String, nor_path: String = "", emit_path: String = "",
		uv_scale: Vector3 = Vector3.ONE, roughness: float = 0.65, metallic: float = 0.0,
		albedo_tint: Color = Color.WHITE, triplanar: bool = false) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo_tint
	m.roughness = roughness
	m.metallic = metallic
	m.uv1_scale = uv_scale
	m.uv1_triplanar = triplanar
	if diff_path != "":
		m.albedo_texture = _load_tex(diff_path)
	if nor_path != "":
		m.normal_enabled = true
		m.normal_texture = _load_tex(nor_path)
		m.normal_scale = 0.9
	if emit_path != "":
		m.emission_enabled = true
		m.emission_texture = _load_tex(emit_path)
		m.emission = Color(1.0, 0.84, 0.56)
		m.emission_energy_multiplier = 2.1
	_mat_cache[key] = m
	return m

static func make_flat_mat(key: String, col: Color, roughness: float = 0.72, metallic: float = 0.0, emit: Color = Color.BLACK, emit_energy: float = 0.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	m.metallic = metallic
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_energy
	_mat_cache[key] = m
	return m

static func make_wet_asphalt_mat() -> ShaderMaterial:
	var key := "sh_wet_asphalt"
	if _mat_cache.has(key):
		return _mat_cache[key]
	var sm := ShaderMaterial.new()
	sm.shader = _load_shader("res://shaders/wet_asphalt.gdshader")
	sm.set_shader_parameter("albedo_tex", _load_tex("res://assets/ground/aerial_asphalt_01_diff.jpg"))
	sm.set_shader_parameter("normal_tex", _load_tex("res://assets/ground/aerial_asphalt_01_nor.jpg"))
	sm.set_shader_parameter("tint", Color(0.45, 0.50, 0.58))
	sm.set_shader_parameter("uv_scale", 0.16)
	sm.set_shader_parameter("wetness", 0.82)
	_mat_cache[key] = sm
	return sm

static func make_water_mat() -> ShaderMaterial:
	var key := "sh_night_water"
	if _mat_cache.has(key):
		return _mat_cache[key]
	var sm := ShaderMaterial.new()
	sm.shader = _load_shader("res://shaders/water.gdshader")
	sm.set_shader_parameter("deep", Color(0.015, 0.045, 0.09))
	sm.set_shader_parameter("shallow", Color(0.04, 0.14, 0.22))
	sm.set_shader_parameter("waves", _load_tex("res://assets/ground/aerial_asphalt_01_nor.jpg"))
	_mat_cache[key] = sm
	return sm

static func build_light_beam(top_r: float, bot_r: float, length: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = length
	cm.radial_segments = 16
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	mi.mesh = cm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	sm.shader = _load_shader("res://shaders/volumetric_beam.gdshader")
	sm.set_shader_parameter("beam_color", col)
	mi.material_override = sm
	return mi

static func _gun_part_mat(part: String) -> StandardMaterial3D:
	match part:
		"metal": return make_flat_mat("gm_metal", Color(0.28, 0.30, 0.33), 0.28, 0.88)
		"rubber": return make_flat_mat("gm_rub", Color(0.06, 0.06, 0.07), 0.92, 0.05)
		"glass": return make_flat_mat("gm_gls", Color(0.06, 0.14, 0.18), 0.08, 0.85)
		"reticle": return make_flat_mat("gm_ret", Color(1.0, 0.18, 0.08), 0.2, 0.0, Color(1.0, 0.18, 0.08), 3.0)
		"tritium": return make_flat_mat("gm_tri", Color(0.2, 1.0, 0.4), 0.2, 0.0, Color(0.2, 1.0, 0.4), 3.0)
		_: return make_flat_mat("gm_dark", Color(0.09, 0.10, 0.115), 0.36, 0.62)

static func _operative_mat(role: String, is_head: bool) -> StandardMaterial3D:
	var key := "opm_%s_%s" % [role, "h" if is_head else "b"]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	var tex_team := "enemy"
	var tint := Color.WHITE
	var rough := 0.56 if not is_head else 0.68
	match role:
		"player":
			# عميل استخبارات بزي أسود كحلي داكن مبلل بالمطر (وجه مكشوف من chief)
			tex_team = "chief" if is_head else "enemy"
			tint = Color(0.88, 0.90, 0.95) if is_head else Color(0.55, 0.64, 0.78)
			rough = 0.44 if not is_head else 0.66
		"officer":
			tex_team = "ally" if is_head else "enemy"
			tint = Color(0.92, 0.92, 0.95) if is_head else Color(0.45, 0.62, 0.92)
		"guard":
			tex_team = "ally" if is_head else "enemy"
			tint = Color(0.86, 0.88, 0.92) if is_head else Color(0.52, 0.62, 0.76)
		_:
			# مرتزقة الحلقة باللثام الداكن
			tex_team = "enemy"
			tint = Color(0.85, 0.82, 0.80)

	m.albedo_texture = _load_tex("res://models/tex/soldier_%s_%s.png" % [tex_team, "head" if is_head else "body"])
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = _load_tex("res://models/tex/soldier_%s_normal.png" % ("head" if is_head else "body"))
	m.normal_scale = 0.75 if not is_head else 0.58
	m.roughness = rough
	m.metallic = 0.08 if not is_head else 0.02
	m.metallic_specular = 0.42
	_mat_cache[key] = m
	return m

static func _bone_inv_scale(sk: Skeleton3D) -> float:
	var s := sk.global_basis.get_scale().x if sk.is_inside_tree() else sk.scale.x
	var p := sk.get_parent() as Node3D
	if not sk.is_inside_tree():
		while p != null:
			s *= p.scale.x
			p = p.get_parent() as Node3D
	return 1.0 / maxf(absf(s), 0.0001)

static func build_operative(role: String, weapon_name: String, suppressed: bool = false, with_ik: bool = true) -> Node3D:
	var body := Node3D.new()
	body.name = "Body"

	var sc := _load_scene("res://models/glb/soldier_mobile.glb")
	var s: Node3D = sc.instantiate()
	s.name = "Rig"
	body.add_child(s)

	var m_body := _operative_mat(role, false)
	var m_head := _operative_mat(role, true)
	for n_mi in s.find_children("*", "MeshInstance3D", true, false):
		var mi := n_mi as MeshInstance3D
		var nm := String(mi.name)
		if nm.begins_with("Soldier_head"):
			var cnt: int = mi.get_surface_override_material_count()
			for idx in cnt:
				var orig: Material = mi.mesh.surface_get_material(idx) if mi.mesh else null
				var is_h: bool = (orig != null and orig.resource_name.to_lower().find("head") >= 0) or (cnt > 1 and idx == 1)
				mi.set_surface_override_material(idx, m_head if is_h else m_body)
		else:
			mi.material_override = m_body

	var ap: AnimationPlayer = s.find_child("AnimationPlayer", true, false)
	if ap:
		for a in LOOPS:
			if ap.has_animation(a):
				ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR

	var sk: Skeleton3D = s.find_child("Skeleton3D", true, false)
	if sk:
		var aim := SkeletonModifier3D.new()
		aim.set_script(load("res://scripts/aim_mod.gd"))
		aim.name = "Aim"
		sk.add_child(aim)

		# سماعة استخباراتية زرقاء مضيئة للاعب على الرأس
		if role == "player":
			var head_ba := BoneAttachment3D.new()
			head_ba.name = "HeadMount"
			head_ba.bone_name = "Head"
			sk.add_child(head_ba)
			var inv_h := _bone_inv_scale(sk)
			var led := MeshInstance3D.new()
			var lm := SphereMesh.new()
			lm.radius = 0.015
			lm.height = 0.03
			led.mesh = lm
			led.scale = Vector3.ONE * inv_h
			led.position = Vector3(0.085, 0.055, 0.01) * inv_h
			led.material_override = make_flat_mat("spy_ear_led", Color(0.12, 0.92, 1.0), 0.1, 0.0, Color(0.12, 0.92, 1.0), 4.0)
			head_ba.add_child(led)

		# شارة RFID مضيئة على صدر ضابط المناوبة
		if role == "officer":
			var ch_ba := BoneAttachment3D.new()
			ch_ba.name = "BadgeMount"
			ch_ba.bone_name = "Spine2"
			sk.add_child(ch_ba)
			var inv_c := _bone_inv_scale(sk)
			var bdg := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.09, 0.07, 0.025)
			bdg.mesh = bm
			bdg.scale = Vector3.ONE * inv_c
			bdg.position = Vector3(0.09, 0.08, 0.14) * inv_c
			bdg.material_override = make_flat_mat("rfid_glow", Color(1.0, 0.80, 0.16), 0.2, 0.2, Color(1.0, 0.78, 0.14), 3.2)
			ch_ba.add_child(bdg)

		_attach_real_weapon(sk, weapon_name, suppressed, with_ik)

	if ap:
		_build_anim_tree(s, ap)

	return body

static func _attach_real_weapon(sk: Skeleton3D, w: String, suppressed: bool, with_ik: bool) -> void:
	var ba := BoneAttachment3D.new()
	ba.name = "GunMount"
	ba.bone_name = "RightHand"
	sk.add_child(ba)

	var sc := _load_scene("res://models/glb/%s.glb" % w)
	if sc == null:
		return
	var g: Node3D = sc.instantiate()
	g.name = "Gun"
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		var part := String(mi.name).split(".")[0].split("_")[0]
		mi.material_override = _gun_part_mat(part)

	# تركيب كاتم صوت معدني أسود مباشر على عقدة muzzle في pistol.glb ليكون على امتداد الماسورة بالملّي
	if suppressed and w == "pistol":
		var sup := MeshInstance3D.new()
		sup.name = "Suppressor"
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0145
		cm.bottom_radius = 0.0155
		cm.height = 0.175
		sup.mesh = cm
		sup.material_override = make_flat_mat("spy_sup", Color(0.04, 0.045, 0.055), 0.25, 0.92)
		sup.rotation_degrees.x = 90.0
		var mz := g.find_child("muzzle", true, false) as Node3D
		if mz != null:
			sup.position = Vector3(0.0, 0.0, -0.088)
			mz.add_child(sup)
		else:
			sup.position = Vector3(0.0, 0.032, -0.22)
			g.add_child(sup)

	var inv_s := _bone_inv_scale(sk)
	var sc_val: float = GUN_SCALES.get(w, 0.92) * inv_s
	var off: Vector3 = GUN_OFFSETS.get(w, Vector3(0.028, 0.072, 0.015)) * inv_s
	var barrel_dir := (Vector3(-0.05, 0.92, 0.39) if w != "pistol" else Vector3(-0.04, 0.97, 0.22)).normalized()
	var up_hint := Vector3(0.985, 0.06, 0.15).normalized()
	var gun_z := -barrel_dir
	var gun_x := up_hint.cross(gun_z).normalized()
	var gun_y := gun_z.cross(gun_x).normalized()
	g.transform = Transform3D(Basis(gun_x, gun_y, gun_z) * Basis.from_scale(Vector3.ONE * sc_val), off)
	ba.add_child(g)

	if not with_ik:
		return
	var tr_l := Node3D.new()
	tr_l.name = "GripL"
	tr_l.position = GRIPS.get(w, GRIPS["pistol"])[1]
	g.add_child(tr_l)

	var cm := BoneAttachment3D.new()
	cm.name = "ChestPoleMount"
	cm.bone_name = "Spine2"
	sk.add_child(cm)

	var ik := TwoBoneIK3D.new()
	ik.name = "IKL"
	sk.add_child(ik)
	var pole := Node3D.new()
	pole.name = "PoleL"
	cm.add_child(pole)
	pole.position = Vector3(0.28, -0.32, 0.24) * inv_s
	ik.setting_count = 1
	ik.set_root_bone_name(0, "LeftArm")
	ik.set_middle_bone_name(0, "LeftForeArm")
	ik.set_end_bone_name(0, "LeftHand")
	ik.set_pole_node(0, ik.get_path_to(pole))
	ik.set_target_node(0, ik.get_path_to(tr_l))
	ik.influence = 0.82

static func build_fp_pistol_rig(suppressed: bool = true) -> Node3D:
	# سلاح وأيدي المنظور الأول لتصويب «الكتيبة السابعة» (fp_arms_pistol + pistol بالكاتم على muzzle)
	var root := Node3D.new()
	root.name = "FPViewModel"

	var p_sc := _load_scene("res://models/glb/pistol.glb")
	if p_sc:
		var g: Node3D = p_sc.instantiate()
		g.name = "FPGun"
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			var part := String(mi.name).split(".")[0].split("_")[0]
			mi.material_override = _gun_part_mat(part)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if suppressed:
			var sup := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.0145
			cm.bottom_radius = 0.0155
			cm.height = 0.175
			sup.mesh = cm
			sup.material_override = make_flat_mat("spy_sup", Color(0.04, 0.045, 0.055), 0.25, 0.92)
			sup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sup.rotation_degrees.x = 90.0
			var mz := g.find_child("muzzle", true, false) as Node3D
			if mz != null:
				sup.position = Vector3(0.0, 0.0, -0.088)
				mz.add_child(sup)
			else:
				sup.position = Vector3(0.0, 0.032, -0.22)
				g.add_child(sup)
		root.add_child(g)

	var a_sc := _load_scene("res://models/glb/fp_arms_pistol.glb")
	if a_sc:
		var arms: Node3D = a_sc.instantiate()
		arms.name = "FPArms"
		var sleeve_mat := make_flat_mat("fp_spy_sleeve", Color(0.08, 0.10, 0.14), 0.52, 0.08)
		var glove_mat := make_flat_mat("fp_spy_glove", Color(0.05, 0.055, 0.065), 0.72, 0.1)
		for mi in arms.find_children("*", "MeshInstance3D", true, false):
			var part := String(mi.name).split(".")[0].split("_")[0]
			mi.material_override = sleeve_mat if part == "uniform" else glove_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(arms)

	return root

static func _build_anim_tree(s: Node3D, ap: AnimationPlayer) -> void:
	var bt := AnimationNodeBlendTree.new()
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
	for st in ["stand", "crouch", "crouch_walk"]:
		loco.add_input(st)
	bt.add_node("loco", loco)
	bt.connect_node("loco", 0, "move")
	for idx in 2:
		var nm: String = ["crouch", "crouch_walk"][idx]
		var an := AnimationNodeAnimation.new()
		an.animation = nm if ap.has_animation(nm) else "idle"
		bt.add_node(nm, an)
		bt.connect_node("loco", idx + 1, nm)

	var ts := AnimationNodeTimeScale.new()
	bt.add_node("speed", ts)
	bt.connect_node("speed", 0, "loco")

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

	var life := AnimationNodeTransition.new()
	life.xfade_time = 0.18
	life.add_input("alive")
	life.add_input("dead")
	bt.add_node("life", life)
	var da := AnimationNodeAnimation.new()
	da.animation = "die" if ap.has_animation("die") else "idle"
	bt.add_node("die", da)
	bt.connect_node("life", 0, "aim_upper")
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
	at.set("parameters/life/transition_request", "alive")

static func build_rain_particles() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "RainParticles"
	p.amount = 180
	p.lifetime = 1.05
	p.visibility_aabb = AABB(Vector3(-22, -4, -22), Vector3(44, 24, 44))

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(17.0, 1.0, 17.0)
	pm.direction = Vector3(0.09, -1.0, 0.05)
	pm.spread = 2.5
	pm.initial_velocity_min = 19.0
	pm.initial_velocity_max = 24.0
	pm.gravity = Vector3(0, -14.0, 0)
	p.process_material = pm

	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.015, 0.62, 0.015)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.72, 0.86, 1.0, 0.32)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = rmat
	p.draw_pass_1 = mesh
	return p

static func build_shipping_container(pos: Vector3, length: float, color_tint: Color, rot_y_deg: float = 0.0) -> StaticBody3D:
	# حاوية شحن واقعية بمقياس خامات متناسق (triplanar 0.32 متساوي) وإطار فولاذي أنيق
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.position = pos + Vector3(0, 1.42, 0)
	b.rotation_degrees.y = rot_y_deg

	var main_mat := make_pbr_mat(
		"cont_" + color_tint.to_html(),
		"res://assets/metal/green_metal_rust_diff.jpg",
		"res://assets/metal/green_metal_rust_nor.jpg",
		"", Vector3.ONE * 0.32, 0.52, 0.38, color_tint, true
	)
	var frame_mat := make_flat_mat("cont_frame_" + color_tint.to_html(), color_tint.darkened(0.45), 0.42, 0.65)

	var core := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(length, 2.82, 2.58)
	core.mesh = cm
	core.material_override = main_mat
	b.add_child(core)

	# أعمدة الزوايا الأربع فقط + عوارض علوية وسفلية واقعية (بدون تشويش زائد)
	for cx in [-length * 0.5 + 0.08, length * 0.5 - 0.08]:
		for cz in [-1.29, 1.29]:
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.18, 2.86, 0.18)
			post.mesh = pm
			post.material_override = frame_mat
			post.position = Vector3(cx, 0, cz)
			b.add_child(post)

	for ry in [-1.36, 1.36]:
		var rail := MeshInstance3D.new()
		var rlm := BoxMesh.new()
		rlm.size = Vector3(length + 0.06, 0.14, 2.66)
		rail.mesh = rlm
		rail.material_override = frame_mat
		rail.position = Vector3(0, ry, 0)
		b.add_child(rail)

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(length, 2.86, 2.66)
	col.shape = sh
	b.add_child(col)
	return b

static func build_building(pos: Vector3, size: Vector3, style: String = "lit") -> StaticBody3D:
	# مبنى معماري واقعي بمقياس واجهات مضبوط (0.16) مع قاعدة خرسانية وحافة سطح ومكيفات
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.position = pos

	var wall_mat: StandardMaterial3D
	match style:
		"facade1":
			wall_mat = make_pbr_mat("bld_f1", "res://assets/build/Facade001_1K-JPG_Color.jpg", "res://assets/build/Facade001_1K-JPG_NormalGL.jpg", "", Vector3.ONE * 0.16, 0.75, 0.05, Color(0.84, 0.86, 0.90), true)
		"facade2":
			wall_mat = make_pbr_mat("bld_f2", "res://assets/build/Facade006_1K-JPG_Color.jpg", "res://assets/build/Facade006_1K-JPG_NormalGL.jpg", "", Vector3.ONE * 0.16, 0.72, 0.08, Color(0.82, 0.85, 0.90), true)
		_:
			wall_mat = make_pbr_mat("bld_lit", "res://assets/build/Facade018A_1K-JPG_Color.jpg", "res://assets/build/Facade018A_1K-JPG_NormalGL.jpg", "res://assets/build/Facade018A_1K-JPG_Emission.jpg", Vector3.ONE * 0.16, 0.42, 0.25, Color.WHITE, true)
			wall_mat.emission_energy_multiplier = 1.15

	var trim_mat := make_flat_mat("bld_trim", Color(0.18, 0.20, 0.23), 0.78, 0.1)

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	body.mesh = bm
	body.material_override = wall_mat
	body.position = Vector3(0, size.y * 0.5, 0)
	b.add_child(body)

	# حافة السطح البارزة (Parapet)
	var roof := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(size.x + 0.5, 0.65, size.z + 0.5)
	roof.mesh = rm
	roof.material_override = trim_mat
	roof.position = Vector3(0, size.y + 0.15, 0)
	b.add_child(roof)

	# قاعدة سفلية للمبنى
	var base := MeshInstance3D.new()
	var bsm := BoxMesh.new()
	bsm.size = Vector3(size.x + 0.35, 0.9, size.z + 0.35)
	base.mesh = bsm
	base.material_override = trim_mat
	base.position = Vector3(0, 0.45, 0)
	b.add_child(base)

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	col.shape = sh
	col.position = Vector3(0, size.y * 0.5, 0)
	b.add_child(col)
	return b

static func build_jersey_barrier(pos: Vector3, length: float = 3.2, rot_y_deg: float = 0.0) -> StaticBody3D:
	# حاجز خرساني جيرسي حقيقي (قاعدة عريضة ورأس ضيق مائل + شريط عاكس أحمر وأبيض)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.position = pos
	b.rotation_degrees.y = rot_y_deg

	var conc := make_flat_mat("jersey_conc", Color(0.42, 0.44, 0.47), 0.88)
	var red_m := make_flat_mat("jersey_red", Color(0.86, 0.16, 0.14), 0.35, 0.0, Color(0.8, 0.14, 0.12), 0.5)
	var wht_m := make_flat_mat("jersey_wht", Color(0.92, 0.94, 0.96), 0.35, 0.0, Color(0.8, 0.85, 0.9), 0.4)

	# قاعدة سفلية عريضة
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(length, 0.36, 0.72)
	base.mesh = bm
	base.material_override = conc
	base.position = Vector3(0, 0.18, 0)
	b.add_child(base)

	# جزء أوسط متوسط
	var mid := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(length, 0.42, 0.46)
	mid.mesh = mm
	mid.material_override = conc
	mid.position = Vector3(0, 0.56, 0)
	b.add_child(mid)

	# قمة ضيقة
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(length, 0.32, 0.28)
	top.mesh = tm
	top.material_override = conc
	top.position = Vector3(0, 0.92, 0)
	b.add_child(top)

	# شرائط تحذير عاكسة أعلى الحاجز
	var stripes := maxi(2, int(length / 0.55))
	var seg_w := length / float(stripes)
	for i in range(stripes):
		var st := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(seg_w - 0.02, 0.12, 0.30)
		st.mesh = sm
		st.material_override = red_m if i % 2 == 0 else wht_m
		st.position = Vector3(-length * 0.5 + seg_w * (i + 0.5), 0.92, 0)
		b.add_child(st)

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(length, 1.12, 0.72)
	col.shape = sh
	col.position = Vector3(0, 0.56, 0)
	b.add_child(col)
	return b

static func build_checkpoint_gate(pos: Vector3, rot_y_deg: float = 0.0) -> StaticBody3D:
	# حاجز بوابة تفتيش أحمر وأبيض بعمودين خرسانيين
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.position = pos
	b.rotation_degrees.y = rot_y_deg

	var conc := make_flat_mat("gate_conc", Color(0.36, 0.38, 0.42), 0.85)
	var red_m := make_flat_mat("gate_red", Color(0.88, 0.16, 0.14), 0.35, 0.0, Color(0.75, 0.12, 0.10), 0.6)
	var wht_m := make_flat_mat("gate_wht", Color(0.92, 0.94, 0.96), 0.35)

	for px in [-2.8, 2.8]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.45, 1.25, 0.45)
		post.mesh = pm
		post.material_override = conc
		post.position = Vector3(px, 0.625, 0)
		b.add_child(post)

	for k in range(8):
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.68, 0.11, 0.11)
		bar.mesh = bm
		bar.material_override = red_m if k % 2 == 0 else wht_m
		bar.position = Vector3(-2.38 + k * 0.68, 1.05, 0)
		b.add_child(bar)

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(6.0, 1.2, 0.48)
	col.shape = sh
	col.position = Vector3(0, 0.6, 0)
	b.add_child(col)
	return b

static func build_real_truck(pos: Vector3, rot_y_deg: float = 0.0, body_tint: Color = Color(0.18, 0.22, 0.26), with_headlights: bool = true) -> StaticBody3D:
	# مجسم الشاحنة المنحوت الحقيقي من kit.glb
	var truck := StaticBody3D.new()
	truck.collision_layer = 1
	truck.position = pos
	truck.rotation_degrees.y = rot_y_deg

	var parts := [
		["truck_olive", make_flat_mat("tk_body_" + body_tint.to_html(), body_tint, 0.38, 0.35)],
		["truck_dark", make_flat_mat("tk_dark", Color(0.06, 0.07, 0.08), 0.72, 0.2)],
		["truck_cloth", make_flat_mat("tk_cloth", Color(0.18, 0.20, 0.22), 0.92, 0.0)],
		["truck_metal", make_flat_mat("tk_metal", Color(0.35, 0.38, 0.42), 0.30, 0.85)],
	]
	for pr in parts:
		var me := get_kit_mesh(pr[0])
		if me:
			var mi := MeshInstance3D.new()
			mi.mesh = me
			mi.material_override = pr[1]
			truck.add_child(mi)

	if with_headlights:
		for hx in [-0.72, 0.72]:
			var beam := build_light_beam(0.18, 1.6, 7.2, Color(1.0, 0.92, 0.72, 0.16))
			beam.rotation_degrees.x = -90.0
			beam.position = Vector3(hx, 1.05, 7.2)
			truck.add_child(beam)

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.45, 2.55, 7.0)
	col.shape = sh
	col.position = Vector3(0, 1.28, 0.0)
	truck.add_child(col)
	return truck

static func build_port_crane(pos: Vector3, rot_y_deg: float = 0.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	var steel := make_flat_mat("crane_steel", Color(0.45, 0.16, 0.14), 0.45, 0.68)
	var dark := make_flat_mat("crane_dark", Color(0.12, 0.14, 0.17), 0.4, 0.75)

	for lx in [-3.5, 3.5]:
		for lz in [-3.5, 3.5]:
			var leg := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.65, 24.0, 0.65)
			leg.mesh = lm
			leg.material_override = steel
			leg.position = Vector3(lx, 12.0, lz)
			root.add_child(leg)

	var boom := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(34.0, 1.4, 3.2)
	boom.mesh = bm
	boom.material_override = steel
	boom.position = Vector3(6.0, 23.5, 0)
	root.add_child(boom)

	var cab := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(4.5, 3.2, 4.0)
	cab.mesh = cbm
	cab.material_override = dark
	cab.position = Vector3(0, 19.5, 0)
	root.add_child(cab)

	var beacon_mat := make_flat_mat("crane_red_led", Color(1.0, 0.15, 0.12), 0.1, 0.0, Color(1.0, 0.15, 0.12), 5.5)
	for bx in [-10.5, 22.5]:
		var led := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.35
		sm.height = 0.7
		led.mesh = sm
		led.material_override = beacon_mat
		led.position = Vector3(bx, 24.5, 0)
		root.add_child(led)
	return root

static func build_cargo_ship(pos: Vector3) -> Node3D:
	var ship := Node3D.new()
	ship.position = pos
	var hull_mat := make_flat_mat("ship_hull", Color(0.10, 0.12, 0.16), 0.42, 0.45)
	var red_mat := make_flat_mat("ship_red", Color(0.38, 0.10, 0.10), 0.52, 0.3)
	var bridge_mat := make_pbr_mat("ship_bridge", "res://assets/build/Facade018A_1K-JPG_Color.jpg", "", "res://assets/build/Facade018A_1K-JPG_Emission.jpg", Vector3.ONE * 0.16, 0.35, 0.2, Color.WHITE, true)

	var hull := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(14.0, 6.0, 64.0)
	hull.mesh = hm
	hull.material_override = hull_mat
	hull.position = Vector3(0, 3.2, 0)
	ship.add_child(hull)

	var keel := MeshInstance3D.new()
	var km := BoxMesh.new()
	km.size = Vector3(14.2, 1.8, 64.2)
	keel.mesh = km
	keel.material_override = red_mat
	keel.position = Vector3(0, 0.6, 0)
	ship.add_child(keel)

	var bridge := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(11.0, 12.0, 10.0)
	bridge.mesh = bm
	bridge.material_override = bridge_mat
	bridge.position = Vector3(0, 11.5, -20.0)
	ship.add_child(bridge)
	return ship

static func build_car(body_color: Color, with_headlights: bool = false, police_lights: bool = false) -> StaticBody3D:
	# سيارة سيدان/دفع رباعي انسيابية بمصدات وزجاج مائل ومرايا وشبكة أمامية
	var car := StaticBody3D.new()
	car.collision_layer = 1
	car.collision_mask = 0

	var mat_body := make_flat_mat("car_" + body_color.to_html(), body_color, 0.14, 0.72)
	var mat_trim := make_flat_mat("car_trim", Color(0.08, 0.09, 0.10), 0.55, 0.35)
	var mat_chrome := make_flat_mat("car_chrome", Color(0.75, 0.78, 0.82), 0.16, 0.95)
	var mat_glass := make_flat_mat("car_glass", Color(0.03, 0.07, 0.12), 0.05, 0.88)
	var mat_tire := make_flat_mat("car_tire", Color(0.04, 0.04, 0.05), 0.86)
	var mat_tail := make_flat_mat("car_tail", Color(0.95, 0.10, 0.08), 0.1, 0.0, Color(1.0, 0.14, 0.08), 3.6)

	# الهيكل الرئيسي السفلي + مصدات أمامية وخلفية
	var chassis := MeshInstance3D.new()
	var chm := BoxMesh.new()
	chm.size = Vector3(1.86, 0.54, 4.46)
	chassis.mesh = chm
	chassis.material_override = mat_body
	chassis.position = Vector3(0, 0.56, 0)
	car.add_child(chassis)

	for bz in [-2.24, 2.24]:
		var bumper := MeshInstance3D.new()
		var bpm := BoxMesh.new()
		bpm.size = Vector3(1.90, 0.26, 0.14)
		bumper.mesh = bpm
		bumper.material_override = mat_trim
		bumper.position = Vector3(0, 0.38, bz)
		car.add_child(bumper)

	# شبكة أمامية كروم
	var grille := MeshInstance3D.new()
	var grm := BoxMesh.new()
	grm.size = Vector3(0.86, 0.22, 0.06)
	grille.mesh = grm
	grille.material_override = mat_chrome
	grille.position = Vector3(0, 0.58, -2.24)
	car.add_child(grille)

	# المقصورة العلوية + زجاج أمامي وخلفي مائل بزاوية طبيعية
	var cabin := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(1.58, 0.54, 1.75)
	cabin.mesh = cbm
	cabin.material_override = mat_glass
	cabin.position = Vector3(0, 1.09, 0.15)
	car.add_child(cabin)

	var roof := MeshInstance3D.new()
	var rfm := BoxMesh.new()
	rfm.size = Vector3(1.56, 0.07, 1.72)
	roof.mesh = rfm
	roof.material_override = mat_body
	roof.position = Vector3(0, 1.38, 0.15)
	car.add_child(roof)

	# زجاج أمامي مائل
	var wshield := MeshInstance3D.new()
	var wsm := BoxMesh.new()
	wsm.size = Vector3(1.54, 0.68, 0.06)
	wshield.mesh = wsm
	wshield.material_override = mat_glass
	wshield.position = Vector3(0, 1.08, -0.90)
	wshield.rotation_degrees.x = -36.0
	car.add_child(wshield)

	# زجاج خلفي مائل
	var rglass := MeshInstance3D.new()
	var rgm := BoxMesh.new()
	rgm.size = Vector3(1.54, 0.62, 0.06)
	rglass.mesh = rgm
	rglass.material_override = mat_glass
	rglass.position = Vector3(0, 1.08, 1.18)
	rglass.rotation_degrees.x = 34.0
	car.add_child(rglass)

	# مرايا جانبية
	for mx in [-0.98, 0.98]:
		var mir := MeshInstance3D.new()
		var mm := BoxMesh.new()
		mm.size = Vector3(0.16, 0.10, 0.12)
		mir.mesh = mm
		mir.material_override = mat_body
		mir.position = Vector3(mx, 0.92, -0.78)
		car.add_child(mir)

	# مصابيح خلفية
	for tx in [-0.66, 0.66]:
		var tl := MeshInstance3D.new()
		var tlm := BoxMesh.new()
		tlm.size = Vector3(0.38, 0.12, 0.06)
		tl.mesh = tlm
		tl.material_override = mat_tail
		tl.position = Vector3(tx, 0.64, 2.24)
		car.add_child(tl)

	# شريط إضاءة أمني على السقف لسيارة أمن الميناء
	if police_lights:
		var l_blue := MeshInstance3D.new()
		var lbm := BoxMesh.new()
		lbm.size = Vector3(0.42, 0.10, 0.18)
		l_blue.mesh = lbm
		l_blue.material_override = make_flat_mat("pol_blue", Color(0.15, 0.55, 1.0), 0.1, 0.0, Color(0.15, 0.55, 1.0), 4.8)
		l_blue.position = Vector3(-0.26, 1.46, 0.0)
		car.add_child(l_blue)
		var l_red := MeshInstance3D.new()
		l_red.mesh = lbm
		l_red.material_override = make_flat_mat("pol_red", Color(1.0, 0.18, 0.15), 0.1, 0.0, Color(1.0, 0.18, 0.15), 4.8)
		l_red.position = Vector3(0.26, 1.46, 0.0)
		car.add_child(l_red)

	# عجلات بجنوط كروم
	for wx in [-0.92, 0.92]:
		for wz in [-1.36, 1.36]:
			var w := MeshInstance3D.new()
			var wm := CylinderMesh.new()
			wm.top_radius = 0.33
			wm.bottom_radius = 0.33
			wm.height = 0.22
			w.mesh = wm
			w.material_override = mat_tire
			w.rotation_degrees.z = 90.0
			w.position = Vector3(wx, 0.33, wz)
			car.add_child(w)

			var rim := MeshInstance3D.new()
			var rmm := CylinderMesh.new()
			rmm.top_radius = 0.19
			rmm.bottom_radius = 0.19
			rmm.height = 0.235
			rim.mesh = rmm
			rim.material_override = mat_chrome
			rim.rotation_degrees.z = 90.0
			rim.position = Vector3(wx, 0.33, wz)
			car.add_child(rim)

	if with_headlights:
		var hl_mat := make_flat_mat("car_hl", Color(1.0, 0.94, 0.80), 0.1, 0.0, Color(1.0, 0.92, 0.76), 4.5)
		for hx in [-0.66, 0.66]:
			var lamp := MeshInstance3D.new()
			var lam := BoxMesh.new()
			lam.size = Vector3(0.36, 0.13, 0.07)
			lamp.mesh = lam
			lamp.material_override = hl_mat
			lamp.position = Vector3(hx, 0.62, -2.24)
			car.add_child(lamp)

			var beam := build_light_beam(0.14, 1.45, 7.2, Color(1.0, 0.92, 0.74, 0.17))
			beam.rotation_degrees.x = 90.0
			beam.position = Vector3(hx, 0.58, -5.85)
			car.add_child(beam)

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.94, 1.45, 4.55)
	col.shape = sh
	col.position = Vector3(0, 0.73, 0)
	car.add_child(col)
	return car

static func build_crate_and_barrels(pos: Vector3, rot_y_deg: float = 0.0) -> StaticBody3D:
	# استخراج قطع الصندوق والبرميل بشكل فردي نظيف من kit.glb مع تصادم حقيقي
	var root := StaticBody3D.new()
	root.collision_layer = 1
	root.position = pos
	root.rotation_degrees.y = rot_y_deg

	var m_crate := get_kit_mesh("crate")
	var m_barrel := get_kit_mesh("barrel")
	var mat_wood := make_flat_mat("kit_wood", Color(0.46, 0.34, 0.22), 0.85)
	var mat_brl_b := make_flat_mat("kit_brl_b", Color(0.18, 0.34, 0.48), 0.42, 0.55)
	var mat_brl_r := make_flat_mat("kit_brl_r", Color(0.68, 0.16, 0.14), 0.42, 0.55)

	if m_crate:
		var c1 := MeshInstance3D.new()
		c1.mesh = m_crate
		c1.material_override = mat_wood
		c1.position = Vector3(0.0, 0.55, 0.0)
		c1.scale = Vector3.ONE * 1.1
		root.add_child(c1)

		var c2 := MeshInstance3D.new()
		c2.mesh = m_crate
		c2.material_override = mat_wood
		c2.position = Vector3(1.18, 0.48, 0.15)
		c2.rotation_degrees.y = 14.0
		c2.scale = Vector3.ONE * 0.96
		root.add_child(c2)

	if m_barrel:
		var b1 := MeshInstance3D.new()
		b1.mesh = m_barrel
		b1.material_override = mat_brl_b
		b1.position = Vector3(-0.95, 0.45, 0.22)
		root.add_child(b1)

		var b2 := MeshInstance3D.new()
		b2.mesh = m_barrel
		b2.material_override = mat_brl_r
		b2.position = Vector3(-0.52, 0.45, -0.45)
		root.add_child(b2)

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.9, 1.1, 1.4)
	col.shape = sh
	col.position = Vector3(0.1, 0.55, 0.0)
	root.add_child(col)
	return root

static func build_spy_briefcase(is_server: bool, accent: Color) -> Node3D:
	# حقيبة هوية استخباراتية أنيقة أو خادم حاسوب بشاشات مضيئة
	var holder := Node3D.new()
	var dark := make_flat_mat("case_dark", Color(0.07, 0.08, 0.10), 0.28, 0.72)
	var silver := make_flat_mat("case_silv", Color(0.75, 0.78, 0.82), 0.22, 0.92)
	var screen := make_flat_mat("case_scr_" + accent.to_html(), accent, 0.1, 0.0, accent, 3.2)

	if not is_server:
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.56, 0.16, 0.40)
		box.mesh = bm
		box.material_override = dark
		box.position = Vector3(0, 0.10, 0)
		holder.add_child(box)

		for lx in [-0.18, 0.18]:
			var latch := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.06, 0.05, 0.03)
			latch.mesh = lm
			latch.material_override = silver
			latch.position = Vector3(lx, 0.12, -0.21)
			holder.add_child(latch)

		var led := MeshInstance3D.new()
		var srm := BoxMesh.new()
		srm.size = Vector3(0.14, 0.02, 0.05)
		led.mesh = srm
		led.material_override = screen
		led.position = Vector3(0, 0.19, 0)
		holder.add_child(led)
	else:
		# خادم غرفة المراقبة (Server Rack + شاشة)
		var rack := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.85, 1.75, 0.65)
		rack.mesh = rm
		rack.material_override = dark
		rack.position = Vector3(0, 0.88, 0)
		holder.add_child(rack)

		for sy in [0.45, 0.85, 1.25, 1.52]:
			var bar := MeshInstance3D.new()
			var sbm := BoxMesh.new()
			sbm.size = Vector3(0.68, 0.08, 0.04)
			bar.mesh = sbm
			bar.material_override = screen
			bar.position = Vector3(0, sy, 0.34)
			holder.add_child(bar)

	return holder

static func build_train_car(pos: Vector3, length: float = 14.0, color_tint: Color = Color(0.24, 0.30, 0.38), rot_y_deg: float = 0.0) -> StaticBody3D:
	# عربة قطار واقعية للمهمة 8 (محطة القطارات المهجورة)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.position = pos
	b.rotation_degrees.y = rot_y_deg

	var mat_body := make_pbr_mat("tr_" + color_tint.to_html(), "res://assets/metal/metal_plate_diff.jpg", "res://assets/metal/metal_plate_nor.jpg", "", Vector3.ONE * 0.28, 0.45, 0.48, color_tint, true)
	var mat_dark := make_flat_mat("tr_dark", Color(0.08, 0.09, 0.11), 0.72, 0.35)
	var mat_win := make_flat_mat("tr_win", Color(0.05, 0.09, 0.14), 0.12, 0.82)

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(3.1, 3.1, length)
	body.mesh = bm
	body.material_override = mat_body
	body.position = Vector3(0, 2.25, 0)
	b.add_child(body)

	var bogie := MeshInstance3D.new()
	var bgm := BoxMesh.new()
	bgm.size = Vector3(2.5, 0.75, length * 0.88)
	bogie.mesh = bgm
	bogie.material_override = mat_dark
	bogie.position = Vector3(0, 0.42, 0)
	b.add_child(bogie)

	var roof := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(2.8, 0.28, length - 0.3)
	roof.mesh = rm
	roof.material_override = mat_dark
	roof.position = Vector3(0, 3.92, 0)
	b.add_child(roof)

	# شريط نوافذ على الجانبين
	for sx in [-1.57, 1.57]:
		var win := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(0.05, 0.88, length * 0.78)
		win.mesh = wm
		win.material_override = mat_win
		win.position = Vector3(sx, 2.55, 0)
		b.add_child(win)

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(3.2, 3.9, length)
	col.shape = sh
	col.position = Vector3(0, 1.95, 0)
	b.add_child(col)
	return b

static func build_cargo_plane(pos: Vector3, rot_y_deg: float = 0.0) -> StaticBody3D:
	# طائرة شحن خاصة متوقفة على المدرج للمهمة 11 (مطار الشحن الليلي)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.position = pos
	b.rotation_degrees.y = rot_y_deg

	var mat_fus := make_flat_mat("pl_fus", Color(0.76, 0.79, 0.84), 0.28, 0.42)
	var mat_stripe := make_flat_mat("pl_str", Color(0.14, 0.24, 0.42), 0.32, 0.4)
	var mat_dark := make_flat_mat("pl_dk", Color(0.10, 0.11, 0.13), 0.45, 0.7)

	var fus := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 1.9
	fm.bottom_radius = 1.95
	fm.height = 24.0
	fus.mesh = fm
	fus.material_override = mat_fus
	fus.rotation_degrees.x = 90.0
	fus.position = Vector3(0, 3.1, 0)
	b.add_child(fus)

	var nose := MeshInstance3D.new()
	var nm := SphereMesh.new()
	nm.radius = 1.9
	nm.height = 4.2
	nose.mesh = nm
	nose.material_override = mat_fus
	nose.rotation_degrees.x = 90.0
	nose.position = Vector3(0, 3.1, -12.0)
	b.add_child(nose)

	var wing := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(26.0, 0.36, 4.4)
	wing.mesh = wm
	wing.material_override = mat_fus
	wing.position = Vector3(0, 2.75, -1.0)
	b.add_child(wing)

	var tail := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.45, 5.4, 3.8)
	tail.mesh = tm
	tail.material_override = mat_stripe
	tail.position = Vector3(0, 5.9, 10.2)
	b.add_child(tail)

	for ex in [-5.8, 5.8]:
		var eng := MeshInstance3D.new()
		var em := CylinderMesh.new()
		em.top_radius = 0.72
		em.bottom_radius = 0.72
		em.height = 3.2
		eng.mesh = em
		eng.material_override = mat_dark
		eng.rotation_degrees.x = 90.0
		eng.position = Vector3(ex, 1.9, -2.5)
		b.add_child(eng)

	# أضواء ملاحية أحمر وأخضر على طرفي الجناح
	var l_red := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.25
	sm.height = 0.5
	l_red.mesh = sm
	l_red.material_override = make_flat_mat("pl_red", Color(1.0, 0.15, 0.12), 0.1, 0.0, Color(1.0, 0.15, 0.12), 4.5)
	l_red.position = Vector3(-13.0, 2.8, -1.0)
	b.add_child(l_red)

	var l_grn := MeshInstance3D.new()
	l_grn.mesh = sm
	l_grn.material_override = make_flat_mat("pl_grn", Color(0.18, 0.95, 0.38), 0.1, 0.0, Color(0.18, 0.95, 0.38), 4.5)
	l_grn.position = Vector3(13.0, 2.8, -1.0)
	b.add_child(l_grn)

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(5.0, 4.8, 25.0)
	col.shape = sh
	col.position = Vector3(0, 2.4, 0)
	b.add_child(col)
	return b

static func build_disguise_locker(accent: Color) -> Node3D:
	var holder := Node3D.new()
	var locker := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.95, 1.95, 0.58)
	locker.mesh = lm
	locker.material_override = make_flat_mat("dis_lock", Color(0.14, 0.20, 0.28), 0.38, 0.55)
	locker.position = Vector3(0, 0.98, 0)
	holder.add_child(locker)

	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.75, 0.10, 0.04)
	bar.mesh = bm
	bar.material_override = make_flat_mat("dis_bar", accent, 0.1, 0.0, accent, 3.2)
	bar.position = Vector3(0, 1.72, 0.31)
	holder.add_child(bar)
	return holder

