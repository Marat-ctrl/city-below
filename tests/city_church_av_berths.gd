extends SceneTree

const Kit := preload("res://scripts/manhattan/station_kit.gd")
const Rail := preload("res://scripts/manhattan/network_tracks.gd")
const City := preload("res://scenes/city_preview.tscn")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Service := preload("res://scripts/manhattan/network_service.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const Street := preload("res://scripts/manhattan/street_builder.gd")
const STATION := "F27"

var failures := PackedStringArray()
var largest_walk_step := 0.0
var railheads := {}


func _initialize() -> void: run.call_deferred()


func expect(is_valid: bool, label: String) -> void:
    if not is_valid: failures.append(label)


func run() -> void:
    Engine.max_fps = 0
    var city := City.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var ix: int = city.by_id[STATION]
    city.select_station(ix)
    var model: Node3D = city.station_nodes[ix]
    var deck: Dictionary = model.boarding_geometry()
    var spans: Array = deck.get("platform_spans",[])
    expect(spans.size()==2 and deck.has("from_coordinates"),"Church Av has two curved physical islands")
    expect(city._preview_stock_deck(STATION).get("platform_spans",[])==spans,"stock fit uses the built slab")
    var entries: Array[Dictionary] = Street.options(city,ix)
    var lift_count := 0
    for entry: Dictionary in entries:
        lift_count += int(entry.kind=="Elevator")
    expect(entries.size()==7 and lift_count==1,"six public stairs and the street elevator remain")
    if spans.size()==2:
        for i in spans.size():
            var span: Vector2 = spans[i]
            var middle: float = .5*(span.x+span.y)
            var flat := Vector3(middle,1.10,0)
            var world: Vector3 = deck.from_coordinates.call(flat)
            expect(Passenger.is_on_platform(world,deck),"island %d has a walkable centre" % i)
    var service = city.traffic
    var evaluated := {}
    var swept := {}
    cache_heads(city.track_mesh,deck.frame.origin)
    for trip in service._runs:
        var road = trip.corridor
        if road.route not in ["F","FX","G"]: continue
        if road.route=="G":
            expect(not road.turnouts_by_station.has(STATION),"the Church Av relay remains unbound")
            expect(road.profile.id==Stock.LEGACY,"the G live fleet is unchanged")
        for leg: Dictionary in trip.legs:
            if leg.kind!=service.Leg.DWELL: continue
            if road.route=="FX":
                expect(leg.station_id not in ["F25","F26"],"FX does not add a stop north of Church Av")
            if leg.station_id!=STATION: continue
            var heading: int = leg.direction
            var key := "%s:%d" % [road.route,heading]
            if evaluated.has(key): continue
            evaluated[key] = true
            var side: float = service._physical_side(road,heading)
            var prior: Array[Transform3D] = service._physical_car_poses(road,leg.distance,heading,side)
            var bays := 0
            for pose: Transform3D in prior:
                bays += maxi(Passenger.platform_door_slots(pose,-1,deck).size(),
                    Passenger.platform_door_slots(pose,1,deck).size())
            expect(bays==30,key+" provides all 30 legacy door bays, measured "+str(bays))
            var candidate := Service.Corridor.new()
            candidate.route = road.route
            candidate.points = road.points
            candidate.metres = road.metres
            candidate.track_rights = road.track_rights
            candidate.track_widths = road.track_widths
            candidate.hidden_spans = road.hidden_spans
            var asset := "R211T" if road.route=="G" else "R160B"
            candidate.set_stock(asset)
            var centre: float = float(leg.distance)-heading*float(road.half_body_centres)
            var poses: Array[Transform3D] = service._physical_car_poses(candidate,
                centre+heading*candidate.half_body_centres,heading,side)
            var concerns := Passenger.platform_service_issues(poses,deck,asset)
            print("F27 ",key," ",asset," with rail ",service._rail_covers(candidate,centre),": ",concerns)
            expect(concerns.is_empty(),key+" passes strict native door and shell checks")
            expect(service._rail_covers(candidate,centre),key+" has rail beneath the complete candidate")
            if spans.size()==2:
                swept[key] = inspect_rail(city,service,road,candidate,side,centre,deck)

    for key in ["F:-1","F:1","FX:-1","FX:1","G:-1","G:1"]:
        expect(evaluated.has(key),"has actual "+key+" call")
    print("F27 native sweeps: ",JSON.stringify(swept))
    if spans.size()==2:
        await street_access(city,ix,model,spans,entries)
    for failure in failures: print("FAIL ",failure)
    print("Church Av: ",failures.size()," failures, called ",evaluated.keys())
    city.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)


func xz(point: Vector3) -> Vector2:
    return Vector2(point.x,point.z)


func cell(point: Vector3) -> Vector2i:
    return Vector2i(floori(point.x/12.0),floori(point.z/12.0))


func cache_heads(mesh: Node3D, station: Vector3) -> void:
    for bucket: Array in mesh._render_grid.values():
        for span in bucket:
            if xz(span.begin.lerp(span.end,.5)).distance_to(xz(station))>172.0: continue
            mesh._prepare_running_lanes(span)
            mesh._prepare_rail_heads(span)
            for i in span.head_parts.size():
                var lane = span.lane_sources[i >> 1]
                var head = mesh._shift_lane(lane,Rail.RAIL_OFFSET*(-1 if i%2==0 else 1))
                for part: Vector2 in span.head_parts[i]:
                    var a: Vector3 = head.begin.lerp(head.end,part.x)
                    var b: Vector3 = head.begin.lerp(head.end,part.y)
                    var key := cell(a.lerp(b,.5))
                    if not railheads.has(key): railheads[key] = []
                    railheads[key].append([a,b])


func railhead_gap(point: Vector3) -> float:
    var key := cell(point)
    var nearest := INF
    for dx in range(-1,2):
        for dz in range(-1,2):
            for segment: Array in railheads.get(key+Vector2i(dx,dz),[]):
                nearest = minf(nearest,point.distance_to(
                    Geometry3D.get_closest_point_to_segment(point,segment[0],segment[1])))
    return nearest


func inspect_rail(city: Node3D, service: RefCounted, road: RefCounted,candidate: RefCounted,
        side: float, centre: float, deck: Dictionary) -> Dictionary:
    var rails = city.church_av.deck
    var inverse: Transform3D = rails.frame.affine_inverse()
    var alignment := 0.0
    var head_gap := 0.0
    var shell_hits := 0
    var old_shell_hits := 0
    var max_heading := 0.0
    var last := Vector2.ZERO
    var direction := Vector2.ZERO
    for offset in range(-148,149,2):
        var at := centre+float(offset)
        if at<1.0 or at>float(road.metres[-1])-1.0: continue
        var here: Vector3 = service._track_point(road,at,side)
        var local := inverse*here
        var step := xz(here)-last
        if not direction.is_zero_approx():
            max_heading = maxf(max_heading,absf(rad_to_deg(direction.angle_to(step))))
        direction = Vector2.ZERO if last.is_zero_approx() else step
        last = xz(here)
        var old_pose: Transform3D = service._pose(road,at,1,side)
        var candidate_pose: Transform3D = service._pose(candidate,at,1,side)
        old_shell_hits += int(not Passenger._shell_clears_platform(old_pose,deck,road.profile))
        shell_hits += int(not Passenger._shell_clears_platform(candidate_pose,deck,candidate.profile))
        if absf(local.z)>86.0: continue
        var pair: Vector2 = rails.pair_at(local.z,road.route=="FX")
        alignment = maxf(alignment,absf(absf(local.x-pair.x)-pair.y))
        var previous: Vector3 = service._track_point(road,at-.35,side)
        var following: Vector3 = service._track_point(road,at+.35,side)
        var right := (following-previous).cross(Vector3.UP).normalized()*Rail.RAIL_OFFSET
        head_gap = maxf(head_gap,maxf(railhead_gap(here+right),railhead_gap(here-right)))
    expect(alignment<.20,"%s lane %d follows the public road inside both islands: %.3fm" % [road.route,int(side),alignment])
    expect(head_gap<.15,"%s lane %d follows rendered railheads: %.3fm" % [road.route,int(side),head_gap])
    expect(old_shell_hits==0,"%s lane %d legacy moving shells clear the islands: %d" % [road.route,int(side),old_shell_hits])
    expect(shell_hits==0,"%s lane %d candidate moving shells clear the islands: %d" % [road.route,int(side),shell_hits])
    expect(max_heading<7.0,"%s lane %d rail heading step %.2f°/2m" % [road.route,int(side),max_heading])
    return {"xy_error_m":alignment,"rendered_rail_gap_m":head_gap,"legacy_shell_hits":old_shell_hits,
        "candidate_shell_hits":shell_hits,"heading_deg_per_2m":max_heading}


func street_access(city: Node3D, ix: int, station: Node3D, spans: Array,
        entries: Array[Dictionary]) -> void:
    city.train_draw.clear()
    var ready: Array[Dictionary] = []
    for entry: Dictionary in entries:
        var id := String(entry.id)
        if not city._load_nearby_mouth(ix,id): continue
        for mouth: Node3D in city._street_links.values():
            if mouth.get_meta("official_id","")!=id: continue
            ready.append(entry)
            expect(xz(mouth.street_position()).distance_to(xz(entry.point))<.035,id+" retains its public point")
            break
    print("F27 physical public mouths: ",ready.map(func(entry: Dictionary): return [entry.id,entry.kind]))
    expect(ready.size()==entries.size(),"every official street stair and lift keeps a generated access path")
    var stairs := ready.filter(func(entry: Dictionary) -> bool: return entry.kind=="Stair")
    if stairs.is_empty(): return
    city._choose_street_path(stairs[0])
    var link: Node3D = city.street_entrance
    if not is_instance_valid(link):
        expect(false,"selected stair activates")
        return
    var from_coordinates: Callable = station.boarding_geometry().from_coordinates
    var church = city.church_av.deck
    var landing: Vector3 = church.landing(Kit.PLATFORM_Y+Kit.LANDING_RISE)
    var upper: float = station.get_meta("public_mezzanine_height_m",0.0)
    var hall_z := landing.z
    var east: float = church.outer_margin(1)-.37
    var walkway: PackedVector3Array = [from_coordinates.call(Vector3(east-.19,upper+.026,hall_z)),
        from_coordinates.call(landing+Vector3.UP*.026)]
    var path: PackedVector3Array = link.walk_points()
    var sidewalk: Vector3 = link.street_position()+link.street_out()*1.7
    for i in spans.size():
        var span: Vector2 = spans[i]
        var middle := (span.x+span.y)*.5
        var waypoints: PackedVector3Array = [
            from_coordinates.call(Vector3(middle,Kit.PLATFORM_Y+.027,hall_z+Kit.HALL_HALF+Kit.RUN+.95)),
            from_coordinates.call(Vector3(middle,upper+.026,hall_z+.28))]
        waypoints.append_array(walkway)
        waypoints.append_array(path)
        waypoints.append(sidewalk)
        city.body.global_position = waypoints[0]
        city.body.velocity = Vector3.ZERO
        city.body.reset_physics_interpolation()
        await physics_frame
        await physics_frame
        for point in waypoints:
            if await walk_to(city,point): continue
            expect(false,"island %d path blocked at %s" % [i,point])
            return
        expect(city.street_active,"island %d reaches the sidewalk at a public street stairs" % i)
        for j in range(waypoints.size()-2,-1,-1):
            if await walk_to(city,waypoints[j]): continue
            expect(false,"island %d return path blocked at %s" % [i,waypoints[j]])
            return
        expect(city.body.is_on_floor() and not city.street_active,"island %d returns to its physical platform" % i)
    for i in range(1,stairs.size()):
        await street_stair(city,stairs[i])
    var lifts := ready.filter(func(entry: Dictionary) -> bool: return entry.kind=="Elevator")
    if not lifts.is_empty():
        await street_lift(city,lifts[0])
    expect(largest_walk_step<.23,"continuous walkway, stairs and lift movement")
    print("F27 maximum physical walk displacement: %.3fm/frame" % largest_walk_step)


func street_stair(city: Node3D, entry: Dictionary) -> void:
    city._choose_street_path(entry)
    var link: Node3D = city.street_entrance
    if not is_instance_valid(link) or link.get_meta("official_id","")!=entry.id:
        expect(false,"selected stair activates "+String(entry.id))
        return
    var path: PackedVector3Array = link.walk_points()
    var start: Vector3 = link.station_position()-link.station_out()*.40+Vector3.UP*.026
    var sidewalk: Vector3 = link.street_position()+link.street_out()*1.7
    city.body.global_position = start
    city.body.velocity = Vector3.ZERO
    city.body.reset_physics_interpolation()
    await physics_frame
    await physics_frame
    for point in path:
        if await walk_to(city,point): continue
        expect(false,"stair outward route "+String(entry.id))
        return
    if not await walk_to(city,sidewalk) or not city.street_active:
        expect(false,"street side of "+String(entry.id))
        return
    for i in range(path.size()-1,-1,-1):
        if await walk_to(city,path[i]): continue
        expect(false,"stair return route "+String(entry.id))
        return
    expect(await walk_to(city,start) and not city.street_active,"stair round trip "+String(entry.id))


func street_lift(city: Node3D, entry: Dictionary) -> void:
    city._choose_street_path(entry)
    var link: Node3D = city.street_entrance
    if not is_instance_valid(link) or link.get_meta("official_id","")!=entry.id:
        expect(false,"street lift activates")
        return
    var path: PackedVector3Array = link.walk_points()
    var street: Vector3 = link.street_position()+link.street_out()*1.5
    var hall: Vector3 = path[-3]-link.street_out()*1.5
    var height := street.y-hall.y
    expect(height>1.0,"street lift bridges distinct levels")
    city.body.global_position = street+Vector3.UP*.026
    city.body.velocity = Vector3.ZERO
    city.body.reset_physics_interpolation()
    city._enable_city_street()
    await physics_frame
    await physics_frame
    expect(await walk_to(city,hall,420) and not city.street_active,"street lift descends to its lower landing")
    expect(await walk_to(city,street,420) and city.street_active,"street lift returns to the sidewalk")



func walk_to(city: Node3D, target: Vector3, lift_ticks := 0) -> bool:
    var ticks := ceili((city.body.global_position-target).slide(Vector3.UP).length()*26.0)+110+lift_ticks
    for _step in ticks:
        var movement: Vector3 = (target-city.body.global_position).slide(Vector3.UP)
        if movement.length()<.13 and absf(city.body.global_position.y-target.y)<.22: return true
        if movement.length()>.02:
            city.body.rotation.y = atan2(-movement.x,-movement.z)
        await physics_frame
        var before: Vector3 = city.body.global_position
        city.walk_step(1.0/60,Vector2(0,-1),false)
        largest_walk_step = maxf(largest_walk_step,before.distance_to(city.body.global_position))
    print("F27 walk stalled: ",city.body.global_position," -> ",target)
    var station: Node3D = city.station_nodes[city.by_id[STATION]]
    print("F27 local ",station.to_local(city.body.global_position)," -> ",station.to_local(target))
    for i in city.body.get_slide_collision_count():
        var hit: KinematicCollision3D = city.body.get_slide_collision(i)
        var collider := hit.get_collider() as CollisionObject3D
        if not is_instance_valid(collider): continue
        var shape_index := hit.get_collider_shape_index()
        var owner := collider.shape_find_owner(shape_index)
        var shape := collider.shape_owner_get_owner(owner) as CollisionShape3D
        print("F27 stopped by ",collider.name," ",station.to_local(shape.global_position)," ",shape.shape.get("size")," normal ",hit.get_normal())
    return false
