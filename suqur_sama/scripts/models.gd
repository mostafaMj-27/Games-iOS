class_name Models
## كل المجسمات مرسومة بالكود من أشكال بسيطة (منخفضة التفاصيل) — ما نحتاج ملفات مجسمات من برا.
## مقدمة الطيارة باتجاه -Z


static func mat(c: Color, rough := 0.65, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


static func glow(c: Color, energy := 2.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func part(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3,
		rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func cyl(top: float, bottom: float, h: float, seg := 8) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m


static func box(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


## مثلث مسطّح (جناح أو ذيل). القمة على +Y و [ltr] يحرك القمة يمين/يسار
static func prism(x: float, y: float, z: float, ltr := 0.5) -> PrismMesh:
	var m := PrismMesh.new()
	m.size = Vector3(x, y, z)
	m.left_to_right = ltr
	return m


static func ball(r: float, seg := 10) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2
	m.radial_segments = seg
	m.rings = seg / 2
	return m


## جسم أسطواني على طول Z: [front] نصف قطر المقدمة و [back] المؤخرة
static func tube(parent: Node3D, material: Material, front: float, back: float, length: float, z: float,
		x := 0.0, y := 0.0) -> MeshInstance3D:
	# الأسطوانة محورها Y: ندوّرها 90° حول X فيصير أعلاها (top) للخلف
	return part(parent, cyl(back, front, length), material, Vector3(x, y, z), Vector3(90, 0, 0))


## جناح مثلثي أفقي قمته للأمام
static func wing(parent: Node3D, material: Material, span: float, length: float, z: float, y := 0.0,
		thick := 0.18) -> MeshInstance3D:
	return part(parent, prism(span, length, thick), material, Vector3(0, y, z), Vector3(-90, 0, 0))


## ذيل عمودي (مائل للخلف)
static func fin(parent: Node3D, material: Material, length: float, height: float, z: float, x := 0.0,
		tilt := 0.0) -> MeshInstance3D:
	return part(parent, prism(length, height, 0.14, 0.18), material, Vector3(x, height / 2.0 + 0.3, z),
		Vector3(tilt, 90, 0))


## طيارة كاملة. [shape]: single / twin / attack / stealth
static func plane(shape: String, body: Color, accent: Color, enemy := false) -> Node3D:
	# المجسمات المبنية في OpenSCAD لها الأولوية (أطول بـ 1.5 مرة من القديمة فنصغّرها)
	var model_name: String = {"single": "saqr", "twin": "shaheen", "attack": "oqab", "stealth": "nasr", "bomber": "bomber"}.get(shape, "")
	if model_name != "" and Jet.has_model(model_name):
		var j := Jet.build(model_name, body, accent, enemy)
		j.scale = Vector3.ONE * 0.75
		return j
	var root := Node3D.new()
	var b := mat(body, 0.55, 0.25)
	var dark := mat(body.darkened(0.3), 0.6, 0.2)
	var acc := mat(accent, 0.5)
	var glass := mat(Color(0.12, 0.2, 0.32), 0.1, 0.6)
	var fire := glow(Color(1.0, 0.55, 0.15))
	var white := mat(Color(0.92, 0.92, 0.9))
	match shape:
		"twin":
			tube(root, b, 0.75, 0.6, 6.5, 0.8)
			tube(root, b, 0.0, 0.75, 2.8, -3.85)
			part(root, ball(0.55), glass, Vector3(0, 0.6, -2.4), Vector3.ZERO, Vector3(0.8, 0.7, 1.9))
			wing(root, b, 8.0, 3.6, 1.0)
			wing(root, dark, 4.2, 1.6, 3.6, 0.05, 0.12)
			fin(root, b, 2.0, 1.8, 3.2, 0.9, 12)
			fin(root, b, 2.0, 1.8, 3.2, -0.9, -12)
			for x in [-0.45, 0.45]:
				part(root, ball(0.42), fire, Vector3(x, 0, 4.15), Vector3.ZERO, Vector3(1, 1, 0.5))
			for x in [-4.0, 4.0]:
				part(root, box(0.3, 0.3, 1.8), acc, Vector3(x, 0, 2.1))
		"attack":
			tube(root, b, 0.7, 0.55, 7.0, 0.5)
			tube(root, b, 0.0, 0.7, 2.2, -4.1)
			part(root, ball(0.6), glass, Vector3(0, 0.55, -2.6), Vector3.ZERO, Vector3(0.85, 0.75, 1.5))
			part(root, box(10.5, 0.22, 1.7), b, Vector3(0, -0.1, 0.0))
			for x in [-1.2, 1.2]:
				tube(root, dark, 0.55, 0.45, 2.6, 2.3, x, 0.8)
				part(root, ball(0.38), fire, Vector3(x, 0.8, 3.65), Vector3.ZERO, Vector3(1, 1, 0.5))
			part(root, box(4.4, 0.16, 1.1), b, Vector3(0, 0.2, 3.7))
			for x in [-2.2, 2.2]:
				part(root, box(0.14, 1.5, 1.0), b, Vector3(x, 0.85, 3.8))
			for x in [-5.0, 5.0]:
				part(root, box(0.5, 0.26, 1.7), acc, Vector3(x, -0.1, 0.0))
		"stealth":
			tube(root, b, 0.6, 0.6, 5.5, 0.6)
			part(root, prism(1.6, 2.6, 1.0), b, Vector3(0, 0, -3.3), Vector3(-90, 0, 0))
			part(root, ball(0.5), mat(Color(0.75, 0.55, 0.15), 0.1, 0.8), Vector3(0, 0.55, -2.2),
				Vector3.ZERO, Vector3(0.8, 0.6, 2.0))
			wing(root, b, 9.0, 6.5, 0.9, 0.0, 0.22)
			fin(root, dark, 1.8, 1.5, 3.0, 1.1, 28)
			fin(root, dark, 1.8, 1.5, 3.0, -1.1, -28)
			part(root, box(1.4, 0.3, 0.3), fire, Vector3(0, 0, 3.4))
			for x in [-3.9, 3.9]:
				part(root, box(0.6, 0.24, 0.6), acc, Vector3(x, 0.02, 3.8))
		_: # single
			tube(root, b, 0.7, 0.55, 7.0, 0.5)
			tube(root, b, 0.0, 0.7, 2.6, -4.3)
			part(root, ball(0.55), glass, Vector3(0, 0.55, -2.2), Vector3.ZERO, Vector3(0.8, 0.7, 1.8))
			wing(root, b, 7.5, 3.2, 0.9)
			wing(root, dark, 3.6, 1.4, 3.6, 0.0, 0.12)
			fin(root, b, 2.2, 1.9, 3.1)
			part(root, ball(0.5), fire, Vector3(0, 0, 4.1), Vector3.ZERO, Vector3(1, 1, 0.5))
			for x in [-3.6, 3.6]:
				part(root, box(0.26, 0.26, 1.6), acc, Vector3(x, 0, 1.9))
	# صواريخ تحت الأجنحة
	if not enemy:
		for x in [-2.3, 2.3]:
			tube(root, white, 0.0, 0.18, 0.5, -0.6, x, -0.4)
			tube(root, white, 0.18, 0.18, 2.0, 0.65, x, -0.4)
	else:
		# علامة العدو: شريط أحمر على الجناح
		part(root, box(2.0, 0.24, 0.5), glow(Color(0.9, 0.15, 0.1), 1.2), Vector3(0, 0.05, 1.2))
	return root


## رادار أرضي: قاعدة وصحن يدور. يرجع [الجذر، الصحن]
static func radar() -> Array:
	if Jet.has_target("radar"):
		return Jet.target("radar")
	var root := Node3D.new()
	part(root, box(5, 2.2, 5), mat(Color(0.55, 0.56, 0.52)), Vector3(0, 1.1, 0))
	part(root, box(3.2, 1.6, 3.2), mat(Color(0.42, 0.44, 0.4)), Vector3(0, 3.0, 0))
	part(root, cyl(0.35, 0.35, 3.5), mat(Color(0.3, 0.3, 0.3)), Vector3(0, 5.4, 0))
	var head := Node3D.new()
	head.position = Vector3(0, 7.2, 0)
	root.add_child(head)
	part(head, cyl(3.4, 2.4, 0.5, 12), mat(Color(0.9, 0.9, 0.88), 0.4), Vector3(0, 0.5, 0), Vector3(65, 0, 0))
	part(head, cyl(0.12, 0.12, 2.6), mat(Color(0.3, 0.3, 0.3)), Vector3(0, 0.9, -1.0), Vector3(65, 0, 0))
	part(root, ball(0.45), glow(Color(1, 0.2, 0.15)), Vector3(1.8, 2.4, 1.8))
	return [root, head]


## منصة صواريخ دفاع جوي: شاحنة وفوقها أنابيب. يرجع [الجذر، القاذف]
## شاحنة عسكرية للقافلة
static func truck() -> Array:
	if Jet.has_target("truck"):
		return Jet.target("truck")
	var root := Node3D.new()
	var olive := mat(Color(0.38, 0.4, 0.3))
	var dark := mat(Color(0.12, 0.12, 0.12))
	part(root, box(2.4, 1.0, 7.0), dark, Vector3(0, 0.9, 0))
	part(root, box(2.5, 2.0, 2.2), olive, Vector3(0, 2.2, -2.4))
	part(root, box(2.6, 2.4, 4.4), mat(Color(0.45, 0.43, 0.33)), Vector3(0, 2.6, 1.0))
	part(root, box(2.2, 0.8, 0.1), mat(Color(0.2, 0.3, 0.4), 0.2, 0.5), Vector3(0, 2.7, -3.52))
	for z in [-2.4, 0.4, 2.4]:
		for x in [-1.25, 1.25]:
			part(root, cyl(0.55, 0.55, 0.4, 10), dark, Vector3(x, 0.55, z), Vector3(0, 0, 90))
	return [root, null]


static func sam() -> Array:
	if Jet.has_target("sam"):
		return Jet.target("sam")
	var root := Node3D.new()
	var olive := mat(Color(0.36, 0.4, 0.28))
	part(root, box(3.0, 1.6, 7.0), olive, Vector3(0, 1.3, 0))
	part(root, box(2.8, 1.4, 2.0), olive, Vector3(0, 2.6, -2.6))
	for z in [-2.4, 0.0, 2.4]:
		for x in [-1.3, 1.3]:
			part(root, cyl(0.45, 0.45, 0.6), mat(Color(0.15, 0.15, 0.15)), Vector3(x, 0.45, z), Vector3(0, 0, 90))
	var launcher := Node3D.new()
	launcher.position = Vector3(0, 2.4, 1.2)
	root.add_child(launcher)
	for x in [-0.55, 0.55]:
		for y in [0.0, 0.9]:
			part(launcher, cyl(0.38, 0.38, 4.6), mat(Color(0.3, 0.34, 0.24)), Vector3(x, y + 1.2, -0.6),
				Vector3(-55, 0, 0))
	return [root, launcher]


## قلعة الرادار (زعيم آخر كل منطقة). يرجع [الجذر، الصحن]
## سفينة حربية (مدمّرة) — الرأس = رادار الصاري
static func ship() -> Array:
	return Jet.target("ship")


## ملجأ طائرات خرساني
static func hangar() -> Array:
	return Jet.target("hangar")


static func fortress() -> Array:
	if Jet.has_target("fortress"):
		return Jet.target("fortress")
	var root := Node3D.new()
	var stone := mat(Color(0.48, 0.47, 0.44))
	part(root, cyl(11, 14, 10, 6), stone, Vector3(0, 5, 0))
	part(root, cyl(6, 8, 14, 6), mat(Color(0.4, 0.4, 0.38)), Vector3(0, 17, 0))
	for a in range(6):
		var ang := a * TAU / 6.0
		part(root, cyl(0.5, 0.5, 9), mat(Color(0.3, 0.3, 0.3)), Vector3(cos(ang) * 10, 14, sin(ang) * 10))
		part(root, ball(0.7), glow(Color(1, 0.2, 0.1)), Vector3(cos(ang) * 10, 19, sin(ang) * 10))
	var head := Node3D.new()
	head.position = Vector3(0, 26, 0)
	root.add_child(head)
	part(head, cyl(7, 5, 0.9, 14), mat(Color(0.92, 0.92, 0.9), 0.35), Vector3(0, 1.5, 0), Vector3(60, 0, 0))
	part(head, ball(1.2), glow(Color(1, 0.3, 0.1)), Vector3(0, 1.8, -1.0))
	return [root, head]


## انفجار: جزيئات برتقالية وضوء يختفي
static var _fx := {}


## مادة جسيمات: لونها من تدرّج الجسيم (حار = جمع ضوء، دخان = شفاف)
static func _fx_mat(additive: bool) -> StandardMaterial3D:
	var key := "add" if additive else "mix"
	if _fx.has(key):
		return _fx[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	var g := GradientTexture2D.new() # بقعة دائرية ناعمة
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.add_point(0.55, Color(1, 1, 1, 0.75 if additive else 0.9))
	gr.set_color(gr.get_point_count() - 1, Color(1, 1, 1, 0))
	g.gradient = gr
	m.albedo_texture = g
	m.disable_receive_shadows = true
	_fx[key] = m
	return m


static func _burst(parent: Node, pos: Vector3, amount: int, life: float, mesh_size: float, vmin: float, vmax: float,
		grav: Vector3, colors: Array, scale_curve: Array, additive: bool, spread := 180.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.92
	p.randomness = 0.5
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2.ONE * mesh_size
	q.material = _fx_mat(additive)
	p.mesh = q
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = grav
	p.damping_min = vmax * 0.6
	p.damping_max = vmax * 1.2
	p.angle_min = 0
	p.angle_max = 360
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var curve := Curve.new()
	for pt in scale_curve:
		curve.add_point(pt)
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, colors[0][1])
	grad.set_color(1, colors[colors.size() - 1][1])
	for k in range(1, colors.size() - 1):
		grad.add_point(colors[k][0], colors[k][1])
	p.color_ramp = grad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.get_tree().create_timer(life + 0.5).timeout.connect(p.queue_free)
	return p


## انفجار: وميض أبيض، كرة نار تكبر وتطفي، دخان أسود يطلع لفوق، شرار وحطام، وضوء، وصوت
static func explosion(parent: Node, pos: Vector3, size := 1.0, sound := true) -> void:
	var s := size
	# كرة النار: أبيض → أصفر → برتقالي → أحمر غامق → دخان
	_burst(parent, pos, 18 if s >= 0.4 else 8, 0.55 + 0.35 * s, 3.2 * s + 0.4, 2.0 * s, 9.0 * s + 2.0, Vector3(0, 3.0, 0),
		[[0.0, Color(1, 1, 0.9, 1)], [0.15, Color(1, 0.85, 0.35, 1)], [0.45, Color(1, 0.45, 0.08, 0.9)],
		[0.75, Color(0.55, 0.12, 0.03, 0.5)], [1.0, Color(0.1, 0.05, 0.03, 0)]],
		[Vector2(0, 0.35), Vector2(0.25, 1.0), Vector2(1, 1.5)], true)
	# شرار وحطام سريع يطيح
	_burst(parent, pos, 26 if s >= 0.4 else 10, 0.5 + 0.5 * s, 0.35 * s + 0.15, 18.0 * s + 6.0, 45.0 * s + 12.0,
		Vector3(0, -14, 0), [[0.0, Color(1, 0.95, 0.7, 1)], [0.6, Color(1, 0.5, 0.1, 1)], [1.0, Color(0.6, 0.15, 0.0, 0)]],
		[Vector2(0, 1), Vector2(1, 0.2)], true)
	if s >= 0.4:
		# دخان أسود كثيف يطلع ويتمدد
		_burst(parent, pos + Vector3.UP * s, 14, 2.6 + 1.2 * s, 3.6 * s + 1.0, 1.5 * s, 6.0 * s, Vector3(0, 2.5 + s, 0),
			[[0.0, Color(0.25, 0.2, 0.18, 0)], [0.12, Color(0.18, 0.15, 0.13, 0.85)], [0.6, Color(0.28, 0.27, 0.26, 0.55)],
			[1.0, Color(0.45, 0.44, 0.43, 0)]], [Vector2(0, 0.6), Vector2(1, 2.6)], false)
	# وميض
	var flash := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 1.0
	fm.height = 2.0
	fm.radial_segments = 10
	fm.rings = 6
	flash.mesh = fm
	var mat := glow(Color(1.0, 0.85, 0.55), 6.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flash.material_override = mat
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(flash)
	flash.global_position = pos
	flash.scale = Vector3.ONE * (0.6 * s + 0.1)
	var ft := flash.create_tween()
	ft.set_parallel(true)
	ft.tween_property(flash, "scale", Vector3.ONE * (3.2 * s + 0.4), 0.18)
	ft.tween_property(mat, "albedo_color:a", 0.0, 0.22)
	ft.chain().tween_callback(flash.queue_free)
	# ضوء يضيء الأرض والطيارات حواليه
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.6, 0.2)
	light.light_energy = 8.0 * minf(s, 1.5) + 1.0
	light.omni_range = 45.0 * s + 8.0
	parent.add_child(light)
	light.global_position = pos
	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.5 + 0.4 * s)
	tw.tween_callback(light.queue_free)
	if sound and s >= 0.3:
		Sfx.explosion(parent, pos, s)
