extends SceneTree

const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const SHARED := ["D28","D31","D35","D39","D40"]
const LOCALS := ["D27","D29","D30","D32","D33","D34","D37","D38"]

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks+=1
    if ok: return
    failures+=1
    print("FAIL ",label)

func at_station(service: RefCounted, corridor: RefCounted, frame: Transform3D, north := 0.0) -> Array[Vector3]:
    var marker := frame*Vector3(0,0,north)
    var distance := INF
    var sample := 0
    for i in corridor.points.size():
        var point: Vector3 = corridor.points[i]
        var gap := Vector2(point.x-marker.x,point.z-marker.z).length_squared()
        if gap>=distance: continue
        distance=gap
        sample=i
    var out: Array[Vector3] = []
    for side in [-1,1]: out.append(frame.affine_inverse()*service._track_point(corridor,corridor.metres[sample],side))
    return out

func rendered_lanes(tracks: Node3D, frame: Transform3D, route: String) -> Array[float]:
    var x: Array[float] = []
    var origin := frame.origin
    var inverse := frame.affine_inverse()
    var centre := tracks._cell(Vector2(origin.x,origin.z),tracks.MERGE_CELL) as Vector2i
    for dx in range(-1,2):
        for dz in range(-1,2):
            for span in tracks._merge_grid.get(centre+Vector2i(dx,dz),[]):
                if span.route!=route: continue
                tracks._prepare_running_lanes(span)
                tracks._prepare_rail_heads(span)
                for i in span.lane_sources.size():
                    var lane = span.lane_sources[i]
                    var a: Vector3 = inverse*lane.begin
                    var b: Vector3 = inverse*lane.end
                    if signf(a.z)==signf(b.z) or absf(a.z-b.z)<.001: continue
                    var t := -a.z/(b.z-a.z)
                    if not tracks._inside_lane_part(span.lane_parts[i],t): continue
                    if not tracks._inside_lane_part(span.head_parts[2*i],t): continue
                    if not tracks._inside_lane_part(span.head_parts[2*i+1],t): continue
                    var lateral := lerpf(a.x,b.x,t)
                    if not x.any(func(n: float) -> bool: return absf(n-lateral)<.12): x.append(lateral)
    return x


func run() -> void:
    var city := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var service = city.traffic
    var corridors := {}
    for run_item in service._runs:
        var corridor = run_item.corridor
        if corridor.route in ["B","Q"] and not corridors.has(corridor.route):
            corridors[corridor.route]=corridor
    for id in SHARED+LOCALS:
        var frame: Transform3D = city.placements[city.by_id[id]]
        var express := at_station(service,corridors.B,frame)
        var local := at_station(service,corridors.Q,frame)
        var gap := INF
        for a in express:
            for b in local: gap=minf(gap,absf(a.x-b.x))
        expect(gap>=3.0 and absf(express[0].y-local[0].y)<.12,
            "%s has separate, co-level B and Q tracks, nearest lateral gap %.3f m" % [id,gap])
    for section: Array in [["D31",240.0],["D35",560.0],["D35",-215.0]]:
        var frame: Transform3D = city.placements[city.by_id[section[0]]]
        var a := at_station(service,corridors.B,frame,section[1])
        var b := at_station(service,corridors.Q,frame,section[1])
        var gap := INF
        for x in a:
            for z in b: gap=minf(gap,absf(x.x-z.x))
        expect(gap>=3.0,"%s approach %.0fm also retains B/Q lane separation (%.3f m)" % [section[0],section[1],gap])
    for id in SHARED:
        city.select_station(city.by_id[id])
        var deck: Dictionary = city._boarding_platform()
        expect(deck.form=="dual","%s boards both local and express tracks from the public platforms" % id)
        for route in ["B","Q"]:
            var tracks := rendered_lanes(city.track_mesh,deck.frame,route)
            expect(tracks.size()==2,"%s renders both %s running tracks, got %s" % [id,route,tracks])
            for x in tracks:
                var expected := 1.905 if route=="B" else 8.05
                expect(absf(absf(x)-expected)<.09,"%s %s rendered running track sits %.03fm off its model axis" % [id,route,absf(x)-expected])
        var tested := {}
        for run_item in service._runs:
            var corridor = run_item.corridor
            if corridor.route not in ["B","Q"]: continue
            for leg in run_item.legs:
                if leg.kind != service.Leg.DWELL or leg.station_id!=id: continue
                var key := "%s;%d;%d;%s" % [corridor.route,corridor.index,leg.direction,leg.call_kind]
                if tested.has(key): continue
                tested[key]=true
                var boardable := 0
                for wagon in service.CAR_COUNT:
                    var pose: Transform3D = service._physical_car_pose(corridor,leg.distance,leg.direction,leg.direction,wagon)
                    if Passenger.platform_side(pose,deck)!=0: boardable+=1
                expect(boardable>=9,"%s %s aligns at least 9 of 10 cars, got %d" % [id,key,boardable])
        expect(not tested.is_empty(),"%s retains Brighton service calls" % id)
    print("Brighton running tracks: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    await process_frame
    quit(failures)
