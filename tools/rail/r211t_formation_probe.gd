extends RefCounted

const Gangway := preload("res://scripts/manhattan/r211t_gangway.gd")
const CARS := 5
const CENTRE := 2
const AXLE_SPAN := 2.0828
const PIVOT_SPAN := 13.589
const CAR_PITCH := 18.4404
const DRAFT_Z := 8.70
const DRAFT_Y := .79
const DRAWBAR_SPAN := CAR_PITCH-2.0*DRAFT_Z
const GAUGE_HALF := 1.435*.5
const BODY_HALF_WIDTH := 1.49225
const BODY_HALF_LENGTH := 8.97
const BODY_TOP := 3.6652
const FIT_EPS := .0018
const RAIL_TREAD_ERROR := .025
const MAX_TRUCK_YAW := deg_to_rad(14.0)
const MAX_LINK_YAW := deg_to_rad(16.0)
const MAX_LINK_PITCH := deg_to_rad(7.0)
const MIN_SHELL_GAP := .04


# A single physical rail callback; never query outside the confirmed track.
# The same centre station and road produce the same physical IDs in each direction.
static func solve(road: Callable, at: float, limits: Vector2, validate := true) -> Dictionary:
	var sample := func(s: float) -> Vector3:
		if s < limits.x or s > limits.y: return Vector3.INF
		return road.call(s)
	var body := {}
	var centre := car(sample,at)
	if centre.is_empty(): return rejected("centre_support",CENTRE)
	body[CENTRE] = centre
	for step: int in [-1,1]:
		var known: Dictionary = centre
		for i: int in range(1,3):
			var index := CENTRE+step*i
			var other := next_car(sample,known,step)
			if other.is_empty(): return rejected("drawbar_stationing",index)
			body[index] = other
			known = other
	var frames: Array[Transform3D] = []
	var pin_error := 0.0
	var wheel_error := 0.0
	for i: int in CARS:
		var frame: Transform3D = body[i].frame
		frames.append(frame)
		for end: int in [-1,1]:
			var truck: Dictionary = body[i].low if end < 0 else body[i].high
			var axis: Transform3D = truck.frame
			pin_error = maxf(pin_error,(frame*Vector3(0,0,-end*PIVOT_SPAN*.5)).distance_to(axis.origin))
			if not validate: continue
			wheel_error = maxf(wheel_error,tread_residual(sample,truck))
			if absf(plan_yaw(frame.basis.z,axis.basis.z)) > MAX_TRUCK_YAW:
				return rejected("truck_articulation",i)
		if wheel_error > RAIL_TREAD_ERROR:
			return rejected("axle_tread_discontinuity",i,wheel_error)
	var joins := []
	var shell_gap := INF
	var draw_error := 0.0
	for i: int in range(CARS-1):
		var join := attachment(frames[i],frames[i+1])
		draw_error = maxf(draw_error,absf(float(join.length)-DRAWBAR_SPAN))
		shell_gap = minf(shell_gap,float(join.shell_gap))
		if validate:
			if not join.fits:
				return rejected("draft_gear_or_shell_envelope",i,float(join.shell_gap))
			if Gangway.fit(frames,i).is_empty():
				return rejected("gangway_envelope",i)
		joins.append(join)
	return {"ok":true,"cars":body,"poses":frames,"joints":joins,"min_shell_gap":shell_gap,
		"max_tread_error":wheel_error,"max_pin_error":pin_error,"max_drawbar_error":draw_error}


static func rejected(reason: String, index: int, value := 0.0) -> Dictionary:
	return {"ok":false,"reason":reason,"index":index,"value":value}


static func root_between(evaluate: Callable, guess: float, lo: float, hi: float) -> Dictionary:
	var mid: Dictionary = evaluate.call(guess)
	if absf(float(mid.get("error",INF)))<FIT_EPS: return mid
	var first: Dictionary = evaluate.call(lo)
	var last: Dictionary = evaluate.call(hi)
	var a := float(first.get("error",INF))
	var b := float(last.get("error",INF))
	# Out-of-range ends mean insufficient verified rail for a safe bracket.
	if not is_finite(a) or not is_finite(b) or a>0.0 or b<0.0: return {}
	for _i: int in 15:
		var s := lerpf(lo,hi,clampf(-a/(b-a),.12,.88))
		mid = evaluate.call(s)
		var residual := float(mid.get("error",INF))
		if absf(residual)<FIT_EPS: return mid
		if not is_finite(residual): return {}
		if residual<0.0:
			lo = s
			a = residual
		else:
			hi = s
			b = residual
	return {}


static func basis_between(a: Vector3,b: Vector3) -> Basis:
	var along := (b-a).normalized()
	var right := along.cross(Vector3.UP).normalized()
	return Basis(right,right.cross(along),-along)


static func truck(rail: Callable, at: float) -> Dictionary:
	var measure := func(d: float) -> Dictionary:
		var at_low := at-d
		var at_high := at+d
		var low: Vector3 = rail.call(at_low)
		var high: Vector3 = rail.call(at_high)
		if not low.is_finite() or not high.is_finite(): return {}
		var chord := low.distance_to(high)
		if chord<.02: return {}
		var frame := basis_between(low,high)
		if frame.determinant()<.98: return {}
		return {"frame":Transform3D(frame,(low+high)*.5),"error":chord-AXLE_SPAN,
			"stations":Vector2(at_low,at_high),"low":low,"high":high}
	return root_between(measure,AXLE_SPAN*.5,AXLE_SPAN*.36,AXLE_SPAN*.75)


static func car(rail: Callable, at: float) -> Dictionary:
	var measure := func(d: float) -> Dictionary:
		var low := truck(rail,at-d)
		var high := truck(rail,at+d)
		if low.is_empty() or high.is_empty(): return {}
		var a: Vector3 = low.frame.origin
		var b: Vector3 = high.frame.origin
		var chord := a.distance_to(b)
		var frame := basis_between(a,b)
		if frame.determinant()<.98: return {}
		return {"s":at,"frame":Transform3D(frame,(a+b)*.5),
			"low":low,"high":high,"error":chord-PIVOT_SPAN}
	return root_between(measure,PIVOT_SPAN*.5,PIVOT_SPAN*.40,PIVOT_SPAN*.63)


static func next_car(rail: Callable, known: Dictionary, physical_step: int) -> Dictionary:
	var measure := func(pitch: float) -> Dictionary:
		var candidate := car(rail,float(known.s)-physical_step*pitch)
		if candidate.is_empty(): return {}
		var left: Transform3D = known.frame if physical_step>0 else candidate.frame
		var right: Transform3D = candidate.frame if physical_step>0 else known.frame
		var a := left*Vector3(0,DRAFT_Y,DRAFT_Z)
		var b := right*Vector3(0,DRAFT_Y,-DRAFT_Z)
		var along := (left.basis.z+right.basis.z).normalized()
		var separation := signf((b-a).dot(along))*a.distance_to(b)
		candidate["error"] = separation-DRAWBAR_SPAN
		return candidate
	return root_between(measure,CAR_PITCH,CAR_PITCH-1.10,CAR_PITCH+1.10)


static func support(frame: Transform3D,axis: Vector3) -> float:
	return absf(frame.basis.x.dot(axis))*BODY_HALF_WIDTH 		+absf(frame.basis.z.dot(axis))*BODY_HALF_LENGTH 		+absf(frame.basis.y.dot(axis))*(BODY_TOP*.5)


static func attachment(left: Transform3D,right: Transform3D) -> Dictionary:
	var a := left*Vector3(0,DRAFT_Y,DRAFT_Z)
	var b := right*Vector3(0,DRAFT_Y,-DRAFT_Z)
	var span := b-a
	var along := (left.basis.z+right.basis.z).normalized()
	var shell_a := left.origin+left.basis.y*BODY_TOP*.5
	var shell_b := right.origin+right.basis.y*BODY_TOP*.5
	# Support planes bound the complete adjacent shells, not just the centre seam.
	var shell_gap := (shell_b-shell_a).dot(along)-support(left,along)-support(right,along)
	var swivel_yaw := 0.0
	var swivel_pitch := 0.0
	for frame: Transform3D in [left,right]:
		var local := frame.basis.transposed()*span
		swivel_yaw=maxf(swivel_yaw,absf(atan2(local.x,local.z)))
		swivel_pitch=maxf(swivel_pitch,absf(atan2(local.y,Vector2(local.x,local.z).length())))
	var fixed_mouth := right*Vector3(0,DRAFT_Y,-CAR_PITCH*.5)-left*Vector3(0,DRAFT_Y,CAR_PITCH*.5)
	var fits := absf(span.length()-DRAWBAR_SPAN)<FIT_EPS*1.1 and shell_gap>=MIN_SHELL_GAP 		and swivel_yaw<=MAX_LINK_YAW and swivel_pitch<=MAX_LINK_PITCH and span.dot(along)>0.0
	return {"a":a,"b":b,"pin":a.lerp(b,.5),"shell_gap":shell_gap,"length":span.length(),
		"rigid_head_error":fixed_mouth.length(),"swivel_yaw":swivel_yaw,"swivel_pitch":swivel_pitch,"fits":fits}


static func tread_residual(rail: Callable, assembly: Dictionary) -> float:
	var frame: Transform3D = assembly.frame
	var at: Vector2 = assembly.stations
	var error := 0.0
	for end: int in [-1,1]:
		var s := at.x if end<0 else at.y
		var before: Vector3 = rail.call(s-.35)
		var after: Vector3 = rail.call(s+.35)
		if not before.is_finite() or not after.is_finite(): return INF
		var local_right := (after-before).cross(Vector3.UP).normalized()
		if local_right.is_zero_approx(): return INF
		var on: Vector3 = assembly.low if end<0 else assembly.high
		for side: int in [-1,1]:
			var predicted := frame*Vector3(side*GAUGE_HALF,0,-end*AXLE_SPAN*.5)
			error = maxf(error,predicted.distance_to(on+side*GAUGE_HALF*local_right))
	return error


static func plan_yaw(a: Vector3,b: Vector3) -> float:
	return Vector2(a.x,a.z).angle_to(Vector2(b.x,b.z))
