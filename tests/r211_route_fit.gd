extends SceneTree

const CITY := preload("res://scenes/city_preview.tscn")
const PASSENGER := preload("res://scripts/manhattan/passenger_ride.gd")
const PITCH := 18.4404
const HALF := PITCH*5.0
const PIVOT := 6.7945
const HALF_SHELL := 8.97
const HALF_WIDTH := 1.49225
const SILL_X := 1.524
const FLOOR := 1.1557
const HALF_DOOR := .7366
const CAB_DOORS := [-6.8638,-2.5458,1.7722,6.0902]
const BODY_DOORS := [-6.7677,-2.2558,2.2560,6.7678]

func _initialize() -> void: run.call_deferred()

func run() -> void:
    var city := CITY.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var service = city.traffic
    var calls := {}
    var route_shapes := {}
    var deck := {}
    for trip in service._runs:
        var corridor = trip.corridor
        if corridor.route!="A": continue
        route_shapes[corridor.index] = {"variant":corridor.variant,"source":corridor.traffic_source,
            "terminal":corridor.terminuses,"turnout_station":corridor.turnout.get("station_id",""),
            "rail_length_m":corridor.metres[-1],"hidden_spans":corridor.hidden_spans.size()}
        for leg: Dictionary in trip.legs:
            if leg.kind!=service.Leg.DWELL: continue
            var key := "%d/%s/%d/%s" % [corridor.index,leg.station_id,leg.direction,leg.call_kind]
            calls[key] = [corridor,leg]
    print("SHAPES ",JSON.stringify(route_shapes))
    var keys := calls.keys()
    keys.sort_custom(func(a: String,b: String) -> bool:
        if a.contains("/A27/") != b.contains("/A27/"): return a.contains("/A27/")
        return a<b)
    for key: String in keys:
        var c: Array = calls[key]
        var corridor = c[0]
        var leg: Dictionary = c[1]
        var id := String(leg.station_id)
        if not deck.has(id):
            var idx: int = city.by_id[id]
            var model: Node3D = city._build_station_model(idx,city)
            deck[id] = model.boarding_geometry()
            model.free()
        var platform: Dictionary = deck[id]
        var direction := int(leg.direction)
        var center: float = float(leg.distance)-direction*service.HALF_BODY_CENTRES
        var fit := near_fit(corridor,center)
        var call = measure(service,corridor,center,direction,platform)
        call.merge({"key":key,"stop":id,"station":city.stops[city.by_id[id]].name,"center":center,
            "rail_near_end":center-HALF,"rail_far_end":center+HALF,"deck_m":2.0*float(platform.half_length),
            "deck_stagger_m":platform.get("stagger_m",0),"nearest_rail_fit_shift":fit-center if is_finite(fit) else null})
        if is_finite(fit) and absf(fit-center)>.09:
            var shifted := measure(service,corridor,fit,direction,platform)
            call["shifted_doors"] = shifted.full_doors
            call["shifted_cars"] = shifted.all_cars
            call["shifted_end_reserve"] = shifted.door_end_reserve
        print("CALL ",JSON.stringify(call))
    print("FINISHED ",calls.size()," calls and ",deck.size()," decks at ",PITCH*10.0," m.")
    city.queue_free()
    await process_frame
    quit()

func near_fit(corridor, center: float) -> float:
    var intervals := PackedVector2Array()
    var start := 0.0
    for span: Vector2 in corridor.hidden_spans:
        intervals.append(Vector2(start,span.x))
        start = span.y
    intervals.append(Vector2(start,corridor.metres[-1]))
    var best := INF
    var shift := INF
    for bounds: Vector2 in intervals:
        var lo := bounds.x+HALF+.12
        var hi := bounds.y-HALF-.12
        if lo>hi: continue
        var at := clampf(center,lo,hi)
        if absf(at-center)<shift:
            best=at
            shift=absf(at-center)
    return best

func measure(service, corridor,center: float,direction: int,platform: Dictionary) -> Dictionary:
    var reserve := minf(center-HALF,float(corridor.metres[-1])-center-HALF)
    var hidden := 0.0
    var start := center-HALF
    var end := center+HALF
    for span: Vector2 in corridor.hidden_spans:
        if span.x>end: break
        hidden += maxf(0.0,minf(end,span.y)-maxf(start,span.x))
    var full_doors := 0
    var center_doors := 0
    var strict_doors := 0
    var all_cars := 0
    var door_end := INF
    var center_end := INF
    var shell_long := INF
    var coupler_long := INF
    var side_clear := INF
    var at_sill := INF
    var high_sill := 0.0
    var normal_lateral := 0.0
    var pivot_error := 0.0
    var half_deck := float(platform.half_length)
    var misses := []
    var car_doors := PackedInt32Array()
    for car in 10:
        var distance := center+(4.5-float(car))*PITCH
        var a: Vector3 = service._track_point(corridor,distance-PIVOT,direction)
        var b: Vector3 = service._track_point(corridor,distance+PIVOT,direction)
        var heading := (b-a).normalized()
        var right := heading.cross(Vector3.UP).normalized()
        var pose := Transform3D(Basis(right,right.cross(heading),-heading),(a+b)*.5)
        pivot_error = maxf(pivot_error,(pose*Vector3(0,0,PIVOT)).distance_to(a))
        var deck_pos: Vector3 = PASSENGER.platform_coordinates(pose.origin,platform)
        normal_lateral = maxf(normal_lateral,absf(deck_pos.x))
        var flank := signf(deck_pos.x)
        for z: float in [-HALF_SHELL,HALF_SHELL]:
            var at: Vector3 = PASSENGER.platform_coordinates(pose*Vector3(0,0,z),platform)
            shell_long = minf(shell_long,half_deck-absf(relative_z(at,platform,flank)))
        for z: float in [-PITCH*.5,PITCH*.5]:
            var at: Vector3 = PASSENGER.platform_coordinates(pose*Vector3(0,0,z),platform)
            coupler_long = minf(coupler_long,half_deck-absf(relative_z(at,platform,flank)))
        for side in [-1,1]:
            for i in 12:
                var z := lerpf(-HALF_SHELL,HALF_SHELL,float(i)/11.0)
                var pos := PASSENGER.platform_coordinates(pose*Vector3(side*HALF_WIDTH,1.09,z),platform)
                if absf(relative_z(pos,platform,flank)) > half_deck: continue
                var outward: Vector3 = PASSENGER._platform_basis(pos.z,platform).inverse()*(pose.basis.x*side)
                side_clear = minf(side_clear,edge_gap(pos,outward,platform))
        var cab := car in [0,4,5,9]
        var socket_order := -1.0 if car in [0,5] else 1.0
        var clear_left := 0
        var clear_right := 0
        var center_left := 0
        var center_right := 0
        var strict_left := 0
        var strict_right := 0
        for cfg_z: float in (CAB_DOORS if cab else BODY_DOORS):
            var z := cfg_z*socket_order if cab else cfg_z
            for side in [-1,1]:
                var mid := at_door(pose,side,z,platform)
                if is_finite(mid.gap) and absf(mid.gap)<.9:
                    center_end = minf(center_end,float(mid.end))
                    door_end = minf(door_end,float(mid.end)-HALF_DOOR)
                    at_sill = minf(at_sill,float(mid.gap))
                    high_sill = maxf(high_sill,float(mid.rise))
                if mid.ok:
                    if side<0: center_left+=1
                    else: center_right+=1
                var near := at_door(pose,side,z-HALF_DOOR,platform)
                var far := at_door(pose,side,z+HALF_DOOR,platform)
                if not (mid.ok and near.ok and far.ok): continue
                if side<0: clear_left+=1
                else: clear_right+=1
                if minf(float(mid.gap),minf(float(near.gap),float(far.gap)))>=0.0:
                    if side<0: strict_left+=1
                    else: strict_right+=1
        var safe := maxi(clear_left,clear_right)
        car_doors.append(safe)
        full_doors += safe
        center_doors += maxi(center_left,center_right)
        strict_doors += maxi(strict_left,strict_right)
        if safe>0: all_cars+=1
        else: misses.append(car)
    return {"track_end_margin":reserve,"hidden_rail_inside_consist":hidden,
        "rail_ok":reserve>=-.10 and hidden<=.0001,"door_centers":center_doors,"full_doors":full_doors,
        "strict_nonoverlap_doors":strict_doors,"all_cars":all_cars,"doors_by_car":Array(car_doors),"no_doors_on_cars":misses,
        "door_end_reserve":number_or_null(door_end),"door_center_end_reserve":number_or_null(center_end),
        "shell_end_reserve":number_or_null(shell_long),"coupler_end_reserve":number_or_null(coupler_long),
        "worst_body_deck_gap":number_or_null(side_clear),"worst_door_sill_gap":number_or_null(at_sill),
        "largest_sill_rise":high_sill,"body_center_lateral_max":normal_lateral,"largest_nominal_pivot_error":pivot_error}

func number_or_null(a: float) -> Variant:
    return a if is_finite(a) else null

func relative_z(local: Vector3, platform: Dictionary, flank: float) -> float:
    return local.z+flank*float(platform.get("stagger_m",0.0))

func edge_gap(at: Vector3, outward: Vector3, platform: Dictionary) -> float:
    if absf(outward.x)<.64: return INF
    var gap := INF
    if platform.has("platform_spans"):
        var direction := signf(outward.x)
        for span: Vector2 in platform.platform_spans:
            var trial := (span.x-at.x)*direction if direction>0 else (span.y-at.x)*direction
            if absf(trial)<absf(gap): gap=trial
        return gap
    var flank := signf(at.x)
    for face: Vector2 in PASSENGER._boardable_edges(platform):
        if outward.x*flank*face.y<.64: continue
        var trial := (face.x-absf(at.x))*face.y
        if absf(trial)<absf(gap): gap=trial
    return gap

func at_door(pose: Transform3D,side: int,z: float,platform: Dictionary) -> Dictionary:
    var sill := PASSENGER.platform_coordinates(pose*Vector3(side*SILL_X,FLOOR,z),platform)
    var outward: Vector3 = PASSENGER._platform_basis(sill.z,platform).inverse()*(pose.basis.x*side)
    var gap := edge_gap(sill,outward,platform)
    var direction := signf(sill.x)
    var endpoint := float(platform.half_length)-absf(relative_z(sill,platform,direction))
    var rise := absf(sill.y-float(platform.get("floor_y",PASSENGER.PLATFORM_Y)))
    var valid := false
    if is_finite(gap) and gap>=-.36 and gap<=.64 and rise<=.34:
        var target := sill+outward*(maxf(.38,gap+.35)/absf(outward.x))
        valid = PASSENGER._over_platform(target,platform,.26)
    return {"ok":valid,"gap":gap,"rise":rise,"end":endpoint}
