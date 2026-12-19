extends SceneTree

const CITY := preload("res://scenes/city_preview.tscn")
const REQUESTED := {
	"2:0":"R142", "4:0":"R142", "4:1":"R142", "5:0":"R142", "5:1":"R142", "5:2":"R142",
	"E:0":"R160B", "E:1":"R160B", "F:0":"R160B", "F:1":"R160B", "R:0":"R160B", "R:1":"R160B",
	"A:0":"R211A", "A:1":"R211A", "A:2":"R211A", "B:0":"R211A", "C:0":"R211A", "D:0":"R211A", "H:0":"R211A",
	"G:0":"R211T"
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var city := CITY.instantiate()
	city.live_stock_by_path = REQUESTED
	root.add_child(city)
	if not city.network_built:
		await city.network_ready
	city.set_process(false)
	city.set_physics_process(false)
	var reports: Dictionary = city.traffic.stock_path_reports()
	var failures := 0
	var keys := reports.keys()
	keys.sort()
	for key: String in keys:
		var report: Dictionary = reports[key]
		var route_id := key.get_slice(":",0)
		var path_index := key.get_slice(":",1).to_int()
		var active_runs := 0
		for run in city.traffic._runs:
			if run.corridor.route != route_id or int(run.corridor.index) != path_index:
				continue
			if String(run.corridor.profile.id) == report.requested_model:
				active_runs += 1
		if report.accepted != (active_runs > 0):
			failures += 1
			printerr("Live train count does not match the approval report: ", key)
		if ("--require=" + key in OS.get_cmdline_user_args()) and not report.accepted:
			failures += 1
			printerr("Expected physical service for ",key,": ",report.reason)
		print("CITY_STOCK ", key, " ", JSON.stringify({
			"requested": report.requested_model, "active": report.active_model, "runs": active_runs,
			"reason": report.reason, "door_calls": report.checked_calls,
			"platform_failures": report.failed_calls, "rail_issues": report.rail_issues,
		}))
	city.queue_free()
	await process_frame
	print("City stock gates: %d routes, %d inconsistent results" % [keys.size(),failures])
	quit(failures)
