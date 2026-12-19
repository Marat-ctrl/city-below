extends SceneTree

const City := preload("res://scenes/city_preview.tscn")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")

var checked := 0
var failures := 0


func _initialize() -> void: _run.call_deferred()


func expect(condition: bool,label: String) -> void:
    checked += 1
    if not condition:
        failures += 1
        printerr("FAIL ",label)


func _run() -> void:
    var city := City.instantiate()
    root.add_child(city)
    if not city.network_built:
        await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    for probe: Array in [["127","2","R142"],["D19","F","R160B"],
            ["A42","A","R211A"],["G24","G","R211T"],["M21","J","R179"],["M21","Z","R179"],
            ["723","7","R188"],["723","7X","R188"]]:
        _check_stop(city,probe[0],probe[1],probe[2])
    _check_visual_only(city.train_draw)
    print("Ordinary-game door cycles: %d/%d." % [checked-failures,checked])
    quit(failures)


func _check_stop(city: Node3D, station: String, route: String, model: String) -> void:
    var traffic = city.traffic
    var run = null
    var segment := -1
    for call_at: Dictionary in traffic._calls_by_station.get(station,[]):
        var candidate = call_at.run
        if candidate.corridor.route == route and candidate.corridor.profile.id == model:
            run = candidate
            segment = int(call_at.index)
            break
    expect(run != null,model+" has scheduled stop at "+station)
    if run == null: return
    city.train_draw.clear()
    city._show_station(int(city.by_id[station]),true)
    traffic._clock = run.start_times[segment]-run.shift+run.delay+3.0
    traffic._stale = true
    var row: Dictionary = traffic.ride_row(run.id)
    expect(row.get("station_id") == station and row.get("dwell",false),model+" is physically dwelling")
    if row.is_empty(): return
    var eye: Vector3 = row.car_samples[0].position+Vector3(3.0,1.65,0)
    for car: Dictionary in row.car_samples:
        var pose := Transform3D(car.basis,car.position)
        var side: int = city._visual_station_door_side(row,pose)
        if side != 0:
            eye = pose.origin+pose.basis.x*side*3.0+Vector3.UP*1.65
            break
    city.body.global_position = eye-Vector3.UP*1.65
    city.camera.global_position = eye
    city.camera.make_current()
    for _step: int in 16:
        city._render_station_trains(.075)
    expect(_leaf_travel(city.train_draw,run.id) > .3,model+" "+route+" at "+station+" actually moves a door leaf from the ground camera")
    if model != "R142": return
    city.train_draw.clear()
    city.fly_camera.global_position = eye
    city.fly_camera.make_current()
    for _step: int in 16:
        city._update_flight_view(.075)
    expect(_leaf_travel(city.train_draw,run.id) > .3,"free flight shows R142 door travel")
    expect(city.train_draw.boardable_cars().is_empty(),"free flight isn't a boarding surface")
    city.camera.make_current()


func _leaf_travel(draw: Node3D,id: String) -> float:
    var movement := 0.0
    for key: String in draw._detailed:
        if not key.begins_with(id+"/"): continue
        var model = draw._detailed[key].node
        for pair: Dictionary in model._door_pairs:
            movement = maxf(movement,pair.forward.position.distance_to(pair.forward_home))
    return movement


func _check_visual_only(draw: Node3D) -> void:
    draw.clear()
    var row := {"id":"visual-only","route":"G","station_id":"platform","model_id":"R211T",
        "position":Vector3.ZERO,"basis":Basis.IDENTITY,"cars":1,
        "dwell":true,"speed":0.0,"dwell_elapsed":3.0,"departs_in":10.0}
    var platform := {"frame":Transform3D.IDENTITY,"form":"side","edge":1.8,"outer":4.0,
        "floor_y":1.15,"half_length":75.0}
    var visible := func(_row: Dictionary,pose: Transform3D) -> int:
        return Passenger.platform_visual_side(pose,platform,"R211T")
    var blocked := func(_row: Dictionary,_pose: Transform3D,_side: int) -> Array[float]: return []
    draw.update_trains([row],Vector3(3,1.6,0),Callable(),Vector3.INF,"platform",
        func(_row: Dictionary,_pose: Transform3D) -> int: return 0,1.0,blocked,visible)
    expect(_leaf_travel(draw,row.id) > .3,"visible leaves open across a gap")
    expect(draw.boardable_cars().is_empty() and draw.door_cars().is_empty(),
        "visual-only doors are not entrances or exits")
    expect(draw._open_sides.is_empty(),"visual-only doors do not open train collision")
    row.dwell = false
    draw.update_trains([row],Vector3(3,1.6,0),Callable(),Vector3.INF,"platform",Callable(),1.0,blocked,visible)
    expect(_leaf_travel(draw,row.id) < .001,"a non-station hold leaves the doors closed")
