extends SceneTree

const CITY := preload("res://scenes/city_preview.tscn")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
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
	if "--production" not in OS.get_cmdline_user_args(): city.live_stock_by_path = REQUESTED
	root.add_child(city)
	if not city.network_built:
		await city.network_ready
	city.set_process(false)
	city.set_physics_process(false)
	var reports: Dictionary = city.traffic.stock_path_reports()
	var failures := 0
	if "--production" in OS.get_cmdline_user_args():
		if reports.size() != 1 or not reports.get("2:0",{}).get("accepted",false):
			failures += 1
			printerr("F5 must contain only the certified line 2 deployment")
		if city.borough_map._fleet_assignments.get("R142",PackedStringArray()) != PackedStringArray(["2"]):
			failures += 1
			printerr("Fleet catalog does not report the active line 2.")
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
	if "--require=2:0" in OS.get_cmdline_user_args() and reports.get("2:0",{}).get("accepted",false):
		if not _render_boardable_r142(city):
			failures += 1
			printerr("Certified Line 2 did not yield a real R142 with an open platform door and a current display.")
	city.queue_free()
	await process_frame
	print("City stock gates: %d routes, %d inconsistent results" % [keys.size(),failures])
	quit(failures)

func _render_boardable_r142(city: Node3D) -> bool:
	var service = city.traffic
	var station := "127"
	var run = null
	var segment := -1
	for call_at: Dictionary in service._calls_by_station.get(station,[]):
		var candidate = call_at.run
		if candidate.corridor.route != "2" or candidate.corridor.profile.id != "R142":
			continue
		run = candidate
		segment = int(call_at.index)
		break
	if run == null:
		return false
	service._clock = run.start_times[segment] - run.shift + run.delay + 3.0
	service._stale = true
	var row: Dictionary = service.ride_row(run.id)
	if row.get("model_id") != "R142" or row.get("station_id") != station or row.get("destination_id","") not in ["201","247"]:
		return false
	var deck: Dictionary = city._preview_stock_deck(station)
	var side := func(train: Dictionary, pose: Transform3D, index := 0) -> int:
		var model_id := String(train.model_id)
		return Passenger.platform_side(pose,deck,model_id,Stock.car_kind(model_id,index),
			Stock.cab_reversed(model_id,index))
	var slots := func(train: Dictionary, pose: Transform3D, open_side: int, index := 0) -> Array[float]:
		var model_id := String(train.model_id)
		return Passenger.platform_door_slots(pose,open_side,deck,model_id,Stock.car_kind(model_id,index),
			Stock.cab_reversed(model_id,index))
	var eye: Vector3 = row.position + Vector3(2,1.3,1)
	for i in 16:
		city.train_draw.update_trains([row],eye,service.pose_at,Vector3.INF,station,side,.075,slots)
	var doors: Array = city.train_draw.boardable_cars()
	for door: Dictionary in doors:
		if door.get("model_id") == "R142" and door.route == "2" and door.opening >= .9:
			print("Real City Below R142 at Times Square: open native doors on deck, heading to ",row.destination_id)
			return true
	return false
