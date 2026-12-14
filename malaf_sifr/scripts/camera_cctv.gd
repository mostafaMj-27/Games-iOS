class_name SpyCamera
extends Node3D

signal camera_spotted_player(cam: SpyCamera, player_pos: Vector3)

var base_yaw: float = 0.0
var sweep_angle: float = 0.75
var sweep_speed: float = 0.75
var view_range: float = 13.5

var time_acc: float = 0.0
var jammed_timer: float = 0.0
var alert_level: float = 0.0

var head: Node3D
var aim_node: Node3D
var beam: MeshInstance3D
var led: MeshInstance3D

func _ready() -> void:
	var mount := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(0.24, 0.24, 0.36)
	mount.mesh = mm
	mount.material_override = SpyModels.make_flat_mat("cam_mount", Color(0.14, 0.16, 0.19), 0.45, 0.55)
	add_child(mount)

	head = Node3D.new()
	head.position = Vector3(0, -0.14, -0.18)
	add_child(head)

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.18, 0.44)
	body.mesh = bm
	body.material_override = SpyModels.make_flat_mat("cam_body", Color(0.18, 0.20, 0.23), 0.32, 0.62)
	head.add_child(body)

	led = MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.05
	lm.height = 0.10
	led.mesh = lm
	led.position = Vector3(0, 0.02, -0.24)
	head.add_child(led)

	# عقدة توجيه خفيفة بدون SpotLight3D إضافي لضمان 60 FPS على الموبايل
	aim_node = Node3D.new()
	aim_node.position = Vector3(0, 0, -0.25)
	aim_node.rotation_degrees.x = -24.0
	head.add_child(aim_node)

	beam = SpyModels.build_light_beam(0.08, 2.35, 8.8, Color(0.20, 0.94, 0.48, 0.18))
	beam.rotation_degrees.x = 90.0
	beam.position = Vector3(0, 0, -4.5)
	aim_node.add_child(beam)

func setup_camera(pos: Vector3, yaw_rad: float, sweep: float = 0.7, speed: float = 0.7) -> void:
	global_position = pos
	base_yaw = yaw_rad
	sweep_angle = sweep
	sweep_speed = speed
	rotation.y = base_yaw

func jam(duration: float = 15.0) -> void:
	jammed_timer = maxf(jammed_timer, duration)
	alert_level = 0.0

func tick_camera(delta: float, player: SpyPlayer) -> void:
	var bm := beam.material_override as ShaderMaterial
	if jammed_timer > 0.0:
		jammed_timer -= delta
		var blink := int(jammed_timer * 6.0) % 2 == 0
		if bm: bm.set_shader_parameter("beam_color", Color(0.18, 0.70, 1.0, 0.14 if blink else 0.02))
		led.material_override = SpyModels.make_flat_mat("cam_jam", Color(0.2, 0.7, 1.0), 0.2, 0.0, Color(0.2, 0.7, 1.0), 3.0)
		return

	time_acc += delta * sweep_speed
	head.rotation.y = sin(time_acc) * sweep_angle

	var sees := _check_player(player)
	if sees:
		alert_level = minf(1.0, alert_level + delta * 0.95)
		if alert_level >= 1.0:
			camera_spotted_player.emit(self, player.global_position)
	else:
		alert_level = maxf(0.0, alert_level - delta * 0.45)

	if alert_level > 0.85:
		if bm: bm.set_shader_parameter("beam_color", Color(1.0, 0.18, 0.16, 0.28))
		led.material_override = SpyModels.make_flat_mat("cam_red", Color(1.0, 0.15, 0.15), 0.2, 0.0, Color(1.0, 0.15, 0.15), 4.5)
	elif alert_level > 0.15:
		if bm: bm.set_shader_parameter("beam_color", Color(1.0, 0.78, 0.18, 0.22))
		led.material_override = SpyModels.make_flat_mat("cam_amb", Color(1.0, 0.76, 0.18), 0.2, 0.0, Color(1.0, 0.76, 0.18), 3.5)
	else:
		if bm: bm.set_shader_parameter("beam_color", Color(0.20, 0.94, 0.48, 0.16))
		led.material_override = SpyModels.make_flat_mat("cam_grn", Color(0.22, 0.92, 0.46), 0.2, 0.0, Color(0.22, 0.92, 0.46), 2.8)

func _check_player(player: SpyPlayer) -> bool:
	var origin := aim_node.global_position
	var target := player.global_position + Vector3(0, 0.85 if player.is_crouching else 1.35, 0)
	var to_p := target - origin
	var dist := to_p.length()
	if dist > view_range:
		return false
	var fwd := -aim_node.global_transform.basis.z.normalized()
	if fwd.dot(to_p / maxf(0.001, dist)) < 0.76:
		return false
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, target, 1)
	return space.intersect_ray(q).is_empty()
