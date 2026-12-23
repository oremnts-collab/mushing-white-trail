extends Node3D

const LANES := [-2.4, 0.0, 2.4]
const SEGMENT_COUNT := 18
const SLED_Z := 2.0
const SPAWN_Z := -72.0

var lane := 1
var target_x := 0.0
var speed := 13.0
var distance := 0.0
var coins := 0
var score := 0
var combo := 0
var combo_timer := 0.0
var best_score := 0
var score_label: Label
var combo_label: Label
var lives := 3
var swipe_start := Vector2.ZERO
var track_segments: Array[Node3D] = []
var hazards: Array[Dictionary] = []
var sled: Node3D
var camera: Camera3D
var snowfall: GPUParticles3D
var sled_spray: GPUParticles3D
var impact_shake := 0.0
var distance_label: Label
var coins_label: Label
var lives_label: Label
var hint_label: Label
var message_label: Label
var action_button: Button
var run_over := false
var jump_time := 0.0
var slide_time := 0.0
var spawn_timer := 1.5
var dog_legs: Array[Dictionary] = []
var elapsed := 0.0
var game_started := false
var wallet_coins := 0
var best_distance := 0
var upgrade_speed := 0
var upgrade_lives := 0
var upgrade_coin_bonus := 0
var menu_layer: CanvasLayer
var hud_layer: CanvasLayer
var menu_box: VBoxContainer
var menu_status: Label
var upgrade_status: Label
var run_button: Button
var current_screen := "main"
var kennel_count := 4
var kennel_breed := 0
var food_level := 1
var breed_training := 0
var idle_mode := true
var sled_teams := 1
var expedition_progress := 0.0
var idle_wallet_label: Label
var idle_income_label: Label
var idle_team_label: Label
var idle_breed_label: Label
var idle_progress: ProgressBar
var idle_log_label: Label
var idle_buttons: Array[Button] = []
var last_seen_unix := 0
var total_earned := 0
var station_levels: Array[int] = [1, 0, 0, 0]
var prestige_shards := 0
var prestige_count := 0
var prestige_progress_earned := 0
var active_tab := "BASE"
var station_income_label: Label
var prestige_label: Label
var tab_buttons: Dictionary = {}
var station_cards: Array[PanelContainer] = []
var station_upgrade_buttons: Array[Button] = []
var toast_label: Label
var lifetime_label: Label


func _ready() -> void:
	randomize()
	_load_progress()
	_apply_offline_earnings()
	_build_idle_ui()
	_refresh_idle_ui()
	_save_progress()

func _process(delta: float) -> void:
	if idle_mode:
		expedition_progress += delta
		if expedition_progress >= 1.0:
			var seconds := int(expedition_progress)
			expedition_progress -= float(seconds)
			var earned := int(floor(_idle_income_per_second() * float(seconds)))
			if earned > 0:
				wallet_coins += earned
				total_earned += earned
				prestige_progress_earned += earned
				_save_progress()
			_refresh_idle_ui()
		return
	if run_over or not game_started:
		return
	elapsed += delta
	distance += speed * delta
	var was_airborne := jump_time > 0.0
	jump_time = maxf(0.0, jump_time - delta)
	if was_airborne and jump_time <= 0.0:
		_award_points(300, "CLEAN LANDING")
	combo_timer = maxf(0.0, combo_timer - delta)
	if combo_timer <= 0.0 and combo > 0:
		combo = 0
		_update_hud()
	slide_time = maxf(0.0, slide_time - delta)
	impact_shake = maxf(0.0, impact_shake - delta * 2.8)
	if is_instance_valid(sled):
		sled.position.x = lerp(sled.position.x, target_x, 1.0 - exp(-9.0 * delta))
		sled.position.y = 0.16 + (0.95 if jump_time > 0.0 else 0.0) + sin(elapsed * 8.0) * 0.025
		sled.rotation.z = lerp(sled.rotation.z, clamp((target_x - sled.position.x) * -0.08, -0.12, 0.12), delta * 8.0)
		sled.rotation.x = -0.18 if slide_time > 0.0 else 0.0
		# The camera rides with the musher. Small terrain vibration keeps the view alive.
		var road_bob := sin(elapsed * 17.0) * 0.018 + sin(elapsed * 31.0) * 0.006
		var hit_bob := sin(elapsed * 48.0) * impact_shake * 0.075
		camera.position = Vector3(sled.position.x, 2.18 + road_bob + hit_bob, 3.85)
		camera.rotation_degrees = Vector3(-19.0 + sin(elapsed * 11.0) * 0.35 + impact_shake * 1.8, 0.0, sled.rotation.z * 24.0 + sin(elapsed * 39.0) * impact_shake * 1.5)
		camera.fov = lerpf(camera.fov, 78.0 + minf(speed * 0.22, 5.0), delta * 1.8)
	_animate_dogs()
	_update_track(delta)
	_update_hazards(delta)
	_update_spawning(delta)
	_update_hud()

func _unhandled_input(event: InputEvent) -> void:
	if run_over or not game_started:
		return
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
		elif event.keycode == KEY_UP or event.keycode == KEY_SPACE:
			_jump()
		elif event.keycode == KEY_DOWN or event.keycode == KEY_S:
			_slide()

func _handle_swipe(delta: Vector2) -> void:
	if absf(delta.x) > 36.0 and absf(delta.x) > absf(delta.y) * 1.1:
		_change_lane(1 if delta.x > 0.0 else -1)
	elif absf(delta.y) > 36.0 and absf(delta.y) > absf(delta.x) * 1.1:
		if delta.y < 0.0:
			_jump()
		else:
			_slide()

func _change_lane(direction: int) -> void:
	lane = clampi(lane + direction, 0, 2)
	_update_lane_target()

func _jump() -> void:
	if jump_time <= 0.0 and slide_time <= 0.0:
		jump_time = 1.15

func _slide() -> void:
	if jump_time <= 0.0:
		slide_time = 1.0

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
	environment.ambient_light_energy = 0.88
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.66, 0.77, 0.84)
	environment.fog_density = 0.0065
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.02
	environment.adjustment_contrast = 1.08
	environment.adjustment_saturation = 0.82
	world_env.environment = environment
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sun.light_color = Color(0.78, 0.86, 1.0)
	sun.light_energy = 1.18
	sun.shadow_enabled = true
	add_child(sun)
	_add_mountain_ridge()

	camera = Camera3D.new()
	# First-person musher view: mounted just behind the sled basket, looking over the dogs.
	camera.position = Vector3(0.0, 2.18, 3.85)
	camera.rotation_degrees = Vector3(-19.0, 0.0, 0.0)
	camera.fov = 78.0
	add_child(camera)
	camera.current = true
	_build_snowfall()
	add_child(_make_box(Vector3(40.0, 0.25, 120.0), Vector3(0.0, -0.35, -45.0), Color(0.78, 0.88, 0.91)))


func _build_snowfall() -> void:
	# A camera-following curtain of fine snow gives the trail real depth and speed.
	snowfall = GPUParticles3D.new()
	snowfall.name = "WindDrivenSnow"
	snowfall.amount = 420
	snowfall.lifetime = 5.5
	snowfall.preprocess = 5.5
	snowfall.local_coords = true
	snowfall.position = Vector3(0.0, 0.0, -13.0)
	var snow_process := ParticleProcessMaterial.new()
	snow_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	snow_process.emission_box_extents = Vector3(15.0, 7.0, 19.0)
	snow_process.direction = Vector3(-0.18, -0.78, 0.25)
	snow_process.spread = 24.0
	snow_process.initial_velocity_min = 1.2
	snow_process.initial_velocity_max = 3.6
	snow_process.gravity = Vector3(-0.35, -0.25, 0.0)
	snow_process.scale_min = 0.025
	snow_process.scale_max = 0.075
	snow_process.color = Color(0.88, 0.95, 1.0, 0.82)
	snowfall.process_material = snow_process
	var flake := SphereMesh.new()
	flake.radius = 0.035
	flake.height = 0.07
	var flake_material := StandardMaterial3D.new()
	flake_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flake_material.albedo_color = Color(0.9, 0.97, 1.0, 0.78)
	flake.material = flake_material
	snowfall.draw_pass_1 = flake
	camera.add_child(snowfall)

func _build_sled_spray() -> void:
	# Low powder spray from the runners, kept lightweight for Android.
	sled_spray = GPUParticles3D.new()
	sled_spray.name = "RunnerPowder"
	sled_spray.amount = 72
	sled_spray.lifetime = 1.15
	sled_spray.local_coords = true
	sled_spray.position = Vector3(0.0, 0.16, 0.82)
	var spray_process := ParticleProcessMaterial.new()
	spray_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spray_process.emission_box_extents = Vector3(0.58, 0.035, 0.42)
	spray_process.direction = Vector3(0.0, 0.45, 1.0)
	spray_process.spread = 38.0
	spray_process.initial_velocity_min = 0.7
	spray_process.initial_velocity_max = 2.2
	spray_process.gravity = Vector3(0.0, -1.5, 0.0)
	spray_process.scale_min = 0.035
	spray_process.scale_max = 0.11
	spray_process.color = Color(0.82, 0.91, 0.96, 0.62)
	sled_spray.process_material = spray_process
	var powder := SphereMesh.new()
	powder.radius = 0.09
	powder.height = 0.18
	var powder_material := StandardMaterial3D.new()
	powder_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	powder_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	powder_material.albedo_color = Color(0.84, 0.93, 0.98, 0.52)
	powder.material = powder_material
	sled_spray.draw_pass_1 = powder
	sled.add_child(sled_spray)

func _build_sled() -> void:
	sled = Node3D.new()
	sled.position = Vector3(0.0, 0.15, SLED_Z)
	add_child(sled)
	_build_sled_spray()
	_add_box_to(sled, Vector3(1.25, 0.22, 1.75), Vector3(0.0, 0.28, 0.0), Color(0.36, 0.19, 0.11))
	_add_box_to(sled, Vector3(1.05, 0.1, 1.55), Vector3(0.0, 0.43, -0.05), Color(0.67, 0.37, 0.17))
	for side in [-1.0, 1.0]:
		_add_box_to(sled, Vector3(0.1, 0.1, 2.2), Vector3(side * 0.53, 0.04, 0.05), Color(0.12, 0.13, 0.15))
		_add_box_to(sled, Vector3(0.09, 0.48, 0.09), Vector3(side * 0.48, 0.65, 0.42), Color(0.3, 0.18, 0.12))
	# The kennel roster is rendered as pairs, so every purchased dog joins the visible team.
	var coats := [Color(0.82, 0.78, 0.68), Color(0.72, 0.79, 0.84), Color(0.68, 0.62, 0.52), Color(0.88, 0.84, 0.75)]
	for dog_index in range(kennel_count):
		var side := -0.43 if dog_index % 2 == 0 else 0.43
		var row := int(dog_index / 2)
		var coat: Color = coats[dog_index % coats.size()]
		if kennel_breed == 1:
			coat = [Color(0.48, 0.40, 0.34), Color(0.82, 0.82, 0.78), Color(0.35, 0.34, 0.32), Color(0.72, 0.62, 0.50)][dog_index % 4]
		elif kennel_breed == 2:
			coat = [Color(0.58, 0.48, 0.38), Color(0.68, 0.61, 0.52), Color(0.42, 0.36, 0.30), Color(0.78, 0.72, 0.62)][dog_index % 4]
		_build_dog(sled, Vector3(side, 0.05, -1.0 - float(row) * 0.82), coat)
	# Leather ganglines and individual traces connect the team to the sled.
	_add_rod_to(sled, Vector3(0.0, 0.72, 0.72), Vector3(0.0, 0.52, -2.48), 0.045, Color(0.16, 0.12, 0.10))
	for side in [-1.0, 1.0]:
		_add_rod_to(sled, Vector3(0.0, 0.68, 0.58), Vector3(side * 0.43, 0.5, -0.92), 0.035, Color(0.25, 0.17, 0.12))
		_add_rod_to(sled, Vector3(0.0, 0.58, -0.55), Vector3(side * 0.43, 0.5, -1.78), 0.03, Color(0.25, 0.17, 0.12))

func _build_dog(parent: Node3D, at: Vector3, coat: Color) -> void:
	var dog := Node3D.new()
	dog.position = at
	parent.add_child(dog)
	var dark_coat := coat.darkened(0.32)
	var light_coat := coat.lightened(0.24)
	_add_sphere_to(dog, Vector3(0.0, 0.49, 0.04), Vector3(0.31, 0.31, 0.61), coat)
	_add_sphere_to(dog, Vector3(0.0, 0.51, -0.29), Vector3(0.29, 0.34, 0.34), light_coat)
	_add_sphere_to(dog, Vector3(0.0, 0.47, 0.37), Vector3(0.29, 0.29, 0.30), dark_coat)
	_add_sphere_to(dog, Vector3(0.0, 0.69, -0.39), Vector3(0.22, 0.24, 0.27), coat)
	_add_sphere_to(dog, Vector3(0.0, 0.68, -0.55), Vector3(0.19, 0.20, 0.24), coat)
	_add_sphere_to(dog, Vector3(0.0, 0.57, -0.73), Vector3(0.14, 0.115, 0.22), light_coat)
	_add_sphere_to(dog, Vector3(0.0, 0.59, -0.91), Vector3(0.07, 0.055, 0.07), Color(0.08, 0.07, 0.07))
	for side in [-1.0, 1.0]:
		_add_cone_to(dog, Vector3(side * 0.14, 0.91, -0.49), Vector3(0.085, 0.25, 0.085), dark_coat)
		_add_sphere_to(dog, Vector3(side * 0.19, 0.71, -0.65), Vector3(0.038, 0.045, 0.032), Color(0.045, 0.035, 0.025))
		_add_sphere_to(dog, Vector3(side * 0.205, 0.72, -0.67), Vector3(0.012, 0.014, 0.012), Color(0.96, 0.83, 0.58))
	for side in [-1.0, 1.0]:
		for fore in [true, false]:
			var leg := Node3D.new()
			leg.position = Vector3(side * 0.205, 0.38, -0.29 if fore else 0.39)
			dog.add_child(leg)
			_add_rod_to(leg, Vector3.ZERO, Vector3(0.0, -0.19, 0.015), 0.075, dark_coat)
			_add_sphere_to(leg, Vector3(0.0, -0.20, 0.015), Vector3(0.073, 0.075, 0.075), coat)
			_add_rod_to(leg, Vector3(0.0, -0.20, 0.015), Vector3(0.0, -0.40, -0.035), 0.047, dark_coat)
			_add_sphere_to(leg, Vector3(0.0, -0.41, -0.07), Vector3(0.085, 0.05, 0.12), light_coat)
			dog_legs.append({"node": leg, "phase": randf() * TAU + (0.0 if fore else PI)})
	_add_rod_to(dog, Vector3(0.0, 0.62, 0.48), Vector3(0.0, 0.82, 0.78), 0.075, dark_coat)
	_add_sphere_to(dog, Vector3(0.0, 0.81, 0.77), Vector3(0.085, 0.09, 0.12), light_coat)
	_add_box_to(dog, Vector3(0.27, 0.07, 0.43), Vector3(0.0, 0.78, 0.02), Color(0.28, 0.12, 0.065))
	_add_rod_to(dog, Vector3(-0.22, 0.67, -0.37), Vector3(0.22, 0.67, -0.37), 0.035, Color(0.15, 0.09, 0.055))
	for side in [-1.0, 1.0]:
		_add_rod_to(dog, Vector3(side * 0.19, 0.69, -0.04), Vector3(side * 0.23, 0.47, -0.48), 0.028, Color(0.18, 0.10, 0.06))
func _animate_dogs() -> void:
	for leg_data in dog_legs:
		var leg: Node3D = leg_data["node"]
		var phase: float = leg_data["phase"]
		if is_instance_valid(leg):
			leg.rotation.x = sin(elapsed * 12.0 + phase) * 0.48

func _spawn_track() -> void:
	for i in range(SEGMENT_COUNT):
		var segment := Node3D.new()
		segment.position.z = -float(i) * 5.0
		add_child(segment)
		track_segments.append(segment)
		_add_box_to(segment, Vector3(12.0, 0.18, 5.1), Vector3(0.0, -0.24, 0.0), Color(0.72, 0.82, 0.86))
		# Packed trail surface with two subtle runner grooves, not painted arcade lanes.
		_add_box_to(segment, Vector3(0.055, 0.012, 5.0), Vector3(-0.48, -0.145, 0.0), Color(0.54, 0.66, 0.72))
		_add_box_to(segment, Vector3(0.055, 0.012, 5.0), Vector3(0.48, -0.145, 0.0), Color(0.54, 0.66, 0.72))
		_add_box_to(segment, Vector3(1.2, 0.28, 5.1), Vector3(-6.0, -0.12, 0.0), Color(0.83, 0.89, 0.91))
		_add_box_to(segment, Vector3(1.2, 0.28, 5.1), Vector3(6.0, -0.12, 0.0), Color(0.83, 0.89, 0.91))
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
	tree.rotation.y = randf_range(-0.35, 0.35)
	var scale_tree := randf_range(0.78, 1.35)
	tree.scale = Vector3.ONE * scale_tree
	parent.add_child(tree)
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.10
	trunk_mesh.bottom_radius = 0.22
	trunk_mesh.height = 2.3
	trunk.mesh = trunk_mesh
	trunk.material_override = _material(Color(0.20, 0.15, 0.13))
	trunk.position.y = 1.15
	tree.add_child(trunk)
	# Layered fir branches with snow resting on their upper surfaces.
	for layer in range(4):
		var branch := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.015
		cone.bottom_radius = 1.05 - float(layer) * 0.17
		cone.height = 1.65
		branch.mesh = cone
		branch.material_override = _material(Color(0.055, 0.19 + float(layer) * 0.018, 0.17))
		branch.position.y = 2.05 + float(layer) * 0.58
		tree.add_child(branch)
		var snow_cap := MeshInstance3D.new()
		var snow_mesh := CylinderMesh.new()
		snow_mesh.top_radius = 0.0
		snow_mesh.bottom_radius = 0.76 - float(layer) * 0.13
		snow_mesh.height = 0.78
		snow_cap.mesh = snow_mesh
		snow_cap.material_override = _material(Color(0.78, 0.87, 0.91))
		snow_cap.position.y = 2.42 + float(layer) * 0.58
		tree.add_child(snow_cap)

func _add_mountain_ridge() -> void:
	# Distant layered alpine silhouettes add depth beyond the tree line.
	for i in range(7):
		var mountain := MeshInstance3D.new()
		var peak := CylinderMesh.new()
		peak.top_radius = 0.0
		peak.bottom_radius = randf_range(5.5, 9.0)
		peak.height = randf_range(12.0, 20.0)
		mountain.mesh = peak
		mountain.material_override = _material(Color(0.39, 0.52, 0.61).lerp(Color(0.78, 0.86, 0.90), float(i % 3) * 0.12))
		mountain.position = Vector3(-28.0 + float(i) * 9.0, 5.0, -92.0 - randf_range(0.0, 12.0))
		mountain.scale = Vector3(1.5, 1.0, 0.48)
		add_child(mountain)
		var snow_peak := MeshInstance3D.new()
		var snow := CylinderMesh.new()
		snow.top_radius = 0.0
		snow.bottom_radius = peak.bottom_radius * 0.36
		snow.height = peak.height * 0.32
		snow_peak.mesh = snow
		snow_peak.material_override = _material(Color(0.84, 0.91, 0.94))
		snow_peak.position = mountain.position + Vector3(0.0, peak.height * 0.31, -0.1)
		snow_peak.scale = mountain.scale
		add_child(snow_peak)

func _update_spawning(delta: float) -> void:
	spawn_timer -= delta
	if spawn_timer > 0.0:
		return
	spawn_timer = randf_range(2.0, 2.8) * (1.0 - minf(distance / 7000.0, 0.16))
	var chosen_lane := randi_range(0, 2)
	var roll := randf()
	if roll < 0.42:
		_spawn_hazard(chosen_lane, "ramp", SPAWN_Z)
	elif roll < 0.78:
		_spawn_hazard(chosen_lane, "rival", SPAWN_Z)
	else:
		_spawn_coin_line(chosen_lane, SPAWN_Z - 3.0)
	if randf() < 0.72:
		var reward_lane := (chosen_lane + randi_range(1, 2)) % 3
		_spawn_coin_line(reward_lane, SPAWN_Z - 10.0)
func _spawn_hazard(lane_index: int, kind: String, at_z: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(LANES[lane_index], 0.0, at_z)
	add_child(root)
	if kind == "ramp":
		var ramp := MeshInstance3D.new()
		var ramp_mesh := BoxMesh.new()
		ramp_mesh.size = Vector3(2.05, 0.42, 2.75)
		ramp.mesh = ramp_mesh
		ramp.position = Vector3(0.0, 0.23, -0.15)
		ramp.rotation.x = -0.16
		ramp.material_override = _material(Color(0.82, 0.91, 0.95))
		root.add_child(ramp)
		var lip := MeshInstance3D.new()
		var lip_mesh := BoxMesh.new()
		lip_mesh.size = Vector3(2.05, 0.12, 0.22)
		lip.mesh = lip_mesh
		lip.position = Vector3(0.0, 0.46, -1.32)
		lip.material_override = _material(Color(0.96, 0.98, 1.0))
		root.add_child(lip)
	elif kind == "rival":
		_add_box_to(root, Vector3(1.05, 0.16, 1.35), Vector3(0.0, 0.28, 0.45), Color(0.20, 0.13, 0.10))
		for side in [-1.0, 1.0]:
			_add_box_to(root, Vector3(0.07, 0.08, 1.75), Vector3(side * 0.48, 0.08, 0.45), Color(0.12, 0.13, 0.15))
			_build_dog(root, Vector3(side * 0.28, 0.02, -0.65), Color(0.36, 0.30, 0.25))
		_add_rod_to(root, Vector3(0.0, 0.62, 1.0), Vector3(0.0, 0.42, -1.35), 0.035, Color(0.18, 0.12, 0.08))
	hazards.append({"node": root, "kind": kind, "lane": lane_index, "hit": false, "coin": false})
func _spawn_coin_line(lane_index: int, at_z: float) -> void:
	for i in range(4):
		var root := Node3D.new()
		root.position = Vector3(LANES[lane_index], 0.85, at_z - float(i) * 1.65)
		add_child(root)
		var coin := MeshInstance3D.new()
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.22
		mesh.outer_radius = 0.34
		coin.mesh = mesh
		coin.material_override = _material(Color(1.0, 0.72, 0.16))
		root.add_child(coin)
		hazards.append({"node": root, "kind": "coin", "lane": lane_index, "hit": false, "coin": true})

func _update_hazards(delta: float) -> void:
	for i in range(hazards.size() - 1, -1, -1):
		var item: Dictionary = hazards[i]
		var node: Node3D = item["node"]
		if not is_instance_valid(node):
			hazards.remove_at(i)
			continue
		node.position.z += speed * delta
		if item["coin"]:
			node.rotation.y += delta * 2.5
			if absf(node.position.z - SLED_Z) < 1.65 and int(item["lane"]) == lane and not item["hit"]:
				item["hit"] = true
				hazards[i] = item
				coins += 1
				_award_points(100, "TRAIL TOKEN")
				node.queue_free()
				hazards.remove_at(i)
				continue
		else:
			var crossing: bool = absf(node.position.z - SLED_Z) < 1.45 and not bool(item["hit"])
			if crossing:
				item["hit"] = true
				hazards[i] = item
				var kind: String = item["kind"]
				if kind == "ramp" and int(item["lane"]) == lane:
					if jump_time <= 0.0 and slide_time <= 0.0:
						jump_time = 1.25
						_award_points(250 + (100 if kennel_breed == 2 else 0), "BIG AIR")
				elif kind == "rival":
					var lane_gap := absi(lane - int(item["lane"]))
					if lane_gap == 1:
						_award_points(500, "CLEAN OVERTAKE")
					elif lane_gap == 0:
						_award_points(150, "DRAFT BONUS")
		if node.position.z > 12.0:
			node.queue_free()
			hazards.remove_at(i)
func _hit_obstacle() -> void:
	impact_shake = 0.65
	lives -= 1
	combo = 0
	combo_timer = 0.0
	if lives <= 0:
		_end_run()
func _end_run() -> void:
	run_over = true
	game_started = false
	wallet_coins += coins * (1 + upgrade_coin_bonus + int(food_level / 3))
	best_distance = maxi(best_distance, int(distance))
	best_score = maxi(best_score, score)
	_save_progress()
	message_label.text = "RUN COMPLETE\n%d m   •   %d pts\n%d trail tokens" % [int(distance), score, coins * (1 + upgrade_coin_bonus)]
	action_button.text = "BACK TO BASE"
	action_button.visible = true
	hint_label.text = "YOUR TEAM IS WAITING AT THE BASE"

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	hud_layer = layer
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
	distance_label.add_theme_font_size_override("font_size", 26)
	distance_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.58))
	box.add_child(distance_label)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 20)
	score_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	box.add_child(score_label)
	combo_label = Label.new()
	combo_label.add_theme_font_size_override("font_size", 16)
	combo_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.28))
	box.add_child(combo_label)
	coins_label = Label.new()
	coins_label.add_theme_font_size_override("font_size", 17)
	coins_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
	box.add_child(coins_label)
	lives_label = Label.new()
	lives_label.add_theme_font_size_override("font_size", 16)
	lives_label.add_theme_color_override("font_color", Color(0.95, 0.55, 0.55))
	box.add_child(lives_label)
	hint_label = Label.new()
	hint_label.add_theme_font_size_override("font_size", 13)
	hint_label.add_theme_color_override("font_color", Color(0.25, 0.38, 0.45))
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
	_add_touch_button(layer, "◀", 0.02, 0.23, func(): _change_lane(-1))
	_add_touch_button(layer, "▶", 0.25, 0.46, func(): _change_lane(1))
	_add_touch_button(layer, "JUMP", 0.54, 0.76, _jump)
	_add_touch_button(layer, "SLIDE", 0.78, 0.98, _slide)
	var menu_btn := Button.new()
	menu_btn.text = "MENU"
	menu_btn.anchor_left = 0.78
	menu_btn.anchor_right = 0.98
	menu_btn.anchor_top = 0.02
	menu_btn.anchor_bottom = 0.02
	menu_btn.offset_bottom = 48
	menu_btn.pressed.connect(func(): _show_menu("main"))
	layer.add_child(menu_btn)
	message_label = Label.new()
	message_label.visible = false
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 30)
	message_label.add_theme_color_override("font_color", Color(0.12, 0.2, 0.27))
	message_label.anchor_left = 0.1
	message_label.anchor_right = 0.9
	message_label.anchor_top = 0.35
	message_label.anchor_bottom = 0.58
	layer.add_child(message_label)
	action_button = Button.new()
	action_button.text = "RUN AGAIN"
	action_button.visible = false
	action_button.anchor_left = 0.25
	action_button.anchor_right = 0.75
	action_button.anchor_top = 0.6
	action_button.anchor_bottom = 0.6
	action_button.offset_top = 0
	action_button.offset_bottom = 58
	action_button.pressed.connect(func(): _show_menu("main"))
	layer.add_child(action_button)
	_update_hud()

func _load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://mushing_save.cfg") == OK:
		wallet_coins = int(cfg.get_value("career", "coins", 0))
		best_distance = int(cfg.get_value("career", "best", 0))
		best_score = int(cfg.get_value("career", "best_score", 0))
		upgrade_speed = int(cfg.get_value("upgrades", "speed", 0))
		kennel_count = maxi(4, int(cfg.get_value("kennel", "count", 4)))
		kennel_breed = posmod(int(cfg.get_value("kennel", "breed", 0)), 3)
		breed_training = maxi(0, int(cfg.get_value("kennel", "training", 0)))
		sled_teams = maxi(1, int(cfg.get_value("idle", "teams", 1)))
		total_earned = int(cfg.get_value("idle", "total_earned", 0))
		last_seen_unix = int(cfg.get_value("idle", "last_seen", 0))
		prestige_shards = int(cfg.get_value("idle", "prestige_shards", 0))
		prestige_count = int(cfg.get_value("idle", "prestige_count", 0))
		prestige_progress_earned = int(cfg.get_value("idle", "prestige_progress_earned", 0))
		var saved_levels: Array = cfg.get_value("idle", "station_levels", [1, 0, 0, 0])
		station_levels = [1, 0, 0, 0]
		for i in range(mini(4, saved_levels.size())):
			station_levels[i] = int(saved_levels[i])

func _save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("career", "coins", wallet_coins)
	cfg.set_value("career", "best", best_distance)
	cfg.set_value("career", "best_score", best_score)
	cfg.set_value("upgrades", "speed", upgrade_speed)
	cfg.set_value("kennel", "count", kennel_count)
	cfg.set_value("kennel", "breed", kennel_breed)
	cfg.set_value("kennel", "training", breed_training)
	cfg.set_value("idle", "teams", sled_teams)
	cfg.set_value("idle", "total_earned", total_earned)
	cfg.set_value("idle", "last_seen", int(Time.get_unix_time_from_system()))
	cfg.set_value("idle", "prestige_shards", prestige_shards)
	cfg.set_value("idle", "prestige_count", prestige_count)
	cfg.set_value("idle", "prestige_progress_earned", prestige_progress_earned)
	cfg.set_value("idle", "station_levels", station_levels)
	cfg.save("user://mushing_save.cfg")

func _idle_income_per_second() -> float:
	var breed_bonus: float = [1.10, 1.18, 1.12][kennel_breed]
	var research_bonus := 1.0 + float(station_levels[2]) * 0.18
	var legacy_bonus := 1.0 + float(prestige_shards) * 0.12
	var kennel_bonus := 1.0 + float(kennel_count) * 0.22 + float(station_levels[1]) * 0.16
	return float(sled_teams) * kennel_bonus * breed_bonus * research_bonus * legacy_bonus * (1.0 + float(upgrade_speed) * 0.12 + float(breed_training) * 0.10)

func _apply_offline_earnings() -> void:
	if last_seen_unix <= 0:
		return
	var away := clampi(int(Time.get_unix_time_from_system()) - last_seen_unix, 0, 28800)
	var earned := int(floor(_idle_income_per_second() * float(away) * 0.5))
	wallet_coins += earned
	total_earned += earned
	prestige_progress_earned += earned

func _team_cost() -> int:
	return int(round(100.0 * pow(1.62, float(sled_teams - 1))))

func _dog_cost() -> int:
	return int(round(25.0 * pow(1.24, float(kennel_count - 4))))

func _upgrade_cost() -> int:
	return int(round(75.0 * pow(1.48, float(upgrade_speed))))

func _build_idle_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color("#071827")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var scenery := TextureRect.new()
	scenery.texture = load("res://art/idle_valley.svg")
	scenery.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scenery.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scenery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scenery.modulate = Color(0.82, 0.91, 0.97, 0.72)
	layer.add_child(scenery)
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.035, 0.055, 0.54)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	layer.add_child(root)

	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", _idle_panel_style(Color("#102b3b"), Color("#31586a")))
	root.add_child(header)
	var head_box := VBoxContainer.new()
	head_box.add_theme_constant_override("separation", 5)
	header.add_child(head_box)
	var title := _idle_label(23, Color("#f1f7fa"))
	title.text = "🐺  WHITE TRAIL"
	head_box.add_child(title)
	var sub := _idle_label(11, Color("#9fc1d0"))
	sub.text = "MUSHING EMPIRE  •  SEASON 01"
	head_box.add_child(sub)
	idle_wallet_label = _idle_label(29, Color("#ffd477"))
	head_box.add_child(idle_wallet_label)
	idle_income_label = _idle_label(14, Color("#a9e4c4"))
	head_box.add_child(idle_income_label)
	lifetime_label = _idle_label(11, Color("#91aebb"))
	head_box.add_child(lifetime_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)

	var hero := PanelContainer.new()
	hero.add_theme_stylebox_override("panel", _idle_panel_style(Color("#17394a"), Color("#77a8b7")))
	content.add_child(hero)
	var hero_box := VBoxContainer.new()
	hero_box.add_theme_constant_override("separation", 6)
	hero.add_child(hero_box)
	var hero_title := _idle_label(18, Color("#f4fbff"))
	hero_title.text = "❄  THE GREAT WHITE TRAIL"
	hero_box.add_child(hero_title)
	idle_team_label = _idle_label(14, Color("#c4dce5"))
	hero_box.add_child(idle_team_label)
	idle_progress = ProgressBar.new()
	idle_progress.custom_minimum_size = Vector2(0, 18)
	idle_progress.max_value = 100
	idle_progress.show_percentage = false
	hero_box.add_child(idle_progress)
	idle_log_label = _idle_label(12, Color("#b2d0db"))
	hero_box.add_child(idle_log_label)
	toast_label = _idle_label(13, Color("#ffda8b"))
	hero_box.add_child(toast_label)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 5)
	content.add_child(tabs)
	for tab in ["BASE", "KENNEL", "RESEARCH", "PRESTIGE"]:
		var t := Button.new()
		t.text = tab
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.custom_minimum_size.y = 44
		t.add_theme_font_size_override("font_size", 11)
		t.add_theme_stylebox_override("normal", _idle_button_style(Color("#173447"), Color("#527b8b")))
		t.add_theme_stylebox_override("pressed", _idle_button_style(Color("#a56d38"), Color("#ffcf78")))
		t.pressed.connect(func(): _select_idle_tab(tab))
		tabs.add_child(t)
		tab_buttons[tab] = t

	station_income_label = _idle_label(15, Color("#d6eaf0"))
	content.add_child(station_income_label)
	var cards := VBoxContainer.new()
	cards.name = "StationCards"
	cards.add_theme_constant_override("separation", 10)
	content.add_child(cards)
	for i in range(4):
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _idle_panel_style(Color("#102b3b"), Color("#3d7180")))
		cards.add_child(card)
		station_cards.append(card)
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		card.add_child(row)
		var name_label := _idle_label(17, Color("#f0f7fa"))
		row.add_child(name_label)
		var detail := _idle_label(12, Color("#a9c5d0"))
		row.add_child(detail)
		var button := Button.new()
		button.custom_minimum_size.y = 54
		button.add_theme_font_size_override("font_size", 14)
		button.add_theme_color_override("font_color", Color("#fff6e8"))
		button.add_theme_stylebox_override("normal", _idle_button_style(Color("#986334"), Color("#e6b66e")))
		button.add_theme_stylebox_override("disabled", _idle_button_style(Color("#34434b"), Color("#52636a")))
		button.pressed.connect(func(): _buy_station(i))
		row.add_child(button)
		station_upgrade_buttons.append(button)
		row.set_meta("name_label", name_label)
		row.set_meta("detail_label", detail)

	var footer := _idle_label(11, Color("#829eaa"))
	footer.text = "OFFLINE PROGRESS  •  UP TO 8 HOURS  •  YOUR PACK NEVER STOPS"
	content.add_child(footer)
	_select_idle_tab("BASE")

func _select_idle_tab(tab: String) -> void:
	active_tab = tab
	for key in tab_buttons:
		tab_buttons[key].modulate = Color("#ffd38b") if key == tab else Color("#c0d2d9")
		for i in range(4):
		var card := station_cards[i]
		var row := card.get_child(0) as VBoxContainer
		var title := row.get_meta("name_label") as Label
		var detail := row.get_meta("detail_label") as Label
		var show := true
		if tab == "BASE":
			show = i == 0 or i == 3
		elif tab == "KENNEL":
			show = i == 1
		elif tab == "RESEARCH":
			show = i == 2
		elif tab == "PRESTIGE":
			show = i == 3
		card.visible = show
		if i == 0:
			title.text = "🏁  EXPEDITION FLEET"
			detail.text = "Dispatch sled teams to earn coins automatically."
		elif i == 1:
			title.text = "🐾  KENNEL & BREEDING"
			detail.text = "More trained dogs means stronger teams."
		elif i == 2:
			title.text = "🔬  TRAIL RESEARCH"
			detail.text = "Permanent efficiency upgrades for every expedition."
		else:
			title.text = "✨  AURORA LEGACY"
			detail.text = "Reset your empire for permanent Aurora Shards."
	if tab == "PRESTIGE":
		toast_label.text = "LEGACY: %d SHARDS  •  PRESTIGE %d" % [prestige_shards, prestige_count]
	else:
		toast_label.text = "Select a station and reinvest your expedition profits."

func _idle_panel_style(fill: Color, outline: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 4)
	return style

func _idle_label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _add_idle_button(parent: VBoxContainer, caption: String, action: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 64)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color(0.94, 0.97, 0.98))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.88, 0.58))
	button.add_theme_stylebox_override("normal", _idle_button_style(Color(0.10, 0.22, 0.29), Color(0.30, 0.48, 0.54)))
	button.add_theme_stylebox_override("hover", _idle_button_style(Color(0.16, 0.34, 0.39), Color(0.72, 0.82, 0.72)))
	button.add_theme_stylebox_override("pressed", _idle_button_style(Color(0.06, 0.15, 0.20), Color(0.86, 0.66, 0.36)))
	button.add_theme_stylebox_override("disabled", _idle_button_style(Color(0.10, 0.14, 0.17), Color(0.28, 0.34, 0.37)))
	button.pressed.connect(action)
	parent.add_child(button)
	idle_buttons.append(button)

func _idle_button_style(fill: Color, outline: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 3)
	return style

func _format_number(value: int) -> String:
	if value >= 1000000000:
		return "%.2fB" % (float(value) / 1000000000.0)
	if value >= 1000000:
		return "%.2fM" % (float(value) / 1000000.0)
	if value >= 1000:
		return "%.1fK" % (float(value) / 1000.0)
	return str(value)

func _refresh_idle_ui() -> void:
	if not is_instance_valid(idle_wallet_label):
		return
	idle_wallet_label.text = "🪙  " + _format_number(wallet_coins)
	idle_income_label.text = "+" + _format_number(int(_idle_income_per_second())) + " COINS / SEC"
	lifetime_label.text = "LIFETIME EARNED  " + _format_number(total_earned) + "     ✨ " + str(prestige_shards) + " AURORA"
	idle_team_label.text = "%d ACTIVE TEAMS     •     %d DOGS     •     %s" % [sled_teams, kennel_count, _breed_name()]
	idle_progress.value = expedition_progress * 100.0
	idle_log_label.text = "EXPEDITION IN PROGRESS     " + str(int(expedition_progress * 100.0)) + "%"
	station_income_label.text = "EMPIRE PRODUCTION   +" + _format_number(int(_idle_income_per_second())) + " / SECOND"
	var names := ["EXPEDITION FLEET", "KENNEL & BREEDING", "TRAIL RESEARCH", "AURORA LEGACY"]
	var icons := ["🏁", "🐾", "🔬", "✨"]
	for i in range(4):
		var level := station_levels[i]
		var cost := _station_cost(i)
		var btn := station_upgrade_buttons[i]
		if i == 0:
			btn.text = "EXPAND FLEET  •  Lv.%d  •  %s COINS" % [level, _format_number(cost)]
			btn.disabled = wallet_coins < cost
		elif i == 1:
			btn.text = "HIRE DOGS  •  Lv.%d  •  %s COINS" % [level, _format_number(cost)]
			btn.disabled = wallet_coins < cost
		elif i == 2:
			btn.text = "RESEARCH  •  Lv.%d  •  %s COINS" % [level, _format_number(cost)]
			btn.disabled = wallet_coins < cost
		else:
			var can_prestige := prestige_progress_earned >= 100000 * int(pow(5.0, float(prestige_count)))
			btn.text = "RESTART FOR AURORA SHARDS" if can_prestige else "NEED " + _format_number(100000 * int(pow(5.0, float(prestige_count)))) + " RUN COINS"
			btn.disabled = not can_prestige

func _station_cost(index: int) -> int:
	if index == 0:
		return int(round(100.0 * pow(1.62, float(station_levels[0] - 1))))
	if index == 1:
		return int(round(40.0 * pow(1.34, float(station_levels[1]))))
	if index == 2:
		return int(round(250.0 * pow(1.72, float(station_levels[2]))))
	return 0

func _buy_station(index: int) -> void:
	if index == 3:
		_prestige_reset()
		return
	var cost := _station_cost(index)
	if wallet_coins < cost:
		toast_label.text = "Not enough coins. Let the pack run a little longer!"
		return
	wallet_coins -= cost
	station_levels[index] += 1
	if index == 0:
		sled_teams += 1
	elif index == 1:
		kennel_count += 2
	else:
		upgrade_speed += 1
	_save_progress()
	_refresh_idle_ui()
	toast_label.text = "UPGRADE COMPLETE! Your whole empire is stronger."

func _prestige_reset() -> void:
	var threshold := 100000 * int(pow(5.0, float(prestige_count)))
	if prestige_progress_earned < threshold:
		return
	var shards := maxi(1, int(floor(sqrt(float(prestige_progress_earned) / float(threshold)))))
	prestige_shards += shards
	prestige_count += 1
	wallet_coins = 0
	sled_teams = 1
	kennel_count = 4
	upgrade_speed = 0
	breed_training = 0
	station_levels = [1, 0, 0, 0]
	prestige_progress_earned = 0
	_save_progress()
	_refresh_idle_ui()
	toast_label.text = "A NEW AURORA AGE! +%d SHARDS. PERMANENT BONUS UNLOCKED." % shards

func _buy_idle_team() -> void:
	var cost := _team_cost()
	if wallet_coins < cost:
		idle_log_label.text = "NOT ENOUGH COINS YET. YOUR TEAM IS STILL WORKING."
		return
	wallet_coins -= cost
	sled_teams += 1
	_save_progress()
	_refresh_idle_ui()

func _buy_idle_dog() -> void:
	var cost := _dog_cost()
	if wallet_coins < cost:
		idle_log_label.text = "NOT ENOUGH COINS YET. KEEP THE EXPEDITION RUNNING."
		return
	wallet_coins -= cost
	kennel_count += 1
	_save_progress()
	_refresh_idle_ui()

func _buy_idle_upgrade() -> void:
	var cost := _upgrade_cost()
	if wallet_coins < cost:
		idle_log_label.text = "NOT ENOUGH COINS YET. YOUR FLEET IS STILL WORKING."
		return
	wallet_coins -= cost
	upgrade_speed += 1
	_save_progress()
	_refresh_idle_ui()

func _change_idle_breed() -> void:
	kennel_breed = (kennel_breed + 1) % 3
	_save_progress()
	_refresh_idle_ui()

func _train_idle_team() -> void:
	var cost := int(round(60.0 * pow(1.42, breed_training)))
	if wallet_coins < cost:
		idle_log_label.text = "NOT ENOUGH COINS YET. KEEP THE TRAIL RUNNING."
		return
	wallet_coins -= cost
	breed_training += 1
	_save_progress()
	_refresh_idle_ui()

func _idle_breed_trait() -> String:
	return ["HUSKY  +10% INCOME", "EUROHOUND  +18% INCOME", "MALAMUTE  +12% INCOME"][kennel_breed]

func _build_menu() -> void:
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 5
	add_child(menu_layer)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.025, 0.065, 0.10, 0.92)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	panel.add_child(margin)
	menu_box = VBoxContainer.new()
	menu_box.add_theme_constant_override("separation", 16)
	margin.add_child(menu_box)
	menu_status = Label.new()
	menu_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_status.add_theme_font_size_override("font_size", 18)
	menu_status.add_theme_color_override("font_color", Color(0.85, 0.93, 0.98))
	menu_box.add_child(menu_status)
	upgrade_status = Label.new()
	upgrade_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	upgrade_status.add_theme_font_size_override("font_size", 16)
	upgrade_status.add_theme_color_override("font_color", Color(1.0, 0.82, 0.45))
	menu_box.add_child(upgrade_status)
	var start_btn := _menu_button("START EXPEDITION")
	start_btn.pressed.connect(_start_run)
	menu_box.add_child(start_btn)
	var upgrades_btn := _menu_button("KENNEL & UPGRADES")
	upgrades_btn.pressed.connect(func(): _show_menu("upgrades"))
	menu_box.add_child(upgrades_btn)
	var back_btn := _menu_button("BACK TO MAIN MENU")
	back_btn.name = "BackButton"
	back_btn.pressed.connect(func(): _show_menu("main"))
	menu_box.add_child(back_btn)
	var upgrade_speed_btn := _menu_button("SLED RUNNERS  •  50 COINS")
	upgrade_speed_btn.pressed.connect(func(): _buy_upgrade("speed"))
	menu_box.add_child(upgrade_speed_btn)
	var upgrade_lives_btn := _menu_button("EXTRA HEART  •  75 COINS")
	upgrade_lives_btn.pressed.connect(func(): _buy_upgrade("lives"))
	menu_box.add_child(upgrade_lives_btn)
	var upgrade_coin_btn := _menu_button("COIN HARNESS  •  100 COINS")
	upgrade_coin_btn.pressed.connect(func(): _buy_upgrade("coin"))
	menu_box.add_child(upgrade_coin_btn)
	var dog_btn := _menu_button("ADD DOG  •  40 COINS")
	dog_btn.pressed.connect(_add_kennel_dog)
	menu_box.add_child(dog_btn)
	var breed_btn := _menu_button("CHANGE BREED")
	breed_btn.pressed.connect(_cycle_breed)
	menu_box.add_child(breed_btn)
	var food_btn := _menu_button("FEED TEAM  •  15 COINS")
	food_btn.pressed.connect(_feed_team)
	menu_box.add_child(food_btn)
	var train_btn := _menu_button("TRAIN BREED SKILL  •  30 COINS")
	train_btn.pressed.connect(_train_breed)
	menu_box.add_child(train_btn)
	_show_menu("main")

func _menu_button(caption: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 58)
	button.add_theme_font_size_override("font_size", 18)
	return button

func _show_menu(screen: String) -> void:
	current_screen = screen
	game_started = false
	if is_instance_valid(hud_layer):
		hud_layer.visible = false
	if is_instance_valid(menu_layer):
		menu_layer.visible = true
	for child in menu_box.get_children():
		if child is Button:
			child.visible = false
	menu_status.text = "MUSHING  /  WHITE TRAIL\n\nBEST RUN  %d m\nBEST SCORE  %d pts\nWALLET  %d COINS" % [best_distance, best_score, wallet_coins]
	if screen == "main":
		menu_box.get_node("BackButton").visible = false
		menu_box.get_child(2).visible = true
		menu_box.get_child(3).visible = true
		upgrade_status.text = "Build your team. Chase the white trail."
	else:
		menu_box.get_child(2).visible = false
		menu_box.get_child(3).visible = false
		menu_box.get_node("BackButton").visible = true
		menu_box.get_child(4).visible = true
		menu_box.get_child(5).visible = true
		menu_box.get_child(6).visible = true
		menu_box.get_child(7).visible = true
		for i in range(8, menu_box.get_child_count()):
			menu_box.get_child(i).visible = true
		menu_box.get_child(8).text = "ADD DOG  •  40 COINS  •  %d/8" % kennel_count
		menu_box.get_child(8).disabled = kennel_count >= 8
		menu_box.get_child(9).text = "BREED: %s  •  CHANGE" % _breed_name()
		menu_box.get_child(10).text = "FEED TEAM  •  15 COINS  •  Lv.%d" % food_level
		menu_box.get_child(11).text = "TRAIN SKILL  •  30 COINS  •  Lv.%d" % breed_training
		upgrade_status.text = "KENNEL %d DOGS  •  %s\n%s" % [kennel_count, _breed_name(), _breed_trait()]
		menu_box.get_child(5).text = "SLED RUNNERS  •  50 COINS  •  Lv.%d" % upgrade_speed
		menu_box.get_child(6).text = "EXTRA HEART  •  75 COINS  •  Lv.%d/3" % upgrade_lives
		menu_box.get_child(7).text = "COIN HARNESS  •  100 COINS  •  Lv.%d/5" % upgrade_coin_bonus
		menu_box.get_child(6).disabled = upgrade_lives >= 3
		menu_box.get_child(7).disabled = upgrade_coin_bonus >= 5


func _breed_name() -> String:
	return ["SIBERIAN HUSKY", "EUROHOUND", "ALASKAN MALAMUTE"][kennel_breed]

func _breed_trait() -> String:
	return ["ENDURANCE: +1 HEART", "SPEED: +0.65 RUN SPEED", "POWER: +100 JUMP POINTS"][kennel_breed]

func _add_kennel_dog() -> void:
	if kennel_count >= 8 or wallet_coins < 40:
		upgrade_status.text = "NEED 40 COINS  •  TEAM MAXIMUM 8"
		return
	wallet_coins -= 40
	kennel_count += 1
	_save_progress()
	_show_menu("upgrades")

func _cycle_breed() -> void:
	kennel_breed = (kennel_breed + 1) % 3
	_save_progress()
	_show_menu("upgrades")

func _feed_team() -> void:
	if food_level >= 5 or wallet_coins < 15:
		upgrade_status.text = "NEED 15 COINS  •  FOOD MAX Lv.5"
		return
	wallet_coins -= 15
	food_level += 1
	_save_progress()
	_show_menu("upgrades")

func _train_breed() -> void:
	if breed_training >= 10 or wallet_coins < 30:
		upgrade_status.text = "NEED 30 COINS  •  SKILL MAX Lv.10"
		return
	wallet_coins -= 30
	breed_training += 1
	_save_progress()
	_show_menu("upgrades")

func _buy_upgrade(kind: String) -> void:
	var cost := 50
	if kind == "lives":
		cost = 75
	elif kind == "coin":
		cost = 100
	if wallet_coins < cost:
		upgrade_status.text = "NOT ENOUGH COINS  •  Earn more on the trail."
		return
	wallet_coins -= cost
	if kind == "speed":
		upgrade_speed += 1
	elif kind == "lives":
		upgrade_lives = mini(upgrade_lives + 1, 3)
	else:
		upgrade_coin_bonus = mini(upgrade_coin_bonus + 1, 5)
	_save_progress()
	_show_menu("upgrades")

func _start_run() -> void:
	for item in hazards:
		var old_node: Node3D = item["node"]
		if is_instance_valid(old_node):
			old_node.queue_free()
	hazards.clear()
	distance = 0.0
	coins = 0
	score = 0
	combo = 0
	combo_timer = 0.0
	lives = 3 + upgrade_lives + (1 if kennel_breed == 0 else 0)
	lane = 1
	speed = 13.0 + float(upgrade_speed) * 0.7 + float(breed_training) * 0.18 + float(kennel_count - 4) * 0.12 + (0.65 if kennel_breed == 1 else 0.0)
	jump_time = 0.0
	slide_time = 0.0
	spawn_timer = 2.0
	elapsed = 0.0
	run_over = false
	sled.position = Vector3(0.0, 0.15, SLED_Z)
	_update_lane_target()
	message_label.visible = false
	action_button.visible = false
	hint_label.text = "SWIPE LEFT / RIGHT  •  UP JUMP  •  DOWN SLIDE"
	menu_layer.visible = false
	hud_layer.visible = true
	game_started = true

func _restart_run() -> void:
	_start_run()

func _add_touch_button(layer: CanvasLayer, caption: String, left_edge: float, right_edge: float, action: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.anchor_left = left_edge
	button.anchor_right = right_edge
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.offset_top = -142
	button.offset_bottom = -78
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	button.modulate = Color(1.0, 1.0, 1.0, 0.94)
	button.pressed.connect(action)
	layer.add_child(button)

func _update_hud() -> void:
	if is_instance_valid(distance_label):
		distance_label.text = "%05d m" % int(distance)
	if is_instance_valid(score_label):
		score_label.text = "SCORE  %07d" % score
	if is_instance_valid(combo_label):
		combo_label.text = ("STYLE COMBO  x%d" % mini(5, 1 + int(combo / 3))) if combo > 1 else "BUILD YOUR COMBO"
		coins_label.text = "COINS  %03d" % (coins * (1 + upgrade_coin_bonus + int(food_level / 3)))
		lives_label.text = "SLED  " + "♥".repeat(lives) + "♡".repeat(maxi(0, 3 + upgrade_lives - lives))
	if is_instance_valid(hint_label) and not run_over:
		if jump_time > 0.0:
			hint_label.text = "JUMP!"
		elif slide_time > 0.0:
			hint_label.text = "SLIDE!"
		else:
			hint_label.text = "SWIPE  ← →  STEER     ↑ JUMP     ↓ SLIDE"

func _award_points(base_points: int, callout: String) -> void:
	combo += 1
	combo_timer = 3.2
	var multiplier := mini(5, 1 + int((combo - 1) / 3))
	var gained := base_points * multiplier
	score += gained
	if is_instance_valid(hint_label):
		hint_label.text = "%s  +%d  •  x%d" % [callout, gained, multiplier]
	_update_hud()

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.075, 0.11, 0.82)
	style.border_color = Color(0.75, 0.88, 0.95, 0.3)
	style.set_border_width_all(1)
	style.set_corner_radius_all(16)
	return style

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.96
	material.metallic = 0.0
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

func _add_rod_to(parent: Node3D, start: Vector3, finish: Vector3, radius: float, color: Color) -> void:
	var direction := finish - start
	var rod := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = direction.length()
	rod.mesh = mesh
	rod.position = (start + finish) * 0.5
	rod.quaternion = Quaternion(Vector3.UP, direction.normalized())
	rod.material_override = _material(color)
	parent.add_child(rod)
