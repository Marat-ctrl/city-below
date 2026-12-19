extends SceneTree

const City := preload("res://scenes/city_preview.tscn")
const Rail := preload("res://scripts/manhattan/network_tracks.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Source := preload("res://data/mta_court_square_g_approach.json")
const Movement := preload("res://data/mta_court_square_g_movement.json")
const DOCKS := {
    "G22":[Vector3(5938.328,-4.215926,-5082.353),Vector3(.882836,0,-.469681),4.646],
    "G24":[Vector3(5440.634,-6.388206,-4806.785),Vector3(.826667,0,-.562692),1.905],
}

var failures := PackedStringArray()
var heads := {}


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, label: String) -> void:
    if not ok: failures.append(label)


func run() -> void:
    var city := City.instantiate()
    city.live_stock_by_path = city.live_stock_by_path.duplicate()
    city.live_stock_by_path.erase("G:0")
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    city.select_station(city.by_id["G22"])
    var service = city.traffic
    var g = null
    for run_item in service._runs:
        if run_item.corridor.route=="G":
            g = run_item.corridor
            break
    if g==null:
        push_error("No G corridor")
        quit(2)
        return
    expect(g.profile.id==Stock.LEGACY and not g.turnouts_by_station.has("G22"),
        "legacy reference train; no turnout registered")
    var bound := PackedFloat64Array()
    var decks := {}
    for id: String in ["G22","G24"]:
        var ix: int = city.by_id[id]
        var frame: Transform3D = city.placements[ix]
        var at: float = service._horizontal_chainage(g,frame.origin)
        var deck: Dictionary = city._preview_stock_deck(id)
        decks[id] = deck
        expect(frame.origin.distance_to(DOCKS[id][0])<.025 and frame.basis.z.dot(DOCKS[id][1])>.9999,
            id+" keeps its prior station frame")
        var count := 0
        for side in [-1,1]:
            var rail: Vector3 = Passenger.platform_coordinates(service._track_point(g,at,side),deck)
            var half := 4.629 if id=="G24" else float(DOCKS[id][2])
            expect(absf(absf(rail.x)-half)<.055 and absf(rail.y)<.045,
                id+" keeps both boarding axes")
            var poses: Array[Transform3D] = service._physical_car_poses(g,at+g.half_body_centres,1,side)
            for pose: Transform3D in poses:
                count += maxi(Passenger.platform_door_slots(pose,-1,deck).size(),
                    Passenger.platform_door_slots(pose,1,deck).size())
        expect(count==60,id+" retains all 60 modeled legacy bays (got %d)" % count)
        bound.append(at)
    var lo := minf(bound[0],bound[1])
    var hi := maxf(bound[0],bound[1])
    expect(service._rail_covers_interval(g,lo,hi),"whole legacy formation can use the full approach")
    var from: Vector3 = city.project(Movement.data.coordinates[0][0],Movement.data.coordinates[0][1])
    var to: Vector3 = city.project(Movement.data.coordinates[-1][0],Movement.data.coordinates[-1][1])
    var at_a: float = service._horizontal_chainage(g,from)
    var at_b: float = service._horizontal_chainage(g,to)
    var footprint_start := minf(at_a,at_b)
    var footprint_end := maxf(at_a,at_b)
    var min_x := INF
    var max_x := -INF
    var min_z := INF
    var max_z := -INF
    for row: Array in Source.data.coordinates:
        var p: Vector3 = city.project(row[0],row[1])
        min_x = minf(min_x,p.x)
        max_x = maxf(max_x,p.x)
        min_z = minf(min_z,p.z)
        max_z = maxf(max_z,p.z)
    cache_heads(city.track_mesh,Rect2(min_x-14,min_z-14,max_x-min_x+28,max_z-min_z+28))
    var geometry := { -1: PackedVector2Array(), 1: PackedVector2Array() }
    var worst_axis := 0.0
    var worst_width := 0.0
    var worst_head := 0.0
    var worst_grade := 0.0
    var worst_bend := 0.0
    var bend_at := 0.0
    var bend_road := 0
    var shell_hits := {}
    var total := ceili((footprint_end-footprint_start)/.6)
    for i in range(total+1):
        var at := lerpf(footprint_start,footprint_end,float(i)/total)
        for side in [-1,1]:
            var p: Vector3 = service._track_point(g,at,side)
            geometry[side].append(flat(p))
            var before: Vector3 = service._track_point(g,at-.35,side)
            var after: Vector3 = service._track_point(g,at+.35,side)
            var right := (after-before).cross(Vector3.UP).normalized()*Rail.RAIL_OFFSET
            for sign in [-1,1]: worst_head = maxf(worst_head,head_gap(p+right*sign))
    for row: Array in Source.data.coordinates:
        var reference: Vector3 = city.project(row[0],row[1])
        var at: float = service._horizontal_chainage(g,reference)
        if at<footprint_start or at>footprint_end: continue
        var center: Vector3 = service._sample_center(g,at)
        worst_axis = maxf(worst_axis,flat(center).distance_to(flat(reference)))
        var a: Vector3 = service._track_point(g,at,-1)
        var b: Vector3 = service._track_point(g,at,1)
        worst_width = maxf(worst_width,absf(flat(a).distance_to(flat(b))*.5-float(row[2])))
    for side in [-1,1]:
        var last: Vector3 = service._track_point(g,lo,side)
        var direction := Vector3.ZERO
        for i in range(1,floori((hi-lo)/2.0)):
            var p: Vector3 = service._track_point(g,lo+2.0*i,side)
            var step: Vector3 = p-last
            worst_grade = maxf(worst_grade,absf(step.y)/maxf(.001,flat(step).length()))
            if not direction.is_zero_approx():
                var sweep := absf(rad_to_deg(flat(step).angle_to(flat(direction))))
                if sweep>worst_bend:
                    worst_bend = sweep
                    bend_at = lo+2.0*i-bound[0]
                    bend_road = side
            for id: String in ["G22","G24"]:
                var berth := bound[0 if id=="G22" else 1]
                var chain := lo+2.0*i
                if absf(chain-berth)>108.0: continue
                var pose: Transform3D = service._pose(g,chain,1,side)
                if Passenger._shell_clears_platform(pose,decks[id],g.profile): continue
                var key := id+":"+str(side)
                if not shell_hits.has(key): shell_hits[key] = []
                shell_hits[key].append(roundf(chain-berth))
            direction = step
            last = p
    var endpoint_near := minf(distance_to(flat(to),geometry[-1]),distance_to(flat(to),geometry[1]))
    var endpoint_far := minf(distance_to(flat(from),geometry[-1]),distance_to(flat(from),geometry[1]))
    var min_interior := movement_clearance(city,geometry)
    expect(shell_hits.is_empty(),"no legacy side shell strike while passing either existing platform")
    expect(worst_axis<.22,"maximum source midpoint error %.3fm" % worst_axis)
    expect(worst_width<.17,"maximum source half-spacing error %.3fm" % worst_width)
    expect(worst_head<.22,"both visible railheads follow both game axes, max offset %.3fm" % worst_head)
    expect(worst_grade<.045,"modeled maximum grade %.2f%% (limit 4.5%%)" % (100.0*worst_grade))
    expect(worst_bend<7.0,"maximum pitch-free rail heading change %.2f°/2m at Court-relative %.1fm, lane %d" %
        [worst_bend,bend_at,bend_road])
    print("G22 blend: %.2f°/2m at Court-relative %.1fm, lane %d; swept legacy shell hits %s" %
        [worst_bend,bend_at,bend_road,shell_hits])
    expect(maxf(endpoint_near,endpoint_far)<.22,"draft-only movement endpoint deviation %.3f/%.3fm" % [endpoint_near,endpoint_far])
    expect(min_interior>=3.10,"draft-only movement separate envelope %.3fm (limit 3.10)" % min_interior)
    print("G22 approach: source axis %.3fm, half-width %.3fm, visible heads %.3fm, grade %.2f%%, bend %.2f°/2m, endpoint residuals %.3f/%.3fm, distinct clearance %.3fm; %d failures." %
        [worst_axis,worst_width,worst_head,100.0*worst_grade,worst_bend,endpoint_near,endpoint_far,min_interior,failures.size()])
    for message: String in failures: print("FAIL ",message)
    city.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)


func movement_clearance(city: Node3D, geometry: Dictionary) -> float:
    var expected := { -1: PackedVector2Array(), 1: PackedVector2Array() }
    var axis := PackedVector2Array()
    for row: Array in Source.data.coordinates: axis.append(flat(city.project(row[0],row[1])))
    for i in axis.size():
        var edge := axis[mini(i+1,axis.size()-1)]-axis[maxi(0,i-1)]
        var lateral := Vector2(-edge.y,edge.x).normalized()*float(Source.data.coordinates[i][2])
        for side in [-1,1]: expected[side].append(axis[i]+lateral*side)
    var movement := PackedVector2Array()
    for row: Array in Movement.data.coordinates: movement.append(flat(city.project(row[0],row[1])))
    var min_clearance := INF
    for i in range(1,movement.size()):
        var a: Vector2 = movement[i-1]
        var b: Vector2 = movement[i]
        var samples := ceili(a.distance_to(b)/.5)
        for j in samples:
            var point := a.lerp(b,float(j)/samples)
            if minf(distance_to(point,expected[-1]),distance_to(point,expected[1]))<3.15: continue
            min_clearance = minf(min_clearance,minf(distance_to(point,geometry[-1]),distance_to(point,geometry[1])))
    return min_clearance


func cache_heads(mesh: Node3D, area: Rect2) -> void:
    for bucket: Array in mesh._render_grid.values():
        for span in bucket:
            if not area.has_point(flat(span.begin.lerp(span.end,.5))): continue
            mesh._prepare_running_lanes(span)
            mesh._prepare_rail_heads(span)
            for i in span.head_parts.size():
                var lane = span.lane_sources[i >> 1]
                var head = mesh._shift_lane(lane,Rail.RAIL_OFFSET*(-1 if i%2==0 else 1))
                for part: Vector2 in span.head_parts[i]:
                    var a: Vector3 = head.begin.lerp(head.end,part.x)
                    var b: Vector3 = head.begin.lerp(head.end,part.y)
                    var key := cell(a.lerp(b,.5))
                    if not heads.has(key): heads[key] = []
                    heads[key].append([a,b])


func head_gap(point: Vector3) -> float:
    var best := INF
    var key := cell(point)
    for dx in range(-1,2):
        for dz in range(-1,2):
            for segment: Array in heads.get(key+Vector2i(dx,dz),[]):
                best = minf(best,point.distance_to(Geometry3D.get_closest_point_to_segment(point,segment[0],segment[1])))
    return best


static func cell(point: Vector3) -> Vector2i:
    return Vector2i(floori(point.x/12.0),floori(point.z/12.0))


static func flat(point: Vector3) -> Vector2:
    return Vector2(point.x,point.z)


static func distance_to(point: Vector2, values: PackedVector2Array) -> float:
    var best := INF
    for i in range(1,values.size()):
        best = minf(best,point.distance_to(Geometry2D.get_closest_point_to_segment(point,values[i-1],values[i])))
    return best
