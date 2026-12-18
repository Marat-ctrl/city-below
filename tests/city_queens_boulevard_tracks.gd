extends SceneTree

const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
var _checks := 0
var _failures := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, label: String) -> void:
    _checks += 1
    if not ok:
        _failures += 1
        print("FAIL ",label)

func cross_section(traffic: RefCounted, corridor: RefCounted, frame: Transform3D) -> Array[Vector3]:
    var inverse := frame.affine_inverse()
    var chain := INF
    var closest := INF
    for i in range(1,corridor.points.size()):
        var a: Vector3 = inverse*corridor.points[i-1]
        var b: Vector3 = inverse*corridor.points[i]
        if a.z*b.z > 0.0 or absf(a.z-b.z)<.001: continue
        var t := -a.z/(b.z-a.z)
        var x := absf(lerpf(a.x,b.x,t))
        if x >= closest: continue
        closest = x
        chain = lerpf(corridor.metres[i-1],corridor.metres[i],t)
    if is_inf(chain): return []
    var feet: Array[Vector3] = []
    for side in [-1,1]: feet.append(inverse*traffic._track_point(corridor,chain,side))
    return feet

func mesh_lanes(rails: Node3D, frame: Transform3D) -> Array[Vector2]:
    var lanes: Array[Vector2] = []
    var centre: Vector2i = rails._cell(Vector2(frame.origin.x,frame.origin.z),rails.MERGE_CELL)
    var inverse := frame.affine_inverse()
    for dx in range(-1,2):
        for dz in range(-1,2):
            for span in rails._merge_grid.get(centre+Vector2i(dx,dz),[]):
                if span.route not in ["E","F","FX","M","R"]: continue
                rails._prepare_running_lanes(span)
                rails._prepare_rail_heads(span)
                for i in span.lane_sources.size():
                    var a: Vector3 = inverse*span.lane_sources[i].begin
                    var b: Vector3 = inverse*span.lane_sources[i].end
                    if a.z*b.z>0 or absf(a.z-b.z)<.001: continue
                    var t := -a.z/(b.z-a.z)
                    if not rails._inside_lane_part(span.lane_parts[i],t): continue
                    if not rails._inside_lane_part(span.head_parts[2*i],t): continue
                    if not rails._inside_lane_part(span.head_parts[2*i+1],t): continue
                    var at := a.lerp(b,t)
                    var transverse := Vector2(at.x,at.y)
                    if not lanes.any(func(other: Vector2) -> bool: return other.distance_to(transverse)<.15):
                        lanes.append(transverse)
    return lanes

func width(lanes: Array[Vector3]) -> float:
    return absf(lanes[0].x-lanes[1].x) if lanes.size()==2 else -INF

func midpoint(lanes: Array[Vector3]) -> Vector3:
    return (lanes[0]+lanes[1])*.5 if lanes.size()==2 else Vector3.INF

func shared(a: Array[Vector3], b: Array[Vector3]) -> bool:
    if a.size()!=2 or b.size()!=2: return false
    var direct := maxf(a[0].distance_to(b[0]),a[1].distance_to(b[1]))
    var reverse := maxf(a[0].distance_to(b[1]),a[1].distance_to(b[0]))
    return minf(direct,reverse)<.13

const SITES := ["G14","G13","G12","G11"]

func check_boarding(city: Node3D, id: String, allowed: Array) -> void:
    city.select_station(city.by_id[id])
    var deck: Dictionary = city._boarding_platform()
    var has_calls := {}
    for run_item in city.traffic._runs:
        var corridor = run_item.corridor
        var key := "%s:%d" % [corridor.route,corridor.index]
        for leg in run_item.legs:
            if leg.kind!=city.traffic.Leg.DWELL or leg.station_id!=id or not allowed.has(key): continue
            var call := "%s:%d" % [key,leg.direction]
            if has_calls.has(call): continue
            has_calls[call]=true
            var boardable := 0
            for car in city.traffic.CAR_COUNT:
                var pose: Transform3D = city.traffic._physical_car_pose(corridor,leg.distance,leg.direction,leg.direction,car)
                if Passenger.platform_side(pose,deck)!=0: boardable+=1
            expect(boardable>=9,"%s %s has %d/10 cars aligned with platforms" % [id,call,boardable])
    expect(has_calls.size()==2*allowed.size(),"%s all %d two-way route patterns retain platform calls" % [id,allowed.size()])

func grade_window(corridor: RefCounted, west: Vector3, east: Vector3) -> float:
    var area := Rect2(Vector2(west.x,west.z),Vector2.ZERO).expand(Vector2(east.x,east.z)).grow(195.0)
    var worst := 0.0
    var apex := Vector3.ZERO
    for i in range(1,corridor.points.size()):
        var a: Vector3 = corridor.points[i-1]
        var b: Vector3 = corridor.points[i]
        if not area.has_point(Vector2(a.x,a.z)): continue
        var distance := Vector2(a.x-b.x,a.z-b.z).length()
        if distance<=.25: continue
        var grade := absf(a.y-b.y)/distance
        if grade>worst:
            worst = grade
            apex = a
    if worst>.073: print("Unresolved grade for ",corridor.route,"/",corridor.variant," at ",apex)
    return worst

func check_floors(city: Node3D, id: String, lanes: Array[Vector3]) -> void:
    city.select_station(city.by_id[id])
    var model: Node3D = city.station_nodes[city.current_index]
    var space := root.world_3d.direct_space_state
    await physics_frame
    await physics_frame
    for lane: Vector3 in lanes:
        for sigma: float in [-1.0,1.0]:
            var a: Vector3 = model.to_global(Vector3(lane.x+sigma*1.04,1.53,-103.7))
            var b: Vector3 = model.to_global(Vector3(lane.x+sigma*1.04,1.53,103.7))
            var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1,[city.body.get_rid()]))
            expect(hit.is_empty(),"%s platform, tunnels and mezzanine are clear of the car body at %.2f" % [id,lane.x])
    var deck: Dictionary = city._boarding_platform()
    var x := (float(deck.edge)+float(deck.outer))*.5
    for side: float in [-1.0,1.0]:
        var at: Vector3 = model.to_global(Vector3(x*side,Passenger.PLATFORM_Y,7.20))
        var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
            at+Vector3.UP*.15,at-Vector3.UP*.15,1,[city.body.get_rid()]))
        expect(not hit.is_empty() and absf(float(hit.position.y)-at.y)<.055,
            "%s both public platforms have a solid floor at the boarding datum" % id)

func run() -> void:
    var city := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var corridors := {}
    var evidence: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mta_queens_boulevard_tracks.json"))
    for run_item in city.traffic._runs:
        var corridor = run_item.corridor
        corridors["%s:%d" % [corridor.route,corridor.index]] = corridor
    for id in SITES:
        var frame: Transform3D = city.placements[city.by_id[id]]
        var local := cross_section(city.traffic,corridors["R:0"],frame)
        var express := cross_section(city.traffic,corridors["E:0"],frame)
        var drawn := mesh_lanes(city.track_mesh,frame)
        print(id," L=",local," E=",express," beams=",drawn)
        expect(not shared(local,express),"%s separates local and express wheel paths" % id)
        expect(shared(local,cross_section(city.traffic,corridors["M:0"],frame)),
            "%s M/R share the actual public local tracks" % id)
        expect(shared(local,cross_section(city.traffic,corridors["F:1"],frame)),
            "%s modeled nighttime F shares the M/R local pair" % id)
        for key in ["E:1","F:0","FX:0"]:
            expect(shared(express,cross_section(city.traffic,corridors[key],frame)),
                "%s %s uses the same express tracks as E:0" % [id,key])
        expect(drawn.filter(func(at: Vector2) -> bool: return absf(at.x)<28.0).size()==4,
            "%s draws all 4 physical tracks once" % id)
        expect(absf(width(local)-2.0*float(evidence.stations[id].local_half_spacing_m))<.32,
            "%s local lanes have the native MTA separation" % id)
        expect(absf(width(express)-2.0*float(evidence.stations[id].express_half_spacing_m))<.32,
            "%s express lanes have the native MTA separation" % id)
        expect(absf(midpoint(local).y-midpoint(express).y)<.12,
            "%s shares one public rail deck instead of spawning phantom express levels" % id)
        for lane: Vector3 in local+express:
            expect(drawn.any(func(at: Vector2) -> bool: return at.distance_to(Vector2(lane.x,lane.y))<.14),
                "%s measured wheel path lands on a rendered pair of railheads: %s" % [id,lane])
        await check_floors(city,id,local+express)

    city.select_station(city.by_id["G14"])
    expect(city._boarding_platform().form=="dual","Roosevelt Av has two public express/local island platforms")
    check_boarding(city,"G14",["E:0","E:1","F:0","F:1","FX:0","M:0","R:0"])
    for id in ["G13","G12","G11"]: check_boarding(city,id,["F:1","M:0","R:0"])
    var north: Vector3 = city.placements[city.by_id["G14"]].origin
    var south: Vector3 = city.placements[city.by_id["G11"]].origin
    for key in ["E:0","E:1","F:0","F:1","FX:0","M:0","R:0"]:
        var grade := grade_window(corridors[key],north,south)
        print(key," maximum modeled grade ",snappedf(grade*100.0,.01),"%")
        expect(grade<.073,"%s changes elevation without a sharp approach seam" % key)
    print("Queens Boulevard checks: %d; failures: %d." % [_checks,_failures])
    quit(_failures)
