extends SceneTree

const STANDS := {
	"r142": "res://scenes/r142_inspection.tscn",
	"r160b": "res://scenes/r160_inspection.tscn",
}
const SIZE := Vector2i(1280, 720)

var _view: SubViewport
var _failed := false


func _initialize() -> void:
	root.hide()
	call_deferred("_capture")


func _capture() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_absolute_path() or DisplayServer.get_name() == "headless":
		printerr("Run with a graphics driver: --script tools/capture_train_inspections.gd -- /output/path [r142|r160b]")
		quit(2)
		return
	if args.size() > 2 or (args.size() == 2 and not STANDS.has(args[1])):
		printerr("Choose r142 or r160b.")
		quit(2)
		return
	var folder: String = args[0]
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		printerr("Cannot create ", folder)
		quit(2)
		return
	for stand: String in STANDS:
		if args.size() > 1 and stand != args[1]:
			continue
		_view = SubViewport.new()
		_view.size = SIZE
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_view.own_world_3d = true
		root.add_child(_view)
		await _capture_stand(stand, folder)
		_view.queue_free()
		await process_frame
	quit(1 if _failed else 0)


func _capture_stand(stand: String, folder: String) -> void:
	var train := (load(STANDS[stand]) as PackedScene).instantiate()
	_view.add_child(train)
	if not train._missing_assets.is_empty() or train._missing_leaves > 0:
		printerr("Cannot capture ", stand, ": import both detailed cars and their door leaves first.")
		_failed = true
		return
	for layer in train.find_children("*", "CanvasLayer", false, false):
		layer.hide()
	var orbit: Camera3D = train._orbit
	orbit.position = Vector3(9.8, 3.8, -15.85)
	orbit.look_at(Vector3(0.0, 1.60, -3.2), Vector3.UP)
	await _save_frame(folder.path_join(stand + "-exterior.png"))
	train.set_doors_open(true)
	train._process(2.0)
	var walker: CharacterBody3D = train._walker
	var eye: Camera3D = train._eye
	walker.position = Vector3(2.90, train.floor_y + 0.002, train.cab_right_bays[0])
	eye.look_at(Vector3(0.07, train.floor_y + 1.05, train.cab_right_bays[0]), Vector3.UP)
	eye.make_current()
	await _save_frame(folder.path_join(stand + "-doors.png"))
	walker.position = Vector3(0.07, train.floor_y + 0.002, train.car_pitch + 4.5)
	eye.look_at(Vector3(0, train.floor_y + 1.32, train.car_pitch - 4.6), Vector3.UP)
	await _save_frame(folder.path_join(stand + "-saloon.png"))


func _save_frame(path: String) -> void:
	for frame in 3:
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		RenderingServer.force_draw(false)
		await process_frame
	var photo := _view.get_texture().get_image()
	if photo == null or photo.is_empty() or photo.get_size() != SIZE:
		printerr("Could not render ", path)
		_failed = true
		return
	if photo.save_png(path) != OK:
		printerr("Could not save ", path)
		_failed = true
	else:
		print(path)
