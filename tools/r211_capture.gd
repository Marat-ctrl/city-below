extends SceneTree

const SCENE := "res://scenes/r211_preview.tscn"
const SIZE := Vector2i(1600, 900)

var _view: SubViewport
var _folder: String
var _failed: bool = false


func _initialize() -> void:
	root.hide()
	call_deferred("_capture")


func _capture() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			_folder = argument.trim_prefix("--output=")
	if not _folder.is_absolute_path():
		printerr("Give an absolute --output directory.")
		quit(2)
		return
	if DisplayServer.get_name() == "headless":
		printerr("This script needs a graphics driver. Start the app hidden instead of using --headless.")
		quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(_folder) != OK:
		printerr("Cannot create output directory: ", _folder)
		quit(2)
		return
	_view = SubViewport.new()
	_view.size = SIZE
	_view.msaa_3d = Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(_view)
	var scene := load(SCENE) as PackedScene
	var train := scene.instantiate() as Node3D
	_view.add_child(train)
	if not train.has_node("Cab") or not train.has_node("RearCab"):
		printerr("Import both R211A GLB files first.")
		quit(2)
		return
	for layer: Node in train.find_children("*", "CanvasLayer", false, false):
		(layer as CanvasLayer).hide()
	await process_frame
	await process_frame

	# The current scene camera and LODs are the ones used by F6.
	_key(KEY_1)
	await _save_frame("r211a-cab.png")

	_key(KEY_HOME)
	await _save_frame("r211a-five-cars.png")

	train.set_doors_open(true)
	await create_timer(1.0).timeout
	var walker := train.get_node("Walker") as CharacterBody3D
	var eye: Camera3D
	for child: Node in walker.get_children():
		if child is Camera3D:
			eye = child
			break
	walker.position = Vector3(3.05, 1.156, -6.34)
	eye.look_at(Vector3(0.39, 2.37, -5.88), Vector3.UP)
	eye.make_current()
	await _save_frame("r211a-platform-doors.png")

	if "--ten" in OS.get_cmdline_user_args():
		_key(KEY_T)
		if train.has_node("Unit2"):
			await _save_frame("r211a-ten-cars.png")
		else:
			printerr("The preview could not attach the second unit.")
			_failed = true
	quit(1 if _failed else 0)


func _save_frame(filename: String) -> void:
	await process_frame
	await process_frame
	for i: int in range(2):
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		RenderingServer.force_draw(false)
		await process_frame
	var frame := _view.get_texture().get_image()
	if frame == null or frame.is_empty() or frame.get_size() != SIZE:
		printerr("No rendered image for ", filename)
		_failed = true
		return
	var path := _folder.path_join(filename)
	var status := frame.save_png(path)
	if status == OK:
		print(path)
	else:
		printerr("Could not save ", path, ": ", error_string(status))
		_failed = true


func _key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	_view.push_input(event)
