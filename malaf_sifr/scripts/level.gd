class_name SpyLevel
extends Node3D

var guards: Array[SpyGuard] = []
var cameras: Array[SpyCamera] = []
var light_sources: Array[Dictionary] = []
var interactables: Array[Dictionary] = []
var disguise_spots: Array[Dictionary] = [] # {label, pos, node, tint, used}

var player_start: Vector3 = Vector3(0, 0.2, 24)
var player_yaw: float = 0.0
var extract_pos: Vector3 = Vector3(0, 0.2, -26)
var extract_marker: Node3D
var is_indoor: bool = false

var _world_env: WorldEnvironment

func build_mission(mission_id: int, sfx: SpySfx) -> void:
	_clear_level()
	is_indoor = mission_id in [3, 4, 10]
	_setup_cinematic_night_env(mission_id)

	match mission_id:
		1: _build_mission_1_port_road(sfx)
		2: _build_mission_2_warehouse_14(sfx)
		3: _build_mission_3_diplomatic_hotel(sfx)
		4: _build_mission_4_mizan_tower(sfx)
		5: _build_mission_5_container_pier(sfx)
		6: _build_mission_6_safe_house(sfx)
		7: _build_mission_7_old_quarter(sfx)
		8: _build_mission_8_train_yard(sfx)
		9: _build_mission_9_coastal_clinic(sfx)
		10: _build_mission_10_intel_hq(sfx)
		11: _build_mission_11_cargo_airport(sfx)
		12: _build_mission_12_coastal_palace(sfx)
		_: _build_mission_1_port_road(sfx)

func _clear_level() -> void:
	guards.clear()
	cameras.clear()
	light_sources.clear()
	interactables.clear()
	disguise_spots.clear()
	for c in get_children():
		c.queue_free()

func _setup_cinematic_night_env(mission_id: int) -> void:
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var smat := PanoramaSkyMaterial.new()
	var sky_path := "res://assets/sky/rogland_clear_night.jpg"
	if ResourceLoader.exists(sky_path):
		smat.panorama = load(sky_path)
	sky.sky_material = smat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	if mission_id in [3, 12]:
		env.ambient_light_color = Color(0.14, 0.12, 0.10) # دفء فندق/قصر
	elif mission_id in [4, 9, 10]:
		env.ambient_light_color = Color(0.10, 0.15, 0.22) # برودة مكتب/مخابرات/مصحّة
	else:
		env.ambient_light_color = Color(0.09, 0.14, 0.22)
	env.ambient_light_energy = 0.85 if is_indoor else 0.78

	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.08, 0.12)
	env.fog_density = 0.022 if mission_id == 8 else (0.008 if is_indoor else 0.013)

	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	env.glow_enabled = false

	_world_env.environment = env
	add_child(_world_env)

	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.85, 0.80, 0.72) if mission_id == 3 else Color(0.58, 0.76, 1.0)
	moon.light_energy = 0.65
	moon.rotation_degrees = Vector3(-40, 36, 0)
	moon.shadow_enabled = false
	add_child(moon)

func _add_wet_asphalt_dock(size_x: float, size_z: float, with_sea: bool = true) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size_x, size_z)
	mi.mesh = pm
	mi.material_override = SpyModels.make_wet_asphalt_mat()
	body.add_child(mi)

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(size_x, 0.6, size_z)
	col.shape = sh
	col.position = Vector3(0, -0.3, 0)
	body.add_child(col)
	add_child(body)

	if with_sea:
		var sea := MeshInstance3D.new()
		var spm := PlaneMesh.new()
		spm.size = Vector2(240.0, 260.0)
		sea.mesh = spm
		sea.material_override = SpyModels.make_water_mat()
		sea.position = Vector3(size_x * 0.5 + 115.0, -1.65, 0.0)
		add_child(sea)

		var quay_mat := SpyModels.make_flat_mat("quay_conc", Color(0.24, 0.26, 0.29), 0.85)
		_add_box_obstacle(Vector3(size_x * 0.5 - 0.5, -1.5, 0), Vector3(1.6, 2.2, size_z), quay_mat)
		for bz in range(-36, 40, 12):
			var bollard := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.22
			bm.bottom_radius = 0.28
			bm.height = 0.65
			bollard.mesh = bm
			bollard.material_override = SpyModels.make_flat_mat("bollard_y", Color(0.82, 0.62, 0.14), 0.45, 0.5)
			bollard.position = Vector3(size_x * 0.5 - 1.1, 0.35, float(bz))
			add_child(bollard)

func _add_marble_floor(size_x: float, size_z: float, col_tint: Color, rough: float = 0.18) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size_x, size_z)
	mi.mesh = pm
	mi.material_override = SpyModels.make_pbr_mat(
		"fl_" + col_tint.to_html(),
		"res://assets/ground/aerial_asphalt_01_diff.jpg",
		"res://assets/ground/aerial_asphalt_01_nor.jpg",
		"", Vector3.ONE * 0.18, rough, 0.15, col_tint, true
	)
	body.add_child(mi)

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(size_x, 0.6, size_z)
	col.shape = sh
	col.position = Vector3(0, -0.3, 0)
	body.add_child(col)
	add_child(body)

func _add_box_obstacle(pos: Vector3, size: Vector3, mat: Material, rot_y_deg: float = 0.0) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.position = pos + Vector3(0, size.y * 0.5, 0)
	b.rotation_degrees.y = rot_y_deg

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	b.add_child(mi)

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	col.shape = sh
	b.add_child(col)
	add_child(b)
	return b

func _add_pillar(pos: Vector3, height: float, mat: Material, radius: float = 0.52) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.position = pos + Vector3(0, height * 0.5, 0)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius * 1.08
	cm.height = height
	mi.mesh = cm
	mi.material_override = mat
	b.add_child(mi)

	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius * 1.05
	sh.height = height
	col.shape = sh
	b.add_child(col)
	add_child(b)

func _add_street_lamp(pos: Vector3, color: Color = Color(1.0, 0.76, 0.42), radius: float = 12.0, add_omni: bool = true) -> void:
	var pole_mat := SpyModels.make_flat_mat("lamp_pole", Color(0.14, 0.16, 0.19), 0.38, 0.78)
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.08
	cm.bottom_radius = 0.13
	cm.height = 6.6
	pole.mesh = cm
	pole.material_override = pole_mat
	pole.position = pos + Vector3(0, 3.3, 0)
	add_child(pole)

	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(1.4, 0.10, 0.14)
	arm.mesh = am
	arm.material_override = pole_mat
	arm.position = pos + Vector3(0.55, 6.5, 0)
	add_child(arm)

	var lamp_pos := pos + Vector3(1.15, 6.42, 0)
	var bulb := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.45, 0.12, 0.28)
	bulb.mesh = bm
	bulb.material_override = SpyModels.make_flat_mat("bulb_" + color.to_html(), color, 0.1, 0.0, color, 5.2)
	bulb.position = lamp_pos
	add_child(bulb)

	var beam := SpyModels.build_light_beam(0.28, 3.6, 6.3, Color(color.r, color.g, color.b, 0.13))
	beam.position = lamp_pos + Vector3(0, -3.2, 0)
	add_child(beam)

	if add_omni:
		var light := OmniLight3D.new()
		light.position = lamp_pos + Vector3(0, -0.45, 0)
		light.light_color = color
		light.light_energy = 3.2
		light.omni_range = radius
		add_child(light)

	light_sources.append({"pos": pos, "radius": radius * 0.85})

func _add_ceiling_light(pos: Vector3, color: Color, radius: float = 13.0, add_omni: bool = true) -> void:
	var panel := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.8, 0.12, 0.65)
	panel.mesh = bm
	panel.material_override = SpyModels.make_flat_mat("cl_" + color.to_html(), color, 0.1, 0.0, color, 4.5)
	panel.position = pos + Vector3(0, 4.3, 0)
	add_child(panel)

	var beam := SpyModels.build_light_beam(0.55, 3.4, 4.3, Color(color.r, color.g, color.b, 0.11))
	beam.position = pos + Vector3(0, 2.15, 0)
	add_child(beam)

	if add_omni:
		var light := OmniLight3D.new()
		light.position = pos + Vector3(0, 3.9, 0)
		light.light_color = color
		light.light_energy = 2.8
		light.omni_range = radius
		add_child(light)

	light_sources.append({"pos": pos, "radius": radius * 0.82})

func _add_interactable(id: String, label: String, pos: Vector3, color: Color, is_server: bool = false, requires_rfid: bool = false) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.add_child(SpyModels.build_spy_briefcase(is_server, color))

	var ring := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.68
	cm.bottom_radius = 0.68
	cm.height = 0.04
	ring.mesh = cm
	ring.material_override = SpyModels.make_flat_mat("ring_" + id, color, 0.1, 0.0, color, 3.2)
	ring.position = Vector3(0, 0.04, 0)
	holder.add_child(ring)
	add_child(holder)

	interactables.append({
		"id": id,
		"label": label,
		"pos": pos,
		"node": holder,
		"done": false,
		"requires_rfid": requires_rfid,
	})

func _add_disguise_spot(label: String, pos: Vector3, tint: Color) -> void:
	var holder := SpyModels.build_disguise_locker(Color(0.22, 0.88, 1.0))
	holder.position = pos
	add_child(holder)
	disguise_spots.append({
		"label": label,
		"pos": pos,
		"node": holder,
		"tint": tint,
		"used": false,
	})

func _add_extract_beacon(pos: Vector3) -> void:
	extract_pos = pos
	extract_marker = Node3D.new()
	extract_marker.position = pos
	var ring := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.5
	cm.bottom_radius = 1.5
	cm.height = 0.08
	ring.mesh = cm
	ring.material_override = SpyModels.make_flat_mat("extract_ring", Color(0.18, 0.94, 0.56), 0.15, 0.0, Color(0.18, 0.94, 0.56), 3.6)
	ring.position = Vector3(0, 0.06, 0)
	extract_marker.add_child(ring)

	var beam := SpyModels.build_light_beam(0.9, 1.5, 6.5, Color(0.18, 0.94, 0.56, 0.18))
	beam.position = Vector3(0, 3.25, 0)
	extract_marker.add_child(beam)
	extract_marker.visible = false
	add_child(extract_marker)

func _spawn_guard(points: Array[Vector3], start_yaw: float, role: String, rfid: bool, sfx: SpySfx) -> SpyGuard:
	var g := SpyGuard.new()
	g.setup_guard(points, start_yaw, role, rfid, sfx)
	add_child(g)
	guards.append(g)
	return g

func _spawn_camera(pos: Vector3, yaw_deg: float, sweep: float = 0.72) -> SpyCamera:
	var cam := SpyCamera.new()
	add_child(cam)
	cam.setup_camera(pos, deg_to_rad(yaw_deg), sweep, 0.72)
	cameras.append(cam)
	return cam

func _add_perimeter_walls(half_x: float, half_z: float, h: float, mat: Material, open_east: bool = false) -> void:
	_add_box_obstacle(Vector3(-half_x, 0, 0), Vector3(1.5, h, half_z * 2.0), mat)
	if not open_east:
		_add_box_obstacle(Vector3(half_x, 0, 0), Vector3(1.5, h, half_z * 2.0), mat)
	_add_box_obstacle(Vector3(0, 0, half_z), Vector3(half_x * 2.0, h, 1.5), mat)
	_add_box_obstacle(Vector3(0, 0, -half_z), Vector3(half_x * 2.0, h, 1.5), mat)

# =====================================================================
# الفصل الأول: الميت الحي (المهام 1 - 3)
# =====================================================================

func _build_mission_1_port_road(sfx: SpySfx) -> void:
	_add_wet_asphalt_dock(58.0, 88.0, true)
	player_start = Vector3(0.0, 0.2, 34.0)
	player_yaw = 0.0

	var mat_wall := SpyModels.make_pbr_mat("m1_wall", "res://assets/build/Facade006_1K-JPG_Color.jpg", "res://assets/build/Facade006_1K-JPG_NormalGL.jpg", "", Vector3.ONE * 0.16, 0.72, 0.08, Color(0.80, 0.84, 0.90), true)
	_add_perimeter_walls(28.0, 41.0, 4.2, mat_wall, true)

	add_child(SpyModels.build_building(Vector3(-39, 0, -24), Vector3(18, 36, 18), "lit"))
	add_child(SpyModels.build_building(Vector3(-38, 0, 8), Vector3(16, 22, 18), "facade2"))
	add_child(SpyModels.build_building(Vector3(-38, 0, 30), Vector3(16, 16, 14), "facade1"))
	add_child(SpyModels.build_building(Vector3(-16, 0, -54), Vector3(22, 42, 16), "lit"))
	add_child(SpyModels.build_port_crane(Vector3(24.0, 0, -18.0), 0.0))
	add_child(SpyModels.build_cargo_ship(Vector3(44.0, -1.6, -4.0)))

	var wreck := SpyModels.build_car(Color(0.08, 0.08, 0.09), false, false)
	wreck.position = Vector3(-5.8, 0, 29.0)
	wreck.rotation_degrees.y = 28.0
	add_child(wreck)
	var fire_l := OmniLight3D.new()
	fire_l.position = Vector3(-5.8, 1.5, 29.0)
	fire_l.light_color = Color(1.0, 0.42, 0.10)
	fire_l.light_energy = 2.8
	fire_l.omni_range = 9.0
	add_child(fire_l)

	add_child(SpyModels.build_jersey_barrier(Vector3(-3.5, 0, 11.0), 3.4, 0.0))
	add_child(SpyModels.build_jersey_barrier(Vector3(0.5, 0, 11.0), 3.4, 8.0))
	add_child(SpyModels.build_checkpoint_gate(Vector3(14.5, 0, 12.0), 0.0))
	add_child(SpyModels.build_jersey_barrier(Vector3(-11.0, 0, -4.0), 3.6, 15.0))

	add_child(SpyModels.build_shipping_container(Vector3(-12, 0, 18), 8.5, Color(0.24, 0.42, 0.34), 0.0))
	add_child(SpyModels.build_shipping_container(Vector3(10, 0, 16), 9.0, Color(0.20, 0.34, 0.52), 90.0))
	add_child(SpyModels.build_shipping_container(Vector3(-15, 0, 2), 9.5, Color(0.46, 0.20, 0.18), 90.0))
	add_child(SpyModels.build_shipping_container(Vector3(4, 0, 2), 9.0, Color(0.24, 0.42, 0.34), 0.0))
	add_child(SpyModels.build_shipping_container(Vector3(18, 0, -4), 9.5, Color(0.20, 0.34, 0.52), 90.0))
	add_child(SpyModels.build_shipping_container(Vector3(-8, 0, -12), 8.5, Color(0.46, 0.20, 0.18), 0.0))
	add_child(SpyModels.build_shipping_container(Vector3(10, 0, -16), 8.5, Color(0.20, 0.34, 0.52), 0.0))
	add_child(SpyModels.build_shipping_container(Vector3(-18, 0, -24), 7.0, Color(0.24, 0.42, 0.34), 0.0))

	add_child(SpyModels.build_crate_and_barrels(Vector3(-5.0, 0, 21.5), 15.0))
	add_child(SpyModels.build_crate_and_barrels(Vector3(7.5, 0, 6.2), -35.0))
	add_child(SpyModels.build_crate_and_barrels(Vector3(-14.0, 0, -6.5), 90.0))

	var drop_car := SpyModels.build_car(Color(0.14, 0.30, 0.58), true, false)
	drop_car.position = Vector3(-11.5, 0, -17.5)
	drop_car.rotation_degrees.y = -35.0
	add_child(drop_car)
	add_child(SpyModels.build_real_truck(Vector3(13.5, 0, 7.0), 175.0, Color(0.14, 0.16, 0.18), true))

	_add_street_lamp(Vector3(-1, 0, 21), Color(1.0, 0.74, 0.38), 12.0, true)
	_add_street_lamp(Vector3(-10, 0, 6), Color(0.45, 0.80, 1.0), 11.5, true)
	_add_street_lamp(Vector3(12, 0, -8), Color(1.0, 0.74, 0.38), 12.0, true)
	_add_street_lamp(Vector3(-12, 0, -20), Color(0.45, 0.82, 1.0), 11.0, false)
	_add_street_lamp(Vector3(4, 0, -30), Color(1.0, 0.74, 0.38), 11.5, true)

	_spawn_guard([Vector3(-4, 0, 15), Vector3(6, 0, 15)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(-6, 0, -3), Vector3(-6, 0, 7)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(12, 0, -6), Vector3(2, 0, -6)], PI * 0.5, "merc", false, sfx)
	_spawn_guard([Vector3(-6, 0, -22), Vector3(6, 0, -22)], 0.0, "merc", false, sfx)

	_spawn_camera(Vector3(-8.5, 3.6, -13.5), 195.0, 0.65)
	_spawn_camera(Vector3(9.5, 3.6, -17.5), 150.0, 0.60)

	_add_interactable("id_bag", "استلام حقيبة هوية «يونس السالم»", Vector3(-13.2, 0, -19.2), Color(0.18, 0.88, 1.0), false, false)
	_add_extract_beacon(Vector3(2.0, 0, -35.5))

func _build_mission_2_warehouse_14(sfx: SpySfx) -> void:
	_add_wet_asphalt_dock(64.0, 86.0, true)
	player_start = Vector3(-18.0, 0.2, 33.0)
	player_yaw = -0.25

	var mat_wall := SpyModels.make_pbr_mat("m2_wall", "res://assets/build/Facade001_1K-JPG_Color.jpg", "res://assets/build/Facade001_1K-JPG_NormalGL.jpg", "", Vector3.ONE * 0.16, 0.72, 0.08, Color(0.80, 0.84, 0.90), true)
	var mat_metal := SpyModels.make_pbr_mat("m2_metal", "res://assets/metal/metal_plate_diff.jpg", "res://assets/metal/metal_plate_nor.jpg", "", Vector3.ONE * 0.32, 0.42, 0.48, Color(0.45, 0.52, 0.60), true)
	_add_perimeter_walls(31.0, 40.0, 4.5, mat_wall, true)

	add_child(SpyModels.build_building(Vector3(-44, 0, -14), Vector3(16, 32, 18), "lit"))
	add_child(SpyModels.build_building(Vector3(-12, 0, -54), Vector3(22, 38, 16), "lit"))
	add_child(SpyModels.build_port_crane(Vector3(28.0, 0, -12.0), 0.0))
	add_child(SpyModels.build_cargo_ship(Vector3(48.0, -1.6, 6.0)))

	_add_box_obstacle(Vector3(0, 0, -25), Vector3(14, 4.2, 1.0), mat_metal)
	_add_box_obstacle(Vector3(-7, 0, -18), Vector3(1.0, 4.2, 14), mat_metal)
	_add_box_obstacle(Vector3(7, 0, -18), Vector3(1.0, 4.2, 14), mat_metal)
	_add_box_obstacle(Vector3(-4.5, 0, -11), Vector3(5.0, 4.2, 1.0), mat_metal)
	_add_box_obstacle(Vector3(4.5, 0, -11), Vector3(5.0, 4.2, 1.0), mat_metal)

	add_child(SpyModels.build_checkpoint_gate(Vector3(-3.0, 0, 27.0), 0.0))
	add_child(SpyModels.build_jersey_barrier(Vector3(10.5, 0, 26.0), 3.6, -12.0))
	add_child(SpyModels.build_jersey_barrier(Vector3(-10.0, 0, -11.0), 3.4, 0.0))

	add_child(SpyModels.build_shipping_container(Vector3(-14, 0, 20), 9.0, Color(0.48, 0.24, 0.18), 0.0))
	add_child(SpyModels.build_shipping_container(Vector3(4, 0, 20), 9.0, Color(0.22, 0.36, 0.54), 0.0))
	add_child(SpyModels.build_shipping_container(Vector3(-20, 0, 6), 10.0, Color(0.26, 0.44, 0.36), 90.0))
	add_child(SpyModels.build_shipping_container(Vector3(-5, 0, 6), 8.0, Color(0.48, 0.24, 0.18), 0.0))
	add_child(SpyModels.build_shipping_container(Vector3(14, 0, 8), 9.0, Color(0.22, 0.36, 0.54), 0.0))
	add_child(SpyModels.build_shipping_container(Vector3(18, 0, -4), 10.0, Color(0.26, 0.44, 0.36), 90.0))
	add_child(SpyModels.build_shipping_container(Vector3(-18, 0, -12), 8.0, Color(0.22, 0.36, 0.54), 0.0))

	add_child(SpyModels.build_crate_and_barrels(Vector3(-9.0, 0, 25.0), 30.0))
	add_child(SpyModels.build_crate_and_barrels(Vector3(9.5, 0, 14.0), -20.0))

	var sec_car := SpyModels.build_car(Color(0.84, 0.87, 0.90), true, true)
	sec_car.position = Vector3(17.5, 0, 26.0)
	sec_car.rotation_degrees.y = 140.0
	add_child(sec_car)
	add_child(SpyModels.build_real_truck(Vector3(-23.0, 0, -24.0), 10.0, Color(0.22, 0.32, 0.42), false))

	_add_street_lamp(Vector3(-6, 0, 24), Color(1.0, 0.78, 0.44), 12.0, true)
	_add_street_lamp(Vector3(10, 0, 14), Color(0.45, 0.82, 1.0), 12.0, true)
	_add_street_lamp(Vector3(-12, 0, -2), Color(1.0, 0.78, 0.44), 11.5, false)
	_add_street_lamp(Vector3(0, 0, -16), Color(0.42, 0.86, 1.0), 10.5, true)
	_add_street_lamp(Vector3(21, 0, -22), Color(1.0, 0.78, 0.44), 11.5, true)

	_spawn_guard([Vector3(-8, 0, 14), Vector3(6, 0, 14)], 0.0, "guard", false, sfx)
	_spawn_guard([Vector3(-14, 0, 1), Vector3(-14, 0, 12)], 0.0, "guard", false, sfx)
	_spawn_guard([Vector3(11, 0, 1), Vector3(11, 0, -9), Vector3(2, 0, -7)], 0.0, "officer", true, sfx)
	_spawn_guard([Vector3(-4, 0, -19), Vector3(4, 0, -19)], 0.0, "guard", false, sfx)
	_spawn_guard([Vector3(18, 0, -18), Vector3(18, 0, -30)], 0.0, "guard", false, sfx)

	_spawn_camera(Vector3(0, 3.8, -10.2), 180.0, 0.72)
	_spawn_camera(Vector3(14.5, 3.8, 4.0), 220.0, 0.65)
	_spawn_camera(Vector3(-14.5, 3.8, -10.0), 140.0, 0.65)

	_add_interactable("ship_server", "اختراق خادم جدول السفن (بطاقة RFID)", Vector3(0.0, 0, -23.0), Color(0.98, 0.72, 0.18), true, true)
	_add_extract_beacon(Vector3(25.0, 0, -33.0))

func _build_mission_3_diplomatic_hotel(sfx: SpySfx) -> void:
	# فندق القصر الدبلوماسي — بهو رخامي ذهبي + غرفة صيانة للتنكّر + أجنحة VIP
	_add_marble_floor(54.0, 72.0, Color(0.62, 0.56, 0.46), 0.16)
	player_start = Vector3(-18.0, 0.2, 28.0)
	player_yaw = -0.35

	var mat_hotel := SpyModels.make_pbr_mat("m3_wall", "res://assets/build/Facade001_1K-JPG_Color.jpg", "res://assets/build/Facade001_1K-JPG_NormalGL.jpg", "", Vector3.ONE * 0.16, 0.52, 0.08, Color(0.86, 0.78, 0.64), true)
	var mat_gold := SpyModels.make_flat_mat("m3_gold", Color(0.76, 0.60, 0.28), 0.25, 0.72)
	var mat_wood := SpyModels.make_flat_mat("m3_wood", Color(0.28, 0.16, 0.10), 0.42, 0.1)
	_add_perimeter_walls(26.0, 35.0, 5.2, mat_hotel, false)

	# أعمدة بهو الفندق الفخم
	for px in [-10.0, 10.0]:
		for pz in [16.0, 2.0, -12.0]:
			_add_pillar(Vector3(px, 0, pz), 5.2, mat_gold, 0.58)

	# مكتب الاستقبال + قواطع الصالات + غرفة الصيانة (يسار) + الجناح الملكي (شمال)
	_add_box_obstacle(Vector3(0, 0, 14), Vector3(8.5, 1.15, 1.6), mat_wood)
	_add_box_obstacle(Vector3(-17, 0, 16), Vector3(1.0, 4.4, 12.0), mat_hotel) # جدار غرفة الصيانة
	_add_box_obstacle(Vector3(16, 0, 4), Vector3(1.0, 4.4, 14.0), mat_hotel)
	_add_box_obstacle(Vector3(-8, 0, -18), Vector3(12.0, 4.4, 1.0), mat_hotel)
	_add_box_obstacle(Vector3(10, 0, -18), Vector3(10.0, 4.4, 1.0), mat_hotel)
	_add_box_obstacle(Vector3(0, 0, -4), Vector3(6.5, 1.2, 2.6), mat_wood) # طاولة بوفيه للحفل

	# إضاءة سقف ذهبية دافئة للفندق
	_add_ceiling_light(Vector3(0, 0, 20), Color(1.0, 0.84, 0.54), 14.0, true)
	_add_ceiling_light(Vector3(0, 0, 2), Color(1.0, 0.84, 0.54), 14.0, true)
	_add_ceiling_light(Vector3(0, 0, -24), Color(1.0, 0.82, 0.48), 13.0, true)
	_add_ceiling_light(Vector3(-19, 0, 22), Color(0.55, 0.85, 1.0), 10.0, false)

	# زي التنكّر (فني صوتيات/أمن فندق) في غرفة الصيانة
	_add_disguise_spot("ارتداء زي فني الفندق (تنكّر)", Vector3(-22.0, 0, 21.0), Color(0.28, 0.34, 0.44))

	# حراس الفندق + الملحق الدبلوماسي (ضابط يحمل بطاقة RFID)
	_spawn_guard([Vector3(-6, 0, 10), Vector3(6, 0, 10)], 0.0, "guard", false, sfx)
	_spawn_guard([Vector3(8, 0, -2), Vector3(-6, 0, -2), Vector3(-6, 0, -12)], 0.0, "officer", true, sfx)
	_spawn_guard([Vector3(16, 0, -10), Vector3(16, 0, 12)], 0.0, "guard", false, sfx)
	_spawn_guard([Vector3(-12, 0, -24), Vector3(12, 0, -24)], 0.0, "guard", false, sfx)

	_spawn_camera(Vector3(-1.5, 4.2, -17.0), 180.0, 0.72)
	_spawn_camera(Vector3(14.5, 4.2, 11.0), 220.0, 0.65)

	_add_interactable("brokers_list", "نسخ «قائمة الوسطاء» من الجناح الملكي", Vector3(0.0, 0, -30.5), Color(1.0, 0.76, 0.22), true, true)
	_add_extract_beacon(Vector3(21.0, 0, 28.0))

# =====================================================================
# الفصل الثاني: العميل المزدوج (المهام 4 - 6)
# =====================================================================

func _build_mission_4_mizan_tower(sfx: SpySfx) -> void:
	# برج الميزان — الطابق 28: مكاتب زجاجية عصرية + أبراج مضيئة بالخارج + خادم التنصّت
	_add_marble_floor(56.0, 68.0, Color(0.28, 0.34, 0.44), 0.14)
	player_start = Vector3(0.0, 0.2, 28.0)
	player_yaw = 0.0

	var mat_office := SpyModels.make_pbr_mat("m4_off", "res://assets/build/Facade018A_1K-JPG_Color.jpg", "res://assets/build/Facade018A_1K-JPG_NormalGL.jpg", "res://assets/build/Facade018A_1K-JPG_Emission.jpg", Vector3.ONE * 0.16, 0.32, 0.35, Color(0.85, 0.90, 1.0), true)
	var mat_part := SpyModels.make_flat_mat("m4_part", Color(0.16, 0.20, 0.26), 0.35, 0.45)
	var mat_desk := SpyModels.make_flat_mat("m4_desk", Color(0.12, 0.14, 0.18), 0.28, 0.35)
	_add_perimeter_walls(27.0, 33.0, 4.8, mat_office, false)

	# قواطع المكاتب التنفيذية وطاولات الاجتماعات
	_add_box_obstacle(Vector3(-12, 0, 14), Vector3(14, 3.6, 0.6), mat_part)
	_add_box_obstacle(Vector3(12, 0, 14), Vector3(14, 3.6, 0.6), mat_part)
	_add_box_obstacle(Vector3(0, 0, 4), Vector3(9.0, 1.0, 3.2), mat_desk) # طاولة اجتماعات ضخمة
	_add_box_obstacle(Vector3(-16, 0, -4), Vector3(0.6, 3.6, 16.0), mat_part)
	_add_box_obstacle(Vector3(16, 0, -4), Vector3(0.6, 3.6, 16.0), mat_part)
	_add_box_obstacle(Vector3(-9, 0, -16), Vector3(12, 4.0, 0.7), mat_part)
	_add_box_obstacle(Vector3(9, 0, -16), Vector3(12, 4.0, 0.7), mat_part)

	_add_ceiling_light(Vector3(0, 0, 20), Color(0.48, 0.84, 1.0), 13.0, true)
	_add_ceiling_light(Vector3(-10, 0, 2), Color(0.48, 0.84, 1.0), 13.0, true)
	_add_ceiling_light(Vector3(10, 0, -4), Color(0.95, 0.74, 0.36), 13.0, true)
	_add_ceiling_light(Vector3(0, 0, -24), Color(0.32, 0.88, 1.0), 12.0, true)

	_add_disguise_spot("ارتداء زي مهندس الشبكات (تنكّر)", Vector3(-21.0, 0, 22.0), Color(0.24, 0.36, 0.50))

	_spawn_guard([Vector3(-10, 0, 10), Vector3(10, 0, 10)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(-10, 0, -8), Vector3(10, 0, -8)], 0.0, "officer", false, sfx)
	_spawn_guard([Vector3(20, 0, 8), Vector3(20, 0, -14)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(-18, 0, -10), Vector3(-18, 0, 8)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(-6, 0, -22), Vector3(6, 0, -22)], 0.0, "merc", false, sfx)

	_spawn_camera(Vector3(0, 4.0, -15.2), 180.0, 0.75)
	_spawn_camera(Vector3(-15.0, 4.0, 4.0), 90.0, 0.65)
	_spawn_camera(Vector3(15.0, 4.0, 4.0), -90.0, 0.65)

	_add_interactable("wiretap", "زرع شريحة التنصّت في خادم كمال", Vector3(0.0, 0, -29.0), Color(0.20, 0.92, 1.0), true, false)
	_add_extract_beacon(Vector3(21.0, 0, 27.0))

func _build_mission_5_container_pier(sfx: SpySfx) -> void:
	# رصيف الحاويات — الصفقة المميتة (عاصفة + كمين شاحنات + فرقة تصفية)
	_add_wet_asphalt_dock(64.0, 92.0, true)
	player_start = Vector3(-20.0, 0.2, 36.0)
	player_yaw = -0.3

	var mat_wall := SpyModels.make_pbr_mat("m5_wall", "res://assets/build/Facade006_1K-JPG_Color.jpg", "res://assets/build/Facade006_1K-JPG_NormalGL.jpg", "", Vector3.ONE * 0.16, 0.72, 0.08, Color(0.74, 0.78, 0.85), true)
	_add_perimeter_walls(31.0, 44.0, 4.5, mat_wall, true)

	add_child(SpyModels.build_port_crane(Vector3(26.0, 0, -24.0), 0.0))
	add_child(SpyModels.build_port_crane(Vector3(26.0, 0, 14.0), 0.0))
	add_child(SpyModels.build_cargo_ship(Vector3(48.0, -1.6, -8.0)))

	add_child(SpyModels.build_shipping_container(Vector3(-14, 0, 22), 9.0, Color(0.20, 0.34, 0.52), 0.0))
	add_child(SpyModels.build_shipping_container(Vector3(4, 0, 22), 9.0, Color(0.46, 0.20, 0.18), 0.0))
	add_child(SpyModels.build_shipping_container(Vector3(-18, 0, 4), 10.0, Color(0.24, 0.42, 0.34), 90.0))
	add_child(SpyModels.build_shipping_container(Vector3(0, 0, 6), 9.0, Color(0.20, 0.34, 0.52), 0.0))
	add_child(SpyModels.build_shipping_container(Vector3(16, 0, 2), 10.0, Color(0.46, 0.20, 0.18), 90.0))
	add_child(SpyModels.build_shipping_container(Vector3(-10, 0, -12), 9.5, Color(0.24, 0.42, 0.34), 0.0))
	add_child(SpyModels.build_shipping_container(Vector3(12, 0, -16), 9.5, Color(0.20, 0.34, 0.52), 0.0))

	add_child(SpyModels.build_real_truck(Vector3(-4.0, 0, -26.0), 90.0, Color(0.14, 0.15, 0.17), true))
	add_child(SpyModels.build_real_truck(Vector3(18.0, 0, 20.0), 180.0, Color(0.16, 0.18, 0.20), true))
	add_child(SpyModels.build_jersey_barrier(Vector3(-4.0, 0, 14.0), 4.0, 0.0))
	add_child(SpyModels.build_crate_and_barrels(Vector3(8.0, 0, -4.0), 25.0))

	_add_street_lamp(Vector3(-8, 0, 26), Color(1.0, 0.72, 0.36), 12.0, true)
	_add_street_lamp(Vector3(10, 0, 10), Color(0.45, 0.80, 1.0), 12.0, true)
	_add_street_lamp(Vector3(-6, 0, -18), Color(1.0, 0.68, 0.32), 12.0, true)
	_add_street_lamp(Vector3(16, 0, -32), Color(0.45, 0.82, 1.0), 11.0, true)

	_spawn_guard([Vector3(-8, 0, 16), Vector3(8, 0, 16)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(-12, 0, -4), Vector3(6, 0, -4)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(12, 0, -10), Vector3(12, 0, 10)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(-14, 0, -22), Vector3(6, 0, -22)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(14, 0, -28), Vector3(2, 0, -32)], 0.0, "merc", false, sfx)

	_spawn_camera(Vector3(-6.0, 3.8, -14.0), 180.0, 0.70)
	_add_interactable("cipher_box", "انتزاع حقيبة أجهزة التشفير قبل فرقة التصفية", Vector3(-6.0, 0, -29.0), Color(1.0, 0.56, 0.16), false, false)
	_add_extract_beacon(Vector3(24.0, 0, -36.0))

func _build_mission_6_safe_house(sfx: SpySfx) -> void:
	# البيت الآمن — سقوط العم: حي سكني محاصر وشقة الحاج منصور
	_add_wet_asphalt_dock(56.0, 74.0, false)
	player_start = Vector3(0.0, 0.2, 30.0)
	player_yaw = 0.0

	var mat_res := SpyModels.make_pbr_mat("m6_res", "res://assets/build/Facade001_1K-JPG_Color.jpg", "res://assets/build/Facade001_1K-JPG_NormalGL.jpg", "", Vector3.ONE * 0.16, 0.76, 0.05, Color(0.78, 0.76, 0.72), true)
	_add_perimeter_walls(27.0, 36.0, 5.0, mat_res, false)

	# مبانٍ سكنية تحيط بالساحة وشقة العم في الطرف الشمالي
	add_child(SpyModels.build_building(Vector3(-18, 0, 12), Vector3(14, 14, 14), "facade1"))
	add_child(SpyModels.build_building(Vector3(18, 0, 12), Vector3(14, 16, 14), "facade2"))
	add_child(SpyModels.build_building(Vector3(-18, 0, -10), Vector3(12, 12, 12), "facade2"))
	add_child(SpyModels.build_building(Vector3(18, 0, -10), Vector3(12, 14, 12), "facade1"))

	# شقة البيت الآمن المركزية (مفتوحة المدخل من الأمام والخلف)
	_add_box_obstacle(Vector3(-7, 0, -24), Vector3(1.0, 4.2, 12.0), mat_res)
	_add_box_obstacle(Vector3(7, 0, -24), Vector3(1.0, 4.2, 12.0), mat_res)
	_add_box_obstacle(Vector3(-4.5, 0, -18), Vector3(5.0, 4.2, 1.0), mat_res)
	_add_box_obstacle(Vector3(4.5, 0, -18), Vector3(5.0, 4.2, 1.0), mat_res)

	var c1 := SpyModels.build_car(Color(0.12, 0.13, 0.15), true, false)
	c1.position = Vector3(-6.0, 0, 20.0)
	c1.rotation_degrees.y = 160.0
	add_child(c1)
	var c2 := SpyModels.build_car(Color(0.18, 0.22, 0.28), false, false)
	c2.position = Vector3(7.0, 0, 4.0)
	c2.rotation_degrees.y = -20.0
	add_child(c2)
	add_child(SpyModels.build_jersey_barrier(Vector3(0.0, 0, 11.0), 4.0, 0.0))
	add_child(SpyModels.build_crate_and_barrels(Vector3(-6.5, 0, -4.0), 10.0))

	_add_street_lamp(Vector3(-4, 0, 22), Color(1.0, 0.72, 0.36), 12.0, true)
	_add_street_lamp(Vector3(6, 0, 2), Color(1.0, 0.72, 0.36), 12.0, true)
	_add_street_lamp(Vector3(0, 0, -16), Color(0.95, 0.42, 0.28), 11.0, true)

	_spawn_guard([Vector3(-6, 0, 14), Vector3(6, 0, 14)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(-8, 0, -2), Vector3(8, 0, -2)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(-5, 0, -14), Vector3(5, 0, -14)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(-4, 0, -26), Vector3(4, 0, -26)], 0.0, "merc", false, sfx)

	_add_interactable("emergency_key", "انتزاع مفتاح الطوارئ من مكتب الحاج منصور", Vector3(0.0, 0, -27.5), Color(0.95, 0.32, 0.28), false, false)
	_add_extract_beacon(Vector3(21.0, 0, -31.0))

# =====================================================================
# الفصل الثالث: المطارد (المهام 7 - 9)
# =====================================================================

func _build_mission_7_old_quarter(sfx: SpySfx) -> void:
	# الحي القديم تحت المطر — أزقة متشابكة، ممنوع القتل، هروب من وحدات رامي
	_add_wet_asphalt_dock(62.0, 84.0, false)
	player_start = Vector3(-20.0, 0.2, 34.0)
	player_yaw = -0.2

	var mat_old := SpyModels.make_pbr_mat("m7_old", "res://assets/build/Facade006_1K-JPG_Color.jpg", "res://assets/build/Facade006_1K-JPG_NormalGL.jpg", "", Vector3.ONE * 0.16, 0.80, 0.04, Color(0.72, 0.68, 0.62), true)
	_add_perimeter_walls(30.0, 41.0, 5.5, mat_old, false)

	# كتل مباني تشكل أزقة وممرات هروب متعددة
	add_child(SpyModels.build_building(Vector3(-12, 0, 18), Vector3(12, 12, 10), "facade1"))
	add_child(SpyModels.build_building(Vector3(12, 0, 18), Vector3(14, 14, 10), "facade2"))
	add_child(SpyModels.build_building(Vector3(0, 0, 2), Vector3(12, 13, 10), "facade1"))
	add_child(SpyModels.build_building(Vector3(-18, 0, -10), Vector3(10, 12, 12), "facade2"))
	add_child(SpyModels.build_building(Vector3(16, 0, -12), Vector3(12, 15, 12), "facade1"))
	add_child(SpyModels.build_building(Vector3(-4, 0, -24), Vector3(10, 12, 8), "facade2"))

	# سيارات دوريات الشرطة
	var p1 := SpyModels.build_car(Color(0.84, 0.87, 0.90), true, true)
	p1.position = Vector3(-2.0, 0, 26.0)
	p1.rotation_degrees.y = 90.0
	add_child(p1)
	var p2 := SpyModels.build_car(Color(0.84, 0.87, 0.90), true, true)
	p2.position = Vector3(6.0, 0, -16.0)
	p2.rotation_degrees.y = -45.0
	add_child(p2)
	add_child(SpyModels.build_checkpoint_gate(Vector3(-2.0, 0, 11.0), 0.0))
	add_child(SpyModels.build_crate_and_barrels(Vector3(-14.0, 0, 4.0), 0.0))

	_add_street_lamp(Vector3(-14, 0, 28), Color(1.0, 0.74, 0.38), 11.5, true)
	_add_street_lamp(Vector3(0, 0, 12), Color(0.32, 0.68, 1.0), 11.5, true)
	_add_street_lamp(Vector3(12, 0, -4), Color(1.0, 0.74, 0.38), 11.5, true)
	_add_street_lamp(Vector3(-12, 0, -28), Color(0.32, 0.72, 1.0), 11.5, true)

	_spawn_guard([Vector3(-6, 0, 10), Vector3(8, 0, 10)], 0.0, "guard", false, sfx)
	_spawn_guard([Vector3(-10, 0, -4), Vector3(-10, 0, 8)], 0.0, "guard", false, sfx)
	_spawn_guard([Vector3(8, 0, -4), Vector3(8, 0, 8)], 0.0, "guard", false, sfx)
	_spawn_guard([Vector3(-8, 0, -18), Vector3(8, 0, -18)], 0.0, "officer", false, sfx)
	_spawn_guard([Vector3(6, 0, -32), Vector3(-12, 0, -32)], 0.0, "guard", false, sfx)

	_spawn_camera(Vector3(0, 3.8, -3.5), 180.0, 0.70)
	_add_interactable("jam_tower", "تعطيل برج التتبع لفك ملاحقة هاتفك", Vector3(4.0, 0, -12.0), Color(0.22, 0.88, 1.0), true, false)
	_add_extract_beacon(Vector3(22.0, 0, -35.0))

func _build_mission_8_train_yard(sfx: SpySfx) -> void:
	# محطة القطارات المهجورة — عربات قطار طويلة وسط ضباب كثيف
	_add_wet_asphalt_dock(62.0, 88.0, false)
	player_start = Vector3(0.0, 0.2, 36.0)
	player_yaw = 0.0

	var mat_yard := SpyModels.make_pbr_mat("m8_wall", "res://assets/build/Facade006_1K-JPG_Color.jpg", "res://assets/build/Facade006_1K-JPG_NormalGL.jpg", "", Vector3.ONE * 0.16, 0.78, 0.08, Color(0.68, 0.72, 0.78), true)
	_add_perimeter_walls(30.0, 43.0, 5.0, mat_yard, false)

	# صفوف عربات القطارات المتوقفة
	add_child(SpyModels.build_train_car(Vector3(-14, 0, 18), 16.0, Color(0.24, 0.30, 0.38), 0.0))
	add_child(SpyModels.build_train_car(Vector3(-14, 0, -2), 16.0, Color(0.34, 0.24, 0.22), 0.0))
	add_child(SpyModels.build_train_car(Vector3(-14, 0, -22), 15.0, Color(0.24, 0.30, 0.38), 0.0))
	add_child(SpyModels.build_train_car(Vector3(12, 0, 14), 16.0, Color(0.22, 0.34, 0.32), 0.0))
	add_child(SpyModels.build_train_car(Vector3(12, 0, -8), 16.0, Color(0.24, 0.30, 0.38), 0.0))
	add_child(SpyModels.build_train_car(Vector3(0, 0, -28), 14.0, Color(0.36, 0.22, 0.20), 90.0))

	add_child(SpyModels.build_crate_and_barrels(Vector3(-4.0, 0, 20.0), 12.0))
	add_child(SpyModels.build_crate_and_barrels(Vector3(4.0, 0, 2.0), -25.0))
	add_child(SpyModels.build_jersey_barrier(Vector3(0.0, 0, 10.0), 4.0, 0.0))

	_add_street_lamp(Vector3(-4, 0, 26), Color(1.0, 0.76, 0.40), 12.0, true)
	_add_street_lamp(Vector3(4, 0, 6), Color(0.45, 0.80, 1.0), 12.0, true)
	_add_street_lamp(Vector3(-4, 0, -14), Color(1.0, 0.76, 0.40), 12.0, true)
	_add_street_lamp(Vector3(14, 0, -30), Color(0.45, 0.80, 1.0), 11.5, true)

	_spawn_guard([Vector3(-6, 0, 14), Vector3(4, 0, 14)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(-6, 0, -6), Vector3(-6, 0, 8)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(4, 0, -14), Vector3(4, 0, 0)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(-18, 0, -12), Vector3(-18, 0, 8)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(20, 0, -16), Vector3(20, 0, 4)], 0.0, "merc", false, sfx)

	_add_interactable("bank_disk", "استلام قرص التحويلات البنكية من العربة 4", Vector3(-6.5, 0, -21.0), Color(0.76, 0.50, 0.98), false, false)
	_add_extract_beacon(Vector3(-22.0, 0, -36.0))

func _build_mission_9_coastal_clinic(sfx: SpySfx) -> void:
	# المصحّة الساحلية الخاصة — مبنى طبي أبيض/رمادي فوق الجرف البحري
	_add_wet_asphalt_dock(60.0, 80.0, true)
	player_start = Vector3(-18.0, 0.2, 32.0)
	player_yaw = -0.25

	var mat_cln := SpyModels.make_flat_mat("m9_clinic", Color(0.76, 0.80, 0.84), 0.55, 0.06)
	var mat_trim := SpyModels.make_flat_mat("m9_trim", Color(0.18, 0.42, 0.54), 0.35, 0.25)
	_add_perimeter_walls(29.0, 39.0, 4.5, mat_cln, true)

	# جناح المصحّة الشمالي + بوابة الأمن + سيارة إسعاف/أمن
	_add_box_obstacle(Vector3(0, 0, -28), Vector3(20, 4.8, 1.0), mat_cln)
	_add_box_obstacle(Vector3(-10, 0, -18), Vector3(1.0, 4.8, 20), mat_cln)
	_add_box_obstacle(Vector3(10, 0, -18), Vector3(1.0, 4.8, 20), mat_cln)
	_add_box_obstacle(Vector3(-6.5, 0, -8), Vector3(7.0, 4.8, 1.0), mat_cln)
	_add_box_obstacle(Vector3(6.5, 0, -8), Vector3(7.0, 4.8, 1.0), mat_cln)
	_add_box_obstacle(Vector3(0, 0, -8), Vector3(20.5, 0.45, 1.2), mat_trim) # إفريز طبي أزرق

	# حديقة وأسوار داخلية
	add_child(SpyModels.build_jersey_barrier(Vector3(-8.0, 0, 14.0), 4.0, 0.0))
	add_child(SpyModels.build_checkpoint_gate(Vector3(6.0, 0, 14.0), 0.0))
	add_child(SpyModels.build_crate_and_barrels(Vector3(-18.0, 0, 6.0), 0.0))
	var amb := SpyModels.build_car(Color(0.90, 0.92, 0.94), true, true)
	amb.position = Vector3(14.0, 0, 24.0)
	amb.rotation_degrees.y = 160.0
	add_child(amb)

	_add_street_lamp(Vector3(-10, 0, 22), Color(0.55, 0.88, 1.0), 12.0, true)
	_add_street_lamp(Vector3(10, 0, 8), Color(0.55, 0.88, 1.0), 12.0, true)
	_add_street_lamp(Vector3(0, 0, -16), Color(0.85, 0.95, 1.0), 12.0, true)

	_add_disguise_spot("ارتداء زي حارس المصحّة (تنكّر)", Vector3(-22.0, 0, 20.0), Color(0.45, 0.56, 0.66))

	_spawn_guard([Vector3(-8, 0, 8), Vector3(8, 0, 8)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(14, 0, -4), Vector3(14, 0, -22)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(-4, 0, -2), Vector3(6, 0, -2)], 0.0, "officer", true, sfx)
	_spawn_guard([Vector3(-6, 0, -18), Vector3(6, 0, -18)], 0.0, "merc", false, sfx)

	_spawn_camera(Vector3(0, 4.0, -7.2), 180.0, 0.72)
	_spawn_camera(Vector3(-11.0, 4.0, 6.0), 120.0, 0.65)

	_add_interactable("clinic_laptop", "تحرير شقيق ندى وأخذ لابتوب التشفير (RFID)", Vector3(0.0, 0, -24.5), Color(0.24, 0.92, 0.68), true, true)
	_add_extract_beacon(Vector3(24.0, 0, -32.0))

# =====================================================================
# الفصل الرابع: الملف الصفر (المهام 10 - 12)
# =====================================================================

func _build_mission_10_intel_hq(sfx: SpySfx) -> void:
	# مبنى إدارة الرصد — التسلل العكسي داخل مقر جهازك نفسه!
	_add_marble_floor(58.0, 74.0, Color(0.22, 0.28, 0.38), 0.14)
	player_start = Vector3(-18.0, 0.2, 30.0)
	player_yaw = -0.3

	var mat_hq := SpyModels.make_pbr_mat("m10_hq", "res://assets/build/Facade018A_1K-JPG_Color.jpg", "res://assets/build/Facade018A_1K-JPG_NormalGL.jpg", "res://assets/build/Facade018A_1K-JPG_Emission.jpg", Vector3.ONE * 0.16, 0.34, 0.32, Color(0.76, 0.84, 0.96), true)
	var mat_in := SpyModels.make_flat_mat("m10_in", Color(0.14, 0.19, 0.26), 0.38, 0.45)
	_add_perimeter_walls(28.0, 36.0, 4.8, mat_hq, false)

	for px in [-10.0, 10.0]:
		for pz in [16.0, 0.0, -14.0]:
			_add_pillar(Vector3(px, 0, pz), 4.8, mat_in, 0.55)

	_add_box_obstacle(Vector3(-14, 0, 18), Vector3(12, 4.0, 0.7), mat_in)
	_add_box_obstacle(Vector3(14, 0, 18), Vector3(12, 4.0, 0.7), mat_in)
	_add_box_obstacle(Vector3(0, 0, 6), Vector3(12, 3.8, 0.7), mat_in)
	_add_box_obstacle(Vector3(-12, 0, -18), Vector3(16, 4.2, 0.8), mat_in)
	_add_box_obstacle(Vector3(12, 0, -18), Vector3(16, 4.2, 0.8), mat_in)

	_add_ceiling_light(Vector3(0, 0, 24), Color(0.38, 0.82, 1.0), 14.0, true)
	_add_ceiling_light(Vector3(0, 0, 0), Color(0.38, 0.82, 1.0), 14.0, true)
	_add_ceiling_light(Vector3(0, 0, -26), Color(0.96, 0.72, 0.24), 13.0, true)

	_add_disguise_spot("ارتداء زي ضابط أمن الشعبة 4 (تنكّر)", Vector3(-22.0, 0, 24.0), Color(0.24, 0.38, 0.58))

	_spawn_guard([Vector3(-8, 0, 12), Vector3(8, 0, 12)], 0.0, "guard", false, sfx)
	_spawn_guard([Vector3(-14, 0, -4), Vector3(14, 0, -4)], 0.0, "officer", true, sfx)
	_spawn_guard([Vector3(18, 0, 10), Vector3(18, 0, -12)], 0.0, "guard", false, sfx)
	_spawn_guard([Vector3(-18, 0, -12), Vector3(-18, 0, 10)], 0.0, "guard", false, sfx)
	_spawn_guard([Vector3(-8, 0, -24), Vector3(8, 0, -24)], 0.0, "guard", false, sfx)

	_spawn_camera(Vector3(0, 4.2, -17.2), 180.0, 0.78)
	_spawn_camera(Vector3(-10.0, 4.2, 17.2), 180.0, 0.65)
	_spawn_camera(Vector3(10.0, 4.2, 17.2), 180.0, 0.65)

	_add_interactable("file_zero", "انتزاع «الملف الصفر» الأصلي من مكتب اللواء نديم (RFID)", Vector3(0.0, 0, -31.0), Color(0.18, 0.90, 1.0), true, true)
	_add_extract_beacon(Vector3(22.0, 0, 29.0))

func _build_mission_11_cargo_airport(sfx: SpySfx) -> void:
	# مطار الشحن الليلي — طائرة كمال الشهابي + حظائر الطائرات
	_add_wet_asphalt_dock(72.0, 92.0, false)
	player_start = Vector3(-22.0, 0.2, 38.0)
	player_yaw = -0.3

	var mat_hng := SpyModels.make_pbr_mat("m11_hng", "res://assets/metal/metal_plate_diff.jpg", "res://assets/metal/metal_plate_nor.jpg", "", Vector3.ONE * 0.25, 0.45, 0.55, Color(0.42, 0.46, 0.52), true)
	_add_perimeter_walls(35.0, 45.0, 4.8, mat_hng, false)

	# طائرة الشحن الخاصة لكمال الشهابي في شمال المدرج!
	add_child(SpyModels.build_cargo_plane(Vector3(4.0, 0.0, -24.0), -18.0))

	# حظائر ومباني المطار + حاويات شحن جوية + شاحنة وقود
	add_child(SpyModels.build_building(Vector3(-24, 0, 6), Vector3(14, 10, 22), "facade2"))
	add_child(SpyModels.build_building(Vector3(25, 0, 14), Vector3(12, 16, 16), "lit"))
	add_child(SpyModels.build_shipping_container(Vector3(-6, 0, 18), 8.5, Color(0.22, 0.36, 0.54), 0.0))
	add_child(SpyModels.build_shipping_container(Vector3(12, 0, 4), 8.5, Color(0.46, 0.20, 0.18), 90.0))
	add_child(SpyModels.build_real_truck(Vector3(-8.0, 0, -6.0), 110.0, Color(0.22, 0.24, 0.28), true))
	add_child(SpyModels.build_jersey_barrier(Vector3(4.0, 0, 22.0), 4.2, 0.0))
	add_child(SpyModels.build_crate_and_barrels(Vector3(-12.0, 0, 24.0), 20.0))

	_add_street_lamp(Vector3(-10, 0, 28), Color(1.0, 0.78, 0.40), 13.0, true)
	_add_street_lamp(Vector3(10, 0, 12), Color(0.45, 0.82, 1.0), 13.0, true)
	_add_street_lamp(Vector3(-8, 0, -14), Color(1.0, 0.74, 0.36), 13.0, true)
	_add_street_lamp(Vector3(16, 0, -28), Color(0.45, 0.82, 1.0), 13.0, true)

	_spawn_guard([Vector3(-8, 0, 12), Vector3(8, 0, 12)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(-12, 0, -2), Vector3(6, 0, -2)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(16, 0, -8), Vector3(16, 0, 8)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(-6, 0, -18), Vector3(12, 0, -18)], 0.0, "officer", false, sfx)
	_spawn_guard([Vector3(-12, 0, -32), Vector3(6, 0, -36)], 0.0, "merc", false, sfx)

	_spawn_camera(Vector3(-16.0, 4.2, 16.0), 110.0, 0.65)
	_spawn_camera(Vector3(18.0, 4.2, -16.0), 220.0, 0.65)

	_add_interactable("plane_nav", "تعطيل إقلاع طائرة كمال وانتزاع موقع الصفدي", Vector3(-1.5, 0, -15.5), Color(1.0, 0.65, 0.16), false, false)
	_add_extract_beacon(Vector3(26.0, 0, -38.0))

func _build_mission_12_coastal_palace(sfx: SpySfx) -> void:
	# القصر الساحلي — الساعة الصفر (المواجهة الأخيرة مع المستشار عادل الصفدي)
	_add_wet_asphalt_dock(66.0, 90.0, true)
	player_start = Vector3(0.0, 0.2, 37.0)
	player_yaw = 0.0

	var mat_pal := SpyModels.make_pbr_mat("m12_pal", "res://assets/build/Facade001_1K-JPG_Color.jpg", "res://assets/build/Facade001_1K-JPG_NormalGL.jpg", "", Vector3.ONE * 0.16, 0.56, 0.08, Color(0.86, 0.80, 0.70), true)
	var mat_gold := SpyModels.make_flat_mat("m12_gold", Color(0.76, 0.62, 0.30), 0.26, 0.72)
	_add_perimeter_walls(32.0, 44.0, 5.0, mat_pal, true)

	# واجهة القصر الساحلي وأعمدته الرخامية وغرفة المراقبة المركزية
	for px in [-12.0, -4.0, 4.0, 12.0]:
		_add_pillar(Vector3(px, 0, -8.0), 5.8, mat_gold, 0.62)
	_add_box_obstacle(Vector3(0, 0, -32), Vector3(26, 5.8, 1.4), mat_pal)
	_add_box_obstacle(Vector3(-13, 0, -20), Vector3(1.4, 5.8, 24), mat_pal)
	_add_box_obstacle(Vector3(13, 0, -20), Vector3(1.4, 5.8, 24), mat_pal)
	_add_box_obstacle(Vector3(-8.5, 0, -10), Vector3(9.0, 5.8, 1.2), mat_pal)
	_add_box_obstacle(Vector3(8.5, 0, -10), Vector3(9.0, 5.8, 1.2), mat_pal)

	# بوابات وحديقة وحواجز حراسة القصر
	add_child(SpyModels.build_checkpoint_gate(Vector3(0.0, 0, 24.0), 0.0))
	add_child(SpyModels.build_jersey_barrier(Vector3(-12.0, 0, 14.0), 4.0, 15.0))
	add_child(SpyModels.build_jersey_barrier(Vector3(12.0, 0, 14.0), 4.0, -15.0))
	var vip_car := SpyModels.build_car(Color(0.06, 0.07, 0.09), true, false)
	vip_car.position = Vector3(-16.0, 0, 2.0)
	vip_car.rotation_degrees.y = -25.0
	add_child(vip_car)
	var vip_car2 := SpyModels.build_car(Color(0.06, 0.07, 0.09), true, false)
	vip_car2.position = Vector3(16.0, 0, 4.0)
	vip_car2.rotation_degrees.y = 25.0
	add_child(vip_car2)
	add_child(SpyModels.build_crate_and_barrels(Vector3(-22.0, 0, -12.0), 10.0))

	_add_street_lamp(Vector3(-10, 0, 26), Color(1.0, 0.78, 0.42), 13.0, true)
	_add_street_lamp(Vector3(10, 0, 10), Color(1.0, 0.78, 0.42), 13.0, true)
	_add_street_lamp(Vector3(0, 0, -6), Color(1.0, 0.80, 0.46), 13.0, true)
	_add_street_lamp(Vector3(0, 0, -24), Color(1.0, 0.34, 0.28), 13.0, true)

	_spawn_guard([Vector3(-8, 0, 18), Vector3(8, 0, 18)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(-14, 0, 6), Vector3(-2, 0, 6)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(14, 0, 6), Vector3(2, 0, 6)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(-8, 0, -2), Vector3(8, 0, -2)], 0.0, "officer", true, sfx)
	_spawn_guard([Vector3(-8, 0, -18), Vector3(8, 0, -18)], 0.0, "merc", false, sfx)
	_spawn_guard([Vector3(0, 0, -25), Vector3(6, 0, -25)], 0.0, "merc", false, sfx)

	_spawn_camera(Vector3(0, 4.4, -9.2), 180.0, 0.78)
	_spawn_camera(Vector3(-16.0, 4.2, 12.0), 140.0, 0.65)
	_spawn_camera(Vector3(16.0, 4.2, 12.0), 220.0, 0.65)

	_add_interactable("safadi_terminal", "إيقاف بثّ «ملف الفضائح» ومواجهة عادل الصفدي (RFID)", Vector3(0.0, 0, -29.0), Color(1.0, 0.24, 0.22), true, true)
	_add_extract_beacon(Vector3(24.0, 0, -36.0))

func compute_light_exposure(pos: Vector3, is_crouching: bool) -> float:
	var val := 0.14
	for ls in light_sources:
		var d := pos.distance_to(ls["pos"])
		var r: float = ls["radius"]
		if d < r:
			val = maxf(val, 1.0 - (d / r) * 0.85)
	if is_crouching:
		val *= 0.72
	return clampf(val, 0.08, 1.0)
