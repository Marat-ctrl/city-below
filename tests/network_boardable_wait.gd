extends SceneTree

const Service := preload("res://scripts/manhattan/network_service.gd")
const LINE := {"id":"1","color":"#ee352e","paths":[[[0,0],[600,0],[1200,0]]],"turnback_stops":["A","C"]}
const STOPS := [
    {"id":"A","name":"First","lat":78.0,"lon":0.0,"complex":"a","routes":["1"]},
    {"id":"B","name":"Middle","lat":600.0,"lon":0.0,"complex":"b","routes":["1"]},
    {"id":"C","name":"Last","lat":1122.0,"lon":0.0,"complex":"c","routes":["1"]},
]
const EPSILON := .00001

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1


func project(lat: float, lon: float) -> Vector3:
    return Vector3(lon,0,lat)


func elevation(lat: float, _lon: float, _route: String) -> float:
    return lat*.014-6.0


func run() -> void:
    var service = Service.new()
    service.build([LINE],STOPS,project,elevation)
    expect(service.has_method("next_boardable_arrival") and service.has_method("skip_to_boardable_arrival"),
        "countdown and bounded wait API")
    if failures > 0:
        quit(failures)
        return
    var unchanged: float = service._clock
    expect(service.next_boardable_arrival("").is_empty() and service.skip_to_boardable_arrival("missing").is_empty()
        and service._clock == unchanged,"no train or unknown station does not advance the clock")

    var predicate_seen: Array[Transform3D] = []
    var doorstep := func(cars: Array[Transform3D]) -> bool:
        predicate_seen.assign(cars)
        return cars.size() == Service.CAR_COUNT
    var first := {}
    for step in 850:
        first = service.next_boardable_arrival("B",doorstep)
        if float(first.get("seconds",0.0)) > 43.0: break
        service.advance(.5)
    expect(float(first.get("seconds",0.0)) > 43.0 and first.boards and first.station_id == "B",
        "nearest upcoming public call can be demonstrated before its dwell")
    expect(predicate_seen.size() == Service.CAR_COUNT and predicate_seen[0].origin.is_finite()
        and predicate_seen[0].origin.distance_to(predicate_seen[1].origin) > 15.0,
        "future boarding test receives exact, distinct train car poses")
    var early_track := signf(predicate_seen[0].origin.x)
    var other_track := func(cars: Array[Transform3D]) -> bool:
        return signf(cars[0].origin.x) == -early_track
    var later: Dictionary = service.next_boardable_arrival("B",other_track)
    expect(later.direction == -int(first.direction) and later.seconds > first.seconds,
        "the first physically accepted call wins when an earlier train has no allowed door")
    var never := func(_cars: Array[Transform3D]) -> bool: return false
    unchanged = service._clock
    expect(service.skip_to_boardable_arrival("B",never).is_empty() and service._clock == unchanged,
        "geometrically rejected stops do not advance the clock")
    var jumped: Dictionary = service.skip_to_boardable_arrival("B",doorstep)
    expect(absf(float(jumped.seconds)-30.0)<EPSILON and jumped.id == first.id and jumped.direction == first.direction
        and absf(float(jumped.advanced_seconds)-float(first.seconds)+30.0)<EPSILON,
        "wait stops 30 seconds before the same deterministic arrival")
    expect(absf(service._clock-unchanged-float(jumped.advanced_seconds))<EPSILON,
        "reported advance equals the monotonically increasing master clock")
    unchanged = service._clock
    expect(service.skip_to_boardable_arrival("B").advanced_seconds == 0.0 and service._clock == unchanged,
        "an exact 30-second estimate is stable on repeat waits")
    service.advance(8.0)
    unchanged = service._clock
    var soon: Dictionary = service.skip_to_boardable_arrival("B")
    expect(soon.advanced_seconds == 0.0 and absf(float(soon.seconds)-22.0)<EPSILON and service._clock == unchanged,
        "an imminent train keeps its ordinary countdown")
    service.advance(float(soon.seconds)+.01)
    unchanged = service._clock
    var dwelling: Dictionary = service.skip_to_boardable_arrival("B")
    expect(dwelling.advanced_seconds == 0.0 and dwelling.at_station and dwelling.seconds == 0.0
        and dwelling.id == first.id and service._clock == unchanged,
        "a boarding train already at the station stays put")
    var exact_pose: Transform3D = service.ride_state(dwelling.id,0).pose
    service.next_boardable_arrival("B",doorstep)
    expect(exact_pose.is_equal_approx(predicate_seen[0]),"countdown doorway pose agrees with live car during dwell")

    var terminal = Service.new()
    terminal.build([LINE],STOPS,project,elevation)
    var inbound: Dictionary = terminal.next_arrivals("C",1,[],1)[0]
    terminal.advance(inbound.seconds+.002)
    var nearest: Dictionary = terminal.next_arrivals("C",2)[0]
    expect(nearest.at_station and not nearest.boards and nearest.call_kind == "terminal_arrival",
        "terminating inbound car is an actual alight-only call")
    var terminal_wait: Dictionary = terminal.skip_to_boardable_arrival("C")
    expect(terminal_wait.boards and terminal_wait.call_kind == "terminal_departure" and terminal_wait.direction == -1
        and absf(float(terminal_wait.seconds)-30.0)<EPSILON and terminal_wait.advanced_seconds>4.0,
        "wait ignores the alight-only train and selects the public return departure")

    var guarded = Service.new()
    guarded.build([LINE],STOPS,project,elevation,Callable(),Callable(),Callable(),
        func(a: Vector3,_b: Vector3,_family: String) -> bool: return a.z<1000.0)
    expect(not guarded.next_boardable_arrival("B").is_empty() and guarded.skip_to_boardable_arrival("C").is_empty()
        and guarded._clock==0.0,"missing rail envelope cannot produce a boarding countdown")

    var overview := LINE.duplicate()
    overview.overview_only = true
    var viewed = Service.new()
    viewed.build([overview],STOPS,project,elevation)
    expect(not viewed.next_arrivals("B",3,[],0,true).is_empty() and viewed.skip_to_boardable_arrival("B").is_empty()
        and viewed._clock==0.0,"2D-only service never appears in the wait action")
    print("Network boardable wait: %d checks, %d failures." % [checks,failures])
    quit(failures)
