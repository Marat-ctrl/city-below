extends SceneTree

const City := preload("res://scenes/city_preview.tscn")
const Kit := preload("res://scripts/manhattan/station_kit.gd")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const Service := preload("res://scripts/manhattan/network_service.gd")
const GAP := 1.604
const OLD_EDGE := 3.335
const PILOT := ["D17","D18"]
const SIXTH_AVENUE_LOCAL := "D19"
const SIXTH_AVENUE_SHARED := ["FX","M"]
const CULVER := ["F22","F23"]
const TARGETS := PILOT+[SIXTH_AVENUE_LOCAL]+CULVER
const CULVER_TRACK_X := 5.55

class CapturedStation:
    extends "res://scripts/manhattan/station_kit.gd"

    var rendered := {}

    func _instance(kind: String, at: Vector3, frame: Basis, tint: Color, detail := false) -> void:
        if kind in ["structure","floor","tactile"]:
            if not rendered.has(kind): rendered[kind] = []
            rendered[kind].append(Transform3D(frame,at))
        super._instance(kind,at,frame,tint,detail)


var _targets: Array = TARGETS
var _checks := 0
var _fails := 0
var _calls := 0
var _g_calls := 0
var _sixth_shared_calls := 0
var _bay_samples := 0
var _stock_bays := 0
var _min_sill := INF
var _max_sill := -INF

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, message: String) -> void:
    _checks += 1
    if ok: return
    _fails += 1
    print("FAIL ",message)

func run() -> void:
    var args := OS.get_cmdline_user_args()
    for arg: String in args:
        if not arg.begins_with("--station="): continue
        var id := arg.trim_prefix("--station=")
        if id not in TARGETS:
            push_error("Unknown coping test station: "+id)
            quit(2)
            return
        _targets = [id]
    for id: String in _targets:
        await _kit_case(id)
    var coping: Dictionary = Kit.INNER_COPING_GAPS
    for id: String in ["D16","R17","127"]:
        expect(not coping.has(id),id+" keeps its existing platform profile")
    if "--network" in args:
        var city := City.instantiate()
        city.live_stock_by_path = {}
        await _routes(city)
    print("F platform coping: %d/%d, %d F calls, %d G calls, %d FX/M calls, %d R160B measurements, %d existing R62A bays." %
        [_checks-_fails,_checks,_calls,_g_calls,_sixth_shared_calls,_bay_samples,_stock_bays])
    if is_finite(_min_sill):
        print("Physical R160B sill gaps: %.2f–%.2f mm." % [_min_sill*1000.0,_max_sill*1000.0])
    quit(0 if _fails==0 else 1)

func _fixture(id: String, form: String) -> Dictionary:
    return {"id":id,"name":id,"preview_route":"F","environment":"tunnel",
        "routes":["F"],"city_evidence":{"form":form}}

func _kit_case(id: String) -> void:
    var form := "dual" if id=="D17" else "side"
    var station := _fixture(id,form)
    var is_culver := id in CULVER
    var track_x := CULVER_TRACK_X if is_culver else Kit.TRACK_X
    var profile := {"form":form,"style":"elevated" if is_culver else "ind","city_walk":true}
    if is_culver:
        profile.merge({"culver_tracks":true,"platform_shift":track_x-Kit.TRACK_X,"through_offset":track_x})
    var coping: Dictionary = Kit.INNER_COPING_GAPS
    if coping.has(id): profile["inner_coping_gap_m"] = coping[id]
    var kit := CapturedStation.new()
    var old := Kit.new()
    root.add_child(kit)
    root.add_child(old)
    old.position.z = 400.0
    var old_profile := profile.duplicate(true)
    old_profile.erase("inner_coping_gap_m")
    kit.build(station,profile)
    old.build(station,old_profile)
    await physics_frame
    await physics_frame
    var deck := kit.boarding_geometry()
    var original := old.boarding_geometry()
    var edge := track_x+GAP
    expect(deck.form==form and is_equal_approx(float(deck.edge),edge),id+" boarding metadata uses the exact retreated face")
    expect(is_equal_approx(float(original.edge),track_x+(OLD_EDGE-Kit.TRACK_X)) and is_equal_approx(deck.outer,original.outer),
        id+" the opposite edge and default profile stay where they were")
    expect(deck.stair_bounds==original.stair_bounds and kit.walk_spawn()==old.walk_spawn() and
        kit.transfer_landing()==old.transfer_landing(),id+" stair apertures, spawn and transfer landings are unchanged")
    var skim := Kit.new()
    var predicted := skim.preview_boarding_geometry(station,profile,Transform3D.IDENTITY)
    expect(deck.edge==predicted.edge and deck.outer==predicted.outer and deck.stair_bounds==predicted.stair_bounds,
        id+" unstreamed preview and built station have identical geometry metadata")
    skim.free()
    for side: float in [-1,1]:
        for z: float in [-87.0,0.0,87.0]:
            expect(not _floor_at(kit,side*(edge-.012),z) and _floor_at(kit,side*(edge+.012),z),
                "%s physical slab has no hidden lip on flank %.0f at Z %.0f" % [id,side,z])
        expect(_batch_face(kit,"structure",side,edge) and _batch_face(kit,"floor",side,edge)
            and _batch_face(kit,"tactile",side,edge),id+" slab, tiled finish, and tactile coping share the new face")
        if id=="D17":
            expect(_floor_at(kit,side*6.66,65.0) and not _floor_at(kit,side*6.68,65.0),
                id+" the other physically separate track face is unchanged")
        var rectangle: Rect2 = deck.stair_bounds[0 if side<0 else 1]
        var x := rectangle.get_center().x
        var low := rectangle.position.y+Kit.HALL_HALF*2.0+.10
        var high := low+Kit.RUN
        await _probe_stair(kit,id,x,low,high)
    kit.queue_free()
    old.queue_free()
    await process_frame

func _floor_at(kit: Node3D, x: float, z: float) -> bool:
    var query := PhysicsRayQueryParameters3D.create(kit.to_global(Vector3(x,Kit.PLATFORM_Y+.30,z)),
        kit.to_global(Vector3(x,Kit.PLATFORM_Y-.026,z)),1)
    return not kit.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _batch_face(kit: CapturedStation, key: String, side: float, at: float) -> bool:
    # The headless renderer does not retain the instance transforms; inspect the actual batch inputs.
    for piece: Transform3D in kit.rendered.get(key,[]):
        if signf(piece.origin.x)!=side or piece.basis.z.length()<2.0: continue
        if key=="structure" and absf(piece.origin.y-(Kit.PLATFORM_Y-.25))>.001: continue
        if key=="floor" and absf(piece.origin.y-(Kit.PLATFORM_Y-.015))>.001: continue
        if absf(absf(piece.origin.x)-piece.basis.x.length()*.5-at)<.004: return true
    return false

func _probe_stair(kit: Node3D, id: String, x: float, low: float, high: float) -> void:
    var walker := CharacterBody3D.new()
    walker.floor_snap_length = .30
    var shape := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = Passenger.WALKER_RADIUS
    capsule.height = 1.72
    shape.shape = capsule
    shape.position.y = .86
    walker.add_child(shape)
    kit.add_child(walker)
    walker.position = Vector3(x,Kit.SUBWAY_FLOOR+.05,low-.18)
    var down := Vector3(x,Kit.SUBWAY_FLOOR,low-.20)
    var up := Vector3(x,Kit.PLATFORM_Y,high+.21)
    expect(await _run_slope(walker,up),id+" former R62A pedestrian still climbs the original slope")
    expect(await _run_slope(walker,down),id+" former R62A pedestrian still descends the original slope")
    walker.queue_free()

func _run_slope(walker: CharacterBody3D, target: Vector3) -> bool:
    for frame in 235:
        await physics_frame
        var remaining := target-walker.position
        if absf(remaining.z)<.13:
            return absf(remaining.y)<.13
        walker.velocity.z = signf(remaining.z)*3.1
        walker.velocity.y -= 9.8/60.0
        walker.move_and_slide()
    return false

func _routes(city: Node3D) -> void:
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var service = city.traffic
    var seen := {}
    for trip in service._runs:
        var corridor = trip.corridor
        if corridor.route not in ["F","G"]+SIXTH_AVENUE_SHARED: continue
        for leg: Dictionary in trip.legs:
            if leg.kind!=service.Leg.DWELL or leg.station_id not in _targets: continue
            var id := String(leg.station_id)
            if corridor.route=="G" and id not in CULVER: continue
            if corridor.route in SIXTH_AVENUE_SHARED and id!=SIXTH_AVENUE_LOCAL: continue
            var key := "%s:%d:%s:%d" % [corridor.route,corridor.index,id,leg.direction]
            if seen.has(key): continue
            seen[key] = true
            var station: Node3D = city._build_station_model(city.by_id[id],city)
            var deck: Dictionary = station.boarding_geometry()
            var prior_deck := {}
            if id==SIXTH_AVENUE_LOCAL:
                prior_deck = deck.duplicate(true)
                prior_deck.edge = OLD_EDGE
            var direction := int(leg.direction)
            var track_side: float = service._physical_side(corridor,direction)
            var front := float(leg.distance)
            var center := front-direction*float(service.HALF_BODY_CENTRES)
            expect(service._rail_covers(corridor,center),key+" rail remains underneath the legacy consist")
            await physics_frame
            await physics_frame
            if corridor.route!="F":
                if corridor.route=="G": _g_calls += 1
                else: _sixth_shared_calls += 1
                _measure_legacy(service,corridor,deck,front,direction,track_side,key,station,prior_deck)
                station.queue_free()
                await process_frame
                continue
            _calls += 1
            var candidate := _candidate_corridor(corridor)
            var prospective_front := center+direction*candidate.half_body_centres
            var poses: Array[Transform3D] = service._physical_car_poses(candidate,prospective_front,direction,track_side)
            expect(service._rail_covers(candidate,center) and Passenger.formation_fits_platform(poses,deck,"R160B"),
                key+" the existing stock gate accepts this isolated berth with actual R160B pitch")
            _measure(service,corridor,deck,center,front,direction,track_side,key,station,prior_deck)
            station.queue_free()
            await process_frame
    expect(_calls==4*_targets.size(),"both directions at each station across both F schedule variants")
    var expected_g := 0
    for id: String in CULVER:
        if id in _targets: expected_g += 2
    expect(_g_calls==expected_g,"both directions at the selected stations shared with G")
    expect(_sixth_shared_calls==(4 if SIXTH_AVENUE_LOCAL in _targets else 0),
        "both FX and M directions share the same 14 St deck without losing legacy approaches")
    city.queue_free()
    await process_frame

func _candidate_corridor(corridor) -> Service.Corridor:
    # Never switch the running corridor. Reuse its exact unmodified rail in a temporary berth check.
    var candidate := Service.Corridor.new()
    candidate.route = corridor.route
    candidate.points = corridor.points
    candidate.metres = corridor.metres
    candidate.track_rights = corridor.track_rights
    candidate.track_widths = corridor.track_widths
    candidate.hidden_spans = corridor.hidden_spans
    candidate.turnout = corridor.turnout
    candidate.set_stock("R160B")
    return candidate


func _pose(service,corridor,at: float,track_side: float,car: int,stock: Dictionary) -> Transform3D:
    var a: Vector3 = service._track_point(corridor,at-float(stock.half_truck_span),track_side)
    var b: Vector3 = service._track_point(corridor,at+float(stock.half_truck_span),track_side)
    var heading := (b-a).normalized()*(-1.0 if car in [4,9] else 1.0)
    var right := heading.cross(Vector3.UP).normalized()
    return Transform3D(Basis(right,right.cross(heading),-heading),(a+b)*.5)

func _measure(service,corridor,deck: Dictionary,center: float,front: float,direction: int,
        track_side: float,key: String,station: Node3D,prior_deck: Dictionary) -> void:
    var stock := Stock.get_profile("R160B")
    var true_flank := signf(Passenger.platform_coordinates(service._track_point(corridor,center,track_side),deck).x)
    var all_r160 := true
    var clear_shell := true
    for car in 10:
        var at := center+(4.5-float(car))*float(stock.car_pitch)
        var pose := _pose(service,corridor,at,track_side,car,stock)
        var board := int(signf((deck.frame.basis.inverse()*pose.basis.x).x*true_flank))
        var role := Stock.car_kind("R160B",car)
        for door in Stock.door_slots("R160B",role,false,board):
            for width_sample: float in [door-float(stock.door_half_width),door,door+float(stock.door_half_width)]:
                _bay_samples += 1
                var sill := Passenger.platform_coordinates(
                    pose*Vector3(board*float(stock.threshold_x),float(stock.floor_y),width_sample),deck)
                var landing := Passenger.doorway_landing(pose,board,width_sample,deck,"R160B")
                var gap: float = float(deck.edge)-absf(sill.x)
                _min_sill = minf(_min_sill,gap)
                _max_sill = maxf(_max_sill,gap)
                if not landing.is_finite() or gap<.069 or gap>.091:
                    all_r160 = false
                else:
                    var local := station.to_local(landing)
                    if not _floor_at(station,local.x,local.z):
                        all_r160 = false
        for z: float in [-9.02,-6.79,-3.0,0.0,3.0,6.79,9.02]:
            var shell := Passenger.platform_coordinates(pose*Vector3(board*float(stock.half_width),1.18,z),deck)
            if absf(shell.x)>float(deck.edge)-.095:
                clear_shell = false
    expect(all_r160,key+" all 40 R160B bays have three physically floored landing samples and 80 mm nominal sill clearance")
    expect(clear_shell,key+" full-width R160B body stays out of the platform envelope")
    _measure_legacy(service,corridor,deck,front,direction,track_side,key,station,prior_deck)

func _measure_legacy(service,corridor,deck: Dictionary,front: float,direction: int,
        track_side: float,key: String,station: Node3D,prior_deck: Dictionary) -> void:
    var all_legacy := true
    var has_baseline := not prior_deck.is_empty()
    var previous_bays := 0
    for car in 10:
        var pose: Transform3D = service._physical_car_pose(corridor,front,direction,track_side,car)
        var sides := [-1,1] if has_baseline else [Passenger.platform_side(pose,deck)]
        for side: int in sides:
            var slots := Passenger.platform_door_slots(pose,side,deck)
            var required := Passenger.platform_door_slots(pose,side,prior_deck) if has_baseline else slots
            if not has_baseline and slots.size()!=3: all_legacy = false
            previous_bays += required.size()
            for z: float in required:
                if z not in slots:
                    all_legacy = false
                    continue
                var landing := Passenger.doorway_landing(pose,side,z,deck)
                var local := station.to_local(landing)
                if _floor_at(station,local.x,local.z): _stock_bays += 1
                else: all_legacy = false
    expect(previous_bays>=10 and all_legacy,key+" all previously usable R62A boarding bays retain physical floor")
