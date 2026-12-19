extends SceneTree

const City := preload("res://scenes/city_preview.tscn")
const Kit := preload("res://scripts/manhattan/station_kit.gd")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Service := preload("res://scripts/manhattan/network_service.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const STOCK_ID := "R160B"
const CURB_DISTANCE := 1.604
const NOMINAL_SILL_MIN := .065
const NOMINAL_SILL_MAX := .095
const MAX_SILL_SPREAD := .015

func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    var city := City.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var service = city.traffic
    var calls := {}
    var f_stops := {}
    for trip in service._runs:
        var corridor = trip.corridor
        for leg: Dictionary in trip.legs:
            if leg.kind!=service.Leg.DWELL: continue
            var id := String(leg.station_id)
            var key := "%s/%d/%s/%d/%s" % [corridor.route,corridor.index,id,leg.direction,leg.call_kind]
            calls[key] = [corridor,leg]
            if corridor.route=="F": f_stops[id] = true
    var decks := {}
    var legacy_calls := {}
    for id: String in f_stops:
        decks[id] = _deck_options(city,id)
        legacy_calls[id] = {"count":0,"lost":0,"changed":[]}
    var f_count := 0
    var old_pass_count := 0
    var candidate_pass_count := 0
    var straight_pass_count := 0
    var keys := calls.keys()
    keys.sort()
    for key: String in keys:
        var corridor = calls[key][0]
        var leg: Dictionary = calls[key][1]
        var id := String(leg.station_id)
        if not decks.has(id): continue
        var deck: Dictionary = decks[id]
        var direction := int(leg.direction)
        var front := float(leg.distance)
        var track_side: float = service._physical_side(corridor,direction)
        var poses: Array[Transform3D] = service._physical_car_poses(corridor,front,direction,track_side)
        var car_stock := String(corridor.profile.id)
        var losses := _lost_legacy_bays(poses,car_stock,deck.before,deck.after)
        legacy_calls[id].count += 1
        legacy_calls[id].lost += losses
        if losses>0: legacy_calls[id].changed.append(key)
        if corridor.route!="F": continue
        f_count += 1
        var centre := front-direction*float(corridor.half_body_centres)
        var candidate := _candidate_corridor(corridor)
        var candidate_front := centre+direction*candidate.half_body_centres
        var candidate_poses: Array[Transform3D] = service._physical_car_poses(candidate,candidate_front,direction,track_side)
        var on_rail: bool = service._rail_covers(candidate,centre)
        var before := Passenger.formation_fits_platform(candidate_poses,deck.before,STOCK_ID)
        var after := Passenger.formation_fits_platform(candidate_poses,deck.after,STOCK_ID)
        if on_rail and before: old_pass_count += 1
        if on_rail and after: candidate_pass_count += 1
        var current_sample := _curb_samples(candidate_poses,deck.before)
        var moved_sample := _curb_samples(candidate_poses,deck.after)
        var shell_before := _shell_clear(candidate_poses,deck.before,deck.exact)
        var shell_after := _shell_clear(candidate_poses,deck.after,deck.exact or deck.candidate)
        var is_straight := float(moved_sample.min_gap)>=NOMINAL_SILL_MIN and float(moved_sample.max_gap)<=NOMINAL_SILL_MAX \
            and float(moved_sample.max_gap)-float(moved_sample.min_gap)<=MAX_SILL_SPREAD
        var can_reprofile: bool = deck.candidate and not deck.terminal and on_rail and after and is_straight and moved_sample.bays==40
        if can_reprofile: straight_pass_count += 1
        print("F_CURB_CALL ",JSON.stringify({"key":key,"stop":id,"station":deck.name,"form":deck.before.form,
            "style":deck.style,"candidate":deck.candidate,"terminal":deck.terminal,"edge_retreated":deck.after.edge-deck.before.edge,
            "legacy_lost":losses,"on_rail":on_rail,"before":before,"after":after,"straight":is_straight,
            "full_curb_fit":can_reprofile,"shell_before":shell_before,"shell_after":shell_after,
            "current":current_sample,"moved":moved_sample}))
    for id: String in legacy_calls:
        print("F_CURB_LEGACY ",JSON.stringify({"stop":id,"calls":legacy_calls[id].count,"lost":legacy_calls[id].lost,
            "changed":legacy_calls[id].changed}))
    print("F_CURB_TOTAL ",JSON.stringify({"calls":f_count,"stops":decks.size(),"current_fit":old_pass_count,
        "candidate_gate_fit":candidate_pass_count,"straight_full_fit":straight_pass_count}))
    city.queue_free()
    await process_frame
    quit(0 if f_count>=200 else 1)

func _deck_options(city: Node3D,id: String) -> Dictionary:
    var index: int = city.by_id[id]
    var frame: Transform3D = city.placements[index]
    var profile: Dictionary = city._station_model_finish(index,frame)
    var before: Dictionary = city._preview_stock_deck(id)
    var kit := Kit.new()
    kit.preview_boarding_geometry(city.stops[index],profile,frame)
    var after := before.duplicate(true)
    var terminal := id in ["F01","D43"]
    var target_edge := kit._track_offset+CURB_DISTANCE
    # This is a counterfactual, not a loaded station: only turn the matching inner platform face into the candidate.
    var candidate: bool = not terminal and before.form in ["side","dual"] and not before.has("platform_spans") \
        and absf(kit._track_offset+1.430-before.edge)<.025 and target_edge<before.outer-.75
    if candidate: after.edge = target_edge
    var style := kit._style
    var exact := is_finite(kit._inner_coping_x)
    kit.free()
    return {"name":city.stops[index].name,"style":style,"terminal":terminal,"candidate":candidate,
        "before":before,"after":after,"exact":exact}

func _candidate_corridor(corridor) -> Service.Corridor:
    var copy := Service.Corridor.new()
    copy.route = corridor.route
    copy.points = corridor.points
    copy.metres = corridor.metres
    copy.track_rights = corridor.track_rights
    copy.track_widths = corridor.track_widths
    copy.hidden_spans = corridor.hidden_spans
    copy.turnout = corridor.turnout
    copy.set_stock(STOCK_ID)
    return copy

func _lost_legacy_bays(poses: Array[Transform3D], stock: String, before: Dictionary, after: Dictionary) -> int:
    if is_equal_approx(float(before.edge),float(after.edge)): return 0
    var lost := 0
    for car in poses.size():
        var kind := Stock.car_kind(stock,car)
        var reversed := Stock.cab_reversed(stock,car)
        for side in [-1,1]:
            var approach := Passenger._walk_clear_z(stock,Stock.get_profile(stock))*.9
            for z: float in Stock.door_slots(stock,kind,reversed,side):
                for lane: float in [z-approach,z,z+approach]:
                    if Passenger.doorway_landing(poses[car],side,lane,before,stock).is_finite() \
                            and not Passenger.doorway_landing(poses[car],side,lane,after,stock).is_finite():
                        lost += 1
                        break
    return lost

func _curb_samples(poses: Array[Transform3D],deck: Dictionary) -> Dictionary:
    var stock := Stock.get_profile(STOCK_ID)
    var nearest := {"bays":0,"floored_bays":0,"min_gap":0.0,"max_gap":0.0}
    var best_error := INF
    for side: int in [-1,1]:
        var bays := 0
        var floored_bays := 0
        var low := INF
        var high := -INF
        var error := 0.0
        for car in poses.size():
            var pose := poses[car]
            var role := Stock.car_kind(STOCK_ID,car)
            var reversed := Stock.cab_reversed(STOCK_ID,car)
            for z: float in Stock.door_slots(STOCK_ID,role,reversed,side):
                var bay_clear := true
                var bay_floored := true
                for sample: float in [z-stock.door_half_width,z,z+stock.door_half_width]:
                    var sill := Passenger.platform_coordinates(
                        pose*Vector3(side*stock.threshold_x,stock.floor_y,sample),deck)
                    var outward: Vector3 = Passenger._platform_basis(sill.z,deck).inverse()*(pose.basis.x*side)
                    var gap := _sill_gap(sill,outward,deck)
                    low = minf(low,gap)
                    high = maxf(high,gap)
                    error += absf(gap-.08)
                    if not Passenger.doorway_landing(pose,side,sample,deck,STOCK_ID).is_finite(): bay_clear = false
                    if not _landing_reaches_floor(sill,outward,gap,deck): bay_floored = false
                if bay_clear: bays += 1
                if bay_floored: floored_bays += 1
        var rank := 100*bays+floored_bays
        var best_rank := 100*int(nearest.bays)+int(nearest.floored_bays)
        if rank<best_rank or (rank==best_rank and error>=best_error): continue
        if not is_finite(low) or not is_finite(high): continue
        nearest = {"bays":bays,"floored_bays":floored_bays,"min_gap":low,"max_gap":high}
        best_error = error
    return nearest

func _landing_reaches_floor(sill: Vector3,outward: Vector3,gap: float,deck: Dictionary) -> bool:
    if not is_finite(gap) or absf(outward.x)<.64: return false
    var stock := Stock.get_profile(STOCK_ID)
    var floor_y := float(deck.get("floor_y",Passenger.PLATFORM_Y))
    var step_y := floor_y-sill.y
    if absf(step_y)>Passenger.SILL_LEVEL_TOLERANCE or \
            maxf(0.0,step_y+Passenger.LANDING_SKIN)+Passenger.DetailCar.WALKER_HEIGHT>float(stock.door_height): return false
    var landing := sill+outward*(maxf(.38,gap+.35)/absf(outward.x))
    return Passenger._over_platform(landing,deck,.26) and not Passenger._crosses_platform_stair(sill,landing,deck)

func _shell_clear(poses: Array[Transform3D],deck: Dictionary,has_exact_edge: bool) -> bool:
    var stock := Stock.get_profile(STOCK_ID)
    var slab := deck.duplicate(true)
    # Generic side slabs overhang the boarding datum by 40 mm; explicit spans already carry their own edges.
    if not slab.has("platform_spans") and slab.form in ["side","dual","mixed"]:
        if not has_exact_edge: slab.edge -= .04
        slab.outer += .04
    for pose in poses:
        if not Passenger._shell_clears_platform(pose,slab,stock): return false
    return true

func _sill_gap(at: Vector3,outward: Vector3,deck: Dictionary) -> float:
    var best := INF
    if deck.has("platform_spans"):
        for span: Vector2 in deck.platform_spans:
            var gap := span.x-at.x if outward.x>0.0 else at.x-span.y
            if absf(gap)<absf(best): best = gap
        return best
    var flank := signf(at.x)
    for face: Vector2 in Passenger._boardable_edges(deck):
        if outward.x*flank*face.y<.64: continue
        var gap := (face.x-absf(at.x))*face.y
        if absf(gap)<absf(best): best = gap
    return best
