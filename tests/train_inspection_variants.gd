extends SceneTree

const SCENES := ["res://scenes/r142_inspection.tscn", "res://scenes/r160_inspection.tscn"]
const TITLES := ["R142", "R160B"]
const BAYS := [3, 4]
const CAR_NAMES := ["Cab", "Intermediate", "Middle", "Fourth", "RearCab"]

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var flags := OS.get_cmdline_user_args()
	var asset_mode := "--assets" in flags or "--mesh" in flags
	for index: int in SCENES.size():
		if "--r142" in flags and index != 0 or "--r160" in flags and index != 1:
			continue
		var path: String = SCENES[index]
		_check(ResourceLoader.exists(path), "%s has an independent F6 scene" % TITLES[index])
		if ResourceLoader.exists(path):
			await _check_scene(path, TITLES[index], BAYS[index], asset_mode)
	print("Train inspection: %d/%d (%s)" % [_checks - _failures, _checks,
		"imported GLBs" if asset_mode else "fixture cars"])
	quit(0 if _failures == 0 else 1)


func _check_scene(path: String, title: String, door_count: int, asset_mode: bool) -> void:
	var scene := load(path) as PackedScene
	var inspection := scene.instantiate() as Node3D
	if not asset_mode:
		inspection.cab_scene = _car_fixture(inspection.cab_left_bays, inspection.cab_right_bays)
		inspection.intermediate_scene = _car_fixture(inspection.intermediate_left_bays,
			inspection.intermediate_right_bays)
		inspection.cab_medium_scene = _proxy_fixture()
		inspection.intermediate_medium_scene = _proxy_fixture()
		inspection.cab_lod_scene = _proxy_fixture()
		inspection.intermediate_lod_scene = _proxy_fixture()
	root.add_child(inspection)
	await physics_frame
	await physics_frame
	_check(inspection.inspection_title == title, "%s labels its own stand" % title)
	var cab := inspection.get_node_or_null("Cab") as Node3D
	var rear := inspection.get_node_or_null("RearCab") as Node3D
	_check(cab != null and rear != null and inspection._missing_assets.is_empty(),
		"%s loads both car roles" % title)
	if cab == null or rear == null:
		inspection.queue_free()
		await process_frame
		return
	_check(is_equal_approx(rear.position.z, 4.0 * inspection.car_pitch)
		and rear.basis.z.dot(Vector3.BACK) < -0.99,
		"%s positions a reversed rear cab after four pitches" % title)
	_check(inspection._bays.size() == 10 * door_count and inspection._missing_leaves == 0,
		"%s resolves every paired door at its own bay count" % title)
	var shifts: Array[Dictionary] = []
	for car_name: String in CAR_NAMES:
		var car := inspection.get_node(car_name) as Node3D
		for side: String in ["L", "R"]:
			var anchors := _door_centers(inspection, car, -1 if side == "L" else 1)
			var match_geometry := true
			for index: int in range(1, door_count + 1):
				var forward := car.find_child("Door_%s_%02d_F" % [side, index], true, false) as Node3D
				var rear_leaf := car.find_child("Door_%s_%02d_R" % [side, index], true, false) as Node3D
				if forward == null or rear_leaf == null:
					match_geometry = false
					continue
				var opening := 0.5 * (car.to_local(forward.global_position).z + car.to_local(rear_leaf.global_position).z)
				match_geometry = match_geometry and absf(anchors[index - 1] - opening) < 0.08
				for leaf: Node3D in [forward, rear_leaf]:
					var sign_z := -1.0 if leaf == forward else 1.0
					shifts.append({"leaf": leaf, "closed": leaf.global_position,
						"open": leaf.global_position + car.global_basis * Vector3(0, 0, sign_z * inspection.leaf_travel)})
			_check(match_geometry, "%s %s %s collision openings line up with native leaf centers" % [title, car_name, side])
	if not asset_mode:
		_check_plate_material(inspection, cab, title)
	elif inspection.first_car_number > 0:
		for index: int in CAR_NAMES.size():
			var name_on_stand: String = CAR_NAMES[index]
			_check_number(inspection.get_node(name_on_stand), inspection.first_car_number + index)
			_check_number(inspection.get_node(name_on_stand + "Mid"), inspection.first_car_number + index)
	var full := inspection.get_node_or_null("Cab") as Node3D
	var medium := inspection.get_node_or_null("CabMid") as Node3D
	var low := inspection.get_node_or_null("CabLOD") as Node3D
	_check(medium != null and low != null, "%s stand has all three levels" % title)
	if medium != null and low != null:
		var camera := root.get_camera_3d()
		for x: float in [12.0, 52.0, 88.0]:
			camera.global_position = Vector3(x, 2.0, 0)
			inspection._update_lod()
			var expected := full if x < 20.0 else (medium if x < 60.0 else low)
			_check(expected.visible and int(full.visible) + int(medium.visible) + int(low.visible) == 1,
				"%s draws exactly one level at x=%.0f" % [title, x])
	var sill := Vector3(inspection.body_half_width, inspection.floor_y + 0.34,
		inspection.cab_right_bays[0])
	_check(_side_hit(inspection, sill), "%s closed leaf blocks boarding" % title)
	inspection.set_doors_open(true)
	inspection._process(2.0)
	await physics_frame
	await physics_frame
	_check(not _side_hit(inspection, sill), "%s open leaf clears the path at its own sill" % title)
	if asset_mode:
		var lamp := cab.find_child("Door_Status", true, false) as MeshInstance3D
		var paint := lamp.material_override as BaseMaterial3D if lamp != null else null
		_check(paint != null and paint.emission_enabled and paint.emission.r > 0.6
			and paint.emission.g < 0.45, "%s red guard light shows doors unlocked" % title)
	var above_door := sill
	above_door.y = inspection.floor_y + 2.04
	_check(_side_hit(inspection, above_door), "%s keeps the permanent header above the open door" % title)
	var moved := true
	for shift: Dictionary in shifts:
		moved = moved and (shift.leaf as Node3D).global_position.distance_to(shift.open) < 0.0001
	_check(moved and not shifts.is_empty(), "%s all leaves slide straight in local Z, including rear cab" % title)
	var between := sill
	between.z = 0.5 * (inspection.cab_right_bays[0] + inspection.cab_right_bays[1])
	_check(_side_hit(inspection, between), "%s fixed wall remains solid between open bays" % title)
	var walker := inspection.get_node("Walker") as CharacterBody3D
	walker.position = Vector3(3.0, inspection.floor_y + 0.002, sill.z)
	for step: int in 60:
		await physics_frame
		walker.velocity.x = -3.1
		walker.velocity.y -= 9.8 / 60.0
		walker.move_and_slide()
	_check(walker.position.x < 0.9 and absf(walker.position.y - inspection.floor_y) < 0.03,
		"%s feet can cross the physical threshold without falling" % title)
	inspection.set_doors_open(false)
	inspection._process(2.0)
	await physics_frame
	await physics_frame
	_check(_side_hit(inspection, sill), "%s collision returns with fully shut leaves" % title)
	inspection._toggle_second_unit()
	await physics_frame
	var unit := inspection.get_node_or_null("Unit2") as Node3D
	_check(unit != null and is_equal_approx(unit.position.z, 5.0 * inspection.car_pitch)
		and inspection._bays.size() == 20 * door_count,
		"%s can couple two five-car sets without pitch or door drift" % title)
	if asset_mode and unit != null and inspection.first_car_number > 0:
		for index: int in CAR_NAMES.size():
			var name_on_stand: String = CAR_NAMES[index]
			_check_number(unit.get_node(name_on_stand), inspection.first_car_number + 5 + index)
			_check_number(unit.get_node(name_on_stand + "Mid"), inspection.first_car_number + 5 + index)
	if "--mesh" in OS.get_cmdline_user_args():
		await _check_rendered_apertures(inspection, [cab, inspection.get_node("Intermediate")], title)
	inspection.queue_free()
	await process_frame


func _check_rendered_apertures(inspection: Node3D, cars: Array, title: String) -> void:
	for car: Node3D in cars:
		for instance: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
			if instance.mesh == null:
				continue
			var mesh_shape := instance.mesh.create_trimesh_shape()
			if mesh_shape == null:
				continue
			mesh_shape.backface_collision = true
			var shape := CollisionShape3D.new()
			shape.shape = mesh_shape
			var hit_surface := StaticBody3D.new()
			hit_surface.collision_layer = 16
			hit_surface.collision_mask = 0
			hit_surface.add_child(shape)
			instance.add_child(hit_surface)
	for is_open: bool in [false, true]:
		inspection.set_doors_open(is_open)
		inspection._process(2.0)
		await physics_frame
		await physics_frame
		for car: Node3D in cars:
			for side: int in [-1, 1]:
				var bays := _door_centers(inspection, car, side)
				for slot: int in bays.size():
					for y: float in [0.27, 0.93, 1.65]:
						for offset: float in [-0.29, 0.29]:
							var outer: float = side * (inspection.body_half_width + 0.22)
							var inner: float = side * (inspection.body_half_width - 0.12)
							var height: float = inspection.floor_y + y
							var z: float = bays[slot] + offset
							var ray := PhysicsRayQueryParameters3D.create(
								car.to_global(Vector3(outer, height, z)), car.to_global(Vector3(inner, height, z)), 16)
							var hit := car.get_world_3d().direct_space_state.intersect_ray(ray)
							var blocker := "nothing" if hit.is_empty() else str(hit.collider.get_parent().name)
							_check(is_open == hit.is_empty(), "%s %s side %d bay %d open=%s at %.2f hits %s" % [
								title, car.name, side, slot + 1, str(is_open), y, blocker])


func _door_centers(inspection: Node3D, car: Node3D, side: int) -> PackedFloat32Array:
	if car.name in ["Cab", "RearCab"]:
		return inspection.cab_left_bays if side < 0 else inspection.cab_right_bays
	return inspection.intermediate_left_bays if side < 0 else inspection.intermediate_right_bays


func _check_plate_material(inspection: Node3D, car: Node3D, title: String) -> void:
	var plate := MeshInstance3D.new()
	plate.name = "Serial_Plates"
	var mesh := QuadMesh.new()
	var paint := StandardMaterial3D.new()
	paint.roughness = 0.63
	mesh.material = paint
	plate.mesh = mesh
	car.add_child(plate)
	var texture := ImageTexture.create_from_image(Image.create_empty(8, 8, false, Image.FORMAT_RGBA8))
	if not inspection.has_method("_set_plate_texture"):
		_check(false, "%s does not yet support instance-specific serial plates" % title)
		return
	inspection._set_plate_texture(car, texture)
	var numbered := plate.get_surface_override_material(0) as BaseMaterial3D
	_check(numbered != null and numbered.albedo_texture == texture
		and numbered.roughness == paint.roughness and paint.albedo_texture == null,
		"%s changes only the serial texture, leaving source material shared" % title)


func _check_number(car: Node3D, serial: int) -> void:
	var plate := car.find_child("Serial_Plates", true, false) as MeshInstance3D
	var paint := plate.get_surface_override_material(0) as BaseMaterial3D if plate != null else null
	_check(paint != null and paint.albedo_texture != null
		and paint.albedo_texture.resource_path.ends_with("-number-%d.png" % serial),
		"%s shows car number %d" % [car.name, serial])


func _side_hit(inspection: Node3D, sill: Vector3) -> bool:
	var trace := PhysicsRayQueryParameters3D.create(sill + Vector3(0.35, 0, 0),
		sill - Vector3(0.35, 0, 0), 1)
	return not inspection.get_world_3d().direct_space_state.intersect_ray(trace).is_empty()


func _car_fixture(left: PackedFloat32Array, right: PackedFloat32Array) -> PackedScene:
	var car := Node3D.new()
	for side: String in ["L", "R"]:
		var bays := left if side == "L" else right
		for index: int in bays.size():
			for direction: String in ["F", "R"]:
				var leaf := Node3D.new()
				leaf.name = "Door_%s_%02d_%s" % [side, index + 1, direction]
				leaf.position.z = bays[index] + (-0.3 if direction == "F" else 0.3)
				car.add_child(leaf)
				leaf.owner = car
	var fixture := PackedScene.new()
	fixture.pack(car)
	car.free()
	return fixture


func _proxy_fixture() -> PackedScene:
	return _car_fixture(PackedFloat32Array(), PackedFloat32Array())


func _check(passed: bool, label: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
		printerr("FAIL: ", label)
