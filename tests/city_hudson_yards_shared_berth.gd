extends SceneTree

const STATION := "726"

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks+=1
    if ok: return
    failures+=1
    print("FAIL ",label)

func turnback(service: RefCounted, route: String) -> Dictionary:
    for train in service._runs:
        if train.corridor.route!=route: continue
        for i in train.legs.size():
            if train.legs[i].kind==service.Leg.TURNBACK and train.legs[i].station_id==STATION:
                return {"run":train,"start":train.start_times[i]}
    return {}

func approach_at(service: RefCounted, train: RefCounted, at: float) -> float:
    for i in train.legs.size():
        var leg: Dictionary=train.legs[i]
        if leg.kind!=service.Leg.RUNNING or leg.direction==train.corridor.turnout.departure: continue
        var start := float(leg.distance)
        var end := start+int(leg.direction)*float(leg.length)
        if at<minf(start,end) or at>maxf(start,end): continue
        var travelled := absf(at-start)
        var lo := 0.0
        var hi := float(leg.duration)
        for step in 24:
            var half := .5*(lo+hi)
            if service._running_motion(leg,half).x<travelled: lo=half
            else: hi=half
        return float(train.start_times[i])+.5*(lo+hi)
    return INF

func compare_mesh(city: Node3D, train: RefCounted, express: RefCounted) -> void:
    var service = city.traffic
    var mesh: Node3D=city.track_mesh.get_node_or_null("RailCorridors/HudsonYardsApproach")
    expect(is_instance_valid(mesh) and mesh.get_child_count()==2,"both switch branches have real near/far rail head meshes")
    var paths: Array[PackedVector3Array]=service.terminal_mesh_paths(STATION)
    expect(paths.size()==4,"public scissors has two diagonals plus the two existing stock roads")
    if paths.size()!=4: return
    var max_gap := 0.0
    var found := false
    var road: Dictionary=train.corridor.turnout.departure_road
    var express_road: Dictionary=express.corridor.turnout.departure_road
    expect(road.points.size()==express_road.points.size(),"the local and express departure use the same physical route")
    for i in mini(road.points.size(),express_road.points.size()):
        var sample: Vector3=road.points[i]
        var car: Vector3=service._track_point(train.corridor,float(road.metres[i])*int(road.direction),float(road.direction)*2.0)
        var same: Vector3=express_road.points[i]
        max_gap=maxf(max_gap,maxf(car.distance_to(sample),same.distance_to(sample)))
        if i==road.points.size()/2:
            var stock_a: Vector3=service._track_point(train.corridor,float(road.metres[i])*int(road.direction),-1.0)
            var stock_b: Vector3=service._track_point(train.corridor,float(road.metres[i])*int(road.direction),1.0)
            found=sample.distance_to(stock_a)>.75 and sample.distance_to(stock_b)>.75
    expect(max_gap<.06,"render and vehicle use the same fitted diagonal (%.3fm error)" % max_gap)
    expect(found,"the routed train passes between the two stock roads inside the scissors, not across the platform")
    expect(paths[0][0].distance_to(paths[0][-1])>72.0 and paths[1][0].distance_to(paths[1][-1])>72.0,
        "neither actual approach diagonal is approximated by a position jump")

func check_normal_traffic(service: RefCounted) -> void:
    # Keep every seeded local and express train. An absolute seek would bypass the berth signal.
    var scheduled: Array = service._runs.duplicate()
    var fleet := []
    var first_due := {"7":INF,"7X":INF}
    for train in scheduled:
        if train.corridor.turnout.is_empty() or train.corridor.turnout.station_id!=STATION: continue
        fleet.append(train)
        for call_at: Dictionary in service._calls_by_run.get(train.id,[]):
            var leg: Dictionary=train.legs[call_at.index]
            if leg.station_id!=STATION or leg.call_kind!="terminal_arrival" or not call_at.has_rail: continue
            var estimate: Dictionary=service._estimate(call_at)
            var route: String=train.corridor.route
            first_due[route]=minf(first_due[route],float(estimate.departure_eta_seconds))
    var last_first_turn := maxf(first_due["7"],first_due["7X"])
    expect(is_finite(last_first_turn),"both seeded services have a scheduled physical turn at Hudson Yards")
    if not is_finite(last_first_turn): return
    # The express uses one reversible track; its first trip may be late in the cycle.
    # Allow one occupied berth to clear, not a second full service cycle.
    const BERTH_ALLOWANCE := 120.0
    const SAMPLE := .50
    var horizon := maxf(800.0,last_first_turn+BERTH_ALLOWANCE)
    var samples := ceili(horizon/SAMPLE)
    var start := service._clock as float
    service._runs.assign(fleet)
    var simultaneous := 0
    var served := {}
    var occupants := {}
    for tick in samples:
        service.advance(SAMPLE)
        service._refresh_heads()
        var berths := 0
        for head: Dictionary in service._head_rows:
            if not head.rail_visible or not service._has_rail(head) or service._berth_clearance(head)>0.0: continue
            berths+=1
            var train: RefCounted=head.run
            occupants[train.id] = true
            if head.turnaround and head.station_id==STATION and not served.has(train.corridor.route):
                served[train.corridor.route]=service._clock-start
        if berths>1: simultaneous+=1
    expect(simultaneous==0,"seeded mixed 7/7X fleet never stacks in the same berth (%d of %d samples)" % [simultaneous,samples])
    for route: String in first_due:
        expect(float(served.get(route,INF))<=float(first_due[route])+BERTH_ALLOWANCE+SAMPLE,
            "%s reaches the berth within its first planned turn plus one berth allowance" % route)
    print("Mixed fleet: %d trains, %d berth occupants, %d conflicts in %.1fs. First turns due %s; observed %s." %
        [fleet.size(),occupants.size(),simultaneous,samples*SAMPLE,first_due,served])
    service._runs.assign(scheduled)


func run() -> void:
    var city := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    city.select_station(city.by_id[STATION])
    var service = city.traffic
    var local := turnback(service,"7")
    var express := turnback(service,"7X")
    expect(not local.is_empty() and not express.is_empty(),"one local and one express use this terminal")
    if local.is_empty() or express.is_empty():
        quit(failures)
        return
    var leader: RefCounted=local.run
    var follower: RefCounted=express.run
    expect(not leader.corridor.turnout.is_empty() and not follower.corridor.turnout.is_empty(),
        "both route variants use a physical turnout")
    if leader.corridor.turnout.is_empty() or follower.corridor.turnout.is_empty():
        quit(failures)
        return
    compare_mesh(city,leader,follower)
    check_normal_traffic(service)
    expect(service._berth_key(leader)==service._berth_key(follower),"7 and 7X reserve the same train berth")
    var gate: Dictionary=follower.corridor.turnout
    var phase := approach_at(service,follower,float(gate.gate)+int(gate.departure)*33.0)
    expect(is_finite(phase),"the express follower can approach the occupied berth")
    if not is_finite(phase):
        quit(failures)
        return
    service._runs.assign([leader,follower])
    service._clock=2.0*maxf(leader.cycle,follower.cycle)
    service._stale=true
    service._spacing_until=0.0
    service._paced_runs.clear()
    leader.shift=float(local.start)+4.0-service._clock
    follower.shift=phase-service._clock
    leader.delay=0.0
    follower.delay=0.0
    leader.pace=1.0
    follower.pace=1.0
    service.advance(.05)
    expect(follower.pace<.80,"express brakes while local uses the same approach and berth")
    var nearest := INF
    var overlap := 0
    var released := false
    var previous: Array[Transform3D]=[]
    var max_step := 0.0
    var max_turn := 0.0
    for tick in 1390:
        service.advance(.095)
        service._refresh_heads()
        var a: Dictionary=service._spotted.get(leader.id,{})
        var b: Dictionary=service._spotted.get(follower.id,{})
        if a.is_empty() or b.is_empty(): continue
        var tail: float=service._berth_clearance(a)
        var nose: float=service._berth_clearance(b)
        if tail<=0.0:
            nearest=minf(nearest,nose)
            if nose<-.01: overlap+=1
        elif nose<0.0: released=true
        for car in service.CAR_COUNT:
            var pose: Transform3D=service.ride_state(leader.id,car).pose
            if car<previous.size():
                max_step=maxf(max_step,previous[car].origin.distance_to(pose.origin))
                max_turn=maxf(max_turn,rad_to_deg(previous[car].basis.z.angle_to(pose.basis.z)))
                previous[car]=pose
            else: previous.append(pose)
        if released and tail>120.0: break
    expect(overlap==0 and nearest>=2.0,"7 and 7X never occupy the same turnout (%d overlapping ticks, %.3fm ahead of gate)" % [overlap,nearest])
    expect(released,"express enters after the local's last wagon clears, without starvation")
    expect(max_step<1.77 and max_turn<5.0,"no per-car jump through a real switch (%.3fm, %.3f degrees in 95ms)" % [max_step,max_turn])
    print("Hudson Yards shared berth: %d checks, %d failures; max %.3fm / %.3f° at 95ms." % [checks,failures,max_step,max_turn])
    city.queue_free()
    await process_frame
    await process_frame
    quit(failures)
