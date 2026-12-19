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


func run() -> void:
    Engine.max_fps=0
    var city := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var service = city.traffic
    var corridors := {}
    for run_item in service._runs:
        var corridor = run_item.corridor
        if corridor.route in ["F","G"] and not corridors.has(corridor.route):
            corridors[corridor.route]=corridor
    expect(corridors.has("F") and corridors.has("G"),"both local services still run")
    expect(String(corridors.G.profile.id)!="R211T","G fleet remains unchanged")
    for id: String in ["F25","F26"]:
        var index: int = city.by_id[id]
        city.select_station(index)
        city.body.collision_mask=1
        var model: Node3D = city.station_nodes[index]
        var platform: Dictionary = model.boarding_geometry()
        var is_island := id=="F25"
        expect(platform.form==("island" if is_island else "side"),id+" passenger deck topology")
        expect(platform.has("to_coordinates") and platform.has("from_coordinates"),id+" continuous curved boarding coordinates")
        var reference: Dictionary = city._preview_stock_deck(id)
        expect(reference.form==platform.form and absf(float(reference.edge)-float(platform.edge))<.001,
            id+" physical platform and preflight agree")
        await physics_frame
        await physics_frame
        for z: float in [-72,-30,18,70]:
            for side: float in [-1,1]:
                var inward := -side if is_island else side
                var edge := side*float(platform.edge)
                var into := Vector3(edge+inward*.05,Station.PLATFORM_Y,z)
                var outside := Vector3(edge-inward*.05,Station.PLATFORM_Y,z)
                expect(has_floor(city,platform,into),id+" solid surface inside coping %s %s" % [side,z])
                expect(not has_floor(city,platform,outside),id+" rail side has no slab overhang %s %s" % [side,z])
        for direction: int in [-1,1]:
            for z: float in [-75.0,-32.0,0.0,32.0,75.0]:
                var g := road_center(service,corridors.G,platform,direction,z)
                var f := road_center(service,corridors.F,platform,direction,z)
                expect(g.distance_to(f)<.18,id+" shared F/G rail, direction %s at %s m" % [direction,z])
        for route: String in ["F","G"]:
            for direction: int in [-1,1]:
                berth_audit(city,corridors[route],id,direction,platform)
        var mouth: Vector3 = model.transfer_landing()
        expect(mouth.is_finite(),id+" retains a public connection out of its platform kit")
        if mouth.is_finite() and model.has_meta("public_mezzanine_height_m"):
            var z := Station.passage_z(id)
            var high := float(model.get_meta("public_mezzanine_height_m"))
            var stairs := PackedFloat32Array([0.0] if is_island else [-4.9825,4.9825])
            for x: float in stairs:
                var foot := Vector3(x,Station.PLATFORM_Y+.024,z+Station.HALL_HALF+Station.RUN+.92)
                city.body.global_position = world(foot,platform)
                city.body.velocity = Vector3.ZERO
                await physics_frame
                await physics_frame
                var path: Array[Vector3] = [Vector3(x,high+.022,z+.28),Vector3(9.86,high+.022,z),
                    (platform.to_coordinates as Callable).call(model.to_global(mouth))+Vector3(-.14,.022,0)]
                for point: Vector3 in path:
                    var reached := await walk_to(city,world(point,platform))
                    expect(reached,id+" physical platform staircase from x=%s to %s (got %s)" % [x,point,
                        Passenger.platform_coordinates(city.body.global_position,platform)])
                    if not reached: break
    print("Culver F25/F26 public platforms: %d checks, %d failures." % [checked,failed])
    city.queue_free()
    await process_frame
    await process_frame
    quit(0 if failed==0 else 1)


func world(flat: Vector3, platform: Dictionary) -> Vector3:
    var bend: Callable = platform.get("from_coordinates",Callable())
    if bend.is_valid(): return bend.call(flat)
    return (platform.frame as Transform3D)*flat


func has_floor(city: Node3D, platform: Dictionary, flat: Vector3) -> bool:
    var at := world(flat,platform)
    var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.22,at-Vector3.UP*.29,1,[city.body.get_rid()])
    return not city.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func road_center(service,corridor,platform: Dictionary,direction: int,z: float) -> Vector3:
    var middle := world(Vector3(0,0,z),platform)
    var closest: Vector2 = service._closest_along(corridor,middle)
    return service._track_point(corridor,closest.x,float(direction))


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


func berth_audit(city: Node3D,corridor,id: String,direction: int,platform: Dictionary) -> void:
    var service = city.traffic
    var run_item = null
    for row in service._runs:
        if row.corridor==corridor:
            run_item = row
            break
    for leg: Dictionary in run_item.legs:
        if leg.kind!=service.Leg.DWELL or leg.station_id!=id or leg.direction!=direction: continue
        var center: float = float(leg.distance)-direction*corridor.half_body_centres
        var road: float = service._physical_side(corridor,direction)
        var legacy: Array[Transform3D] = service._physical_car_poses(corridor,float(leg.distance),direction,road)
        var legacy_bays := 0
        for pose in legacy:
            var side := Passenger.platform_side(pose,platform,String(corridor.profile.id))
            legacy_bays += Passenger.platform_door_slots(pose,side,platform,String(corridor.profile.id)).size()
        var candidate := Stock.get_profile("R211T" if corridor.route=="G" else "R160B")
        var count := int(candidate.consist_count)
        var candidate_bays := 0
        var failing_bays := PackedStringArray()
        var sides := {}
        for i in count:
            var chain: float = center+direction*(float(count-1)*.5-i)*float(candidate.car_pitch)
            var a: Vector3 = service._track_point(corridor,chain-float(candidate.half_truck_span),road)
            var b: Vector3 = service._track_point(corridor,chain+float(candidate.half_truck_span),road)
            var forward := (b-a).normalized()*direction
            var right := forward.cross(Vector3.UP).normalized()
            var pose := Transform3D(Basis(right,right.cross(forward),-forward),(a+b)*.5)
            var position := Passenger.platform_coordinates(pose.origin,platform)
            var across := right.dot(Passenger._platform_basis(position.z,platform).x)
            var side := int(signf(position.x*across))*(-1 if platform.form=="island" else 1)
            sides[side]=true
            for z: float in Stock.door_slots(candidate.id,Stock.car_kind(candidate.id,i),Stock.cab_reversed(candidate.id,i),side):
                var clear := true
                var range := Vector2(INF,-INF)
                for jamb: float in [-1,0,1]:
                    var at := z+jamb*float(candidate.door_half_width)
                    if not Passenger.doorway_landing(pose,side,at,platform,candidate.id).is_finite():
                        clear = false
                    var sill := Passenger.platform_coordinates(
                        pose*Vector3(side*float(candidate.threshold_x),float(candidate.floor_y),at),platform)
                    var gap := (absf(sill.x)-float(platform.edge))*(1.0 if platform.form=="island" else -1.0)
                    range = Vector2(minf(range.x,gap),maxf(range.y,gap))
                if clear:
                    candidate_bays += 1
                else:
                    failing_bays.append("car%d %.2f [%.3f,%.3f]" % [i+1,z,range.x,range.y])
        print("BERTH ",id," ",corridor.route," ",direction," legacy=",legacy_bays,"/",
            legacy.size()*3," ",candidate.id,"=",candidate_bays,"/",count*4," open_flanks=",sides.size(),
            " gaps_at_failed_bays_m=",failing_bays)
        expect(legacy_bays>=legacy.size()*2,id+" existing stock retains at least two usable doors per car on average")
        return
    expect(false,id+" retains "+String(corridor.route)+" call in direction "+str(direction))
