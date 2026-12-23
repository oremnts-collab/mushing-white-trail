extends Node3D

const LANES := [-2.4, 0.0, 2.4]
const TRACK_LENGTH := 90.0
const SEGMENT_COUNT := 18

var lane := 1
var target_x := 0.0
var speed := 13.0
var distance := 0.0
var swipe_start := Vector2.ZERO
var track_segments: Array[Node3D] = []
var sled: Node3D
var camera: Camera3D
var distance_label: Label
var hint_label: Label

func _ready() -> void:
	_build_world()
	_build_sled()
	_build_hud()
	_spawn_track()
	_update_lane_target()

func _process(delta: float) -> void:
	distance += speed * delta
	if is_instance_valid(sled):
		sled.position.x = lerp(sled.position.x, target_x, 1.0 - exp(-9.0 * delta))
		sled.position.y = 0.16 + sin(distance * 0.9) * 0.035
		sled.rotation.z = clamp((target_x - sled.position.x) * -0.08, -0.12, 0.12)
		sled.position.z -= speed * delta
		if sled.position.z < -6.0:
			sled.position.z = 3.0
	_update_track(delta)
	if is_instance_valid(distance_label):
		distance_label.text = "%05d m" % int(distance)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			swipe_start = event.position
		else:
			_handle_swipe(event.position - swipe_start)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			swipe_start = event.position
		else:
			_handle_swipe(event.position - swipe_start)
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_LEFT or event.keycode == KEY_A:
			_change_lane(-1)
		elif event.keycode == KEY_RIGHT or event.keycode == KEY_D:
			_change_lane(1)

func _handle_swipe(delta: Vector2) -> void:
	if absf(delta.x) > 36.0 and absf(delta.x) > absf(delta.y) * 1.15:
		_change_lane(1 if delta.x > 0.0 else -1)

func _change_lane(direction: int) -> void:
	lane = clampi(lane + direction, 0, 2)
	_update_lane_target()

func _update_lane_target() -> void:
	target_x = LANES[lane]

func _build_world() -> void:
	var world_env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.12, 0.27, 0.43)
	sky_mat.sky_horizon_color = Color(0.72, 0.84, 0.91)
	sky_mat.ground_bottom_color = Color(0.16, 0.25, 0.31)
	sky_mat.ground_horizon_color = Color(0.72, 0.84, 0.91)
	sky.sky_material = sky_mat
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.82, 0.94)
	environment.ambient_light_energy = 0.8
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.72, 0.84, 0.91)
	environment.fog_density = 0.012
	world_env.environment = environment
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sun.light_color = Color(1.0, 0.86, 0.69)
	sun.light_energy = 1.25
	add_child(sun)

	camera = Camera3D.new()
	camera.position = Vector3(0.0, 5.2, 10.5)
	camera.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
	camera.fov = 66.0
	add_child(camera)
	camera.current = true

	var ground := _make_box(Vector3(40.0, 0.25, 120.0), Vector3(0.0, -0.35, -45.0), Color(0.78, 0.88, 0.91))
	add_child(ground)

func _build_sled() -> void:
	sled = Node3D.new()
	sled.position = Vector3(0.0, 0.15, 2.0)
	add_child(sled)

	_add_box_to(sled, Vector3(1.25, 0.22, 1.75), Vector3(0.0, 0.28, 0.0), Color(0.36, 0.19, 0.11))
	_add_box_to(sled, Vector3(1.05, 0.1, 1.55), Vector3(0.0, 0.43, -0.05), Color(0.67, 0.37, 0.17))
	for side in [-1.0, 1.0]:
		_add_box_to(sled, Vector3(0.1, 0.1, 2.2), Vector3(side * 0.53, 0.04, 0.05), Color(0.12, 0.13, 0.15))
		_add_box_to(sled, Vector3(0.09, 0.48, 0.09), Vector3(side * 0.48, 0.65, 0.42), Color(0.3, 0.18, 0.12))
	_build_dog(sled, Vector3(-0.43, 0.05, -1.05), Color(0.82, 0.78, 0.68))
	_build_dog(sled, Vector3(0.43, 0.05, -1.05), Color(0.72, 0.79, 0.84))

func _build_dog(parent: Node3D, at: Vector3, coat: Color) -> void:
	var dog := Node3D.new()
	dog.position = at
	parent.add_child(dog)
	_add_sphere_to(dog, Vector3(0.0, 0.45, 0.0), Vector3(0.32, 0.28, 0.48), coat)
	_add_sphere_to(dog, Vector3(0.0, 0.62, -0.38), Vector3(0.24, 0.24, 0.24), coat)
	for side in [-1.0, 1.0]:
		_add_cone_to(dog, Vector3(side * 0.14, 0.9, -0.42), Vector3(0.09, 0.22, 0.09), Color(0.42, 0.31, 0.27))
		_add_box_to(dog, Vector3(0.11, 0.34, 0.12), Vector3(side * 0.17, 0.22, -0.05), coat)
	_add_sphere_to(dog, Vector3(0.0, 0.59, -0.59), Vector3(0.07, 0.06, 0.07), Color(0.12, 0.12, 0.14))

func _spawn_track() -> void:
	for i in range(SEGMENT_COUNT):
		var segment := Node3D.new()
		segment.position.z = -float(i) * 5.0
		add_child(segment)
		track_segments.append(segment)
		_add_box_to(segment, Vector3(10.0, 0.12, 5.1), Vector3(0.0, -0.18, 0.0), Color(0.88, 0.93, 0.94))
		for side in [-1.0, 1.0]:
			_add_tree(segment, Vector3(side * randf_range(5.5, 9.0), 0.0, randf_range(-2.2, 2.2)))

func _update_track(delta: float) -> void:
	for segment in track_segments:
		segment.position.z += speed * delta
		if segment.position.z > 8.0:
			segment.position.z -= float(SEGMENT_COUNT) * 5.0
			for child in segment.get_children():
				if child is Node3D and child.name.begins_with("Tree"):
					child.queue_free()
			for side in [-1.0, 1.0]:
				_add_tree(segment, Vector3(side * randf_range(5.5, 9.0), 0.0, randf_range(-2.2, 2.2)))

func _add_tree(parent: Node3D, at: Vector3) -> void:
	var tree := Node3D.new()
	tree.name = "Tree"
	tree.position = at
	parent.add_child(tree)
	var trunk_mat := _material(Color(0.28, 0.19, 0.15))
	var leaf_mat := _material(Color(0.12, 0.31, 0.29))
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.12
	trunk_mesh.bottom_radius = 0.2
	trunk_mesh.height = 1.4
	trunk.mesh = trunk_mesh
	trunk.material_override = trunk_mat
	trunk.position.y = 0.7
	tree.add_child(trunk)
	for layer in range(3):
		var crown := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.95 - float(layer) * 0.2
		cone.height = 1.5
		crown.mesh = cone
		crown.material_override = leaf_mat
		crown.position.y = 1.5 + float(layer) * 0.68
		tree.add_child(crown)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 22)
	panel.add_theme_stylebox_override("panel", _panel_style())
	layer.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	margin.add_child(box)
	var title := Label.new()
	title.text = "MUSHING  /  WHITE TRAIL"
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(0.85, 0.94, 0.98))
	box.add_child(title)
	distance_label = Label.new()
	distance_label.text = "00000 m"
	distance_label.add_theme_font_size_override("font_size", 26)
	distance_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.58))
	box.add_child(distance_label)
	hint_label = Label.new()
	hint_label.text = "SWIPE LEFT / RIGHT TO STEER"
	hint_label.position = Vector2(0, 0)
	hint_label.add_theme_font_size_override("font_size", 13)
	hint_label.add_theme_color_override("font_color", Color(0.9, 0.95, 0.98))
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.anchor_left = 0.0
	hint_label.anchor_right = 1.0
	hint_label.anchor_top = 1.0
	hint_label.anchor_bottom = 1.0
	hint_label.offset_left = 10
	hint_label.offset_right = -10
	hint_label.offset_top = -76
	hint_label.offset_bottom = -42
	layer.add_child(hint_label)

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.075, 0.11, 0.78)
	style.border_color = Color(0.75, 0.88, 0.95, 0.3)
	style.set_border_width_all(1)
	style.set_corner_radius_all(16)
	return style

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	return material

func _make_box(size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.position = at
	mesh_instance.material_override = _material(color)
	return mesh_instance

func _add_box_to(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	parent.add_child(_make_box(size, at, color))

func _add_sphere_to(parent: Node3D, at: Vector3, scale_value: Vector3, color: Color) -> void:
	var item := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	item.mesh = mesh
	item.position = at
	item.scale = scale_value
	item.material_override = _material(color)
	parent.add_child(item)

func _add_cone_to(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var item := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = size.x
	mesh.height = size.y
	item.mesh = mesh
	item.position = at
	item.material_override = _material(color)
	parent.add_child(item)
