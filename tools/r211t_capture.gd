extends SceneTree

const SCENE := "res://scenes/r211t_preview.tscn"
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
	if not _folder.is_absolute_path() or DisplayServer.get_name() == "headless":
		printerr("Start this script in a hidden graphics process with an absolute --output directory.")
		quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(_folder) != OK:
		printerr("Cannot create output directory: ", _folder)
		quit(2)
		return

	_view = SubViewport.new()
	_view.size = SIZE
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(_view)
	var scene := load(SCENE) as PackedScene
	var train := scene.instantiate() as Node3D
	_view.add_child(train)
	if not train.has_node("GangwayWalk"):
		printerr("Import both R211T GLB files first.")
		quit(2)
		return
	for layer: Node in train.find_children("*", "CanvasLayer", false, false):
		(layer as CanvasLayer).hide()
	var walker := train.get_node("Walker") as CharacterBody3D
	var eye := walker.get_child(1) as Camera3D
	eye.fov = 70.0
	eye.make_current()
	walker.position = Vector3(0.13, 1.157, 5.90)
	eye.look_at(Vector3(0.02, 2.45, 17.0), Vector3.UP)
	await _save_frame("r211t-open-gangway.png")

	await _walk_forward(walker, 65)
	eye.look_at(Vector3(0, 2.30, 18.0), Vector3.UP)
	await _save_frame("r211t-gangway-floor.png")

	await _walk_forward(walker, 65)
	if walker.position.z < 12.0 or not walker.is_on_floor():
		printerr("The player did not walk into the next car.")
		quit(1)
		return
	eye.look_at(Vector3(-0.02, 2.40, 4.0), Vector3.UP)
	await _save_frame("r211t-next-car.png")
	quit(1 if _failed else 0)


func _walk_forward(walker: CharacterBody3D, frames: int) -> void:
	for _index: int in range(frames):
		await physics_frame
		walker.velocity = Vector3(0, -0.75, 3.15)
		walker.move_and_slide()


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
