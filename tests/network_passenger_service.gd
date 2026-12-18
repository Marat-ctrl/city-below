extends SceneTree

const Service := preload("res://scripts/manhattan/network_service.gd")
const LINE := {"id":"1","color":"#ee352e","paths":[[[0,0],[600,0],[1200,0]]],"turnback_stops":["A","C"]}
const STOPS := [
    {"id":"A","name":"First","lat":78.0,"lon":0.0,"complex":"a","routes":["1"]},
    {"id":"B","name":"Middle","lat":600.0,"lon":0.0,"complex":"b","routes":["1"]},
    {"id":"C","name":"Last","lat":1122.0,"lon":0.0,"complex":"c","routes":["1"]},
]

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, why: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL ",why)


func project(lat: float, lon: float) -> Vector3:
    return Vector3(lon,0,lat)


func elevation(lat: float, _lon: float, _route: String) -> float:
    return lat * .014 - 6.0


func run() -> void:
    var service = Service.new()
    service.build([LINE],STOPS,project,elevation)
    expect(service.has_method("ride_state") and service.has_method("ride_candidates"),"passenger service API")
    if failures > 0:
        quit(1)
        return
    var inbound: Dictionary = service.next_arrivals("B",1,[],1)[0]
    var id := String(inbound.id)
    service.advance(inbound.seconds+.002)
    var candidates: Array = service.ride_candidates("B")
    expect(candidates.size() == 1 and candidates[0].id == id and candidates[0].boards,
        "public dwell produces exactly the predicted train and allows boarding")
    expect(service.ride_candidates("A").is_empty() and service.ride_state("missing",0).is_empty()
        and service.ride_state(id,-1).is_empty() and service.ride_state(id,Service.CAR_COUNT).is_empty(),
        "unrelated stations, unknown consists and invalid car indices are rejected")

    var initial: Dictionary = service.ride_state(id,1)
    var visible: Array = service.sample_near(initial.pose.origin,75,10,["1"])
    expect(visible.size() == 1 and visible[0].id == id and visible[0].boards and visible[0].departs_in > 18.9,
        "nearby render receives the live door and boarding metadata")
    expect(initial.dwell and initial.physical and initial.station_id == "B" and initial.next_station_id == "C",
        "station, passenger deck and next call use the same timeline")
    expect(initial.pose.origin.distance_to(service.pose_at(id,Service.CAR_PITCH).origin)<.001,
        "physical car numbering agrees with the rendered direction on arrival")
    service.advance(initial.departs_in + 1.0)
    var moving: Dictionary = service.ride_state(id,1)
    var ride_row: Dictionary = service.ride_row(id)
    expect(ride_row.id == id and ride_row.car_samples.size() == Service.CAR_COUNT and not ride_row.dwell,
        "an occupied full train remains available independently of camera cutoff")
    expect(moving.phase == "running" and moving.speed > .5 and moving.station_id.is_empty() and not moving.boards
        and moving.last_station_id == "B" and moving.next_station_id == "C"
        and moving.pose.origin.distance_to(initial.pose.origin)>.4,
        "onboard state advances on the running train rather than the departure platform")

    var arrival: Dictionary = service.next_arrivals("C",1,[],1)[0]
    service.advance(arrival.seconds+.002)
    var terminal: Dictionary = service.ride_state(id,1)
    expect(terminal.dwell and terminal.exit_only and not terminal.boards and terminal.last_station_id == "C"
        and terminal.next_station_id.is_empty(), "terminal arrival permits alighting only")
    var turnaround_time: float = terminal.departs_in + Service.TURN_TIME * .5
    service.advance(turnaround_time-.02)
    var before: Dictionary = service.ride_state(id,1)
    service.advance(.04)
    var after: Dictionary = service.ride_state(id,1)
    expect(before.turnaround and after.turnaround and before.direction == -after.direction,
        "the same physical train changes travel direction inside the turnback")
    expect(before.pose.origin.distance_to(after.pose.origin)<.08
        and before.pose.basis.z.dot(after.pose.basis.z)>.999 and before.heading.dot(after.heading)<-.999,
        "the same physical car moves continuously without flipping the onboard camera frame")
    service.advance(Service.TURN_TIME*.5)
    var outbound: Dictionary = service.ride_state(id,1)
    var reversed: Transform3D = service.pose_at(id,Service.CAR_PITCH*(Service.CAR_COUNT-2))
    expect(outbound.station_id == "C" and outbound.boards and outbound.direction == -1
        and outbound.next_station_id == "B" and outbound.pose.origin.distance_to(reversed.origin)<.001,
        "return departure uses the same canonical car and next public call")

    var clipped = Service.new()
    clipped.build([LINE],[STOPS[1]],project,elevation)
    var clipped_id: String = clipped.next_arrivals("B",1)[0].id
    var offstage := {}
    for step in 1600:
        var state: Dictionary = clipped.ride_state(clipped_id,2)
        if state.get("phase") == "offstage":
            offstage = state
            break
        clipped.advance(.25)
    expect(not offstage.is_empty() and offstage.last_station_id == "B" and not offstage.physical
        and not offstage.boards and not offstage.visible and offstage.id == clipped_id and clipped.ride_row(clipped_id).is_empty(),
        "a cropped route reports a safe last stop without inventing a train pose")
    var return_call: Dictionary = clipped.next_arrivals("B",1)[0]
    clipped.advance(return_call.seconds+.002)
    expect(clipped.ride_state(clipped_id,2).get("id") == clipped_id
        and clipped.ride_state(clipped_id,2).get("dwell"),"the same ID survives offstage layover")

    var map_line := LINE.duplicate()
    map_line.overview_only = true
    var overview = Service.new()
    overview.build([map_line],STOPS,project,elevation)
    var hint: Dictionary = overview.next_arrivals("B",1,[],1,true)[0]
    overview.advance(hint.seconds+.002)
    expect(overview.ride_candidates("B").is_empty() and not overview.ride_state(hint.id).physical,
        "map-only feed never supplies a ride candidate")
    print("Network passenger service: %d checks, %d failures." % [checks,failures])
    quit(failures)
