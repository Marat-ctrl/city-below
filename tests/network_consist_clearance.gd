extends SceneTree

const Service := preload("res://scripts/manhattan/network_service.gd")
const PATH := [[[0,0],[1500,0],[3000,0]]]
const STOPS := [
    {"id":"A","lat":80.0,"lon":0.0,"routes":["A","C"]},
    {"id":"C","lat":2910.0,"lon":0.0,"routes":["A","C"]},
]

var checks := 0
var failures := 0


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1


func train(id: String, origin: Vector3, yaw: float) -> Dictionary:
    var basis := Basis(Vector3.UP,yaw)
    var samples := []
    for i in Service.CAR_COUNT:
        var at := origin + basis.z * (i*Service.CAR_PITCH-Service.HALF_BODY_CENTRES)
        samples.append({"position":at,"basis":basis})
    return {"id":id,"consist_center":origin,"car_samples":samples}


func _initialize() -> void:
    var service := Service.new()
    var first := train("A",Vector3.ZERO,0)
    var second := train("B",Vector3(62,0,70),PI/2)
    var third := train("C",Vector3(3.81,0,0),PI)
    var raised := train("D",Vector3(62,5,70),PI/2)
    expect(service._consists_touch(first,second),"crossing at the rear corner of a long train")
    expect(not service._consists_touch(first,third),"adjacent tracks remain visible")
    expect(not service._consists_touch(first,raised),"grade-separated crossing")
    var visible: Array[Dictionary] = [second,third,raised]
    service.include_passenger_train(visible,first)
    expect(visible==[third,raised,first],"keep the occupied train and all clear neighbours")
    var lines := [
        {"id":"A","paths":PATH,"turnback_stops":["A","C"]},
        {"id":"C","paths":PATH,"turnback_stops":["A","C"]},
    ]
    service.build(lines,STOPS,
        func(lat: float,lon: float) -> Vector3: return Vector3(lon,0,lat),
        func(_lat: float,_lon: float,_route: String) -> float: return 0.0)
    var lead = service._runs_by_id["A:0:0"]
    var waiting = service._runs_by_id["C:0:0"]
    lead.shift = 1.0
    waiting.shift = waiting.cycle-Service.TERMINAL_CLOSED_HOLD-.12
    service.enable_spacing(false)
    service.advance(3.0)
    expect(not service.ride_state(waiting.id).visible and waiting.delay>2.9,
        "reversing train waits for an occupied departure berth")
    service.advance(39.0)
    expect(service.ride_state(waiting.id).visible and service.ride_state(waiting.id).speed>0.0,
        "waiting train emerges and starts only after the leader clears")
    print("Network consist clearance: %d checks, %d failures." % [checks,failures])
    quit(failures)
