extends "res://scripts/trains/r211_preview.gd"

const Serial := preload("res://scripts/trains/r211t_serial.gd")

const GANGWAY_WIDTH := 0.88
const GANGWAY_HEIGHT := 2.0
const CREW_PARTITION_Z := -7.20
const FLOOR_OVERLAP := 0.055
const GANGWAY_CARS := ["Cab", "Intermediate", "Middle", "Fourth", "RearCab"]
const MID_CAB_PATH := "res://assets/trains/r211t/r211t-cab-mid.glb"
const MID_INTERMEDIATE_PATH := "res://assets/trains/r211t/r211t-intermediate-mid.glb"
const MID_HIGH_IN_SQ := 18.0 * 18.0
const MID_HIGH_OUT_SQ := 25.0 * 25.0
const MID_FAR_IN_SQ := 46.0 * 46.0
const MID_FAR_OUT_SQ := 62.0 * 62.0
const HIGH := 0
const MID := 1
const FAR := 2
const CAR_BOUNDARY_DEADBAND := 0.60

@export var cab_mid_scene: PackedScene
@export var intermediate_mid_scene: PackedScene
@export var interior_distance_lod: bool = true

var _cab_mid: PackedScene
var _intermediate_mid: PackedScene
var _tracked_unit: Node3D
var _tracked_car: int = -1


func _ready() -> void:
	_cab_mid = _load_model(cab_mid_scene, MID_CAB_PATH, false)
	_intermediate_mid = _load_model(intermediate_mid_scene, MID_INTERMEDIATE_PATH, false)
	super._ready()


func _load_model(supplied_scene: PackedScene, path: String,
		is_required: bool = true) -> PackedScene:
	var variant_path := path.replace("/r211/", "/r211t/").replace("r211a-", "r211t-")
	return super._load_model(supplied_scene, variant_path, is_required)


func _build_caption() -> void:
	super._build_caption()
	var title := _caption.get_parent().get_child(0) as Label
	title.text = "R211T   /   Проверка модели"


func _place_unit(parent: Node3D) -> void:
	super._place_unit(parent)
	_add_mid_models(parent)
	if _cab == null or _intermediate == null:
		return
	for index in GANGWAY_CARS.size():
		var car := parent.get_node(GANGWAY_CARS[index]) as Node3D
		Serial.apply(car, Serial.serial_for_coach(index, parent == _second_unit))
	for cab_name: String in ["Cab", "RearCab"]:
		var crew_hull := parent.get_node(cab_name + "/WalkCollision") as StaticBody3D
		_shape(crew_hull, Vector3(0, FLOOR_Y + 1.15, CREW_PARTITION_Z),
			Vector3(2.0 * BODY_HALF_WIDTH, 2.3, 0.086))
	var bridges := StaticBody3D.new()
	bridges.name = "GangwayWalk"
	parent.add_child(bridges)
	for index: int in range(GANGWAY_CARS.size() - 1):
		var lead := parent.get_node(GANGWAY_CARS[index]) as Node3D
		var follow := parent.get_node(GANGWAY_CARS[index + 1]) as Node3D
		_open_bulkhead(lead, BODY_HALF_LENGTH)
		var following_end := BODY_HALF_LENGTH if index == 3 else -BODY_HALF_LENGTH
		_open_bulkhead(follow, following_end)
		_bridge_floor(bridges, (index + 0.5) * CAR_PITCH)


func _add_mid_models(section: Node3D) -> void:
	for level: Dictionary in _levels:
		var car: Node3D = level.car
		if car.get_parent() != section:
			continue
		var asset := _cab_mid if car.name == "Cab" or car.name == "RearCab" else _intermediate_mid
		if asset == null:
			continue
		var model := asset.instantiate() as Node3D
		model.name = str(car.name) + "Mid"
		model.transform = car.transform
		model.hide()
		section.add_child(model)
		level["mid"] = model


func _update_lod() -> void:
	var occupied := _occupied_unit()
	var occupied_car := -1
	if occupied != null and interior_distance_lod:
		occupied_car = _track_interior_car(occupied)
	else:
		_tracked_unit = null
	var camera := get_viewport().get_camera_3d().global_position
	for level: Dictionary in _levels:
		var car: Node3D = level.car
		var stage_before: int = level.get("stage", -1)
		var stage: int
		if occupied != null:
			var same_unit := car.get_parent() == occupied
			if not same_unit:
				stage = FAR
			elif occupied_car < 0 or not level.has("mid"):
				stage = HIGH
			else:
				var car_number := roundi(car.position.z / CAR_PITCH)
				stage = HIGH if absi(car_number - occupied_car) <= 1 else MID
		else:
			var local := car.to_local(camera)
			var nearest := local.clamp(Vector3(-BODY_HALF_WIDTH, 0, -BODY_HALF_LENGTH),
				Vector3(BODY_HALF_WIDTH, 3.665, BODY_HALF_LENGTH))
			var distance := local.distance_squared_to(nearest)
			stage = _next_stage(distance, stage_before, level.has("mid"))
		if stage != stage_before:
			var proxy: Node3D = level.proxy
			car.visible = stage == HIGH
			proxy.visible = stage == FAR
			if level.has("mid"):
				var model: Node3D = level.mid
				model.visible = stage == MID
			level["stage"] = stage


func _next_stage(distance_sq: float, stage_before: int, has_mid: bool) -> int:
	if not has_mid:
		var old_limit := DETAIL_OUT_SQUARED if stage_before in [-1, HIGH] else DETAIL_IN_SQUARED
		return HIGH if distance_sq <= old_limit else FAR
	var high_limit := MID_HIGH_OUT_SQ if stage_before == HIGH else MID_HIGH_IN_SQ
	if distance_sq <= high_limit:
		return HIGH
	var mid_limit := MID_FAR_OUT_SQ if stage_before in [HIGH, MID] else MID_FAR_IN_SQ
	return MID if distance_sq <= mid_limit else FAR


func _track_interior_car(occupied: Node3D) -> int:
	var along := occupied.to_local(_walker.global_position).z
	if _tracked_unit != occupied or absf(along - _tracked_car * CAR_PITCH) > CAR_PITCH * 0.5 + CAR_BOUNDARY_DEADBAND:
		_tracked_unit = occupied
		_tracked_car = clampi(roundi(along / CAR_PITCH), 0, GANGWAY_CARS.size() - 1)
	return _tracked_car


func _occupied_unit() -> Node3D:
	if get_viewport().get_camera_3d() != _eye:
		return null
	var feet := _walker.position
	if absf(feet.x) >= BODY_HALF_WIDTH - 0.06 or feet.y < FLOOR_Y - 0.04 or feet.y > FLOOR_Y + 1.0:
		return null
	if feet.z >= -BODY_HALF_LENGTH and feet.z <= UNIT_TAIL + BODY_HALF_LENGTH:
		return self
	if _second_unit != null:
		var relative := feet.z - _second_unit.position.z
		if relative >= -BODY_HALF_LENGTH and relative <= UNIT_TAIL + BODY_HALF_LENGTH:
			return _second_unit
	return null


func _open_bulkhead(car: Node3D, open_end: float) -> void:
	var hull := car.get_node("WalkCollision") as StaticBody3D
	for child: Node in hull.get_children():
		var blocker := child as CollisionShape3D
		if is_zero_approx(blocker.position.x) and is_equal_approx(blocker.position.z, open_end):
			hull.remove_child(blocker)
			blocker.queue_free()

	var half_passage := 0.5 * GANGWAY_WIDTH
	var wall_width := BODY_HALF_WIDTH - half_passage
	for side: int in [-1, 1]:
		var shoulder_center := side * (half_passage + 0.5 * wall_width)
		_shape(hull, Vector3(shoulder_center, FLOOR_Y + 1.15, open_end),
			Vector3(wall_width, 2.3, 0.14))
	var header_height := 2.3 - GANGWAY_HEIGHT
	_shape(hull, Vector3(0, FLOOR_Y + GANGWAY_HEIGHT + 0.5 * header_height, open_end),
		Vector3(GANGWAY_WIDTH, header_height, 0.14))


func _bridge_floor(bridge: StaticBody3D, along: float) -> void:
	var length := CAR_PITCH - 2.0 * BODY_HALF_LENGTH + 2.0 * FLOOR_OVERLAP
	_shape(bridge, Vector3(0, FLOOR_Y - 0.06, along), Vector3(GANGWAY_WIDTH, 0.12, length))
	for side: int in [-1, 1]:
		var edge := side * (GANGWAY_WIDTH * 0.5 + 0.045)
		_shape(bridge, Vector3(edge, FLOOR_Y + 0.5 * GANGWAY_HEIGHT, along),
			Vector3(0.09, GANGWAY_HEIGHT, length))
