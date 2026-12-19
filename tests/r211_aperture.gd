extends SceneTree

var _hits := 0
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var model := load("res://scenes/r211_preview.tscn") as PackedScene
	var view := model.instantiate() as Node3D
	root.add_child(view)
	var cab := view.get_node("Cab") as Node3D
	var middle := view.get_node("Intermediate") as Node3D
	var shapes: Dictionary = {}
	for car in [cab, middle]:
		for child in car.find_children("*", "MeshInstance3D", true, false):
			var mesh := child as MeshInstance3D
			if not shapes.has(mesh.mesh):
				var triangle_shape := mesh.mesh.create_trimesh_shape()
				triangle_shape.backface_collision = true
				shapes[mesh.mesh] = triangle_shape
			var block := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			block.collision_layer = 16
			block.collision_mask = 0
			shape.shape = shapes[mesh.mesh]
			block.add_child(shape)
			mesh.add_child(block)
	await physics_frame
	await physics_frame
	var test := [
		[cab, [-6.0902, -1.7722, 2.5458, 6.8638]],
		[middle, [-6.7678, -2.2560, 2.2558, 6.7677]],
	]
	_probe(view, test, false)
	view.set_doors_open(true)
	await create_timer(1.0).timeout
	await physics_frame
	await physics_frame
	_probe(view, test, true)
	_check_closed_end(view, cab, 1)
	_check_closed_end(view, middle, -1)
	_check_closed_end(view, middle, 1)
	var detail_tiers := ["LOD", "Mid"] if "--mid" in OS.get_cmdline_user_args() else ["LOD"]
	for tier: String in detail_tiers:
		for spec: Array in [["Cab", [1]], ["Intermediate", [-1, 1]]]:
			var proxy := view.get_node_or_null(spec[0] + tier) as Node3D
			if proxy == null:
				_hits += 1
				_checks += 1
				push_error("Missing visual tier " + spec[0] + tier)
				continue
			await _probe_proxy(view, proxy, spec[1], 10.0 + detail_tiers.find(tier) * 10.0)
	print("Rendered shell: %d/%d side aperture and closed-end probes" % [_checks - _hits, _checks])
	quit(1 if _hits else 0)


func _probe_proxy(view: Node3D, proxy: Node3D, ends: Array, height: float) -> void:
	proxy.position.y = height
	for child in proxy.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		var block := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		block.collision_layer = 16
		block.collision_mask = 0
		shape.shape = mesh.mesh.create_trimesh_shape()
		(shape.shape as ConcavePolygonShape3D).backface_collision = true
		block.add_child(shape)
		mesh.add_child(block)
	await physics_frame
	await physics_frame
	for end: int in ends:
		_check_closed_end(view, proxy, end)


func _probe(view: Node3D, tests: Array, is_open: bool) -> void:
	for pair: Array in tests:
		var car: Node3D = pair[0]
		for along: float in pair[1]:
			for side: int in [-1, 1]:
				for y: float in [1.50, 2.45, 2.82]:
					for leaf_offset: float in [-0.32, 0.32]:
						var ray := PhysicsRayQueryParameters3D.create(
							car.to_global(Vector3(side * 1.7, y, along + leaf_offset)),
							car.to_global(Vector3(side * 1.18, y, along + leaf_offset)), 16)
						var contact := view.get_world_3d().direct_space_state.intersect_ray(ray)
						_checks += 1
						if contact.is_empty() != is_open:
							_hits += 1
							print("Unexpected triangle contact? %s %s %.2f %.2f %.2f %s" % [
								car.name, is_open, along, leaf_offset, y, str(contact.get("position"))])


func _check_closed_end(view: Node3D, car: Node3D, end: int) -> void:
	for x: float in [-0.24, 0.0, 0.24]:
		for height: float in [1.50, 1.90, 2.45, 2.70]:
			var ray := PhysicsRayQueryParameters3D.create(
				car.to_global(Vector3(x, height, end * 8.73)),
				car.to_global(Vector3(x, height, end * 9.16)), 16)
			var hit := view.get_world_3d().direct_space_state.intersect_ray(ray)
			_checks += 1
			if hit.is_empty():
				_hits += 1
				push_error("%s: open end at %d, x=%.2f, y=%.2f" % [car.name, end, x, height])
