extends SceneTree

const ADAPTER := "res://scripts/manhattan/network_authored_car.gd"
const BATCH := "res://scripts/manhattan/network_authored_lod.gd"
const PROFILES := [
	{"id": "R142", "asset_prefix": "res://assets/trains/r142/r142", "door_travel": 0.699,
		"bay_count": 3, "half_truck_span": 5.4864, "half_length": 7.635, "first_number": 6301},
	{"id": "R160B", "asset_prefix": "res://assets/trains/r160/r160", "door_travel": 0.648,
		"bay_count": 4, "half_truck_span": 6.7945, "half_length": 9.02, "first_number": 8843},
	{"id": "R211A", "asset_prefix": "res://assets/trains/r211/r211a", "door_travel": 0.744,
		"bay_count": 4, "half_truck_span": 6.7945, "half_length": 8.97, "first_number": 0},
	{"id": "R211T", "asset_prefix": "res://assets/trains/r211t/r211t", "door_travel": 0.744,
		"bay_count": 4, "half_truck_span": 6.7945, "half_length": 8.97, "first_number": 4040},
]

var _failures := 0
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var has_adapter := ResourceLoader.exists(ADAPTER)
	var has_batch := ResourceLoader.exists(BATCH)
	_check(has_adapter, "network can instantiate the authored full-detail cars")
	_check(has_batch, "network can batch authored LODs without losing original materials")
	if has_adapter and has_batch:
		var authored = load(ADAPTER)
		var lod = load(BATCH)
		for profile: Dictionary in PROFILES:
			for cab: bool in [true, false]:
				_check_car(authored, lod, profile, cab)
	print("Authored city car adapter: %d/%d" % [_checks - _failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check_car(authored: Script, lod: Script, profile: Dictionary, cab: bool) -> void:
	var stem: String = profile.asset_prefix + ("-cab" if cab else "-intermediate")
	var high := load(stem + ".glb") as PackedScene
	var mid := load(stem + "-mid.glb") as PackedScene
	var far := load(stem + "-lod.glb") as PackedScene
	var name_on_test := String(profile.id) + (" A" if cab else " B")
	var car: Node3D = authored.new()
	root.add_child(car)
	car.configure(high, profile, cab)
	var body := car.model.find_child("Carbody", true, false) as MeshInstance3D
	_check(body != null and body.mesh.get_surface_count() >= 8
		and body.get_surface_override_material(0) == null, name_on_test + " retains the authored steel and body skins")
	var near_count: int = _triangles_at(car.model)
	var mid_batch: ArrayMesh = lod.bake(mid)
	var far_batch: ArrayMesh = lod.bake(far)
	_check(mid_batch.get_surface_count() > 5 and far_batch.get_surface_count() > 5,
		name_on_test + " preserves multi-surface materials in the merged proxies")
	_check(_triangles(far_batch) < _triangles(mid_batch) and _triangles(mid_batch) < near_count,
		name_on_test + " reduces triangles at both model transitions")
	_check(absf(mid_batch.get_aabb().size.z - far_batch.get_aabb().size.z) < 0.45,
		name_on_test + " does not move the car ends when detail changes")
	var basis := Basis(Vector3.UP, 0.63)
	var pose := Transform3D(basis, Vector3(3.0, -7.0, 27.0))
	for reversed: bool in [false, true] if cab else [false]:
		var serial: int = profile.first_number + (0 if cab else 1) if int(profile.first_number) > 0 else 0
		car.prepare(serial, reversed)
		car.position_car(pose, 1.0, 0, false, 1.0, [])
		var slots: PackedFloat32Array = car.door_centres(1)
		_check(slots.size() == int(profile.bay_count), name_on_test + " exposes every canonical right bay")
		if slots.is_empty():
			continue
		var move_pairs: Array = car._door_pairs.duplicate()
		var homes: Dictionary = {}
		for entry: Dictionary in move_pairs:
			var forward: Node3D = entry.forward
			homes[forward] = forward.global_position
		var selected: float = slots[0]
		car.position_car(pose, 1.0, 1, true, 1.0, [selected])
		var changed := 0
		var only_selected := true
		for entry: Dictionary in move_pairs:
			var forward: Node3D = entry.forward
			var difference: Vector3 = forward.global_position - homes[forward]
			if difference.length() <= 0.001:
				continue
			changed += 1
			var sign_z := -1.0 if reversed else 1.0
			only_selected = only_selected and int(entry.side) == int(sign_z) \
				and absf(float(entry.z) * sign_z - selected) < 0.07 \
				and difference.distance_to(-basis.z * float(profile.door_travel) * sign_z) < 0.001
		_check(changed == 1 and only_selected, name_on_test + " opens only the accepted physical bay, straight along its axis")
		car.position_car(pose, 1.0, 0, false, 1.0, [])
		_check(car.opening == 0.0, name_on_test + " closes the accepted bay after departure")
		var front_pos := pose * Vector3(0, 0, -float(profile.half_truck_span))
		var rear_pos := pose * Vector3(0, 0, float(profile.half_truck_span))
		var bend := basis.rotated(Vector3.UP, 0.1)
		car.follow_track(Transform3D(bend, front_pos), Transform3D(basis, rear_pos), 1)
		var leading := car.model.find_child("Truck_Rear" if reversed else "Truck_Front", true, false) as Node3D
		_check(leading != null and leading.global_position.distance_to(front_pos) < 0.6
			and absf(leading.global_basis.z.dot(bend.z)) > 0.999,
			name_on_test + " yaws the leading bogie at the actual rail sample")
	car.free()


func _triangles_at(node: Node3D) -> int:
	var count := 0
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		count += _triangles(mesh.mesh)
	return count


func _triangles(mesh: Mesh) -> int:
	var count := 0
	for surface: int in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		var corners: int = arrays[Mesh.ARRAY_VERTEX].size() if indices == null or indices.is_empty() else indices.size()
		count += floori(corners / 3.0)
	return count


func _check(passed: bool, label: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
		printerr("FAIL: ", label)
