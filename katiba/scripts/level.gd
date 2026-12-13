class_name Level
extends Node3D
## يبني ساحة المعركة: سماء وإضاءة، أرض بتضاريس واصطدام، مباني وتحصينات من وصف المرحلة،
## نقاط تغطية للأعداء، وشبكة ملاحة (navmesh) عشان الأعداء يمشون حول العوائق.

const SIZE := 420.0 # الساحة القريبة (متر)
const GRID := 168 # 2.5 متر للمربع
const G := "res://assets/ground/"

var kind := "desert"
var flats: Array = [] # [x, z, نصف قطر] أماكن مستوية تحت المباني
var cover: Array = [] # [مكان، اتجاه الحماية]
var depots: Array = [] # [مكان، عقدة]
var sarab_node: Node3D = null
var _sea_node: MeshInstance3D = null
var _weather_node: CPUParticles3D = null
var _lightning_light: DirectionalLight3D = null
var _lightning_t := 5.5
var _wave_t := 0.0
var _time_name := "day"
var heights := PackedFloat32Array()
var _n := 0
var _step := 1.0
var _noise := FastNoiseLite.new()
var _noise2 := FastNoiseLite.new()
var nav: NavigationRegion3D
var sun: DirectionalLight3D
var _mats := {}
var _fire_lights := 0

# [صورة السماء، ميلان الشمس، لون الشمس، شدة الشمس، لون الضباب، لون الإضاءة المحيطة الثابتة للأندرويد، شدة المحيطة]
const SKIES := {
	"dawn": ["autumn_field_puresky", -26.0, Color(1.0, 0.82, 0.60), 1.25, Color(0.84, 0.72, 0.60), Color(0.64, 0.68, 0.78), 0.70],
	"day": ["kloofendal_48d_partly_cloudy_puresky", -48.0, Color(1.0, 0.94, 0.84), 1.32, Color(0.78, 0.82, 0.88), Color(0.66, 0.74, 0.86), 0.70],
	"dusk": ["autumn_field_puresky", -24.0, Color(1.0, 0.74, 0.48), 1.24, Color(0.82, 0.62, 0.48), Color(0.62, 0.54, 0.52), 0.72],
	"night": ["rogland_clear_night", -38.0, Color(0.72, 0.82, 1.0), 0.82, Color(0.16, 0.20, 0.32), Color(0.34, 0.42, 0.58), 0.78],
	"storm": ["overcast_soil_puresky", -34.0, Color(0.78, 0.84, 0.92), 1.02, Color(0.42, 0.48, 0.56), Color(0.52, 0.58, 0.68), 0.78],
	"snow_day": ["sunflowers_puresky", -42.0, Color(0.95, 0.97, 1.0), 1.24, Color(0.76, 0.82, 0.90), Color(0.66, 0.74, 0.88), 0.70],
}


func build(m: Dictionary, with_nav := true) -> void:
	kind = m.kind
	_noise.seed = hash(m.title)
	_noise.frequency = 0.012
	_noise.fractal_octaves = 3
	_noise2.seed = hash(m.title) + 7
	_noise2.frequency = 0.004
	for it in m.map:
		match it[0]:
			"road", "wall", "fence", "rocks", "palms", "pines", "sea", "fire", "boat": pass
			"house", "bldg", "bunker": flats.append([it[1], it[2], maxf(it[3], it[4]) * 0.8 + 4.0])
			"ship": flats.append([it[1], it[2], 32.0])
			_: flats.append([it[1], it[2], 9.0])
	flats.append([m.player[0], m.player[1], 8.0])
	_time_name = str(m.time)
	_environment(m.time)
	_setup_weather(m.time)
	_ground()
	for it in m.map:
		call("_" + it[0], it)
	_scatter_ground_detail()
	_streetlamps()
	if with_nav:
		_bake_nav()


# ---------------- الأرض ----------------
func height(x: float, z: float) -> float:
	var d := Vector2(x, z).length()
	var h := 0.0
	match kind:
		"canyon": # قاع وادي مستوي وجدران حمراء عالية على الأطراف
			h = (_noise.get_noise_2d(x, z) * 0.5 + 0.5) * 2.5
			var wall := smoothstep(110.0, 170.0, absf(x) + _noise2.get_noise_2d(x, z) * 40.0)
			h += wall * 70.0 * (0.8 + 0.4 * (_noise2.get_noise_2d(z, x) * 0.5 + 0.5))
			h = lerpf(h, floor(h / 12.0) * 12.0, wall * 0.5) # طبقات صخر
		"mountain": # هضبة جبلية وعرة محاطة بقمم شاهقة بعيداً عن ساحة اللعب ونقطة البداية
			h = (_noise.get_noise_2d(x * 0.7, z * 0.7) * 0.5 + 0.5) * 3.8
			var rim := smoothstep(118.0, 205.0, d + _noise2.get_noise_2d(x, z) * 22.0)
			h += rim * 76.0 * (0.65 + 0.5 * (_noise2.get_noise_2d(z, x) * 0.5 + 0.5))
		"port": # رصيف ميناء مستوٍ يطل على البحر في الشمال
			h = 0.6
			var hills := smoothstep(98.0, 195.0, maxf(0.0, z + 30.0) + maxf(0.0, -x - 45.0) * 0.5)
			h += hills * 26.0 * (_noise.get_noise_2d(x * 0.5, z * 0.5) * 0.5 + 0.5)
			if z < -78.0:
				h = lerpf(0.6, -6.5, smoothstep(-78.0, -86.0, z))
		"city": # شوارع مدينة مستوية مع مرتفعات بعيدة على الأفق
			h = 0.6 + smoothstep(130.0, 240.0, d) * 18.0 * (_noise.get_noise_2d(x, z) * 0.5 + 0.5)
		"snow": # قمة جبل ثلجي: منحدر ناعم صاعد نحو القاعدة في الشمال وقمم ثلجية محيطة خارج ساحة القتال
			var slope := clampf((-z + 65.0) / 145.0, 0.0, 1.0) * 8.5
			h = slope + (_noise.get_noise_2d(x * 0.8, z * 0.8) * 0.5 + 0.5) * 2.4
			var peaks := smoothstep(118.0, 205.0, d + _noise2.get_noise_2d(x, z) * 20.0)
			h += peaks * 82.0 * (0.7 + 0.4 * (_noise2.get_noise_2d(z, x) * 0.5 + 0.5))
		_: # صحراء: كثبان خفيفة قريب، تكبر بعيد
			var dunes := _noise.get_noise_2d(x * 0.5, z) * 0.5 + 0.5
			h = dunes * dunes * 5.0 + (_noise2.get_noise_2d(x, z) * 0.5 + 0.5) * 6.0
			h += smoothstep(120.0, 260.0, d) * (_noise2.get_noise_2d(z, x) * 0.5 + 0.5) * 45.0
	var flat := 1.0
	for f in flats:
		var dd := Vector2(x - f[0], z - f[1]).length()
		flat = minf(flat, smoothstep(f[2], f[2] + 14.0, dd))
	var base_flat := 0.6 if kind != "snow" else clampf((-z + 65.0) / 145.0, 0.0, 1.0) * 8.5 + 0.6
	return lerpf(base_flat, h, flat)


## ارتفاع الأرض المرسومة بالضبط (نفس مثلثات الشبكة)
func ground_y(x: float, z: float) -> float:
	var fx := (x + SIZE / 2.0) / _step
	var fz := (z + SIZE / 2.0) / _step
	if fx < 0.0 or fz < 0.0 or fx >= _n - 1 or fz >= _n - 1:
		return height(x, z)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var a := j * _n + i
	var h00 := heights[a]
	var h10 := heights[a + 1]
	var h01 := heights[a + _n]
	var h11 := heights[a + _n + 1]
	if u + v <= 1.0:
		return h00 + (h10 - h00) * u + (h01 - h00) * v
	return h11 + (h01 - h11) * (1.0 - u) + (h10 - h11) * (1.0 - v)


func _ground_mesh(size: float, grid: int, drop: float) -> ArrayMesh:
	var n := grid + 1
	var step := size / grid
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	var half_inner := SIZE * 0.5
	for j in n:
		for i in n:
			var x := i * step - size / 2.0
			var z := j * step - size / 2.0
			if drop == 0.0:
				hs[j * n + i] = height(x, z)
			else:
				# شبكة الأفق الخارجية: تبقى دائماً أسفل أرض الساحة (-2.2م) عند الحافة وتصعد تدريجياً بعيداً عن منطقة اللعب!
				var md := maxf(absf(x), absf(z))
				var far_t := smoothstep(half_inner, half_inner + 140.0, md)
				hs[j * n + i] = height(x, z) * lerpf(1.0, 1.22, far_t) + drop
	if drop == 0.0:
		heights = hs
		_n = n
		_step = step
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n:
		for i in n:
			var h := hs[j * n + i]
			var hl := hs[j * n + maxi(i - 1, 0)]
			var hr := hs[j * n + mini(i + 1, n - 1)]
			var hd := hs[maxi(j - 1, 0) * n + i]
			var hu := hs[mini(j + 1, n - 1) * n + i]
			st.set_normal(Vector3(hl - hr, 2.0 * step, hd - hu).normalized())
			st.add_vertex(Vector3(i * step - size / 2.0, h, j * step - size / 2.0))
	for j in grid:
		for i in grid:
			if drop != 0.0:
				# نحذف تماماً كل مربعات شبكة الأفق الواقعة داخل ساحة اللعب حتى لا تظهر أي مثلثات تراب وهمية فوق الأرض أبداً!
				var cx := (float(i) + 0.5) * step - size / 2.0
				var cz := (float(j) + 0.5) * step - size / 2.0
				if maxf(absf(cx), absf(cz)) < half_inner - step * 0.5:
					continue
			var a := j * n + i
			st.add_index(a); st.add_index(a + 1); st.add_index(a + n)
			st.add_index(a + 1); st.add_index(a + n + 1); st.add_index(a + n)
	return st.commit()


func _ground() -> void:
	var look: Array = {
		"desert": ["aerial_sand", "aerial_ground_rock", "aerial_rocks_02", Color(0.84, 0.74, 0.58), Color(0.82, 0.72, 0.58), Color(0.76, 0.66, 0.54)],
		"canyon": ["aerial_ground_rock", "aerial_sand", "aerial_rocks_02", Color(0.90, 0.64, 0.46), Color(0.86, 0.58, 0.40), Color(0.82, 0.52, 0.38)],
		"mountain": ["aerial_grass_rock", "aerial_rocks_02", "aerial_rocks_02", Color(0.70, 0.76, 0.68), Color(0.68, 0.70, 0.74), Color(0.64, 0.68, 0.74)],
		"port": ["aerial_asphalt_01", "aerial_beach_01", "aerial_rocks_02", Color(0.68, 0.70, 0.74), Color(0.72, 0.70, 0.66), Color(0.62, 0.66, 0.70)],
		"city": ["aerial_asphalt_01", "aerial_ground_rock", "aerial_rocks_02", Color(0.50, 0.52, 0.56), Color(0.58, 0.58, 0.60), Color(0.52, 0.52, 0.56)],
		"snow": ["snow_field_aerial", "snow_field_aerial", "aerial_rocks_02", Color(0.90, 0.94, 0.99), Color(0.86, 0.91, 0.97), Color(0.72, 0.78, 0.86)],
	}.get(kind, ["aerial_sand", "aerial_ground_rock", "aerial_rocks_02", Color(0.84, 0.74, 0.58), Color(0.82, 0.72, 0.58), Color(0.76, 0.66, 0.54)])
	var tm := ShaderMaterial.new()
	tm.shader = load("res://shaders/terrain_lite.gdshader" if (Game.lite or Game.mobile) else "res://shaders/terrain.gdshader")
	var k := 0
	for layer in ["low", "mid", "rock"]:
		tm.set_shader_parameter(layer + "_tex", load(G + look[k] + "_diff.jpg"))
		tm.set_shader_parameter(layer + "_nor", load(G + look[k] + "_nor.jpg"))
		tm.set_shader_parameter(layer + "_tint", look[k + 3])
		k += 1
	tm.set_shader_parameter("top_tex", load(G + "snow_field_aerial_diff.jpg"))
	tm.set_shader_parameter("tile", 18.0)
	tm.set_shader_parameter("mid_height", 30.0)
	tm.set_shader_parameter("rock_slope", 0.58 if kind == "snow" else 0.76)
	var det := NoiseTexture2D.new()
	det.width = 512
	det.height = 512
	det.seamless = true
	det.generate_mipmaps = true
	det.noise = FastNoiseLite.new()
	det.noise.frequency = 0.02
	tm.set_shader_parameter("detail", det)
	var mic := NoiseTexture2D.new()
	mic.width = 256
	mic.height = 256
	mic.seamless = true
	mic.as_normal_map = true
	mic.bump_strength = 6.0
	mic.generate_mipmaps = true
	mic.noise = FastNoiseLite.new()
	mic.noise.frequency = 0.03
	tm.set_shader_parameter("micro_nor", mic)
	tm.set_shader_parameter("ripples", 1.0 if kind == "desert" else 0.0)
	tm.set_shader_parameter("patch_tint", Color(0.9, 0.82, 0.72) if kind == "desert" else Color(0.85, 0.62, 0.5))
	var land := MeshInstance3D.new()
	land.name = "Land"
	var g_res := 120 if Game.mobile else GRID
	land.mesh = _ground_mesh(SIZE, g_res, 0.0)
	land.material_override = tm
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(land)
	var outer := MeshInstance3D.new()
	outer.mesh = _ground_mesh(SIZE * 8.0, 64 if Game.mobile else 70, -2.2)
	outer.material_override = tm
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(outer)
	# الاصطدام: خريطة ارتفاعات
	var body := StaticBody3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = _n
	hm.map_depth = _n
	hm.map_data = heights
	var cs := CollisionShape3D.new()
	cs.shape = hm
	cs.scale = Vector3(_step, 1.0, _step)
	body.add_child(cs)
	add_child(body)
	# حواف الساحة: جدار غير مرئي
	for s in [[Vector3(0, 20, -SIZE / 2 + 20), Vector3(SIZE, 60, 2)], [Vector3(0, 20, SIZE / 2 - 20), Vector3(SIZE, 60, 2)],
			[Vector3(-SIZE / 2 + 20, 20, 0), Vector3(2, 60, SIZE)], [Vector3(SIZE / 2 - 20, 20, 0), Vector3(2, 60, SIZE)]]:
		_box_col(s[0], s[1], 0.0, false)


func _environment(time: String) -> void:
	var s: Array = SKIES[time]
	var sm := PanoramaSkyMaterial.new()
	sm.panorama = load("res://assets/sky/%s.jpg" % s[0])
	sm.energy_multiplier = s[3]
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# استخدام إضاءة محيطة لونية ثابتة (AMBIENT_SOURCE_COLOR) بدل السماء لتفادي الظلال السوداء التامة على معالجات Adreno GLES3!
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = s[5]
	env.ambient_light_energy = s[6] + (0.24 if Game.lite else 0.0)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.94
	env.tonemap_white = 6.0
	env.glow_enabled = (not Game.lite) and (not Game.mobile)
	env.glow_intensity = 0.42
	env.glow_strength = 0.85
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.55
	env.adjustment_enabled = not Game.lite
	env.adjustment_brightness = 0.99
	env.adjustment_contrast = 1.10
	env.adjustment_saturation = 1.12
	env.fog_enabled = true
	env.fog_light_color = s[4]
	env.fog_density = 0.0014 if time != "night" else 0.0028
	env.fog_sky_affect = 0.22
	env.fog_aerial_perspective = 0.0 if (Game.lite or Game.mobile) else 0.38
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(s[1], 140, 0)
	sun.light_color = s[2]
	sun.light_energy = s[3]
	sun.shadow_enabled = not Game.lite
	sun.directional_shadow_max_distance = 48.0 if Game.mobile else (135.0 if not Game.lite else 85.0)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if Game.mobile else (DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if Game.lite else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS)
	sun.directional_shadow_blend_splits = (not Game.mobile) and (not Game.lite)
	sun.shadow_blur = 0.7 if Game.mobile else 1.65
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.6
	add_child(sun)
	# على التابلت: نكتفي بشمس واحدة + إضاءة محيطة لونية ناعمة (ضوء التعبئة الثاني للكمبيوتر فقط لتوفير نصف حمل البكسلات على Adreno!)
	if not Game.lite and not Game.mobile:
		var fill := DirectionalLight3D.new()
		fill.rotation_degrees = Vector3(-32.0, -42.0, 0.0)
		fill.light_color = s[5].lightened(0.24)
		fill.light_energy = 0.36 if time != "night" else 0.28
		fill.shadow_enabled = false
		add_child(fill)
	elif Game.mobile and not Game.lite:
		env.ambient_light_energy += 0.16


# ---------------- خامات ----------------
func mat(name: String) -> Material:
	if _mats.has(name):
		return _mats[name]
	var m := StandardMaterial3D.new()
	m.roughness = 0.9
	var tex := func(t: String, tint: Color, scale: float):
		m.albedo_texture = load(G + t + "_diff.jpg")
		m.normal_enabled = true
		m.normal_texture = load(G + t + "_nor.jpg")
		m.albedo_color = tint
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE / scale
	match name:
		"mud":
			tex.call("aerial_ground_rock", Color(0.98, 0.84, 0.66), 4.0)
			m.normal_scale = 1.1
		"concrete":
			tex.call("aerial_asphalt_01", Color(0.84, 0.82, 0.79), 5.0)
			m.normal_scale = 1.05
			m.roughness = 0.84
		"sand": tex.call("aerial_sand", Color(0.95, 0.85, 0.66), 2.0)
		"rock":
			var rk_c := Color(0.90, 0.80, 0.68) if kind == "desert" else (Color(0.70, 0.76, 0.84) if kind == "snow" else (Color(0.60, 0.64, 0.68) if kind == "mountain" else Color(0.92, 0.60, 0.45)))
			tex.call("aerial_rocks_02", rk_c, 6.0)
			m.normal_scale = 1.15
		"asphalt":
			tex.call("aerial_asphalt_01", Color(0.56, 0.55, 0.54), 7.0)
			m.roughness = 0.78
			m.normal_scale = 1.0
		"wood":
			m.albedo_texture = load("res://assets/build/Bark001_1K-JPG_Color.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/build/Bark001_1K-JPG_NormalGL.jpg")
			m.normal_scale = 0.50
			m.albedo_color = Color(0.62, 0.46, 0.30)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.35
			m.roughness = 0.86
		"crate":
			m.albedo_texture = load(G + "aerial_sand_diff.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/build/Bark001_1K-JPG_NormalGL.jpg")
			m.normal_scale = 0.42
			m.albedo_color = Color(0.64, 0.49, 0.31)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.40
			m.roughness = 0.84
		"bag": tex.call("aerial_sand", Color(0.82, 0.74, 0.56), 0.6)
		"mud2":
			tex.call("aerial_ground_rock", Color(0.97, 0.94, 0.86), 4.0)
			m.normal_scale = 1.05
		"mud3":
			tex.call("aerial_ground_rock", Color(0.92, 0.74, 0.6), 4.0)
			m.normal_scale = 1.05
		"plinth": tex.call("aerial_ground_rock", Color(0.62, 0.52, 0.42), 3.0)
		"olive":
			m.albedo_texture = load("res://assets/metal/green_metal_rust_diff.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/metal/green_metal_rust_nor.jpg")
			m.normal_scale = 0.90
			m.albedo_color = Color(0.72, 0.76, 0.58)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.3
			m.metallic = 0.16
			m.roughness = 0.66
		"metal":
			m.albedo_texture = load("res://assets/metal/metal_plate_diff.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/metal/metal_plate_nor.jpg")
			m.normal_scale = 0.90
			m.albedo_color = Color(0.58, 0.60, 0.64)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.45
			m.metallic = 0.22
			m.roughness = 0.48
		"dark":
			m.albedo_texture = load("res://assets/metal/metal_plate_diff.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/metal/metal_plate_nor.jpg")
			m.normal_scale = 0.65
			m.albedo_color = Color(0.22, 0.23, 0.25)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.60
			m.metallic = 0.16
			m.roughness = 0.55
		"cloth":
			m.albedo_texture = load(G + "aerial_sand_diff.jpg")
			m.normal_enabled = true
			m.normal_texture = Models._micro_normal("canvas", 0.45, 2.5, 19)
			m.normal_scale = 0.55
			m.albedo_color = Color(0.74, 0.66, 0.50)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.85
			m.roughness = 0.94
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"red":
			m.albedo_texture = load("res://assets/metal/metal_plate_diff.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/metal/metal_plate_nor.jpg")
			m.normal_scale = 0.70
			m.albedo_color = Color(0.88, 0.18, 0.13)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.55
			m.metallic = 0.12
			m.roughness = 0.55
		"white":
			m.normal_enabled = true
			m.normal_texture = load(G + "aerial_asphalt_01_nor.jpg")
			m.normal_scale = 0.35
			m.albedo_color = Color(0.90, 0.90, 0.87)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.45
			m.roughness = 0.74
		"green":
			m.albedo_texture = load("res://assets/build/PineNeedles001_1K-JPG_Color.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/build/PineNeedles001_1K-JPG_NormalGL.jpg")
			m.normal_scale = 0.75
			m.albedo_color = Color(0.52, 0.78, 0.44)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.75
			m.roughness = 0.86
		"wire":
			m.albedo_color = Color(0.42, 0.44, 0.46, 0.55)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"steel":
			m.albedo_texture = load("res://assets/metal/metal_plate_diff.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/metal/metal_plate_nor.jpg")
			m.normal_scale = 0.95
			m.albedo_color = Color(0.76, 0.80, 0.85)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.25
			m.metallic = 0.18
			m.roughness = 0.56
		"cont_red":
			m.albedo_texture = load("res://assets/metal/metal_plate_diff.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/metal/metal_plate_nor.jpg")
			m.normal_scale = 0.85
			m.albedo_color = Color(0.95, 0.34, 0.26)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.35
			m.metallic = 0.12
			m.roughness = 0.62
		"cont_blue":
			m.albedo_texture = load("res://assets/metal/metal_plate_diff.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/metal/metal_plate_nor.jpg")
			m.normal_scale = 0.85
			m.albedo_color = Color(0.28, 0.56, 0.90)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.35
			m.metallic = 0.12
			m.roughness = 0.62
		"cont_yellow":
			m.albedo_texture = load("res://assets/metal/metal_plate_diff.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/metal/metal_plate_nor.jpg")
			m.normal_scale = 0.85
			m.albedo_color = Color(0.98, 0.78, 0.24)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.35
			m.metallic = 0.12
			m.roughness = 0.62
		"hull":
			m.albedo_texture = load("res://assets/metal/metal_plate_diff.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/metal/metal_plate_nor.jpg")
			m.normal_scale = 0.90
			m.albedo_color = Color(0.46, 0.52, 0.58)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.15
			m.metallic = 0.16
			m.roughness = 0.58
		"sea":
			m.albedo_color = Color(0.06, 0.18, 0.27, 0.93)
			m.normal_enabled = true
			m.normal_texture = Models._micro_normal("sea_waves", 0.08, 3.2, 41)
			m.normal_scale = 0.65
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.055
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.metallic = 0.20
			m.roughness = 0.14
		"facade1":
			m.albedo_texture = load("res://assets/build/Facade001_1K-JPG_Color.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/build/Facade001_1K-JPG_NormalGL.jpg")
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.16
			m.roughness = 0.75
		"facade2":
			m.albedo_texture = load("res://assets/build/Facade006_1K-JPG_Color.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/build/Facade006_1K-JPG_NormalGL.jpg")
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.16
			m.roughness = 0.72
		"facade_lit":
			m.albedo_texture = load("res://assets/build/Facade018A_1K-JPG_Color.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/build/Facade018A_1K-JPG_NormalGL.jpg")
			m.emission_enabled = true
			m.emission_texture = load("res://assets/build/Facade018A_1K-JPG_Emission.jpg")
			m.emission_energy_multiplier = 0.95
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.16
			m.roughness = 0.65
		"bark":
			m.albedo_texture = load("res://assets/build/Bark001_1K-JPG_Color.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/build/Bark001_1K-JPG_NormalGL.jpg")
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.5
		"pine":
			m.albedo_texture = load("res://assets/build/PineNeedles001_1K-JPG_Color.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/build/PineNeedles001_1K-JPG_NormalGL.jpg")
			m.albedo_color = Color(0.55, 0.72, 0.52)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.55
			m.roughness = 0.90
		"snow_cap":
			m.albedo_texture = load(G + "snow_field_aerial_diff.jpg")
			m.normal_enabled = true
			m.normal_texture = load(G + "snow_field_aerial_nor.jpg")
			m.normal_scale = 0.65
			m.albedo_color = Color(0.94, 0.97, 1.0)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.35
			m.roughness = 0.84
		"lamp_glow":
			m.albedo_color = Color(1.0, 0.90, 0.68)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.emission_enabled = true
			m.emission = Color(1.0, 0.86, 0.56)
			m.emission_energy_multiplier = 3.6
		"sarab_glow":
			m.albedo_color = Color(0.25, 0.85, 1.0)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.emission_enabled = true
			m.emission = Color(0.25, 0.85, 1.0)
			m.emission_energy_multiplier = 4.0
		"fire_glow":
			m.albedo_color = Color(1.0, 0.48, 0.12)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.emission_enabled = true
			m.emission = Color(1.0, 0.45, 0.08)
			m.emission_energy_multiplier = 3.2
	# على التابلت (Adreno 619): نعطّل خرائط النتوءات الثقيلة عن المباني والصناديق مع الإبقاء على كل صور الخامات الواقعية (أسرع بـ 2.5x!)
	if Game.lite or Game.mobile:
		m.normal_enabled = false
	_mats[name] = m
	return m


# ---------------- قطع البناء ----------------
func _box_col(pos: Vector3, size: Vector3, rot: float, visible_mesh := true, m := "mud", parent: Node3D = self) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation.y = rot
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	if visible_mesh:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat(m)
		b.add_child(mi)
	parent.add_child(b)
	return b


func _cyl_col(pos: Vector3, radius: float, height: float, parent: Node3D = self) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	b.add_child(cs)
	parent.add_child(b)
	return b


## يفحص أن الموقع خالٍ من المباني والطرق ونقطة بداية اللاعب قبل زرع شجرة أو صخرة أو عمود إنارة!
func _spot_blocked(px: float, pz: float, pad := 2.0) -> bool:
	for f in flats:
		if Vector2(px - float(f[0]), pz - float(f[1])).length() < float(f[2]) + pad:
			return true
	if absf(px) < 4.5 + pad * 0.5 and kind in ["desert", "city", "port", "mountain"]:
		return true
	return false


func _deco(mesh: Mesh, m: String, pos: Vector3, rot := 0.0, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(m)
	mi.position = pos
	mi.rotation.y = rot
	if Game.mobile:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _gy(x: float, z: float) -> float:
	return ground_y(x, z)


func _add_cover(p: Vector3, facing: Vector3) -> void:
	cover.append([p, facing.normalized()])


## بيت: 4 جدران وباب في الجهة الأمامية (+Z محلياً مدوّر بـ rot) وسقف
func _house(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var w: float = it[3]
	var d: float = it[4]
	var h: float = it[5]
	var rot := deg_to_rad(it[6])
	var root := Node3D.new()
	root.position = Vector3(x, _gy(x, z) - 0.2, z)
	root.rotation.y = rot
	add_child(root)
	var t := 0.35
	var door := 1.6
	var hs := absi(int(x * 7.0 + z * 13.0))
	var mm: String = ["mud", "mud2", "mud3"][hs % 3] # كل بيت بلون
	_box_col(Vector3(0, h / 2, -d / 2), Vector3(w, h, t), 0.0, true, mm, root) # خلف
	_box_col(Vector3(-w / 2, h / 2, 0), Vector3(t, h, d), 0.0, true, mm, root)
	_box_col(Vector3(w / 2, h / 2, 0), Vector3(t, h, d), 0.0, true, mm, root)
	var side := (w - door) / 2.0
	_box_col(Vector3(-w / 2 + side / 2, h / 2, d / 2), Vector3(side, h, t), 0.0, true, mm, root) # قدام يسار الباب
	_box_col(Vector3(w / 2 - side / 2, h / 2, d / 2), Vector3(side, h, t), 0.0, true, mm, root)
	_box_col(Vector3(0, h - 0.4, d / 2), Vector3(door, 0.8, t), 0.0, true, mm, root) # فوق الباب
	_box_col(Vector3(0, h + 0.1, 0), Vector3(w + 0.3, 0.2, d + 0.3), 0.0, true, mm, root) # سقف
	for s in [-1, 1]: # حاجز السطح
		_box_col(Vector3(0, h + 0.5, s * (d / 2 + 0.05)), Vector3(w + 0.3, 0.6, 0.25), 0.0, true, mm, root)
		_box_col(Vector3(s * (w / 2 + 0.05), h + 0.5, 0), Vector3(0.25, 0.6, d + 0.3), 0.0, true, mm, root)
		# حافة فوق الحاجز (تكسر شكل الصندوق)
		_deco(_bm(Vector3(w + 0.42, 0.08, 0.36)), "plinth", Vector3(0, h + 0.84, s * (d / 2 + 0.05)), 0.0, root)
		_deco(_bm(Vector3(0.36, 0.08, d + 0.42)), "plinth", Vector3(s * (w / 2 + 0.05), h + 0.84, 0), 0.0, root)
	# قاعدة داكنة حول البيت (مثل اللياسة التحتية)
	for s in [-1, 1]:
		_deco(_bm(Vector3(w + 0.08, 0.6, 0.06)), "plinth", Vector3(0, 0.3, s * (d / 2 + t / 2)), 0.0, root)
		_deco(_bm(Vector3(0.06, 0.6, d + 0.08)), "plinth", Vector3(s * (w / 2 + t / 2), 0.3, 0), 0.0, root)
	# شبابيك بإطار ودرف (خلف + جنب)
	for s in [-1, 1]:
		_kit_put([["window_wood", "wood"], ["window_dark", "dark"]], Vector3(s * w / 4, h * 0.55, -d / 2 - t / 2), PI, root)
	_kit_put([["window_wood", "wood"], ["window_dark", "dark"]], Vector3(w / 2 + t / 2, h * 0.55, -d / 6), PI / 2, root)
	if hs % 2 == 0:
		_kit_put([["window_wood", "wood"], ["window_dark", "dark"]], Vector3(-w / 2 - t / 2, h * 0.55, d / 6), -PI / 2, root)
	# باب خشب مفتوح على الجدار + عتبة
	_kit_put([["door_wood", "wood"], ["door_metal", "metal"]], Vector3(door / 2 + 0.02, 0.2, d / 2 + t / 2 + 0.04), 0.0, root)
	_deco(_bm(Vector3(door + 0.3, 0.14, t + 0.12)), "wood", Vector3(0, h - 0.82, d / 2), 0.0, root)
	# جسور السقف بارزة
	var nb := int(w / 1.1)
	for k in nb:
		var bx := -w / 2 + 0.55 + k * (w - 1.1) / maxf(nb - 1, 1)
		_kit_put([["beam", "wood"]], Vector3(bx, h - 0.05, -d / 2 + 0.05), 0.0, root)
		if absf(bx) > door / 2 + 0.25:
			_kit_put([["beam", "wood"]], Vector3(bx, h - 0.05, d / 2 - 0.05), PI, root)
	# مكيف وخزان ماء (مش في كل بيت)
	if hs % 3 != 1:
		_kit_put([["ac_white", "white"], ["ac_dark", "dark"]], Vector3(w / 2 + t / 2 + 0.17, h * 0.45, d / 4), PI / 2, root)
	if hs % 2 == 1:
		_kit_put([["tank_white", "white"], ["tank_metal", "metal"]], Vector3(w / 4, h + 0.2, -d / 4), 0.0, root)
	_deco(_bm(Vector3(w - 0.4, 0.05, d - 0.4)), "sand", Vector3(0, 0.22, 0), 0.0, root)
	var front := Vector3(0, 0, 1).rotated(Vector3.UP, rot)
	var right := Vector3(1, 0, 0).rotated(Vector3.UP, rot)
	var c := root.position
	_add_cover(c + front * (d / 2 + 1.0) + right * (w / 2 - 0.6), -front)
	_add_cover(c + front * (d / 2 + 1.0) - right * (w / 2 - 0.6), -front)
	_add_cover(c - front * (d / 2 + 1.0), front)
	_add_cover(c + right * (w / 2 + 1.0), -right)
	_add_cover(c - right * (w / 2 + 1.0), right)


func _bm(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(r: float, h: float, seg := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


func _post(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	_house(["house", x, z, 6.0, 5.0, 2.9, 0])
	var y := _gy(x, z)
	_deco(_cyl(0.06, 8.0), "metal", Vector3(x + 4.0, y + 4.0, z + 3.0))
	_cyl_col(Vector3(x + 4.0, y + 4.0, z + 3.0), 0.16, 8.0)
	var flag := _deco(_bm(Vector3(1.6, 1.0, 0.03)), "green", Vector3(x + 4.85, y + 7.4, z + 3.0))
	flag.set_meta("flag", true)


func _tower(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var y := _gy(x, z)
	for dx in [-1.4, 1.4]:
		for dz in [-1.4, 1.4]:
			_box_col(Vector3(x + dx, y + 2.6, z + dz), Vector3(0.25, 5.2, 0.25), 0.0, true, "wood")
	_box_col(Vector3(x, y + 5.3, z), Vector3(3.6, 0.2, 3.6), 0.0, true, "wood")
	for s in [-1, 1]:
		_box_col(Vector3(x + s * 1.75, y + 5.9, z), Vector3(0.12, 1.0, 3.6), 0.0, true, "wood")
	_box_col(Vector3(x, y + 5.9, z - 1.75), Vector3(3.6, 1.0, 0.12), 0.0, true, "wood")
	_box_col(Vector3(x + 1.2, y + 5.9, z + 1.75), Vector3(1.2, 1.0, 0.12), 0.0, true, "wood") # فتحة للدرج
	# درج خشب: منحدر اصطدام مخفي + درجات مرئية
	var run := 8.5
	var ang := atan2(5.4, run)
	var ramp_len := Vector2(run, 5.4).length()
	var rb := _box_col(Vector3(x - 0.6, y + 2.7 - 0.12, z + 1.8 + run / 2.0), Vector3(1.2, 0.2, ramp_len), 0.0, false)
	rb.rotation.x = ang
	var steps := 18
	for k in steps:
		var t := (k + 0.5) / steps
		_deco(_bm(Vector3(1.2, 0.08, run / steps + 0.05)), "wood", Vector3(x - 0.6, y + 5.4 * (1.0 - t), z + 1.8 + run * t))
	for sx in [-1.25, 0.05]:
		var rail := _deco(_bm(Vector3(0.08, 0.08, ramp_len)), "wood", Vector3(x + sx, y + 2.7 + 0.9, z + 1.8 + run / 2.0))
		rail.rotation.x = ang
	_deco(_bm(Vector3(4.0, 0.15, 4.0)), "metal", Vector3(x, y + 7.8, z))
	for dx in [-1.6, 1.6]:
		_deco(_bm(Vector3(0.1, 1.9, 0.1)), "wood", Vector3(x + dx, y + 6.9, z + 1.6))
		_deco(_bm(Vector3(0.1, 1.9, 0.1)), "wood", Vector3(x + dx, y + 6.9, z - 1.6))
	_add_cover(Vector3(x + 2.5, y, z + 2.5), Vector3(-1, 0, -1))


func _sandbags(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var ln: float = it[3]
	var rot := deg_to_rad(it[4])
	var dir := Vector3(1, 0, 0).rotated(Vector3.UP, rot)
	var nrm := Vector3(0, 0, 1).rotated(Vector3.UP, rot)
	var n := int(ln / 0.8)
	var bag := _kit("sandbag")
	var xf: Array = []
	for i in n:
		var p := Vector3(x, 0, z) + dir * (i - n / 2.0) * 0.8
		var gy := _gy(p.x, p.z)
		for row in 4:
			if row == 3 and i % 4 == 2:
				continue # فتحة رماية
			var off := dir * (0.4 if row % 2 else 0.0)
			var b3 := Basis(Vector3.UP, rot + randf_range(-0.08, 0.08))
			b3 = b3 * Basis(Vector3(1, 0, 0), randf_range(-0.04, 0.04))
			b3 = b3.scaled(Vector3(randf_range(0.95, 1.05), 1.0, randf_range(0.95, 1.05)))
			xf.append(Transform3D(b3, Vector3(p.x, gy + 0.13 + row * 0.25, p.z) + off + nrm * randf_range(-0.03, 0.03)))
		if i % 3 == 1:
			_add_cover(p + nrm * 1.0, -nrm)
			_add_cover(p - nrm * 1.0, nrm)
	if bag:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bag
		mm.instance_count = xf.size()
		for k in xf.size():
			mm.set_instance_transform(k, xf[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat("bag")
		add_child(mmi)
	# تقسيم تصادم أكياس الرمل ليتبع ميلان الأرض والجبال تماماً بدون فجوات!
	var col_segs := maxi(1, int(ceil(ln / 4.0)))
	var seg_len := (n * 0.8) / float(col_segs)
	for cs_i in col_segs:
		var t_off := ((float(cs_i) + 0.5) / float(col_segs) - 0.5) * (n * 0.8)
		var sp := Vector3(x, 0.0, z) + dir * t_off
		_box_col(Vector3(sp.x, _gy(sp.x, sp.z) + 0.52, sp.z), Vector3(seg_len + 0.12, 1.08, 0.62), rot, false)


func _road(it: Array) -> void:
	var a := Vector3(it[1], 0, it[2])
	var b := Vector3(it[3], 0, it[4])
	var dir := (b - a).normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := int(a.distance_to(b) / 4.0)
	for k in steps:
		var p0 := a + dir * (k * 4.0)
		var p1 := a + dir * ((k + 1) * 4.0)
		var q := []
		for pp in [p0 - side * 3.5, p0 + side * 3.5, p1 + side * 3.5, p1 - side * 3.5]:
			q.append(Vector3(pp.x, _gy(pp.x, pp.z) + 0.08, pp.z))
		for t in [0, 2, 1, 0, 3, 2]:
			st.set_normal(Vector3.UP)
			st.add_vertex(q[t])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat("asphalt")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _barrier(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var y := _gy(x, z)
	_box_col(Vector3(x - 4.2, y + 0.6, z), Vector3(0.45, 1.2, 0.45), 0.0, true, "concrete")
	_box_col(Vector3(x + 3.65, y + 0.6, z), Vector3(0.45, 1.2, 0.45), 0.0, true, "concrete")
	for k in 8:
		_deco(_bm(Vector3(0.95, 0.12, 0.12)), "red" if k % 2 == 0 else "white", Vector3(x - 3.6 + k * 0.95, y + 1.05, z))
	# تصادم كامل لعارضة الحاجز (يمنع المرور عبرها ويسمح بالقفز فوقها بـ Vault!)
	_box_col(Vector3(x - 0.28, y + 0.56, z), Vector3(7.6, 1.12, 0.24), 0.0, false)


func _crates(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var y := _gy(x, z)
	for c in [[0, 0, 0, 1.2], [1.25, 0, 0.2, 1.2], [0.6, 1.2, 0.1, 1.0], [-0.2, 0, 1.3, 1.0]]:
		var r := randf() * 0.4
		var p := Vector3(x + c[0], y + c[1] + c[3] / 2, z + c[2])
		_box_col(p, Vector3.ONE * c[3], r, false)
		_kit_put([["crate", "crate"]], p, r, self, c[3])
	# صناديق ذخيرة جنبهم + تصادم حقيقي لها
	for k in 2:
		var p := Vector3(x - 1.1, 0, z - 0.4 + k * 0.5)
		_kit_put([["ammo_olive", "olive"], ["ammo_dark", "dark"]], Vector3(p.x, _gy(p.x, p.z), p.z), randf_range(-0.2, 0.2))
	_kit_put([["ammo_olive", "olive"], ["ammo_dark", "dark"]], Vector3(x - 1.1, _gy(x - 1.1, z) + 0.33, z - 0.15), 0.3)
	_box_col(Vector3(x - 1.1, _gy(x - 1.1, z) + 0.34, z - 0.15), Vector3(0.75, 0.68, 1.15), 0.0, false)
	for v in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		_add_cover(Vector3(x, y, z) + v * 1.8, -v)


func _barrels(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	for k in 4:
		var p := Vector3(x + (k % 2) * 0.7, 0, z + (k / 2) * 0.7)
		var b := StaticBody3D.new()
		b.position = Vector3(p.x, _gy(p.x, p.z) + 0.45, p.z)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.32
		sh.height = 0.9
		cs.shape = sh
		b.add_child(cs)
		add_child(b)
		if k == 2:
			b.set_meta("explosive_barrel", true)
			_kit_put([["barrel", "red"]], Vector3.ZERO, randf() * TAU, b)
		else:
			_kit_put([["barrel", "olive"]], b.position, randf() * TAU)


func _truck(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var root := Node3D.new()
	root.position = Vector3(x, _gy(x, z), z)
	root.rotation.y = deg_to_rad(it[3])
	add_child(root)
	# اصطدام مخفي على شكل الشاحنة
	_box_col(Vector3(0, 1.72, 1.95), Vector3(2.35, 1.75, 1.3), 0.0, false, "olive", root) # قمرة
	_box_col(Vector3(0, 1.27, 3.05), Vector3(2.1, 0.85, 1.0), 0.0, false, "olive", root) # محرك
	_box_col(Vector3(0, 1.8, -1.15), Vector3(2.45, 1.8, 4.6), 0.0, false, "olive", root) # صندوق
	_box_col(Vector3(0, 0.45, 0.0), Vector3(2.4, 0.9, 7.0), 0.0, false, "olive", root) # تحت
	_kit_put([["truck_olive", "olive"], ["truck_dark", "dark"], ["truck_cloth", "cloth"], ["truck_metal", "metal"]], Vector3.ZERO, 0.0, root)
	var f := Vector3(0, 0, 1).rotated(Vector3.UP, root.rotation.y)
	var r := Vector3(1, 0, 0).rotated(Vector3.UP, root.rotation.y)
	_add_cover(root.position + r * 2.0, -r)
	_add_cover(root.position - r * 2.0, r)
	_add_cover(root.position - f * 4.4, f)


static var _rock_shape: Shape3D


## صخور: الاصطدام من شكل الصخرة نفسها (convex) عشان ما تدخل فيها ولا توقف في الهوا، ولا تنبت داخل المباني أو الطرق!
func _rocks(it: Array) -> void:
	var mesh := _prop("boulder")
	if mesh == null:
		return
	if _rock_shape == null:
		_rock_shape = mesh.create_convex_shape(true, true)
	for k in 5:
		var p := Vector3(it[1] + randf_range(-14, 14), 0, it[2] + randf_range(-14, 14))
		var ok := false
		for _try in 4:
			if not _spot_blocked(p.x, p.z, 2.2):
				ok = true
				break
			p = Vector3(it[1] + randf_range(-14, 14), 0, it[2] + randf_range(-14, 14))
		if not ok:
			continue
		var s := randf_range(0.5, 1.2)
		var b := StaticBody3D.new()
		b.position = Vector3(p.x, _gy(p.x, p.z) - 0.5, p.z)
		b.rotation.y = randf() * TAU
		b.scale = Vector3.ONE * s
		var cs := CollisionShape3D.new()
		cs.shape = _rock_shape
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat("rock")
		b.add_child(mi)
		add_child(b)
		var r := mesh.get_aabb().size.x * s * 0.5 + 1.0
		_add_cover(p + Vector3(0, 0, r), Vector3(0, 0, -1))
		_add_cover(p + Vector3(0, 0, -r), Vector3(0, 0, 1))


func _palms(it: Array) -> void:
	var trunk := _prop("palm_trunk")
	var leaves := _prop("palm_leaves")
	if trunk == null:
		return
	for k in 4:
		var p := Vector3(it[1] + randf_range(-10, 10), 0, it[2] + randf_range(-10, 10))
		var ok := false
		for _try in 4:
			if not _spot_blocked(p.x, p.z, 1.8):
				ok = true
				break
			p = Vector3(it[1] + randf_range(-10, 10), 0, it[2] + randf_range(-10, 10))
		if not ok:
			continue
		var y := _gy(p.x, p.z)
		var r := randf() * TAU
		var t := _deco(trunk, "wood", Vector3(p.x, y, p.z), r)
		var l := _deco(leaves, "green", Vector3(p.x, y, p.z), r)
		(l.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		_cyl_col(Vector3(p.x, y + 3.0, p.z), 0.58, 6.0)


func _wall(it: Array) -> void:
	var a := Vector3(it[1], 0, it[2])
	var b := Vector3(it[3], 0, it[4])
	var ln := a.distance_to(b)
	var c := (a + b) / 2.0
	var rot := atan2(b.x - a.x, b.z - a.z)
	var segs := int(ln / 6.0) + 1
	for k in segs: # قطع عشان تتبع الأرض
		var p := a.lerp(b, (k + 0.5) / segs)
		_box_col(Vector3(p.x, _gy(p.x, p.z) + 1.0, p.z), Vector3(0.5, 2.4, ln / segs + 0.05), rot, true, "mud")


func _fence(it: Array) -> void:
	var a := Vector3(it[1], 0, it[2])
	var b := Vector3(it[3], 0, it[4])
	var ln := a.distance_to(b)
	var rot := atan2(b.x - a.x, b.z - a.z)
	var n := maxi(1, int(ln / 4.0))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		_deco(_cyl(0.05, 2.4, 6), "metal", Vector3(p.x, _gy(p.x, p.z) + 1.2, p.z))
	for k in n:
		var p := a.lerp(b, (k + 0.5) / n)
		var gy := _gy(p.x, p.z)
		var mi := _deco(_bm(Vector3(0.02, 2.0, 4.0)), "wire", Vector3(p.x, gy + 1.1, p.z), rot)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# تقسيم تصادم السياج ليتبع ارتفاع الأرض والجبال قطعة قطعة بدون فجوات!
		_box_col(Vector3(p.x, gy + 1.2, p.z), Vector3(0.28, 2.4, ln / float(n) + 0.12), rot, false)


func _tent(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var root := Node3D.new()
	root.position = Vector3(x, _gy(x, z), z)
	root.rotation.y = deg_to_rad(it[3])
	add_child(root)
	var pm := PrismMesh.new()
	pm.size = Vector3(5.0, 2.8, 7.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat("cloth")
	mi.position = Vector3(0, 1.4, 0)
	root.add_child(mi)
	# تصادم كامل مطابق لقاعدة الخيمة (5.0م) ووسطها لمنع دخول الجندي في القماش الجانبي!
	_box_col(Vector3(0, 0.75, 0), Vector3(4.85, 1.5, 6.95), 0.0, false, "cloth", root)
	_box_col(Vector3(0, 1.85, 0), Vector3(3.4, 1.6, 6.95), 0.0, false, "cloth", root)
	_add_cover(root.position + Vector3(0, 0, 4.4).rotated(Vector3.UP, root.rotation.y), Vector3(0, 0, -1).rotated(Vector3.UP, root.rotation.y))


## مخزن ذخيرة (ينفجر في المهمة): كله تحت عقدة وحدة عشان نشيله ونحط ركام بداله
func _depot(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var y := _gy(x, z)
	var r := Node3D.new()
	r.position = Vector3(x, y, z)
	add_child(r)
	depots.append([r.position, r])
	_box_col(Vector3(0, 1.4, -2.5), Vector3(7, 2.8, 0.5), 0.0, true, "concrete", r)
	_box_col(Vector3(-3.5, 1.4, 0), Vector3(0.5, 2.8, 5), 0.0, true, "concrete", r)
	_box_col(Vector3(3.5, 1.4, 0), Vector3(0.5, 2.8, 5), 0.0, true, "concrete", r)
	_box_col(Vector3(0, 2.9, 0), Vector3(7.4, 0.3, 5.4), 0.0, true, "concrete", r)
	for k in 6:
		_box_col(Vector3(-2.2 + (k % 3) * 1.4, 0.4 + (k / 3) * 0.8, -1.4), Vector3(1.2, 0.75, 0.8), 0.0, true, "olive", r)
	_deco(_bm(Vector3(0.8, 0.8, 0.05)), "red", Vector3(0, 2.2, -2.2), 0.0, r)


## يشيل المخزن ويحط ركام محروق مكانه
func destroy_depot(near: Vector3) -> void:
	for d in depots:
		if (d[0] as Vector3).distance_to(near) < 8.0 and is_instance_valid(d[1]):
			(d[1] as Node3D).queue_free()
			var c: Vector3 = d[0]
			var burnt := StandardMaterial3D.new()
			burnt.albedo_color = Color(0.13, 0.12, 0.11)
			burnt.roughness = 1.0
			for k in 14:
				var sz := Vector3(randf_range(0.4, 1.6), randf_range(0.2, 0.7), randf_range(0.4, 1.4))
				var mi := _deco(_bm(sz), "concrete", c + Vector3(randf_range(-4, 4), sz.y * 0.4, randf_range(-3.5, 3)), randf() * TAU)
				mi.rotation.x = randf_range(-0.4, 0.4)
				mi.rotation.z = randf_range(-0.4, 0.4)
				if k % 2 == 0:
					mi.material_override = burnt
			# جدار واحد باقي نص طوله (يبين إنه كان مبنى)
			_box_col(c + Vector3(-3.5, 0.8, -0.5), Vector3(0.5, 1.6, 3.2), 0.0, true, "concrete").get_child(1).material_override = burnt
			# أثر حريق على الأرض
			var sc := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(17, 17)
			sc.mesh = pm
			var sm := StandardMaterial3D.new()
			sm.albedo_color = Color(0.04, 0.035, 0.03, 0.95)
			sm.albedo_texture = Mission.soft_tex()
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sc.material_override = sm
			sc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sc.position = Vector3(c.x, _gy(c.x, c.z) + 0.06, c.z)
			add_child(sc)


func _well(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var b := StaticBody3D.new()
	b.position = Vector3(x, _gy(x, z) + 0.5, z)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 1.3
	sh.height = 1.0
	cs.shape = sh
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = _cyl(1.3, 1.0, 16)
	mi.material_override = mat("mud")
	b.add_child(mi)
	add_child(b)


# ---------------- قطع البيئات الجديدة (الجبال، الميناء، السفينة، المدينة، القمة الثلجية) ----------------
## غابة أشجار صنوبر جبلية (تغطي الجبال والثلوج) مع تصادم كامل للجذع والأغصان المنخفضة لمنع دخول اللاعب أو الكاميرا داخلها!
func _pines(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var snow_top := kind == "snow"
	for k in 5:
		var px := x + randf_range(-11.0, 11.0)
		var pz := z + randf_range(-11.0, 11.0)
		var ok := false
		for _try in 4:
			if not _spot_blocked(px, pz, 2.4):
				ok = true
				break
			px = x + randf_range(-11.0, 11.0)
			pz = z + randf_range(-11.0, 11.0)
		if not ok:
			continue
		var py := _gy(px, pz)
		var sc := randf_range(0.85, 1.35)
		_deco(_cyl(0.24 * sc, 2.8 * sc, 7), "bark", Vector3(px, py + 1.4 * sc, pz))
		for tier in 3:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.05
			cm.bottom_radius = (2.0 - tier * 0.45) * sc
			cm.height = (2.5 - tier * 0.32) * sc
			cm.radial_segments = 7
			_deco(cm, "snow_cap" if (snow_top and tier == 2) else "pine", Vector3(px, py + (2.9 + tier * 1.45) * sc, pz))
		# تصادم أسطواني كامل يغطي الجذع ومحيط الأغصان السفلية (يمنع دخول الجندي أو الكاميرا داخل الشجرة!)
		_cyl_col(Vector3(px, py + 2.4 * sc, pz), 1.55 * sc, 4.8 * sc)


## برج اتصالات ورادار عسكري (قابل للتفجير بـ C4 في مرحلة ليل الجبل!)
func _antenna(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var y := _gy(x, z)
	var r := Node3D.new()
	r.position = Vector3(x, y, z)
	add_child(r)
	depots.append([r.position, r])
	_box_col(Vector3(0, 0.8, 0), Vector3(4.2, 1.6, 4.2), 0.0, true, "concrete", r)
	for sx in [-1.4, 1.4]:
		for sz in [-1.4, 1.4]:
			_box_col(Vector3(sx, 7.5, sz), Vector3(0.22, 13.5, 0.22), 0.0, true, "steel", r)
	for h_bar in [4.0, 7.5, 11.0, 14.0]:
		_deco(_bm(Vector3(3.0, 0.16, 3.0)), "steel", Vector3(0, h_bar, 0), 0.0, r)
	# صحن الرادار والمنارة الحمراء في القمة
	var dish := CylinderMesh.new()
	dish.top_radius = 2.0
	dish.bottom_radius = 0.35
	dish.height = 0.7
	var dm := _deco(dish, "white", Vector3(0, 12.2, 1.7), 0.0, r)
	dm.rotation.x = deg_to_rad(68.0)
	_deco(_cyl(0.08, 4.5, 8), "metal", Vector3(0, 16.2, 0), 0.0, r)
	_deco(_cyl(0.22, 0.22, 8), "red", Vector3(0, 18.5, 0), 0.0, r)
	_add_cover(Vector3(x + 3.2, y, z), Vector3(-1, 0, 0))
	_add_cover(Vector3(x - 3.2, y, z), Vector3(1, 0, 0))


## حاوية شحن معدنية (غطاء تكتيكي ممتاز في الميناء وعلى سطح السفينة)
func _container(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var rot := deg_to_rad(it[3])
	var col_key: String = it[4] if it.size() > 4 else ["cont_red", "cont_blue", "cont_yellow", "olive"][absi(int(x + z)) % 4]
	var y_off: float = float(it[5]) if it.size() > 5 else 0.0
	var y := _gy(x, z) + y_off
	_box_col(Vector3(x, y + 1.35, z), Vector3(2.5, 2.7, 6.2), rot, true, col_key)
	var f := Vector3(0, 0, 1).rotated(Vector3.UP, rot)
	var r := Vector3(1, 0, 0).rotated(Vector3.UP, rot)
	_add_cover(Vector3(x, y, z) + r * 2.1, -r)
	_add_cover(Vector3(x, y, z) - r * 2.1, r)
	_add_cover(Vector3(x, y, z) + f * 4.0, -f)
	_add_cover(Vector3(x, y, z) - f * 4.0, f)


## رافعة ميناء عملاقة (معلم بصري رائع لمرحلتَي الميناء والحصار)
func _crane(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var rot := deg_to_rad(it[3])
	var root := Node3D.new()
	root.position = Vector3(x, _gy(x, z), z)
	root.rotation.y = rot
	add_child(root)
	for sx in [-4.0, 4.0]:
		for sz in [-2.8, 2.8]:
			_box_col(Vector3(sx, 7.5, sz), Vector3(0.65, 15.0, 0.65), 0.0, true, "cont_yellow", root)
	_deco(_bm(Vector3(9.5, 1.2, 6.5)), "cont_yellow", Vector3(0, 15.0, 0), 0.0, root)
	_deco(_bm(Vector3(2.2, 1.4, 28.0)), "cont_yellow", Vector3(0, 16.0, -6.0), 0.0, root)
	_deco(_bm(Vector3(3.2, 2.6, 3.2)), "dark", Vector3(0, 13.4, -3.5), 0.0, root)


## طقس حيّ يتبع الكاميرا: مطر عاصف + برق ورعد (حرب البحر)، تساقط ثلج (القمة)، وشرر حرائق (المدينة المظلمة)!
func _setup_weather(time: String) -> void:
	if time == "storm":
		var cp := CPUParticles3D.new()
		cp.amount = 140 if not Game.lite else 70
		cp.lifetime = 0.85
		cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		cp.emission_box_extents = Vector3(26.0, 2.0, 26.0)
		cp.direction = Vector3(0.16, -1.0, 0.08).normalized()
		cp.spread = 3.0
		cp.initial_velocity_min = 24.0
		cp.initial_velocity_max = 30.0
		cp.gravity = Vector3(0, -8.0, 0)
		var bm := BoxMesh.new()
		bm.size = Vector3(0.025, 0.85, 0.025)
		cp.mesh = bm
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.albedo_color = Color(0.78, 0.86, 0.96, 0.42)
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cp.material_override = pm
		cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cp)
		_weather_node = cp
		# وميض البرق في العاصفة البحرية
		_lightning_light = DirectionalLight3D.new()
		_lightning_light.rotation_degrees = Vector3(-55, 45, 0)
		_lightning_light.light_color = Color(0.82, 0.90, 1.0)
		_lightning_light.light_energy = 0.0
		_lightning_light.shadow_enabled = false
		add_child(_lightning_light)
	elif kind == "snow":
		var cp := CPUParticles3D.new()
		cp.amount = 120 if not Game.lite else 60
		cp.lifetime = 4.2
		cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		cp.emission_box_extents = Vector3(28.0, 2.5, 28.0)
		cp.direction = Vector3(0.28, -1.0, 0.12).normalized()
		cp.spread = 18.0
		cp.initial_velocity_min = 2.6
		cp.initial_velocity_max = 4.4
		cp.gravity = Vector3(0.4, -0.4, 0.0)
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE * 0.14
		cp.mesh = qm
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		pm.albedo_color = Color(0.96, 0.98, 1.0, 0.82)
		pm.albedo_texture = Mission.soft_tex()
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cp.material_override = pm
		cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cp)
		_weather_node = cp
	elif kind == "city" and time == "night":
		var cp := CPUParticles3D.new()
		cp.amount = 75 if not Game.lite else 35
		cp.lifetime = 3.6
		cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		cp.emission_box_extents = Vector3(26.0, 4.0, 26.0)
		cp.direction = Vector3(0.35, 0.65, -0.2).normalized()
		cp.spread = 28.0
		cp.initial_velocity_min = 1.4
		cp.initial_velocity_max = 3.2
		cp.gravity = Vector3(0, 0.35, 0)
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE * 0.11
		cp.mesh = qm
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		pm.albedo_color = Color(1.0, 0.52, 0.14, 0.90)
		pm.albedo_texture = Mission.soft_tex()
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		cp.material_override = pm
		cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cp)
		_weather_node = cp


## مسطح بحري واسع بأمواج متحركة (للمراحل الساحلية والميناء والسفينة)
func _sea(it: Array) -> void:
	var z_center: float = float(it[1]) if it.size() > 1 else -180.0
	var pm := PlaneMesh.new()
	pm.size = Vector2(900.0, 420.0)
	var mi := _deco(pm, "sea", Vector3(0, -1.8, z_center))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sea_node = mi


## زورق دورية حربي مسلّح يجوب البحر العاصف (أجواء حرب البحر!)
func _boat(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var rot := deg_to_rad(it[3]) if it.size() > 3 else 0.0
	var root := Node3D.new()
	root.position = Vector3(x, -1.35, z)
	root.rotation.y = rot
	add_child(root)
	_deco(_bm(Vector3(4.2, 1.4, 14.0)), "hull", Vector3(0, 0.4, 0), 0.0, root)
	_deco(_bm(Vector3(3.0, 2.2, 4.6)), "steel", Vector3(0, 2.0, -1.2), 0.0, root)
	_deco(_bm(Vector3(2.6, 0.7, 0.4)), "dark", Vector3(0, 2.4, 1.1), 0.0, root)
	_deco(_cyl(0.08, 3.2, 6), "metal", Vector3(0, 4.4, -1.5), 0.0, root)
	_deco(_cyl(0.24, 0.24, 8), "red", Vector3(0, 6.0, -1.5), 0.0, root)
	_deco(_bm(Vector3(0.45, 0.45, 2.8)), "dark", Vector3(0, 1.45, 5.2), 0.0, root) # مدفع المقدمة


## سفينة شحن عملاقة قابلة للصعود والقتال فوق سطحها (الفصل الثالث — السفينة!)
func _ship(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var y := _gy(x, z)
	var root := Node3D.new()
	root.position = Vector3(x, y, z)
	add_child(root)
	# هيكل وسطح السفينة (طول 72م × عرض 20م، سطح المشي على ارتفاع +2.6م فوق الأرض/الرصيف)
	_box_col(Vector3(0, 1.3, 0), Vector3(20.0, 2.6, 72.0), 0.0, true, "hull", root)
	# حواجز جانبية حول السطح
	for sx in [-9.8, 9.8]:
		_box_col(Vector3(sx, 3.2, 0), Vector3(0.4, 1.2, 72.0), 0.0, true, "steel", root)
	_box_col(Vector3(0, 3.2, -35.8), Vector3(20.0, 1.2, 0.4), 0.0, true, "steel", root)
	_box_col(Vector3(5.5, 3.2, 35.8), Vector3(9.0, 1.2, 0.4), 0.0, true, "steel", root)
	_box_col(Vector3(-6.5, 3.2, 35.8), Vector3(7.0, 1.2, 0.4), 0.0, true, "steel", root)
	# جسر القيادة الخلفي متعدد الطوابق (في مقدمة الشمال -Z)
	_box_col(Vector3(0, 6.2, -29.0), Vector3(16.0, 7.2, 10.0), 0.0, true, "white", root)
	_deco(_bm(Vector3(14.0, 1.8, 1.0)), "dark", Vector3(0, 8.2, -23.7), 0.0, root) # زجاج القمرة
	_deco(_cyl(0.25, 7.0, 8), "metal", Vector3(0, 13.0, -29.0), 0.0, root)
	# سلم الصعود العريض من الرصيف لسطح السفينة (عند +Z = +36)
	var ramp_len := 10.0
	var ang := atan2(2.65, ramp_len)
	var r_body := _box_col(Vector3(-0.8, 1.25, 36.0 + ramp_len * 0.5), Vector3(4.2, 0.35, ramp_len + 0.6), 0.0, true, "steel", root)
	r_body.rotation.x = ang
	# حاويات شحن فوق سطح السفينة توفر ممرات قتال حماسية (CQB)!
	var deck_conts := [
		[-5.5, 22.0, 0.0, "cont_red"], [5.2, 18.0, 0.0, "cont_blue"],
		[-5.2, 6.0, 0.0, "cont_yellow"], [4.8, 4.0, 0.0, "olive"],
		[-4.8, -8.0, 0.0, "cont_blue"], [5.2, -10.0, 0.0, "cont_red"],
		[0.0, -18.0, 90.0, "cont_yellow"],
	]
	for c in deck_conts:
		var cp := Vector3(c[0], 3.95, c[1])
		_box_col(cp, Vector3(2.5, 2.7, 6.2), deg_to_rad(c[2]), true, c[3], root)
		_add_cover(Vector3(x + c[0] + 2.2, y + 2.6, z + c[1]), Vector3(-1, 0, 0))
		_add_cover(Vector3(x + c[0] - 2.2, y + 2.6, z + c[1]), Vector3(1, 0, 0))


## مبنى مدينة حديث متعدد الطوابق مع تفاصيل سطح ومكيفات وهوائيات ومنارة حمراء
func _bldg(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var w: float = it[3]
	var d: float = it[4]
	var h: float = it[5]
	var rot := deg_to_rad(it[6])
	var mat_key: String = it[7] if it.size() > 7 else ["facade1", "facade2", "facade_lit"][absi(int(x * 3 + z * 5)) % 3]
	var y := _gy(x, z)
	_box_col(Vector3(x, y + h * 0.5, z), Vector3(w, h, d), rot, true, mat_key)
	_deco(_bm(Vector3(w + 0.5, 0.55, d + 0.5)), "concrete", Vector3(x, y + h + 0.28, z), rot)
	# تفاصيل معمارية فوق السطح (غرفة مصعد + هوائي اتصالات + إشارة حمراء للطيران)
	_deco(_bm(Vector3(w * 0.34, 2.1, d * 0.34)), "concrete", Vector3(x, y + h + 1.4, z), rot)
	_deco(_cyl(0.08, 4.2, 6), "metal", Vector3(x + w * 0.22, y + h + 2.4, z), 0.0)
	if h >= 15.0:
		_deco(_cyl(0.22, 0.22, 8), "red", Vector3(x + w * 0.22, y + h + 4.6, z), 0.0)
	var f := Vector3(0, 0, 1).rotated(Vector3.UP, rot)
	var r := Vector3(1, 0, 0).rotated(Vector3.UP, rot)
	_add_cover(Vector3(x, y, z) + f * (d * 0.5 + 1.2), -f)
	_add_cover(Vector3(x, y, z) - f * (d * 0.5 + 1.2), f)
	_add_cover(Vector3(x, y, z) + r * (w * 0.5 + 1.2), -r)
	_add_cover(Vector3(x, y, z) - r * (w * 0.5 + 1.2), r)


## مقر عسكري / حصن خرساني مفتوح المدخل (للمراحل الجبلية والقيادة والقمة)
func _bunker(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var w: float = it[3]
	var d: float = it[4]
	var h: float = it[5]
	var rot := deg_to_rad(it[6])
	var root := Node3D.new()
	root.position = Vector3(x, _gy(x, z) - 0.15, z)
	root.rotation.y = rot
	add_child(root)
	var t := 0.55
	var door := 3.2
	_box_col(Vector3(0, h / 2, -d / 2), Vector3(w, h, t), 0.0, true, "concrete", root)
	_box_col(Vector3(-w / 2, h / 2, 0), Vector3(t, h, d), 0.0, true, "concrete", root)
	_box_col(Vector3(w / 2, h / 2, 0), Vector3(t, h, d), 0.0, true, "concrete", root)
	var side := maxf(1.0, (w - door) / 2.0)
	_box_col(Vector3(-w / 2 + side / 2, h / 2, d / 2), Vector3(side, h, t), 0.0, true, "concrete", root)
	_box_col(Vector3(w / 2 - side / 2, h / 2, d / 2), Vector3(side, h, t), 0.0, true, "concrete", root)
	_box_col(Vector3(0, h - 0.5, d / 2), Vector3(door, 1.0, t), 0.0, true, "concrete", root)
	_box_col(Vector3(0, h + 0.2, 0), Vector3(w + 0.8, 0.4, d + 0.8), 0.0, true, "steel", root)
	_deco(_bm(Vector3(w - 0.6, 0.06, d - 0.6)), "asphalt", Vector3(0, 0.2, 0), 0.0, root)
	var f := Vector3(0, 0, 1).rotated(Vector3.UP, rot)
	_add_cover(root.position + f * (d / 2 + 1.5) + Vector3(2.2, 0, 0).rotated(Vector3.UP, rot), -f)
	_add_cover(root.position + f * (d / 2 + 1.5) - Vector3(2.2, 0, 0).rotated(Vector3.UP, rot), -f)


## حريق مشتعل في الشارع (إضاءة برتقالية دافئة ودخان حيّ للمدينة المظلمة وساحات القتال!)
func _fire(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var y := _gy(x, z)
	_box_col(Vector3(x, y + 0.45, z), Vector3(2.2, 0.9, 1.4), randf() * TAU, true, "dark")
	var core := _deco(_cyl(0.55, 0.9, 8), "fire_glow", Vector3(x, y + 0.85, z))
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not Game.lite and (not Game.mobile or _fire_lights < 2):
		_fire_lights += 1
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.52, 0.16)
		light.omni_range = 24.0
		light.light_energy = 4.2
		light.shadow_enabled = false
		light.position = Vector3(x, y + 2.2, z)
		add_child(light)
	# عمود نار ودخان خفيف
	var cp := CPUParticles3D.new()
	cp.amount = 14 if not Game.lite else 8
	cp.lifetime = 1.6
	cp.direction = Vector3.UP
	cp.spread = 22.0
	cp.initial_velocity_min = 1.2
	cp.initial_velocity_max = 2.8
	cp.gravity = Vector3(0, 0.8, 0)
	cp.scale_amount_min = 0.6
	cp.scale_amount_max = 1.4
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * 0.7
	cp.mesh = qm
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_color = Color(1.0, 0.45, 0.1, 0.7)
	pm.albedo_texture = Mission.soft_tex()
	cp.material_override = pm
	cp.position = Vector3(x, y + 0.9, z)
	add_child(cp)


## مهبط هليكوبتر إخلاء (للمرحلة السادسة الخيانة)
func _heli(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var y := _gy(x, z)
	_deco(_cyl(6.5, 0.12, 24), "asphalt", Vector3(x, y + 0.06, z))
	_deco(_bm(Vector3(0.5, 0.15, 4.4)), "white", Vector3(x - 1.5, y + 0.09, z))
	_deco(_bm(Vector3(0.5, 0.15, 4.4)), "white", Vector3(x + 1.5, y + 0.09, z))
	_deco(_bm(Vector3(3.2, 0.15, 0.5)), "white", Vector3(x, y + 0.09, z))


## جهاز «مشروع سراب» الكهرومغناطيسي في القمة الثلجية (المهمة 12 — مع حلقات طاقة متوهجة!)
func _sarab(it: Array) -> void:
	var x: float = it[1]
	var z: float = it[2]
	var y := _gy(x, z)
	var root := Node3D.new()
	root.position = Vector3(x, y, z)
	add_child(root)
	sarab_node = root
	_box_col(Vector3(0, 0.5, 0), Vector3(7.0, 1.0, 7.0), 0.0, true, "steel", root)
	_box_col(Vector3(0, 4.2, 0), Vector3(1.6, 6.8, 1.6), 0.0, true, "dark", root)
	for k in 4:
		var ang := k * PI * 0.5 + PI * 0.25
		var px := cos(ang) * 2.8
		var pz := sin(ang) * 2.8
		_box_col(Vector3(px, 3.2, pz), Vector3(0.55, 5.4, 0.55), ang, true, "steel", root)
	var rings := Node3D.new()
	rings.name = "Rings"
	rings.position = Vector3(0, 5.0, 0)
	root.add_child(rings)
	for r_rad in [1.9, 2.5, 3.1]:
		var tm := TorusMesh.new()
		tm.inner_radius = r_rad - 0.12
		tm.outer_radius = r_rad
		tm.rings = 28
		tm.ring_segments = 8
		var rm := _deco(tm, "sarab_glow", Vector3.ZERO, 0.0, rings)
		rm.rotation = Vector3(randf() * PI, randf() * PI, 0.0)
	var core_light := OmniLight3D.new()
	core_light.name = "CoreLight"
	core_light.light_color = Color(0.25, 0.85, 1.0)
	core_light.omni_range = 32.0
	core_light.light_energy = 6.0
	core_light.position = Vector3(0, 5.2, 0)
	root.add_child(core_light)


func _process(dt: float) -> void:
	_wave_t += dt
	if sarab_node and is_instance_valid(sarab_node):
		var rings := sarab_node.get_node_or_null("Rings") as Node3D
		if rings and rings.visible:
			rings.rotation.y += dt * 1.8
			for k in rings.get_child_count():
				var c := rings.get_child(k) as Node3D
				c.rotation.x += dt * (1.2 + k * 0.6)
	# حركة أمواج البحر العاصف + تموّج السطح بالـ Normal Map
	if _sea_node and is_instance_valid(_sea_node):
		_sea_node.position.y = -1.75 + sin(_wave_t * 1.6) * 0.28
		var sea_m := _sea_node.material_override as StandardMaterial3D
		if sea_m:
			sea_m.uv1_offset = Vector3(_wave_t * 0.045, 0.0, _wave_t * 0.032)
	# الطقس (المطر / الثلج / الشرر) يلاحق الكاميرا بسلاسة حول اللاعب دائماً
	if _weather_node and is_instance_valid(_weather_node):
		var cam := get_viewport().get_camera_3d()
		if cam:
			var cp := cam.global_position
			_weather_node.global_position = Vector3(cp.x, cp.y + (12.0 if _time_name == "storm" or kind == "snow" else 2.0), cp.z)
	# برق ورعد عشوائي في مهام العاصفة والبحر!
	if _lightning_light and is_instance_valid(_lightning_light):
		_lightning_t -= dt
		if _lightning_t <= 0.0:
			_lightning_t = randf_range(6.5, 13.5)
			_lightning_light.light_energy = 3.2
			var tw := create_tween()
			tw.tween_property(_lightning_light, "light_energy", 0.0, 0.14)
			tw.tween_property(_lightning_light, "light_energy", 2.2, 0.08)
			tw.tween_property(_lightning_light, "light_energy", 0.0, 0.35)
			Sfx.play(self, Sfx.thud(), null, -10.0, 0.32)


func disable_sarab() -> void:
	if sarab_node and is_instance_valid(sarab_node):
		var rings := sarab_node.get_node_or_null("Rings") as Node3D
		if rings:
			rings.visible = false
		var cl := sarab_node.get_node_or_null("CoreLight") as OmniLight3D
		if cl:
			cl.light_energy = 0.0


## تفاصيل الأرض الواقعية (أعشاب وشجيرات صحراوية/جبلية + حصى وركام) في 2 Draw Calls فقط عبر MultiMesh!
func _scatter_ground_detail() -> void:
	var in_flat := func(px: float, pz: float, pad: float) -> bool:
		for f in flats:
			if Vector2(px - float(f[0]), pz - float(f[1])).length() < float(f[2]) + pad:
				return true
		if absf(px) < 4.5 and kind in ["desert", "city", "port"]:
			return true
		if kind == "port" and pz < -72.0:
			return true
		return false
	# 1) شجيرات وأعشاب طبيعية متقاطعة ثلاثية الشفرات (تزيل فراغ الأرض وتعطي عمق واقعي جداً!)
	if kind in ["desert", "canyon", "mountain", "snow"]:
		var tuft_n := 85 if Game.lite else (170 if Game.mobile else 360)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var base_c := Color(0.24, 0.22, 0.14) if kind in ["desert", "canyon"] else (Color(0.16, 0.26, 0.14) if kind == "mountain" else Color(0.32, 0.36, 0.38))
		var tip_c := Color(0.56, 0.50, 0.30) if kind in ["desert", "canyon"] else (Color(0.36, 0.52, 0.26) if kind == "mountain" else Color(0.76, 0.80, 0.84))
		for b_i in 5:
			var ang := float(b_i) * PI / 5.0 + float(b_i) * 0.23
			var dx := cos(ang)
			var dz := sin(ang)
			var bw := 0.24 if b_i % 2 == 0 else 0.19
			var bh := 0.56 if b_i % 2 == 0 else 0.42
			var lean := 0.14 if b_i % 2 == 0 else -0.11
			var nrm := Vector3(-dz, 0.45, dx).normalized()
			var p0 := Vector3(-dx * bw, 0.0, -dz * bw)
			var p1 := Vector3(dx * bw, 0.0, dz * bw)
			var p2 := Vector3(dx * lean, bh, dz * lean)
			st.set_normal(nrm); st.set_color(base_c); st.add_vertex(p0)
			st.set_normal(nrm); st.set_color(base_c); st.add_vertex(p1)
			st.set_normal(Vector3.UP); st.set_color(tip_c); st.add_vertex(p2)
		var tuft_mesh := st.commit()
		var tm := StandardMaterial3D.new()
		tm.vertex_color_use_as_albedo = true
		tm.roughness = 0.92
		tm.cull_mode = BaseMaterial3D.CULL_DISABLED
		var xf_t: Array[Transform3D] = []
		for _k in tuft_n:
			var px := randf_range(-115.0, 115.0)
			var pz := randf_range(-115.0, 115.0)
			if in_flat.call(px, pz, 0.5):
				continue
			var py := _gy(px, pz)
			var sc := randf_range(0.75, 1.65) * (1.2 if kind == "mountain" else 0.95)
			var b3 := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(sc, sc * randf_range(0.75, 1.3), sc))
			xf_t.append(Transform3D(b3, Vector3(px, py - 0.04, pz)))
		if not xf_t.is_empty():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = tuft_mesh
			mm.instance_count = xf_t.size()
			for k in xf_t.size():
				mm.set_instance_transform(k, xf_t[k])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = tm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
	# 2) حصى وصخور صغيرة وركام خرساني منتشر طبيعياً على الأرض
	var rock_n := 65 if Game.lite else (120 if Game.mobile else 250)
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.32
	sm.radial_segments = 6
	sm.rings = 3
	var xf_r: Array[Transform3D] = []
	for _k in rock_n:
		var px := randf_range(-115.0, 115.0)
		var pz := randf_range(-115.0, 115.0)
		if in_flat.call(px, pz, -1.5):
			continue
		var py := _gy(px, pz)
		var sx := randf_range(0.55, 1.95)
		var sy := randf_range(0.38, 1.15)
		var sz := randf_range(0.55, 1.95)
		var b3 := Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, randf_range(-0.35, 0.35))
		b3 = b3.scaled(Vector3(sx, sy, sz))
		xf_r.append(Transform3D(b3, Vector3(px, py + sy * 0.04, pz)))
	if not xf_r.is_empty():
		var mm2 := MultiMesh.new()
		mm2.transform_format = MultiMesh.TRANSFORM_3D
		mm2.mesh = sm
		mm2.instance_count = xf_r.size()
		for k in xf_r.size():
			mm2.set_instance_transform(k, xf_r[k])
		var mmi2 := MultiMeshInstance3D.new()
		mmi2.multimesh = mm2
		mmi2.material_override = mat("concrete" if kind in ["city", "port"] else "rock")
		mmi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi2)


## أعمدة إنارة شوارع وميناء مع وهج دافئ تزيد واقعية المدن والموانئ (وإضاءة ليلية في الظلام!)
func _streetlamps() -> void:
	if not (kind in ["city", "port"]):
		return
	var night_like := _time_name in ["night", "storm", "dusk"]
	var light_count := 0
	for z_i in range(-58, 62, 28):
		for side_x in [-9.5, 9.5]:
			var px := float(side_x)
			var pz := float(z_i)
			if kind == "port" and pz < -65.0:
				continue
			if _spot_blocked(px, pz, 0.8):
				continue
			var py := _gy(px, pz)
			_deco(_cyl(0.09, 6.2, 7), "metal", Vector3(px, py + 3.1, pz))
			_cyl_col(Vector3(px, py + 3.1, pz), 0.22, 6.2)
			var arm_x := -0.75 if side_x > 0 else 0.75
			_deco(_bm(Vector3(1.6, 0.12, 0.14)), "metal", Vector3(px + arm_x, py + 6.15, pz))
			var bulb := _deco(_bm(Vector3(0.45, 0.14, 0.28)), "lamp_glow" if night_like else "white", Vector3(px + arm_x * 1.75, py + 6.02, pz))
			bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if night_like and not Game.lite and not Game.mobile and light_count < 4 and absf(pz) < 42.0 and side_x > 0:
				var ol := OmniLight3D.new()
				ol.light_color = Color(1.0, 0.84, 0.56)
				ol.omni_range = 20.0
				ol.light_energy = 2.6
				ol.shadow_enabled = false
				ol.position = Vector3(px + arm_x * 1.75, py + 5.6, pz)
				add_child(ol)
				light_count += 1


static var _props_scene: Node
static var _kit_scene: Node


## قطع kit.glb (من models/blender/kit.py)
func _kit(n: String) -> Mesh:
	if _kit_scene == null and ResourceLoader.exists("res://models/glb/kit.glb"):
		_kit_scene = (load("res://models/glb/kit.glb") as PackedScene).instantiate()
	if _kit_scene == null:
		return null
	var mi := _kit_scene.find_child(n, true, false) as MeshInstance3D
	return mi.mesh if mi else null


## يحط قطعة من الـ kit: parts = [[اسم، خامة], ...]
func _kit_put(parts: Array, pos: Vector3, rot := 0.0, parent: Node3D = self, sc := 1.0) -> void:
	for pr in parts:
		var me := _kit(pr[0])
		if me == null:
			continue
		var mi := _deco(me, pr[1], pos, rot, parent)
		if sc != 1.0:
			mi.scale = Vector3.ONE * sc


func _prop(n: String) -> Mesh:
	if _props_scene == null and ResourceLoader.exists("res://models/glb/props.glb"):
		_props_scene = (load("res://models/glb/props.glb") as PackedScene).instantiate()
	if _props_scene == null:
		return null
	var mi := _props_scene.find_child(n, true, false) as MeshInstance3D
	return mi.mesh if mi else null


# ---------------- الملاحة ----------------
func _bake_nav() -> void:
	nav = NavigationRegion3D.new()
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.6
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.5
	nm.agent_max_slope = 40.0
	nm.cell_size = 0.3
	nm.cell_height = 0.25
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.filter_baking_aabb = AABB(Vector3(-130, -10, -140), Vector3(260, 60, 260))
	add_child(nav)
	NavigationServer3D.map_set_cell_size(get_world_3d().navigation_map, 0.3)
	NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, 0.25)
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, self)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	nav.navigation_mesh = nm
