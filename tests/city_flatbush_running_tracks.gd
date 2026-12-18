extends SceneTree

const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const REFERENCE := "res://docs/references/mta-bergen-track-axes.json"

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
                if span.route not in ["2","3","4","5","B","Q"]: continue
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

func grade_limit(corridor: RefCounted, start: Vector3, end: Vector3) -> float:
    var grade := 0.0
    for i in range(1,corridor.points.size()):
        var a: Vector3 = corridor.points[i-1]
        var b: Vector3 = corridor.points[i]
        if a.z<start.z or a.z>end.z: continue
        var run := Vector2(a.x-b.x,a.z-b.z).length()
        if run<.25: continue
        grade=maxf(grade,absf(a.y-b.y)/run)
    return grade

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

func run() -> void:
    var city := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var reference: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REFERENCE))
    var corridors := {}
    for run_item in city.traffic._runs:
        var corridor = run_item.corridor
        var key := "%s:%d" % [corridor.route,corridor.index]
        corridors[key] = corridor
    var frames := {}
    for id in ["235","236","237","238","D24"]:
        frames[id] = city.placements[city.by_id[id]]
    for id in ["235","236","237","238"]:
        var local := cross_section(city.traffic,corridors["2:0"],frames[id])
        var express := cross_section(city.traffic,corridors["4:0"],frames[id])
        var expected_local := float(reference.stations[id].local.track_spacing_m)
        var expected_express := float(reference.stations[id].express.track_spacing_m)
        expect(absf(width(local)-expected_local)<.5,"%s local width %.3f m; MTA XY %.3f m" % [id,width(local),expected_local])
        expect(absf(width(express)-expected_express)<.5,"%s express width %.3f m; MTA XY %.3f m" % [id,width(express),expected_express])
        expect(shared(local,cross_section(city.traffic,corridors["3:0"],frames[id])),"%s 2 and 3 share local rails" % id)
        expect(shared(local,cross_section(city.traffic,corridors["4:1"],frames[id])),"%s overnight 4 shares local rails" % id)
        expect(shared(express,cross_section(city.traffic,corridors["5:0"],frames[id])),"%s 4/5 share their own express rails" % id)
        var level_gap := midpoint(local).y-midpoint(express).y
        if id in ["235","236"]:
            expect(absf(level_gap)<.10,"%s IRT local/express tracks share a level (gap %.3f)" % [id,level_gap])
        else:
            expect(level_gap>=5.0,"%s IRT locals clear the stacked express tracks (gap %.3f)" % [id,level_gap])
        var lanes := mesh_lanes(city.track_mesh,frames[id])
        var want := 6 if id in ["236","237"] else 4
        expect(lanes.filter(func(lane: Vector2) -> bool: return absf(lane.x)<15.0).size()==want,
            "%s has %d pairs-of-rail cross sections near the centre, got %s" % [id,want,lanes])
        for at: Vector3 in local+express:
            expect(lanes.any(func(lane: Vector2) -> bool: return lane.distance_to(Vector2(at.x,at.y))<.13),
                "%s wheels have rendered running rails at %s" % [id,at])
    for id in ["236","237"]:
        var local := cross_section(city.traffic,corridors["2:0"],frames[id])
        var brighton := cross_section(city.traffic,corridors["B:0"],frames[id])
        var q := cross_section(city.traffic,corridors["Q:0"],frames[id])
        expect(shared(brighton,q),"%s Brighton B and Q share their own rails" % id)
        var gap := midpoint(local).y-midpoint(brighton).y
        expect(gap>4.5,"%s Brighton clears the passenger-local level (gap %.3f)" % [id,gap])
    for key in ["2:0","3:0","4:0","4:1","5:0","B:0","Q:0"]:
        var grade := grade_limit(corridors[key],frames["235"].origin,frames["238"].origin)
        expect(grade<.073,"%s approach has no sharp vertical seam (grade %.2f%%)" % [key,100.0*grade])
    check_boarding(city,"235",["2:0","3:0","4:0","4:1","5:0","5:1"])
    for id in ["236","237","238"]: check_boarding(city,id,["2:0","3:0","4:1"])
    print("Flatbush rail and platform checks: %d; failures: %d." % [_checks,_failures])
    city.queue_free()
    await process_frame
    quit(_failures)
