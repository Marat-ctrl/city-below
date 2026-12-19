extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1

func run() -> void:
    var scene = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    if not scene.has_method("_passenger_key"):
        expect(false,"city scene connects the interaction to passenger boarding")
        quit(failures)
        return
    scene.set_process(false)
    scene.set_physics_process(false)
    var boarded := 0
    var ride_from := ""
    var tested_routes: Array[String] = []
    for id: String in ["A38","A40","D11","A59","S31"]:
        scene.select_station(scene.by_id[id])
        var stop: Dictionary = scene.stops[scene.by_id[id]]
        var open_cars: Array = []
        for attempt in 4:
            var upcoming: Array = scene.traffic.next_arrivals(id,16)
            var departure := INF
            var arrival := INF
            for row: Dictionary in upcoming:
                if not bool(row.get("boards",false)): continue
                var start := float(row.seconds)
                if start > .07 or float(row.get("departure_eta_seconds",0.0)) > 5.0:
                    arrival = start
                    break
                departure = minf(departure,float(row.get("departure_eta_seconds",0.0)))
            if not is_finite(arrival) and not is_finite(departure): break
            scene._process((arrival if is_finite(arrival) else departure)+.13)
            for frame in 45:
                await process_frame
                scene._process(.032)
                open_cars = scene.train_draw.boardable_cars()
                if not open_cars.is_empty(): break
            if not open_cars.is_empty(): break
        expect(not open_cars.is_empty(),"detailed boardable doors at %s (%s)" % [id,stop.name])
        if open_cars.is_empty(): continue
        var near: Dictionary = open_cars[0]
        var platform: Dictionary = scene._boarding_platform()
        var entry := Vector3.INF
        for z: float in scene.passenger.DOOR_Z:
            entry = scene.passenger.doorway_landing(near.pose,near.side,z,platform)
            if entry.is_finite(): break
        expect(entry.is_finite(),"platform floor for the displayed door")
        if not entry.is_finite(): continue
        scene.body.global_position = entry+Vector3.UP*2
        expect(not scene._passenger_key() and not scene.passenger.is_aboard(),"cannot enter from a different level")
        scene.body.global_position = entry
        expect(scene._passenger_key() and scene.passenger.is_aboard(),"E boards from the physical threshold")
        if not scene.passenger.is_aboard(): continue
        boarded += 1
        ride_from = id
        tested_routes.append(scene.passenger.route)
        var train_id: String = scene.passenger.train_id
        var car_index: int = scene.passenger.car_index
        var state: Dictionary = scene.traffic.ride_state(train_id,car_index)
        var ahead := String(state.next_station_id)
        var old_position: Vector3 = scene.body.global_position
        scene._process(float(state.departs_in)+1.4)
        expect(scene.passenger.is_aboard() and scene.passenger.train_id == train_id and scene.body.global_position.distance_to(old_position)>.2,
            "rider stays with that car as it leaves the station")
        scene._passenger_key()
        expect(scene.passenger.is_aboard(),"E cannot exit a moving train")
        expect(scene.train_draw.can_display_detailed(train_id,car_index),"ridden car remains detailed after departure")
        # Close the entry side before jumping the clock to the next station.
        for frame in 34: scene._process(.03)
        if ahead.is_empty() or not scene.by_id.has(ahead): continue
        var next_call := INF
        for row: Dictionary in scene.traffic.next_calls(train_id,6):
            if String(row.station_id) == ahead:
                next_call = float(row.seconds)
                break
        if not is_finite(next_call): continue
        scene._process(next_call+.10)
        for frame in 45:
            await process_frame
            scene._process(.025)
            if not scene.train_draw.door_cars().filter(func(car): return car.id == train_id and car.car_index == car_index).is_empty():
                break
        if scene.passenger.is_aboard():
            var active_doors: Array = scene.train_draw.door_cars().filter(func(car): return car.id == train_id and car.car_index == car_index)
            var landing := Vector3.INF
            if not active_doors.is_empty():
                var open_at_stop: Dictionary = active_doors[0]
                var exit_frame: Dictionary = scene._boarding_platform()
                for z: float in scene.passenger.DOOR_Z:
                    landing = scene.passenger.doorway_landing(open_at_stop.pose,open_at_stop.side,z,exit_frame)
                    if landing.is_finite():
                        var floor_target := Vector3(open_at_stop.side*scene.passenger.AISLE_X,scene.passenger.FLOOR_Y,z)
                        for step in 90:
                            if scene.passenger.floor_local.distance_to(floor_target) <= .045: break
                            var car_pose: Transform3D = scene.passenger_state.pose
                            var wish: Vector3 = scene.body.global_basis.inverse()*car_pose.basis*(floor_target-scene.passenger.floor_local)
                            scene.walk_step(1.0/60.0,Vector2(wish.x,wish.z).limit_length(),false)
                        break
            if not landing.is_finite():
                var exit_frame: Dictionary = scene._boarding_platform()
                var blocked: Dictionary = scene.traffic.ride_state(train_id,car_index)
                var pose: Transform3D = blocked.pose
                print("Unavailable door at ",ahead," car=",car_index," route=",blocked.route,
                    " direction=",blocked.direction," phase=",blocked.phase," station=",blocked.station_id,
                    " view=",scene.stops[scene.current_index].id," left=",blocked.departs_in," visible=",scene.train_draw.get_meta("detailed_cars"),
                    " key=",scene.train_draw._detailed.keys()," side=",scene.passenger.platform_side(pose,exit_frame),
                    " doors=",scene.train_draw.door_cars().map(func(car): return [car.id,car.car_index]),
                    " platform=",exit_frame.form," origin=",exit_frame.frame.affine_inverse()*pose.origin)
                for side in [-1,1]:
                    for z: float in scene.passenger.DOOR_Z:
                        var local: Vector3 = exit_frame.frame.affine_inverse()*(pose*Vector3(side*1.25,1.11125,z))
                        print("  side ",side," z ",z," sill ",local)
            expect(landing.is_finite(),"ridden car has a real open door at %s" % ahead)
            scene._passenger_key()
            expect(not scene.passenger.is_aboard() and scene.stops[scene.current_index].id == ahead,
                "ride from %s ends on the platform at %s" % [ride_from,ahead])
    expect(boarded == 5,"passenger boarding exercised across all five boroughs")
    print("City passenger ride: %d checks, %d failures; lines: %s." % [checks,failures,", ".join(tested_routes)])
    scene.queue_free()
    await process_frame
    await process_frame
    quit(failures)
