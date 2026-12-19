extends RefCounted
## Per-run raster signs. Material names select signage surfaces, not body panels.

const SOURCE := "res://assets/trains/service_displays/"
const MODELS := {
	"R142": {
		"prefix": "r142", "routes": ["2", "4", "5"],
		"surfaces": {
			"R142 Red Two Route Display": "front",
			"R142 Amber Destination Panel": "side",
		},
	},
	"R160B": {
		"prefix": "r160b", "routes": ["E", "F", "FX", "R"],
		"surfaces": {
			"R160_Print_route-f": "front",
			"R160_Print_side-destination": "side",
			"R160_Print_saloon-info": "saloon",
			"R160_Print_find-f": "find",
		},
	},
	"R179": {
		"prefix": "r179", "routes": ["J", "Z"],
		"surfaces": {
			"R179_Print_route-a": "front",
			"R179_Print_side-destination": "side",
			"R179_Print_bulkhead": "saloon",
			"R179_Print_find": "find",
		},
	},
	"R188": {
		"prefix": "r188", "routes": ["7", "7X"],
		"surfaces": {
			"R188 Flushing Front Indicator": "front",
			"R188 Amber Destination": "side",
			"R188 Flushing Interior LED": "saloon",
			"R188 Flushing Strip Map": "find",
		},
	},
	"R211A": {
		"prefix": "r211a", "routes": ["A", "B", "C", "D", "H"],
		"surfaces": {"R211A_Sign_display": "atlas"},
	},
	"R211T": {
		"prefix": "r211t", "routes": ["G"],
		"surfaces": {"R211T_Sign_display": "atlas"},
	},
}
var _packs: Dictionary[String, Dictionary] = {}
var _textures: Dictionary[String, StandardMaterial3D] = {}


func for_service(row: Dictionary) -> Dictionary:
	return variants(String(row.get("model_id", "")), String(row.get("route", "")),
		String(row.get("destination_id", "")))


func variants(model_id: String, route: String, destination_id: String) -> Dictionary:
	if not MODELS.has(model_id):
		return {}
	var spec: Dictionary = MODELS[model_id]
	if route not in spec.routes:
		return {}
	var route_prefix := String(spec.prefix) + "-" + route
	# Jamaica Center's station split preserves the original GTFS sign ID.
	var sign_id := "G05" if model_id == "R179" and destination_id == "G05-JZ" else destination_id
	var station := sign_id if _is_station_key(sign_id) else "default"
	var anchor := "atlas" if model_id in ["R211A", "R211T"] else "side"
	if not ResourceLoader.exists(_asset(route_prefix, station, anchor), "Texture2D"):
		station = "default"
	var key := route_prefix + "-" + station
	if _packs.has(key):
		return _packs[key]
	var materials := {}
	for name: String in spec.surfaces:
		var use: String = spec.surfaces[name]
		var material := _sign(_asset(route_prefix, station, use))
		if material != null:
			materials[name] = material
	var pack := {"key": key, "materials": materials}
	_packs[key] = pack
	return pack


func _sign(path: String) -> StandardMaterial3D:
	if _textures.has(path):
		return _textures[path]
	if not ResourceLoader.exists(path, "Texture2D"):
		return null
	var texture := ResourceLoader.load(path, "Texture2D") as Texture2D
	if texture == null:
		return null
	var surface := StandardMaterial3D.new()
	surface.resource_name = path.get_file().get_basename()
	surface.albedo_texture = texture
	surface.roughness = .42
	surface.emission_enabled = true
	surface.emission = Color.WHITE
	surface.emission_energy_multiplier = .68
	surface.emission_texture = texture
	_textures[path] = surface
	return surface


static func _asset(prefix: String, station: String, use: String) -> String:
	return SOURCE + prefix + ("-" + station if use != "front" else "") + "-" + use + ".png"


static func _is_station_key(value: String) -> bool:
	if value.is_empty() or value.length() > 8:
		return false
	for i in value.length():
		var code := value.unicode_at(i)
		if not (code >= 48 and code <= 57 or code >= 65 and code <= 90):
			return false
	return true
