extends SceneTree

func _initialize() -> void: run.call_deferred()

func xy(p: Vector3) -> Vector2: return Vector2(p.x,p.z)

func grid(p: Vector3) -> Vector2i: return Vector2i(floori(p.x/24.0),floori(p.z/24.0))

func nearest(service: RefCounted, corridor: RefCounted, p: Vector3) -> float:
    var gap := INF
    var chain := 0.0
    for i in corridor.points.size():
        var distance := xy(corridor.points[i]).distance_squared_to(xy(p))
        if distance>=gap: continue
        gap=distance
        chain=corridor.metres[i]
    return chain

func lane_pieces(service: RefCounted, corridor: RefCounted, first: float, last: float) -> Dictionary:
    var bins := {}
    for i in range(1,corridor.points.size()):
        if corridor.metres[i-1]<first or corridor.metres[i]>last: continue
        for dir in [-1,1]:
            var a: Vector3 = service._track_point(corridor,corridor.metres[i-1],dir)
            var b: Vector3 = service._track_point(corridor,corridor.metres[i],dir)
            var key := grid(a.lerp(b,.5))
            if not bins.has(key): bins[key]=[]
            bins[key].append([a,b])
    return bins

func compare(service: RefCounted, reference: RefCounted, other: RefCounted, north: Vector3, south: Vector3) -> Dictionary:
    var r_first := nearest(service,reference,north)
    var r_last := nearest(service,reference,south)
    var o_first := nearest(service,other,north)
    var o_last := nearest(service,other,south)
    var other_lanes := lane_pieces(service,other,minf(o_first,o_last)-24.0,maxf(o_first,o_last)+24.0)
    var min_clearance := INF
    var max_clearance := 0.0
    var min_location := Vector3.ZERO
    var floor_discrepancy := 0.0
    var counted := 0
    for i in range(0,reference.points.size(),2):
        if reference.metres[i]<minf(r_first,r_last) or reference.metres[i]>maxf(r_first,r_last): continue
        for dir in [-1,1]:
            var track: Vector3 = service._track_point(reference,reference.metres[i],dir)
            var cell := grid(track)
            var close := INF
            var y := 0.0
            for dx in range(-1,2):
                for dz in range(-1,2):
                    for section in other_lanes.get(cell+Vector2i(dx,dz),[]):
                        var a: Vector3 = section[0]
                        var b: Vector3 = section[1]
                        var contact := Geometry2D.get_closest_point_to_segment(xy(track),xy(a),xy(b))
                        var distance := contact.distance_to(xy(track))
                        if distance>=close: continue
                        var t := contact.distance_to(xy(a))/maxf(.001,xy(a).distance_to(xy(b)))
                        y = lerpf(a.y,b.y,t)
                        close = distance
            if not is_finite(close): continue
            counted+=1
            max_clearance=maxf(max_clearance,close)
            floor_discrepancy = maxf(floor_discrepancy,absf(track.y-y))
            if close<min_clearance:
                min_clearance = close
                min_location = track
    return {"samples":counted,"min_xz":min_clearance,"max_xz":max_clearance,"max_dy":floor_discrepancy,"closest":min_location}

func run() -> void:
    var city := (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var corridors := {}
    var service = city.traffic
    for run_item in service._runs:
        var c = run_item.corridor
        if c.route in ["D","N","R"]: corridors["%s%d" % [c.route,c.index]]=c
    var north := (city.placements[city.by_id["R31"]] as Transform3D).origin
    var junction := (city.placements[city.by_id["R36"]] as Transform3D).origin
    var south := (city.placements[city.by_id["R41"]] as Transform3D).origin
    var pairs := compare(service,corridors.N0,corridors.R0,north,south)
    var night := compare(service,corridors.N1,corridors.R0,north,south)
    var shared := compare(service,corridors.N0,corridors.D0,north,junction)
    print("Fourth Avenue daytime N outer clearance ",pairs)
    print("Fourth Avenue overnight N shared with R ",night)
    print("Fourth Avenue D with daytime N shared ",shared)
    city.queue_free()
    await process_frame
    await process_frame
    quit(0 if pairs.samples>=1000 and pairs.min_xz>=3.0 and night.max_xz<=.14 and shared.max_xz<=.14 else 1)
