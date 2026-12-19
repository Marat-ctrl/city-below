extends SceneTree

const SCENE := "res://scenes/r211t_preview.tscn"
const ASSET_DIR := "res://assets/trains/r211t/"
const PITCH := 18.4404
const FLOOR_Y := 1.1557
var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not ResourceLoader.exists(SCENE):
		_check(false, "R211T F6 scene is not yet available")
		quit(1)
		return
	var model := load(SCENE) as PackedScene
	var train := model.instantiate() as Node3D
	var use_assets: bool = "--assets" in OS.get_cmdline_user_args()
	var use_lod: bool = not use_assets or "--lod" in OS.get_cmdline_user_args()
	if use_assets:
		var files: Array[String] = ["r211t-cab.glb", "r211t-intermediate.glb"]
		if use_lod:
			files.append_array(["r211t-cab-lod.glb", "r211t-intermediate-lod.glb"])
		for filename: String in files:
			if not ResourceLoader.exists(ASSET_DIR + filename):
				printerr("Import ", filename, " before running --assets.")
				train.free()
				quit(1)
				return
	else:
		train.cab_scene = _fixture()
		train.intermediate_scene = _fixture()
		train.cab_lod_scene = _fixture()
		train.intermediate_lod_scene = _fixture()
	root.add_child(train)
	await physics_frame
	await physics_frame
	var walker := train.get_node("Walker") as CharacterBody3D
	train.set_physics_process(false)
	for index: int in range(4):
		var seam := (index + 0.5) * PITCH
		await _cross_joint(walker, seam, 1.0, 0)
		_check(walker.position.z > seam + 0.42 and walker.is_on_floor(),
			"joint %d carries a player walking toward the rear" % (index + 1))
		await _cross_joint(walker, seam, -1.0, 0)
		_check(walker.position.z < seam - 0.42 and walker.is_on_floor(),
			"joint %d carries a player walking toward the front" % (index + 1))
		await _cross_joint(walker, seam, 1.0, 0.68)
		_check(walker.position.z < seam - 0.30,
			"joint %d does not let the player through its side wall" % (index + 1))
		_check(_floor_at(train, seam), "joint %d has a continuous floor at car height" % (index + 1))

	await _walk_from_platform(train, walker)
	_check(_has_barrier(train, -7.20, 0.2), "the passenger saloon cannot walk through the lead crew partition")
	_check(_has_barrier(train, 4.0 * PITCH + 7.20, 0.2), "the rear crew partition remains closed")
	_check(_has_barrier(train, -9.0, 0.2), "the lead cab retains a physical end wall")
	_check(_has_barrier(train, 4.5 * PITCH - 0.25, 0.2), "the last cab retains its end wall")
	var step := InputEventKey.new()
	step.physical_keycode = KEY_T
	step.pressed = true
	root.push_input(step)
	await process_frame
	await physics_frame
	_check(train.has_node("Unit2"), "optional second section is available")
	_check(not _floor_at(train, 4.5 * PITCH), "separate five-car sets do not span their coupling")
	_check(_has_barrier(train, 4.5 * PITCH - 0.25, 0.2), "the rear cab remains closed between sections")
	_check(_has_barrier(train, 4.5 * PITCH + 0.25, 0.2), "the paired front cab also remains closed")
	for index: int in range(5, 9):
		await _cross_joint(walker, (index + 0.5) * PITCH, 1.0, 0)
		_check(walker.position.z > (index + 0.5) * PITCH + 0.42 and walker.is_on_floor(),
			"second unit joint %d is also walkable" % (index - 4))
	if use_lod:
		await _check_lod(train, walker)
	if use_assets:
		_check_visible_textures(train)
		await _inspect_model_shell(train)
	train.queue_free()
	await process_frame
	print("R211T gangways: %d/%d checks passed%s" % [
		_checks - _failures, _checks, " with imported GLBs" if use_assets else " with fixture cars"])
	quit(1 if _failures else 0)


func _check_lod(train: Node3D, walker: CharacterBody3D) -> void:
	_press(KEY_HOME)
	await process_frame
	await process_frame
	var tail := train.get_node("RearCab") as Node3D
	var tail_proxy := train.get_node("RearCabLOD") as Node3D
	var other_head := train.get_node("Unit2/Cab") as Node3D
	_check(tail_proxy.visible and not tail.visible, "the orbit uses the actual low shell")
	walker.position = Vector3(0, FLOOR_Y, 4.0)
	_press(KEY_TAB)
	await process_frame
	await process_frame
	_check(tail.visible and not tail_proxy.visible,
		"an onboard passenger can see through the entire occupied section without a low shell plug")
	_check(not other_head.visible, "the unoccupied second section remains light")
	_press(KEY_ESCAPE)
	await process_frame
	await process_frame
	_check(tail_proxy.visible and not tail.visible, "orbit can use the low shell again")
	_press(KEY_TAB)
	walker.position.x = 2.8
	await process_frame
	await process_frame
	_check(tail_proxy.visible and not tail.visible, "standing on the platform does not force the whole set")
	_press(KEY_ESCAPE)


func _press(key: Key) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = key
	press.pressed = true
	root.push_input(press)


func _walk_from_platform(train: Node3D, walker: CharacterBody3D) -> void:
	train.set_doors_open(true)
	await create_timer(1.0).timeout
	walker.position = Vector3(2.84, FLOOR_Y + 0.002, -6.0902)
	for _step: int in range(52):
		await physics_frame
		walker.velocity = Vector3(-3.15, -0.75, 0)
		walker.move_and_slide()
	_check(absf(walker.position.x) < 0.22 and walker.is_on_floor(),
		"the player can board the R211T from the platform through an opened passenger door")
	var lowest := walker.position.y
	for _step: int in range(1410):
		await physics_frame
		walker.velocity = Vector3(0, -0.75, 3.5)
		walker.move_and_slide()
		lowest = minf(lowest, walker.position.y)
	_check(walker.position.z > 75.0 and lowest > 1.14 and walker.is_on_floor(),
		"one uninterrupted walk reaches the fifth saloon without falling or jumping")


func _cross_joint(walker: CharacterBody3D, seam: float, direction: float, x: float) -> void:
	walker.position = Vector3(x, FLOOR_Y + 0.002, seam - 0.90 * direction)
	for _step: int in range(32):
		await physics_frame
		walker.velocity = Vector3(0, -0.75, 3.5 * direction)
		walker.move_and_slide()


func _floor_at(train: Node3D, seam: float) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(0, 1.4, seam), Vector3(0, 1.08, seam), 1)
	return not train.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _has_barrier(train: Node3D, along: float, x: float) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 2.10, along - 0.12),
		Vector3(x, 2.10, along + 0.12), 1)
	return not train.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _check_visible_textures(train: Node3D) -> void:
	for car_name: String in ["Cab", "Intermediate"]:
		var car := train.get_node(car_name) as Node3D
		var plaques: Dictionary = {}
		for child: Node in car.find_children("*", "MeshInstance3D", true, false):
			var surface := child as MeshInstance3D
			if surface.mesh == null:
				continue
			for i: int in range(surface.mesh.get_surface_count()):
				var material := surface.mesh.surface_get_material(i) as StandardMaterial3D
				if material != null and material.resource_name.begins_with("Text_"):
					plaques[material.resource_name] = material.albedo_texture != null
		var text_materials_with_maps: int = plaques.values().count(true)
		_check(plaques.size() >= 5 and text_materials_with_maps == plaques.size(),
			"%s has raster lettering imported as textured material surfaces" % car_name)


func _inspect_model_shell(train: Node3D) -> void:
	var collider_cache: Dictionary = {}
	for car_name: String in ["Cab", "Intermediate", "Middle", "Fourth", "RearCab"]:
		var car := train.get_node(car_name) as Node3D
		for node: Node in car.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if mesh.mesh == null:
				continue
			if not collider_cache.has(mesh.mesh):
				var shell := mesh.mesh.create_trimesh_shape()
				shell.backface_collision = true
				collider_cache[mesh.mesh] = shell
			var body := StaticBody3D.new()
			body.collision_layer = 16
			body.collision_mask = 0
			var shape := CollisionShape3D.new()
			shape.shape = collider_cache[mesh.mesh]
			body.add_child(shape)
			mesh.add_child(body)
	await physics_frame
	await physics_frame
	for i: int in range(4):
		var seam := (i + 0.5) * PITCH
		for x: float in [-0.28, 0.0, 0.28]:
			for y: float in [1.32, 1.91, 2.66]:
				var ray := PhysicsRayQueryParameters3D.create(Vector3(x, y, seam - 0.68),
					Vector3(x, y, seam + 0.68), 16)
				var hit := train.get_world_3d().direct_space_state.intersect_ray(ray)
				_check(hit.is_empty(), "actual shell clears joint %d at x=%.2f y=%.2f %s" % [
					i + 1, x, y, "" if hit.is_empty() else str(hit.position)])


func _fixture() -> PackedScene:
	var fixture := Node3D.new()
	for side: String in ["L", "R"]:
		for bay: int in range(1, 5):
			for direction: String in ["F", "R"]:
				var door := Node3D.new()
				door.name = "Door_%s_%02d_%s" % [side, bay, direction]
				fixture.add_child(door)
				door.owner = fixture
	var packed := PackedScene.new()
	packed.pack(fixture)
	fixture.free()
	return packed


func _check(passed: bool, description: String) -> void:
	_checks += 1
	if not passed:
		printerr("FAIL: ", description)
		_failures += 1
