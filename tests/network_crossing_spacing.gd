extends SceneTree

const Service := preload("res://scripts/manhattan/network_service.gd")
const LINES := [
    {"id":"A","paths":[[[0,0],[1500,0],[3000,0]]],"turnback_stops":["A1","A2"]},
    {"id":"C","paths":[[[900,-1200],[900,300],[900,1800]]],"turnback_stops":["C1","C2"]},
]
const STOPS := [
    {"id":"A1","lat":80.0,"lon":0.0,"routes":["A"]},
    {"id":"A2","lat":2910.0,"lon":0.0,"routes":["A"]},
    {"id":"C1","lat":900.0,"lon":-1120.0,"routes":["C"]},
    {"id":"C2","lat":900.0,"lon":1710.0,"routes":["C"]},
]
const A_TRAIN := "A:0:0"
const C_TRAIN := "C:0:0"

var checks := 0
var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1


func start(service: RefCounted, id: String, axis_cross: float) -> void:
    var train = service._runs_by_id[id]
    for i in train.legs.size():
        var leg: Dictionary = train.legs[i]
        if leg.kind != Service.Leg.RUNNING or leg.direction != 1: continue
        var distance_at_cross := axis_cross+Service.HALF_BODY_CENTRES-float(leg.distance)
        train.shift = float(train.start_times[i])+float(leg.ramp)*.5+distance_at_cross/Service.CRUISE-11.0
        return


func model(peer_level: float) -> RefCounted:
    var service := Service.new()
    service.build(LINES,STOPS,
        func(lat: float,lon: float) -> Vector3: return Vector3(lon,0,lat),
        func(_lat: float,_lon: float,route: String) -> float: return peer_level if route=="C" else 0.0)
    start(service,A_TRAIN,901.905)
    start(service,C_TRAIN,1198.095)
    service.enable_spacing(false)
    return service


func audit(service: RefCounted) -> Dictionary:
    var hold := 0
    var contacts := 0
    var crossed := {}
    for step in (60*30):
        service.advance(1.0/30)
        var a: Dictionary = service.ride_state(A_TRAIN)
        var c: Dictionary = service.ride_state(C_TRAIN)
        var a_center: Vector3 = a.pose.origin+a.pose.basis.z*Service.HALF_BODY_CENTRES
        var c_center: Vector3 = c.pose.origin+c.pose.basis.z*Service.HALF_BODY_CENTRES
        var a_near := absf(a_center.z-901.905)<Service.HALF_CONSIST+.5
        var c_near := absf(c_center.x+1.905)<Service.HALF_CONSIST+.5
        if a_near and c_near and absf(a_center.y-c_center.y)<3.0: contacts+=1
        if a.signal_hold or c.signal_hold: hold+=1
        if a_center.z > 947.0: crossed[A_TRAIN]=true
        if c_center.x > 45.0: crossed[C_TRAIN]=true
    return {"holds":hold,"contacts":contacts,"crossed":crossed}


func run() -> void:
    var same := audit(model(0.0))
    expect(same.holds>0 and same.contacts==0 and same.crossed.size()==2,
        "an at-grade crossing grants one train priority; both eventually clear without contact")
    var raised := audit(model(7.5))
    expect(raised.holds==0 and raised.crossed.size()==2,
        "rails on separate levels do not block each other at a map intersection")
    print("Network crossing spacing: %d checks, %d failures." % [checks,failures])
    quit(failures)
