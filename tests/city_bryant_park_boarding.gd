extends SceneTree

const Scene := preload("res://scenes/city_preview.tscn")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const STOP := "D16"
const LOCALS := ["F","FX","M"]
const STEP := 1.0/60.0

var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, note: String) -> void:
    if ok: return
    failures += 1
    print("FAIL ",note)


func stair_blocks(landing: Vector3, deck: Dictionary) -> bool:
    if not landing.is_finite(): return false
    var local := Passenger.platform_coordinates(landing,deck)
    for well: Rect2 in deck.stair_bounds:
        if well.grow(Passenger.WALKER_RADIUS).has_point(Vector2(local.x,local.z)): return true
    return false


func walk_on_platform(city: Node3D, at: Vector3) -> bool:
    var duration := ceili(city.body.global_position.distance_to(at)*22.0)+16
    var stuck := 0
    for tick in duration:
        var feet: Vector3 = city.body.global_position
        var forward := at-feet
        forward.y = 0.0
        if forward.length()<.075: return city.body.is_on_floor()
        city.body.global_rotation.y = Passenger.heading_yaw(forward)
        city.walk_step(STEP,Vector2(0,-1),false)
        if city.body.global_position.distance_squared_to(feet)<.00001:
            stuck += 1
            if stuck>=12: return false
        else:
            stuck = 0
    return false


func walk_into_car(city: Node3D, row: Dictionary, deck: Dictionary, pose: Transform3D,
        side: int, slots: Array[float], car: int) -> bool:
    var draw = city.train_draw
    var frame: Transform3D = deck.frame
    var side_for := func(_row: Dictionary, near_pose: Transform3D) -> int:
        return Passenger.platform_side(near_pose,deck)
    var slots_for := func(_row: Dictionary, near_pose: Transform3D, near_side: int) -> Array[float]:
        return Passenger.platform_door_slots(near_pose,near_side,deck)
    for slot: float in slots:
        var landing := Passenger.doorway_landing(pose,side,slot,deck)
        var local := frame.affine_inverse()*landing
        var inner := signf(local.x)*(float(deck.edge)+.405)
        draw.clear()
        draw.update_trains([row],landing+Vector3.UP*1.6,city.traffic.pose_at,Vector3.INF,STOP,side_for,.075,slots_for)
        var actual: Array[Dictionary] = draw.boardable_cars()
        if not actual.any(func(door: Dictionary) -> bool:
                return door.id==row.id and int(door.car_index)==car and slot in door.slots):
            continue
        for offset: float in [0.0,-5.0,5.0,-11.0,11.0,-17.0,17.0]:
            var start_z := local.z+offset
            if absf(start_z)>float(deck.half_length)-.7: continue
            city.body.global_position = frame*Vector3(inner,Passenger.PLATFORM_Y+.04,start_z)
            city.body.velocity = Vector3.ZERO
            for tick in 8: city.walk_step(STEP,Vector2.ZERO,false)
            if not city.body.is_on_floor(): continue
            # Go around the end of a flight when a stair cuts across the straight approach.
            if not is_zero_approx(offset):
                if not walk_on_platform(city,frame*Vector3(local.x,Passenger.PLATFORM_Y,start_z)): continue
                if not walk_on_platform(city,landing): continue
            var forward := -pose.basis.x*side
            city.body.global_rotation.y = Passenger.heading_yaw(forward)
            for tick in 120:
                city.walk_step(STEP,Vector2(0,-1),false)
                if city.passenger.is_aboard() and not city.passenger.transitioning():
                    var picked: bool = city.passenger.train_id==row.id and city.passenger.car_index==car
                    var inside: Vector3 = pose.affine_inverse()*city.body.global_position
                    city._end_passenger_ride()
                    if picked and absf(inside.x)<=Passenger.AISLE_X+.025 \
                            and absf(inside.y-Passenger.FLOOR_Y)<.025:
                        return true
                    break
            city._end_passenger_ride()
    return false


func run() -> void:
    var city := Scene.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var index: int = city.by_id[STOP]
    city.select_station(index)
    await physics_frame
    await physics_frame
    expect(city._has_bryant_galleries(index),"use the live station with the distinct galleries and its original exit")
    var deck: Dictionary = city._boarding_platform()
    var unguarded := deck.duplicate()
    unguarded.stair_bounds = []
    var traffic = city.traffic
    var calls := {}
    var limited := 0
    var guarded := 0
    var boarded := 0
    for run_item in traffic._runs:
        var corridor = run_item.corridor
        if corridor.route not in LOCALS: continue
        for leg_i in run_item.legs.size():
            var leg: Dictionary = run_item.legs[leg_i]
            if leg.kind!=traffic.Leg.DWELL or leg.station_id!=STOP: continue
            var direction := int(leg.direction)
            var key := "%s/%s/%d" % [corridor.route,corridor.variant,direction]
            if calls.has(key): continue
            calls[key] = true
            traffic._clock = fposmod(run_item.start_times[leg_i]+4.0-run_item.shift+run_item.delay,run_item.cycle)
            traffic._stale = true
            var row: Dictionary = traffic.ride_row(run_item.id)
            expect(not row.is_empty() and row.boards and row.station_id==STOP,"%s stopped train is accepting passengers" % key)
            if row.is_empty(): continue
            var affected := 0
            for car in traffic.CAR_COUNT:
                var pose: Transform3D = traffic._physical_car_pose(corridor,leg.distance,direction,direction,car)
                var side := Passenger.platform_side(pose,unguarded)
                var clear_before_guards := Passenger.platform_door_slots(pose,side,unguarded)
                var slots := Passenger.platform_door_slots(pose,side,deck)
                expect(clear_before_guards.size()==Passenger.DOOR_Z.size(),"%s car %d docks with all doors at the platform edge" % [key,car])
                var guarded_car := slots.size()<Passenger.DOOR_Z.size()
                if guarded_car:
                    limited += 1
                    affected += 1
                    for slot: float in clear_before_guards:
                        if slot in slots: continue
                        var landing := Passenger.doorway_landing(pose,side,slot,unguarded)
                        expect(stair_blocks(landing,deck),"%s car %d bay %.1f is unboardable at a guarded stair" % [key,car,slot])
                        guarded += 1
                    print("%s car %d: boardable bays %s" % [key,car,slots])
                expect(not slots.is_empty(),"%s car %d has a platform-facing opening" % [key,car])
                if not slots.is_empty() and walk_into_car(city,row,deck,pose,side,slots,car):
                    boarded += 1
                else:
                    expect(false,"%s car %d could not be walked into from the platform aisle (slots %s)" % [key,car,slots])
            expect(affected==2,"%s limits bays at exactly the two cars beside the existing stairs" % key)
    expect(calls.size()==8,"all eight local route variant/direction combinations tested")
    expect(limited==16 and guarded==24,"24 guarded bays on 16 cars")
    expect(boarded==80,"actual walks into all ten cars of each stopped F/FX/M combination")
    print("Bryant Park boarding: %d scheduled combinations, %d guarded bays, %d/80 cars entered, %d failures." % [
        calls.size(),guarded,boarded,failures])
    city.queue_free()
    await process_frame
    await process_frame
    quit(failures)
