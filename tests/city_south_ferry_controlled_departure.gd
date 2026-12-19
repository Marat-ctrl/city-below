extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks+=1
    if ok: return
    failures+=1
    print("FAIL ",label)

func approaching_phase(service: RefCounted, train: RefCounted, point: float) -> float:
    for i in train.legs.size():
        var leg: Dictionary = train.legs[i]
        if leg.kind!=service.Leg.RUNNING or leg.direction==train.corridor.turnout.departure: continue
        var start := float(leg.distance)
        var finish := start+int(leg.direction)*float(leg.length)
        if point<minf(start,finish) or point>maxf(start,finish): continue
        var travelled := absf(point-start)
        var lo := 0.0
        var hi := float(leg.duration)
        for step in 24:
            var half := .5*(lo+hi)
            if service._running_motion(leg,half).x<travelled: lo=half
            else: hi=half
        return float(train.start_times[i])+.5*(lo+hi)
    return INF

func run() -> void:
    var city := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var service = city.traffic
    var leader: RefCounted
    var follower: RefCounted
    var starts := INF
    for train in service._runs:
        if train.corridor.turnout.is_empty(): continue
        if leader!=null and train.corridor==leader.corridor:
            follower=train
            break
        if leader!=null: continue
        for i in train.legs.size():
            var leg: Dictionary = train.legs[i]
            if leg.kind==service.Leg.TURNBACK and leg.station_id=="142":
                leader=train
                starts=float(train.start_times[i])
                break
    expect(leader!=null and follower!=null,"two scheduled consists use the authored South Ferry turnout")
    if leader==null or follower==null:
        quit(failures)
        return
    var gate: Dictionary = leader.corridor.turnout
    var target := float(gate.gate)+float(gate.departure)*33.0
    var inbound := approaching_phase(service,follower,target)
    expect(is_finite(inbound),"incoming consist can be placed before the protected berth")
    if not is_finite(inbound):
        quit(failures)
        return
    service._runs.assign([leader,follower])
    service._clock=2.0*float(leader.cycle)
    service._stale=true
    service._spacing_until=0.0
    service._paced_runs.clear()
    leader.shift=starts+4.0-service._clock
    follower.shift=inbound-service._clock
    leader.delay=0.0
    follower.delay=0.0
    leader.pace=1.0
    follower.pace=1.0
    service.advance(.05)
    expect(follower.pace<.80,"another inbound train slows before the same berth instead of meeting the first train head-on")
    var minimum := INF
    var overlap := 0
    var released := false
    var predicted := {}
    var max_step := 0.0
    var max_turn := 0.0
    for tick in 1390:
        service.advance(.095)
        service._refresh_heads()
        var a: Dictionary = service._spotted.get(leader.id,{})
        var b: Dictionary = service._spotted.get(follower.id,{})
        if a.is_empty() or b.is_empty(): continue
        var tail := service._berth_clearance(a) as float
        var nose := service._berth_clearance(b) as float
        if tail<=0.0:
            minimum=minf(minimum,nose)
            if nose<-.01: overlap+=1
        elif nose<0.0: released=true
        for i in service.CAR_COUNT:
            var current: Dictionary = service.ride_state(leader.id,i)
            var pose: Transform3D = current.pose
            if predicted.has(i):
                var previous: Transform3D = predicted[i]
                max_step=maxf(max_step,previous.origin.distance_to(pose.origin))
                max_turn=maxf(max_turn,rad_to_deg(previous.basis.z.angle_to(pose.basis.z)))
            predicted[i]=pose
        if released and tail>120.0: break
    expect(overlap==0,"opposite trains never both enter the protected zone (overlap ticks %d)" % overlap)
    expect(released,"the second train proceeds after the outgoing rear clears (no deadlock)")
    expect(minimum>=2.0,"the waiting train remains before the physical contested rails (%.3fm)" % minimum)
    expect(max_step<=1.77,"every same-ID wagon remains speed-continuous: peak %.3fm/95ms" % max_step)
    expect(max_turn<=6.5,"every same-ID wagon remains heading-continuous: peak %.3f°/95ms" % max_turn)
    print("South Ferry reserved departure: %d checks, %d failures; max %.3fm / %.3f° at 95ms." %
        [checks,failures,max_step,max_turn])
    city.queue_free()
    await process_frame
    await process_frame
    quit(failures)
