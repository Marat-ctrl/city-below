extends SceneTree

const SCENE = "res://scenes/r211_preview.tscn"
const CAB = "res://assets/trains/r211/r211a-cab.glb"
const TRAILER = "res://assets/trains/r211/r211a-intermediate.glb"
const CAB_LOD = "res://assets/trains/r211/r211a-cab-lod.glb"
const TRAILER_LOD = "res://assets/trains/r211/r211a-intermediate-lod.glb"
const CAB_MID = "res://assets/trains/r211/r211a-cab-mid.glb"
const TRAILER_MID = "res://assets/trains/r211/r211a-intermediate-mid.glb"

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not ResourceLoader.exists(SCENE):
		_check(false, "F6 inspection scene does not exist")
		quit(_failures)
		return

	var scene: PackedScene = load(SCENE)
	var inspection: Node3D = scene.instantiate()
	var args := OS.get_cmdline_user_args()
	var use_mid := "--mid" in args
	var use_assets := use_mid or "--assets" in args
	var use_lod := use_mid or not use_assets or "--lod" in args
	if use_assets:
		if not ResourceLoader.exists(CAB) or not ResourceLoader.exists(TRAILER):
			_check(false, "both original R211A GLBs must be imported for --assets")
			inspection.free()
			quit(_failures)
			return
		if use_lod and (not ResourceLoader.exists(CAB_LOD) or not ResourceLoader.exists(TRAILER_LOD)):
			_check(false, "both reduced GLBs must be imported for --lod")
			inspection.free()
			quit(_failures)
			return
		if use_mid and (not ResourceLoader.exists(CAB_MID) or not ResourceLoader.exists(TRAILER_MID)):
			_check(false, "both intermediate-detail GLBs must be imported for --mid")
			inspection.free()
			quit(_failures)
			return
	else:
		inspection.cab_lod_scene = _proxy_fixture()
		inspection.intermediate_lod_scene = _proxy_fixture()
		inspection.cab_scene = _car_fixture([-6.0902, -1.7722, 2.5458, 6.8638])
		inspection.intermediate_scene = _car_fixture([-6.7678, -2.2560, 2.2558, 6.7677])

	if not use_mid:
		inspection.cab_medium_path = ""
		inspection.intermediate_medium_path = ""

	root.add_child(inspection)
	await physics_frame
	await physics_frame
	var cab := inspection.get_node("Cab") as Node3D
	var intermediate := inspection.get_node("Intermediate") as Node3D
	var middle := inspection.get_node_or_null("Middle") as Node3D
	var fourth := inspection.get_node_or_null("Fourth") as Node3D
	var rear := inspection.get_node_or_null("RearCab") as Node3D
	_check(middle != null and fourth != null and rear != null,
		"F6 shows a five-car A–B–B–B–A unit")
	if middle == null or fourth == null or rear == null:
		inspection.queue_free()
		quit(_failures)
		return
	_check(is_equal_approx(rear.position.z, 73.7616), "rear cab keeps four full car pitches")
	_check((rear.transform.basis * Vector3.FORWARD).is_equal_approx(Vector3.BACK),
		"the rear cab faces the opposite direction")
	_check(is_equal_approx(intermediate.position.z - cab.position.z, 18.4404),
		"car centers use the 18.4404 m pitch")
	var leaf_checks: Array[Dictionary] = []
	for car: Node3D in [cab, intermediate, middle, fourth, rear]:
		for side: String in ["L", "R"]:
			for bay: int in range(1, 5):
				for direction: String in ["F", "R"]:
					var leaf_name := "Door_%s_%02d_%s" % [side, bay, direction]
					var leaf := car.find_child(leaf_name, true, false) as Node3D
					_check(leaf != null, "%s contains %s" % [car.name, leaf_name])
					if leaf == null:
						continue
					if use_assets:
						var geometry := leaf.find_children("*", "MeshInstance3D", true, false)
						_check(leaf is MeshInstance3D or not geometry.is_empty(),
							"%s has render geometry, not only a named pivot" % leaf_name)
					leaf_checks.append({
						"leaf": leaf,
						"position": leaf.global_position,
						"shift": (-0.744 if direction == "F" else 0.744) * (-1.0 if car == rear else 1.0),
					})

	if use_mid:
		await _check_mid_levels(inspection, [cab, intermediate, middle, fourth, rear])
	elif use_lod:
		await _check_level_switches(inspection, [cab, intermediate, middle, fourth, rear])

	var indicator := cab.find_child("Door_Status", true, false) as MeshInstance3D
	if indicator != null:
		_check(_indicator_is_dark(indicator), "closed doors leave the indicators dark")
	_check(_side_hit(inspection, -6.0902, 1.0), "closed cab bay stops the player")
	_check(_side_hit(inspection, 16.1846, -1.0), "closed intermediate bay stops the player")
	_press(KEY_E)
	await create_timer(1.0).timeout
	await physics_frame
	await physics_frame
	if indicator != null:
		var color := _indicator_color(indicator)
		_check(color.g > 0.50 and color.g > color.r * 2.0, "open doors show green")
	_check(not _side_hit(inspection, -6.0902, 1.0), "open cab bay clears the right-side door")
	_check(not _side_hit(inspection, 16.1846, -1.0), "open intermediate bay clears its left-side door")
	_check(_side_hit(inspection, -3.9312, 1.0), "closed body between two open bays stays solid")
	_check(not _side_hit(inspection, 79.8518, 1.0), "the far cab clears its reversed bay")
	for spec: Dictionary in leaf_checks:
		var leaf: Node3D = spec.leaf
		var shift: Vector3 = leaf.global_position - spec.position
		_check(shift.is_equal_approx(Vector3(0, 0, spec.shift)), "%s slides along Z" % leaf.name)

	_press(KEY_E)
	await create_timer(0.1).timeout
	if indicator != null:
		var color := _indicator_color(indicator)
		_check(color.r > 0.50 and color.r > color.g * 2.0, "closing doors show red")
	await create_timer(0.9).timeout
	await physics_frame
	await physics_frame
	if indicator != null:
		_check(_indicator_is_dark(indicator), "indicators go dark once the doors close")
	_check(_side_hit(inspection, -6.0902, 1.0), "reclosed bay restores collision")
	for spec: Dictionary in leaf_checks:
		var leaf: Node3D = spec.leaf
		_check(leaf.global_position.is_equal_approx(spec.position), "%s returns to its pivot" % leaf.name)

	var player := inspection.get_node("Walker") as CharacterBody3D
	var overview := root.get_camera_3d()
	_press(KEY_TAB)
	_check(root.get_camera_3d().get_parent() == player, "Tab selects the walking camera")
	_press(KEY_ESCAPE)
	_check(root.get_camera_3d() == overview, "Escape restores the same orbit view")
	_press(KEY_E)
	await create_timer(1.0).timeout
	_press(KEY_HOME)
	await process_frame
	await process_frame
	_press(KEY_TAB)
	player.global_position = Vector3(1.49, 1.156, -6.0902)
	await process_frame
	await process_frame
	_check(cab.visible, "walking inside the envelope always keeps full geometry")
	_press(KEY_E)
	await create_timer(1.0).timeout
	await physics_frame
	_check(not _side_hit(inspection, -6.0902, 1.0), "doors stay open while the player stands in the opening")
	_press(KEY_ESCAPE)
	player.global_position = Vector3(3.0, 1.156, -6.0902)
	await _walk_across(inspection, player)
	_check(player.position.x < 0.88 and player.position.y > 1.14,
		"walking from the platform reaches the saloon without falling")
	if "--ten" in OS.get_cmdline_user_args():
		await _check_two_units(inspection, use_mid)
	inspection.queue_free()
	await process_frame
	if not use_assets:
		await _missing_leaf(scene)
	print("R211A inspection: %d/%d checks passed%s" % [
		_checks - _failures, _checks, " with imported GLBs" if use_assets else " with fixture cars"])
	quit(1 if _failures else 0)


func _check_mid_levels(inspection: Node3D, cars: Array) -> void:
	var camera := root.get_camera_3d()
	for car: Node3D in cars:
		var variant := CAB_MID if car.name in ["Cab", "RearCab"] else TRAILER_MID
		var medium := inspection.get_node_or_null(str(car.name) + "Mid") as Node3D
		var far := inspection.get_node_or_null(str(car.name) + "LOD") as Node3D
		_check(medium != null and medium.scene_file_path == variant,
			"%s has the correct imported medium model" % car.name)
		if medium == null or far == null:
			continue
		_check(medium.transform.is_equal_approx(car.transform),
			"%s medium keeps full model placement and orientation" % car.name)
		_check(not medium.find_children("*", "MeshInstance3D", true, false).is_empty(),
			"%s medium is not an empty placeholder" % car.name)
		camera.global_position = Vector3(12, 2, car.global_position.z)
		await process_frame
		await process_frame
		_check(car.visible and not medium.visible and not far.visible,
			"%s shows only full geometry up close" % car.name)
		camera.global_position.x = 52.0
		await process_frame
		await process_frame
		_check(not car.visible and medium.visible and not far.visible,
			"%s shows only medium geometry at platform distance" % car.name)
		camera.global_position.x = 88.0
		await process_frame
		await process_frame
		_check(not car.visible and not medium.visible and far.visible,
			"%s shows only the low detail model in the distance" % car.name)
		camera.global_position.x = 52.0
		await process_frame
		await process_frame
		_check(not car.visible and medium.visible and not far.visible,
			"%s returns from far to medium" % car.name)

	var cab := cars[0] as Node3D
	var cab_mid := inspection.get_node_or_null("CabMid") as Node3D
	var cab_far := inspection.get_node_or_null("CabLOD") as Node3D
	if cab_mid == null or cab_far == null:
		return
	camera.global_position = Vector3(52, 2, 0)
	await process_frame
	await process_frame
	await physics_frame
	_check(cab_mid.visible and _side_hit(inspection, -6.0902, 1.0),
		"closed doors keep collision while only the medium model is shown")
	camera.global_position.x = 40.0
	await process_frame
	await process_frame
	_check(cab_mid.visible, "returning medium stays stable in the near deadband")
	camera.global_position.x = 30.0
	await process_frame
	await process_frame
	_check(cab.visible and not cab_mid.visible, "crossing the near deadband restores full detail")
	camera.global_position.x = 40.0
	await process_frame
	await process_frame
	_check(cab.visible, "full detail stays stable in the same near deadband")
	camera.global_position.x = 88.0
	await process_frame
	await process_frame
	camera.global_position.x = 64.0
	await process_frame
	await process_frame
	_check(cab_far.visible, "far model stays stable in the outer deadband")
	inspection.set_doors_open(true)
	await create_timer(1.0).timeout
	await physics_frame
	_check(cab_far.visible and not _side_hit(inspection, -6.0902, 1.0),
		"opening actually clears the door collision even when only far detail is rendered")
	_check(_side_hit(inspection, -3.9312, 1.0), "the far tier does not remove sidewall collision")
	var floor_query := PhysicsRayQueryParameters3D.create(Vector3(0, 2.0, 0), Vector3(0, 1.0, 0), 1)
	_check(not inspection.get_world_3d().direct_space_state.intersect_ray(floor_query).is_empty(),
		"the walkable car floor remains active in the far tier")
	inspection.set_doors_open(false)
	await create_timer(1.0).timeout
	await physics_frame
	_check(cab_far.visible and _side_hit(inspection, -6.0902, 1.0),
		"closing restores the physical barrier without rendering the high model")
	_press(KEY_HOME)


func _check_level_switches(inspection: Node3D, cars: Array) -> void:
	_press(KEY_HOME)
	await process_frame
	await process_frame
	for i: int in range(cars.size()):
		var car := cars[i] as Node3D
		var proxy := inspection.get_node_or_null(str(car.name) + "LOD") as Node3D
		_check(proxy != null and proxy.visible and not car.visible, "Home uses only %s proxy" % car.name)
	for i: int in range(cars.size()):
		var car := cars[i] as Node3D
		var proxy := inspection.get_node_or_null(str(car.name) + "LOD") as Node3D
		if proxy == null:
			continue
		_press((KEY_1 + i) as Key)
		await process_frame
		await process_frame
		_check(car.visible and not proxy.visible, "close inspection selects full %s" % car.name)
	_press(KEY_HOME)
	await process_frame
	await process_frame
	var lead := cars[0] as Node3D
	var lead_proxy := inspection.get_node_or_null("CabLOD") as Node3D
	if lead_proxy == null:
		return
	var camera := root.get_camera_3d()
	camera.position = Vector3(0, 2, -40)
	await process_frame
	await process_frame
	_check(lead.visible, "detail distance is measured from the nose, not the car center")
	camera.position = Vector3(40, 2, 0)
	await process_frame
	await process_frame
	_check(lead.visible, "full geometry stays on inside the deadband")
	camera.position = Vector3(46, 2, 0)
	await process_frame
	await process_frame
	_check(lead_proxy.visible and not lead.visible, "beyond the deadband only the proxy draws")
	camera.position = Vector3(40, 2, 0)
	await process_frame
	await process_frame
	_check(lead_proxy.visible, "the proxy also stays on inside the deadband")
	camera.position = Vector3(35.3, 2, 0)
	await process_frame
	await process_frame
	_check(lead.visible and not lead_proxy.visible, "closing distance restores full geometry")
	_press(KEY_HOME)


func _check_two_units(inspection: Node3D, use_mid: bool) -> void:
	_check(not inspection.has_node("Unit2"), "the second unit is absent until requested")
	_press(KEY_TAB)
	_press(KEY_T)
	_check(not inspection.has_node("Unit2"), "T does not change train length during walking")
	_press(KEY_ESCAPE)
	_press(KEY_T)
	await process_frame
	await process_frame
	var unit := inspection.get_node_or_null("Unit2") as Node3D
	_check(unit != null, "T couples a second A–B–B–B–A unit")
	if unit == null:
		return
	var nose := unit.get_node("Cab") as Node3D
	var tail := unit.get_node("RearCab") as Node3D
	var first_tail := inspection.get_node("RearCab") as Node3D
	_check(is_equal_approx(nose.global_position.z - first_tail.global_position.z, 18.4404),
		"the coupled heads keep one full car pitch")
	_check(is_equal_approx(tail.global_position.z, 165.9636), "the far head is at the tenth car center")
	_check(nose.global_basis.z.dot(first_tail.global_basis.z) < -0.999,
		"the adjacent cab fronts face toward each other")
	var platform := PhysicsRayQueryParameters3D.create(Vector3(3, 2, 165.96), Vector3(3, 0.8, 165.96), 1)
	await physics_frame
	_check(not inspection.get_world_3d().direct_space_state.intersect_ray(platform).is_empty(),
		"coupling extends the physical platform through the far end")
	_press(KEY_HOME)
	await process_frame
	await process_frame
	_check((unit.get_node("RearCabLOD") as Node3D).visible and not tail.visible,
		"the second unit uses LOD in the whole-consist view")
	if use_mid:
		var medium := unit.get_node_or_null("RearCabMid") as Node3D
		var camera := root.get_camera_3d()
		camera.global_position = Vector3(52, 2, tail.global_position.z)
		await process_frame
		await process_frame
		_check(medium != null and medium.visible and not tail.visible and
			not (unit.get_node("RearCabLOD") as Node3D).visible,
			"the tenth car switches from far to medium with the rest of the consist")
	_press(KEY_0)
	await process_frame
	await process_frame
	_check(tail.visible, "0 focuses the tenth car and restores its detailed model")
	await physics_frame
	_check(not _side_hit(inspection, 172.0538, -1.0), "the second unit inherits open doors")

	var walker := inspection.get_node("Walker") as CharacterBody3D
	var origin := walker.position
	walker.position = Vector3(3, 1.156, 100)
	_press(KEY_T)
	_check(inspection.has_node("Unit2") and walker.position == Vector3(3, 1.156, 100),
		"the second unit is not removed under the player")
	walker.position = origin
	_press(KEY_T)
	await process_frame
	await physics_frame
	_check(not inspection.has_node("Unit2"), "T returns the train to one unit")
	_check(inspection.get_world_3d().direct_space_state.intersect_ray(platform).is_empty(),
		"removal does not leave a ghost platform extension")


func _walk_across(inspection: Node3D, player: CharacterBody3D) -> void:
	inspection.set_physics_process(false)
	for _step: int in range(48):
		await physics_frame
		player.velocity = Vector3(-3.0, -0.6, 0)
		player.move_and_slide()


func _missing_leaf(scene: PackedScene) -> void:
	var inspection: Node3D = scene.instantiate()
	inspection.cab_scene = _car_fixture([-6.0902, -1.7722, 2.5458, 6.8638], "Door_R_01_F")
	inspection.intermediate_scene = _car_fixture([-6.7678, -2.2560, 2.2558, 6.7677])
	root.add_child(inspection)
	inspection.set_doors_open(true)
	await create_timer(1.0).timeout
	await physics_frame
	await physics_frame
	_check(_side_hit(inspection, -6.0902, 1.0), "a missing leaf keeps that bay closed")
	_check(not _side_hit(inspection, -1.7722, 1.0), "a missing leaf does not disable other bays")
	inspection.queue_free()


func _side_hit(inspection: Node3D, along: float, side: float) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(side * 2.0, 1.81, along),
		Vector3(0, 1.81, along), 1)
	return not inspection.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _indicator_color(indicator: MeshInstance3D) -> Color:
	var material := indicator.material_override as StandardMaterial3D
	return Color.DIM_GRAY if material == null else material.albedo_color


func _indicator_is_dark(indicator: MeshInstance3D) -> bool:
	var color := _indicator_color(indicator)
	return maxf(maxf(color.r, color.g), color.b) < 0.15


func _car_fixture(centers: Array, omit: String = "") -> PackedScene:
	var root_car := Node3D.new()
	var indicator := MeshInstance3D.new()
	root_car.add_child(indicator)
	indicator.name = "Door_Status"
	indicator.mesh = BoxMesh.new()
	indicator.owner = root_car
	for side: String in ["L", "R"]:
		for bay: int in range(1, 5):
			for direction: String in ["F", "R"]:
				var name := "Door_%s_%02d_%s" % [side, bay, direction]
				if name == omit:
					continue
				var leaf := Node3D.new()
				root_car.add_child(leaf)
				leaf.name = name
				leaf.owner = root_car
				leaf.position = Vector3(-1.48 if side == "L" else 1.48, 2.1,
					float(centers[bay - 1]) + (-0.3653 if direction == "F" else 0.3653))
	var packed := PackedScene.new()
	packed.pack(root_car)
	root_car.free()
	return packed


func _proxy_fixture() -> PackedScene:
	var proxy := MeshInstance3D.new()
	proxy.mesh = BoxMesh.new()
	var packed := PackedScene.new()
	packed.pack(proxy)
	proxy.free()
	return packed


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)


func _check(passed: bool, description: String) -> void:
	_checks += 1
	if not passed:
		printerr("FAIL: ", description)
		_failures += 1
