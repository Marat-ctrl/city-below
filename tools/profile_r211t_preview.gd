extends SceneTree

const SCENE := "res://scenes/r211t_preview.tscn"
const SIZE := Vector2i(1600, 900)
const CARS := ["Cab", "Intermediate", "Middle", "Fourth", "RearCab"]
const FORMS := {"": "high", "Mid": "mid", "LOD": "far"}

var _view: SubViewport
var _can_render: bool
var _samples: int = 24
var _output: String
var _without_mid: bool = false
var _interior_candidate: bool = false
var _interior_shot: String
var _mesh_totals: Dictionary = {}
var _rows: Array[Dictionary] = []


func _initialize() -> void:
	root.hide()
	call_deferred("_profile")


func _profile() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			_output = argument.trim_prefix("--output=")
		if argument.begins_with("--samples="):
			_samples = clampi(int(argument.trim_prefix("--samples=")), 12, 72)
		if argument == "--without-mid":
			_without_mid = true
		if argument == "--interior-lod":
			_interior_candidate = true
		if argument.begins_with("--interior-shot="):
			_interior_shot = argument.trim_prefix("--interior-shot=")
	if not _output.is_absolute_path():
		printerr("Give an absolute --output path for the JSON report.")
		quit(2)
		return

	_can_render = DisplayServer.get_name() != "headless"
	_view = SubViewport.new()
	_view.size = SIZE
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(_view)
	var scene := load(SCENE) as PackedScene
	var train := scene.instantiate() as Node3D
	train.interior_distance_lod = _interior_candidate
	_view.add_child(train)
	if not train.has_node("GangwayWalk") or not train.has_node("CabLOD"):
		printerr("Import both R211T high GLBs and both far GLBs first.")
		quit(2)
		return
	if _without_mid:
		_drop_middle_models(train)
	for overlay: Node in train.find_children("*", "CanvasLayer", false, false):
		(overlay as CanvasLayer).hide()
	await process_frame
	await process_frame
	train.set_physics_process(false)
	var walker := train.get_node("Walker") as CharacterBody3D
	var eye := walker.get_child(1) as Camera3D

	_key(KEY_1)
	await _measure("five_orbit_lead", train)
	_key(KEY_HOME)
	await _measure("five_orbit_wide", train)
	_eye_at(walker, eye, Vector3(3.0, 1.156, -6.0902), Vector3(0, 2.45, -6.0902))
	await _measure("five_platform", train)
	_eye_at(walker, eye, Vector3(0.13, 1.156, 5.90), Vector3(0, 2.45, 28.0))
	await _measure("five_inside_through_aisle", train)
	if _can_render and _interior_shot.is_absolute_path():
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		RenderingServer.force_draw(false)
		await process_frame
		var frame := _view.get_texture().get_image()
		if frame == null or frame.is_empty() or frame.save_png(_interior_shot) != OK:
			printerr("Could not save the matched interior camera frame.")
			quit(2)
			return
	_key(KEY_HOME)
	_key(KEY_T)
	await _measure("ten_orbit_wide", train)
	_eye_at(walker, eye, Vector3(0.13, 1.156, 98.10), Vector3(0, 2.45, 120.0))
	await _measure("ten_inside_second_unit", train)

	var report := {
		"godot": Engine.get_version_info().string,
		"display": DisplayServer.get_name(),
		"adapter": RenderingServer.get_video_adapter_name() if _can_render else "dummy",
		"viewport": [SIZE.x, SIZE.y],
		"samples_per_case": _samples,
		"scene": SCENE,
		"captured_renderer": _can_render,
		"middle_enabled": train.has_node("CabMid"),
		"interior_distance_lod": _interior_candidate,
		"scenarios": _rows,
	}
	var file := FileAccess.open(_output, FileAccess.WRITE)
	if file == null:
		printerr("Cannot open ", _output, " for writing.")
		quit(2)
		return
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	print(_output)
	quit()


func _drop_middle_models(train: Node3D) -> void:
	train._cab_mid = null
	train._intermediate_mid = null
	for level: Dictionary in train._levels:
		if level.has("mid"):
			var model: Node3D = level.mid
			model.get_parent().remove_child(model)
			model.queue_free()
			level.erase("mid")
			level.erase("stage")


func _measure(label: String, train: Node3D) -> void:
	await process_frame
	await process_frame
	train.set_process(false)
	var scene_cpu: PackedFloat64Array = []
	var draw_cpu: PackedFloat64Array = []
	var rendered_draws: PackedFloat64Array = []
	var rendered_objects: PackedFloat64Array = []
	var rendered_primitives: PackedFloat64Array = []
	for index: int in range(_samples + 8):
		var script_started := Time.get_ticks_usec()
		train._process(1.0 / 60.0)
		var script_elapsed := Time.get_ticks_usec() - script_started
		if index >= 8:
			scene_cpu.append(script_elapsed)
		if _can_render:
			_view.render_target_update_mode = SubViewport.UPDATE_ONCE
			var draw_started := Time.get_ticks_usec()
			RenderingServer.force_draw(false)
			var draw_elapsed := Time.get_ticks_usec() - draw_started
			await process_frame
			if index >= 8:
				draw_cpu.append(draw_elapsed)
				rendered_draws.append(_viewport_info(Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
				rendered_objects.append(_viewport_info(Viewport.RENDER_INFO_OBJECTS_IN_FRAME))
				rendered_primitives.append(_viewport_info(Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
		else:
			await process_frame
	train.set_process(true)
	var row := _selected_meshes(train)
	row.merge({
		"name": label,
		"script_tick_us": _percentiles(scene_cpu),
		"godot_allocator_bytes": OS.get_static_memory_usage(),
		"process_rss_bytes": _resident_memory(),
	})
	if _can_render:
		row.merge({
			"forced_draw_cpu_us": _percentiles(draw_cpu),
			"rendered_draw_calls": _percentiles(rendered_draws),
			"rendered_objects": _percentiles(rendered_objects),
			"rendered_primitives": _percentiles(rendered_primitives),
			"reported_video_memory_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		})
	_rows.append(row)


func _viewport_info(metric: Viewport.RenderInfo) -> float:
	return float(_view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, metric))


func _selected_meshes(train: Node3D) -> Dictionary:
	var counts := {"high": 0, "mid": 0, "far": 0}
	var triangles := 0
	var surfaces := 0
	var sections: Array[Node3D] = [train]
	if train.has_node("Unit2"):
		sections.append(train.get_node("Unit2") as Node3D)
	for section: Node3D in sections:
		for car_name: String in CARS:
			for suffix: String in FORMS:
				var chosen := section.get_node_or_null(car_name + suffix) as Node3D
				if chosen == null or not chosen.is_visible_in_tree():
					continue
				counts[FORMS[suffix]] += 1
				var meshes := chosen.find_children("*", "MeshInstance3D", true, false)
				if chosen is MeshInstance3D:
					meshes.append(chosen)
				for node: Node in meshes:
					var visual := node as MeshInstance3D
					if not visual.is_visible_in_tree() or not visual.mesh is ArrayMesh:
						continue
					var mesh := visual.mesh as ArrayMesh
					if not _mesh_totals.has(mesh):
						_mesh_totals[mesh] = _mesh_cost(mesh)
					var geometry: Vector2i = _mesh_totals[mesh]
					triangles += geometry.x
					surfaces += geometry.y
	return {
		"selected_cars": counts,
		"selected_train_triangles_before_culling": triangles,
		"selected_train_surfaces_before_culling": surfaces,
	}


func _mesh_cost(mesh: ArrayMesh) -> Vector2i:
	var triangles: int = 0
	for surface: int in range(mesh.get_surface_count()):
		var indices := mesh.surface_get_array_index_len(surface)
		var vertices := mesh.surface_get_array_len(surface)
		if mesh.surface_get_primitive_type(surface) == Mesh.PRIMITIVE_TRIANGLES:
			triangles += int(float(indices if indices > 0 else vertices) / 3.0)
	return Vector2i(triangles, mesh.get_surface_count())


func _resident_memory() -> int:
	if OS.get_name() != "macOS":
		return -1
	var output: Array = []
	if OS.execute("/bin/ps", ["-o", "rss=", "-p", str(OS.get_process_id())], output) != 0:
		return -1
	return int(str(output[0]).strip_edges()) * 1024


func _percentiles(samples: PackedFloat64Array) -> Dictionary:
	samples.sort()
	return {
		"p50": samples[ceili(0.50 * samples.size()) - 1],
		"p95": samples[ceili(0.95 * samples.size()) - 1],
	}


func _eye_at(walker: CharacterBody3D, eye: Camera3D, feet: Vector3, focus: Vector3) -> void:
	walker.position = feet
	eye.look_at(focus, Vector3.UP)
	eye.make_current()


func _key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	_view.push_input(event)
