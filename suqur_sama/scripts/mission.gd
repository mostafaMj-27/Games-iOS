extends Node3D
## المهمة: الطيران والإطلاق والأعداء والأهداف. كل الكيانات تتحرك من هنا (بدون محرك فيزياء).

signal ended(won: bool)

const ARENA := 1500.0 # أبعد مسافة من وسط المهمة
const MIN_ALT := 14.0
const MAX_ALT := 900.0
const ENGINE_OUT_ALT := 620.0 # فوق هذا الهواء خفيف والمحرك يطفي
const ENGINE_ON_ALT := 470.0 # تحت هذا يرجع يشتغل
const THIN_AIR_ALT := 540.0 # تحذير قبل ما يطفي

var mission: Dictionary
var st: Dictionary # أرقام طيارة اللاعب
var rng := RandomNumberGenerator.new()

var player: Node3D
var visual: Node3D # شكل الطيارة (يميل لحاله بدون ما يغير الاتجاه)
var cam: Camera3D
var hud: Node

var yaw := 0.0
var pitch := 0.0
var roll := 0.0
var hp := 100.0
var missiles_left := 2
const FLARES := 3 # كم مرة يقدر يرمي شعلات في المهمة
const BULLET_SPEED := 900.0 # سرعة طلقة الرشاش (م/ث) فوق سرعة الطيارة
const ENEMY_BULLET_SPEED := 620.0
const GRAVITY := 9.8
var flares_left := FLARES
var flare_cd := 0.0
var flares: Array = [] # {node, vel, life, delay, side, kick}
var gun_cd := 0.0
var evade_t := 0.0
var evade_cd := 0.0
var lock = null # الهدف المقفول عليه للصاروخ
var lock_t := 0.0
var aim = null # هدف المدفع الحالي
var stick := Vector2.ZERO # من عصا التحكم في الشاشة
var firing := false # زر الرشاش مضغوط
var _muzzle: OmniLight3D
var _muzzle_t := 0.0
var alive := true
var done := false
var revived := false
var time := 0.0
var crash_cd := 0.0
var out_of_bounds := false
var incoming := 0 # كم صاروخ معادي يلاحقه
var threat := 0.0 # قرب أقرب صاروخ معادي: 0 بعيد، 1 لاصق فيك

var targets: Array = [] # {node, head, kind, hp, max, r, cd}
var fighters: Array = [] # {node, hp, r, cd, burst, speed, turn, breakoff}
var bullets: Array = [] # {node, vel, life, mine, dmg}
var rockets: Array = [] # {node, target, speed, turn, life, mine, dmg}
var hills # الأرض (Terrain)
var world_root: Node3D
var _bench_t := -1.0 # قياس مؤقت للأداء على الجوال
var _bench_acc := []
var killed := {"radar": 0, "sam": 0, "boss": 0, "fighter": 0, "truck": 0, "bomber": 0, "ship": 0, "hangar": 0, "parked": 0}
var base_at := Vector3(-80, 0, -380) # مكان المطار (مدرج من الغرب للشرق)
const RUNWAY := 520.0
var convoy_goal := Vector3.ZERO # قاعدتهم: لو وصلت لها شاحنة تخسر
var city := Vector3(0, 0, 1150) # مدينتنا: لو وصلت لها قاذفة تخسر
var objective_failed := false
var crashed := false # آخر خسارة كانت اصطدام بالأرض
var engine_on := true
var speed := 0.0 # السرعة الحالية (تتغير مع الصعود والنزول وانطفاء المحرك)
var cockpit_view := false # منظور الطيار من داخل القمرة
var _cockpit: Cockpit
var _alt_warn_t := 0.0

var _bullet_mesh: BoxMesh
var _my_bullet_mat: Material
var _enemy_bullet_mat: Material
var _rocket_mesh: Mesh
var _msl_meshes := {} # أجزاء الصاروخ (تنبني مرة وحدة)
var _flare_mesh: Mesh
var _flare_mat: Material
var _flare_halo: QuadMesh
var _gun_snd: AudioStreamPlayer # صوت رشاشنا (مشغّل واحد بأكثر من صوت متداخل)


func setup(index: int) -> void:
	mission = Data.mission(index)
	st = Game.stats()
	rng.seed = 1000 + index


func _ready() -> void:
	hp = st.hp
	missiles_left = st.missiles
	_bullet_mesh = Models.box(0.32, 0.32, 13.0) # طلقة تتبّع: خط رفيع مضيء (أثر الحركة)
	_my_bullet_mat = Models.glow(Color(1.0, 0.78, 0.35), 9.0)
	_enemy_bullet_mat = Models.glow(Color(1.0, 0.3, 0.2), 7.0)
	_rocket_mesh = Models.cyl(0.32, 0.32, 4.2, 10)
	_msl_meshes = {
		"body": Models.cyl(0.19, 0.19, 3.3, 12),
		"nose": Models.cyl(0.0, 0.19, 0.7, 12),
		"fin": Models.box(0.03, 0.62, 0.5),
		"canard": Models.box(0.025, 0.42, 0.22),
		"nozzle": Models.cyl(0.15, 0.12, 0.22, 10),
	}
	_flare_mesh = Models.ball(0.8, 8)
	_flare_mat = Models.glow(Color(1.0, 0.92, 0.7), 9.0)
	_flare_halo = QuadMesh.new()
	_flare_halo.size = Vector2(7, 7)
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	hm.no_depth_test = false
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.9, 0.6, 1))
	g.add_point(0.25, Color(1, 0.55, 0.15, 0.7))
	g.set_color(g.get_point_count() - 1, Color(1, 0.35, 0.05, 0))
	gt.gradient = g
	hm.albedo_texture = gt
	hm.albedo_color = Color(1, 1, 1, 1)
	_flare_halo.material = hm
	flares_left = FLARES
	_gun_snd = AudioStreamPlayer.new()
	_gun_snd.stream = Sfx.gun()
	_gun_snd.max_polyphony = 6
	_gun_snd.volume_db = -7.0
	add_child(_gun_snd)
	# نجهز الأصوات من البداية عشان ما يعلق أول ما تنطلق
	Sfx.launch(); Sfx.boom(); Sfx.hiss(); Sfx.flare(); Sfx.hit()

	var d: float = mission.difficulty
	# أماكن الأهداف الأرضية حول وسط المهمة
	var spots: Array = []
	var ground_count: int = mission.radars + mission.sams + (1 if mission.boss else 0)
	for i in ground_count:
		var p := Vector3.ZERO
		for t in 30:
			var ang := rng.randf() * TAU
			var dist := rng.randf_range(120, 620)
			p = Vector3(cos(ang) * dist, 0, sin(ang) * dist - 150)
			var ok := true
			for q in spots:
				if p.distance_to(q) < 110:
					ok = false
			if ok:
				break
		spots.append(p)
	if mission.boss:
		spots[0] = Vector3(0, 0, -250)

	var road_a := Vector3(-700, 0, -720)
	var road_b := Vector3(650, 0, -260)
	var avoid: Array = spots + [Vector3(0, 0, 900)]
	if mission.trucks > 0:
		for i in 25:
			avoid.append(road_a.lerp(road_b, i / 24.0))
	if mission.bombers > 0:
		avoid.append(city)
	if mission.hangars + mission.parked > 0:
		for i in 9: # نسوي الأرض تحت المدرج والملاجئ
			avoid.append(base_at + Vector3(-RUNWAY / 2.0 + i * RUNWAY / 8.0, 0, 0))
			avoid.append(base_at + Vector3(-RUNWAY / 2.0 + i * RUNWAY / 8.0, 0, -70))
	var built := World.build(Data.ZONES[mission.zone], avoid, rng)
	add_child(built[0])
	world_root = built[0]
	hills = built[1]

	var idx := 0
	if mission.boss:
		_add_target("boss", Models.fortress(), spots[idx], 420.0 + 260.0 * d, 24.0)
		idx += 1
	for i in mission.radars:
		_add_target("radar", Models.radar(), spots[idx], 70.0 + 40.0 * d, 6.5)
		idx += 1
	for i in mission.sams:
		_add_target("sam", Models.sam(), spots[idx], 50.0 + 30.0 * d, 6.0)
		idx += 1
	for i in mission.fighters:
		_add_fighter(d)
	if mission.trucks > 0:
		_build_convoy(road_a, road_b, d)
	for i in mission.bombers:
		_add_bomber(i, d)
	if mission.bombers > 0:
		_build_city()
	if mission.hangars + mission.parked > 0:
		_build_airbase(d)
	for i in mission.ships:
		_add_ship(i, d)

	# طيارة اللاعب
	var p := Game.current_plane()
	player = Node3D.new()
	add_child(player)
	visual = Models.plane(p.shape, p.body, p.accent)
	player.add_child(visual)
	player.position = Vector3(0, maxf(130.0, World.height_at(hills, Vector3(0, 0, 900)) + 110.0), 1000)
	if Data.ZONES[mission.zone].kind == "city": # إضاءة خفيفة على الطيارة بالليل
		var nl := OmniLight3D.new()
		nl.light_color = Color(0.7, 0.8, 1.0)
		nl.light_energy = 1.2
		nl.omni_range = 16.0
		nl.position = Vector3(0, 6, 4)
		player.add_child(nl)
	_muzzle = OmniLight3D.new()
	_muzzle.light_color = Color(1.0, 0.75, 0.3)
	_muzzle.omni_range = 18.0
	_muzzle.light_energy = 0.0
	_muzzle.position = Vector3(0, 0, -6)
	player.add_child(_muzzle)
	cam = Camera3D.new()
	cam.fov = 72
	cam.far = 2800 if Game.lite else 4000
	add_child(cam)
	cam.position = player.position + Vector3(0, 8, 26)
	cam.current = true


func _add_target(kind: String, parts: Array, pos: Vector3, life: float, radius: float) -> void:
	var node: Node3D = parts[0]
	add_child(node)
	node.position = Vector3(pos.x, World.height_at(hills, pos), pos.z)
	node.rotation.y = rng.randf() * TAU
	targets.append({"node": node, "head": parts[1], "kind": kind, "hp": life, "max": life, "r": radius,
		"cd": rng.randf_range(2.0, 5.0)})


func _add_fighter(d: float) -> void:
	var shape: String = ["single", "twin"][rng.randi() % 2]
	var node := Models.plane(shape, Color(0.62, 0.6, 0.52), Color(0.8, 0.15, 0.1), true)
	add_child(node)
	var ang := rng.randf() * TAU
	node.position = Vector3(cos(ang) * 450, rng.randf_range(110, 230), sin(ang) * 450 - 200)
	node.look_at(Vector3(0, 150, 600), Vector3.UP)
	fighters.append({"node": node, "hp": 35.0 + 25.0 * d, "max": 35.0 + 25.0 * d, "r": 7.0, "cd": 2.0,
		"burst": 0, "speed": 62.0 + 22.0 * d, "turn": 0.75 + 0.45 * d, "breakoff": 0.0,
		"aim": 0.06 - 0.035 * d})


func _build_convoy(a: Vector3, b: Vector3, d: float) -> void:
	convoy_goal = b
	var dir := (b - a).normalized()
	# طريق إسفلت يمشي على الأرض (شريط مقسوم كل 8 متر)
	var side := Vector3(-dir.z, 0, dir.x)
	var st_ := SurfaceTool.new()
	st_.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ln := a.distance_to(b) + 40.0
	var steps := int(ln / 8.0)
	var start := a - dir * 20.0
	for k in steps:
		var p0 := start + dir * (k * 8.0)
		var p1 := start + dir * ((k + 1) * 8.0)
		var q := []
		for pp in [p0 - side * 5.0, p0 + side * 5.0, p1 + side * 5.0, p1 - side * 5.0]:
			q.append(Vector3(pp.x, World.height_at(hills, pp) + 0.35, pp.z))
		var uv0 := k * 8.0 / 10.0
		var uvs := [Vector2(0, uv0), Vector2(1, uv0), Vector2(1, uv0 + 0.8), Vector2(0, uv0 + 0.8)]
		for t in [0, 2, 1, 0, 3, 2]:
			st_.set_uv(uvs[t])
			st_.set_normal(Vector3.UP)
			st_.add_vertex(q[t])
	var road := MeshInstance3D.new()
	road.mesh = st_.commit()
	var rm := StandardMaterial3D.new()
	rm.albedo_texture = load("res://assets/ground/aerial_asphalt_01_diff.jpg")
	rm.normal_enabled = true
	rm.normal_texture = load("res://assets/ground/aerial_asphalt_01_nor.jpg")
	rm.albedo_color = Color(0.75, 0.72, 0.68)
	rm.roughness = 0.9
	road.material_override = rm
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(road)
	# قاعدتهم آخر الطريق: منارة حمراء
	var beacon := MeshInstance3D.new()
	beacon.mesh = Models.cyl(1.2, 1.2, 60.0, 8)
	beacon.material_override = Models.glow(Color(1.0, 0.2, 0.15), 2.0)
	add_child(beacon)
	beacon.position = b + Vector3.UP * 30.0
	var base := Models.fortress()
	add_child(base[0])
	base[0].position = b + dir * 40.0
	base[0].scale = Vector3.ONE * 0.6
	var speed := 13.0 + 7.0 * d
	for i in mission.trucks:
		var parts := Models.truck()
		var node: Node3D = parts[0]
		add_child(node)
		node.position = a - dir * (i * 24.0)
		node.look_at(node.position + dir, Vector3.UP)
		targets.append({"node": node, "head": null, "kind": "truck", "hp": 30.0 + 20.0 * d, "max": 30.0 + 20.0 * d,
			"r": 5.0, "cd": 0.0, "speed": speed, "start": node.position})


func _add_bomber(i: int, d: float) -> void:
	var big := Jet.has_model("bomber")
	var node := Models.plane("bomber" if big else "attack", Color(0.5, 0.5, 0.48), Color(0.8, 0.15, 0.1), true)
	node.scale = Vector3.ONE * (1.0 if big else 1.8) # القاذفة الحقيقية طولها 30 متر
	add_child(node)
	node.position = Vector3((i - (mission.bombers - 1) / 2.0) * 70.0, 170.0 + i * 12.0, -1350.0 - i * 40.0)
	node.look_at(city + Vector3.UP * 170.0, Vector3.UP)
	var life := 90.0 + 60.0 * d
	fighters.append({"node": node, "kind": "bomber", "hp": life, "max": life, "r": 14.0 if big else 12.0, "cd": 99.0, "burst": 0,
		"speed": 38.0 + 14.0 * d, "turn": 0.2, "breakoff": 0.0, "aim": 0.0, "start": node.position})


## مطار العدو: مدرج + ملاجئ خرسانية + طيارات واقفة
func _build_airbase(d: float) -> void:
	var y := World.height_at(hills, base_at) + 0.3
	var strip := func(center: Vector3, len_: float, wid: float, col: Color) -> void:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(len_, wid)
		mi.mesh = pm
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/ground/aerial_asphalt_01_diff.jpg")
		m.normal_enabled = true
		m.normal_texture = load("res://assets/ground/aerial_asphalt_01_nor.jpg")
		m.uv1_scale = Vector3(len_ / 12.0, wid / 12.0, 1)
		m.albedo_color = col
		m.roughness = 0.92
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.position = center
	strip.call(Vector3(base_at.x, y, base_at.z), RUNWAY, 34.0, Color(0.62, 0.6, 0.58))
	strip.call(Vector3(base_at.x, y - 0.05, base_at.z - 40.0), RUNWAY * 0.8, 46.0, Color(0.72, 0.7, 0.66)) # ساحة الوقوف
	# خطوط المدرج البيضاء
	var white := Models.glow(Color(0.95, 0.95, 0.9), 0.0)
	white.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	for k in 14:
		var mark := MeshInstance3D.new()
		mark.mesh = Models.box(18.0, 0.05, 1.4)
		mark.material_override = white
		add_child(mark)
		mark.position = Vector3(base_at.x - RUNWAY / 2.0 + 30.0 + k * (RUNWAY - 60.0) / 13.0, y + 0.08, base_at.z)
	# الملاجئ: بابها (+Y في بلندر = -Z في جودو) يطالع المدرج
	for i in mission.hangars:
		var x: float = base_at.x + (i - (mission.hangars - 1) / 2.0) * 95.0
		var parts := Models.hangar()
		var node: Node3D = parts[0]
		add_child(node)
		node.position = Vector3(x, y - 0.3, base_at.z - 85.0)
		node.rotation.y = PI # الباب لجهة المدرج (+Z)
		var life := 140.0 + 80.0 * d
		targets.append({"node": node, "head": null, "kind": "hangar", "hp": life, "max": life, "r": 16.0, "cd": 99.0})
	# طيارات واقفة على الساحة
	for i in mission.parked:
		var shape: String = ["single", "twin"][i % 2]
		var node := Models.plane(shape, Color(0.62, 0.6, 0.52), Color(0.8, 0.15, 0.1), true)
		add_child(node)
		var x: float = base_at.x + (i - (mission.parked - 1) / 2.0) * 38.0 + 20.0
		node.position = Vector3(x, y + 1.6, base_at.z - 42.0)
		node.rotation.y = PI * 0.85
		var life := 26.0 + 14.0 * d
		targets.append({"node": node, "head": null, "kind": "parked", "hp": life, "max": life, "r": 7.0, "cd": 99.0})


## سفينة حربية تبحر وتطلق صواريخ
func _add_ship(i: int, d: float) -> void:
	var pos := Vector3.ZERO
	for t in 80:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(300, 1000)
		pos = Vector3(cos(ang) * dist, 0, sin(ang) * dist - 150)
		var wet := true
		for k in 5: # كل جسم السفينة في ماء عميق
			var q := pos + Vector3((k - 2) * 25.0, 0, 0)
			if hills.surface(q.x, q.z) > -8.0:
				wet = false
		for e in targets:
			if e.node.position.distance_to(pos) < 160:
				wet = false
		if wet:
			break
	var parts := Models.ship()
	var node: Node3D = parts[0]
	add_child(node)
	node.position = Vector3(pos.x, 0.0, pos.z)
	node.rotation.y = rng.randf() * TAU
	var life := 220.0 + 120.0 * d
	targets.append({"node": node, "head": parts[1], "kind": "ship", "hp": life, "max": life, "r": 22.0,
		"cd": rng.randf_range(3.0, 6.0), "speed": 6.0 + 4.0 * d})
	# أثر الموج الأبيض خلف السفينة
	var wake := MeshInstance3D.new()
	wake.mesh = Models.box(9.0, 0.2, 26.0)
	var wm := Models.glow(Color(0.92, 0.96, 1.0), 0.0)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color = Color(0.92, 0.96, 1.0, 0.55)
	wake.material_override = wm
	node.add_child(wake)
	wake.position = Vector3(0, 0.15, 40.0)


func _build_city() -> void:
	var blocks: Array = []
	for k in 26:
		var p := city + Vector3(rng.randf_range(-130, 130), World.height_at(hills, city), rng.randf_range(-90, 90))
		blocks.append([p, rng.randf_range(14, 26), rng.randi_range(4, 15) * 3.0, rng.randf_range(14, 26)])
	World.buildings(self, blocks, Data.ZONES[mission.zone].kind == "city", rng)
	hills.blocks.append_array(blocks)
	var beacon := MeshInstance3D.new()
	beacon.mesh = Models.cyl(1.2, 1.2, 70.0, 8)
	beacon.material_override = Models.glow(Color(0.3, 0.9, 1.0), 2.0)
	add_child(beacon)
	beacon.position = city + Vector3.UP * 35.0


## الهدف فشل (القافلة أو القاذفة وصلت)
func _objective_fail(text: String) -> void:
	if done:
		return
	objective_failed = true
	done = true
	if hud:
		hud.flash(text, 2.5)
	get_tree().create_timer(2.0).timeout.connect(func(): ended.emit(false))


## كم ثانية باقي قبل ما يوصل أقرب واحد (قافلة أو قاذفة)، أو -1
func time_left() -> float:
	var best := INF
	for t in targets:
		if t.kind == "truck":
			best = minf(best, t.node.position.distance_to(convoy_goal) / float(t.speed))
	for f in fighters:
		if f.get("kind", "") == "bomber":
			var flat := Vector2(f.node.position.x - city.x, f.node.position.z - city.z)
			best = minf(best, flat.length() / float(f.speed))
	return best if best < INF else -1.0


# ---------------- التحديث ----------------
func _bench(delta: float) -> void:
	# كل 5 ثواني نجرب إعداد، ونسجل متوسط الفريمات
	hp = 99999.0
	player.position.y = maxf(player.position.y, World.height_at(hills, player.position) + 160.0)
	_bench_t += delta
	var step := int(_bench_t / 5.0)
	if fmod(_bench_t, 5.0) > 2.0:
		_bench_acc.append(delta)
	if _bench_acc.size() > 0 and fmod(_bench_t, 5.0) < delta * 1.5 and step > 0:
		var avg := 0.0
		for x in _bench_acc:
			avg += x
		print("BENCH step=%d fps=%.1f" % [step - 1, _bench_acc.size() / avg])
		_bench_acc.clear()
		_bench_apply(step)


func _bench_apply(step: int) -> void:
	var vp := get_viewport()
	var env: Environment = world_root.find_children("*", "WorldEnvironment", true, false)[0].environment
	var sun: DirectionalLight3D = world_root.find_children("*", "DirectionalLight3D", true, false)[0]
	match step:
		1: # أرضية اللاب الكاملة
			var land: MeshInstance3D = world_root.get_node("Land")
			(land.material_override as ShaderMaterial).shader = load("res://shaders/terrain.gdshader")
		2: sun.shadow_enabled = true
		3: env.glow_enabled = true
		4: env.fog_aerial_perspective = 0.4
		5: vp.msaa_3d = Viewport.MSAA_2X
		6: vp.scaling_3d_scale = 1.5 # دقة أعلى من 720p
		7: print("BENCH done")


func _process(delta: float) -> void:
	if Game.bench and _bench_t >= -0.5:
		_bench(delta)
	elif Game.bench and alive:
		_bench_t = 0.0
	delta = minf(delta, 0.05)
	time += delta
	if alive and not done:
		_fly(delta)
		_guns(delta)
		_lock_on(delta)
	_update_camera(delta)
	_update_targets(delta)
	_update_fighters(delta)
	_update_bullets(delta)
	_update_rockets(delta)
	_update_flares(delta)
	if hud:
		hud.refresh(self)


func _input_vector() -> Vector2:
	var k := Input.get_vector("left", "right", "up", "down")
	var v := stick + k
	return v.limit_length(1.0)


func _fly(delta: float) -> void:
	var v := _input_vector()
	var turn: float = st.turn
	# خارج حدود المهمة: نرجعه للوسط
	var flat := Vector2(player.position.x, player.position.z + 150)
	out_of_bounds = flat.length() > ARENA
	if out_of_bounds:
		var want := atan2(flat.x, flat.y) # الاتجاه للوسط
		var diff := wrapf(want - yaw, -PI, PI)
		v.x = clampf(-diff * 2.0, -1, 1)
	yaw -= v.x * turn * delta
	pitch = clampf(pitch - v.y * turn * 0.8 * delta, -0.8, 0.75)
	if absf(v.y) < 0.1:
		pitch = lerpf(pitch, 0.0, delta * 0.6) # يرجع مستوي شوي شوي
	_engine(delta)
	if not engine_on: # بدون محرك: الخشم ينزل لحاله
		pitch = move_toward(pitch, -0.32, delta * 0.3)
	player.rotation = Vector3(pitch, yaw, 0)
	# السرعة: الصعود يبطّئ والنزول يسرّع، وبدون محرك تخف
	var want_spd: float = st.speed * (1.25 if evade_t > 0 else 1.0) * (1.0 - pitch * 0.3)
	if not engine_on:
		want_spd = st.speed * (0.6 - pitch * 0.6)
	if speed <= 0.0:
		speed = st.speed
	speed = move_toward(speed, want_spd, delta * (25.0 if engine_on else 10.0))
	player.position += -player.global_transform.basis.z * speed * delta
	if not engine_on:
		player.position.y -= 8.0 * delta # يهبط

	# الأرض والتلال
	var ground := World.height_at(hills, player.position) + MIN_ALT
	if player.position.y < ground: # اصطدام بالأرض أو مبنى = انفجار
		player.position.y = ground
		if hud:
			hud.flash("تحطّمت الطيارة! 💥")
		crashed = true
		_damage(hp + 1.0)
		return
	# تحذير لما يكون قريب من الأرض وهو نازل
	crash_cd -= delta
	if pitch < -0.15 and player.position.y - ground < 45.0 and crash_cd <= 0 and hud:
		hud.flash("ارتفع! ⬆", 0.8)
		crash_cd = 1.2
	if player.position.y > MAX_ALT:
		player.position.y = MAX_ALT
		pitch = minf(pitch, 0.0)

	# الميلان والمناورة
	evade_cd -= delta
	flare_cd -= delta
	if evade_t > 0:
		evade_t -= delta
		roll += delta * TAU / 0.8
	else:
		roll = lerp_angle(roll, -v.x * 0.9, delta * 5.0)
	visual.rotation.z = roll
	var boost := 1.6 if evade_t > 0 else 1.0
	for c in visual.get_children():
		if c.name.begins_with("core"):
			c.visible = engine_on
		if c.name.begins_with("flame"):
			c.visible = engine_on
			c.scale.y = boost * rng.randf_range(0.85, 1.15)


## المحرك: يطفي فوق ارتفاع معين (الهواء خفيف) ويرجع يشتغل لما ينزل
func _engine(delta: float) -> void:
	var y := player.position.y
	_alt_warn_t -= delta
	if engine_on:
		if y > ENGINE_OUT_ALT:
			engine_on = false
			evade_t = 0.0
			if hud:
				hud.flash("⚠ طفى المحرك! الهواء خفيف\nانزل لتحت عشان يشتغل ⬇", 3.0)
		elif y > THIN_AIR_ALT and pitch > 0.05 and _alt_warn_t <= 0 and hud:
			hud.flash("⚠ ارتفاع عالي! المحرك بيطفي", 1.2)
			_alt_warn_t = 2.5
	elif y < ENGINE_ON_ALT:
		engine_on = true
		if hud:
			hud.flash("🔥 اشتغل المحرك من جديد", 2.0)
	elif _alt_warn_t <= 0 and hud:
		hud.flash("المحرك طافي ⬇ انزل", 1.0)
		_alt_warn_t = 2.2


func toggle_view() -> void:
	cockpit_view = not cockpit_view
	if Cockpit.available(): # غرفة القيادة الحقيقية بشاشات حية
		if _cockpit == null:
			_cockpit = Cockpit.new(self)
			cam.add_child(_cockpit)
		_cockpit.set_active(cockpit_view and alive)
	else:
		var c := visual.get_node_or_null("cockpit")
		if c:
			c.visible = cockpit_view
	cam.fov = 80 if cockpit_view else 72
	cam.near = 0.05
	if hud:
		hud.layout(cockpit_view)


func _update_camera(delta: float) -> void:
	if not is_instance_valid(player):
		return
	if cockpit_view and visual.has_meta("eye"):
		# من عين الطيار: الكاميرا تميل مع الطيارة
		var vt := visual.global_transform
		var eye: Vector3 = vt * (visual.get_meta("eye") as Vector3)
		cam.global_transform = Transform3D(vt.basis.orthonormalized(), eye)
		return
	var b := player.global_transform.basis
	var want := player.position + b.z * 19.0 + Vector3.UP * 5.5
	# الكاميرا تمشي مع الطيارة بنفس سرعتها، والتنعيم بس للفّات
	if alive and not done:
		cam.position += _forward() * speed * delta
	cam.position = cam.position.lerp(want, 1.0 - exp(-delta * 7.0))
	var look := player.position - b.z * 30.0 + Vector3.UP * 2.0
	if cam.position.distance_to(look) > 0.1:
		cam.look_at(look, Vector3.UP)


## كل الأهداف الحية (أرضية وطيارات)
func all_enemies() -> Array:
	return targets + fighters


func _forward() -> Vector3:
	return -player.global_transform.basis.z


## أقرب هدف داخل مخروط قدام الطيارة
func _best_in_cone(max_angle: float, max_dist: float):
	var best = null
	var best_score := INF
	var fwd := _forward()
	for e in all_enemies():
		var to: Vector3 = (e.node.global_position + Vector3.UP * 2.0) - player.position
		var dist := to.length()
		if dist > max_dist:
			continue
		var ang := fwd.angle_to(to)
		if ang > max_angle:
			continue
		var score := ang * 300.0 + dist * 0.2
		if score < best_score:
			best_score = score
			best = e
	return best


func _guns(delta: float) -> void:
	gun_cd -= delta
	_muzzle_t -= delta
	_muzzle.light_energy = 3.0 if _muzzle_t > 0 else 0.0
	aim = _best_in_cone(deg_to_rad(9), 520.0) # مساعدة تصويب خفيفة
	if not firing or gun_cd > 0:
		return
	gun_cd = 0.06
	var dir := _forward()
	if aim != null:
		var tp: Vector3 = aim.node.global_position + Vector3.UP * 2.0
		var tof := tp.distance_to(player.position) / (BULLET_SPEED + speed) # زمن وصول الطلقة
		if aim.has("speed"): # نصوّب قدام الطيارة المتحركة
			tp += -aim.node.global_transform.basis.z * float(aim.speed) * tof
		tp.y += 0.5 * GRAVITY * tof * tof # نعوّض نزول الطلقة
		dir = (tp - player.position).normalized()
	var spread := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.006
	var side := player.global_transform.basis.x * (1.1 if int(time * 33) % 2 == 0 else -1.1)
	# الطلقة تاخذ سرعة الطيارة + سرعة الفوهة
	_spawn_bullet(player.position + side - player.global_transform.basis.z * 6.0,
		(dir + spread).normalized() * BULLET_SPEED + _forward() * speed, true, 4.5 * float(st.gun))
	_muzzle_t = 0.035
	_gun_snd.pitch_scale = rng.randf_range(0.92, 1.08)
	_gun_snd.play()


func _lock_on(delta: float) -> void:
	var cand = _best_in_cone(deg_to_rad(32), 1000.0)
	if cand != lock:
		lock = cand
		lock_t = 0.0
	elif lock != null:
		lock_t += delta


func is_locked() -> bool:
	return lock != null and lock_t >= 0.6


func fire_missile() -> void:
	if not alive or done or missiles_left <= 0:
		return
	missiles_left -= 1
	var target = lock if is_locked() else null
	var b := player.global_transform.basis
	var side := 1.6 if missiles_left % 2 == 0 else -1.6 # جناح يمين ثم يسار
	var node := _make_missile(Color(0.93, 0.93, 0.9), Color(0.85, 0.2, 0.15))
	add_child(node)
	node.position = player.position - b.y * 1.0 + b.x * side
	_aim_node(node, _forward())
	_rocket_fx(node, Color(0.94, 0.94, 0.94, 0.62))
	_set_motor(node, false)
	# ينفصل من تحت الجناح ويطيح شوي، بعدين يشتغل محركه ويتسارع
	rockets.append({"node": node, "target": target, "speed": speed, "max": st.speed * 2.7,
		"accel": st.speed * 2.6, "turn": 3.4, "life": 8.0, "mine": true, "dmg": 75.0, "dir": _forward(),
		"drop": 0.32, "fall": 0.0, "burn": 3.2, "guide": 0.15, "spin": 0.0})


func evade() -> void:
	if not alive or done or evade_cd > 0 or not engine_on:
		return
	evade_t = 0.8
	evade_cd = 3.5
	# الصواريخ القريبة تفقد الهدف
	for r in rockets:
		if not r.mine and r.node.global_position.distance_to(player.position) < 260:
			r.target = null
	if hud:
		hud.flash("مناورة! 🔄")


## الشعلات الحرارية: 8 شعلات تنرمي ورا الطيارة، أشد حرارة من المحرك فالصواريخ تلحقها وتنفجر فيها
func fire_flares() -> void:
	if not alive or done or flares_left <= 0 or flare_cd > 0:
		return
	flares_left -= 1
	flare_cd = 1.0
	var burst: Array = []
	for i in 8:
		var node := MeshInstance3D.new()
		node.mesh = _flare_mesh
		node.material_override = _flare_mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
		add_child(node)
		var halo := MeshInstance3D.new() # هالة ضوء حول الشعلة تبان من بعيد
		halo.mesh = _flare_halo
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(halo)
		var f := {"node": node, "vel": Vector3.ZERO, "life": rng.randf_range(2.8, 3.8), "delay": i * 0.07,
			"side": -1.0 if i % 2 == 0 else 1.0,
			# تنفتح مثل الجناحين: لجنب ولفوق شوي، وبعدين الجاذبية تنزلها
			"kick": Vector3(rng.randf_range(22, 40), rng.randf_range(-4, 14), rng.randf_range(2, 10))}
		if i < 2: # ضوء لأول شعلتين بس (أخف على الجوال)
			var l := OmniLight3D.new()
			l.light_color = Color(1, 0.85, 0.55)
			l.light_energy = 5.0
			l.omni_range = 45.0
			node.add_child(l)
		flares.append(f)
		burst.append(f)
	# الصواريخ اللي تلاحقنا تنخدع وتلحق الشعلات
	var fooled := 0
	for r in rockets:
		if r.mine or not (r.target is String):
			continue
		var d: float = r.node.global_position.distance_to(player.position)
		# لو رميتها بدري تنجح تقريباً دايماً، ولو الصاروخ لاصق فيك ممكن ما ينخدع
		if d < 1500.0 and rng.randf() < (0.97 if d > 120.0 else 0.55):
			r.target = burst[rng.randi_range(2, burst.size() - 1)]
			fooled += 1
	Input.vibrate_handheld(30)
	if hud:
		hud.flash("🔥 شعلات! انخدع %d صاروخ" % fooled if fooled > 0 else "🔥 شعلات!", 1.4)


func _update_flares(delta: float) -> void:
	for i in range(flares.size() - 1, -1, -1):
		var f: Dictionary = flares[i]
		var node: Node3D = f.node
		if f.delay > 0:
			f.delay -= delta
			if f.delay > 0:
				continue
			# تنطلق من بطن الطيارة لتحت ولجنب، وتاخذ سرعة الطيارة
			var b := player.global_transform.basis
			var k: Vector3 = f.kick
			node.position = player.position + b.z * 3.5 - b.y * 0.7 + b.x * f.side * 1.2
			f.vel = _forward() * speed + b.x * f.side * k.x + b.y * k.y + b.z * k.z
			node.visible = true
			Sfx.play(self, Sfx.flare(), null, -6.0, rng.randf_range(0.85, 1.2))
			var trail := Jet.smoke_trail(node, Color(0.96, 0.96, 0.96, 0.5), 0.75, 2.6)
			trail.amount = 70
			trail.direction = Vector3.UP
			trail.initial_velocity_min = 0.5
			trail.initial_velocity_max = 1.5
		f.life -= delta
		# جاذبية + مقاومة هواء قوية: تبطّئ بسرعة وتطيح ورا الطيارة
		f.vel += Vector3.DOWN * GRAVITY * delta
		f.vel *= exp(-delta * 1.15)
		node.position += f.vel * delta
		node.scale = Vector3.ONE * rng.randf_range(0.75, 1.3) * clampf(f.life, 0.2, 1.0)
		if f.life <= 0 or node.position.y < World.height_at(hills, node.position):
			_drop_trail(node)
			node.queue_free()
			flares.remove_at(i)


## صاروخ بشكل حقيقي: جسم + رأس + زعانف خلفية + زعانف أمامية. مقدمته -Z
func _make_missile(body: Color, band: Color, size := 1.0) -> Node3D:
	var root := Node3D.new()
	var shape := Node3D.new() # الشكل بحجمه (ما نكبّر الجذر لأن look_at يمسح الحجم)
	shape.scale = Vector3.ONE * size
	root.add_child(shape)
	var mb := Models.mat(body, 0.45, 0.25)
	var parts := [
		["body", mb, Vector3(0, 0, 0), Vector3(-PI / 2, 0, 0)],
		["nose", Models.mat(Color(0.25, 0.25, 0.27), 0.3, 0.1), Vector3(0, 0, -2.0), Vector3(-PI / 2, 0, 0)],
		["nozzle", Models.mat(Color(0.12, 0.12, 0.12), 0.6, 0.6), Vector3(0, 0, 1.75), Vector3(-PI / 2, 0, 0)],
	]
	for a in 4:
		var ang := a * PI / 2 + PI / 4
		var off := Vector3(cos(ang), sin(ang), 0)
		parts.append(["fin", mb, off * 0.42 + Vector3(0, 0, 1.3), Vector3(0, 0, ang - PI / 2)])
		parts.append(["canard", mb, off * 0.3 + Vector3(0, 0, -1.15), Vector3(0, 0, ang - PI / 2)])
	for p in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = _msl_meshes[p[0]]
		mi.material_override = p[1]
		mi.position = p[2]
		mi.rotation = p[3]
		shape.add_child(mi)
	var ring := MeshInstance3D.new() # حلقة ملونة (رأس حربي)
	ring.mesh = Models.cyl(0.2, 0.2, 0.18, 12)
	ring.material_override = Models.mat(band, 0.5)
	ring.rotation.x = -PI / 2
	ring.position.z = -1.45
	shape.add_child(ring)
	return root


## تشغيل/إطفاء محرك الصاروخ (اللهب والضوء والدخان)
func _set_motor(node: Node3D, on: bool) -> void:
	for c in node.get_children():
		if c.name.begins_with("fx_"):
			if c is AudioStreamPlayer3D:
				if on and not c.playing:
					c.play()
				elif not on:
					c.stop()
			elif c is CPUParticles3D:
				c.emitting = on
			else:
				c.visible = on


func _spawn_bullet(pos: Vector3, vel: Vector3, mine: bool, dmg: float) -> void:
	var b := MeshInstance3D.new()
	b.mesh = _bullet_mesh
	b.material_override = _my_bullet_mat if mine else _enemy_bullet_mat
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(b)
	b.position = pos
	_aim_node(b, vel.normalized())
	bullets.append({"node": b, "vel": vel, "life": 1.3, "mine": mine, "dmg": dmg})


## هل قطعة المسار من a إلى b تمر داخل كرة (c, r)؟ عشان الطلقة السريعة ما تعدّي من الهدف بين فريمين
static func _seg_hit(a: Vector3, b: Vector3, c: Vector3, r: float) -> bool:
	var ab := b - a
	var t := 0.0
	var l2 := ab.length_squared()
	if l2 > 0.0001:
		t = clampf((c - a).dot(ab) / l2, 0.0, 1.0)
	return (a + ab * t).distance_squared_to(c) < r * r


## لهب وذيل دخان طويل للصاروخ (مقدمته -Z والذيل عند +Z)
func _rocket_fx(node: Node3D, smoke: Color) -> void:
	var fl := MeshInstance3D.new()
	fl.name = "fx_flame"
	fl.mesh = Models.cyl(0.17, 0.0, 1.8, 8)
	fl.material_override = Jet.flame_mat()
	fl.rotation.x = -PI / 2 # العريض عند الفوهة والرأس ورا
	fl.position = Vector3(0, 0, 2.75)
	node.add_child(fl)
	var core := MeshInstance3D.new() # قلب أبيض حار
	core.name = "fx_core"
	core.mesh = Models.ball(0.2, 6)
	core.material_override = Models.glow(Color(1, 0.95, 0.8), 8.0)
	core.position = Vector3(0, 0, 1.95)
	node.add_child(core)
	var light := OmniLight3D.new()
	light.name = "fx_light"
	light.light_color = Color(1, 0.6, 0.25)
	light.light_energy = 2.5
	light.omni_range = 16.0
	light.position = Vector3(0, 0, 2.6)
	node.add_child(light)
	var snd := AudioStreamPlayer3D.new() # هسهسة المحرك وهو طاير
	snd.name = "fx_snd"
	snd.stream = Sfx.hiss()
	snd.unit_size = 35.0
	snd.max_distance = 2500.0
	snd.volume_db = -4.0
	snd.autoplay = true
	snd.position = Vector3(0, 0, 2.3)
	node.add_child(snd)
	var trail := Jet.smoke_trail(node, smoke, 1.3, 2.6)
	trail.name = "fx_trail"
	trail.position = Vector3(0, 0, 2.3)
	trail.direction = Vector3(0, 0, 1)
	trail.amount = 420


## الدخان يبقى شوي بعد ما يختفي الصاروخ
func _drop_trail(node: Node3D) -> void:
	for c in node.get_children():
		if c is CPUParticles3D:
			var gp: Vector3 = c.global_position
			node.remove_child(c)
			add_child(c)
			c.global_position = gp
			c.emitting = false
			get_tree().create_timer(c.lifetime + 0.2).timeout.connect(c.queue_free)


## يوجه عقدة (مقدمتها -Z) لاتجاه
func _aim_node(n: Node3D, dir: Vector3) -> void:
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.FORWARD
	n.look_at(n.global_position + dir, up)
	if n is MeshInstance3D and n.mesh is CylinderMesh:
		n.rotate_object_local(Vector3.RIGHT, -PI / 2) # الأسطوانة محورها Y


func _update_targets(delta: float) -> void:
	var radar_alive := targets.any(func(t): return t.kind == "radar" or t.kind == "boss")
	for t in targets:
		if t.head:
			if t.kind == "sam" and alive: # القاذف يتوجه للطيارة
				var to: Vector3 = player.position - t.head.global_position
				t.head.global_rotation.y = lerp_angle(t.head.global_rotation.y, atan2(-to.x, -to.z), delta * 2.0) # مقدمة القاذف -Z
			else:
				t.head.rotation.y += delta * (0.6 if t.kind == "boss" else 1.2)
		if t.kind == "truck":
			if not done:
				var to: Vector3 = convoy_goal - t.node.position
				to.y = 0
				if to.length() < 12.0:
					_objective_fail("وصلت القافلة لقاعدتهم! ❌")
				else:
					t.node.position += to.normalized() * float(t.speed) * delta
					t.node.position.y = World.height_at(hills, t.node.position)
			continue
		if t.kind == "ship":
			var fwd: Vector3 = -t.node.global_basis.z
			fwd.y = 0
			fwd = fwd.normalized()
			var ahead: Vector3 = t.node.position + fwd * 70.0
			var far_out := Vector2(ahead.x, ahead.z + 150.0).length() > 1300.0
			if hills.surface(ahead.x, ahead.z) > -7.0 or far_out:
				t.node.rotation.y += delta * 0.35 # يلف بعيد عن اليابسة
			t.node.position += fwd * float(t.speed) * delta
			t.node.position.y = sin(Time.get_ticks_msec() * 0.0008 + t.node.position.x) * 0.25
			t.node.rotation.z = sin(Time.get_ticks_msec() * 0.0006) * 0.02
		if t.kind == "radar" or t.kind == "hangar" or t.kind == "parked" or not alive or done:
			continue
		t.cd -= delta
		var dist: float = t.node.global_position.distance_to(player.position)
		var reach := 900.0 if t.kind == "boss" else 720.0
		if t.cd <= 0 and dist < reach:
			var d: float = mission.difficulty
			var wait := lerpf(7.0, 4.2, d)
			if radar_alive:
				wait *= 0.8 # الرادار يوجّه الصواريخ: دمّره أول
			if st.stealth:
				wait *= 1.6
			t.cd = wait
			_enemy_rocket(t.node.global_position + Vector3.UP * {"boss": 28.0, "ship": 12.0}.get(t.kind, 4.0))


func _enemy_rocket(from: Vector3) -> void:
	var node := _make_missile(Color(0.55, 0.58, 0.5), Color(0.9, 0.75, 0.1), 1.25) # أرض-جو أكبر
	add_child(node)
	node.position = from
	# ينطلق لفوق (إطلاق عمودي مايل) وبعدين يلف على الطيارة
	var dir := (Vector3.UP * 1.6 + (player.position - from).normalized()).normalized()
	_aim_node(node, dir)
	_rocket_fx(node, Color(0.78, 0.75, 0.72, 0.58))
	Models.explosion(self, from, 0.35, false) # وهج الإطلاق
	Sfx.play(self, Sfx.launch(), from, 2.0, 0.85, 90.0) # صوت إطلاق صاروخ العدو
	var target = "player"
	var hot := flares.filter(func(f): return f.delay <= 0 and f.life > 1.2)
	if not hot.is_empty() and rng.randf() < 0.6: # الشعلات لسا تشتعل: ممكن يلحقها
		target = hot[rng.randi() % hot.size()]
	rockets.append({"node": node, "target": target, "speed": 25.0, "max": st.speed * 1.6,
		"accel": st.speed * 1.1, "turn": 1.1, "life": 11.0, "mine": false, "dmg": 22.0, "dir": dir,
		"drop": 0.0, "fall": 0.0, "burn": 5.5, "guide": 0.7, "spin": 0.0, "lead": 0.55})


func _update_fighters(delta: float) -> void:
	for f in fighters:
		var n: Node3D = f.node
		var fwd := -n.global_transform.basis.z
		if f.get("kind", "") == "bomber":
			if not done:
				var goal := city + Vector3.UP * n.position.y
				if Vector2(n.position.x - city.x, n.position.z - city.z).length() < 90.0:
					_objective_fail("القاذفة وصلت مدينتنا! ❌")
				n.position += (goal - n.position).normalized() * float(f.speed) * delta
			continue
		var to: Vector3 = player.position - n.position
		var dist := to.length()
		var desired := to.normalized()
		f.breakoff -= delta
		if dist < 70 and f.breakoff <= 0:
			f.breakoff = 2.2 # يكمل طريقه ويلف من جديد
		if f.breakoff > 0 or not alive:
			desired = fwd
		if n.position.y < 60 and desired.y < 0.1:
			desired.y = 0.4
		var ang := fwd.angle_to(desired)
		var step := minf(1.0, f.turn * delta / maxf(ang, 0.001))
		var nd := fwd.slerp(desired, step).normalized()
		n.position += nd * f.speed * delta
		_aim_node(n, nd)
		n.rotate_object_local(Vector3.FORWARD, clampf(fwd.cross(nd).y * 40.0, -1.0, 1.0))
		# يرمي لما يكون اللاعب قدامه
		f.cd -= delta
		if alive and not done and f.cd <= 0 and dist < 380 and fwd.angle_to(desired) < 0.12:
			var spread: Vector3 = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * float(f.aim)
			# كل ما زادت الصعوبة يصوّب قدام اللاعب أكثر
			var lead: Vector3 = _forward() * speed * (dist / ENEMY_BULLET_SPEED) * 0.7 * float(mission.difficulty)
			var shot := (player.position + lead - n.position).normalized()
			_spawn_bullet(n.position + fwd * 6.0, (shot + spread).normalized() * ENEMY_BULLET_SPEED + fwd * float(f.speed), false, 3.0)
			if f.burst % 2 == 0:
				Sfx.play(self, Sfx.gun(), n.position, -3.0, rng.randf_range(0.78, 0.9), 30.0)
			f.burst += 1
			f.cd = 0.12
			if f.burst >= 6:
				f.burst = 0
				f.cd = rng.randf_range(1.2, 2.4)


func _update_bullets(delta: float) -> void:
	for i in range(bullets.size() - 1, -1, -1):
		var b: Dictionary = bullets[i]
		b.life -= delta
		var node: Node3D = b.node
		var from := node.position
		b.vel += Vector3.DOWN * GRAVITY * delta # الطلقة تنزل شوي مع المسافة
		b.vel *= exp(-delta * 0.12) # مقاومة الهواء
		node.position += b.vel * delta
		_aim_node(node, b.vel.normalized())
		var hit := false
		if b.mine:
			for e in all_enemies():
				if _seg_hit(from, node.position, e.node.global_position + Vector3.UP * 2.0, e.r + 1.5):
					Models.explosion(self, node.position, 0.18)
					if rng.randf() < 0.5:
						Sfx.play(self, Sfx.hit(), node.position, -2.0, rng.randf_range(0.8, 1.2), 25.0)
					_hit(e, b.dmg)
					hit = true
					break
		elif alive and evade_t <= 0 and _seg_hit(from, node.position, player.position, 4.0):
			_damage(b.dmg)
			hit = true
		var ground := World.height_at(hills, node.position)
		if not hit and node.position.y < ground:
			if b.mine and rng.randf() < 0.35: # غبار الطلقة في الأرض
				Models.explosion(self, Vector3(node.position.x, ground + 0.3, node.position.z), 0.1)
			hit = true
		if hit or b.life <= 0:
			node.queue_free()
			bullets.remove_at(i)


func _update_rockets(delta: float) -> void:
	incoming = 0
	var nearest := INF
	for i in range(rockets.size() - 1, -1, -1):
		var r: Dictionary = rockets[i]
		r.life -= delta
		var node: Node3D = r.node
		var goal = null
		var goal_vel := Vector3.ZERO
		var decoy := false
		if r.target is String:
			if alive:
				goal = player.position
				goal_vel = _forward() * speed
				incoming += 1
				nearest = minf(nearest, node.position.distance_to(player.position))
		elif r.target is Dictionary and r.target.has("delay"): # شعلة
			if r.target in flares:
				goal = r.target.node.position
				goal_vel = r.target.vel
				decoy = true
			else:
				r.target = null
		elif r.target != null:
			if r.target in targets or r.target in fighters:
				goal = r.target.node.global_position + Vector3.UP * 2.0
				if r.target.has("speed"):
					goal_vel = -r.target.node.global_transform.basis.z * float(r.target.speed)
			else:
				r.target = null
		# 1) الانفصال: يطيح من تحت الجناح بدون محرك
		if r.drop > 0:
			r.drop -= delta
			r.fall += GRAVITY * 2.0 * delta
			node.position += r.dir * r.speed * delta + Vector3.DOWN * r.fall * delta
			_aim_node(node, r.dir)
			if r.drop <= 0:
				_set_motor(node, true)
				Models.explosion(self, node.global_position + node.global_transform.basis.z * 2.0, 0.12, false)
				Sfx.play(self, Sfx.launch(), null, -1.0, rng.randf_range(0.95, 1.05)) # صوت اشتعال صاروخنا
			continue
		# 2) المحرك شغال: يتسارع. بعد ما يخلص الوقود يبطّئ ويطيح شوي شوي
		r.guide -= delta
		if r.burn > 0:
			r.burn -= delta
			r.speed = move_toward(r.speed, r.max, r.accel * delta)
			if r.burn <= 0:
				_set_motor(node, false)
		else:
			r.speed = maxf(r.speed - r.speed * 0.18 * delta, 60.0)
		var dir: Vector3 = r.dir
		if goal != null and r.guide <= 0:
			# توجيه بالتقدّم: يصوّب على المكان اللي بيكون فيه الهدف (مش مكانه الحين)
			var tgo := node.position.distance_to(goal) / maxf(r.speed, 1.0)
			var aimp: Vector3 = goal + goal_vel * tgo * float(r.get("lead", 0.9))
			var want: Vector3 = (aimp - node.position).normalized()
			var ang := dir.angle_to(want)
			# قدرة اللف تعتمد على السرعة (الصاروخ البطيء ما يقدر يلف حاد)
			var turn: float = r.turn * clampf(r.speed / float(r.max), 0.35, 1.0)
			dir = dir.slerp(want, minf(1.0, turn * delta / maxf(ang, 0.001))).normalized()
		if r.burn <= 0:
			dir = (dir + Vector3.DOWN * 0.08 * delta).normalized() # بدون دفع: ينزل
		r.dir = dir
		node.position += dir * r.speed * delta
		_aim_node(node, dir)
		r.spin += delta * 6.0
		node.rotate_object_local(Vector3.FORWARD, r.spin) # يلف حول نفسه
		var hit := false
		if decoy and node.position.distance_to(goal) < 9.0: # انفجر في الشعلة
			Models.explosion(self, node.position, 0.9)
			hit = true
		elif r.mine:
			for e in all_enemies():
				# فتيل تقاربي: ينفجر لو مر قريب من الهدف
				if node.position.distance_to(e.node.global_position + Vector3.UP * 2.0) < e.r + 5.0:
					Models.explosion(self, node.position, 0.6)
					_hit(e, r.dmg)
					hit = true
					break
		elif alive and node.position.distance_to(player.position) < 6.0:
			_damage(r.dmg)
			Models.explosion(self, node.position, 0.7)
			hit = true
		if hit or r.life <= 0 or node.position.y < World.height_at(hills, node.position):
			if not hit and r.life > 0:
				Models.explosion(self, node.position, 0.5)
			_drop_trail(node)
			node.queue_free()
			rockets.remove_at(i)
	threat = 0.0 if nearest == INF else clampf(1.0 - (nearest - 40.0) / 760.0, 0.0, 1.0)


func _hit(e: Dictionary, dmg: float) -> void:
	e.hp -= dmg
	if e.hp > 0:
		return
	var kind: String = e.get("kind", "fighter")
	if kind in ["bomber", "truck", "ship", "hangar"]:
		Models.explosion(self, e.node.global_position + Vector3.UP * 3.0, 1.8)
	killed[kind] += 1
	var pos: Vector3 = e.node.global_position
	Models.explosion(self, pos + Vector3.UP * 3.0, 2.4 if kind == "boss" else 1.3)
	e.node.queue_free()
	targets.erase(e)
	fighters.erase(e)
	if lock == e:
		lock = null
	if hud:
		var names := {"truck": "دمّرت شاحنة 🚚", "bomber": "أسقطت قاذفة ✈", "radar": "دمّرت رادار", "sam": "دمّرت منصة صواريخ", "boss": "طاحت القلعة! 🏰", "fighter": "أسقطت طيارة ✈", "ship": "أغرقت سفينة ⚓", "hangar": "دمّرت ملجأ طائرات", "parked": "دمّرت طيارة على الأرض"}
		hud.flash(names[kind] + " 💥")
	Input.vibrate_handheld(60)
	if targets.is_empty() and fighters.is_empty():
		_finish(true)


func _damage(d: float) -> void:
	if not alive or done:
		return
	hp -= d
	Input.vibrate_handheld(40)
	if hud:
		hud.hurt()
	if hp <= 0:
		hp = 0
		alive = false
		Models.explosion(self, player.position, 1.6)
		visual.visible = false
		if _cockpit: # بعد التحطم نطلع من القمرة
			_cockpit.set_active(false)
		get_tree().create_timer(1.2).timeout.connect(func(): ended.emit(false))


func _finish(won: bool) -> void:
	if done:
		return
	done = true
	get_tree().create_timer(1.4).timeout.connect(func(): ended.emit(won))


## يرجّع اللاعب للمعركة بعد إعلان (مرة وحدة)
func revive() -> void:
	revived = true
	crashed = false
	if objective_failed: # نرجّع القافلة والقاذفات لورا شوي عشان يلحق
		objective_failed = false
		done = false
		for t in targets:
			if t.kind == "truck":
				t.node.position = t.node.position.lerp(t.start, 0.45)
		for f in fighters:
			if f.get("kind", "") == "bomber":
				f.node.position = f.node.position.lerp(f.start, 0.45)
	alive = true
	hp = st.hp * 0.5
	visual.visible = true
	if _cockpit and cockpit_view:
		_cockpit.set_active(true)
	evade_t = 1.5
	player.position.y = clampf(player.position.y, World.height_at(hills, player.position) + 120.0, ENGINE_ON_ALT - 20.0)
	pitch = 0.0
	engine_on = true
	speed = st.speed
	for r in rockets:
		if not r.mine:
			r.target = null


func earned_stars() -> int:
	if revived:
		return 1
	var ratio: float = hp / float(st.hp)
	return 3 if ratio >= 0.7 else (2 if ratio >= 0.35 else 1)


## نص الأهداف للشاشة
func objective_text() -> String:
	var parts: Array[String] = []
	if mission.boss:
		parts.append("القلعة %d من 1" % killed.boss)
	if mission.radars > 0:
		parts.append("رادارات %d من %d" % [killed.radar, mission.radars])
	if mission.sams > 0:
		parts.append("منصات %d من %d" % [killed.sam, mission.sams])
	if mission.trucks > 0:
		parts.append("شاحنات %d من %d" % [killed.truck, mission.trucks])
	if mission.bombers > 0:
		parts.append("قاذفات %d من %d" % [killed.bomber, mission.bombers])
	if mission.fighters > 0:
		parts.append("طيارات %d من %d" % [killed.fighter, mission.fighters])
	if mission.ships > 0:
		parts.append("سفن %d من %d" % [killed.ship, mission.ships])
	if mission.hangars > 0:
		parts.append("ملاجئ %d من %d" % [killed.hangar, mission.hangars])
	if mission.parked > 0:
		parts.append("طيارات أرضية %d من %d" % [killed.parked, mission.parked])
	var tl := time_left()
	if tl >= 0 and not done:
		parts.append("⏱ %d ث" % int(tl))
	return "  •  ".join(parts)
