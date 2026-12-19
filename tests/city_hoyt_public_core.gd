extends SceneTree

const CITY := preload("res://scenes/city_preview.tscn")
const StationKit := preload("res://scripts/manhattan/station_kit.gd")
const Rails := preload("res://scripts/manhattan/network_tracks.gd")
const HoytCore := preload("res://scripts/manhattan/hoyt_public_core.gd")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const STATION := "A42"
const ROUTES := ["A","C","G"]

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checks += 1
    if condition: return
    failures += 1
    print("FAIL ",label)


func run() -> void:
    Engine.max_fps = 0
    var city := CITY.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var index: int = city.by_id[STATION]
    city.select_station(index)
    city.body.collision_mask = 1
    var model: Node3D = city.station_nodes[index]
    var platform: Dictionary = model.boarding_geometry()
    var planned: Dictionary = city._preview_stock_deck(STATION)
    var frame: Transform3D = platform.frame
    var spans: Array = platform.get("platform_spans",[])
    var physical: Callable = platform.get("from_coordinates",Callable())
    var preview_physical: Callable = planned.get("from_coordinates",Callable())
    expect(platform.form == "dual" and spans.size()==2 and physical.is_valid(),"Hoyt has two independent public islands")
    expect(preview_physical.is_valid() and planned.get("platform_spans",[])==spans,
        "station preflight uses physical coping geometry")
    expect(city.public_exits(index).size() == 2,"two listed street exits are not removed")
    expect(model.transfer_landing().is_finite() and city._street_links.size()==2,
        "both street links retain the common passage mouth")
    print("Hoyt exits=",city.public_exits(index).size()," street links=",city._street_links.size(),
        " deck=",platform.form," frame=",frame)
    await physics_frame
    await physics_frame
    if physical.is_valid() and preview_physical.is_valid():
        for z: float in [-72,-44,0,34,72]:
            for span: Vector2 in spans:
                for side: float in [-1,1]:
                    var edge := span.x if side<0.0 else span.y
                    var inside := Vector3(edge-side*.09,Passenger.PLATFORM_Y,z)
                    expect((physical.call(inside) as Vector3).distance_to(preview_physical.call(inside))<.002,
                        "physical and preflight island edge agree at %s %s" % [edge,z])
                    expect(has_floor(city,physical.call(inside)),
                        "solid coping inside at %s %s" % [edge,z])
                    expect(not has_floor(city,physical.call(Vector3(edge+side*.09,Passenger.PLATFORM_Y,z))),
                        "no collision beyond coping at %s %s" % [edge,z])
    var service = city.traffic
    var found := {}
    var corridor_per_route := {}
    for run_item in service._runs:
        var corridor = run_item.corridor
        if corridor.route not in ROUTES: continue
        if not corridor_per_route.has(corridor.route): corridor_per_route[corridor.route] = corridor
        for leg: Dictionary in run_item.legs:
            if leg.kind!=service.Leg.DWELL or leg.station_id!=STATION: continue
            var direction := int(leg.direction)
            var key := "%s:%s:%s" % [corridor.route,corridor.index,direction]
            if found.has(key): continue
            found[key] = true
            var road: float = service._physical_side(corridor,direction)
            var distance: float = float(leg.distance)
            var centre := distance-direction*float(corridor.half_body_centres)
            var track: Vector3 = frame.affine_inverse()*service._track_point(corridor,centre,road)
            var expected := 2.14 if corridor.route=="G" else 11.65
            expect(absf(absf(track.x)-expected)<.48 and absf(track.y)<.13,
                key+" public road offset and platform height: "+str(track))
            var legacy: Array[Transform3D] = service._physical_car_poses(corridor,distance,direction,road)
            var original_slots := 0
            for pose: Transform3D in legacy:
                var side := Passenger.platform_side(pose,platform,Stock.LEGACY)
                original_slots += Passenger.platform_door_slots(pose,side,platform,Stock.LEGACY).size()
            expect(original_slots==legacy.size()*3,key+" actual R62A door bays "+str(original_slots))
            var model_id := "R211T" if corridor.route=="G" else "R211A"
            var candidate := Stock.get_profile(model_id)
            var poses: Array[Transform3D] = []
            for car_index in int(candidate.consist_count):
                var chain: float = centre + direction*(float(candidate.consist_count-1)*.5-car_index)*float(candidate.car_pitch)
                var a: Vector3 = service._track_point(corridor,chain-float(candidate.half_truck_span),road)
                var b: Vector3 = service._track_point(corridor,chain+float(candidate.half_truck_span),road)
                var ahead := (b-a).normalized()*direction
                var right := ahead.cross(Vector3.UP).normalized()
                poses.append(Transform3D(Basis(right,right.cross(ahead),-ahead),(a+b)*.5))
            var issues := Passenger.platform_service_issues(poses,platform,model_id)
            expect(Passenger.platform_service_allowed(issues), key+" candidate keeps a real door per car and no collision")
            print("Hoyt ",key," local rail=",track," legacy=",original_slots," ",model_id," ",issues)
    for route: String in ROUTES:
        for direction: int in [-1,1]:
            expect(found.keys().any(func(key: String) -> bool:
                return key.begins_with(route+":") and key.ends_with(":"+str(direction))),
                route+" restores serving direction "+str(direction))
    expect(not city.traffic.stock_path_reports().has("G:0"),"this local pilot does not enable G fleet")
    var railheads := station_railheads(city.track_mesh,frame)
    if spans.size()==2 and physical.is_valid():
        for z: float in [-82,-58,-22,0,26,54,82]:
            for route: String in ["A","C","G"]:
                if not corridor_per_route.has(route): continue
                var corridor = corridor_per_route[route]
                var centre: Vector2 = service._closest_along(corridor,frame*Vector3(0,0,z))
                var points: Array[Vector3] = []
                for road: int in [-1,1]:
                    var rail: Vector3 = service._track_point(corridor,centre.x,float(road))
                    var after: Vector3 = service._track_point(corridor,centre.x+.22,float(road))
                    var before: Vector3 = service._track_point(corridor,centre.x-.22,float(road))
                    var right := (after-before).cross(Vector3.UP).normalized()*Rails.RAIL_OFFSET
                    var head_error := maxf(head_distance(rail-right,railheads),head_distance(rail+right,railheads))
                    expect(head_error<.10,route+" visible rail follows the live running wheels at "+str(z))
                    var local := frame.affine_inverse()*rail
                    var column := (2 if local.x<city.hoyt_core._midpoint(local.z,route) else 3) if route=="G" \
                        else (1 if local.x<city.hoyt_core._midpoint(local.z,route) else 4)
                    var source_x: float = city.hoyt_core.deck.road_at(local.z,column)
                    expect(absf(local.x-source_x)<.14 and absf(local.y)<.06,
                        "%s %s source rail at %s: %s vs %s" % [route,road,z,local.x,source_x])
                    points.append(local)
                var min_width := 4.1 if route=="G" else 19.0
                expect(absf(points[0].x-points[1].x)>min_width,route+" direction pair stays separate at "+str(z))
        if model.has_meta("public_mezzanine_height_m") and model.transfer_landing().is_finite():
            var high := float(model.get_meta("public_mezzanine_height_m"))
            var stair_z := StationKit.passage_z(STATION)
            var landing := Passenger.platform_coordinates(model.to_global(model.transfer_landing()),platform)
            for span: Vector2 in spans:
                var x := .5*(span.x+span.y)
                city.body.global_position = physical.call(Vector3(x,StationKit.PLATFORM_Y+.024,
                    stair_z+StationKit.HALL_HALF+StationKit.RUN+.90))
                city.body.velocity = Vector3.ZERO
                await physics_frame
                for target: Vector3 in [Vector3(x,high+.022,stair_z+.28),
                        Vector3(12.50,high+.022,stair_z),landing+Vector3(-.14,.022,0)]:
                    var reached := await walk_to(city,physical.call(target))
                    expect(reached,"physical passenger path from %s to %s, got %s" %
                        [x,target,Passenger.platform_coordinates(city.body.global_position,platform)])
                    if not reached: break
    print("Hoyt public core: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    quit(0 if failures==0 else 1)


func has_floor(city: Node3D, at: Vector3) -> bool:
    var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.15,at-Vector3.UP*.22,1,[city.body.get_rid()])
    return not city.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func walk_to(city: Node3D,target: Vector3) -> bool:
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


func station_railheads(mesh: Node3D,frame: Transform3D) -> Array:
    var result := []
    var inverse := frame.affine_inverse()
    for bucket: Array in mesh._render_grid.values():
        for span in bucket:
            var local: Vector3 = inverse*span.begin.lerp(span.end,.5)
            if absf(local.x)>25.0 or absf(local.y)>3.0 or absf(local.z)>100.0: continue
            mesh._prepare_running_lanes(span)
            mesh._prepare_rail_heads(span)
            for i in span.head_parts.size():
                var lane = span.lane_sources[i >> 1]
                var side := -1.0 if (i & 1)==0 else 1.0
                var head = mesh._shift_lane(lane,Rails.RAIL_OFFSET*side)
                for piece: Vector2 in span.head_parts[i]:
                    var a: Vector3 = head.begin.lerp(head.end,piece.x)
                    var b: Vector3 = head.begin.lerp(head.end,piece.y)
                    result.append([a,b])
    return result


func head_distance(point: Vector3,segments: Array) -> float:
    var nearest := INF
    for piece: Array in segments:
        var closest := Geometry3D.get_closest_point_to_segment(point,piece[0],piece[1])
        nearest = minf(nearest,closest.distance_to(point))
    return nearest
