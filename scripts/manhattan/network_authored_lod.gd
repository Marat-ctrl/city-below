extends RefCounted

const TrainFinish := preload("res://scripts/manhattan/network_train_finish.gd")


static func bake(source: PackedScene, display_materials: Dictionary = {}, detailed := true) -> ArrayMesh:
	var car := source.instantiate() as Node3D
	var by_material := {}
	for part: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		# Mid-range plates would otherwise repeat one number on the whole fleet.
		if part.name == "Serial_Plates" or part.mesh == null:
			continue
		var transform := _relative_to(part,car)
		for surface: int in part.mesh.get_surface_count():
			var material := part.get_active_material(surface)
			if material != null:
				material = display_materials.get(material.resource_name,TrainFinish.city_material(material,detailed))
			var group: SurfaceTool = by_material.get(material)
			if group == null:
				group = SurfaceTool.new()
				group.begin(Mesh.PRIMITIVE_TRIANGLES)
				group.set_material(material)
				by_material[material] = group
			group.append_from(part.mesh,surface,transform)
	var mesh := ArrayMesh.new()
	for group: SurfaceTool in by_material.values():
		group.commit(mesh)
	car.free()
	return mesh


static func _relative_to(part: Node3D, root: Node3D) -> Transform3D:
	var accumulated := Transform3D.IDENTITY
	var node := part
	while node != root:
		accumulated = node.transform * accumulated
		node = node.get_parent() as Node3D
	return accumulated
