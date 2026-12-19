extends SceneTree

const CITY := preload("res://scenes/city_preview.tscn")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const PITCH := 15.6464
const PIVOT := 5.4864
const SILL_X := 1.33985
const SKIN_X := 1.3335
const SHELL_END := 7.635
const FLOOR := 1.13665
const DOOR_HALF := .6858
const A := [-4.55,.42,5.37]
const B_LEFT := [-5.37,-.42,4.55]
const B_RIGHT := [-4.55,.42,5.37]

var failures := PackedStringArray()

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
    if not ok: failures.append(label)

func run() -> void:
    var city := CITY.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var service = city.traffic
    var deck := {}
    var berths := {}
    var around := 0
    var fastest_bend := 0.0
    var most_deck_cuts := 0
    var white_plains_line
    var station_center := INF
    var five_approaches := {}
    for run_item in service._runs:
        var corridor = run_item.corridor
        if corridor.route=="5":
            for leg: Dictionary in run_item.legs:
                if leg.kind==service.Leg.DWELL and leg.station_id=="215":
                    five_approaches[corridor.index] = corridor
                    break
        if corridor.route!="2": continue
        for leg: Dictionary in run_item.legs:
            if leg.kind!=service.Leg.DWELL: continue
            var id := String(leg.station_id)
            var direction := int(leg.direction)
            var key := "%s/%d/%s" % [id,direction,leg.call_kind]
            if berths.has(key): continue
            berths[key]=true
            if not deck.has(id):
                var model: Node3D = city._build_station_model(city.by_id[id],city)
                deck[id] = model.boarding_geometry()
                var convert: Callable = deck[id].get("to_coordinates",Callable())
                if not convert.is_valid(): model.free()
            var platform: Dictionary = deck[id]
            var center: float = float(leg.distance)-direction*service.HALF_BODY_CENTRES
            var side: float = service._physical_side(corridor,direction)
            var stats := doors_at(service,corridor,center,side,platform)
            check(service._rail_covers(corridor,center) and stats.bays==30,
                "%s: %d/30 safe R142 bays on one platform flank" % [key,stats.bays])
            check(stats.pivot<.08,"%s: truck chord error %.3f m" % [key,stats.pivot])
            if id!="215": continue
            around += 1
            white_plains_line = corridor
            station_center = center
            var cut_points := swept_intrusions(service,corridor,center,side,platform)
            var yaw := approach_bend(service,corridor,center,side,platform.frame)
            most_deck_cuts = maxi(most_deck_cuts,cut_points)
            fastest_bend = maxf(fastest_bend,yaw)
            check(cut_points==0,"%s: %d passing body samples inside the boarding deck" % [key,cut_points])
            check(yaw<7.0,"%s: %.2f degree track kink per two metres" % [key,yaw])
    check(berths.size()==98 and around==2,"all Line 2 dwells and both 174 St berths")
    var lane_match := INF
    if around==2 and not five_approaches.is_empty():
        lane_match = shared_lane_error(service,white_plains_line,station_center,five_approaches.values())
        check(lane_match<.18,"Line 5 shared local approach differs by %.3f m" % lane_match)
    else:
        check(false,"Line 5 shares the public 174 St approach")
    for failure in failures: print("FAIL ",failure)
    print("R142 Line 2: %d calls, %d 174 St approaches, %.2f degrees / 2 m, %d deck cuts, %.3f m shared-lane error, %d failures." %
        [berths.size(),around,fastest_bend,most_deck_cuts,lane_match,failures.size()])
    city.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)

func pose(service,corridor,center: float,side: float,car: int) -> Transform3D:
    var distance := center+(4.5-float(car))*PITCH
    var a: Vector3 = service._track_point(corridor,distance-PIVOT,side)
    var b: Vector3 = service._track_point(corridor,distance+PIVOT,side)
    var facing := -1.0 if car in [4,9] else 1.0
    var heading := (b-a).normalized()*facing
    var right := heading.cross(Vector3.UP).normalized()
    return Transform3D(Basis(right,right.cross(heading),-heading),(a+b)*.5)

func doors_at(service,corridor,center: float,side: float,deck: Dictionary) -> Dictionary:
    var bays := [0,0]
    var pivot_error := 0.0
    for car in 10:
        var facing := -1 if car in [4,9] else 1
        var transform := pose(service,corridor,center,side,car)
        var at := center+(4.5-float(car))*PITCH
        var rail: Vector3 = service._track_point(corridor,at-PIVOT,side)
        pivot_error = maxf(pivot_error,(transform*Vector3(0,0,PIVOT*facing)).distance_to(rail))
        for flank: int in [-1,1]:
            var car_side := flank*facing
            var offsets := A if car in [0,4,5,9] else B_LEFT if car_side<0 else B_RIGHT
            for z: float in offsets:
                if door_edge(transform,car_side,z-DOOR_HALF,deck) and door_edge(transform,car_side,z,deck) and \
                        door_edge(transform,car_side,z+DOOR_HALF,deck):
                    bays[(flank+1)/2] += 1
    return {"bays":maxi(bays[0],bays[1]),"pivot":pivot_error}

func door_edge(transform: Transform3D,side: int,z: float,deck: Dictionary) -> bool:
    var sill := Passenger.platform_coordinates(transform*Vector3(side*SILL_X,FLOOR,z),deck)
    var outward := Passenger._platform_basis(sill.z,deck).inverse()*(transform.basis.x*side)
    if absf(sill.y-float(deck.get("floor_y",Passenger.PLATFORM_Y)))>.18 or absf(outward.x)<.64: return false
    var edges: Array[Vector2] = []
    if deck.has("platform_spans"):
        for span: Vector2 in deck.platform_spans:
            edges.append(Vector2(span.x,1.0))
            edges.append(Vector2(span.y,-1.0))
    else:
        for edge: Vector2 in Passenger._boardable_edges(deck):
            var flank := signf(sill.x)
            edges.append(Vector2(edge.x*flank,edge.y*flank))
    for edge: Vector2 in edges:
        if edge.y*outward.x<.64: continue
        var gap := (edge.x-sill.x)*edge.y
        if gap<.025 or gap>.42: continue
        var landing := sill+outward*(maxf(.38,gap+.35)/absf(outward.x))
        if Passenger._over_platform(landing,deck,.26): return true
    return false

func swept_intrusions(service,corridor,center: float,side: float,deck: Dictionary) -> int:
    var cuts := 0
    var footprint := deck.duplicate()
    footprint.erase("stair_bounds")
    for step in range(-85,86):
        var transform := pose(service,corridor,center+2.0*step,side,0)
        for flank in [-1,1]:
            for sample in 17:
                var z := lerpf(-SHELL_END,SHELL_END,float(sample)/16.0)
                var local := Passenger.platform_coordinates(transform*Vector3(flank*SKIN_X,1.10,z),deck)
                if Passenger._over_platform(local,footprint,0.0): cuts += 1
    return cuts

func approach_bend(service,corridor,center: float,side: float,frame: Transform3D) -> float:
    var last := Vector3.ZERO
    var maximum := 0.0
    var inverse := frame.affine_inverse()
    for step in range(30,170):
        var distance := center+2.0*step
        var a: Vector3 = service._track_point(corridor,distance-1.0,side)
        var b: Vector3 = service._track_point(corridor,distance+1.0,side)
        var local: Vector3 = inverse*((a+b)*.5)
        if local.z < -248.0: break
        var tangent := (b-a).normalized()
        if last.length_squared()>.9: maximum=maxf(maximum,rad_to_deg(last.angle_to(tangent)))
        last=tangent
    return maximum


func shared_lane_error(service,corridor,center: float,branches: Array) -> float:
    var maximum := 0.0
    for branch in branches:
        for step in range(12,56):
            var distance := center+5.0*step
            var centre: Vector3 = service._sample_center(corridor,distance)
            var other: Vector2 = service._closest_along(branch,centre)
            var a: Vector3 = service._track_point(corridor,distance,-1)
            var b: Vector3 = service._track_point(corridor,distance,1)
            var p: Vector3 = service._track_point(branch,other.x,-1)
            var q: Vector3 = service._track_point(branch,other.x,1)
            var pairing := minf(maxf(a.distance_to(p),b.distance_to(q)),maxf(a.distance_to(q),b.distance_to(p)))
            maximum=maxf(maximum,pairing)
    return maximum
