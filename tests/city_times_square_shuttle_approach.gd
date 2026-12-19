extends "res://tests/city_times_square_shuttle.gd"

const MAX_WHEEL_TURN_DEG := 8.0
const MAX_BODY_TURN_DEG := 5.0
const STEP_M := 2.0


func run() -> void:
    var city := preload("res://scenes/city_preview.tscn").instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var index: int = city.by_id[TIMES_SQUARE]
    var station: Node3D = city._build_station_model(index,city)
    var deck: Dictionary = station.boarding_geometry()
    var traffic: RefCounted = city.traffic
    var corridor: RefCounted
    var calls := {}
    await physics_frame
    await physics_frame
    for scheduled in traffic._runs:
        if scheduled.corridor.route!="GS": continue
        corridor = scheduled.corridor
        for leg: Dictionary in scheduled.legs:
            if leg.kind!=traffic.Leg.DWELL or leg.station_id!=TIMES_SQUARE or calls.has(leg.direction): continue
            calls[leg.direction] = true
            check_berth(traffic,corridor,leg,station,deck)
    expect(calls.size()==2 and berth_sides.size()==2 and door_count==60,"both Shuttle berths retain all 60 door positions")
    if corridor:
        check_approach(traffic,corridor,station.global_transform)
        var east: Transform3D = city.placements[city.by_id["901"]]
        var grand_central: Vector2 = traffic._closest_along(corridor,east.origin)
        var track_center: Vector3 = traffic._sample_center(corridor,grand_central.x)
        expect(track_center.distance_to(east.origin)<.08,"Grand Central keeps its existing docking axis")
        expect(corridor.turnout.is_empty(),"Times Square smoothing does not add a different turnback")
    else:
        expect(false,"the city still runs the Shuttle")
    print("Times Square Shuttle approach: %d doors, %d failures." % [door_count,failures])
    city.queue_free()
    await process_frame
    quit(failures)


func check_approach(traffic: RefCounted, corridor: RefCounted, frame: Transform3D) -> void:
    var on_track: Vector2 = traffic._closest_along(corridor,frame.origin)
    var worst_wheel := 0.0
    var worst_body := 0.0
    var samples := 0
    var inverse := frame.affine_inverse()
    for side: float in [-1,1]:
        for step in range(-175,176):
            var chain := on_track.x+STEP_M*step
            if chain<8.0 or chain>corridor.metres[-1]-8.0: continue
            var at: Vector3 = traffic._track_point(corridor,chain,side)
            var local := inverse*at
            if local.z<91.0 or local.z>245.0: continue
            var previous: Vector3 = traffic._track_point(corridor,chain-STEP_M,side)
            var following: Vector3 = traffic._track_point(corridor,chain+STEP_M,side)
            var into := Vector2(at.x-previous.x,at.z-previous.z)
            var out := Vector2(following.x-at.x,following.z-at.z)
            worst_wheel = maxf(worst_wheel,absf(rad_to_deg(into.angle_to(out))))
            var old_pose: Transform3D = traffic._pose(corridor,chain,1,side)
            var next_pose: Transform3D = traffic._pose(corridor,chain+STEP_M,1,side)
            worst_body = maxf(worst_body,rad_to_deg(old_pose.basis.z.angle_to(next_pose.basis.z)))
            samples += 1
    expect(samples>=100,"both train paths are sampled through the approach")
    expect(worst_wheel<=MAX_WHEEL_TURN_DEG,"wheel path does not kink at the end of the platform")
    expect(worst_body<=MAX_BODY_TURN_DEG,"the actual car bearing eases into the curve")
    print("Shuttle approach: %d samples; max wheel turn %.2f°, max car turn %.2f° per %.0f m." %
        [samples,worst_wheel,worst_body,STEP_M])
