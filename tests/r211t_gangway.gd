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
	var configured_interior_lod: Variant = train.get("interior_distance_lod")
	if configured_interior_lod is bool:
		train.interior_distance_lod = false
	var use_assets: bool = "--assets" in OS.get_cmdline_user_args()
	var use_lod: bool = not use_assets or "--lod" in OS.get_cmdline_user_args()
	var use_mid: bool = "--mid" in OS.get_cmdline_user_args()
	var check_interior_candidate: bool = "--interior-lod" in OS.get_cmdline_user_args()
	if use_assets:
		var files: Array[String] = ["r211t-cab.glb", "r211t-intermediate.glb"]
		if use_lod:
			files.append_array(["r211t-cab-lod.glb", "r211t-intermediate-lod.glb"])
		if use_mid:
			files.append_array(["r211t-cab-mid.glb", "r211t-intermediate-mid.glb"])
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
		if use_mid:
			train.cab_mid_scene = _fixture()
			train.intermediate_mid_scene = _fixture()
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
	if use_mid:
		await _check_mid_switches(train)
	if use_assets:
		_check_visible_textures(train)
		await _inspect_model_shell(train)
		if use_mid:
			await _inspect_mid_shell(train)
	if check_interior_candidate:
		_check(configured_interior_lod == true and use_mid,
			"the real4 scene uses interior LOD by default, verified with --mid")
		if configured_interior_lod is bool and use_mid:
			train.interior_distance_lod = true
			await _check_interior_candidate(train, walker, use_assets)
	if use_assets:
		var order := ["Cab","Intermediate","Middle","Fourth","RearCab"]
		for i in order.size():
			var plate := train.get_node(order[i]).find_child("Serial_Plates",true,false) as MeshInstance3D
			_check(plate != null and plate.get_meta("r211t_serial", -1) == 4040 + i,
				"pilot serial %d uses its own raster atlas tile" % (4040 + i))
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


func _check_mid_switches(train: Node3D) -> void:
	var lead := train.get_node("Cab") as Node3D
	var far := train.get_node("CabLOD") as Node3D
	var mid := train.get_node_or_null("CabMid") as Node3D
	_check(mid != null, "an imported middle mesh is available for the lead car")
	if mid == null:
		return
	var camera := root.get_camera_3d()
	var radii := [13.0, 24.0, 28.0, 56.0, 66.0, 56.0, 44.0, 21.0, 18.0]
	var wanted := [lead, lead, mid, mid, far, far, mid, mid, lead]
	for index: int in range(radii.size()):
		camera.position = Vector3(radii[index], 2.0, 0)
		await process_frame
		await process_frame
		var visible: Array[Node3D] = []
		for model: Node3D in [lead, mid, far]:
			if model.visible:
				visible.append(model)
		_check(visible.size() == 1 and visible[0] == wanted[index],
			"camera x=%.1fm selects only %s with hysteresis" % [radii[index], wanted[index].name])


func _check_interior_candidate(train: Node3D, walker: CharacterBody3D, use_assets: bool) -> void:
	var second := train.get_node("Unit2") as Node3D
	var seam := 0.5 * PITCH
	_press(KEY_TAB)
	await _at_position(walker, 4.0)
	_check(_levels_match(train, ["Cab", "Intermediate"], ["Middle", "Fourth", "RearCab"]),
		"lead car and its neighbor remain high; the last three stay open MID")
	_check(_unit_is_far(second), "the separate unit stays far while aboard the lead car")
	await _at_position(walker, seam + 0.24)
	_check(_levels_match(train, ["Cab", "Intermediate"], ["Middle", "Fourth", "RearCab"]),
		"standing in the first gangway does not make distant cars oscillate")
	await _at_position(walker, seam + 0.84)
	_check(_levels_match(train, ["Cab", "Intermediate", "Middle"], ["Fourth", "RearCab"]),
		"entering the second car promotes its next doorway neighbor")
	await _at_position(walker, seam - 0.24)
	_check(_levels_match(train, ["Cab", "Intermediate", "Middle"], ["Fourth", "RearCab"]),
		"backing halfway through the seam holds the same high-detail neighbors")
	await _at_position(walker, 2.0 * PITCH)
	_check(_levels_match(train, ["Intermediate", "Middle", "Fourth"], ["Cab", "RearCab"]),
		"middle-car movement keeps both adjacent cars fully detailed")
	await _at_position(walker, 7.0 * PITCH)
	_check(_unit_is_far(train), "the unoccupied lead unit stays far")
	_check(_levels_match(second, ["Intermediate", "Middle", "Fourth"], ["Cab", "RearCab"]),
		"the same policy independently follows the rider in the second unit")
	await _at_position(walker, 4.0)
	var fallback: Dictionary
	for level: Dictionary in train._levels:
		if level.car == train.get_node("RearCab"):
			fallback = level
			break
	var proxy: Node3D = fallback.mid
	proxy.hide()
	fallback.erase("mid")
	fallback.erase("stage")
	await process_frame
	await process_frame
	_check((train.get_node("RearCab") as Node3D).visible,
		"a missing same-unit MID stays high instead of switching to opaque FAR")
	fallback["mid"] = proxy
	fallback.erase("stage")
	await process_frame
	await process_frame
	if use_assets:
		await _inspect_candidate_shell(train)
	_press(KEY_ESCAPE)


func _at_position(walker: CharacterBody3D, along: float) -> void:
	walker.position = Vector3(0, FLOOR_Y, along)
	await process_frame
	await process_frame


func _levels_match(section: Node3D, high_names: Array, mid_names: Array) -> bool:
	for car_name: String in high_names + mid_names:
		var high := section.get_node(car_name) as Node3D
		var mid := section.get_node(car_name + "Mid") as Node3D
		var far := section.get_node(car_name + "LOD") as Node3D
		if high.visible != (car_name in high_names) or mid.visible != (car_name in mid_names) or far.visible:
			return false
	return true


func _unit_is_far(section: Node3D) -> bool:
	for car_name: String in ["Cab", "Intermediate", "Middle", "Fourth", "RearCab"]:
		if (section.get_node(car_name) as Node3D).visible or (section.get_node(car_name + "Mid") as Node3D).visible:
			return false
		if not (section.get_node(car_name + "LOD") as Node3D).visible:
			return false
	return true


func _inspect_candidate_shell(train: Node3D) -> void:
	var cache: Dictionary = {}
	for car_name: String in ["Cab", "Intermediate", "Middle", "Fourth", "RearCab"]:
		var car := train.get_node(car_name) as Node3D
		if not car.visible:
			car = train.get_node(car_name + "Mid") as Node3D
		for node: Node in car.find_children("*", "MeshInstance3D", true, false):
			var visual := node as MeshInstance3D
			if not visual.mesh is ArrayMesh:
				continue
			if not cache.has(visual.mesh):
				cache[visual.mesh] = _mid_collision(visual.mesh).shell
			if cache[visual.mesh] == null:
				continue
			var body := StaticBody3D.new()
			body.collision_layer = 64
			body.collision_mask = 0
			var shape := CollisionShape3D.new()
			shape.shape = cache[visual.mesh]
			body.add_child(shape)
			visual.add_child(body)
	await physics_frame
	await physics_frame
	for i: int in range(4):
		var seam := (i + 0.5) * PITCH
		for x: float in [-0.28, 0.0, 0.28]:
			for y: float in [1.32, 1.91, 2.66]:
				var cast := PhysicsRayQueryParameters3D.create(Vector3(x, y, seam - 0.68),
					Vector3(x, y, seam + 0.68), 64)
				_check(train.get_world_3d().direct_space_state.intersect_ray(cast).is_empty(),
					"mixed-tier sightline clears joint %d at x=%.2f y=%.2f" % [i + 1, x, y])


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
				if material != null and (material.resource_name.begins_with("Text_")
						or material.resource_name.begins_with("R211T_Sign_")):
					plaques[material.resource_name] = material.albedo_texture != null
		var text_materials_with_maps: int = plaques.values().count(true)
		var is_atlased := plaques.has("R211T_Sign_display") and plaques.has("R211T_Sign_print")
		_check((is_atlased or plaques.size() >= 5) and text_materials_with_maps == plaques.size(),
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


func _inspect_mid_shell(train: Node3D) -> void:
	var model_cache: Dictionary = {}
	for car_name: String in ["Cab", "Intermediate", "Middle", "Fourth", "RearCab"]:
		var car := train.get_node(car_name + "Mid") as Node3D
		var panes: int = 0
		var steel_maps: bool = false
		var display_map: bool = false
		for node: Node in car.find_children("*", "MeshInstance3D", true, false):
			var visual := node as MeshInstance3D
			if not visual.mesh is ArrayMesh:
				continue
			var mesh := visual.mesh as ArrayMesh
			for i: int in range(mesh.get_surface_count()):
				var material := mesh.surface_get_material(i) as StandardMaterial3D
				if material == null:
					continue
				if material.resource_name == "R211T_Brushed_Stainless":
					steel_maps = (material.albedo_texture != null and material.roughness_texture != null
						and material.normal_enabled and material.normal_texture != null)
				if material.resource_name == "R211T_Sign_display":
					display_map = material.albedo_texture != null
			if not model_cache.has(mesh):
				model_cache[mesh] = _mid_collision(mesh)
			var part: Dictionary = model_cache[mesh]
			panes += part.panes
			if part.shell == null:
				continue
			var body := StaticBody3D.new()
			body.collision_layer = 32
			body.collision_mask = 0
			var shape := CollisionShape3D.new()
			shape.shape = part.shell
			body.add_child(shape)
			visual.add_child(body)
		_check(panes == 1, "%s has a blended glazing surface" % car_name)
		_check(steel_maps, "%s retains stainless-steel color, roughness and normal maps" % car_name)
		_check(display_map, "%s retains the route display atlas" % car_name)
	await physics_frame
	await physics_frame
	for i: int in range(4):
		var seam := (i + 0.5) * PITCH
		for x: float in [-0.28, 0.0, 0.28]:
			for y: float in [1.32, 1.91, 2.66]:
				var cast := PhysicsRayQueryParameters3D.create(Vector3(x, y, seam - 0.68),
					Vector3(x, y, seam + 0.68), 32)
				var hit := train.get_world_3d().direct_space_state.intersect_ray(cast)
				_check(hit.is_empty(), "middle geometry leaves OG1 joint %d open at x=%.2f y=%.2f" % [i + 1, x, y])
	var cab_bays := [-6.0902, -1.7722, 2.5458, 6.8638]
	var trailer_bays := [-6.7678, -2.2560, 2.2558, 6.7677]
	for layout: Array in [[0.0, cab_bays], [PITCH, trailer_bays]]:
		for center: float in layout[1]:
			for side: int in [-1, 1]:
				for leaf: float in [-0.36, 0.36]:
					var z: float = center + layout[0] + leaf
					var cast := PhysicsRayQueryParameters3D.create(Vector3(side * 1.73, 2.43, z),
						Vector3(side * 1.21, 2.43, z), 32)
					var hit := train.get_world_3d().direct_space_state.intersect_ray(cast)
					_check(hit.is_empty(), "middle door glass is not covered at x side %d, z=%.2f %s" % [
						side, z, "" if hit.is_empty() else str(hit.position)])


func _mid_collision(mesh: ArrayMesh) -> Dictionary:
	var faces := PackedVector3Array()
	var panes: int = 0
	for index: int in range(mesh.get_surface_count()):
		var material := mesh.surface_get_material(index) as StandardMaterial3D
		if material != null and material.resource_name == "Smoked_Glazing":
			var blended := material.transparency in [
				BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]
			if blended and material.albedo_color.a > 0.05 and material.albedo_color.a < 0.25:
				panes += 1
			continue
		var surface := mesh.surface_get_arrays(index)
		var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			faces.append_array(vertices)
		else:
			for vertex: int in indices:
				faces.append(vertices[vertex])
	var collision: ConcavePolygonShape3D
	if not faces.is_empty():
		collision = ConcavePolygonShape3D.new()
		collision.backface_collision = true
		collision.set_faces(faces)
	return {"shell": collision, "panes": panes}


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
