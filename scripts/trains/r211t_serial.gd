extends RefCounted

# Pixel origins in the authored 1024 x 512 print atlas, in row order from tiles.json.
const ATLAS_SIZE := Vector2i(1024, 512)
const TILE_SIZE := Vector2i(228, 76)
const SERIAL_ORIGINS := {
	4040: Vector2i(12, 12), 4041: Vector2i(264, 12),
	4042: Vector2i(516, 12), 4043: Vector2i(768, 12),
	4044: Vector2i(12, 101), 4045: Vector2i(264, 101),
	4046: Vector2i(516, 101), 4047: Vector2i(768, 101),
	4048: Vector2i(12, 190), 4049: Vector2i(264, 190),
}


static func serial_for_coach(index: int, mock_unit: bool = false) -> int:
	if index < 0 or index >= 5:
		return -1
	return (4045 if mock_unit else 4040) + index


static func apply(car: Node3D, serial: int, atlas: Texture2D = null,
		tiles: Dictionary = {}) -> bool:
	if not is_instance_valid(car) or not SERIAL_ORIGINS.has(serial):
		return false
	var plate := car as MeshInstance3D
	if car.name != "Serial_Plates":
		plate = car.find_child("Serial_Plates", true, false) as MeshInstance3D
	if plate == null or plate.mesh == null or plate.mesh.get_surface_count() == 0:
		return false
	if plate.material_override != null:
		return false
	var rect := _tile_rect(serial, tiles)
	if rect.size.x <= 0 or rect.size.y <= 0:
		return false

	var skin: Mesh = plate.mesh
	var overrides: Array[BaseMaterial3D] = []
	var face_count := 0
	for surface: int in skin.get_surface_count():
		var origin := skin.surface_get_material(surface) as BaseMaterial3D
		if origin == null:
			return false
		var shared_texture := atlas if atlas != null else origin.albedo_texture
		if shared_texture == null or Vector2i(shared_texture.get_size()) != ATLAS_SIZE:
			return false
		var arrays := skin.surface_get_arrays(surface)
		var uv_array: Variant = arrays[Mesh.ARRAY_TEX_UV]
		if not uv_array is PackedVector2Array or uv_array.size() < 4:
			return false
		var texcoords: PackedVector2Array = uv_array
		var indexes: Variant = arrays[Mesh.ARRAY_INDEX]
		var corner_count := texcoords.size()
		if indexes is PackedInt32Array and not indexes.is_empty():
			corner_count = indexes.size()
		if corner_count % 3 != 0:
			return false
		face_count += floori(float(corner_count) / 3.0)
		var uv := _uv_bounds(texcoords)
		if uv.size.x < .00001 or uv.size.y < .00001:
			return false

		# glTF texcoords remain top-origin in Godot. Map the original UV bounds to this tile.
		var target := Rect2((Vector2(rect.position) + Vector2(.5, .5)) / Vector2(ATLAS_SIZE),
			(Vector2(rect.size) - Vector2.ONE) / Vector2(ATLAS_SIZE))
		var scale := target.size / uv.size
		var offset := target.position - uv.position * scale
		var instance := origin.duplicate(false) as BaseMaterial3D
		instance.albedo_texture = shared_texture
		instance.uv1_scale = Vector3(scale.x, scale.y, 1)
		instance.uv1_offset = Vector3(offset.x, offset.y, 0)
		overrides.append(instance)

	# Only an isolated group of two or four flat number quads is changed.
	if face_count not in [4, 8]:
		return false
	for surface: int in overrides.size():
		plate.set_surface_override_material(surface, overrides[surface])
	plate.set_meta("r211t_serial", serial)
	return true


static func _tile_rect(serial: int, tiles: Dictionary) -> Rect2i:
	if tiles.is_empty():
		return Rect2i(SERIAL_ORIGINS[serial], TILE_SIZE)
	var data: Variant = tiles.get("serial-%d" % serial)
	if not data is Dictionary or data.get("atlas") != "print":
		return Rect2i()
	var candidate := Rect2i(int(data.get("x", -1)), int(data.get("y", -1)),
		int(data.get("width", -1)), int(data.get("height", -1)))
	if not Rect2i(Vector2i.ZERO, ATLAS_SIZE).encloses(candidate):
		return Rect2i()
	return candidate


static func _uv_bounds(points: PackedVector2Array) -> Rect2:
	var bottom_left := Vector2(INF, INF)
	var top_right := Vector2(-INF, -INF)
	for point: Vector2 in points:
		bottom_left = Vector2(minf(point.x, bottom_left.x), minf(point.y, bottom_left.y))
		top_right = Vector2(maxf(point.x, top_right.x), maxf(point.y, top_right.y))
	return Rect2(bottom_left, top_right - bottom_left)
