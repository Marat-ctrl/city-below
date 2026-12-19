extends SceneTree

const STATION := "726"
const NEIGHBOR := "725"

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks+=1
    if ok: return
    failures+=1
    print("FAIL ",label)

func turnaround(service: RefCounted, route: String) -> Dictionary:
    for train in service._runs:
        if train.corridor.route!=route: continue
        for i in train.legs.size():
            if train.legs[i].kind==service.Leg.TURNBACK and train.legs[i].station_id==STATION:
                return {"run":train,"leg":i}
    return {}

func row_at(city: Node3D, train: RefCounted, phase: float) -> Dictionary:
    var service = city.traffic
    service._clock=phase-train.shift+train.delay+2.0*train.cycle
    service._stale=true
    var deck: Vector3=city.placements[city.by_id[STATION]].origin
    for row in service.sample_near(deck,185.0,4.8,[train.corridor.route],[train.id]):
        if row.id==train.id: return row
    return {}

func check_route(city: Node3D, route: String) -> void:
    var service = city.traffic
    var stop := turnaround(service,route)
    expect(not stop.is_empty(),route+" true Hudson Yards turnaround exists")
    if stop.is_empty(): return
    var train: RefCounted=stop.run
    var in_phase: float=train.start_times[int(stop.leg)]
    var out_phase: float=train.start_times[int(stop.leg)+1]
    var arrival := row_at(city,train,in_phase-.04)
    expect(not arrival.is_empty() and arrival.exit_only,route+" arrives and permits alighting")
    var parked: Array[Vector3]=[]
    for car in service.CAR_COUNT:
        parked.append(service.ride_state(train.id,car).pose.origin)
    for elapsed in [.05,2.50,3.75,5.50,7.75,9.0,10.75]:
        var row := row_at(city,train,in_phase+elapsed)
        expect(not row.is_empty() and row.turnaround and not row.dwell and not row.boards,
            "%s stays visible with closed doors at %.2fs" % [route,elapsed])
        var drift := 0.0
        for car in service.CAR_COUNT:
            var pose: Transform3D=service.ride_state(train.id,car).pose
            drift=maxf(drift,parked[car].distance_to(pose.origin))
        expect(drift<.04,"%s keeps each wagon on the same road at %.2fs (%.3fm drift)" % [route,elapsed,drift])
    var depart := row_at(city,train,out_phase+.05)
    expect(not depart.is_empty() and depart.dwell and depart.boards,route+" takes passengers for Times Square")
    var state: Dictionary=service.ride_state(train.id,0)
    expect(state.next_station_id==NEIGHBOR,route+" calls at Times Square next")
    var peak_berth := 0.0
    for car in service.CAR_COUNT:
        peak_berth=maxf(peak_berth,parked[car].distance_to(service.ride_state(train.id,car).pose.origin))
    expect(peak_berth<.04,"%s departs from its arrival berth (%.3fm drift)" % [route,peak_berth])
    var departure_call: Dictionary = {}
    var departure_leg := (int(stop.leg)+1)%int(train.legs.size())
    for candidate: Dictionary in service._calls_by_station[STATION]:
        if candidate.run==train and candidate.index==departure_leg:
            departure_call=candidate
            break
    var calls: Array=service._calls_by_station[STATION]
    service._calls_by_station[STATION]=[departure_call] if not departure_call.is_empty() else []
    var row: Dictionary=service.next_boardable_arrival(STATION,func(poses: Array[Transform3D]) -> bool:
        return poses[4].origin.distance_to(parked[4])<.04)
    service._calls_by_station[STATION]=calls
    expect(not row.is_empty() and row.id==train.id,route+" wait preview predicts the actual terminal departure berth")

func run() -> void:
    var city := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    city.select_station(city.by_id[STATION])
    for route: String in ["7","7X"]: check_route(city,route)
    print("Hudson Yards public turnback: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    await process_frame
    quit(failures)
