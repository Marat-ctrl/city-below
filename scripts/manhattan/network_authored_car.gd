extends Node3D

const TrainFinish := preload("res://scripts/manhattan/network_train_finish.gd")
const R211TSerial := preload("res://scripts/trains/r211t_serial.gd")
const DOOR_SECONDS := 0.9
const SLOT_TOLERANCE := 0.075
const SALOON_LIGHT_LAYER := 1 << 1

static var _guard_dark: StandardMaterial3D
static var _guard_red: StandardMaterial3D

var model: Node3D
var opening := 0.0
var door_side := 0
var _profile: Dictionary
var _is_reversed := false
var _active_slots: Array[float] = []
var _door_pairs: Array[Dictionary] = []
var _truck_nodes: Array[Node3D] = []
var _truck_homes: Array[Transform3D] = []
var _lamps: Array[OmniLight3D] = []
var _guard: MeshInstance3D
var _serial_plate: MeshInstance3D
var _serial_source: BaseMaterial3D
var _sign_meshes: Array[MeshInstance3D] = []
var _display_surfaces: Array[Dictionary] = []
var _has_red_guard := false
var _is_lit := false


func configure(source: PackedScene, profile: Dictionary, cab: bool) -> void:
	_profile = profile
	model = source.instantiate() as Node3D
	add_child(model)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if String(part.name) in ["Carbody", "Glazing"] or String(part.name).begins_with("Door_"):
			part.layers |= SALOON_LIGHT_LAYER
		if part.mesh != null:
			_sign_meshes.append(part)
			for surface: int in part.mesh.get_surface_count():
				var original := part.mesh.surface_get_material(surface)
				var finish := TrainFinish.city_material(original)
				if finish != original:
					part.set_surface_override_material(surface,finish)
	_guard = model.find_child("Door_Status", true, false) as MeshInstance3D
	_serial_plate = model.find_child("Serial_Plates", true, false) as MeshInstance3D
	if _serial_plate != null and _serial_plate.mesh != null and _serial_plate.mesh.get_surface_count() == 1:
		_serial_source = _serial_plate.mesh.surface_get_material(0) as BaseMaterial3D
	for truck_name: String in ["Truck_Front", "Truck_Rear"]:
		var truck := model.find_child(truck_name, true, false) as Node3D
		if truck != null:
			_truck_nodes.append(truck)
			_truck_homes.append(truck.transform)
	for side: int in [-1, 1]:
		_collect_doors(side)
	name = "Authored" + String(profile.id) + ("A" if cab else "B")
	_set_guard(false)


func _collect_doors(side: int) -> void:
	for index: int in range(1, 5):
		var tag := "Door_%s_%02d_" % ["L" if side < 0 else "R", index]
		var forward := model.find_child(tag + "F", true, false) as Node3D
		var rear := model.find_child(tag + "R", true, false) as Node3D
		if forward == null or rear == null:
			continue
		var z := ((model.to_local(forward.global_position) + model.to_local(rear.global_position)) * 0.5).z
		var travel := float(_profile.door_travel)
		_door_pairs.append({"forward":forward,"rear":rear,"side":side,"z":z,
			"forward_home":forward.position,"rear_home":rear.position,
			"forward_offset":_native_shift(forward,-travel),"rear_offset":_native_shift(rear,travel)})


func _native_shift(leaf: Node3D, shift_z: float) -> Vector3:
	var carrier := leaf.get_parent() as Node3D
	return carrier.global_basis.inverse() * (model.global_basis * Vector3(0,0,shift_z))


func prepare(serial: int, reversed: bool) -> void:
	_is_reversed = reversed
	model.rotation.y = PI if reversed else 0.0
	_apply_serial(serial)
	reset_motion()
	visible = true


func reset_motion() -> void:
	opening = 0.0
	door_side = 0
	_active_slots.clear()
	_apply_opening()
	_set_guard(false)
	reset_trucks()


func door_centres(side: int) -> PackedFloat32Array:
	var slots := PackedFloat32Array()
	var facing := _facing()
	for pair: Dictionary in _door_pairs:
		if int(pair.side) * facing == side:
			slots.append(float(pair.z) * facing)
	slots.sort()
	return slots


func position_car(pose: Transform3D, _lamp: float, side: int, is_open: bool,
		delta: float, safe_slots: Array) -> void:
	global_transform = pose
	if side != 0 and opening <= 0.001:
		door_side = side
	if is_open and side == door_side:
		_active_slots.assign(safe_slots)
	var should_open := is_open and side == door_side and not _active_slots.is_empty()
	opening = move_toward(opening,float(should_open),maxf(delta,0.0)/DOOR_SECONDS)
	_apply_opening()
	_set_guard(opening > 0.0)


func _apply_opening() -> void:
	var facing := _facing()
	var stroke := smoothstep(0.0,1.0,opening)
	for pair: Dictionary in _door_pairs:
		var forward: Node3D = pair.forward
		var rear: Node3D = pair.rear
		var share := 0.0
		if int(pair.side) * facing == door_side and stroke > 0.0:
			for slot: float in _active_slots:
				if absf(float(pair.z) * facing - slot) <= SLOT_TOLERANCE:
					share = stroke
					break
		forward.position = pair.forward_home + share * pair.forward_offset
		rear.position = pair.rear_home + share * pair.rear_offset


func _facing() -> int:
	return -1 if _is_reversed else 1


func follow_track(travel_front: Transform3D, travel_rear: Transform3D, direction: int) -> void:
	if _truck_nodes.size() != 2:
		return
	var span := float(_profile.half_truck_span)
	var limit := pow(span + 2.4,2.0)
	var near := pow(span * 0.55,2.0)
	var fore := travel_front.origin.distance_squared_to(global_position)
	var aft := travel_rear.origin.distance_squared_to(global_position)
	if fore > limit or aft > limit or fore < near or aft < near:
		reset_trucks()
		return
	var reversed := direction * _facing() < 0
	_place_truck(0,travel_rear if reversed else travel_front,reversed)
	_place_truck(1,travel_front if reversed else travel_rear,reversed)


func _place_truck(index: int, rail: Transform3D, reversed: bool) -> void:
	var frame := rail.basis.rotated(rail.basis.y.normalized(),PI) if reversed else rail.basis
	var home := _truck_homes[index]
	_truck_nodes[index].global_transform = Transform3D(frame * home.basis,rail.origin + frame.y * home.origin.y)


func reset_trucks() -> void:
	for i: int in _truck_nodes.size():
		_truck_nodes[i].transform = _truck_homes[i]


func set_saloon_lit(is_lit: bool) -> void:
	if is_lit == _is_lit:
		return
	_is_lit = is_lit
	if is_lit and _lamps.is_empty():
		for i: int in [-1,0,1]:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(0,2.80,float(_profile.half_length)*0.55*i)
			lamp.light_color = Color("#e9edf4")
			lamp.light_energy = 0.64
			lamp.omni_range = 4.65
			lamp.light_specular = 0.10
			lamp.light_cull_mask = SALOON_LIGHT_LAYER
			lamp.shadow_enabled = false
			add_child(lamp)
			_lamps.append(lamp)
	for lamp: OmniLight3D in _lamps:
		lamp.visible = is_lit


func _set_guard(is_illuminated: bool) -> void:
	if _guard == null or (_has_red_guard == is_illuminated and _guard.material_override != null):
		return
	if _guard_dark == null:
		_guard_dark = StandardMaterial3D.new()
		_guard_dark.albedo_color = Color("#26262a")
		_guard_dark.roughness = 0.52
		_guard_red = _guard_dark.duplicate() as StandardMaterial3D
		_guard_red.albedo_color = Color("#ff3e1a")
		_guard_red.emission_enabled = true
		_guard_red.emission = _guard_red.albedo_color
		_guard_red.emission_energy_multiplier = 1.05
	_has_red_guard = is_illuminated
	_guard.material_override = _guard_red if is_illuminated else _guard_dark


func _apply_serial(serial: int) -> void:
	if _serial_plate == null:
		return
	for surface: int in _serial_plate.mesh.get_surface_count():
		_serial_plate.set_surface_override_material(surface,null)
	if serial <= 0:
		return
	if String(_profile.id) == "R211T":
		R211TSerial.apply(model,serial)
		return
	if _serial_source == null:
		return
	var number_path := "%s-number-%d.png" % [_profile.asset_prefix,serial]
	if ResourceLoader.exists(number_path):
		var numbered := _serial_source.duplicate(false) as BaseMaterial3D
		numbered.albedo_texture = load(number_path) as Texture2D
		_serial_plate.set_surface_override_material(0,numbered)


func set_display_materials(materials_by_name: Dictionary) -> void:
	for prior: Dictionary in _display_surfaces:
		var face: MeshInstance3D = prior.face
		face.set_surface_override_material(int(prior.surface),null)
	_display_surfaces.clear()
	if materials_by_name.is_empty():
		return
	for part: MeshInstance3D in _sign_meshes:
		if part == _serial_plate or part == _guard:
			continue
		for surface: int in part.mesh.get_surface_count():
			var original := part.mesh.surface_get_material(surface)
			if original != null and materials_by_name.has(original.resource_name):
				part.set_surface_override_material(surface,materials_by_name[original.resource_name])
				_display_surfaces.append({"face":part,"surface":surface})
