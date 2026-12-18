extends SceneTree

const Service := preload("res://scripts/manhattan/network_service.gd")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const STOPS := [
    {"id":"A","lat":84.0,"lon":0.0,"routes":["1"]},
    {"id":"B","lat":600.0,"lon":0.0,"routes":["1"],"service_platform_center":Vector3(0,0,640)},
    {"id":"C","lat":1190.0,"lon":0.0,"routes":["1"]},
]
const LINE := {"id":"1","paths":[[[0,0],[600,0],[1230,0]]],"turnback_stops":["A","C"]}

var checks := 0
var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks+=1
    if not ok:
        failures+=1
        print("FAIL ",label)


func run() -> void:
    var service = Service.new()
    service.build([LINE],STOPS,
        func(lat: float,lon: float) -> Vector3: return Vector3(lon,0,lat),
        func(_lat: float,_lon: float,_route: String) -> float: return 0.0)
    expect(Service.CAR_COUNT == 10,"full modeled consist has ten physical cars")
    if failures > 0:
        quit(failures)
        return
    var first: Dictionary = service.next_arrivals("B",1,[],1)[0]
    service.advance(float(first.seconds)+.01)
    var train: Dictionary = service.ride_row(first.id)
    expect(train.cars == 10 and train.car_samples.size() == 10,
        "near scene has all ten poses, not just a length marker")
    var leading := Vector3(train.car_samples[0].position)
    var tail := Vector3(train.car_samples[-1].position)
    expect(absf((leading.z+tail.z)*.5-640.0)<.02,"train centers on modeled platform, not the feed pin or old lead-car anchor")
    expect(absf(leading.distance_to(tail)-9.0*Service.CAR_PITCH)<.015,
        "length comes from ten contiguous, normally spaced railcar centers")
    var frame := Transform3D(Basis.IDENTITY, Vector3(0,0,640))
    var short_deck := {"frame":frame,"form":"side","edge":3.335,"outer":6.63,"half_length":72.5}
    var reachable := 0
    var excluded := 0
    for car in range(10):
        var pose: Transform3D = service.ride_state(first.id,car).pose
        var side := Passenger.platform_side(pose,short_deck)
        for z: float in Passenger.DOOR_Z:
            var local := frame.affine_inverse()*(pose*Vector3(0,0,z))
            var open := side != 0 and z in Passenger.platform_door_slots(pose,side,short_deck)
            if absf(local.z)>72.5:
                excluded+=1
                expect(not open,"beyond platform end stays closed: car %d, door z=%s" % [car,z])
            elif open:
                reachable+=1
    expect(excluded>0 and reachable>=24,"short station keeps safe doors open on the same ten-car consist")
    var at_end: Dictionary = service.next_arrivals("C",1,[],1)[0]
    service.advance(float(at_end.seconds)+.01)
    var end: Dictionary = service.ride_row(at_end.id)
    var rear: Dictionary = service.ride_state(at_end.id,9)
    expect(end.car_samples.size()==10 and rear.physical and rear.exit_only,
        "short terminal approach still supports all ten cars, without false terminal boarding")
    expect(end.car_samples[0].position.z+Service.CAR_PITCH*.5<=1230.02 and rear.pose.origin.z>=0,
        "terminal anchor clamps whole physical length to known rail rather than inventing a tail")
    var reverse: Dictionary = service.next_arrivals("C",1,[],-1)[0]
    service.advance(float(reverse.seconds)+.01)
    var return_end: Dictionary = service.ride_state(reverse.id,9)
    expect(reverse.id==at_end.id and return_end.direction==-1 and return_end.boards
        and absf(rear.pose.origin.z-return_end.pose.origin.z)<.01,
        "same car and full consist reappear on return rail with stable indexing and longitudinal stop")
    print("Network ten-car stops: %d checks, %d failures." % [checks,failures])
    quit(failures)
