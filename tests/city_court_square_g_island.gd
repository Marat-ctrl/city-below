extends SceneTree

const Station := preload("res://scripts/manhattan/station_kit.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")

var checked := 0
var failed := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checked += 1
    if ok: return
    failed += 1
    print("FAIL ",label)


func floor_contact(city: Node3D, model: Node3D, x: float, z: float) -> Dictionary:
    var start := model.to_global(Vector3(x,Station.PLATFORM_Y+.23,z))
    var end := start-Vector3.UP*.50
    var ray := PhysicsRayQueryParameters3D.create(start,end,1,[city.body.get_rid()])
    return model.get_world_3d().direct_space_state.intersect_ray(ray)


func walk_to(city: Node3D, target: Vector3) -> bool:
    var frames := ceili((city.body.global_position-target).slide(Vector3.UP).length()*24.0)+85
    for _step in frames:
        var remaining: Vector3 = (target-city.body.global_position).slide(Vector3.UP)
        if remaining.length()<.10: return absf(city.body.global_position.y-target.y)<.22
        await physics_frame
        var motion := remaining.normalized()*4.25
        motion.y = -.20 if city.body.is_on_floor() else city.body.velocity.y-.28
        city.body.velocity = motion
        city.body.move_and_slide()
    return false


func run() -> void:
    Engine.max_fps=0
    var city := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var index: int = city.by_id["G22"]
    city.select_station(index)
    city.body.collision_mask=1
    var model: Node3D = city.station_nodes[index]
    var platform: Dictionary = model.boarding_geometry()
    expect(platform.form=="island","Court Sq G has a shared central island")
    expect(absf(float(platform.edge)-3.042)<.002,"coping matches the published rail section and modeled clearance")
    expect(float(model.get_meta("public_mezzanine_height_m",0))>4.5,
        "public connector goes above the rails")
    var targets: Array = city._walkable_transfer_targets(index).map(func(i: int): return city.stops[i].id)
    expect("719" in targets and "F09" in targets,"both existing paid Court Sq links remain")
    await physics_frame
    await physics_frame
    for z: float in [-39.0,0.0,39.0]:
        for side: float in [-1,1]:
            expect(not floor_contact(city,model,side*(float(platform.edge)-.034),z).is_empty(),
                "walkable slab inside coping %s %s" % [side,z])
            expect(floor_contact(city,model,side*(float(platform.edge)+.034),z).is_empty(),
                "no hidden slab outside coping %s %s" % [side,z])
    var service = city.traffic
    var seen := {}
    for run_item in service._runs:
        var corridor = run_item.corridor
        if corridor.route!="G": continue
        expect(String(corridor.profile.id)!="R211T","pilot does not activate R211T")
        for leg: Dictionary in run_item.legs:
            if leg.kind!=service.Leg.DWELL or leg.station_id!="G22" or seen.has(leg.direction): continue
            seen[leg.direction]=true
            check_berth(service,corridor,leg,platform)
        break
    expect(seen.size()==2,"both G22 timetable directions checked")
    var z: float = Station.passage_z("G22")
    var mouth: Vector3 = model.transfer_landing()
    var high := float(model.get_meta("public_mezzanine_height_m",0.0))
    city.body.global_position=model.to_global(Vector3(0,Station.PLATFORM_Y+.026,z+Station.HALL_HALF+Station.RUN+.92))
    city.body.velocity=Vector3.ZERO
    await physics_frame
    await physics_frame
    var path: Array[Vector3] = [Vector3(0,high+.022,z+.28),Vector3(9.86,high+.022,z),
        Vector3(mouth.x-.13,mouth.y+.022,mouth.z)]
    for local in path:
        var reached := await walk_to(city,model.to_global(local))
        expect(reached,"physical island-to-connector walk %s (got %s)" % [local,model.to_local(city.body.global_position)])
        if not reached: break
    if failed==0:
        var backward: Array[Vector3] = [Vector3(9.86,high+.022,z),Vector3(0,high+.022,z),
            Vector3(0,Station.PLATFORM_Y+.026,z+Station.HALL_HALF+Station.RUN+.92)]
        for local in backward:
            var reached := await walk_to(city,model.to_global(local))
            expect(reached,"return from paid connector to island %s (got %s)" % [local,model.to_local(city.body.global_position)])
            if not reached: break
    print("Court Sq G pilot: %d checks, %d failures." % [checked,failed])
    city.queue_free()
    await process_frame
    await process_frame
    quit(0 if failed==0 else 1)


func check_berth(service,corridor,leg: Dictionary,platform: Dictionary) -> void:
    var profile := Stock.get_profile("R211T")
    var direction := int(leg.direction)
    var center: float = float(leg.distance)-direction*corridor.half_body_centres
    var road: float = service._physical_side(corridor,direction)
    var frame: Transform3D = platform.frame
    var rail := frame.affine_inverse()*(service._track_point(corridor,center,road) as Vector3)
    expect(absf(absf(rail.x)-4.646)<.055,"public passenger rail in direction %d: %.3f" % [direction,rail.x])
    expect(center-float(profile.car_pitch)*2.5>0.0 and center+float(profile.car_pitch)*2.5<corridor.metres[-1],
        "5-car rail reserve in direction %d" % direction)
    var bays := 0
    var within_coping := true
    for i in 5:
        var chain: float = center+direction*(2-i)*float(profile.car_pitch)
        var a: Vector3 = service._track_point(corridor,chain-float(profile.half_truck_span),road)
        var b: Vector3 = service._track_point(corridor,chain+float(profile.half_truck_span),road)
        var forward := (b-a).normalized()*direction
        var right := forward.cross(Vector3.UP).normalized()
        var pose := Transform3D(Basis(right,right.cross(forward),-forward),(a+b)*.5)
        var side := -1 if signf(rail.x)*right.dot(frame.basis.x)>0.0 else 1
        for offset: float in Stock.door_slots("R211T",Stock.car_kind("R211T",i),Stock.cab_reversed("R211T",i),side):
            for door: float in [offset-float(profile.door_half_width),offset,offset+float(profile.door_half_width)]:
                var sill := frame.affine_inverse()*(pose*Vector3(side*float(profile.threshold_x),float(profile.floor_y),door))
                var gap := absf(sill.x)-float(platform.edge)
                var landing := Passenger.doorway_landing(pose,side,door,platform,"R211T")
                within_coping = within_coping and gap>.045 and gap<.115 and landing.is_finite()
            bays += 1
    expect(bays==20 and within_coping,"all 20 door bays on one open flank in direction %d" % direction)
