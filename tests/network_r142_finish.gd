extends SceneTree

const Finish := preload("res://scripts/manhattan/network_train_finish.gd")
const Car := preload("res://scripts/manhattan/network_authored_car.gd")
const LOD := preload("res://scripts/manhattan/network_authored_lod.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")

var checked := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checked += 1
	if not condition:
		failed += 1
		push_error(label)


func _run() -> void:
	for kind: String in ["cab","intermediate"]:
		var near := load("res://assets/trains/r142/r142-%s.glb" % kind) as PackedScene
		var car := Car.new()
		root.add_child(car)
		car.configure(near,Stock.get_profile("R142"),kind == "cab")
		var tuned := 0
		for part: MeshInstance3D in car.find_children("*","MeshInstance3D",true,false):
			for surface: int in part.mesh.get_surface_count():
				var original := part.mesh.surface_get_material(surface) as BaseMaterial3D
				if original == null or not Finish.R142_METALLIC_SCALE.has(original.resource_name):
					continue
				var active := part.get_active_material(surface)
				_check(active == Finish.city_material(original) and active != original,kind+" near material override")
				if Finish.R142_SHEETS.has(original.resource_name):
					var steel := active as ShaderMaterial
					_check(steel != null and steel.shader == Finish.STAINLESS
						and steel.get_shader_parameter("steel_albedo") == original.albedo_texture
						and steel.get_shader_parameter("patina") == Finish.PATINA,kind+" sourced grain and tunable reflection")
				else:
					var satin := active as BaseMaterial3D
					_check(satin != null and satin.metallic < original.metallic
						and satin.albedo_texture == original.albedo_texture
						and satin.metallic_texture == original.metallic_texture
						and not satin.emission_enabled,kind+" graphite and fiberglass texture preserved")
				tuned += 1
		_check(tuned >= 3,kind+" steel is present")
		car.free()
		for suffix: String in ["-mid","-lod"]:
			var source := load("res://assets/trains/r142/r142-%s%s.glb" % [kind,suffix]) as PackedScene
			var mesh := LOD.bake(source,{},suffix == "-mid")
			var tuned_shell := false
			for surface: int in mesh.get_surface_count():
				var material := mesh.surface_get_material(surface)
				if material != null and material.resource_name == "R142 Brushed Stainless":
					if suffix == "-mid":
						tuned_shell = material is ShaderMaterial and material.shader == Finish.STAINLESS
					else:
						tuned_shell = material is BaseMaterial3D and is_equal_approx(material.metallic,.42)
			_check(tuned_shell,kind+suffix+" uses its intended steel tier")
	var marker := StandardMaterial3D.new()
	marker.resource_name = "R142 Red Two Route Display"
	_check(Finish.city_material(marker) == marker,"route rendering is not changed")
	print("R142 CITY STEEL: ",checked-failed,"/",checked)
	quit(failed)
