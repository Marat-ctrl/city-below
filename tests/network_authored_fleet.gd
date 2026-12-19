extends SceneTree

const Fleet := preload("res://scripts/manhattan/network_train_visuals.gd")

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var draw := Fleet.new()
	root.add_child(draw)
	var row := _sample(1)
	var platform := Vector3(3.2,0,0)
	var actual_index := -1
	var side_gate := func(_row: Dictionary, _pose: Transform3D, _car_index: int) -> int: return 1
	var slot_gate := func(_row: Dictionary, _pose: Transform3D, _side: int, index: int) -> Array[float]:
		return [-4.55] if index == 0 else []
	draw.update_trains([row],platform,Callable(),platform,"demo",side_gate,1.0,slot_gate)
	var visible := draw.door_cars()
	if not visible.is_empty():
		actual_index = int(visible[0].car_index)
	_check(visible.size() == 1 and actual_index == 0 and visible[0].slots == [-4.55],
		"network invokes safe slots with physical car index and passes the selected aperture only")
	_check(visible.size() == 1 and visible[0].get("model_id") == "R142",
		"boardable result carries its authored profile instead of R62A constants")
	var near: Node3D = draw._detailed.get("2/0",{}).get("node")
	_check(near != null and near.get_node_or_null("Carbody") == null
		and near.model.find_child("Serial_Plates",true,false) != null,
		"the nearby run uses the authored R142 vehicle")
	var physical_frame := draw.car_pose("2",1)
	row = _sample(-1)
	draw.update_trains([row],platform,Callable(),platform,"demo",side_gate,1.0,slot_gate)
	_check(physical_frame.is_equal_approx(draw.car_pose("2",1)),
		"car identity and pose do not rotate at a direction reversal")
	_check(draw.blocks_walking_step(Vector3(2.42,1.14,0),Vector3(1.03,1.14,0)),
		"closed wall between authored bays still blocks walking")
	_check(not draw.blocks_walking_step(Vector3(2.42,1.14,-4.55),Vector3(1.03,1.14,-4.55)),
		"the accepted physical doorway becomes passable")
	row.dwell = false
	draw.update_trains([row],platform,Callable(),platform,"demo",side_gate,1.0,slot_gate)
	_check(draw.door_cars().is_empty() and draw.blocks_walking_step(
		Vector3(2.42,1.14,-4.55),Vector3(1.03,1.14,-4.55)),
		"door authority goes away and the hull closes when train starts moving")
	draw.update_trains([row],Vector3(100.0,1.14,15.0))
	var proxy_count := _authored_batch_count(draw,"R142")
	_check(proxy_count == 5 and int(draw.get_meta("detailed_cars")) == 0,
		"all authored coaches draw exactly once in the cheaper middle batch")
	draw.update_trains([row],Vector3(320.0,1.14,15.0))
	_check(_authored_batch_count(draw,"R142") == 5 and int(draw.get_meta("detailed_cars")) == 0,
		"long-distance service uses authored far coaches, never a legacy substitute")
	draw.clear()
	_check(_authored_batch_count(draw,"R142") == 0, "clearing service clears authored instances")
	var wide := {"id":"F","route":"F","model_id":"R160B","cars":1,"position":Vector3.ZERO,
		"basis":Basis.IDENTITY,"direction":1,"dwell":false}
	draw.update_trains([wide],platform)
	_check(draw.blocks_walking_step(Vector3(2.0,1.14,0),Vector3(1.70,1.14,0)),
		"R160 physical hull includes the region outside the narrow R62A collision bound")
	var replacement := StandardMaterial3D.new()
	var name_on_panel := "R142 Red Two Route Display"
	var display := func(service: Dictionary) -> Dictionary:
		return {"key":"2/247","materials":{name_on_panel:replacement}} \
			if String(service.get("destination_id","")) == "247" else {}
	draw.set_authored_display(display)
	row = _sample(1)
	row.destination_id = "247"
	draw.update_trains([row],platform)
	near = draw._detailed.get("2/0",{}).get("node")
	_check(near != null and _has_material(near,replacement),
		"exact native material name receives the destination variant")
	row.destination_id = "201"
	draw.update_trains([row],platform)
	_check(near != null and not _has_material(near,replacement),
		"changing destinations clears previous overrides on the same detailed car")
	row.destination_id = "247"
	draw.update_trains([row],Vector3(100.0,1.14,15.0))
	var saw_mid := false
	for batch: MultiMeshInstance3D in draw.find_children("*","MultiMeshInstance3D",false,false):
		if batch.get_meta("model_id", "") == "R142" and batch.multimesh.visible_instance_count > 0:
			var mesh := batch.multimesh.mesh
			for surface: int in mesh.get_surface_count():
				saw_mid = saw_mid or mesh.surface_get_material(surface) == replacement
	_check(saw_mid, "authored middle batch uses the matching destination materials on its own actual surfaces")
	draw.queue_free()
	await process_frame
	print("Authored fleet network render: %d/%d" % [_checks - _failures, _checks])
	quit(0 if _failures == 0 else 1)


func _sample(direction: int) -> Dictionary:
	var rows: Array[Dictionary] = []
	var facing := Basis.IDENTITY if direction > 0 else Basis(Vector3.UP,PI)
	for travel: int in 5:
		var physical := travel if direction > 0 else 4-travel
		rows.append({"position":Vector3(0,0,15.6464*physical),"basis":facing,
			"car_index":physical,"car_kind":"A" if physical in [0,4] else "B",
			"cab_reversed":physical == 4,"serial":6301+physical})
	return {"id":"2","route":"2","model_id":"R142","cars":rows.size(),"car_samples":rows,
		"direction":direction,"position":rows[0].position,"basis":facing,"dwell":true,
		"station_id":"demo","boards":true,"departs_in":5.0,"dwell_elapsed":2.0,"speed":0.0}


func _has_material(car: Node3D, material: Material) -> bool:
	for part: MeshInstance3D in car.find_children("*","MeshInstance3D",true,false):
		for surface: int in part.mesh.get_surface_count():
			if part.get_surface_override_material(surface) == material:
				return true
	return false


func _authored_batch_count(draw: Node3D, stock: String) -> int:
	var count := 0
	for batch: MultiMeshInstance3D in draw.find_children("*","MultiMeshInstance3D",false,false):
		if batch.get_meta("model_id", "") == stock:
			count += batch.multimesh.visible_instance_count
	return count


func _check(passed: bool, label: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
		printerr("FAIL: ", label)
