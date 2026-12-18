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

func grade_peak(corridor: RefCounted, first: float, last: float) -> Dictionary:
    var steepest := 0.0
    var marker := Vector3.ZERO
    for i in range(1,corridor.points.size()):
        if corridor.metres[i]<minf(first,last) or corridor.metres[i]>maxf(first,last): continue
        var a: Vector3 = corridor.points[i-1]
        var b: Vector3 = corridor.points[i]
        var distance := xy(a).distance_to(xy(b))
        if distance<1.6: continue
        var grade := absf(b.y-a.y)/distance
        if grade<=steepest: continue
        steepest=grade
        marker=a.lerp(b,.5)
    return {"percent":100*steepest,"location":marker}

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
        if c.route in ["F","FX","G"] and not corridors.has(c.route): corridors[c.route]=c
    var bergen := (city.placements[city.by_id["F20"]] as Transform3D).origin
    var carroll := (city.placements[city.by_id["F21"]] as Transform3D).origin
    var seventh := (city.placements[city.by_id["F24"]] as Transform3D).origin
    var express := compare(service,corridors.FX,corridors.F,carroll,seventh)
    var local := compare(service,corridors.G,corridors.F,carroll,seventh)
    var peak := grade_peak(corridors.FX,nearest(service,corridors.FX,bergen),nearest(service,corridors.FX,seventh))
    var local_peak := grade_peak(corridors.F,nearest(service,corridors.F,bergen),nearest(service,corridors.F,seventh))
    print("Culver express beside F/G roads ",express)
    print("Culver shared local F/G roads ",local)
    print("FX approach grade from Bergen to 7 Av ",peak)
    print("F approach grade from Bergen to 7 Av ",local_peak)
    city.queue_free()
    await process_frame
    await process_frame
    quit(0 if express.samples>=450 and express.min_xz>=3.0 and local.max_xz<=.14 and peak.percent<=8.5 and local_peak.percent<=8.5 else 1)
