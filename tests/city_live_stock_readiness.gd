extends SceneTree

const CITY := preload("res://scenes/city_preview.tscn")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const Traffic := preload("res://scripts/manhattan/network_service.gd")
const REQUESTED := {
	"2:0":"R142", "4:0":"R142", "4:1":"R142", "5:0":"R142", "5:1":"R142", "5:2":"R142",
	"E:0":"R160B", "E:1":"R160B", "F:0":"R160B", "F:1":"R160B", "R:0":"R160B", "R:1":"R160B",
	"A:0":"R211A", "A:1":"R211A", "A:2":"R211A", "B:0":"R211A", "C:0":"R211A", "D:0":"R211A", "H:0":"R211A",
	"G:0":"R211T"
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var failures := _check_fixtures()
	if "--fixture-only" in OS.get_cmdline_user_args():
		quit(failures)
		return
	var city := CITY.instantiate()
	root.add_child(city)
	if not city.network_built:
		await city.network_ready
	city.set_process(false)
	city.set_physics_process(false)
	var production: Dictionary = city.traffic.stock_path_reports()
	if production.size() != 1 or not production.get("2:0",{}).get("accepted",false):
		failures += 1
		printerr("F5 must contain only the certified line 2 deployment")
	if city.borough_map._fleet_assignments.get("R142",PackedStringArray()) != PackedStringArray(["2"]):
		failures += 1
		printerr("Fleet catalog does not report the active line 2.")
	var requests: Dictionary = {"2:0":"R142"} if "--production" in OS.get_cmdline_user_args() else REQUESTED
	var findings := _audit_requests(city,requests)
	var keys := findings.keys()
	keys.sort()
	var ready: Array[String] = []
	for key: String in keys:
		var report: Dictionary = findings[key]
		var live := production.has(key) and bool(production[key].accepted)
		var active_runs := 0
		for run in city.traffic._runs:
			if run.corridor.route == key.get_slice(":",0) and int(run.corridor.index) == key.get_slice(":",1).to_int() 					and String(run.corridor.profile.id) == report.requested:
				active_runs += 1
		if live != (active_runs > 0) or (live and not report.ready):
			failures += 1
			printerr("Production assignment and readiness disagree: ",key)
		if "--require="+key in OS.get_cmdline_user_args() and not report.ready:
			failures += 1
			printerr("Expected physical service for ",key)
		if report.ready: ready.append(key)
		report["live"] = live
		report["runs"] = active_runs
		print("CITY_STOCK ",key," ",JSON.stringify(report))
	if "--require=2:0" in OS.get_cmdline_user_args() and bool(production.get("2:0",{}).get("accepted",false)):
		if not _render_boardable_r142(city):
			failures += 1
			printerr("Certified Line 2 did not yield a real R142 with an open platform door and a current display.")
	city.queue_free()
	await process_frame
	print("City stock gates: %d paths, %d ready (%s), %d inconsistent results" % [
		keys.size(),ready.size(),", ".join(ready),failures])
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
		var clean := _check_platform(poses,decks[station],stock_id)
		var report: Dictionary = reports["%s:%d" % [route,path_index]]
		var at := {"station_id":station,"direction":direction,"call_kind":role}
		if city.by_id.has(station): at["name"] = city.stops[city.by_id[station]].name
		for category: String in ["solid","passenger_paths","warnings"]:
			if clean.has(category):
				var issue := at.duplicate()
				issue.merge(clean[category])
				report[category].append(issue)
		return not clean.has("solid") and not clean.has("passenger_paths")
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
		if reason not in ["","platform_fit","rail_fit","incomplete_running_rail","missing_physical_turnback","missing_verified_call"]:
			report.service.append({"reason":reason})
		if trace.accepted:
			_check_cycle(probe,key,report)
		report["hard_count"] = report.solid.size()+report.passenger_paths.size()+report.rail.size()+report.service.size()
		report["warning_count"] = report.warnings.size()
		report.ready = trace.accepted and report.hard_count == 0
	return reports


func _check_cycle(probe: RefCounted, key: String, report: Dictionary) -> void:
	for run in probe._runs:
		if run.corridor.route != key.get_slice(":",0) or int(run.corridor.index) != key.get_slice(":",1).to_int():
			continue
		for leg: Dictionary in run.legs:
			if int(leg.kind) == probe.Leg.OFFSTAGE:
				report.rail.append({"reason":"offstage_reversal","station_id":leg.station_id,
					"direction":leg.direction,"at_m":leg.distance})
			elif int(leg.kind) == probe.Leg.TURNBACK and not probe._has_terminal_road(run.corridor,leg.station_id):
				report.rail.append({"reason":"unmodeled_track_change","station_id":leg.station_id,
					"direction":leg.direction,"at_m":leg.distance})
		return


func _check_platform(poses: Array[Transform3D], deck: Dictionary, model_id: String) -> Dictionary:
	if deck.is_empty() or poses.is_empty():
		return {"passenger_paths":{"reason":"missing_boarding_geometry"}}
	var stock := Stock.get_profile(model_id)
	if stock.is_empty():
		return {"passenger_paths":{"reason":"missing_car_geometry"}}
	var findings := {}
	var shell_hits: Array[int] = []
	var sill_hits: Array[int] = []
	var groups := {}
	var nominal := 0
	for index in poses.size():
		var pose := poses[index]
		if not Passenger._shell_clears_platform(pose,deck,stock): shell_hits.append(index+1)
		var kind := Stock.car_kind(model_id,index)
		var reversed := Stock.cab_reversed(model_id,index)
		var has_sill_hit := false
		for side: int in [-1,1]:
			var bays := Stock.door_slots(model_id,kind,reversed,side)
			if side == 1: nominal += bays.size()
			for bay in bays:
				if _sill_cuts_deck(pose,deck,stock,side,bay): has_sill_hit = true
				var landing := Passenger.doorway_landing(pose,side,bay,deck,model_id)
				if not landing.is_finite(): continue
				var strip := Passenger._platform_strip(Passenger.platform_coordinates(landing,deck).x,deck)
				var key := Vector2i(side,strip)
				if not groups.has(key): groups[key] = {"cars":{},"apertures":0}
				var per_car: Dictionary = groups[key].cars
				per_car[index+1] = int(per_car.get(index+1,0))+1
				groups[key].apertures += 1
		if has_sill_hit: sill_hits.append(index+1)
	if not shell_hits.is_empty() or not sill_hits.is_empty():
		findings["solid"] = {"reason":"train_intersects_deck","shell_cars":shell_hits,"sill_cars":sill_hits}
	var best := {"cars":{},"apertures":0}
	for group: Dictionary in groups.values():
		if group.cars.size() > best.cars.size() or (group.cars.size() == best.cars.size() and group.apertures > best.apertures):
			best = group
	if best.cars.size() < poses.size():
		var stranded: Array[int] = []
		for i in range(1,poses.size()+1):
			if not best.cars.has(i): stranded.append(i)
		findings["passenger_paths"] = {"reason":"no_working_door_on_common_deck","cars":stranded,
			"working_apertures":best.apertures,"nominal_apertures":nominal}
	elif not Passenger.formation_fits_platform(poses,deck,model_id) and not findings.has("solid"):
		var partial: Array[int] = []
		for i in range(1,poses.size()+1):
			var kind := Stock.car_kind(model_id,i-1)
			if int(best.cars[i]) < Stock.door_slots(model_id,kind,false,1).size(): partial.append(i)
		findings["warnings"] = {"reason":"partial_door_clearance","cars":partial,
			"lane_edge_only":partial.is_empty(),"working_apertures":best.apertures,"nominal_apertures":nominal}
	return findings


func _sill_cuts_deck(pose: Transform3D, deck: Dictionary, stock: Dictionary, side: int, bay: float) -> bool:
	var deck_y := float(deck.get("floor_y",Passenger.PLATFORM_Y))
	var floor_y := float(stock.floor_y)
	var x := side*float(stock.threshold_x)
	var edge := float(stock.door_half_width)*.98
	for z: float in [bay-edge,bay,bay+edge]:
		var sill := Passenger.platform_coordinates(pose*Vector3(x,floor_y,z),deck)
		var bottom := Passenger.platform_coordinates(pose*Vector3(x,floor_y-.04,z),deck)
		if minf(sill.y,bottom.y) > deck_y+.02 or maxf(sill.y,bottom.y) < deck_y-.50: continue
		var point := sill if bottom.y > sill.y else bottom
		if Passenger._over_platform(point,deck,0.0,false): return true
	return false


func _check_fixtures() -> int:
	var failed := 0
	var consist: Array[Transform3D] = []
	for index in 10:
		consist.append(Transform3D(Basis.IDENTITY,Vector3(1.905,0,(index-4.5)*15.6464)))
	var dry := {"frame":Transform3D.IDENTITY,"form":"side","edge":3.392,"outer":7.5,"half_length":89.0}
	var gap := dry.duplicate()
	var bay := consist[0].origin.z+.42
	gap.to_coordinates = func(point: Vector3) -> Vector3:
		if absf(point.z-bay) < .64: point.x -= .36
		return point
	gap.from_coordinates = func(point: Vector3) -> Vector3:
		if absf(point.z-bay) < .64: point.x += .36
		return point
	var solid := dry.duplicate()
	solid.edge = 3.17
	var stranded := dry.duplicate()
	stranded.edge = 3.86
	var cases := [
		["nominal dock",dry,[]],
		["one wide gap with alternative working doors",gap,["warnings"]],
		["body and sills intersect",solid,["solid","passenger_paths"]],
		["usable platform but no passenger crossing",stranded,["passenger_paths"]],
	]
	for each: Array in cases:
		var tags := _check_platform(consist,each[1],"R142").keys()
		tags.sort()
		var expected: Array = each[2]
		expected.sort()
		if tags != expected:
			failed += 1
			printerr("Incorrect readiness diagnostic for ",each[0],": ",tags)
	print("Readiness fixtures: %d/%d" % [cases.size()-failed,cases.size()])
	return failed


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
