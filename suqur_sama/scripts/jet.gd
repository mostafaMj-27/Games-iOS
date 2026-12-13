class_name Jet
## مجسمات الطيارات: مبنية في OpenSCAD (models/scad/*.scad) ومصدّرة OBJ لكل جزء
## (tools/build_models.sh)، وهنا نركّبها ونلوّن كل جزء بمادته. المقدمة باتجاه -Z، الطول ~15 وحدة.

const PARTS := ["skin", "glass", "dark", "metal", "accent", "white"]
## فوهات كل طيارة: [المكان (Godot)، نصف القطر، تسطيح اللهب]
const ENGINES := {
	"saqr": [[Vector3(0, 0.06, 7.6), 0.44, 1.0]],
	"shaheen": [[Vector3(0.6, 0.05, 8.8), 0.42, 1.0], [Vector3(-0.6, 0.05, 8.8), 0.42, 1.0]],
	"oqab": [[Vector3(1.45, 0.07, 5.0), 0.38, 1.0], [Vector3(-1.45, 0.07, 5.0), 0.38, 1.0]],
	"nasr": [[Vector3(0.75, 0.06, 8.1), 0.42, 0.4], [Vector3(-0.75, 0.06, 8.1), 0.42, 0.4]],
	"bomber": [[Vector3(4.5, -1.81, 1.49), 0.42, 1.0], [Vector3(-4.5, -1.81, 1.49), 0.42, 1.0],
		[Vector3(9.0, -1.97, 4.28), 0.42, 1.0], [Vector3(-9.0, -1.97, 4.28), 0.42, 1.0]],
}
static var _camo: NoiseTexture2D

static var _panel_tex: ImageTexture


static func has_model(name: String) -> bool:
	return ResourceLoader.exists("res://models/glb/%s.glb" % name) or ResourceLoader.exists("res://models/mesh/%s_skin.obj" % name)


## مجسمات Blender (GLB): كل جزء MeshInstance3D باسمه، والجسم عليه خامة مطبوعة (خطوط ألواح + ظلال)
static func _glb_parts(name: String) -> Dictionary:
	var out := {}
	var path := "res://models/glb/%s.glb" % name
	if not ResourceLoader.exists(path):
		return out
	var scene: Node = (load(path) as PackedScene).instantiate()
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		out[String(mi.name).get_slice(".", 0)] = (mi as MeshInstance3D).mesh
	scene.free()
	return out


static func baked_paint(name: String, c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c * Color(1.12, 1.12, 1.12)
	m.albedo_texture = load("res://models/tex/%s_detail.png" % name)
	m.normal_enabled = true
	m.normal_texture = load("res://models/tex/%s_normal.png" % name)
	m.normal_scale = 1.0
	m.metallic = 0.5
	m.roughness = 0.38
	m.metallic_specular = 0.65
	return m


## نقشة تمويه للعدو: بقع بثلاث درجات (تنضرب في لون الطيارة)
static func camo_texture() -> NoiseTexture2D:
	if _camo:
		return _camo
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.012
	n.fractal_octaves = 2
	n.seed = 5
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.set_color(0, Color(0.62, 0.66, 0.55))
	g.set_offset(1, 0.45)
	g.set_color(1, Color(1.0, 1.0, 0.95))
	g.add_point(0.62, Color(0.45, 0.47, 0.42))
	_camo = NoiseTexture2D.new()
	_camo.width = 512
	_camo.height = 512
	_camo.seamless = true
	_camo.noise = n
	_camo.color_ramp = g
	_camo.generate_mipmaps = true
	return _camo


static func build(name: String, body: Color, accent: Color, enemy := false) -> Node3D:
	var root := Node3D.new()
	var mats := {
		"skin": paint(body),
		"glass": glass(),
		"dark": paint(Color(0.04, 0.04, 0.05), 0.3, 0.7),
		"metal": paint(Color(0.5, 0.46, 0.42), 0.8, 0.35),
		"accent": paint(accent, 0.3, 0.45),
		"white": paint(Color(0.88, 0.88, 0.86), 0.15, 0.5),
	}
	var glb := _glb_parts(name)
	if not glb.is_empty():
		mats.skin = baked_paint(name, body)
		if enemy: # تمويه بقع للعدو
			var sm: StandardMaterial3D = mats.skin
			sm.detail_enabled = true
			sm.detail_albedo = camo_texture()
			sm.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
			sm.roughness = 0.6
			sm.metallic = 0.3
	for part in PARTS:
		var mesh: Mesh = glb.get(part)
		if mesh == null:
			var path := "res://models/mesh/%s_%s.obj" % [name, part]
			if not glb.is_empty() or not ResourceLoader.exists(path):
				continue
			mesh = load(path)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mats[part]
		root.add_child(mi)
		if part == "glass": # مكان عين الطيار: داخل القمرة
			var bb: AABB = mi.mesh.get_aabb()
			var c := bb.get_center()
			root.set_meta("eye", Vector3(0, bb.position.y + bb.size.y * 0.62, c.z + bb.size.z * 0.12))
	if root.has_meta("eye"):
		root.add_child(cockpit(root.get_meta("eye")))
	# المحركات: توهّج داخل الفوهة + لهب يتحرك في المهمة
	for e in ENGINES.get(name, ENGINES.saqr):
		var pos: Vector3 = e[0]
		var r: float = e[1]
		var core := MeshInstance3D.new()
		core.mesh = Models.cyl(r, r, 0.02, 20)
		core.material_override = Models.glow(Color(1.0, 0.45, 0.12), 3.0)
		core.name = "core%d" % root.get_child_count()
		core.position = pos
		core.rotation_degrees = Vector3(90, 0, 0)
		root.add_child(core)
		var flame := MeshInstance3D.new()
		flame.name = "flame%d" % root.get_child_count()
		flame.mesh = Models.cyl(0.0, r * 0.95, 3.2, 16)
		flame.material_override = flame_mat()
		flame.position = pos + Vector3(0, 0, 1.6)
		flame.rotation_degrees = Vector3(90, 0, 0)
		flame.scale = Vector3(1, 1, e[2]) # الفوهات المسطحة: لهب مسطح
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(flame)
	return root


## داخل القمرة: لوحة عدادات وشاشات وزجاج HUD (يظهر بس في منظور الطيار)
static func cockpit(eye: Vector3) -> Node3D:
	var c := Node3D.new()
	c.name = "cockpit"
	c.visible = false
	# القمرة ترسم فوق جسم الطيارة دائماً (بعض الطيارات قمرتها واطية)
	var dark := paint(Color(0.2, 0.21, 0.23), 0.2, 0.75)
	dark.no_depth_test = true
	dark.render_priority = 1
	var add_box := func(size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> void:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = size
		mi.mesh = b
		mi.material_override = m
		mi.sorting_offset = 0.0
		mi.position = eye + pos
		mi.rotation_degrees = rot
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.add_child(mi)
	# لوحة العدادات قدام وتحت
	add_box.call(Vector3(0.7, 0.3, 0.4), Vector3(0, -0.56, -1.05), dark, Vector3(-25, 0, 0))
	# غطاء اللوحة فوق الشاشات
	add_box.call(Vector3(0.56, 0.04, 0.2), Vector3(0, -0.4, -1.2), dark)
	# الشاشات
	var scr := [[Vector3(-0.19, -0.52, -0.86), Color(0.15, 0.9, 0.4)], [Vector3(0.19, -0.52, -0.86), Color(1.0, 0.6, 0.15)],
		[Vector3(0, -0.55, -0.85), Color(0.3, 0.7, 1.0)]]
	for s in scr:
		var g := Models.glow(s[1], 0.9)
		g.no_depth_test = true
		g.render_priority = 2
		add_box.call(Vector3(0.12, 0.1, 0.01), s[0] + Vector3(0, 0.03, 0.08), g, Vector3(-25, 0, 0))
	# جوانب القمرة
	for side in [-1, 1]:
		add_box.call(Vector3(0.06, 0.2, 1.4), Vector3(0.4 * side, -0.45, -0.2), dark)
	# زجاج الـ HUD الأخضر
	var hud := StandardMaterial3D.new()
	hud.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hud.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hud.albedo_color = Color(0.3, 1.0, 0.5, 0.13)
	hud.cull_mode = BaseMaterial3D.CULL_DISABLED
	hud.no_depth_test = true
	hud.render_priority = 3
	add_box.call(Vector3(0.2, 0.17, 0.005), Vector3(0, -0.28, -1.2), hud, Vector3(-12, 0, 0))
	return c


static func flame_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.55, 0.2, 0.85)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.5, 0.15)
	m.emission_energy_multiplier = 4.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## ذيل دخان (جسيمات في إحداثيات العالم) يتبع العقدة
static func smoke_trail(parent: Node3D, color := Color(0.85, 0.85, 0.85, 0.55), size := 1.0, life := 1.6) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.local_coords = false
	p.amount = 60
	p.lifetime = life
	var m := Models.ball(0.6 * size, 6)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = color
	m.material = mat
	p.mesh = m
	p.direction = Vector3(0, 0, 1)
	p.spread = 8
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, 1.5, 0)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 1.8
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 2.2))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 0.8, 0.5, 0.9))
	grad.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = grad
	parent.add_child(p)
	p.emitting = true
	return p


# ---------------- الأهداف الأرضية (OpenSCAD + خامات مصوّرة) ----------------
const TARGET_PARTS := ["camo", "cloth", "concrete", "metal", "dark", "glass", "white"]
## مكان الرأس اللي يلف (بإحداثيات Godot)
const HEAD_POS := {"radar": Vector3(1.2, 6.8, -1.2), "sam": Vector3(0, 2.5, 2.6), "fortress": Vector3(0, 23, -4)}
static var _tmats := {}


static func has_target(name: String) -> bool:
	return ResourceLoader.exists("res://models/glb/%s.glb" % name) or ResourceLoader.exists("res://models/mesh/%s_camo.obj" % name) 		or ResourceLoader.exists("res://models/mesh/%s_base_camo.obj" % name)


static func _photo(tex: String, nor: String, tint: Color, metal := 0.3, rough := 0.7, scale := 0.25) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(tex)
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(nor)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.metallic = metal
	m.roughness = rough
	return m


static func target_mat(part: String) -> Material:
	if _tmats.has(part):
		return _tmats[part]
	var M := "res://assets/metal/"
	var m: Material
	match part:
		"camo":
			m = _photo(M + "green_metal_rust_diff.jpg", M + "green_metal_rust_nor.jpg", Color(0.72, 0.68, 0.5))
		"cloth":
			m = _photo(M + "green_metal_rust_diff.jpg", M + "green_metal_rust_nor.jpg", Color(0.6, 0.58, 0.42), 0.0, 0.95, 0.5)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED # القماش رقيق: يبان من الجهتين
		"concrete":
			m = _photo("res://assets/ground/aerial_ground_rock_diff.jpg", "res://assets/ground/aerial_ground_rock_nor.jpg",
				Color(0.85, 0.83, 0.8), 0.0, 0.9, 0.08)
		"metal":
			m = _photo(M + "metal_plate_diff.jpg", M + "metal_plate_nor.jpg", Color(1.3, 1.3, 1.25), 0.5, 0.5, 0.35)
		"dark":
			m = Models.mat(Color(0.06, 0.06, 0.07), 0.6)
		"glass":
			m = glass()
		"navy": # رمادي السفن الحربية
			m = _photo(M + "metal_plate_diff.jpg", M + "metal_plate_nor.jpg", Color(0.62, 0.66, 0.7), 0.4, 0.55, 0.12)
		"accent": # أضواء حمراء وأغطية
			m = Models.glow(Color(1.0, 0.18, 0.12), 2.5)
		_:
			m = Models.mat(Color(0.88, 0.88, 0.86), 0.5)
	_tmats[part] = m
	return m


static func _parts(parent: Node3D, prefix: String) -> void:
	for part in TARGET_PARTS:
		var path := "res://models/mesh/%s_%s.obj" % [prefix, part]
		if ResourceLoader.exists(path):
			var mi := MeshInstance3D.new()
			mi.mesh = load(path)
			mi.material_override = target_mat(part)
			parent.add_child(mi)


## يرجع [العقدة، الرأس اللي يلف أو null]
static func target(name: String) -> Array:
	var glb := "res://models/glb/%s.glb" % name
	if ResourceLoader.exists(glb): # المجسم الواقعي من Blender
		var scene: Node3D = (load(glb) as PackedScene).instantiate()
		for mi in scene.find_children("*", "MeshInstance3D", true, false):
			var part := String(mi.name).trim_prefix("head_").get_slice(".", 0)
			mi.material_override = target_mat(part)
		return [scene, scene.find_child("head", true, false)]
	var root := Node3D.new()
	if ResourceLoader.exists("res://models/mesh/%s_camo.obj" % name):
		_parts(root, name)
		return [root, null]
	_parts(root, name + "_base")
	var head := Node3D.new()
	head.position = HEAD_POS.get(name, Vector3.ZERO)
	_parts(head, name + "_head")
	root.add_child(head)
	return [root, head]


## نسيج خطوط ألواح الهيكل (يتولّد مرة وحدة)
static func panel_texture() -> ImageTexture:
	if _panel_tex:
		return _panel_tex
	var n := 512
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var cells := 8
	for cy in cells:
		for cx in cells:
			var shade := 0.93 + rng.randf() * 0.07
			img.fill_rect(Rect2i(cx * n / cells, cy * n / cells, n / cells, n / cells), Color(shade, shade, shade))
	var line := Color(0.8, 0.8, 0.82)
	for i in cells:
		var p := i * n / cells
		img.fill_rect(Rect2i(p, 0, 2, n), line)
		img.fill_rect(Rect2i(0, p, n, 2), line)
	for k in 40:
		img.fill_rect(Rect2i(rng.randi_range(0, n - 60), rng.randi_range(0, n - 2), rng.randi_range(20, 60), 1), line)
	for k in 500:
		img.set_pixel(rng.randi_range(0, n - 1), rng.randi_range(0, n - 1), Color(0.78, 0.78, 0.8))
	img.generate_mipmaps()
	_panel_tex = ImageTexture.create_from_image(img)
	return _panel_tex


static func paint(c: Color, metal := 0.45, rough := 0.42) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = panel_texture()
	m.uv1_triplanar = true # ما فيه UV من OpenSCAD، فنسقط النسيج من ثلاث جهات
	m.uv1_scale = Vector3(0.22, 0.22, 0.22)
	m.metallic = metal
	m.roughness = rough
	m.metallic_specular = 0.6
	return m


static func glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.38, 0.16)
	m.metallic = 0.9
	m.roughness = 0.06
	m.metallic_specular = 1.0
	return m
