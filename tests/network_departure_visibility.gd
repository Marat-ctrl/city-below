extends SceneTree

const SCENE := preload("res://scenes/city_preview.tscn")
const Service := preload("res://scripts/manhattan/network_service.gd")
const EXAMPLE := "A:0:0"
const LINE := {"id":"1","color":"#ee352e","paths":[[[0,0],[600,0],[1200,0]]],"turnback_stops":["A"]}
const STOPS := [
    {"id":"A","name":"First","lat":78.0,"lon":0.0,"complex":"a","routes":["1"]},
    {"id":"B","name":"Middle","lat":600.0,"lon":0.0,"complex":"b","routes":["1"]},
    {"id":"C","name":"Crop boundary","lat":1122.0,"lon":0.0,"complex":"c","routes":["1"]},
]

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1


func sample(scene: Node3D, station: String, preferred: Array = []) -> Array:
    var index: int = scene.by_id[station]
    var center: Vector3 = scene.placements[index].origin
    var routes: Array = scene.stops[index].routes
    var service = scene.traffic
    if preferred.is_empty():
        return service.sample_near(center,200.0,4.8,routes)
    return service.callv("sample_near",[center,200.0,4.8,routes,preferred])


func row_for(rows: Array, id: String) -> Dictionary:
    for row: Dictionary in rows:
        if row.id == id: return row
    return {}


func departure_time(service: RefCounted, id: String, station: String, direction: int) -> float:
    var run_item = service._runs_by_id[id]
    for i in run_item.legs.size():
        var leg: Dictionary = run_item.legs[i]
        if leg.kind == Service.Leg.DWELL and leg.station_id == station and int(leg.direction) == direction:
            return float(run_item.start_times[i+1])-float(run_item.shift)+3.0*float(run_item.cycle)
    return INF


func seek(service: RefCounted, time: float) -> void:
    # Each fixture chooses one absolute schedule timestamp independently.
    service._clock = time
    service._stale = true


func run() -> void:
    var scene := SCENE.instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    var service = scene.traffic
    var fulton := departure_time(service,EXAMPLE,"A38",1)
    expect(is_finite(fulton),"Fulton A dwell fixture exists")
    seek(service,fulton-.05)
    var before := row_for(sample(scene,"A38"),EXAMPLE)
    expect(not before.is_empty() and before.dwell,"A train is visible at Fulton before its doors finish closing")
    seek(service,fulton+.35)
    var departed := row_for(sample(scene,"A38"),EXAMPLE)
    expect(not departed.is_empty(),"ordinary A departure stays visible when another simulated run overlaps")
    seek(service,fulton+2.0)
    if not departed.is_empty():
        var after := row_for(sample(scene,"A38",[EXAMPLE]),EXAMPLE)
        expect(not after.is_empty() and after.speed > 1.0 and not after.dwell and not after.boards
            and Vector3(after.position).distance_to(before.position) > 1.0,
            "preferred visible consist pulls away on the same ID with doors closed")
    else:
        expect(false,"preferred visible consist pulls away on the same ID with doors closed")

    var end := departure_time(service,EXAMPLE,"A02",1)
    expect(is_finite(end),"A02 terminal fixture exists")
    seek(service,end-.05)
    var terminal := row_for(sample(scene,"A02"),EXAMPLE)
    expect(not terminal.is_empty() and terminal.exit_only,"terminal arrival is visible for alighting")
    seek(service,end+1.5)
    var closed := row_for(sample(scene,"A02"),EXAMPLE)
    expect(not closed.is_empty() and closed.turnaround and not closed.boards and not closed.dwell
        and Vector3(closed.position).distance_to(terminal.position)<.02,
        "true terminal shows the closed train still on its inbound track")
    seek(service,end+Service.TURN_TIME*.5)
    var middle := row_for(sample(scene,"A02"),EXAMPLE)
    expect(middle.is_empty() and service.ride_state(EXAMPLE).turnaround,
        "logical rail change does not render a train crossing the platform")
    seek(service,end+Service.TURN_TIME-1.0)
    var return_train := row_for(sample(scene,"A02"),EXAMPLE)
    expect(not return_train.is_empty() and return_train.id == EXAMPLE and return_train.direction == -1
        and not return_train.boards and not return_train.dwell,
        "the same train waits on the departure track before doors open")

    var crop = Service.new()
    crop.build([LINE],STOPS,
        func(lat: float,lon: float) -> Vector3: return Vector3(lon,0,lat),
        func(_lat: float,_lon: float,_route: String) -> float: return -6.0)
    var incoming: Dictionary = crop.next_arrivals("C",1,[],1)[0]
    crop.advance(float(incoming.seconds)+.01)
    var last: Dictionary = crop.ride_state(incoming.id)
    expect(last.dwell and last.exit_only and not last.boards and last.next_station_id.is_empty(),
        "at an unsurveyed boundary the final stop is explicitly exit-only, not through-running")
    crop.advance(last.departs_in+.01)
    var offstage: Dictionary = crop.ride_state(incoming.id)
    expect(offstage.phase == "offstage" and not offstage.has_pose and offstage.last_station_id == "C"
        and crop.ride_row(incoming.id).is_empty(),
        "offstage service does not invent tracks or approach poses")
    print("Network departure visibility: %d checks, %d failures." % [checks,failures])
    scene.queue_free()
    await process_frame
    await process_frame
    quit(failures)
