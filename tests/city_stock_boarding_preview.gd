extends SceneTree

const CITY := preload("res://scenes/city_preview.tscn")

var _bad := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_bad += 1
		printerr(label)


func _run() -> void:
	var city := CITY.instantiate()
	root.add_child(city)
	await process_frame
	await process_frame
	var patch := Node3D.new()
	city.add_child(patch)
	for id: String in ["201","215","247","127","A27","G22","F27","D43","D16","R16"]:
		var index := int(city.by_id.get(id, -1))
		_check(index >= 0, "missing " + id)
		if index < 0:
			continue
		var quick: Dictionary = city._preview_stock_deck(id)
		var rendered: Node3D = city._build_station_model(index, patch)
		var actual: Dictionary = rendered.boarding_geometry()
		_check(quick == actual, "boarding preview mismatch for %s: %s vs %s" % [id, quick, actual])
		rendered.free()
	var reports: Dictionary = city.traffic.stock_path_reports()
	var configured: Dictionary = city.live_stock_by_path
	var verified := reports.size() == configured.size() and configured.get("2:0") == "R142"
	for path: String in configured:
		var report: Dictionary = reports.get(path,{})
		verified = verified and report.get("accepted",false) and report.get("active_model") == configured[path]
	_check(verified,"F5 runs exactly the configured, verified stock routes")
	patch.free()
	city.free()
	await process_frame
	print("Station deck preview parity: %d/%d" % [_checks - _bad, _checks])
	quit(_bad)
