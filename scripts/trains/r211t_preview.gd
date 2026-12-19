extends "res://scripts/trains/r211_preview.gd"

const GANGWAY_WIDTH := 0.88
const GANGWAY_HEIGHT := 2.0
const CREW_PARTITION_Z := -7.20
const FLOOR_OVERLAP := 0.055
const GANGWAY_CARS := ["Cab", "Intermediate", "Middle", "Fourth", "RearCab"]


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
	if _cab == null or _intermediate == null:
		return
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


func _update_lod() -> void:
	var occupied := _occupied_unit()
	if occupied == null:
		super._update_lod()
		return
	for level: Dictionary in _levels:
		var car: Node3D = level.car
		var proxy: Node3D = level.proxy
		var in_same_saloon := car.get_parent() == occupied
		car.visible = in_same_saloon
		proxy.visible = not in_same_saloon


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
