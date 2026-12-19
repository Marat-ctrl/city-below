extends SceneTree

const Service := preload("res://scripts/manhattan/network_service.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const AXLE_SPAN := 2.0828

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var service := Service.new()
	_check(service.has_method("bogie_pose_at"), "authored trucks have a local axle-span rail sampler")
	if _failures == 0:
		_check_fixtures(service)
		if "--city" in OS.get_cmdline_user_args():
			await _check_live()
	print("Authored network bogies: %d/%d" % [_checks - _failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check_fixtures(service: RefCounted) -> void:
	var straight := _corridor(service,0.0,0.0)
	var grade := _corridor(service,0.0,0.0625)
	var curved := _corridor(service,65.0,0.025)
	for fixture: Array in [["straight",straight,0.0],["graded",grade,0.0625],["curved",curved,0.025]]:
		var label: String = fixture[0]
		var corridor = fixture[1]
		for rail_side: float in [-1.0,1.0]:
			var center := 110.0
			_spot(service,corridor,center,1,rail_side)
			var span := float(corridor.half_truck_span)
			var fore: Transform3D = service.call("bogie_pose_at","fixture",-span)
			var aft: Transform3D = service.call("bogie_pose_at","fixture",span)
			var body: Transform3D = service.pose_at("fixture",0.0)
			var fore_error := _axle_error(service,corridor,center+span,rail_side,fore)
			var aft_error := _axle_error(service,corridor,center-span,rail_side,aft)
			_check(maxf(fore_error,aft_error) < 0.006,
				"%s side %.0f puts both axles of both bogies on rail (%.3f / %.3f m)" % [label,rail_side,fore_error,aft_error])
			_check(absf(-fore.basis.z.y - float(fixture[2])) < 0.0015
				and absf(-aft.basis.z.y - float(fixture[2])) < 0.0015,
				"%s trucks independently preserve tangent grade" % label)
			if label == "curved":
				var before: Transform3D = service.pose_at("fixture",-span)
				var before_error := _axle_error(service,corridor,center+span,rail_side,before)
				_check(fore.basis.z.angle_to(aft.basis.z)>0.13
					and fore.origin.distance_to(before.origin)>0.15 and before_error>fore_error+0.12,
					"curved route no longer substitutes a second carbody chord for the bogie")
			else:
				_check(fore.basis.z.is_equal_approx(body.basis.z) and aft.basis.z.is_equal_approx(body.basis.z),
					"%s agrees with the body on uniform geometry" % label)
			_spot(service,corridor,center,-1,rail_side)
			var reversed_fore: Transform3D = service.call("bogie_pose_at","fixture",span)
			var reversed_aft: Transform3D = service.call("bogie_pose_at","fixture",-span)
			_check(reversed_fore.origin.is_equal_approx(fore.origin) and reversed_aft.origin.is_equal_approx(aft.origin)
				and reversed_fore.basis.z.is_equal_approx(-fore.basis.z)
				and reversed_aft.basis.z.is_equal_approx(-aft.basis.z),
				"%s reversing travel leaves the real two truck pivots fixed and flips their travel frame" % label)


func _corridor(service: RefCounted, radius: float, gradient: float) -> RefCounted:
	var corridor := Service.Corridor.new()
	corridor.route = "2"
	corridor.set_stock("R142")
	for index: int in 1361:
		var along := index*0.2
		var x := 0.0 if radius == 0.0 else radius * (1.0-cos(along/radius))
		var z := along if radius == 0.0 else radius * sin(along/radius)
		corridor.points.append(Vector3(x,along*gradient,z))
	service._mark_distances(corridor,Callable())
	return corridor


func _spot(service: RefCounted, corridor: RefCounted, center: float, direction: int, side: float) -> void:
	var run := Service.Run.new()
	run.corridor = corridor
	service._spotted["fixture"] = {"run":run,"distance":center,"direction":direction,"track_side":side}
	service._stale = false


func _axle_error(service: RefCounted, corridor: RefCounted, center: float, side: float, pose: Transform3D) -> float:
	var err := 0.0
	for extent: float in [-0.5*AXLE_SPAN,+0.5*AXLE_SPAN]:
		var axle := pose*Vector3(0,0,extent)
		var prior: Vector3 = service._track_point(corridor,center-2.0,side)
		var gap := INF
		for i: int in range(1,81):
			var rail: Vector3 = service._track_point(corridor,center-2.0+0.05*i,side)
			gap = minf(gap,axle.distance_to(Geometry3D.get_closest_point_to_segment(axle,prior,rail)))
			prior = rail
		err = maxf(err,gap)
	return err


func _check_live() -> void:
	var city := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
	root.add_child(city)
	if not city.network_built:
		await city.network_ready
	city.set_process(false)
	city.set_physics_process(false)
	var traffic: RefCounted = city.traffic
	var run = null
	for candidate in traffic._runs:
		if candidate.corridor.route == "2" and candidate.corridor.profile.id == "R142":
			run = candidate
			break
	_check(run != null,"production F5 actually includes an authored R142 run")
	if run == null:
		city.queue_free()
		await process_frame
		return
	var reports: Dictionary = traffic.stock_path_reports()
	_check(reports.get("2:0",{}).get("accepted",false),"the Line 2 fixture uses certified stock")
	var near_side := Callable(traffic,"bogie_pose_at")
	var old_error := 0.0
	var new_error := 0.0
	var measured := 0
	var largest_gain := 0.0
	var curve_time := 0.0
	for segment: int in run.legs.size():
		var leg: Dictionary = run.legs[segment]
		if leg.kind != Service.Leg.RUNNING or float(leg.length) < 30.0:
			continue
		var direction := int(leg.direction)
		var rail_side := Service._physical_side(run.corridor,direction)
		var elapsed := float(leg.duration)*0.46
		var distance: float = float(leg.distance)+direction*traffic._running_motion(leg,elapsed).x
		for offset: float in [-float(run.corridor.half_truck_span),float(run.corridor.half_truck_span)]:
			var axle_center := distance-direction*offset
			var new_pose: Transform3D = traffic._bogie_pose(run.corridor,axle_center,direction,rail_side)
			var old_pose: Transform3D = traffic._pose(run.corridor,axle_center,direction,rail_side)
			var new_gap := _axle_error(traffic,run.corridor,axle_center,rail_side,new_pose)
			var old_gap := _axle_error(traffic,run.corridor,axle_center,rail_side,old_pose)
			new_error = maxf(new_error,new_gap)
			old_error = maxf(old_error,old_gap)
			if old_gap-new_gap > largest_gain:
				largest_gain = old_gap-new_gap
				curve_time = run.start_times[segment]+elapsed
			measured += 1
	_check(measured > 60 and new_error < 0.012 and new_error < old_error,
		"real Line 2 measured %d local bogies, geometric axle error %.4f m (old %.4f m)" % [measured,new_error,old_error])
	print("Line 2 local rail sample: %d bogies, max axle-to-track-centre %.4f m vs body sampler %.4f m" % [measured,new_error,old_error])
	traffic._clock = curve_time-run.shift+run.delay
	traffic._stale = true
	var service_row: Dictionary = traffic.ride_row(run.id)
	_check(not service_row.is_empty() and not service_row.dwell,
		"real R142 is running at the measured curve")
	if not service_row.is_empty():
		var eye: Vector3 = service_row.position + Vector3(3.0,1.3,1.0)
		city.train_draw.update_trains([service_row],eye,traffic.pose_at)
		var first_sample: Dictionary = service_row.car_samples[0]
		var state: Dictionary = city.train_draw._detailed.get("%s/%d" % [run.id,int(first_sample.car_index)],{})
		_check(not state.is_empty() and state.stock == "R142","real F5 renderer promotes a native R142")
		if not state.is_empty():
			var detail: Node3D = state.node
			var faces_travel: bool = int(service_row.direction) * (-1 if bool(first_sample.cab_reversed) else 1) > 0
			var span := float(run.corridor.half_truck_span)
			for edge: int in [-1,1]:
				var node_name := "Truck_Front" if (edge < 0) == faces_travel else "Truck_Rear"
				var truck := detail.model.find_child(node_name,true,false) as Node3D
				var route_bogie: Transform3D = near_side.call(run.id,edge*span)
				var separation := truck.global_position-route_bogie.origin
				_check(absf(route_bogie.basis.x.dot(separation))<0.003
					and absf(route_bogie.basis.z.dot(separation))<0.003
					and absf(truck.global_basis.z.dot(route_bogie.basis.z))>0.999,
					"real GLB %s takes its own local rail pose on the Line 2 curve" % node_name)
	city.queue_free()
	await process_frame


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: ",label)
