class_name World
## يبني أرض المهمة: السماء والضوء والضباب والأرض والتلال/المباني حسب المنطقة.

const SIZE := 7000.0


## مظهر كل منطقة: خامات الأرض (من Poly Haven) وصورة السماء
const G := "res://assets/ground/"
const LOOK := {
	"desert": {"low": "aerial_sand", "mid": "aerial_sand", "rock": "aerial_rocks_02", "sky": "autumn_field_puresky",
		"low_tint": Color(1.0, 0.92, 0.8), "mid_tint": Color(0.92, 0.8, 0.66), "rock_tint": Color(1.0, 0.85, 0.7),
		"mid_h": 50.0, "top_h": 9999.0, "slope": 0.6, "tile": 55.0, "sky_energy": 1.0},
	"mountains": {"low": "aerial_grass_rock", "mid": "aerial_grass_rock", "rock": "aerial_rocks_02",
		"sky": "kloofendal_48d_partly_cloudy_puresky", "low_tint": Color(1, 1, 1), "mid_tint": Color(0.85, 0.85, 0.8),
		"rock_tint": Color(1, 1, 1), "mid_h": 160.0, "top_h": 300.0, "slope": 0.8, "tile": 60.0, "sky_energy": 1.0},
	"coast": {"low": "aerial_beach_01", "mid": "aerial_grass_rock", "rock": "aerial_rocks_02", "sky": "sunflowers_puresky",
		"low_tint": Color(1, 1, 1), "mid_tint": Color(1, 1, 1), "rock_tint": Color(1, 1, 1),
		"mid_h": 10.0, "top_h": 9999.0, "slope": 0.75, "tile": 50.0, "sky_energy": 1.0},
	"city": {"low": "aerial_asphalt_01", "mid": "aerial_grass_rock", "rock": "aerial_rocks_02", "sky": "rogland_clear_night",
		"low_tint": Color(0.7, 0.7, 0.75), "mid_tint": Color(0.6, 0.6, 0.6), "rock_tint": Color(0.7, 0.7, 0.7),
		"mid_h": 100.0, "top_h": 9999.0, "slope": 0.75, "tile": 40.0, "sky_energy": 1.5},
	"snow": {"low": "snow_field_aerial", "mid": "snow_field_aerial", "rock": "aerial_rocks_02",
		"sky": "kloofendal_48d_partly_cloudy_puresky", "low_tint": Color(0.97, 0.98, 1.0), "mid_tint": Color(0.92, 0.94, 1.0),
		"rock_tint": Color(0.82, 0.84, 0.9), "mid_h": 60.0, "top_h": 9999.0, "slope": 0.78, "tile": 50.0, "sky_energy": 1.0},
	"ocean": {"low": "aerial_beach_01", "mid": "aerial_grass_rock", "rock": "aerial_rocks_02", "sky": "kloofendal_48d_partly_cloudy_puresky",
		"low_tint": Color(1, 1, 1), "mid_tint": Color(1, 1, 1), "rock_tint": Color(1, 1, 1),
		"mid_h": 8.0, "top_h": 9999.0, "slope": 0.75, "tile": 45.0, "sky_energy": 1.0},
	"canyon": {"low": "aerial_ground_rock", "mid": "aerial_sand", "rock": "aerial_rocks_02", "sky": "autumn_field_puresky",
		"low_tint": Color(1.0, 0.72, 0.52), "mid_tint": Color(0.98, 0.66, 0.45), "rock_tint": Color(0.95, 0.58, 0.42),
		"mid_h": 70.0, "top_h": 9999.0, "slope": 0.72, "tile": 55.0, "sky_energy": 1.1},
	"storm": {"low": "aerial_ground_rock", "mid": "aerial_ground_rock", "rock": "aerial_rocks_02", "sky": "overcast_soil_puresky",
		"low_tint": Color(1.0, 0.9, 0.78), "mid_tint": Color(0.85, 0.72, 0.6), "rock_tint": Color(0.9, 0.75, 0.62),
		"mid_h": 60.0, "top_h": 9999.0, "slope": 0.7, "tile": 55.0, "sky_energy": 0.7},
}

static var _detail_tex: NoiseTexture2D
static var _wave_tex: NoiseTexture2D


static func _noise_tex(freq: float, octaves: int, size: int, normal := false) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.fractal_octaves = octaves
	var t := NoiseTexture2D.new()
	t.width = size
	t.height = size
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = n
	if normal:
		t.as_normal_map = true
		t.bump_strength = 6.0
	return t


## يرجع [العقدة، الأرض (Terrain)]
static func build(zone: Dictionary, avoid: Array, rng: RandomNumberGenerator) -> Array:
	var root := Node3D.new()
	var kind: String = zone.kind
	var look: Dictionary = LOOK.get(kind, LOOK.desert)
	if _detail_tex == null:
		_detail_tex = _noise_tex(0.02, 5, 512)
		_wave_tex = _noise_tex(0.03, 3, 256, true)

	# السماء: صورة 360 حقيقية
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = load("res://assets/sky/%s.jpg" % look.sky)
	sky_mat.energy_multiplier = look.sky_energy
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55 if kind != "city" else 0.5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.tonemap_white = 6.0
	env.glow_enabled = not Game.lite # توهّج للهب والطلقات والانفجارات فقط (الأشياء الساطعة جداً)
	env.glow_intensity = 0.5
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 2.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.1
	env.fog_enabled = true
	env.fog_light_color = zone.fog
	env.fog_density = zone.fog_density * 0.55
	env.fog_sky_affect = 0.15
	env.fog_aerial_perspective = 0.0 if Game.lite else 0.4 # البعيد ياخذ لون السماء
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3({"city": -55, "canyon": -20, "snow": -28}.get(kind, -38), 35, 0)
	sun.light_energy = zone.light
	sun.light_color = {"city": Color(0.6, 0.7, 1.0), "canyon": Color(1.0, 0.78, 0.55), "snow": Color(0.95, 0.97, 1.0)}.get(kind, Color(1.0, 0.95, 0.85))
	sun.shadow_enabled = not Game.lite
	sun.directional_shadow_max_distance = 260.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	root.add_child(sun)

	# الأرض الحقيقية
	var terrain := Terrain.new(kind, avoid, rng.randi())
	var tmat := ShaderMaterial.new()
	tmat.shader = load("res://shaders/terrain_lite.gdshader" if Game.lite else "res://shaders/terrain.gdshader")
	for layer in ["low", "mid", "rock"]:
		tmat.set_shader_parameter(layer + "_tex", load(G + look[layer] + "_diff.jpg"))
		tmat.set_shader_parameter(layer + "_nor", load(G + look[layer] + "_nor.jpg"))
		tmat.set_shader_parameter(layer + "_tint", look[layer + "_tint"])
	tmat.set_shader_parameter("top_tex", load(G + "snow_field_aerial_diff.jpg"))
	tmat.set_shader_parameter("tile", look.tile)
	tmat.set_shader_parameter("mid_height", look.mid_h)
	tmat.set_shader_parameter("top_height", look.top_h)
	tmat.set_shader_parameter("rock_slope", look.slope)
	tmat.set_shader_parameter("detail", _detail_tex)
	tmat.set_shader_parameter("micro_nor", _wave_tex)
	tmat.set_shader_parameter("ripples", 1.0 if kind == "desert" else 0.0)
	tmat.set_shader_parameter("patch_tint", {"desert": Color(0.9, 0.82, 0.72), "mountains": Color(0.8, 0.85, 0.7),
		"coast": Color(0.85, 0.9, 0.75), "ocean": Color(0.85, 0.9, 0.75), "snow": Color(0.88, 0.9, 0.96), "canyon": Color(0.85, 0.62, 0.5), "storm": Color(0.82, 0.7, 0.6)}.get(kind, Color(0.9, 0.9, 0.9)))
	var land := MeshInstance3D.new()
	land.name = "Land"
	land.mesh = terrain.build_mesh(Terrain.SIZE, 170 if Game.lite and not Game.bench else Terrain.GRID)
	land.material_override = tmat
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(land)
	# أرضية بعيدة تحت حواف الخريطة (أو البحر)
	var far := PlaneMesh.new()
	far.size = Vector2(SIZE * 3, SIZE * 3)
	if kind == "coast" or kind == "ocean":
		var wmat := ShaderMaterial.new()
		wmat.shader = load("res://shaders/water.gdshader")
		wmat.set_shader_parameter("waves", _wave_tex)
		Models.part(root, far, wmat, Vector3.ZERO)
	else:
		# أرض بعيدة بنفس التضاريس (أخشن) عشان الأفق يبان جبال وكثبان مش أرض مسطحة
		var outer := MeshInstance3D.new()
		outer.mesh = terrain.build_mesh(Terrain.SIZE * 4.0, 50 if Game.lite and not Game.bench else 90, -4.0)
		outer.material_override = tmat
		outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(outer)

	match kind:
		"city":
			terrain.blocks = _city(root, zone, avoid, rng)
		"mountains":
			_trees(root, terrain, avoid, rng, Color(0.14, 0.3, 0.16))
		"coast":
			_trees(root, terrain, avoid, rng, Color(0.2, 0.36, 0.16))
		"snow":
			_trees(root, terrain, avoid, rng, Color(0.12, 0.22, 0.14))
	if kind != "city":
		_props(root, terrain, avoid, rng, kind, look)
	return [root, terrain]


# ---------------- الطبيعة: صخور وشجيرات ونخيل وقرى (من Blender) ----------------
static var _prop_meshes := {}


static func prop_mesh(name: String) -> Mesh:
	if _prop_meshes.is_empty():
		var path := "res://models/glb/props.glb"
		if not ResourceLoader.exists(path):
			return null
		var scene: Node = (load(path) as PackedScene).instantiate()
		for mi in scene.find_children("*", "MeshInstance3D", true, false):
			_prop_meshes[String(mi.name)] = mi.mesh
		scene.free()
	return _prop_meshes.get(name)


static func _tri_mat(tex: String, nor: String, tint: Color, scale: float, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(tex)
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(nor)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true # كل نسخة تاخذ جزء مختلف من الصورة
	m.uv1_scale = Vector3.ONE * scale
	m.vertex_color_use_as_albedo = true # لون كل نسخة يختلف شوي
	m.roughness = rough
	return m


## يحط نسخ كثيرة من شكل واحد (MultiMesh = رسمة وحدة للجهاز)
## مقسومة لمربعات 600 متر عشان البعيد ينشال من الرسم (أخف على الجوال)
static func _scatter(root: Node3D, mesh: Mesh, mat: Material, xforms: Array, colors: Array, vis := 2600.0) -> void:
	if mesh == null or xforms.is_empty():
		return
	var cells := {}
	for i in xforms.size():
		var o: Vector3 = (xforms[i] as Transform3D).origin
		var key := Vector2i(floori(o.x / 600.0), floori(o.z / 600.0))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(i)
	for key in cells:
		var ids: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = ids.size()
		for k in ids.size():
			mm.set_instance_transform(k, xforms[ids[k]])
			mm.set_instance_color(k, colors[ids[k]])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.visibility_range_end = vis * (0.55 if Game.lite and not Game.bench else 1.0)
		mi.visibility_range_end_margin = 150.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if vis < 1500.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(mi)


static func _props(root: Node3D, terrain: Terrain, avoid: Array, rng: RandomNumberGenerator, kind: String, look: Dictionary) -> void:
	if prop_mesh("rock_a") == null:
		return
	var rock_tint: Color = look.rock_tint
	var rock_mat := _tri_mat(G + look.rock + "_diff.jpg", G + look.rock + "_nor.jpg", rock_tint.darkened(0.05), 0.12)
	var bush_mat := Models.mat(Color(0.34, 0.33, 0.22) if kind != "mountains" else Color(0.22, 0.3, 0.16), 0.95)
	bush_mat.vertex_color_use_as_albedo = true
	var counts: Dictionary = {
		"desert": {"rock": 1500, "boulder": 160, "bush": 3600, "palm": 360, "village": 4},
		"mountains": {"rock": 2100, "boulder": 360, "bush": 2400, "palm": 0, "village": 3},
		"coast": {"rock": 1000, "boulder": 120, "bush": 2400, "palm": 800, "village": 4},
		"storm": {"rock": 2100, "boulder": 420, "bush": 1000, "palm": 0, "village": 2},
		"snow": {"rock": 1500, "boulder": 300, "bush": 0, "palm": 0, "village": 2},
		"ocean": {"rock": 500, "boulder": 80, "bush": 900, "palm": 500, "village": 2},
		"canyon": {"rock": 1800, "boulder": 400, "bush": 1600, "palm": 0, "village": 2},
	}.get(kind, {"rock": 500, "boulder": 80, "bush": 800, "palm": 0, "village": 2}).duplicate()
	if Game.lite and not Game.bench: # الجوال: أقل بكثير من الأشياء المرشوشة
		for k in ["rock", "boulder", "bush", "palm"]:
			counts[k] = int(counts[k] * 0.4)
	var R := 2300.0

	# نقطة عشوائية صالحة: مش فوق هدف، مش في الماء، والميل حسب النوع
	var pick := func(center: Vector3, spread: float, max_slope: float, min_h: float) -> Vector3:
		for t in 8:
			var p := center + Vector3(rng.randf_range(-spread, spread), 0, rng.randf_range(-spread, spread))
			if spread >= R * 0.8: # الانتشار العام: أكثف قريب من ساحة المعركة
				var a := rng.randf() * TAU
				var rr := spread * pow(rng.randf(), 1.6)
				p = center + Vector3(cos(a) * rr, 0, sin(a) * rr)
			if Vector2(p.x, p.z + 150).length() > R:
				continue
			var h := terrain.surface(p.x, p.z)
			var sl := absf(terrain.surface(p.x + 4, p.z) - h) + absf(terrain.surface(p.x, p.z + 4) - h)
			if h < min_h or sl > max_slope or not _far_from(p, avoid, 45.0):
				continue
			p.y = h
			return p
		return Vector3.INF

	var xf := func(p: Vector3, s: float, tilt := 0.0) -> Transform3D:
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		if tilt > 0:
			b = Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(-tilt, tilt)) * b
		return Transform3D(b.scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s)), p)

	var min_h := 2.0 if kind == "coast" or kind == "ocean" else -999.0
	# صخور: متجمعة وأكثر على المنحدرات
	for rname in ["rock_a", "rock_b", "rock_c"]:
		var xs: Array = []
		var cs: Array = []
		var n: int = counts.rock / 3
		var centers: Array = []
		for i in n:
			var c: Vector3 = centers[rng.randi() % centers.size()] if centers.size() > 4 and rng.randf() < 0.6 else Vector3(0, 0, -150)
			var p: Vector3 = pick.call(c, 40.0 if c != Vector3(0, 0, -150) else R, 14.0, min_h)
			if p == Vector3.INF:
				continue
			centers.append(p)
			xs.append(xf.call(p - Vector3.UP * 0.3, rng.randf_range(0.8, 2.6), 0.3))
			var g := rng.randf_range(0.8, 1.1)
			cs.append(Color(g, g, g * rng.randf_range(0.92, 1.0)))
		_scatter(root, prop_mesh(rname), rock_mat, xs, cs, 1800.0)
	var bx: Array = []
	var bc: Array = []
	for i in counts.boulder:
		var p: Vector3 = pick.call(Vector3(0, 0, -150), R, 30.0, min_h)
		if p != Vector3.INF:
			bx.append(xf.call(p - Vector3.UP * 1.0, rng.randf_range(0.7, 2.0), 0.2))
			var g := rng.randf_range(0.75, 1.0)
			bc.append(Color(g, g, g))
	_scatter(root, prop_mesh("boulder"), rock_mat, bx, bc)
	# شجيرات
	for bname in ["bush_a", "bush_b"]:
		var xs: Array = []
		var cs: Array = []
		for i in counts.bush / 2:
			var p: Vector3 = pick.call(Vector3(0, 0, -150), R, 6.0, min_h)
			if p == Vector3.INF:
				continue
			xs.append(xf.call(p, rng.randf_range(0.9, 2.6)))
			cs.append(Color(rng.randf_range(0.75, 1.15), rng.randf_range(0.85, 1.15), rng.randf_range(0.7, 1.0)))
		_scatter(root, prop_mesh(bname), bush_mat, xs, cs, 1100.0)
	# نخيل: واحات متجمعة
	if counts.palm > 0:
		var px: Array = []
		var pc: Array = []
		var oases: Array = []
		for i in 6:
			var o: Vector3 = pick.call(Vector3(0, 0, -150), R * 0.8, 4.0, min_h)
			if o != Vector3.INF:
				oases.append(o)
		for i in counts.palm:
			if oases.is_empty():
				break
			var p: Vector3 = pick.call(oases[rng.randi() % oases.size()], 70.0, 5.0, min_h)
			if p != Vector3.INF:
				px.append(xf.call(p - Vector3.UP * 0.2, rng.randf_range(0.8, 1.35), 0.12))
				pc.append(Color(rng.randf_range(0.85, 1.1), rng.randf_range(0.9, 1.1), 1.0))
		var bark := StandardMaterial3D.new()
		bark.albedo_texture = load(B + "Bark001_1K-JPG_Color.jpg")
		bark.normal_enabled = true
		bark.normal_texture = load(B + "Bark001_1K-JPG_NormalGL.jpg")
		bark.albedo_color = Color(0.85, 0.75, 0.6)
		bark.uv1_triplanar = true
		bark.uv1_scale = Vector3.ONE * 0.6
		var leaf := Models.mat(Color(0.3, 0.42, 0.16), 0.8)
		leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
		leaf.vertex_color_use_as_albedo = true
		_scatter(root, prop_mesh("palm_trunk"), bark, px, pc)
		_scatter(root, prop_mesh("palm_leaves"), leaf, px, pc)
	# قرى: بيوت طين + خيام
	var wall := _tri_mat(G + "aerial_ground_rock_diff.jpg", G + "aerial_ground_rock_nor.jpg", Color(1.0, 0.86, 0.68), 0.3)
	var dark := Models.mat(Color(0.16, 0.12, 0.09), 0.9)
	var tent_mat := Models.mat(Color(0.32, 0.26, 0.2), 0.95)
	tent_mat.vertex_color_use_as_albedo = true
	tent_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var hx := {"house_a": [], "house_b": []}
	var hc := {"house_a": [], "house_b": []}
	var tx: Array = []
	var tc: Array = []
	for v in counts.village:
		var c: Vector3 = pick.call(Vector3(0, 0, -150), R * 0.85, 3.0, min_h)
		if c == Vector3.INF:
			continue
		for k in rng.randi_range(8, 16):
			var p: Vector3 = pick.call(c, 60.0, 3.5, min_h)
			if p == Vector3.INF:
				continue
			var hname: String = ["house_a", "house_b"][rng.randi() % 2]
			# البيوت مصفوفة بنفس اتجاه القرية تقريباً
			var b := Basis(Vector3.UP, v * 0.7 + rng.randf_range(-0.15, 0.15) + (PI / 2 if rng.randf() < 0.5 else 0.0))
			hx[hname].append(Transform3D(b, p - Vector3.UP * 0.4))
			var g := rng.randf_range(0.85, 1.1)
			hc[hname].append(Color(g, g * 0.97, g * 0.92))
		for k in 3:
			var p: Vector3 = pick.call(c, 110.0, 3.0, min_h)
			if p != Vector3.INF:
				tx.append(xf.call(p, rng.randf_range(0.9, 1.3)))
				tc.append(Color(rng.randf_range(0.7, 1.2), rng.randf_range(0.7, 1.0), rng.randf_range(0.6, 0.9)))
	for hname in hx:
		_scatter(root, prop_mesh(hname + "_wall"), wall, hx[hname], hc[hname])
		_scatter(root, prop_mesh(hname + "_dark"), dark, hx[hname], hc[hname])
	_scatter(root, prop_mesh("tent"), tent_mat, tx, tc)


static func _far_from(p: Vector3, avoid: Array, r: float) -> bool:
	for a in avoid:
		if Vector2(p.x - a.x, p.z - a.z).length() < r:
			return false
	return true


static var _tree_mesh: ArrayMesh


## شجرة صنوبر: جذع + تاجين مخروطيين (شكل واحد بسطحين)
static func tree_mesh() -> ArrayMesh:
	if _tree_mesh:
		return _tree_mesh
	var m := ArrayMesh.new()
	for c in [[0.0, 4.2, 8.0, 4.0], [0.0, 3.0, 7.0, 8.5], [0.0, 1.8, 5.0, 12.0]]:
		var arr := Models.cyl(c[0], c[1], c[2], 9).get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			v[i].y += c[3]
		arr[Mesh.ARRAY_VERTEX] = v
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var t := Models.cyl(0.45, 0.6, 4.0, 6).get_mesh_arrays()
	var tv: PackedVector3Array = t[Mesh.ARRAY_VERTEX]
	for i in tv.size():
		tv[i].y += 1.0
	t[Mesh.ARRAY_VERTEX] = tv
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	var leaf := ShaderMaterial.new()
	leaf.shader = load("res://shaders/foliage.gdshader")
	leaf.set_shader_parameter("leaves", load(B + "PineNeedles001_1K-JPG_Color.jpg"))
	leaf.set_shader_parameter("leaves_nor", load(B + "PineNeedles001_1K-JPG_NormalGL.jpg"))
	for i in 3:
		m.surface_set_material(i, leaf)
	var bark := StandardMaterial3D.new()
	bark.albedo_texture = load(B + "Bark001_1K-JPG_Color.jpg")
	bark.normal_enabled = true
	bark.normal_texture = load(B + "Bark001_1K-JPG_NormalGL.jpg")
	bark.uv1_scale = Vector3(2, 1, 1)
	m.surface_set_material(3, bark)
	_tree_mesh = m
	return m


static func _trees(root: Node3D, terrain: Terrain, avoid: Array, rng: RandomNumberGenerator, color: Color) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = tree_mesh()
	var spots: Array = []
	for i in (1000 if Game.lite and not Game.bench else 3000):
		if spots.size() >= 900:
			break
		# الأشجار تتجمع في غابات
		var p := Vector3(rng.randf_range(-2200, 2200), 0, rng.randf_range(-2200, 2200))
		if spots.size() > 0 and rng.randf() < 0.7:
			var q: Vector3 = spots[rng.randi() % spots.size()]
			p = q + Vector3(rng.randf_range(-35, 35), 0, rng.randf_range(-35, 35))
		var h := terrain.surface(p.x, p.z)
		var slope := absf(terrain.surface(p.x + 8, p.z) - h) + absf(terrain.surface(p.x, p.z + 8) - h)
		if h < 4.0 or h > 260.0 or slope > 6.0 or not _far_from(p, avoid, 40.0):
			continue
		p.y = h - 0.5
		spots.append(p)
	mm.instance_count = spots.size()
	for i in spots.size():
		var s := rng.randf_range(0.8, 1.7)
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.3), s)), spots[i])
		mm.set_instance_transform(i, t)
		var g := rng.randf_range(0.75, 1.15)
		mm.set_instance_color(i, Color(g, g * rng.randf_range(0.9, 1.1), g))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	root.add_child(mi)


const B := "res://assets/build/"
static var _bmat := {}


## مادة المباني (بالواجهات المصوّرة)
static func building_material(night: bool) -> ShaderMaterial:
	if _bmat.has(night):
		return _bmat[night]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/building.gdshader")
	var names := ["Facade018A", "Facade006", "Facade001"]
	for i in 3:
		var k: String = ["a", "b", "c"][i]
		m.set_shader_parameter("facade_" + k, load(B + names[i] + "_1K-JPG_Color.jpg"))
		m.set_shader_parameter("nor_" + k, load(B + names[i] + "_1K-JPG_NormalGL.jpg"))
	m.set_shader_parameter("night", 1.0 if night else 0.0)
	_bmat[night] = m
	return m


## صناديق مباني بواجهات حقيقية (MultiMesh). كل مبنى: [مكان القاعدة، العرض، الارتفاع، العمق]
static func buildings(root: Node3D, blocks: Array, night: bool, rng: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Models.box(1, 1, 1)
	mm.instance_count = blocks.size()
	for i in blocks.size():
		var b: Array = blocks[i]
		# الارتفاع مضاعف 3 متر (طابق) عشان الشبابيك ما تنقطع
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(b[1], b[2], b[3])), b[0] + Vector3(0, b[2] / 2.0, 0)))
		mm.set_instance_color(i, Color(rng.randf(), 1, 1))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = building_material(night)
	root.add_child(mi)


## مباني المدينة وأنوار الشبابيك
static func _city(root: Node3D, zone: Dictionary, avoid: Array, rng: RandomNumberGenerator) -> Array:
	var blocks: Array = []
	for gx in range(-14, 15):
		for gz in range(-14, 15):
			if rng.randf() < 0.35:
				continue
			var p := Vector3(gx * 90 + rng.randf_range(-15, 15), 0, gz * 90 + rng.randf_range(-15, 15))
			if not _far_from(p, avoid, 70.0):
				continue
			var floors := rng.randi_range(5, 30) * (2 if absf(gx) < 4 and absf(gz) < 4 else 1)
			blocks.append([p, rng.randf_range(25, 50), floors * 3.0, rng.randf_range(25, 50)])
	buildings(root, blocks, zone.kind == "city", rng)
	return blocks


## ارتفاع الأرض تحت نقطة
static func height_at(terrain, p: Vector3) -> float:
	if terrain is Terrain:
		var h := maxf(terrain.surface(p.x, p.z), 0.0 if terrain.kind == "coast" or terrain.kind == "ocean" else -999.0)
		for b in terrain.blocks:
			var c: Vector3 = b[0]
			if absf(p.x - c.x) < b[1] / 2.0 + 2.0 and absf(p.z - c.z) < b[3] / 2.0 + 2.0:
				h = maxf(h, c.y + b[2])
		return h
	return 0.0
