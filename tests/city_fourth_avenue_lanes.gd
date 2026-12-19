extends SceneTree

const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Fourth := preload("res://scripts/manhattan/fourth_avenue_tracks.gd")
const EXPRESS := ["R31","R36","R41"]
const LOCAL := ["R32","R33","R34","R35","R39","R40"]
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks+=1
    if ok: return
    failures+=1
    print("FAIL ",label)

func lane_midpoint(service: RefCounted, corridor: RefCounted, frame: Transform3D) -> Vector2:
    var near := INF
    var at := 0
    for i in corridor.points.size():
        var p: Vector3 = corridor.points[i]
        var d := Vector2(p.x-frame.origin.x,p.z-frame.origin.z).length_squared()
        if d>=near: continue
        at=i
        near=d
    var local := frame.affine_inverse()
    var a: Vector3 = local*service._track_point(corridor,corridor.metres[at],-1)
    var b: Vector3 = local*service._track_point(corridor,corridor.metres[at],1)
    return Vector2(absf(a.x-b.x)*.5,(a.y+b.y)*.5)

func render_count(rail: Node3D, frame: Transform3D) -> int:
    var centre := frame.origin
    var cell := rail._cell(Vector2(centre.x,centre.z),rail.MERGE_CELL) as Vector2i
    var inverse := frame.affine_inverse()
    var x: Array[float] = []
    for dx in range(-1,2):
        for dz in range(-1,2):
            for span in rail._merge_grid.get(cell+Vector2i(dx,dz),[]):
                if span.route not in ["D","N","R"]: continue
                rail._prepare_running_lanes(span)
                rail._prepare_rail_heads(span)
                for i in span.lane_sources.size():
                    var a: Vector3 = inverse*span.lane_sources[i].begin
                    var b: Vector3 = inverse*span.lane_sources[i].end
                    if signf(a.z)==signf(b.z) or absf(a.z-b.z)<.001: continue
                    var t := -a.z/(b.z-a.z)
                    if not rail._inside_lane_part(span.lane_parts[i],t): continue
                    if not rail._inside_lane_part(span.head_parts[2*i],t): continue
                    if not rail._inside_lane_part(span.head_parts[2*i+1],t): continue
                    var lateral := lerpf(a.x,b.x,t)
                    if not x.any(func(mark: float) -> bool: return absf(mark-lateral)<.12): x.append(lateral)
    return x.size()

func run() -> void:
    var city := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var archive: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Fourth.ARCHIVE))
    var atlantic: Array = archive.sections.R31.coordinates
    var south: Array = archive.sections.R36.coordinates
    for line in city.lines:
        if line.id not in Fourth.ROUTES: continue
        for i in line.paths.size():
            expect(atlantic[48] in line.paths[i] and atlantic[255] in line.paths[i],
                "%s variant %d follows the shared public-track centreline through the entire northern section" % [line.id,i])
            if line.id!="D":
                expect(south[102] in line.paths[i],"%s variant %d still follows the separate pair toward 59 St" % [line.id,i])
    var service = city.traffic
    var corridors := {}
    for run_item in service._runs:
        var c = run_item.corridor
        if c.route in ["D","N","R"]: corridors["%s%d" % [c.route,c.index]]=c
    for id in EXPRESS+LOCAL:
        city.select_station(city.by_id[id])
        var deck: Dictionary = city._boarding_platform()
        expect(deck.form==("dual" if id in EXPRESS else "side"),"%s matches public local or transfer platform sides" % id)
        var frame: Transform3D = deck.frame
        var local := lane_midpoint(service,corridors.R0,frame)
        var overnight := lane_midpoint(service,corridors.N1,frame)
        var express := lane_midpoint(service,corridors.N0,frame)
        expect(local.x-express.x>=3.0 and absf(local.y-express.y)<.16,
            "%s has separate, co-level F1/F2 outer and F3/F4 inner lanes: local %s, express %s" % [id,local,express])
        expect(local.distance_to(overnight)<.16,"%s overnight N shares the modeled R local pair" % id)
        expect(render_count(city.track_mesh,frame)==4,"%s draws four actual running lanes rather than duplicate heads" % id)
        var verified := {}
        for run_item in service._runs:
            var c = run_item.corridor
            if c.route not in ["D","N","R"]: continue
            for leg in run_item.legs:
                if leg.kind!=service.Leg.DWELL or leg.station_id!=id: continue
                var key := "%s;%d;%d;%s" % [c.route,c.index,leg.direction,leg.call_kind]
                if verified.has(key): continue
                verified[key]=true
                var count := 0
                for wagon in service.CAR_COUNT:
                    var pose: Transform3D = service._physical_car_pose(c,leg.distance,leg.direction,leg.direction,wagon)
                    if Passenger.platform_side(pose,deck)!=0: count+=1
                expect(count>=8,"%s %s has at least eight accessible cars, got %d" % [id,key,count])
        expect(not verified.is_empty(),"%s retains its actual route calls" % id)
    print("Fourth Avenue running lanes: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    await process_frame
    quit(failures)
