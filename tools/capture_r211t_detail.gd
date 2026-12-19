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
	_view.msaa_3d = Viewport.MSAA_2X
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
	var outer := _view.get_camera_3d()
	outer.position = Vector3(31.8, 3.75, -16.7)
	outer.fov = 24.0
	outer.look_at(Vector3(0, 1.99, -0.75), Vector3.UP)
	await process_frame
	await process_frame
	var lead_mid := train.get_node("CabMid") as Node3D
	if not lead_mid.visible or (train.get_node("Cab") as Node3D).visible:
		printerr("Requested camera does not select the actual middle cab mesh.")
		quit(1)
		return
	await _save_frame("r211t-mid-metal.png")

	var walker := train.get_node("Walker") as CharacterBody3D
	var eye := walker.get_child(1) as Camera3D
	walker.position = Vector3(0.13, 1.157, 5.85)
	eye.fov = 67.0
	eye.look_at(Vector3(0.015, 2.45, 16.7), Vector3.UP)
	eye.make_current()
	await process_frame
	await process_frame
	if not (train.get_node("Cab") as Node3D).visible or not (train.get_node("Intermediate") as Node3D).visible:
		printerr("Requested passenger camera does not retain the two close high-detail coaches.")
		quit(1)
		return
	await _save_frame("r211t-real4-saloon.png")
	walker.position = Vector3(-0.74, 1.157, 5.79)
	eye.fov = 52.0
	eye.look_at(Vector3(1.284, 2.92, 6.85), Vector3.UP)
	await _save_frame("r211t-textured-fcsd.png")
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
