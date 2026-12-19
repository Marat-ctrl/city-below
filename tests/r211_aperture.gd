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
	print("Rendered shell door apertures: %d/%d checked" % [_checks - _hits, _checks])
	quit(1 if _hits else 0)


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
