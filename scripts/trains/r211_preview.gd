extends Node3D

const CAB_PATH := "res://assets/trains/r211/r211a-cab.glb"
const INTERMEDIATE_PATH := "res://assets/trains/r211/r211a-intermediate.glb"
const CAB_LOD_PATH := "res://assets/trains/r211/r211a-cab-lod.glb"
const INTERMEDIATE_LOD_PATH := "res://assets/trains/r211/r211a-intermediate-lod.glb"
const DETAIL_IN_SQUARED := 34.0 * 34.0
const DETAIL_OUT_SQUARED := 43.0 * 43.0
const MEDIUM_IN_SQUARED := 58.0 * 58.0
const MEDIUM_OUT_SQUARED := 66.0 * 66.0
const CAB_BAYS := [-6.0902, -1.7722, 2.5458, 6.8638]
const INTERMEDIATE_BAYS := [-6.7678, -2.2560, 2.2558, 6.7677]
const FLOOR_Y := 1.1557
const CAR_PITCH := 18.4404
const UNIT_TAIL := 4.0 * CAR_PITCH
const UNIT_PITCH := 5.0 * CAR_PITCH
const BODY_HALF_LENGTH := 8.97
const BODY_HALF_WIDTH := 1.49225
const PLATFORM_EDGE := 1.62
const DOOR_WIDTH := 1.4612
const LEAF_TRAVEL := 0.744
const DOOR_SECONDS := 0.86

@export var cab_scene: PackedScene
@export var intermediate_scene: PackedScene
@export var cab_lod_scene: PackedScene
@export var intermediate_lod_scene: PackedScene
@export_file("*.glb") var cab_medium_path: String
@export_file("*.glb") var intermediate_medium_path: String

var _cab: PackedScene
var _intermediate: PackedScene
var _cab_lod: PackedScene
var _intermediate_lod: PackedScene
var _cab_medium: PackedScene
var _intermediate_medium: PackedScene
var _second_unit: Node3D
var _ground: StaticBody3D
var _levels: Array[Dictionary] = []
var _bays: Array[Dictionary] = []
var _indicators: Array[MeshInstance3D] = []
var _indicator_materials: Array[StandardMaterial3D] = []
var _indicator_state: int = 0
var _door_fraction: float = 0.0
var _door_target: float = 0.0
var _missing_assets: PackedStringArray
var _missing_leaves: int = 0
var _walker: CharacterBody3D
var _eye: Camera3D
var _orbit: Camera3D
var _caption: Label
var _status: Label
var _yaw: float = 2.56
var _tilt: float = 0.23
var _radius: float = 21.5
var _orbit_focus := Vector3(0, 1.83, -2.0)
var _is_walking: bool = false


func _ready() -> void:
	_build_track()
	_build_lights()
	_build_walker()
	_build_caption()
	_indicator_materials = [_indicator_material(Color(0.06, 0.07, 0.08), false),
		_indicator_material(Color(0.22, 0.90, 0.37), true),
		_indicator_material(Color(1.0, 0.26, 0.12), true)]
	_cab = _load_model(cab_scene, CAB_PATH)
	_intermediate = _load_model(intermediate_scene, INTERMEDIATE_PATH)
	_cab_lod = _load_model(cab_lod_scene, CAB_LOD_PATH, false)
	_intermediate_lod = _load_model(intermediate_lod_scene, INTERMEDIATE_LOD_PATH, false)
	if not cab_medium_path.is_empty():
		_cab_medium = _load_model(null, cab_medium_path, false)
	if not intermediate_medium_path.is_empty():
		_intermediate_medium = _load_model(null, intermediate_medium_path, false)
	_place_unit(self)
	_frame_orbit()
	_update_lod()
	_update_caption()


func _exit_tree() -> void:
	if _is_walking:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_TAB:
				_set_walking(not _is_walking)
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				if _is_walking:
					_set_walking(false)
					get_viewport().set_input_as_handled()
			KEY_E:
				set_doors_open(_door_target == 0.0)
			KEY_T:
				if not _is_walking:
					_toggle_second_unit()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0:
				if not _is_walking:
					var index: int = 9 if event.physical_keycode == KEY_0 else event.physical_keycode - KEY_1
					if index < (10 if _second_unit != null else 5):
						_orbit_focus.z = index * CAR_PITCH
						_radius = 20.0
						_frame_orbit()
			KEY_HOME:
				if not _is_walking:
					_frame_consist()
	if event is InputEventMouseMotion:
		if _is_walking:
			_walker.rotate_y(-event.relative.x * 0.0025)
			_eye.rotation.x = clampf(_eye.rotation.x - event.relative.y * 0.0025, -1.50, 1.50)
		elif event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_yaw -= event.relative.x * 0.008
			_tilt = clampf(_tilt + event.relative.y * 0.008, 0.03, 1.34)
			_frame_orbit()
	if event is InputEventMouseButton and event.pressed and not _is_walking:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_radius = maxf(_radius * 0.88, 3.5)
			_frame_orbit()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_radius = minf(_radius / 0.88, 180.0)
			_frame_orbit()


func _process(delta: float) -> void:
	_update_lod()
	if _door_fraction == _door_target:
		return
	_door_fraction = move_toward(_door_fraction, _door_target, delta / DOOR_SECONDS)
	_sync_indicators()
	_apply_door_opening()


func _apply_door_opening() -> void:
	var stroke := smoothstep(0.0, 1.0, _door_fraction)
	for bay: Dictionary in _bays:
		if not bay.has_pair:
			continue
		var forward: Node3D = bay.forward
		var rear: Node3D = bay.rear
		forward.position = bay.forward_start + stroke * bay.forward_travel
		rear.position = bay.rear_start + stroke * bay.rear_travel
		var barrier: CollisionShape3D = bay.barrier
		var has_passage := _door_target > 0.0 and _door_fraction >= 0.86
		if barrier.disabled != has_passage:
			barrier.set_deferred("disabled", has_passage)


func _physics_process(delta: float) -> void:
	if not _is_walking:
		return
	var strafe := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var ahead := float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	var step := Vector3(strafe, 0, ahead).limit_length() * 3.5
	var motion := _walker.global_basis * step
	_walker.velocity.x = motion.x
	_walker.velocity.z = motion.z
	_walker.velocity.y -= 9.8 * delta
	if _walker.is_on_floor() and Input.is_physical_key_pressed(KEY_SPACE):
		_walker.velocity.y = 3.2
	_walker.move_and_slide()


func set_doors_open(is_open: bool) -> void:
	if not is_open and _is_walking and _walker_in_doorway():
		_status.text = "Освободи дверной проём"
		return
	_door_target = 1.0 if is_open else 0.0
	_update_caption()


func _load_model(supplied_scene: PackedScene, path: String,
		is_required: bool = true) -> PackedScene:
	if supplied_scene != null:
		return supplied_scene
	if ResourceLoader.exists(path):
		return load(path) as PackedScene
	if is_required:
		_missing_assets.append(path.get_file())
	return null


func _place_unit(parent: Node3D) -> void:
	if _cab != null:
		_place_car(parent, "Cab", _cab, _cab_lod, _cab_medium, 0.0, CAB_BAYS)
		_place_car(parent, "RearCab", _cab, _cab_lod, _cab_medium, UNIT_TAIL, CAB_BAYS, true)
	if _intermediate != null:
		_place_car(parent, "Intermediate", _intermediate, _intermediate_lod, _intermediate_medium,
			CAR_PITCH, INTERMEDIATE_BAYS)
		_place_car(parent, "Middle", _intermediate, _intermediate_lod, _intermediate_medium,
			2.0 * CAR_PITCH, INTERMEDIATE_BAYS)
		_place_car(parent, "Fourth", _intermediate, _intermediate_lod, _intermediate_medium,
			3.0 * CAR_PITCH, INTERMEDIATE_BAYS)


func _toggle_second_unit() -> void:
	if _cab == null or _intermediate == null:
		return
	if _second_unit == null:
		_second_unit = Node3D.new()
		_second_unit.name = "Unit2"
		_second_unit.position.z = UNIT_PITCH
		add_child(_second_unit)
		_place_unit(_second_unit)
		_apply_door_opening()
	else:
		if _walker.position.z >= UNIT_TAIL + 0.5 * CAR_PITCH:
			_status.text = "Вернись к первым пяти вагонам, чтобы расцепить состав"
			return
		var second := _second_unit
		_levels = _levels.filter(func(level: Dictionary) -> bool:
			return not second.is_ancestor_of(level.car))
		_bays = _bays.filter(func(bay: Dictionary) -> bool:
			return not second.is_ancestor_of(bay.barrier))
		_indicators = _indicators.filter(func(indicator: MeshInstance3D) -> bool:
			return not second.is_ancestor_of(indicator))
		_missing_leaves = _bays.filter(func(bay: Dictionary) -> bool: return not bay.has_pair).size()
		remove_child(second)
		second.queue_free()
		_second_unit = null
	remove_child(_ground)
	_ground.queue_free()
	_build_track()
	_frame_consist()
	_update_caption()


func _place_car(parent: Node3D, car_name: String, model: PackedScene, lod: PackedScene,
		medium: PackedScene, along: float, centers: Array, is_reversed: bool = false) -> void:
	var car := model.instantiate() as Node3D
	car.name = car_name
	parent.add_child(car)
	car.position = Vector3(0, 0, along)
	car.rotation.y = PI if is_reversed else 0.0
	if lod != null:
		var proxy := _place_visual_lod(parent, car, lod, car_name + "LOD")
		var level := {"car": car, "proxy": proxy}
		if medium != null:
			level["a_medium"] = _place_visual_lod(parent, car, medium, car_name + "Mid")
		_levels.append(level)
	var indicator := car.find_child("Door_Status", true, false) as MeshInstance3D
	if indicator != null:
		indicator.material_override = _indicator_materials[_indicator_state]
		_indicators.append(indicator)
	var hull := StaticBody3D.new()
	hull.name = "WalkCollision"
	car.add_child(hull)
	_shape(hull, Vector3(0, FLOOR_Y - 0.06, 0),
		Vector3(2.0 * BODY_HALF_WIDTH, 0.12, 2.0 * BODY_HALF_LENGTH))
	for end: float in [-BODY_HALF_LENGTH, BODY_HALF_LENGTH]:
		_shape(hull, Vector3(0, FLOOR_Y + 1.15, end),
			Vector3(2.0 * BODY_HALF_WIDTH, 2.3, 0.14))
	for side: int in [-1, 1]:
		var last_edge := -BODY_HALF_LENGTH
		for index: int in range(centers.size()):
			var center: float = centers[index]
			var edge: float = center - 0.5 * DOOR_WIDTH
			_wall(hull, side, last_edge, edge)
			_door_bay(car, hull, side, center, index + 1)
			last_edge = center + 0.5 * DOOR_WIDTH
		_wall(hull, side, last_edge, BODY_HALF_LENGTH)
	var light := OmniLight3D.new()
	car.add_child(light)
	light.position.y = 2.62
	light.light_color = Color(0.90, 0.95, 1.0)
	light.light_energy = 0.56
	light.omni_range = 6.0


func _place_visual_lod(parent: Node3D, car: Node3D, model: PackedScene, label: String) -> Node3D:
	var visual := model.instantiate() as Node3D
	visual.name = label
	visual.transform = car.transform
	visual.hide()
	parent.add_child(visual)
	return visual


func _update_lod() -> void:
	var active_camera := get_viewport().get_camera_3d()
	if active_camera == null:
		return
	for level: Dictionary in _levels:
		var car: Node3D = level.car
		var proxy: Node3D = level.proxy
		var medium: Node3D = level.get("a_medium")
		var local := car.to_local(active_camera.global_position)
		var nearest := local.clamp(Vector3(-BODY_HALF_WIDTH, 0, -BODY_HALF_LENGTH),
			Vector3(BODY_HALF_WIDTH, 3.665, BODY_HALF_LENGTH))
		var distance := local.distance_squared_to(nearest)
		var full_limit := DETAIL_OUT_SQUARED if car.visible else DETAIL_IN_SQUARED
		var medium_limit := MEDIUM_IN_SQUARED if proxy.visible else MEDIUM_OUT_SQUARED
		var show_full := distance <= full_limit
		var show_medium := medium != null and not show_full and distance <= medium_limit
		car.visible = show_full
		proxy.visible = not show_full and not show_medium
		if medium != null:
			medium.visible = show_medium


func _wall(hull: StaticBody3D, side: int, from: float, to: float) -> void:
	var width := to - from
	_shape(hull, Vector3(side * (BODY_HALF_WIDTH - 0.04), FLOOR_Y + 1.15, (from + to) * 0.5),
		Vector3(0.08, 2.3, width))


func _door_bay(car: Node3D, hull: StaticBody3D, side: int, center: float, index: int) -> void:
	var tag := "Door_%s_%02d_" % ["L" if side < 0 else "R", index]
	var forward := car.find_child(tag + "F", true, false) as Node3D
	var rear := car.find_child(tag + "R", true, false) as Node3D
	var barrier := _shape(hull, Vector3(side * (BODY_HALF_WIDTH - 0.04), FLOOR_Y + 1.15, center),
		Vector3(0.08, 2.3, DOOR_WIDTH))
	var has_pair := forward != null and rear != null
	var bay := {
		"has_pair": has_pair,
		"center": to_local(car.to_global(Vector3(side * BODY_HALF_WIDTH, FLOOR_Y, center))),
		"barrier": barrier,
	}
	if has_pair:
		bay.merge({
			"forward": forward, "rear": rear,
			"forward_start": forward.position, "rear_start": rear.position,
			"forward_travel": _leaf_offset(car, forward, -LEAF_TRAVEL),
			"rear_travel": _leaf_offset(car, rear, LEAF_TRAVEL),
		})
	else:
		_missing_leaves += 1
	_bays.append(bay)


func _leaf_offset(car: Node3D, leaf: Node3D, shift: float) -> Vector3:
	var carrier := leaf.get_parent() as Node3D
	return carrier.global_basis.inverse() * (car.global_basis * Vector3(0, 0, shift))


func _sync_indicators() -> void:
	var state: int = 0
	if _door_fraction > 0.1:
		state = 2 if _door_target == 0.0 else 1
	if state != _indicator_state:
		_indicator_state = state
		for indicator: MeshInstance3D in _indicators:
			indicator.material_override = _indicator_materials[state]


func _indicator_material(color: Color, is_lit: bool) -> StandardMaterial3D:
	var material := _material(color, 0.52)
	material.emission_enabled = is_lit
	material.emission = color
	material.emission_energy_multiplier = 1.05
	return material


func _walker_in_doorway() -> bool:
	var feet := _walker.position
	for bay: Dictionary in _bays:
		var opening: Vector3 = bay.center
		if bay.has_pair and absf(feet.x - opening.x) < 0.35 \
				and absf(feet.z - opening.z) < 0.5 * DOOR_WIDTH + 0.25:
			return true
	return false


func _build_walker() -> void:
	_walker = CharacterBody3D.new()
	_walker.name = "Walker"
	_walker.collision_layer = 2
	_walker.collision_mask = 1
	add_child(_walker)
	_walker.position = Vector3(3.0, FLOOR_Y + 0.001, CAB_BAYS[0])
	_walker.rotation.y = PI / 2.0
	var capsule := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.24
	shape.height = 1.68
	capsule.shape = shape
	capsule.position.y = shape.height * 0.5
	_walker.add_child(capsule)
	_eye = Camera3D.new()
	_eye.position.y = 1.59
	_eye.near = 0.06
	_eye.far = 120.0
	_walker.add_child(_eye)
	_orbit = Camera3D.new()
	_orbit.near = 0.10
	_orbit.far = 270.0
	_orbit.fov = 53.0
	add_child(_orbit)


func _set_walking(is_walking: bool) -> void:
	_is_walking = is_walking
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if is_walking else Input.MOUSE_MODE_VISIBLE
	if is_walking:
		_eye.make_current()
	else:
		_orbit.make_current()
	_update_caption()


func _frame_orbit() -> void:
	var ray := Vector3(sin(_yaw) * cos(_tilt), sin(_tilt), cos(_yaw) * cos(_tilt))
	_orbit.position = _orbit_focus + ray * _radius
	_orbit.look_at(_orbit_focus)
	if not _is_walking:
		_orbit.make_current()


func _frame_consist() -> void:
	_orbit_focus.z = _center_z()
	_yaw = PI * 0.42
	_radius = 85.0 if _second_unit == null else 153.0
	_frame_orbit()


func _center_z() -> float:
	return 0.5 * (UNIT_TAIL if _second_unit == null else UNIT_TAIL + UNIT_PITCH)


func _build_track() -> void:
	var length := 2.0 * _center_z() + 24.0
	var center := _center_z()
	_ground = StaticBody3D.new()
	add_child(_ground)
	var cement := _material(Color(0.24, 0.26, 0.28), 0.92)
	var yellow := _material(Color(0.75, 0.57, 0.17), 0.82)
	var ballast := _material(Color(0.11, 0.12, 0.13), 1.0)
	var steel := _material(Color(0.29, 0.32, 0.34), 0.39, 0.68)
	var stone := _material(Color(0.28, 0.27, 0.25), 0.90)
	var bed := Vector3(16, 0.46, length + 4)
	_box(_ground, Vector3(0, -0.59, center), bed, ballast)
	_shape(_ground, Vector3(0, -0.59, center), bed)
	for side: float in [-1.0, 1.0]:
		var platform := Vector3(side * (PLATFORM_EDGE + 2.25), FLOOR_Y - 0.48, center)
		var deck := Vector3(4.5, 0.96, length)
		_shape(_ground, platform, deck)
		_box(_ground, platform, deck, cement)
		_box(_ground, Vector3(side * (PLATFORM_EDGE + 0.175), FLOOR_Y + 0.003, center),
			Vector3(0.35, 0.006, length), yellow)
		_box(_ground, Vector3(side * 0.7175, -0.071, center), Vector3(0.074, 0.142, length), steel)
	var concrete := BoxMesh.new()
	concrete.size = Vector3(2.25, 0.16, 0.24)
	concrete.material = stone
	var ties := MultiMesh.new()
	ties.transform_format = MultiMesh.TRANSFORM_3D
	ties.mesh = concrete
	ties.instance_count = int(length / 0.72)
	for index: int in range(ties.instance_count):
		ties.set_instance_transform(index, Transform3D(Basis.IDENTITY,
			Vector3(0, -0.24, center + (index - (ties.instance_count - 1) * 0.5) * 0.72)))
	var sleepers := MultiMeshInstance3D.new()
	sleepers.multimesh = ties
	_ground.add_child(sleepers)


func _build_lights() -> void:
	var world := WorldEnvironment.new()
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color(0.16, 0.19, 0.23)
	var dome := Sky.new()
	dome.radiance_size = Sky.RADIANCE_SIZE_128
	dome.process_mode = Sky.PROCESS_MODE_QUALITY
	var fill_card := ProceduralSkyMaterial.new()
	fill_card.sky_top_color = Color(0.35, 0.48, 0.64)
	fill_card.sky_horizon_color = Color(0.73, 0.77, 0.81)
	fill_card.ground_horizon_color = Color(0.34, 0.37, 0.40)
	fill_card.ground_bottom_color = Color(0.16, 0.19, 0.23)
	dome.sky_material = fill_card
	air.sky = dome
	air.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.78, 0.85, 0.94)
	air.ambient_light_energy = 0.70
	world.environment = air
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, -26, 0)
	sun.light_energy = 0.96
	sun.light_color = Color(1.0, 0.94, 0.83)
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-19, 155, 0)
	fill.light_energy = 0.38
	fill.light_color = Color(0.79, 0.87, 1.0)
	add_child(fill)


func _build_caption() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 18)
	var glass := StyleBoxFlat.new()
	glass.bg_color = Color(0.055, 0.076, 0.105, 0.90)
	glass.content_margin_left = 14
	glass.content_margin_right = 14
	glass.content_margin_top = 9
	glass.content_margin_bottom = 9
	panel.add_theme_stylebox_override("panel", glass)
	layer.add_child(panel)
	var text := VBoxContainer.new()
	panel.add_child(text)
	var title := Label.new()
	title.text = "R211A   /   Проверка модели"
	title.add_theme_font_size_override("font_size", 22)
	text.add_child(title)
	_caption = Label.new()
	_caption.add_theme_font_size_override("font_size", 17)
	text.add_child(_caption)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 16)
	_status.modulate = Color(0.79, 0.87, 0.94)
	text.add_child(_status)


func _update_caption() -> void:
	_caption.text = ("WASD: идти   Мышь: смотреть   Esc: обзор"
		if _is_walking else "ПКМ: вращать   Колесо: приблизить   Tab: выйти на перрон")
	if not _missing_assets.is_empty():
		_status.text = "Не загружены: " + ", ".join(_missing_assets)
	elif _missing_leaves > 0:
		_status.text = "E: двери   Неполные пары: %d" % _missing_leaves
	else:
		var action := "E: %s двери" % ["закрыть" if _door_target > 0.0 else "открыть"]
		var cars := "1–5" if _second_unit == null else "1–0"
		_status.text = action if _is_walking else action + "   %s: вагон   Home: обзор   T: 5/10" % cars


func _shape(body: StaticBody3D, center: Vector3, size: Vector3) -> CollisionShape3D:
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	collision.position = center
	body.add_child(collision)
	return collision


func _box(parent: Node3D, center: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = center
	parent.add_child(instance)


func _material(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material
