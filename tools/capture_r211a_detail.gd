extends SceneTree

var _view: SubViewport

func _initialize() -> void:
	root.hide()
	call_deferred("_capture")

func _capture() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 1 or not arguments[0].is_absolute_path():
		printerr("Pass an absolute output directory after --.")
		quit(2)
		return
	var folder := arguments[0]
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		printerr("Cannot create ", folder)
		quit(2)
		return
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(_view)
	var train := (load("res://scenes/r211_preview.tscn") as PackedScene).instantiate()
	_view.add_child(train)
	for layer in train.find_children("*", "CanvasLayer", false, false):
		layer.hide()
	var walker := train.get_node("Walker") as CharacterBody3D
	var eye := walker.get_child(1) as Camera3D
	walker.position = Vector3(0.37, 1.157, 21.80)
	eye.fov = 53.0
	eye.look_at(Vector3(-0.02, 2.45, 27.42), Vector3.UP)
	eye.make_current()
	await process_frame
	await process_frame
	for _frame in range(2):
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		RenderingServer.force_draw(false)
		await process_frame
	var photo := _view.get_texture().get_image()
	if photo == null or photo.is_empty():
		quit(1)
		return
	quit(photo.save_png(folder.path_join("godot-closed-end.png")))
