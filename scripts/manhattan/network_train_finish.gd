extends RefCounted

const STAINLESS := preload("res://materials/r142_city_stainless.gdshader")
const PATINA := preload("res://materials/patina.png")
const R142_SHEETS := ["R142 Brushed Stainless", "R142 Stainless Door Sheet", "R142 Bonnet Brushed Door"]

const R142_METALLIC_SCALE := {
	"R142 Brushed Stainless": .42,
	"R142 Coated Fiberglass Bonnet": .42,
	"R142 Stainless Trim": .55,
	"R142 Stainless Door Sheet": .42,
	"R142 Bonnet Brushed Door": .42,
}

static var _city_materials: Dictionary = {}


static func city_material(source: Material, detailed := true) -> Material:
	if not source is BaseMaterial3D or not R142_METALLIC_SCALE.has(source.resource_name):
		return source
	var key := "%d:%s" % [source.get_instance_id(), detailed]
	if not _city_materials.has(key):
		var finish: Material
		if detailed and source.resource_name in R142_SHEETS:
			var steel := ShaderMaterial.new()
			steel.shader = STAINLESS
			steel.resource_name = source.resource_name
			steel.set_shader_parameter("patina", PATINA)
			steel.set_shader_parameter("sheet_tone", source.albedo_color)
			steel.set_shader_parameter("textured", source.albedo_texture != null)
			steel.set_shader_parameter("steel_albedo", source.albedo_texture)
			finish = steel
		else:
			var satin := source.duplicate(false) as BaseMaterial3D
			satin.metallic *= float(R142_METALLIC_SCALE[source.resource_name])
			finish = satin
		_city_materials[key] = {"original": source, "finish": finish}
	return _city_materials[key].finish
