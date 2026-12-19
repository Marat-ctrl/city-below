extends SceneTree

const CITY := preload("res://scenes/city_preview.tscn")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Rails := preload("res://scripts/manhattan/network_tracks.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const STATION := "F20"
const APPROACH_PROBES := [-102.0,-98.0,-92.0,-77.0,-41.0,0.0,36.0,72.0,90.0,102.0]

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checks += 1
    if condition: return
    failures += 1
    print("FAIL ",label)


func world(deck: Dictionary, point: Vector3) -> Vector3:
    return Passenger._world_coordinates(point,deck)


func floor_at(city: Node3D, point: Vector3) -> bool:
    var query := PhysicsRayQueryParameters3D.create(point+Vector3.UP*.14,point-Vector3.UP*.23,1,[city.body.get_rid()])
    return not city.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func pair_at(service, corridor, deck: Dictionary, at: float) -> Array[Vector3]:
    var center: Vector2 = service._closest_along(corridor,world(deck,Vector3(0,0,at)))
    var pair: Array[Vector3] = []
    for side: float in [-1,1]:
        pair.append(service._track_point(corridor,center.x,side))
    pair.sort_custom(func(a: Vector3,b: Vector3) -> bool:
        return Passenger.platform_coordinates(a,deck).x < Passenger.platform_coordinates(b,deck).x)
    return pair


func audit_berth(service, corridor, leg: Dictionary, deck: Dictionary) -> void:
    var direction := int(leg.direction)
    var rail: float = service._physical_side(corridor,direction)
    var legacy: Array[Transform3D] = service._physical_car_poses(corridor,float(leg.distance),direction,rail)
    var bays := 0
    for pose: Transform3D in legacy:
        var side := Passenger.platform_side(pose,deck,Stock.LEGACY)
        bays += Passenger.platform_door_slots(pose,side,deck,Stock.LEGACY).size()
    var name := "%s:%d:%d" % [corridor.route,corridor.index,direction]
    expect(not legacy.is_empty() and bays==legacy.size()*3,"%s retains all legacy door bays, got %d" % [name,bays])
    var model_id := "R211T" if corridor.route=="G" else "R160B"
    var candidate := Stock.get_profile(model_id)
    var centre := float(leg.distance)-direction*float(corridor.half_body_centres)
    var positions: Array[Transform3D] = []
    for i in int(candidate.consist_count):
        var chain := centre+direction*(float(candidate.consist_count-1)*.5-i)*float(candidate.car_pitch)
        var a: Vector3 = service._track_point(corridor,chain-float(candidate.half_truck_span),rail)
        var b: Vector3 = service._track_point(corridor,chain+float(candidate.half_truck_span),rail)
        var ahead := (b-a).normalized()*direction
        var right := ahead.cross(Vector3.UP).normalized()
        positions.append(Transform3D(Basis(right,right.cross(ahead),-ahead),(a+b)*.5))
    var issues := Passenger.platform_service_issues(positions,deck,model_id)
    expect(Passenger.platform_service_allowed(issues),name+" candidate has a working door in each car and no solid intrusion")
    expect(Passenger.formation_fits_platform(positions,deck,model_id),name+" all candidate sills fit the same actual deck")
    print("BERGEN ",name," legacy=",bays," candidate=",issues)


func city_heads(mesh: Node3D, frame: Transform3D) -> Array:
    var heads := []
    var inverse := frame.affine_inverse()
    for bucket: Array in mesh._render_grid.values():
        for span in bucket:
            if span.route not in ["F","G"]: continue
            var point: Vector3 = inverse*span.begin.lerp(span.end,.5)
            if absf(point.x)>16.0 or absf(point.y)>3.0 or absf(point.z)>118.0: continue
            mesh._prepare_running_lanes(span)
            mesh._prepare_rail_heads(span)
            for i in span.head_parts.size():
                var lane = span.lane_sources[i >> 1]
                var head = mesh._shift_lane(lane,Rails.RAIL_OFFSET*(-1.0 if (i & 1)==0 else 1.0))
                for piece: Vector2 in span.head_parts[i]:
                    heads.append([inverse*head.begin.lerp(head.end,piece.x),inverse*head.begin.lerp(head.end,piece.y)])
    return heads


func crossing_heads(heads: Array, at: float) -> Array[float]:
    var crossing: Array[float] = []
    for head: Array in heads:
        var a: Vector3 = head[0]
        var b: Vector3 = head[1]
        if (at-a.z)*(at-b.z)>0.0 or absf(a.z-b.z)<.001: continue
        var across := lerpf(a.x,b.x,inverse_lerp(a.z,b.z,at))
        if not crossing.any(func(x: float) -> bool: return absf(x-across)<.04):
            crossing.append(across)
    return crossing


func approach_quality(service,corridor,frame: Transform3D,join_z: float) -> Vector2:
    var spacing := 2.0
    var toward := signf(join_z)
    var left := Vector2.ZERO
    for side: float in [-1,1]:
        var previous := Vector3.ZERO
        var heading := Vector3.ZERO
        for metres: float in range(int(absf(join_z))-24,int(absf(join_z))+2,2):
            var anchor := frame*Vector3(0,0,toward*metres)
            var estimate: Vector2 = service._closest_along(corridor,anchor)
            var point: Vector3 = service._track_point(corridor,estimate.x,side)
            if previous!=Vector3.ZERO:
                var motion := point-previous
                var distance := motion.slide(Vector3.UP).length()
                if distance<spacing*.5: return Vector2(INF,INF)
                left.x = maxf(left.x,100.0*absf(motion.y)/distance)
                if heading!=Vector3.ZERO:
                    left.y = maxf(left.y,rad_to_deg(heading.slide(Vector3.UP).angle_to(motion.slide(Vector3.UP))))
                heading = motion
            previous = point
    return left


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
    var deck: Dictionary = model.boarding_geometry()
    var planned: Dictionary = city._preview_stock_deck(STATION)
    expect(deck.form=="side","two public outside platforms")
    expect(deck.has("from_coordinates") and planned.has("from_coordinates"),
        "physical slab and planner use the same sourced local XY fit")
    expect(city.public_exits(index).size()==6 and city._street_links.has(index),
        "six listed public entrances and the active station street link are retained")
    print("BERGEN access exits=",city.public_exits(index).size()," street_links=",city._street_links.size(),
        " raised_passage=",model.has_meta("public_mezzanine_height_m")," deck=",deck.edge," frame=",deck.frame)
    await physics_frame
    await physics_frame
    for z: float in [-75,-36,0,29,75]:
        for side: float in [-1,1]:
            var edge := float(deck.edge)*side
            var inside := Vector3(edge+side*.06,Passenger.PLATFORM_Y,z)
            expect(floor_at(city,world(deck,inside)),"solid coping inside at %s %s" % [side,z])
            expect(not floor_at(city,world(deck,Vector3(edge-side*.06,Passenger.PLATFORM_Y,z))),
                "no slab into the active rails at %s %s" % [side,z])
            expect(world(deck,inside).distance_to(world(planned,inside))<.002,
                "planner and physical slab agree at %s %s" % [side,z])
    var service = city.traffic
    var routes := {}
    var calls := {}
    for run_item in service._runs:
        var corridor = run_item.corridor
        if corridor.route not in ["F","FX","G"]: continue
        routes["%s:%d" % [corridor.route,corridor.index]]=corridor
        for leg: Dictionary in run_item.legs:
            if leg.kind!=service.Leg.DWELL or leg.station_id!=STATION: continue
            var name := "%s:%d:%d" % [corridor.route,corridor.index,leg.direction]
            if calls.has(name): continue
            calls[name] = true
            expect(corridor.route!="FX","lower express doesn't open its doors")
            if corridor.route!="FX": audit_berth(service,corridor,leg,deck)
    expect(calls.size()==6,"both F variants and G call in both directions")
    expect(not service.stock_path_reports().has("G:0"),"G fleet remains unchanged")
    var legacy_g = routes["G:0"]
    var largest_pair_error := 0.0
    for signed_offset: float in APPROACH_PROBES:
        var ground := pair_at(service,legacy_g,deck,signed_offset)
        for key: String in ["F:0","F:1"]:
            var f := pair_at(service,routes[key],deck,signed_offset)
            var discrepancy := maxf(f[0].distance_to(ground[0]),f[1].distance_to(ground[1]))
            largest_pair_error = maxf(largest_pair_error,discrepancy)
            expect(discrepancy<.14,key+" shares both G roads at "+str(signed_offset)+": "+str(discrepancy))
        expect(ground[0].distance_to(ground[1])>3.9,"B1/B2 keep two distinct local tracks")
    var frame: Transform3D = deck.frame
    var section: RefCounted = city.culver_local.sections.get(STATION)
    if section != null:
        var join_z := float(section.joined_m)
        var toward := signf(join_z)
        var before := frame*Vector3(.32,.08,toward*(absf(join_z)+10.0))
        var unaffected: PackedVector3Array = city.culver_local.fit_bergen(PackedVector3Array(
            [before, before+frame.basis.z*toward*4.0]))
        expect(unaffected[0].is_equal_approx(before),"uncertified approach remains unchanged before both joins")
        for key: String in ["G:0","F:0","F:1"]:
            var motion := approach_quality(service,routes[key],frame,join_z)
            expect(motion.x<5.0 and motion.y<2.8,
                "%s near-join peak grade %.2f%%, 2 m yaw %.2f deg" % [key,motion.x,motion.y])
            print("BERGEN MOTION ",key," grade/yaw ",motion)
    var heads := city_heads(city.track_mesh,frame)
    for probe: float in [-94,-40,4,50,82,102]:
        var shown := crossing_heads(heads,probe)
        expect(shown.size()==4,"two rendered local rails have four unduplicated heads at "+str(probe)+" "+str(shown))
        for rail: Vector3 in pair_at(service,legacy_g,deck,probe):
            var lateral := (frame.affine_inverse()*rail).x
            for gauge: float in [-Rails.RAIL_OFFSET,Rails.RAIL_OFFSET]:
                expect(shown.any(func(x: float) -> bool: return absf(x-lateral-gauge)<.12),
                    "rendered head matches actual running road at "+str(probe))
    var local := pair_at(service,legacy_g,deck,0)
    var express := pair_at(service,routes["FX:0"],deck,0)
    expect(minf(local[0].y,local[1].y)-maxf(express[0].y,express[1].y)>=5.0,
        "lower Bergen express tracks stay below both public roads")
    print("Bergen local merge: %d checks, %d failures, max pair delta %.4fm." %
        [checks,failures,largest_pair_error])
    city.queue_free()
    await process_frame
    quit(failures)
