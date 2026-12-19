extends SceneTree

const Solver := preload("res://tools/rail/r211t_formation_probe.gd")
const Gangway := preload("res://scripts/manhattan/r211t_gangway.gd")
const LIMITS := Vector2(-450.0,450.0)

var failures := 0
var checks := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	print("FAIL ",label)


func circle(radius: float, grade := 0.0, twist := 0.0) -> Callable:
	return func(s: float) -> Vector3:
		if radius==0.0: return Vector3(0,grade*s,s)
		var heading := s/absf(radius)
		return Vector3(radius*(1.0-cos(heading)),grade*s+twist*sin(s/42.0),absf(radius)*sin(heading))


func nominal(road: Callable, at: float) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	for i: int in Solver.CARS:
		var s := at+(Solver.CENTRE-i)*Solver.CAR_PITCH
		var lo: Vector3 = road.call(s-Solver.PIVOT_SPAN*.5)
		var hi: Vector3 = road.call(s+Solver.PIVOT_SPAN*.5)
		result.append(Transform3D(Solver.basis_between(lo,hi),(lo+hi)*.5))
	return result


func max_nominal_drawbar_error(road: Callable, at: float) -> float:
	var original := nominal(road,at)
	var error := 0.0
	for i: int in range(Solver.CARS-1):
		var length := float(Solver.attachment(original[i],original[i+1]).length)
		error=maxf(error,absf(length-Solver.DRAWBAR_SPAN))
	return error


func classification() -> void:
	var road := circle(0.0)
	var exact := Solver.solve(road,5.0,LIMITS)
	expect(exact.ok,"straight fit")
	if not exact.ok: return
	expect(float(exact.max_drawbar_error)<.00001 and float(exact.max_pin_error)<.00001
		and float(exact.max_tread_error)<.00001,"straight preserves exported dimensions")
	expect(exact.poses.size()==5 and exact.joints.size()==4,"existing five-car capacity and four seams")
	for join: Dictionary in exact.joints:
		var low: Vector3 = join.a
		var high: Vector3 = join.b
		var pin: Vector3 = join.pin
		expect(absf(pin.distance_to(low)-.5202)<.00001
			and absf(pin.distance_to(high)-.5202)<.00001,"drawbar halves meet at fixed .5202m length")
	var front_first := 5.0+2.0*Solver.CAR_PITCH
	var front_other := 5.0-2.0*Solver.CAR_PITCH
	var inbound := Solver.solve(road,front_first-2.0*Solver.CAR_PITCH,LIMITS)
	var outbound := Solver.solve(road,front_other+2.0*Solver.CAR_PITCH,LIMITS)
	expect(inbound.ok and outbound.ok and inbound.poses==outbound.poses,"direction changes travel order, not physical poses or riders")
	var stopped := Solver.solve(road,27.0,Vector2(0,65))
	expect(not stopped.ok and not stopped.has("poses"),"rail crop is not extrapolated")
	var kink := func(s: float) -> Vector3:
		return Vector3(maxf(0.0,s)*.53,minf(0.0,s)*.12,s)
	var broken := Solver.solve(kink,0.0,LIMITS)
	expect(not broken.ok and not broken.has("poses"),"vertical/lateral kink fails closed")
	var same := func(s: float) -> Vector3: return Vector3.ZERO
	expect(not Solver.solve(same,0.0,LIMITS).ok,"collapsed road fails closed")
	var loop := circle(45.0)
	expect(not Solver.solve(loop,0.0,LIMITS).ok,"too-tight continuously curved road fails closed")
	print("Rejected fixtures: ",stopped.reason,", ",broken.reason)


func curves() -> void:
	var accepted := []
	for radius: float in [60.0,65.0,70.0,74.0,76.0,78.0,80.0,85.0,95.0,110.0,132.0,190.0,300.0]:
		var road := circle(radius)
		var fit := Solver.solve(road,5.0,LIMITS)
		if fit.ok:
			accepted.append(radius)
		else:
			print("radius %.0fm: %s" % [radius,fit.reason])
	print("Accepted level circles: ",accepted)
	expect(80.0 in accepted and 78.0 not in accepted,"circle threshold tracks 13.5-degree deck joint yaw")
	var low := 78.0
	var high := 80.0
	for index: int in 10:
		var mid := (low+high)*.5
		if Solver.solve(circle(mid),5.0,LIMITS).ok: high=mid
		else: low=mid
	print("Level constant-radius fixture threshold %.3f–%.3f m." % [low,high])
	var transition := func(s: float) -> Vector3:
		return Vector3(7.5*sin(s/42.0),.026*s+.28*sin(s/40.0),s)
	var max_step_s := 0.0
	var previous_s := Vector3.INF
	for index: int in 161:
		var fit := Solver.solve(transition,-20.0+.25*index,LIMITS)
		if not fit.ok:
			expect(false,"S-curve and grade transition rejected: "+String(fit.reason))
			break
		var point: Vector3 = fit.poses[2].origin
		if previous_s.is_finite(): max_step_s=maxf(max_step_s,point.distance_to(previous_s))
		previous_s=point
	expect(max_step_s > .25 and max_step_s<.26,"smooth S-curve and varying grade advance continuously")
	for hand: float in [-1,1]:
		var road := circle(hand*98.0,.030,.26)
		var worst_mount := 0.0
		var worst_tread := 0.0
		var old_drawbar := 0.0
		var new_drawbar := 0.0
		var rigid_mouth := 0.0
		var body_step := 0.0
		var min_shell := INF
		var prev := []
		for step: int in range(120):
			var anchor := -15.0+step*.25
			var fit := Solver.solve(road,anchor,LIMITS)
			if not fit.ok:
				expect(false,"rising arc %.0f at %.3f %s" % [hand,anchor,fit.reason])
				break
			worst_mount=maxf(worst_mount,fit.max_pin_error)
			worst_tread=maxf(worst_tread,fit.max_tread_error)
			old_drawbar=maxf(old_drawbar,max_nominal_drawbar_error(road,anchor))
			new_drawbar=maxf(new_drawbar,fit.max_drawbar_error)
			min_shell=minf(min_shell,fit.min_shell_gap)
			for join: Dictionary in fit.joints:
				rigid_mouth=maxf(rigid_mouth,join.rigid_head_error)
			if not prev.is_empty():
				for i: int in Solver.CARS:
					body_step=maxf(body_step,prev[i].origin.distance_to(fit.poses[i].origin))
			prev = fit.poses
		expect(new_drawbar<.002 and worst_mount<.002 and worst_tread<.019 and body_step<.27
			and old_drawbar>.004 and min_shell>.09,"graded %.0f: fixed links and no body jump" % hand)
		print("R98 grade %.0f: pin %.4f, tread %.4f, old/new drawbar %.4f/%.4f, rigid noses %.4f, step %.4f, shell %.4f m" % [
			hand,worst_mount,worst_tread,old_drawbar,new_drawbar,rigid_mouth,body_step,min_shell])


func walking() -> void:
	var road := circle(132.0,.024,.25)
	var rider := Gangway.new()
	rider.place(0,Vector2(.06,Gangway.TREAD_Z-.40))
	var centre := 0.0
	var max_step := 0.0
	var seams := {}
	for direction: float in [1.0,-1.0]:
		for tick: int in 760:
			centre += .06*direction
			var fit := Solver.solve(road,centre,LIMITS)
			if not fit.ok:
				expect(false,"movement fixture fit: "+String(fit.get("reason","")))
				break
			var poses: Array[Transform3D] = fit.poses
			var carried := rider.world_feet(poses)
			if not rider.advance(poses,Vector2(0,.14*direction)):
				expect(false,"moving rider lost the certified deck")
				break
			var now := rider.world_feet(poses)
			max_step=maxf(max_step,now.distance_to(carried))
			if rider.joint_index>=0: seams[rider.joint_index]=true
			if rider.car_index==(4 if direction>0 else 0) and not rider.is_crossing(): break
	expect(rider.car_index==0 and seams.size()==4 and max_step<.146,"same rider crosses all four moving seams and returns")
	print("Walk: ",seams.size()," seams, worst relative tick ",max_step," m after moving direction reversal.")


func run() -> void:
	classification()
	curves()
	walking()
	print("Linked R211T formation: ",checks-failures,"/",checks)
	quit(failures)
