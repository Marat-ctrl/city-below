extends SceneTree

const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const PUBLIC_LOCAL := ["F21","F22","F23"]
const PUBLIC_EXPRESS := "F24"
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks+=1
    if ok: return
    failures+=1
    print("FAIL ",label)

func at_station(service: RefCounted, corridor: RefCounted, frame: Transform3D, along := 0.0) -> Vector2:
    var best := INF
    var i := 0
    var at := frame*Vector3(0,0,along)
    for j in corridor.points.size():
        var p: Vector3 = corridor.points[j]
        var distance := Vector2(p.x-at.x,p.z-at.z).length_squared()
        if distance>=best: continue
        best=distance
        i=j
    var inverse := frame.affine_inverse()
    var a: Vector3 = inverse*service._track_point(corridor,corridor.metres[i],-1)
    var b: Vector3 = inverse*service._track_point(corridor,corridor.metres[i],1)
    return Vector2(.5*absf(b.x-a.x),.5*(a.y+b.y))

func render_count(rail: Node3D, frame: Transform3D) -> int:
    var centre := frame.origin
    var cell := rail._cell(Vector2(centre.x,centre.z),rail.MERGE_CELL) as Vector2i
    var inverse := frame.affine_inverse()
    var x: Array[float] = []
    for dx in range(-1,2):
        for dz in range(-1,2):
            for span in rail._merge_grid.get(cell+Vector2i(dx,dz),[]):
                if span.route not in ["F","FX","G"]: continue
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
    var archive: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mta_culver_midline.json"))
    var shared: Array = archive.sections.local.coordinates
    for line in city.lines:
        if line.id not in ["F","FX","G"]: continue
        for i in line.paths.size():
            expect(shared[45] in line.paths[i] and shared[118] in line.paths[i],
                "%s shape %d uses the public common Culver centerline" % [line.id,i])
    var service = city.traffic
    var corridors := {}
    for entry in service._runs:
        var c = entry.corridor
        if c.route in ["F","FX","G"] and not corridors.has(c.route): corridors[c.route] = c
    var bergen: Transform3D = city.placements[city.by_id["F20"]]
    var above := at_station(service,corridors.F,bergen)
    var below := at_station(service,corridors.FX,bergen)
    expect(above.y-below.y>=5.0,"F express stays below the active Bergen St F/G deck: %.3fm" % [above.y-below.y])
    expect(service.next_arrivals("F20",12,["FX"]).is_empty(),"lower Bergen express tracks are through-only")
    for id in PUBLIC_LOCAL+[PUBLIC_EXPRESS]:
        city.select_station(city.by_id[id])
        var platform: Dictionary = city._boarding_platform()
        var frame: Transform3D = platform.frame
        var local := at_station(service,corridors.F,frame)
        var second_local := at_station(service,corridors.G,frame)
        var express := at_station(service,corridors.FX,frame)
        expect(local.distance_to(second_local)<.18,"%s real F/G track pair is shared" % id)
        expect(local.x-express.x>=3.0,"%s local and express tracks do not merge (local %.3fm, express %.3fm)" % [id,local.x,express.x])
        if id!="F21":
            expect(absf(local.y-express.y)<.2,"%s local and express tracks run on the same structure (delta %.3fm)" % [id,local.y-express.y])
            expect(render_count(city.track_mesh,frame)==4,"%s renders all four running lanes with both railheads" % id)
        if id==PUBLIC_EXPRESS:
            expect(platform.form=="dual","7 Av has two island platforms with both faces served")
        else:
            expect(platform.form=="side" and float(platform.edge)>6.6,"%s has outside local platforms" % id)
            expect(service.next_arrivals(id,12,["FX"]).is_empty(),"limited F express passes rather than calling at %s" % id)
        var tested := {}
        for entry in service._runs:
            var c = entry.corridor
            if c.route not in ["F","FX","G"]: continue
            for leg in entry.legs:
                if leg.kind!=service.Leg.DWELL or leg.station_id!=id: continue
                var key := "%s;%d;%d;%s" % [c.route,c.index,leg.direction,leg.call_kind]
                if tested.has(key): continue
                tested[key]=true
                var count := 0
                for wagon in service.CAR_COUNT:
                    var pose: Transform3D = service._physical_car_pose(c,leg.distance,leg.direction,leg.direction,wagon)
                    if Passenger.platform_side(pose,platform)!=0: count+=1
                expect(count>=8,"%s %s aligns at least eight car bodies, got %d" % [id,key,count])
        expect(not tested.is_empty(),"%s retains native service calls" % id)
    print("Culver running tracks: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    await process_frame
    quit(failures)
