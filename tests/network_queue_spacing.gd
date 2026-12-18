extends SceneTree

const Service := preload("res://scripts/manhattan/network_service.gd")
const PATH := [[[0,0],[1500,0],[3000,0]]]
const STOPS := [
    {"id":"A","name":"First","lat":80.0,"lon":0.0,"routes":["A","C"]},
    {"id":"B","name":"Middle","lat":900.0,"lon":0.0,"routes":["A","C"]},
    {"id":"C","name":"Last","lat":2910.0,"lon":0.0,"routes":["A","C"]},
]

var checks := 0
var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1


func build() -> RefCounted:
    var service := Service.new()
    var lines := [
        {"id":"A","paths":PATH,"turnback_stops":["A","C"]},
        {"id":"C","paths":PATH,"turnback_stops":["A","C"]},
    ]
    service.build(lines,STOPS,
        func(lat: float,lon: float) -> Vector3: return Vector3(lon,0,lat),
        func(_lat: float,_lon: float,_route: String) -> float: return 0.0)
    return service


func first_call(service: RefCounted, id: String, kind: int, station: String = "") -> float:
    var run_item = service._runs_by_id[id]
    for i in run_item.legs.size():
        var leg: Dictionary = run_item.legs[i]
        if leg.kind != kind or int(leg.direction) != 1: continue
        if station.is_empty() or leg.station_id == station:
            return float(run_item.start_times[i])
    return NAN


func tick_seconds(service: RefCounted, leader: String, follower: String, seconds: float) -> Dictionary:
    var before: Dictionary = service.ride_state(follower)
    var min_clearance := INF
    var slowed := false
    var worst_step := 0.0
    var travelled := 0.0
    for i in roundi(seconds*30):
        service.advance(1.0/30)
        var sample: Dictionary = service.ride_state(follower)
        var lead: Dictionary = service.ride_state(leader)
        if sample.phase == "running" and lead.get("has_pose",false) and sample.direction == lead.direction:
            min_clearance = minf(min_clearance,Vector3(lead.pose.origin-sample.pose.origin).length()-Service.CAR_PITCH*Service.CAR_COUNT)
        slowed = slowed or bool(sample.get("signal_hold",false))
        var drift: float = sample.pose.origin.distance_to(before.pose.origin)
        worst_step = maxf(worst_step,drift)
        travelled += drift
        before = sample
    return {"minimum":min_clearance,"slowed":slowed,"step":worst_step,"distance":travelled}


func run() -> void:
    var service = build()
    expect(service.has_method("enable_spacing"),"simulated trains use physical following distances")
    if failures > 0:
        quit(failures)
        return
    var leader := "A:0:0"
    var follower := "C:0:0"
    service._runs_by_id[leader].shift = first_call(service,leader,Service.Leg.DWELL,"B")+2.0
    service._runs_by_id[follower].shift = first_call(service,follower,Service.Leg.DWELL,"B")-19.65
    service.enable_spacing(false)
    var queued := tick_seconds(service,leader,follower,15.0)
    expect(queued.minimum > 2.0 and queued.slowed and queued.step <= Service.CRUISE/30.0+.018,
        "moving follower brakes behind an occupied platform without passing or teleporting")
    var releases := tick_seconds(service,leader,follower,25.0)
    expect(releases.minimum > 2.0 and releases.distance > 13.0 and releases.step <= Service.CRUISE/30.0+.018,
        "follower releases as the leading train leaves, still keeping separation")
    var actual: Array = service.next_arrivals("B",5,["C"],1)
    expect(not actual.is_empty() and actual[0].id == follower and actual[0].eta_seconds >= 0.0,
        "arrival board shares the held train's delayed clock and stable ID")
    print("Network queue spacing: %d checks, %d failures." % [checks,failures])
    quit(failures)
