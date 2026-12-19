extends SceneTree
# Static G-service fit. Run from an imported baseline project.

const CITY := preload("res://scenes/city_preview.tscn")
const PASSENGER := preload("res://scripts/manhattan/passenger_ride.gd")
const PITCH := 18.4404
const CARS := 5
const HALF := PITCH*CARS*.5
const HALF_CENTRES := PITCH*(CARS-1)*.5
const TERMINALS := ["G22","F27"]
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
    var turn_legs := {}
    for trip in service._runs:
        var corridor = trip.corridor
        if corridor.route!="G": continue
        if not route_shapes.has(corridor.index):
            route_shapes[corridor.index] = {"variant":corridor.variant,"source":corridor.traffic_source,
                "terminals":corridor.terminuses,"turnout_station":corridor.turnout.get("station_id",""),
                "rail_length_m":corridor.metres[-1],"hidden_spans":corridor.hidden_spans.size(),"runs":0}
        route_shapes[corridor.index].runs += 1
        for leg: Dictionary in trip.legs:
            if leg.kind in [service.Leg.TURNBACK,service.Leg.OFFSTAGE]:
                var key := "%d/%s/%d" % [corridor.index,leg.station_id,leg.direction]
                turn_legs[key] = {"phase":"TURNBACK" if leg.kind==service.Leg.TURNBACK else "OFFSTAGE",
                    "delay_s":leg.duration,"center_m":leg.distance}
            if leg.kind!=service.Leg.DWELL: continue
            var key := "%d/%s/%d/%s" % [corridor.index,leg.station_id,leg.direction,leg.call_kind]
            calls[key] = [corridor,leg]
    print("SHAPES ",JSON.stringify(route_shapes))
    print("TURN_LEGS ",JSON.stringify(turn_legs))
    var keys := calls.keys()
    keys.sort_custom(func(a: String,b: String) -> bool:
        var is_terminal_a := a.get_slice("/",1) in TERMINALS
        var is_terminal_b := b.get_slice("/",1) in TERMINALS
        if is_terminal_a != is_terminal_b: return is_terminal_a
        return a<b)
    for key: String in keys:
        var corridor = calls[key][0]
        var leg: Dictionary = calls[key][1]
        var id := String(leg.station_id)
        var idx: int = city.by_id[id]
        if not deck.has(id):
            var model: Node3D = city._build_station_model(idx,city)
            deck[id] = model.boarding_geometry()
            model.free()
        var platform: Dictionary = deck[id]
        var direction := int(leg.direction)
        var track_side: float = service._physical_side(corridor,direction)
        var old_front := float(leg.distance)
        var center: float = old_front-direction*service.HALF_BODY_CENTRES
        var reused_head := old_front-direction*HALF_CENTRES
        var desired: Vector3 = platform.frame.origin
        var candidate_center: Vector2 = service._closest_along(corridor,desired,center)
        var fit := near_fit(corridor,candidate_center.x)
        var measured := measure(service,corridor,center,direction,track_side,platform)
        measured.merge({"key":key,"stop":id,"station":city.stops[idx].name,"call_kind":leg.call_kind,
            "center_m":center,"rail_coverage_ends_m":[center-HALF,center+HALF],
            "stock_front_center_m":old_front,
            "r211t_front_center_m":center+direction*HALF_CENTRES,
            "rigid_head_anchor_shift_m":reused_head-center,"track_side":track_side,
            "deck_m":2.0*float(platform.half_length),"deck_form":platform.form,
            "deck_edge_m":platform.edge,"deck_inner_parallel_edge_m":platform.island_edge,
            "deck_outer_edge_m":platform.outer,"deck_rail_projection_m":candidate_center.x,
            "deck_rail_projection_offset_m":sqrt(candidate_center.y),
            "source":corridor.traffic_source})
        measured["reference"] = stock_measure(service,corridor,old_front,center,direction,track_side,platform)
        if id in TERMINALS or measured.full_doors!=20:
            measured["reused_head_anchor"] = measure(service,corridor,reused_head,direction,track_side,platform)
        if is_finite(fit) and absf(fit-center)>.09:
            measured["deck_projected_rail_candidate"] = measure(service,corridor,fit,direction,track_side,platform)
            measured["deck_projected_rail_candidate"]["shift_m"] = fit-center
        print("CALL ",JSON.stringify(measured))
    var has_all_terminals := deck.has("G22") and deck.has("F27")
    print("FINISHED ",calls.size()," calls and ",deck.size()," decks at ",PITCH*CARS,
        " m; G22 and F27 present: ",has_all_terminals)
    city.queue_free()
    await process_frame
    quit(0 if has_all_terminals else 1)

func car_pose(service,corridor,center: float,direction: int,track_side: float,car: int) -> Transform3D:
    var distance := center+direction*(2.0-float(car))*PITCH
    var a: Vector3 = service._track_point(corridor,distance-PIVOT,track_side)
    var b: Vector3 = service._track_point(corridor,distance+PIVOT,track_side)
    var heading := (b-a).normalized()*direction
    var right := heading.cross(Vector3.UP).normalized()
    return Transform3D(Basis(right,right.cross(heading),-heading),(a+b)*.5)

func door_offsets(car: int) -> Array[float]:
    var offsets: Array[float] = []
    if car in [0,CARS-1]:
        var socket_order := -1.0 if car==0 else 1.0
        for offset: float in CAB_DOORS:
            offsets.append(offset*socket_order)
    else:
        offsets.assign(BODY_DOORS)
    return offsets

func stock_measure(service,corridor,front: float,center: float,direction: int,
        track_side: float,platform: Dictionary) -> Dictionary:
    var door_count := 0
    var cars := 0
    for i: int in service.CAR_COUNT:
        var pose: Transform3D = service._physical_car_pose(corridor,front,direction,track_side,i)
        var side := PASSENGER.platform_side(pose,platform)
        var doors := PASSENGER.platform_door_slots(pose,side,platform).size()
        door_count += doors
        if doors>0: cars += 1
    return {"has_rail":service._rail_covers(corridor,center),"door_centers":door_count,"cars":cars,
        "pitch_m":service.CAR_PITCH,"length_m":2.0*service.HALF_CONSIST,"car_count":service.CAR_COUNT}

func measure(service,corridor,center: float,direction: int,track_side: float,platform: Dictionary) -> Dictionary:
    var start := center-HALF
    var end := center+HALF
    var reserve := minf(start,float(corridor.metres[-1])-end)
    var hidden := 0.0
    var touches_hidden := false
    for span: Vector2 in corridor.hidden_spans:
        if span.x>end: break
        if span.y<start: continue
        touches_hidden = true
        hidden += minf(end,span.y)-maxf(start,span.x)
    var min_sill := INF
    var max_sill := -INF
    var min_skin := INF
    var max_rise := 0.0
    var door_end := INF
    var shell_end := INF
    var full_doors := 0
    var strict_doors := 0
    var count_cars := 0
    var skin_in_deck := 0
    var side_counts := [0,0]
    var door_counts := PackedInt32Array()
    for car in CARS:
        var pose := car_pose(service,corridor,center,direction,track_side,car)
        var car_local := PASSENGER.platform_coordinates(pose.origin,platform)
        for z: float in [-HALF_SHELL,HALF_SHELL]:
            var shell := PASSENGER.platform_coordinates(pose*Vector3(0,0,z),platform)
            shell_end = minf(shell_end,float(platform.half_length)-absf(relative_z(shell,platform,signf(car_local.x))))
        var by_side := []
        for side in [-1,1]:
            var probe := at_door(pose,side,0.0,platform)
            var sill_near := INF
            var sill_far := -INF
            var longest_rise := 0.0
            var shortest_end := INF
            var playable := 0
            var nonoverlap := 0
            for z: float in door_offsets(car):
                var clear := true
                var least_gap := INF
                for mark: float in [z-HALF_DOOR,z,z+HALF_DOOR]:
                    var sample := at_door(pose,side,mark,platform)
                    clear = clear and bool(sample.ok)
                    least_gap = minf(least_gap,float(sample.gap))
                    sill_near = minf(sill_near,float(sample.gap))
                    if is_finite(sample.gap): sill_far = maxf(sill_far,float(sample.gap))
                    shortest_end = minf(shortest_end,float(sample.end))
                    longest_rise = maxf(longest_rise,float(sample.rise))
                if clear:
                    playable += 1
                    if least_gap>0.0: nonoverlap += 1
            by_side.append({"sill_near":sill_near,"sill_far":sill_far,"rise":longest_rise,
                "end":shortest_end,"doors":playable,"strict":nonoverlap,"mid_gap":absf(probe.gap)})
            side_counts[0 if side<0 else 1] += playable
            for i in 37:
                var z := lerpf(-HALF_SHELL,HALF_SHELL,float(i)/36.0)
                var skin := PASSENGER.platform_coordinates(pose*Vector3(side*HALF_WIDTH,1.09,z),platform)
                if PASSENGER._over_platform(skin,platform,0.0):
                    skin_in_deck += 1
        var selected := 0
        if by_side[1].doors>by_side[0].doors or (
            by_side[1].doors==by_side[0].doors and by_side[1].mid_gap<by_side[0].mid_gap):
            selected = 1
        var chosen: Dictionary = by_side[selected]
        var chosen_side := 1 if selected==1 else -1
        for i in 37:
            var z := lerpf(-HALF_SHELL,HALF_SHELL,float(i)/36.0)
            var skin := PASSENGER.platform_coordinates(pose*Vector3(chosen_side*HALF_WIDTH,1.09,z),platform)
            if absf(relative_z(skin,platform,signf(skin.x)))>float(platform.half_length): continue
            var outward: Vector3 = PASSENGER._platform_basis(skin.z,platform).inverse()*(pose.basis.x*chosen_side)
            min_skin = minf(min_skin,edge_gap(skin,outward,platform))
        door_counts.append(chosen.doors)
        full_doors += chosen.doors
        strict_doors += chosen.strict
        if chosen.doors>0: count_cars += 1
        min_sill = minf(min_sill,float(chosen.sill_near))
        max_sill = maxf(max_sill,float(chosen.sill_far))
        max_rise = maxf(max_rise,float(chosen.rise))
        door_end = minf(door_end,float(chosen.end))
    return {"rail_ok":reserve>=0.0 and not touches_hidden,
        "track_end_margin_m":reserve,"hidden_rail_inside_consist_m":hidden,
        "full_doors":full_doors,"cars":count_cars,"strict_sill_doors":strict_doors,"doors_by_car":Array(door_counts),
        "best_uniform_side_doors":maxi(side_counts[0],side_counts[1]),
        "door_end_reserve_m":number_or_null(door_end),"shell_end_reserve_m":number_or_null(shell_end),
        "min_sill_gap_m":number_or_null(min_sill),"max_sill_gap_m":number_or_null(max_sill),
        "min_skin_plane_gap_m":number_or_null(min_skin),"max_sill_rise_m":max_rise,
        "skin_plane_points_inside_deck_xy":skin_in_deck}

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
    var difference := sill.y-float(platform.get("floor_y",PASSENGER.PLATFORM_Y))
    var rise := absf(difference)
    var valid := false
    if is_finite(gap) and gap>=-.36 and gap<=.64 and rise<=.34:
        var target := sill+outward*(maxf(.38,gap+.35)/absf(outward.x))
        valid = PASSENGER._over_platform(target,platform,.26)
    return {"ok":valid,"gap":gap,"rise":rise,"signed_rise":difference,"end":endpoint}
