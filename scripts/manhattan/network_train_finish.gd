extends RefCounted

const R142_METALLIC_SCALE := {
	"R142 Brushed Stainless": .42,
	"R142 Coated Fiberglass Bonnet": .42,
	"R142 Stainless Trim": .55,
	"R142 Stainless Door Sheet": .42,
	"R142 Bonnet Brushed Door": .42,
}

static var _city_materials: Dictionary = {}


static func city_material(source: Material) -> Material:
	if not source is BaseMaterial3D or not R142_METALLIC_SCALE.has(source.resource_name):
		return source
	if not _city_materials.has(source):
		# The city has no tunnel reflection probe. Keep the steel legible in ambient light.
		var finish := source.duplicate(false) as BaseMaterial3D
		finish.metallic *= float(R142_METALLIC_SCALE[source.resource_name])
		_city_materials[source] = finish
	return _city_materials[source]
