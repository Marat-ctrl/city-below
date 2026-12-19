extends SceneTree

var city: Node3D
var errors := 0

func _initialize() -> void: run.call_deferred()

func walk(target: Vector3) -> void:
    for step in maxi(850,ceili(city.body.global_position.distance_to(target)*20)):
        var movement: Vector3 = target-city.body.global_position
        movement.y = 0
        if movement.length()<.10 and absf(target.y-city.body.global_position.y)<.22: return
        city.body.rotation.y = atan2(-movement.x,-movement.z)
        city.walk_step(1./60,Vector2(0,-1),false,true)
    for hit in city.body.get_slide_collision_count():
        var contact: KinematicCollision3D = city.body.get_slide_collision(hit)
        print(contact.get_collider().get_path(),contact.get_normal(),contact.get_collider_shape_index())
    print("Blocked ",city.body.global_position," to ",target)
    errors+=1

func run() -> void:
    city = load("res://scenes/city_preview.tscn").instantiate()
    root.add_child(city)
    await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var i: int = city.by_id["D43"]
    for tick in 15:
        await physics_frame
        city.walk_step(1./60,Vector2.ZERO,false)
    var local: Vector3 = city.placements[i].affine_inverse()*city.body.global_position
    print("Spawn ",city.current_index," Q ",local," grounded ",city.body.is_on_floor())
    if city.current_index!=i or city.street_active or not city.body.is_on_floor() or absf(local.x-6.5)>3.17 or absf(local.y-1.09)>.1:
        errors+=1
    var model: Node3D = city.station_nodes[i]
    var deck: Dictionary = model.boarding_geometry()
    print("Deck ",deck)
    await physics_frame
    await physics_frame
    if DisplayServer.get_name()!="headless":
        city.arrivals.refresh()
        for tick in 8:
            city._render_station_trains(.033)
            await process_frame
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("/tmp/stillwell.png")
    # move_and_slide must run on the physics clock after capturing the render.
    await physics_frame
    var services := {}
    for run_item in city.traffic._runs:
        var corridor = run_item.corridor
        for leg: Dictionary in run_item.legs:
            if leg.kind!=city.traffic.Leg.DWELL or leg.station_id!="D43": continue
            var key := str(corridor.route,"/",leg.direction,"/",corridor.index)
            if services.has(key): continue
            var usable := 0
            for car in 10:
                var pose: Transform3D = city.traffic._physical_car_pose(corridor,leg.distance,leg.direction,leg.direction,car)
                var x: float = model.to_local(pose.origin).x
                var axis: float = model.Stillwell.rail_axis(corridor.route)
                var half_pair: float = model.Stillwell.rail_half_pair(corridor.route)
                if absf(absf(x-axis)-half_pair)>.15: continue
                for side in [-1,1]:
                    if not city.PassengerRide.platform_door_slots(pose,side,deck).is_empty(): usable+=1
            services[key] = usable
            if usable != 10: errors+=1
    print("Boardable cars ",services)
    if services.is_empty(): errors+=1
    for x: float in model.Stillwell.CENTRES:
        var top := model.to_global(Vector3(x,1.12,45))
        var foot := model.to_global(Vector3(x,model.Stillwell.MOUTH.y,33))
        var end := model.to_global(Vector3(28,model.Stillwell.MOUTH.y,33))
        city.body.global_position = top
        city.body.velocity = Vector3.ZERO
        for point in [foot,end,foot,top]: walk(point)
    for entry in city.StreetBuilder.options(city,i):
        var built: bool = city._build_street_entrance(i,entry.id)
        print(entry.id," street ",built)
        if not built:
            errors+=1
            continue
        city._use_street_link(i)
        var link: Node3D = city.street_entrance
        var route: PackedVector3Array = link.walk_points()
        print("Pin ",entry.id," ",link.street_position()," ",link.street_out())
        city.body.global_position = route[0]-link.station_out()*.6+Vector3.UP*.03
        city.body.velocity = Vector3.ZERO
        await physics_frame
        await physics_frame
        var old := errors
        for target in route:
            walk(target)
            if errors!=old: break
        if errors==old:
            walk(link.street_position()+link.street_out()*.65)
            if not city.street_active: errors+=1
        if errors==old:
            route.reverse()
            for target in route:
                walk(target)
                if errors!=old: break
        if errors==old:
            walk(link.station_position()-link.station_out()*.6)
            if city.street_active or city._inside_street_entrance: errors+=1
        city.select_station(i)
    print("Stillwell errors ",errors)
    quit(errors)
