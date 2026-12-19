extends SceneTree

const Displays := preload("res://scripts/manhattan/network_stock_displays.gd")
var _checks := 0
var _fails := 0


func _initialize() -> void:
	var display := Displays.new()
	var cases := [
		["R142", "2", "201", "247", "R142 Amber Destination Panel", Vector2i(256,64)],
		["R142", "4", "401", "250", "R142 Red Two Route Display", Vector2i(128,128)],
		["R160B", "F", "F01", "D43", "R160_Print_side-destination", Vector2i(480,128)],
		["R160B", "E", "G05", "E01", "R160_Print_find-f", Vector2i(768,146)],
		["R160B", "FX", "F01", "D43", "R160_Print_side-destination", Vector2i(480,128)],
		["R211A", "A", "A02", "H11", "R211A_Sign_display", Vector2i(1024,512)],
		["R211A", "H", "H04", "H15", "R211A_Sign_display", Vector2i(1024,512)],
		["R211T", "G", "G22", "F27", "R211T_Sign_display", Vector2i(1024,512)],
	]
	for row: Array in cases:
		var a := display.variants(row[0], row[1], row[2])
		var b := display.for_service({"model_id":row[0], "route":row[1], "destination_id":row[3]})
		_expect(not a.is_empty() and not b.is_empty(), "both destinations have a pack")
		if a.is_empty() or b.is_empty(): continue
		var m := a.materials.get(row[4]) as StandardMaterial3D
		var n := b.materials.get(row[4]) as StandardMaterial3D
		_expect(m != null and n != null, "signed surface matches the named original")
		if m == null or n == null: continue
		_expect(Vector2i(m.albedo_texture.get_size()) == row[5], "existing UV pixel contract")
		_expect(m.albedo_texture == m.emission_texture, "night and day use the same letters")
		_expect(m == display.variants(row[0],row[1],row[2]).materials[row[4]], "materials cached by destination")
		_expect((m.albedo_texture == n.albedo_texture) == String(row[4]).contains("Route Display"),
			"terminals change side text but not a route-only front token")
	var express: Dictionary = display.variants("R160B", "FX", "D43").materials
	var local: Dictionary = display.variants("R160B", "F", "D43").materials
	_expect(express.has("R160_Print_route-f") and local.has("R160_Print_route-f")
		and express["R160_Print_route-f"].albedo_texture != local["R160_Print_route-f"].albedo_texture,
		"Culver express uses a distinct front sign")
	_expect(display.variants("R211T", "A", "A02").is_empty(), "no new display for wrong fleet route")
	_expect(display.variants("R62A", "1", "142").is_empty(), "legacy signs untouched")
	_expect(String(display.variants("R142", "2", "../fake").key).ends_with("-default"), "invalid destination uses fallback")
	print("Raster service displays: %d/%d" % [_checks - _fails, _checks])
	quit(_fails)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_fails += 1
		printerr(label)
