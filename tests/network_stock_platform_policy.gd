extends SceneTree

const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")


func _initialize() -> void:
	quit(_check_fixtures())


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
		["nominal dock",dry,true,[]],
		["one wide gap with alternative working doors",gap,true,["warnings"]],
		["body and sills intersect",solid,false,["solid","passenger_paths"]],
		["usable platform but no passenger crossing",stranded,false,["passenger_paths"]],
		["missing platform",{},false,["passenger_paths"]],
	]
	for each: Array in cases:
		var tags := Passenger.platform_service_issues(consist,each[1],"R142")
		var ready := Passenger.platform_service_allowed(tags)
		var actual: Array = tags.keys()
		actual.sort()
		var expected: Array = each[3]
		expected.sort()
		if ready != each[2] or actual != expected:
			failed += 1
			printerr("Incorrect service readiness for ",each[0],": ",ready)
	print("Platform service policy: %d/%d" % [cases.size()-failed,cases.size()])
	return failed
