extends SceneTree

const CITY := preload("res://scenes/city_preview.tscn")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const Traffic := preload("res://scripts/manhattan/network_service.gd")
const REQUESTED := {
	"2:0":"R142", "4:0":"R142", "4:1":"R142", "5:0":"R142", "5:1":"R142", "5:2":"R142",
	"E:0":"R160B", "E:1":"R160B", "F:0":"R160B", "F:1":"R160B", "FX:0":"R160B", "R:0":"R160B", "R:1":"R160B",
	"A:0":"R211A", "A:1":"R211A", "A:2":"R211A", "B:0":"R211A", "C:0":"R211A", "D:0":"R211A", "H:0":"R211A",
	"G:0":"R211T"
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var failures := 0
	var city := CITY.instantiate()
	root.add_child(city)
	if not city.network_built:
		await city.network_ready
	city.set_process(false)
	city.set_physics_process(false)
	var production: Dictionary = city.traffic.stock_path_reports()
	var configured: Dictionary = city.live_stock_by_path
	var args := OS.get_cmdline_user_args()
	if "--verified-fleet-only" in args:
		configured = configured.duplicate()
		for key: String in configured.keys():
			if not production.get(key,{}).get("accepted",false):
				configured.erase(key)
	if configured.get("2:0") != "R142":
		failures += 1
		printerr("The certified Line 2 deployment must remain configured.")
	var assignments := {}
	for key: String in configured:
		var model_id := String(configured[key])
		var report: Dictionary = production.get(key,{})
		if not report.get("accepted",false) or report.get("active_model") != model_id:
			failures += 1
			printerr("Configured deployment is not running: ",key," ",model_id)
			continue
		var route := key.get_slice(":",0)
		if not assignments.has(model_id): assignments[model_id] = []
		if route not in assignments[model_id]: assignments[model_id].append(route)
	var actual: Dictionary = city.borough_map._fleet_assignments
	if actual.size() != assignments.size():
		failures += 1
		printerr("Fleet catalog differs from the active model set.")
	for model_id: String in assignments:
		var routes: Array = assignments[model_id]
		routes.sort()
		var displayed := Array(actual.get(model_id,PackedStringArray()))
		displayed.sort()
		if displayed != routes:
			failures += 1
			printerr("Fleet catalog has wrong routes for ",model_id,": ",displayed)
	var requests := {} if "--production" in args else REQUESTED.duplicate()
	requests.merge(configured,true)
	for arg: String in args:
		if arg.begins_with("--require-live=") and not configured.has(arg.trim_prefix("--require-live=")):
			failures += 1
			printerr("Required deployment is absent: ",arg.trim_prefix("--require-live="))
		if arg.begins_with("--require=") and not requests.has(arg.trim_prefix("--require=")):
			failures += 1
			printerr("Required path not included in this audit: ",arg.trim_prefix("--require="))
	var findings := _audit_requests(city,requests)
	var keys := findings.keys()
	keys.sort()
	var ready: Array[String] = []
	var rendered_models := {}
	for key: String in keys:
		var report: Dictionary = findings[key]
		var live := production.has(key) and bool(production[key].accepted)
		var active_runs := 0
		var first_run = null
		for run in city.traffic._runs:
			if run.corridor.route == key.get_slice(":",0) and int(run.corridor.index) == key.get_slice(":",1).to_int() 					and String(run.corridor.profile.id) == report.requested:
				active_runs += 1
				if first_run == null: first_run = run
		if live:
			var model := String(report.requested)
			var sample := _render_scheduled_stock(city,first_run,not rendered_models.has(model))
			if not sample:
				failures += 1
				printerr("No visible running model with a current sign: ",key," ",model)
			else:
				rendered_models[model] = true
		var forced: bool = production.get(key, {}).get("forced", false)
		if live != (active_runs > 0) or (live and not report.ready and not forced) or (forced and not live):
			failures += 1
			printerr("Production assignment and readiness disagree: ",key)
		if ("--require="+key in args and not report.ready) or ("--require-live="+key in args and not live):
			failures += 1
			printerr("Expected physical service for ",key)
		if report.ready: ready.append(key)
		report["live"] = live
		report["forced"] = forced
		report["runs"] = active_runs
		print("CITY_STOCK ",key," ",JSON.stringify(report))
	if bool(production.get("2:0",{}).get("accepted",false)):
		if not _render_boardable_r142(city):
			failures += 1
			printerr("Certified Line 2 did not yield a real R142 with an open platform door and a current display.")
	city.queue_free()
	await process_frame
	var active := keys.filter(func(key: String) -> bool: return findings[key].live)
	print("City stock gates: %d paths, %d active (%s), %d geometry-ready (%s), %d inconsistent results" % [
		keys.size(),active.size(),", ".join(active),ready.size(),", ".join(ready),failures])
	quit(failures)


func _audit_requests(city: Node3D, requests: Dictionary) -> Dictionary:
	var selected := {}
	var reports := {}
	for key: String in requests:
		selected[key.get_slice(":",0)] = true
		reports[key] = {"requested":requests[key],"ready":false,"checked_calls":0,"warnings":[],
			"solid":[], "passenger_paths":[], "rail":[], "service": []}
	var decks := {}
	var check_call := func(route: String, path_index: int, station: String, direction: int,
			role: String, poses: Array[Transform3D], stock_id: String) -> bool:
		if not decks.has(station): decks[station] = city._preview_stock_deck(station)
		var clean := Passenger.platform_service_issues(poses,decks[station],stock_id)
		var report: Dictionary = reports["%s:%d" % [route,path_index]]
		var at := {"station_id":station,"direction":direction,"call_kind":role}
		if city.by_id.has(station): at["name"] = city.stops[city.by_id[station]].name
		for category: String in ["solid","passenger_paths","warnings"]:
			if clean.has(category):
				var issue := at.duplicate()
				issue.merge(clean[category])
				report[category].append(issue)
		return Passenger.platform_service_allowed(clean)
	var selected_lines: Array = city.lines.filter(func(line: Dictionary) -> bool: return selected.has(line.id))
	var probe := Traffic.new()
	probe.build(selected_lines,city.stops,city.project,city._rail_level,city._platform_axis,city._local_spacing,
		city._platform_lead,city._allows_track_span,city._line_one_path,city._line_one_right,city._terminal_crossover,
		requests,check_call)
	var exercised := probe.stock_path_reports()
	for key: String in exercised:
		var trace: Dictionary = exercised[key]
		var report: Dictionary = reports[key]
		report.checked_calls = trace.checked_calls
		report.rail.append_array(trace.rail_issues)
		for issue: Dictionary in trace.failed_calls:
			if issue.reason == "rail_fit": report.rail.append(issue)
			elif issue.reason != "platform_fit": report.service.append(issue)
		var reason := String(trace.reason)
		if reason not in ["","platform_fit","rail_fit","incomplete_running_rail","missing_physical_turnback","missing_verified_call","offstage_reversal"]:
			report.service.append({"reason":reason})
		report["hard_count"] = report.solid.size()+report.passenger_paths.size()+report.rail.size()+report.service.size()
		report["warning_count"] = report.warnings.size()
		report.ready = trace.accepted and report.hard_count == 0
	return reports


func _render_scheduled_stock(city: Node3D, run: Variant, draw: bool) -> bool:
	if run == null:
		return false
	var service = city.traffic
	for i: int in run.legs.size():
		var leg: Dictionary = run.legs[i]
		if leg.kind != service.Leg.RUNNING or float(leg.length) < 30.0:
			continue
		service._clock = run.start_times[i] + float(leg.duration)*.46 - run.shift + run.delay
		service._stale = true
		var row: Dictionary = service.ride_row(run.id)
		if row.is_empty() or row.get("dwell",false) or row.get("model_id") != run.corridor.profile.id:
			continue
		if row.car_samples.size() != Stock.consist_count(String(row.model_id),String(row.route)):
			return false
		var display: Dictionary = city.stock_displays.for_service(row)
		if display.get("materials",{}).is_empty():
			return false
		if draw:
			var eye: Vector3 = row.position + Vector3(3.0,1.3,1.0)
			city.train_draw.update_trains([row],eye,service.pose_at)
			for car: Dictionary in row.car_samples:
				var index := int(car.car_index)
				if not city.train_draw._poses.has("%s/%d" % [run.id,index]):
					return false
			var index := int(row.car_samples[0].car_index)
			if not city.train_draw.can_display_detailed(run.id,index):
				return false
			if row.model_id == "R188":
				var chosen: Dictionary = row.car_samples[-1]
				var rear_eye: Vector3 = chosen.position + Vector3(3.0,1.3,1.0)
				city.train_draw.update_trains([row],rear_eye,service.pose_at)
				if not city.train_draw.can_display_detailed(run.id,int(chosen.car_index)):
					return false
		return true
	return false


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
