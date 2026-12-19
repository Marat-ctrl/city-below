extends RefCounted
## Deterministic game service over schematic GTFS corridors, not an MTA timetable.

const Rails := preload("res://scripts/manhattan/network_tracks.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const CAPE_LAT := 40.70078
const CAPE_LON := -74.01419
const METRES_LAT := 111047.0
const METRES_LON := 111320.0 * cos(deg_to_rad(CAPE_LAT))
const CAR_PITCH := 15.6464
const CAR_COUNT := 10
const HALF_TRUCK_SPAN := 5.35
const ACCELERATION := .92
const CRUISE := 15.6
const STATION_DWELL := 19.0
const END_DWELL := 24.0
const DEPARTURE_DWELL := 7.0
const TURN_TIME := 11.0
const TERMINAL_CLOSED_HOLD := 3.0
const DEPARTURE_PRIORITY := 12.0
const OFFSTAGE := 28.0
const HALF_BODY_CENTRES := .5 * CAR_PITCH * (CAR_COUNT - 1)
const HALF_CONSIST := .5 * CAR_PITCH * CAR_COUNT
enum Leg { RUNNING, DWELL, TURNBACK, OFFSTAGE }
const HEADWAY := 390.0
const WAIT_LEAD_SECONDS := 30.0
const SPACING_STEP := .20
const SPACING_CELL := 148.0
const SPACING_RANGE := 2.0*HALF_CONSIST+156.0
const SPACING_BUFFER := 5.0
const SPACING_BRAKE := .64
# R62A envelope, including its couplers. Compare with network_detail_car.gd.
const HALF_WIDTH := 1.35
const CAR_HEIGHT := 3.42
const STOP_RAIL_MARGIN := .12
const ANCHOR_RADIUS := 75.0
const OVERVIEW_TERMINAL_RADIUS := 120.0
# These are service endpoints in the Manhattan feed, not surveyed turnback geometry.
const TERMINAL_STOPS := {
    "1":["142"],"3":["301"],"6":["640"],"6X":["640"],"7":["726"],"7X":["726"],
    "A":["A02"],"C":["A09"],"E":["E01"],"GS":["901","902"],
    "J":["M23"],"Z":["M23"],"L":["L01"],"Q":["Q05"],"W":["R27"],
}


class Corridor:
    var route: String
    var variant: String
    var color: String
    var family: String
    var index: int
    var terminuses: Array
    var traffic_source: String
    var points := PackedVector3Array()
    var metres := PackedFloat64Array()
    var track_rights := PackedVector3Array()
    var track_widths := PackedFloat32Array()
    var hidden_spans: Array[Vector2] = []
    var turnouts_by_station: Dictionary[String,Dictionary] = {}
    # Kept for older inspection scripts that expect a single terminal.
    var turnout: Dictionary = {}
    var movements_by_direction: Dictionary[int,Array] = {}
    var profile: Dictionary = Stock.get_profile(Stock.LEGACY)
    var car_pitch := CAR_PITCH
    var car_count := CAR_COUNT
    var half_truck_span := HALF_TRUCK_SPAN
    var bogie_wheelbase := 0.0
    var half_body_centres := HALF_BODY_CENTRES
    var half_consist := HALF_CONSIST
    var half_width := HALF_WIDTH

    func set_stock(model_id: String) -> void:
        profile = Stock.get_profile(model_id)
        car_pitch = float(profile.car_pitch)
        car_count = Stock.consist_count(model_id,route)
        half_truck_span = float(profile.half_truck_span)
        bogie_wheelbase = float(profile.get("bogie_wheelbase",0.0))
        half_body_centres = .5 * car_pitch * (car_count-1)
        half_consist = .5 * car_pitch * car_count
        half_width = maxf(float(profile.half_width),float(profile.threshold_x))


class Run:
    var id: String
    var corridor: Corridor
    var shift: float
    var cycle: float
    var pace := 1.0
    var delay := 0.0
    var start_times := PackedFloat64Array()
    var legs: Array[Dictionary] = []


var _runs: Array[Run] = []
var _runs_by_id: Dictionary[String,Run] = {}
var _stop_names: Dictionary[String,String] = {}
var _calls_by_station: Dictionary[String,Array] = {}
var _calls_by_run: Dictionary[String,Array] = {}
var _spacing_at: Callable
var _guide_right: Callable
var _clock := 0.0
var _head_rows: Array[Dictionary] = []
var _spotted: Dictionary[String,Dictionary] = {}
var _stale := true
var _spacing_enabled := false
var _spacing_until := 0.0
var _paced_runs: Array[Run] = []
var _stock_reports: Dictionary = {}
var _longest_half_consist := HALF_CONSIST


func build(lines: Array, stops: Array, project: Callable, elevation: Callable,
        align_at: Callable = Callable(), spacing_at: Callable = Callable(),
        lead_at: Callable = Callable(), allows_span: Callable = Callable(),
        correct_path: Callable = Callable(), guide_right: Callable = Callable(),
        terminal_turnout: Callable = Callable(), stock_by_path: Dictionary = {},
        validate_stock_call: Callable = Callable(), allow_unready_stock := false) -> void:
    _runs.clear()
    _runs_by_id.clear()
    _spacing_enabled = false
    _spacing_until = 0.0
    _paced_runs.clear()
    _stock_reports.clear()
    _longest_half_consist = HALF_CONSIST
    for path_key: Variant in stock_by_path:
        _stock_reports[path_key] = _stock_report(String(stock_by_path[path_key]),"path_not_found")
    _stop_names.clear()
    _calls_by_station.clear()
    _calls_by_run.clear()
    for stop: Dictionary in stops:
        var stop_id := String(stop.id)
        _stop_names[stop_id] = String(stop.get("name",stop_id))
    _clock = 0.0
    _spacing_at = spacing_at
    _guide_right = guide_right
    _stale = true
    if not project.is_valid(): return
    var sampler := Rails.new()
    for line: Dictionary in lines:
        var route := String(line.get("id",""))
        var paths: Array = line.get("paths",[])
        for index: int in paths.size():
            var corridor := Corridor.new()
            corridor.route = route
            if route=="GS": corridor.set_stock(Stock.LEGACY)
            corridor.variant = Rails.path_variant(line,index)
            corridor.color = String(line.get("color","808183")).trim_prefix("#")
            corridor.family = sampler._family(route)
            corridor.index = index
            corridor.terminuses = line.get("turnback_stops",TERMINAL_STOPS.get(route,[]))
            corridor.traffic_source = "overview_only" if line.get("overview_only",false) \
                else String(line.get("traffic_source","manhattan_3d"))
            var grade := Rails.elevation_for_path(elevation,line,index)
            var source: PackedVector3Array = sampler._sample_path(paths[index],route,project,grade)
            if source.size() < 2: continue
            corridor.points = _aligned_points(source,corridor.family,align_at,lead_at,route,corridor.variant)
            if correct_path.is_valid():
                var revised: Variant = correct_path.call(route,corridor.points)
                if revised is PackedVector3Array and revised.size() >= 2:
                    corridor.points = revised
            if corridor.points.size() < 2: continue
            _mark_distances(corridor,allows_span)
            var path_calls: Dictionary = line.get("path_call_ids",{})
            var required: Array = path_calls.get(index,[])
            var calls := _locate_calls(corridor,stops,project,required)
            var trim: Dictionary = line.get("trim_bad_tail",{})
            if trim.has(index) and not calls.is_empty():
                _trim_tail(corridor,float(calls[-1].distance)+HALF_CONSIST+2.0,allows_span)
            if terminal_turnout.is_valid(): _bind_turnouts(corridor,terminal_turnout.call(route),calls)
            var legs: Array[Dictionary] = []
            var path_key := "%s:%d" % [route,index]
            if stock_by_path.has(path_key):
                legs = _stock_legs(corridor,calls,required,String(stock_by_path[path_key]),validate_stock_call,path_key,
                    allow_unready_stock)
            if legs.is_empty(): legs = _make_legs(corridor,calls)
            if not legs.is_empty(): _add_runs(corridor,legs)
    sampler.free()


func stock_path_reports() -> Dictionary:
    return _stock_reports.duplicate(true)


func _stock_report(model_id: String, reason: String) -> Dictionary:
    return {"requested_model":model_id,"active_model":Stock.LEGACY,"accepted":false,
        "forced":false,"reason":reason,"checked_calls":0,"failed_calls":[],"rail_issues":[]}


func _stock_legs(corridor: Corridor, calls: Array[Dictionary], required: Array,
        model_id: String, validate_call: Callable, path_key: String, allow_unready: bool) -> Array[Dictionary]:
    var report: Dictionary = _stock_reports[path_key]
    if Stock.get_profile(model_id).is_empty():
        report.reason = "unknown_model"
        return []
    if not Stock.is_candidate(corridor.route,model_id):
        report.reason = "unverified_assignment"
        return []
    if corridor.traffic_source == "overview_only":
        report.reason = "overview_only"
        return []
    if not validate_call.is_valid() or validate_call.get_argument_count() != 7:
        report.reason = "missing_platform_validator"
        return []
    if required.size() < 2:
        report.reason = "missing_verified_stop_pattern"
        return []
    corridor.set_stock(model_id)
    var legs := _make_legs(corridor,calls)
    if legs.is_empty():
        report.reason = "insufficient_rail_length"
    else:
        _check_stock_legs(corridor,legs,required,validate_call,report)
    if legs.is_empty() or (not allow_unready and not String(report.reason).is_empty()):
        corridor.set_stock(Stock.LEGACY)
        return []
    report.forced = not String(report.reason).is_empty()
    report.active_model = model_id
    report.accepted = true
    _longest_half_consist = maxf(_longest_half_consist,corridor.half_consist)
    return legs


func _check_stock_legs(corridor: Corridor, legs: Array[Dictionary], required: Array,
        validate_call: Callable, report: Dictionary) -> void:
    report.reason = ""
    var seen := {}
    var checked_turnbacks := {}
    for leg: Dictionary in legs:
        var station := String(leg.get("station_id",""))
        var direction := int(leg.direction)
        var at := float(leg.distance)
        match int(leg.kind):
            Leg.DWELL:
                seen[[station,direction]] = true
                var centre := at-direction*corridor.half_body_centres
                var failure := ""
                if not _rail_covers(corridor,centre):
                    failure = "rail_fit"
                else:
                    var poses := _physical_car_poses(corridor,at,direction,_physical_side(corridor,direction))
                    report.checked_calls += 1
                    var accepted: Variant = validate_call.call(corridor.route,corridor.index,station,direction,
                        String(leg.call_kind),poses,String(corridor.profile.id))
                    if not (accepted is bool and accepted): failure = "platform_fit"
                if not failure.is_empty():
                    report.failed_calls.append({"station_id":station,"direction":direction,
                        "call_kind":leg.call_kind,"reason":failure})
                    if String(report.reason).is_empty(): report.reason = failure
            Leg.RUNNING:
                var centre := at-direction*corridor.half_body_centres
                var end := centre+direction*float(leg.length)
                if not _rail_covers_interval(corridor,centre,end):
                    report.rail_issues.append({"reason":"incomplete_running_rail","direction":direction,
                        "from_m":centre,"to_m":end})
                    if String(report.reason).is_empty(): report.reason = "incomplete_running_rail"
            Leg.TURNBACK:
                checked_turnbacks[station] = true
                if not _has_terminal_road(corridor,station) or not _rail_covers(corridor,at):
                    _stock_turnback_issue(report,station,"missing_physical_turnback")
            Leg.OFFSTAGE:
                checked_turnbacks[station] = true
                _stock_turnback_issue(report,station,"offstage_reversal")
    for terminal: Variant in [required[0],required[-1]]:
        if terminal not in corridor.terminuses or checked_turnbacks.has(terminal): continue
        _stock_turnback_issue(report,String(terminal),"missing_physical_turnback")
    for station: Variant in required:
        for direction in [-1,1]:
            if seen.has([String(station),direction]): continue
            report.failed_calls.append({"station_id":station,"direction":direction,"reason":"missing_call"})
            if String(report.reason).is_empty(): report.reason = "missing_verified_call"


func _stock_turnback_issue(report: Dictionary, station: String, reason: String) -> void:
    report.rail_issues.append({"reason":reason,"station_id":station})
    if String(report.reason).is_empty(): report.reason = reason


func enable_spacing(seed := true) -> void:
    if _spacing_enabled: return
    if seed: _seed_spacing()
    _spacing_enabled = true
    _spacing_until = 0.0


func advance(delta: float) -> void:
    if not is_finite(delta) or delta <= 0.0: return
    if not _spacing_enabled:
        _clock += delta
        _stale = true
        return
    var remaining := delta
    while remaining > .0000001:
        if _spacing_until <= .0000001:
            _prepare_spacing()
            _spacing_until = SPACING_STEP
        var step := minf(remaining,_spacing_until)
        for run in _paced_runs:
            run.delay += (1.0-run.pace)*step
        _clock += step
        remaining -= step
        _spacing_until -= step
        _stale = true


func _spacing_cell(point: Vector3) -> Vector2i:
    return Vector2i(floori(point.x/SPACING_CELL),floori(point.z/SPACING_CELL))


func _spacing_sample(head: Dictionary) -> Dictionary:
    var run: Run = head.run
    var centre := float(head.distance)-int(head.direction)*run.corridor.half_body_centres
    var pose := _pose(run.corridor,centre,head.direction,head.track_side)
    return {"head":head,"centre":centre,"pose":pose}


func _spacing_body(sample: Dictionary) -> Dictionary:
    if not sample.has("body"):
        var head: Dictionary = sample.head
        var corridor: Corridor = head.run.corridor
        var cars: Array[Dictionary] = []
        for i in corridor.car_count:
            var car := _pose(corridor,float(head.distance)-int(head.direction)*corridor.car_pitch*i,
                head.direction,head.track_side)
            cars.append({"position":car.origin,"basis":car.basis})
        sample.body = {"consist_center":sample.pose.origin,"car_samples":cars,
            "model_id":corridor.profile.id,"cars":corridor.car_count}
    return sample.body


func _sharing_track(sample: Dictionary, other: Dictionary, along: float) -> bool:
    var head: Dictionary = sample.head
    var lead: Dictionary = other.head
    var run: Run = head.run
    var peer: Run = lead.run
    if head.direction == lead.direction and run.corridor == peer.corridor:
        return true
    var base: Transform3D = sample.pose
    var target: Transform3D = other.pose
    if base.basis.z.dot(target.basis.z) < .83 or absf(base.origin.y-target.origin.y) > 4.5: return false
    if absf((target.origin-base.origin).dot(base.basis.x)) > 38.0: return false
    var on_route := _pose(run.corridor,float(sample.centre)+int(head.direction)*along,
        head.direction,head.track_side)
    return absf((target.origin-on_route.origin).dot(on_route.basis.x)) < run.corridor.half_width+peer.corridor.half_width \
        and absf(target.origin.y-on_route.origin.y) < 2.6


func _crossing(sample: Dictionary, other: Dictionary) -> Vector2:
    var base: Transform3D = sample.pose
    var peer: Transform3D = other.pose
    var f := Vector2(-base.basis.z.x,-base.basis.z.z).normalized()
    var g := Vector2(-peer.basis.z.x,-peer.basis.z.z).normalized()
    var angle := f.cross(g)
    if absf(angle) < .24: return Vector2.INF
    var offset := Vector2(peer.origin.x-base.origin.x,peer.origin.z-base.origin.z)
    var from_a := offset.cross(g)/angle
    var from_b := offset.cross(f)/angle
    var a: Dictionary = sample.head
    var b: Dictionary = other.head
    var run_a: Run = a.run
    var run_b: Run = b.run
    if from_a < -run_a.corridor.half_consist-2.0 or from_b < -run_b.corridor.half_consist-2.0 \
            or maxf(from_a,from_b) > _spacing_range(run_a.corridor,run_b.corridor):
        return Vector2.INF
    var facing_a := _track_point(run_a.corridor,float(sample.centre)+from_a*int(a.direction),a.track_side)
    var facing_b := _track_point(run_b.corridor,float(other.centre)+from_b*int(b.direction),b.track_side)
    if absf(facing_a.y-facing_b.y)>3.4: return Vector2.INF
    if Vector2(facing_a.x-facing_b.x,facing_a.z-facing_b.z).length() > 3.1: return Vector2.INF
    return Vector2(from_a,from_b)


func _crossing_speed(sample: Dictionary, other: Dictionary) -> float:
    var point := _crossing(sample,other)
    var own_bounds := float(sample.head.run.corridor.half_consist)+1.65
    var peer_bounds := float(other.head.run.corridor.half_consist)+1.65
    if not point.is_finite() or point.x <= own_bounds or point.y < -peer_bounds: return CRUISE
    if point.y > peer_bounds:
        var lead: Dictionary = other.head
        if lead.dwell or lead.turnaround: return CRUISE
        var here := point.x-own_bounds
        var there := point.y-peer_bounds
        var own_eta := here/maxf(float(sample.head.nominal_speed),4.0)
        var their_eta := there/maxf(float(lead.nominal_speed),4.0)
        var their_release := their_eta+(2.0*peer_bounds+SPACING_BUFFER)/maxf(float(lead.nominal_speed),4.0)
        if own_eta > their_release+.25: return CRUISE
        if their_eta > own_eta+.65: return CRUISE
        if absf(own_eta-their_eta) <= .65 and String(sample.head.run.id)<String(lead.run.id): return CRUISE
    return sqrt(2.0*SPACING_BRAKE*maxf(0.0,point.x-own_bounds-SPACING_BUFFER))


# The departing train must not reappear inside an occupied berth. Reserve
# its full length before the hidden reversal or offstage interval ends.
func _reserve_departures(grid: Dictionary, planned: Dictionary) -> void:
    for run in _runs:
        if run.corridor.traffic_source == "overview_only": continue
        var now := _phase(run)
        var segment := _segment(run,now)
        var leg := run.legs[segment]
        if leg.kind != Leg.OFFSTAGE and leg.kind != Leg.TURNBACK: continue
        if leg.kind==Leg.TURNBACK and _has_terminal_road(run.corridor,String(leg.station_id)): continue
        var remaining := run.start_times[segment+1]-now
        if leg.kind == Leg.TURNBACK: remaining -= TERMINAL_CLOSED_HOLD
        if remaining <= 0.0 or remaining > SPACING_STEP+.000001: continue
        var next := run.legs[(segment+1)%run.legs.size()]
        var head := {"run":run,"distance":next.distance,"direction":next.direction,
            "track_side":_physical_side(run.corridor,int(next.direction))}
        if not _has_rail(head): continue
        var departure := _spacing_sample(head)
        var center: Vector3 = departure.pose.origin
        var cell := _spacing_cell(center)
        var busy := false
        for x in range(-2,3):
            for z in range(-2,3):
                for peer: Dictionary in grid.get(cell+Vector2i(x,z),[]):
                    if peer.head.run == run: continue
                    var reach := _consist_reach(run.corridor.half_consist,peer.head.run.corridor.half_consist)
                    if center.distance_squared_to(peer.pose.origin)>reach*reach: continue
                    if _consists_touch(_spacing_body(departure),_spacing_body(peer)):
                        busy = true
                        break
                if busy: break
            if busy: break
        if busy:
            planned[run.id] = 0.0
        else:
            if not grid.has(cell): grid[cell] = []
            grid[cell].append(departure)


# A converging leader can occupy the switch with its rear cars while its
# centre is already on another curve. Probe the actual rail, not a tangent.
func _merge_speed(sample: Dictionary, peer: Dictionary) -> float:
    var head: Dictionary = sample.head
    var run: Run = head.run
    var front: Transform3D = head.pose
    var own := run.corridor
    var other: Corridor = peer.head.run.corridor
    var reach := 123.0+maxf(0.0,other.half_consist-HALF_CONSIST)
    if front.origin.distance_squared_to(peer.pose.origin)>reach*reach: return CRUISE
    if front.basis.z.dot(peer.pose.basis.z)<.35: return CRUISE
    var occupied := _spacing_body(peer)
    var nearby := _car_reach(own.car_pitch,other.car_pitch)
    var envelope := Vector3(own.half_width,float(own.profile.car_height),own.car_pitch*.5)
    var peer_envelope := Vector3(other.half_width,float(other.profile.car_height),other.car_pitch*.5)
    for probe: float in [4.0,12.0,23.0,35.0]:
        var nose := _pose(run.corridor,float(head.distance)+probe*int(head.direction),head.direction,head.track_side)
        for car: Dictionary in occupied.car_samples:
            var delta: Vector3 = car.position-nose.origin
            if delta.length_squared()>nearby*nearby or not _cars_touch(delta,nose.basis,car.basis,
                    envelope,peer_envelope): continue
            return sqrt(2.0*SPACING_BRAKE*maxf(0.0,probe-SPACING_BUFFER))
    return CRUISE


func _berth_clearance(head: Dictionary, turnout: Dictionary = {}) -> float:
    var run: Run = head.run
    if turnout.is_empty(): turnout = run.corridor.turnout
    if turnout.is_empty(): return INF
    var advance := int(turnout.departure)
    var front := (float(head.distance)-float(turnout.gate))*advance
    var back := front-2.0*run.corridor.half_body_centres*int(head.direction)*advance
    return minf(front,back)-(run.corridor.half_consist-run.corridor.half_body_centres)


func _berth_key(run: Run, turnout: Dictionary = {}) -> String:
    if turnout.is_empty(): turnout = run.corridor.turnout
    if turnout.is_empty(): return ""
    return String(turnout.get("berth_key","%s:%s" % [run.corridor.route,turnout.station_id]))


func _prepare_spacing() -> void:
    _refresh_heads()
    var live: Array[Dictionary] = []
    var grid := {}
    var occupied_berths := {}
    for head: Dictionary in _head_rows:
        var run: Run = head.run
        if run.corridor.traffic_source == "overview_only" or not head.rail_visible or not _has_rail(head):
            continue
        var sample := _spacing_sample(head)
        live.append(sample)
        for turnout: Dictionary in run.corridor.turnouts_by_station.values():
            var clearance := _berth_clearance(head,turnout)
            if clearance<=0.0:
                var key := _berth_key(run,turnout)
                if not occupied_berths.has(key) or clearance<float(occupied_berths[key].clearance):
                    occupied_berths[key] = {"run":run,"clearance":clearance}
        var cell := _spacing_cell(sample.pose.origin)
        if not grid.has(cell): grid[cell] = []
        grid[cell].append(sample)
    var planned := {}
    for sample: Dictionary in live:
        var head: Dictionary = sample.head
        if head.dwell or head.turnaround: continue
        var run: Run = head.run
        var base: Transform3D = sample.pose
        var forward := -base.basis.z
        var cell := _spacing_cell(base.origin)
        var allowed := CRUISE
        for turnout: Dictionary in run.corridor.turnouts_by_station.values():
            if int(head.direction)==int(turnout.departure): continue
            var owner: Dictionary = occupied_berths.get(_berth_key(run,turnout),{})
            if not owner.is_empty() and owner.run!=run:
                var stopping_room := maxf(0.0,_berth_clearance(head,turnout)-SPACING_BUFFER)
                allowed = minf(allowed,sqrt(2.0*SPACING_BRAKE*stopping_room))
                if stopping_room<2.0: allowed = minf(allowed,stopping_room*.60)
        var nominal := maxf(float(head.nominal_speed),.75)
        var scan := ceili((run.corridor.half_consist+_longest_half_consist+156.0)/SPACING_CELL)
        for x in range(-scan,scan+1):
            for z in range(-scan,scan+1):
                var bin := cell+Vector2i(x,z)
                if not grid.has(bin): continue
                for other: Dictionary in grid[bin]:
                    if other.head.run == run: continue
                    var peer: Transform3D = other.pose
                    var ahead := (peer.origin-base.origin).dot(forward)
                    var peer_run: Run = other.head.run
                    var reach := _spacing_range(run.corridor,peer_run.corridor)
                    if ahead <= 0.0 or ahead > reach: continue
                    if run.corridor == peer_run.corridor and head.direction == other.head.direction:
                        ahead = (float(other.centre)-float(sample.centre))*int(head.direction)
                        if ahead <= 0.0 or ahead > reach: continue
                    if not _sharing_track(sample,other,ahead):
                        allowed = minf(allowed,_crossing_speed(sample,other))
                        if ahead > 35.0 and run.corridor != peer_run.corridor:
                            allowed = minf(allowed,_merge_speed(sample,other))
                        continue
                    var gap := ahead-(run.corridor.half_consist+peer_run.corridor.half_consist)
                    var leader_speed := maxf(0.0,float(other.head.speed)*forward.dot(-peer.basis.z))
                    var safe_speed := leader_speed+sqrt(2.0*SPACING_BRAKE*maxf(0.0,gap-SPACING_BUFFER))
                    if gap < SPACING_BUFFER+2.0:
                        safe_speed = minf(safe_speed,maxf(0.0,leader_speed*.86+(gap-SPACING_BUFFER)*.55))
                    allowed = minf(allowed,safe_speed)
        planned[run.id] = clampf(allowed/nominal,0.0,1.0)
    _reserve_departures(grid,planned)
    _paced_runs.clear()
    for run in _runs:
        var desired := float(planned.get(run.id,1.0))
        run.pace = minf(desired,run.pace+.20)
        if run.pace < .99999: _paced_runs.append(run)
    _stale = true


func _seed_spacing() -> void:
    # Separate any initially overlapping consists before the scene is visible.
    var accepted := {}
    var occupied_berths := {}
    for run in _runs:
        if run.corridor.traffic_source == "overview_only": continue
        for attempt in 38:
            var phase := _phase(run)
            var segment := _segment(run,phase)
            var leg := run.legs[segment]
            if leg.kind == Leg.OFFSTAGE: break
            var distance := float(leg.distance)
            var direction := int(leg.direction)
            var side := _physical_side(run.corridor,direction)
            var elapsed := phase-run.start_times[segment]
            if leg.kind == Leg.RUNNING:
                distance += direction*_running_motion(leg,elapsed).x
            elif leg.kind == Leg.TURNBACK:
                if not _has_terminal_road(run.corridor,String(leg.station_id)): break
                side = float(run.corridor.turnouts_by_station[String(leg.station_id)].berth_side)
                if elapsed>=.5*float(leg.duration): direction *= -1
                distance += direction*run.corridor.half_body_centres
            var head := {"run":run,"distance":distance,"direction":direction,"track_side":side}
            if not _has_rail(head): break
            var in_berths: Array[String] = []
            var busy := false
            for turnout: Dictionary in run.corridor.turnouts_by_station.values():
                if _berth_clearance(head,turnout)>0.0: continue
                var key := _berth_key(run,turnout)
                if occupied_berths.has(key):
                    busy = true
                    break
                in_berths.append(key)
            if busy:
                run.shift -= 5.4
                continue
            head.pose = _pose(run.corridor,distance,direction,side)
            var sample := _spacing_sample(head)
            var pose: Transform3D = sample.pose
            var cell := _spacing_cell(pose.origin)
            var conflict := false
            var cells := ceili((run.corridor.half_consist+_longest_half_consist+SPACING_BUFFER)/SPACING_CELL)
            for x in range(-cells,cells+1):
                for z in range(-cells,cells+1):
                    for other: Dictionary in accepted.get(cell+Vector2i(x,z),[]):
                        var delta: Vector3 = other.pose.origin-pose.origin
                        var along := delta.dot(-pose.basis.z)
                        var peer_half := float(other.head.run.corridor.half_consist)
                        var own_half := run.corridor.half_consist
                        var span := own_half+peer_half
                        if absf(along)<span+SPACING_BUFFER and _sharing_track(sample,other,along):
                            conflict = true
                        elif delta.length_squared()<pow(span+3.0,2):
                            if _consists_touch(_spacing_body(sample),_spacing_body(other)):
                                conflict = true
                            var crossing := _crossing(sample,other)
                            if crossing.is_finite() and absf(crossing.x)<own_half+2.0 and absf(crossing.y)<peer_half+2.0:
                                conflict = true
                if conflict: break
            if not conflict:
                if not accepted.has(cell): accepted[cell] = []
                accepted[cell].append(sample)
                for key: String in in_berths: occupied_berths[key] = true
                break
            run.shift -= 5.4
    _stale = true


func pose_at(id: String, offset_m: float) -> Transform3D:
    _refresh_heads()
    if not _spotted.has(id): return Transform3D.IDENTITY
    var head := _spotted[id]
    var run: Run = head.run
    return _pose(run.corridor,float(head.distance)-offset_m*int(head.direction),head.direction,head.track_side)


func bogie_pose_at(id: String, offset_m: float) -> Transform3D:
    _refresh_heads()
    var head: Dictionary = _spotted.get(id,{})
    if head.is_empty(): return Transform3D(Basis.IDENTITY,Vector3.INF)
    var run: Run = head.run
    var direction := int(head.direction)
    return _bogie_pose(run.corridor,float(head.distance)-offset_m*direction,direction,head.track_side)

func ride_state(train_id: String, car_index: int = 0) -> Dictionary:
    var run: Run = _runs_by_id.get(train_id)
    if run == null or car_index < 0 or car_index >= run.corridor.car_count: return {}
    _refresh_heads()
    var phase := _phase(run)
    var segment := _segment(run,phase)
    var leg := run.legs[segment]
    var phase_tag := ["running","dwell","turnback","offstage"][int(leg.kind)] as String
    var station := String(leg.station_id) if leg.kind != Leg.OFFSTAGE else ""
    var previous := station if not station.is_empty() else _previous_station(run,segment)
    var following := _following_station(run,segment,station)
    var head: Dictionary = _spotted.get(train_id,{})
    var direction := int(head.get("direction",leg.direction))
    var pose := Transform3D.IDENTITY
    var heading := Vector3.ZERO
    var physical := false
    if not head.is_empty():
        # Keep the same car and its local frame when the other end becomes the front.
        pose = _physical_car_pose(run.corridor,float(head.distance),direction,head.track_side,car_index)
        heading = -pose.basis.z*direction
        physical = run.corridor.traffic_source != "overview_only" and _has_rail(head)
    var dwell: bool = leg.kind == Leg.DWELL
    var turnback: bool = leg.kind == Leg.TURNBACK
    var call_kind := String(leg.get("call_kind",""))
    var exit_only := dwell and _exit_only(call_kind)
    var model_id := String(run.corridor.profile.id)
    return {"id":train_id,"route":run.corridor.route,"pose":pose,"has_pose":not head.is_empty(),
        "destination_id":_destination_at(leg,direction),"model_id":model_id,"cars":run.corridor.car_count,"car_index":car_index,
        "car_kind":Stock.car_kind(model_id,car_index),"cab_reversed":Stock.cab_reversed(model_id,car_index),
        "direction":direction,"heading":heading,"station_id":station,"last_station_id":previous,
        "next_station_id":following,"phase":phase_tag,"physical":physical,
        "visible":physical and bool(head.get("rail_visible",false)),"dwell":dwell,"turnaround":turnback,
        "physical_turnback":_has_terminal_road(run.corridor,station),
        "boards":physical and dwell and not exit_only,"exit_only":exit_only,
        "departs_in":run.start_times[segment+1]-phase if dwell else 0.0,
        "speed":float(head.get("speed",0.0)),"call_kind":call_kind,
        "signal_hold":leg.kind == Leg.RUNNING and run.pace < .999}


func ride_candidates(station_id: String) -> Array[Dictionary]:
    var rows: Array[Dictionary] = []
    if station_id.is_empty(): return rows
    _refresh_heads()
    for call_at: Dictionary in _calls_by_station.get(station_id,[]):
        var run: Run = call_at.run
        if not _show_call(call_at,false): continue
        var head: Dictionary = _spotted.get(run.id,{})
        if head.is_empty() or head.segment != call_at.index: continue
        rows.append(ride_state(run.id))
    return rows


func ride_row(train_id: String) -> Dictionary:
    _refresh_heads()
    var head: Dictionary = _spotted.get(train_id,{})
    if head.is_empty() or head.run.corridor.traffic_source == "overview_only": return {}
    return _payload(head)


# Only the passenger's terminal snapshot needs its running gear pinned. Ordinary
# service rows keep the existing lazy, observer-side sampler.
func held_ride_row(train_id: String) -> Dictionary:
    var row := ride_row(train_id)
    if row.is_empty() or String(row.model_id) != "R211T": return row
    var head: Dictionary = _spotted[train_id]
    var corridor: Corridor = head.run.corridor
    var direction := int(head.direction)
    var side := float(head.track_side)
    for i: int in row.car_samples.size():
        var centre := float(head.distance)-direction*corridor.car_pitch*i
        row.car_samples[i]["held_front_truck"] = _bogie_pose(corridor,
            centre+direction*corridor.half_truck_span,direction,side)
        row.car_samples[i]["held_rear_truck"] = _bogie_pose(corridor,
            centre-direction*corridor.half_truck_span,direction,side)
    row["holds_running_gear"] = true
    return row


func _previous_station(run: Run, segment: int) -> String:
    for i in range(segment-1,-1,-1):
        var leg := run.legs[i]
        if leg.kind == Leg.DWELL: return String(leg.station_id)
    return ""


func _following_station(run: Run, segment: int, station: String) -> String:
    if run.legs[segment].kind == Leg.OFFSTAGE or _exit_only(run.legs[segment].get("call_kind","")):
        return ""
    for i in range(segment+1,run.legs.size()):
        var leg := run.legs[i]
        if leg.kind == Leg.OFFSTAGE: break
        if leg.kind == Leg.DWELL and leg.station_id != station: return String(leg.station_id)
    return ""


func _exit_only(call_kind: String) -> bool:
    return call_kind == "terminal_arrival" or call_kind == "crop_arrival"


func map_snapshot(include_cars := true) -> Array[Dictionary]:
    _refresh_heads()
    var rows: Array[Dictionary] = []
    for head: Dictionary in _head_rows:
        rows.append(_payload(head,include_cars))
    return rows


func sample_near(world_position: Vector3, radius: float = 420.0, height_range: float = 4.8,
        routes: Array = [], prefer_trains: Array = []) -> Array[Dictionary]:
    _refresh_heads()
    var neighbors: Array[Dictionary] = []
    var radius_squared := radius * radius
    for head: Dictionary in _head_rows:
        var corridor: Corridor = head.run.corridor
        if corridor.traffic_source == "overview_only": continue
        if not routes.is_empty() and corridor.route not in routes: continue
        if not head.rail_visible or not _has_rail(head): continue
        var pose: Transform3D = head.pose
        var delta := pose.origin-world_position
        if absf(delta.y)>height_range or delta.length_squared()>radius_squared:
            if delta.length_squared()>pow(radius+2.0*corridor.half_body_centres,2): continue
            if not _car_is_near(head,world_position,radius_squared,height_range): continue
        neighbors.append(head)
    var preferred := {}
    for train_id in prefer_trains:
        preferred[String(train_id)] = true
    neighbors.sort_custom(func (a: Dictionary,b: Dictionary) -> bool:
        # Keep a visible consist when two schedules briefly use the same rendered track.
        var a_id := String(a.run.id)
        var b_id := String(b.run.id)
        var a_drawn := preferred.has(a_id)
        var b_drawn := preferred.has(b_id)
        if a_drawn != b_drawn: return a_drawn
        # A visible dweller must not lose its berth to another previously
        # drawn train that still has the temporary departure priority.
        if a_drawn and bool(a.dwell) != bool(b.dwell): return bool(a.dwell)
        if a.station_priority != b.station_priority: return a.station_priority
        return a_id < b_id)
    var rows: Array[Dictionary] = []
    for head: Dictionary in neighbors:
        var row := _payload(head)
        if not _overlaps_visible_consist(row,rows):
            rows.append(row)
    rows.sort_custom(func (a: Dictionary,b: Dictionary) -> bool:
        return world_position.distance_squared_to(a.position)<world_position.distance_squared_to(b.position))
    return rows


func _car_is_near(head: Dictionary, eye: Vector3, radius_squared: float, height_range: float) -> bool:
    var run: Run = head.run
    var direction := int(head.direction)
    for i in range(1,run.corridor.car_count):
        var point := _track_point(run.corridor,float(head.distance)-direction*run.corridor.car_pitch*i,head.track_side)
        var separation := point-eye
        if absf(separation.y)<=height_range and separation.length_squared()<=radius_squared:
            return true
    return false


func next_arrivals(station_id: String, limit: int = 8, routes: Array = [], direction: int = 0,
        include_overview := false) -> Array[Dictionary]:
    var rows: Array[Dictionary] = []
    if limit <= 0 or direction < -1 or direction > 1: return rows
    for call_at: Dictionary in _calls_by_station.get(station_id,[]):
        var run: Run = call_at.run
        if not routes.is_empty() and run.corridor.route not in routes: continue
        if not _show_call(call_at,include_overview): continue
        if direction != 0 and int(run.legs[call_at.index].direction) != direction: continue
        rows.append(_estimate(call_at))
    _set_headways(rows)
    rows.sort_custom(_arrival_before)
    rows.resize(mini(limit,rows.size()))
    return rows


func next_boardable_arrival(station_id: String, accepts_doors: Callable = Callable()) -> Dictionary:
    var call_at := _nearest_boardable_call(station_id,accepts_doors)
    if call_at.is_empty(): return {}
    var row := _estimate(call_at)
    row.erase("_period")
    return row


func skip_to_boardable_arrival(station_id: String, accepts_doors: Callable = Callable()) -> Dictionary:
    var call_at := _nearest_boardable_call(station_id,accepts_doors)
    if call_at.is_empty(): return {}
    var row := _estimate(call_at)
    var skip := maxf(0.0,float(row.seconds)-WAIT_LEAD_SECONDS)
    if skip > .000001:
        advance(skip)
        row = _estimate(call_at)
    else:
        skip = 0.0
    row.erase("_period")
    row["advanced_seconds"] = skip
    return row


func _nearest_boardable_call(station_id: String, accepts_doors: Callable) -> Dictionary:
    var best := {}
    var best_row := {}
    for call_at: Dictionary in _calls_by_station.get(station_id,[]):
        if not _show_call(call_at,false): continue
        var run: Run = call_at.run
        var leg := run.legs[int(call_at.index)]
        if _exit_only(String(leg.call_kind)): continue
        var row := _estimate(call_at)
        if not best_row.is_empty() and not _arrival_before(row,best_row): continue
        if accepts_doors.is_valid():
            var direction := int(leg.direction)
            var side := _physical_side(run.corridor,direction)
            var cars := _physical_car_poses(run.corridor,float(leg.distance),direction,side)
            var accepts: bool = bool(accepts_doors.call(cars,String(run.corridor.profile.id))) \
                if accepts_doors.get_argument_count() >= 2 else bool(accepts_doors.call(cars))
            if not accepts: continue
        best = call_at
        best_row = row
    return best


func next_calls(train_id: String, limit: int = 8, include_overview := false) -> Array[Dictionary]:
    var rows: Array[Dictionary] = []
    if limit <= 0: return rows
    for call_at: Dictionary in _calls_by_run.get(train_id,[]):
        if _show_call(call_at,include_overview):
            var row := _estimate(call_at)
            row.erase("_period")
            rows.append(row)
    rows.sort_custom(_arrival_before)
    rows.resize(mini(limit,rows.size()))
    return rows


func _show_call(call_at: Dictionary, include_overview: bool) -> bool:
    var run: Run = call_at.run
    if run.corridor.traffic_source == "overview_only": return include_overview
    return call_at.has_rail


func _estimate(call_at: Dictionary) -> Dictionary:
    var run: Run = call_at.run
    var index := int(call_at.index)
    var stop_leg := run.legs[index]
    var begins := run.start_times[index]
    var ends := run.start_times[index+1]
    var phase := _phase(run)
    var is_here := phase >= begins and phase < ends
    var eta := 0.0 if is_here else fposmod(begins-phase,run.cycle)
    var departs := ends-phase if is_here else eta+ends-begins
    var station := String(stop_leg.station_id)
    var destination_id := String(stop_leg.destination_id)
    var destination: String = _stop_names.get(destination_id,destination_id)
    var role := String(stop_leg.call_kind)
    var terminates: bool = stop_leg.destination_is_terminal
    var ends_here := _exit_only(role)
    return {"id":run.id,"train_id":run.id,"route":run.corridor.route,"color":run.corridor.color,
        "path":run.corridor.index,"direction":int(stop_leg.direction),"station_id":station,
        "destination_id":destination_id,"destination_name":destination,"destination":destination,
        "destination_is_terminal":terminates,"continues_off_map":not terminates,
        "eta_seconds":eta,"seconds":eta,"departure_eta_seconds":departs,"headway_seconds":run.cycle,
        "at_station":is_here,"boards":not ends_here,"turnback":role == "terminal_departure",
        "call_kind":role,"traffic_source":run.corridor.traffic_source,
        "model_id":run.corridor.profile.id,"cars":run.corridor.car_count,"_period":run.cycle}


func _arrival_before(a: Dictionary, b: Dictionary) -> bool:
    if a.seconds != b.seconds: return float(a.seconds) < float(b.seconds)
    if a.departure_eta_seconds != b.departure_eta_seconds:
        return float(a.departure_eta_seconds) < float(b.departure_eta_seconds)
    if a.id != b.id: return String(a.id) < String(b.id)
    return int(a.direction) < int(b.direction)


func _set_headways(rows: Array[Dictionary]) -> void:
    var patterns := {}
    for row: Dictionary in rows:
        var key := "%s:%d:%d:%s" % [row.route,row.path,row.direction,row.call_kind]
        if not patterns.has(key): patterns[key] = []
        patterns[key].append(row)
    for group: Array in patterns.values():
        group.sort_custom(func (a: Dictionary,b: Dictionary) -> bool:
            return float(a.departure_eta_seconds) < float(b.departure_eta_seconds))
        for i in group.size():
            var row: Dictionary = group[i]
            var departure := float(row.departure_eta_seconds)
            var after := INF
            for following: Dictionary in group:
                var candidate := float(following.departure_eta_seconds)
                if candidate <= departure: candidate += float(following._period)
                if candidate > departure: after = minf(after,candidate)
            row["headway_seconds"] = after-departure
    for row: Dictionary in rows:
        row.erase("_period")


func _aligned_points(source: PackedVector3Array, family: String, align_at: Callable, lead_at: Callable,
        route := "", variant := "") -> PackedVector3Array:
    if lead_at.is_valid():
        var start: Vector3 = lead_at.call(source[0],family,source[0]-source[1])
        var finish: Vector3 = lead_at.call(source[-1],family,source[-1]-source[-2])
        if start.distance_to(source[0]) > 1.0: source.insert(0,start)
        if finish.distance_to(source[-1]) > 1.0: source.append(finish)
    return Rails.align_path(source,align_at,family,route,variant)

func _mark_distances(corridor: Corridor, allows_span: Callable) -> void:
    corridor.metres.resize(corridor.points.size())
    corridor.hidden_spans.clear()
    var linked := PackedByteArray()
    linked.resize(corridor.points.size()+1)
    for i in range(1,corridor.points.size()):
        var a := corridor.points[i-1]
        var b := corridor.points[i]
        var start := corridor.metres[i-1]
        var finish := start+a.distance_to(b)
        if allows_span.is_valid() and not allows_span.call(a,b,corridor.family):
            corridor.hidden_spans.append(Vector2(start,finish))
        else:
            linked[i] = 1
        corridor.metres[i] = finish
    corridor.track_rights = Rails.rail_frames(corridor.points,linked,corridor.metres)
    if _guide_right.is_valid():
        for i in corridor.points.size():
            corridor.track_rights[i] = _guide_right.call(corridor.route,corridor.points[i],corridor.track_rights[i])
    corridor.track_widths.resize(corridor.points.size())
    for i in corridor.points.size():
        corridor.track_widths[i] = Rails.width_at(_spacing_at,corridor.points[i],corridor.family,corridor.route,corridor.variant)


func _bind_turnouts(corridor: Corridor, authored: Variant, calls: Array[Dictionary]) -> void:
    var candidates: Array = authored if authored is Array else [authored]
    for entry: Variant in candidates:
        if not entry is Dictionary or entry.is_empty(): continue
        var station := String(entry.get("station_id",""))
        if station not in corridor.terminuses: continue
        var chain := INF
        for call_at: Dictionary in calls:
            if String(call_at.id) != station: continue
            chain = float(call_at.distance)
            break
        if not is_finite(chain): continue
        if entry.has("diagonals"):
            _bind_passenger_crossover(corridor,entry,chain)
        elif entry.has("movement_path"):
            _bind_passenger_movement(corridor,entry,chain)
        else:
            _bind_legacy_turnout(corridor,entry)


func _register_turnout(corridor: Corridor, turnout: Dictionary) -> void:
    var id := String(turnout.station_id)
    if corridor.turnouts_by_station.has(id): return
    corridor.turnouts_by_station[id] = turnout
    if corridor.turnout.is_empty(): corridor.turnout = turnout
    var direction := int(turnout.movement_direction)
    if not corridor.movements_by_direction.has(direction):
        corridor.movements_by_direction[direction] = []
    corridor.movements_by_direction[direction].append(turnout)


func _bind_legacy_turnout(corridor: Corridor, authored: Dictionary) -> void:
    var first := _exact_vertex(corridor.points,authored.begin)
    var last := _exact_vertex(corridor.points,authored.end)
    if first<0 or last<0 or first==last: return
    var departure := 1 if last>first else -1
    var start_side := signf(corridor.track_rights[first].dot(authored.right)*-departure)
    var near: Vector3 = authored.begin+authored.right*start_side*float(authored.half_width)
    var far: Vector3 = authored.end-authored.right*start_side*float(authored.half_width)
    if near.distance_to(_track_point(corridor,corridor.metres[first],-departure))>.038: return
    if far.distance_to(_track_point(corridor,corridor.metres[last],departure))>.038: return
    var turnout := authored.duplicate()
    turnout.merge({"first":first,"last":last,"departure":departure,"start_side":start_side,
        "berth_side":-departure,"movement_direction":departure,"gate":corridor.metres[last]+departure*12.0})
    _register_turnout(corridor,turnout)


func _bind_passenger_crossover(corridor: Corridor, published: Dictionary, berth_chain: float) -> void:
    var diagonals: Array[Dictionary] = []
    var movement: Dictionary = {}
    var gate := -INF
    var on_arrival := bool(published.get("movement_on_arrival",false))
    var direction_check := 1 if on_arrival else -1
    for source: PackedVector3Array in published.diagonals:
        var oriented := _orient_turnout(corridor,published,source,berth_chain,on_arrival)
        var road := _fit_crossover_diagonal(corridor,oriented)
        if road.is_empty(): return
        diagonals.append(road)
        if road.entry_side==road.direction*direction_check: movement=road
        gate = maxf(gate,float(road.start)*int(road.direction)*-direction_check)
        gate = maxf(gate,float(road.finish)*int(road.direction)*-direction_check)
    if diagonals.size()!=2 or movement.is_empty() or diagonals[0].entry_side==diagonals[1].entry_side: return
    _register_turnout(corridor,_passenger_turnout(published,movement,diagonals,gate,on_arrival))


func _bind_passenger_movement(corridor: Corridor, published: Dictionary, berth_chain: float) -> void:
    var on_arrival := bool(published.get("movement_on_arrival",false))
    var oriented := _orient_turnout(corridor,published,published.movement_path,berth_chain,on_arrival)
    var movement := _fit_crossover_diagonal(corridor,oriented,true)
    var phase := 1 if on_arrival else -1
    if movement.is_empty() or movement.entry_side!=movement.direction*phase: return
    var departure := -int(movement.direction)*phase
    var gate := maxf(float(movement.start)*departure,float(movement.finish)*departure)
    _register_turnout(corridor,_passenger_turnout(published,movement,[movement],gate,on_arrival))


func _orient_turnout(corridor: Corridor, published: Dictionary, source: PackedVector3Array,
        berth_chain: float, on_arrival: bool) -> PackedVector3Array:
    if source.size()<2 or not bool(published.get("orient_away_from_berth",false)): return source
    var first := _horizontal_chainage(corridor,source[0])
    var last := _horizontal_chainage(corridor,source[-1])
    if (absf(berth_chain-first)>absf(berth_chain-last)) == on_arrival: return source
    var oriented := source.duplicate()
    oriented.reverse()
    return oriented


func _passenger_turnout(published: Dictionary, movement: Dictionary, roads: Array[Dictionary],
        gate: float, on_arrival: bool) -> Dictionary:
    var direction := int(movement.direction)
    var departure := -direction if on_arrival else direction
    var berth_side := -int(movement.entry_side) if on_arrival else int(movement.entry_side)
    return {"station_id":published.station_id,"berth_key":published.berth_key,
        "departure":departure,"berth_side":berth_side,"movement_direction":direction,
        "gate":(gate+12.0)*departure,"departure_road":movement,"diagonals":roads}


func _fit_crossover_diagonal(corridor: Corridor, source: PackedVector3Array,
        preserve_middle := false) -> Dictionary:
    if source.size()<2: return {}
    var start := _horizontal_chainage(corridor,source[0])
    var finish := _horizontal_chainage(corridor,source[-1])
    if absf(finish-start)<24.0: return {}
    var direction := 1 if finish>start else -1
    var side := _nearer_road(corridor,start,source[0])
    if side==_nearer_road(corridor,finish,source[-1]): return {}
    var entry := _track_point(corridor,start,side)
    var exit := _track_point(corridor,finish,-side)
    var entry_shift := (entry-source[0]).slide(Vector3.UP)
    var exit_shift := (exit-source[-1]).slide(Vector3.UP)
    var max_fit := maxf(entry_shift.length(),exit_shift.length())
    if max_fit > (2.05 if preserve_middle else 7.5): return {}
    var marks := PackedFloat64Array()
    var controls := PackedVector3Array()
    for i in source.size():
        var at := _horizontal_chainage(corridor,source[i])
        var mix := (at-start)/(finish-start)
        var correction := entry_shift.lerp(exit_shift,mix)
        if preserve_middle:
            correction = entry_shift*(1.0-smoothstep(0.0,.22,mix))+exit_shift*smoothstep(.78,1.0,mix)
        var point := source[i]+correction
        point.y = _sample_center(corridor,at).y
        marks.append(at*direction)
        controls.append(point)
    var tangents := PackedVector3Array()
    tangents.append((_track_point(corridor,start+direction*.4,side)-_track_point(corridor,start-direction*.4,side))/.8)
    for i in range(1,controls.size()-1):
        var chord := marks[i+1]-marks[i-1]
        if marks[i]<=marks[i-1] or marks[i]>=marks[i+1]: return {}
        tangents.append((controls[i+1]-controls[i-1])/chord)
    tangents.append((_track_point(corridor,finish+direction*.4,-side)-_track_point(corridor,finish-direction*.4,-side))/.8)
    var samples := PackedVector3Array()
    var chain := PackedFloat64Array()
    for i in range(1,controls.size()):
        var span := marks[i]-marks[i-1]
        var cuts := ceili(span/.35)
        for cut in cuts:
            var t := float(cut)/cuts
            var at := lerpf(marks[i-1],marks[i],t)*direction
            var ease := t*t*(3.0-2.0*t)
            var point := controls[i-1].lerp(controls[i],ease)
            point += span*t*(1.0-t)*lerp(tangents[i-1],-tangents[i],t)
            point.y = _sample_center(corridor,at).y
            samples.append(point)
            chain.append(at*direction)
    samples.append(exit)
    chain.append(finish*direction)
    return {"start":start,"finish":finish,"direction":direction,"entry_side":side,"points":samples,
        "metres":chain,"max_xy_fit_m":max_fit}


func _nearer_road(corridor: Corridor, chain: float, point: Vector3) -> int:
    var a := (_track_point(corridor,chain,-1.0)-point).slide(Vector3.UP).length_squared()
    var b := (_track_point(corridor,chain,1.0)-point).slide(Vector3.UP).length_squared()
    return -1 if a<b else 1


func _horizontal_chainage(corridor: Corridor, point: Vector3) -> float:
    var nearest := INF
    var chain := 0.0
    for i in range(1,corridor.points.size()):
        var first := corridor.points[i-1]
        var step := (corridor.points[i]-first).slide(Vector3.UP)
        var region := (point-first).slide(Vector3.UP)
        var t := clampf(region.dot(step)/maxf(step.length_squared(),.00001),0.0,1.0)
        var gap := (region-step*t).length_squared()
        if gap>=nearest: continue
        nearest=gap
        chain=lerpf(corridor.metres[i-1],corridor.metres[i],t)
    return chain


func terminal_mesh_paths(station_id: String) -> Array[PackedVector3Array]:
    for run: Run in _runs:
        var corridor := run.corridor
        var turnout: Dictionary = corridor.turnouts_by_station.get(station_id,{})
        if not turnout.has("diagonals"): continue
        var paths: Array[PackedVector3Array] = []
        var lo := INF
        var hi := -INF
        for diagonal: Dictionary in turnout.diagonals:
            paths.append(diagonal.points)
            lo=minf(lo,minf(diagonal.start,diagonal.finish))
            hi=maxf(hi,maxf(diagonal.start,diagonal.finish))
        var samples := ceili((hi-lo+4.0)/.35)
        for side in [-1,1]:
            var through := PackedVector3Array()
            for i in samples+1: through.append(_track_point(corridor,lerpf(lo-2.0,hi+2.0,float(i)/samples),side))
            paths.append(through)
        return paths
    return []


static func _crossing_point(road: Dictionary, distance: float) -> Vector3:
    var at := distance*int(road.direction)
    var metres: PackedFloat64Array = road.metres
    var i := clampi(metres.bsearch(at),1,metres.size()-1)
    var t := (at-metres[i-1])/maxf(metres[i]-metres[i-1],.001)
    return road.points[i-1].lerp(road.points[i],t)


static func _exact_vertex(points: PackedVector3Array, at: Vector3) -> int:
    for i in points.size():
        if points[i].distance_squared_to(at)<.000030: return i
    return -1


static func _physical_side(corridor: Corridor, direction: int) -> float:
    if corridor.movements_by_direction.has(direction): return 2.0*direction
    return float(direction)


static func _has_terminal_road(corridor: Corridor, station: String) -> bool:
    return corridor.turnouts_by_station.has(station)


func _trim_tail(corridor: Corridor, until: float, allows_span: Callable) -> void:
    if until >= corridor.metres[-1]: return
    var last := _sample_center(corridor,until)
    var keep := corridor.metres.bsearch(until)
    if keep < 2: return
    corridor.points.resize(keep)
    corridor.points.append(last)
    corridor.hidden_spans.clear()
    _mark_distances(corridor,allows_span)


func _locate_calls(corridor: Corridor, stops: Array, project: Callable, required: Array = []) -> Array[Dictionary]:
    var nearest_per_complex := {}
    for stop: Dictionary in stops:
        if corridor.route not in stop.get("routes",[]): continue
        if not required.is_empty() and stop["id"] not in required: continue
        var point: Vector3 = project.call(float(stop["lat"]),float(stop["lon"]))
        var closest := _closest_along(corridor,point)
        var id := String(stop["id"])
        # A source shape can end short of its documented final stop (Q05). The map
        # can keep the call, whereas physical boards still require nearby rails.
        var authored_end := not required.is_empty() and id in [required[0],required[-1]]
        var radius := OVERVIEW_TERMINAL_RADIUS if corridor.traffic_source == "overview_only" and authored_end else ANCHOR_RADIUS
        if closest.y > radius*radius: continue
        var complex := String(stop.get("complex",id))
        if complex.is_empty(): complex = id
        if nearest_per_complex.has(complex) and float(nearest_per_complex[complex].offset)<=closest.y: continue
        var distance := closest.x
        var platform: Vector3 = stop.get("service_platform_center",Vector3.INF)
        if platform.is_finite() and corridor.traffic_source != "overview_only":
            var deck := _closest_along(corridor,platform,distance)
            if deck.y < ANCHOR_RADIUS*ANCHOR_RADIUS and absf(deck.x-distance)<150.0:
                distance = deck.x
        var berth := {"id":id,"distance":distance,"offset":closest.y}
        var stagger := float(stop.get("service_stagger_m",0.0))
        if stagger>0.0 and corridor.traffic_source!="overview_only":
            berth["directional_distances"] = _directional_berths(corridor,stop.service_platform_frame,stagger,distance)
        nearest_per_complex[complex] = berth
    var calls: Array[Dictionary] = []
    for call_at: Dictionary in nearest_per_complex.values(): calls.append(call_at)
    calls.sort_custom(func (a: Dictionary,b: Dictionary) -> bool: return a.distance<b.distance)
    return calls


func _directional_berths(corridor: Corridor, frame: Transform3D, stagger: float, distance: float) -> Dictionary:
    var berths := {}
    var inverse := frame.affine_inverse()
    for direction in [-1,1]:
        var track := inverse*_track_point(corridor,distance,direction)
        var center := frame*Vector3(0,0,-signf(track.x)*stagger)
        berths[direction] = _closest_along(corridor,center,distance).x
    return berths


func _closest_along(corridor: Corridor, point: Vector3, around := NAN) -> Vector2:
    var locate := Vector2(point.x,point.z)
    var best := Vector2(0,INF)
    var first := 1
    var end := corridor.points.size()
    if is_finite(around):
        first = clampi(corridor.metres.bsearch(around-150.0),1,end-1)
        end = clampi(corridor.metres.bsearch(around+150.0,false)+1,first+1,end)
    for i in range(first,end):
        var previous := corridor.points[i-1]
        var next := corridor.points[i]
        var a := Vector2(previous.x,previous.z)
        var delta := Vector2(next.x,next.z)-a
        var square := delta.length_squared()
        if square < .0001: continue
        var step := clampf((locate-a).dot(delta)/square,0,1)
        var separation := locate.distance_squared_to(a+delta*step)
        if separation<best.y:
            best = Vector2(lerpf(corridor.metres[i-1],corridor.metres[i],step),separation)
    return best


func _make_legs(corridor: Corridor, station_calls: Array[Dictionary]) -> Array[Dictionary]:
    var length := corridor.metres[-1]
    if length < 2.0*corridor.half_consist+12.0: return []
    var calls := station_calls.duplicate()
    if calls.is_empty() or float(calls[0].distance) > 100.0:
        calls.push_front({"id":"","distance":0.0})
    if float(calls[-1].distance) < length-100.0 or calls.size()==1:
        calls.append({"id":"","distance":length})
    var first := _terminal(corridor,calls[0],-1)
    var last := _terminal(corridor,calls[-1],1)
    if float(last.center)-float(first.center) <= 2.0*corridor.half_body_centres+1.0: return []
    var legs: Array[Dictionary] = []
    _add_direction(corridor,legs,calls,first,last,1)
    _add_direction(corridor,legs,calls,last,first,-1)
    return legs


func _add_runs(corridor: Corridor, legs: Array[Dictionary]) -> void:
    var starts := PackedFloat64Array()
    var cycle := 0.0
    for leg: Dictionary in legs:
        starts.append(cycle)
        cycle += float(leg.duration)
    starts.append(cycle)
    # A reversible single running lane cannot carry simultaneous opposing trains.
    var single := corridor.track_widths.has(0.0)
    var count := 1 if single else maxi(1,floori(cycle/HEADWAY))
    var prefix := "overview:" if corridor.traffic_source == "overview_only" else ""
    var stencil := "%s%s:%d" % [prefix,corridor.route,corridor.index]
    # At least one consist per path starts onstage even if a terminal lies beyond the crop.
    var phase := .12 + .20*float(posmod(stencil.hash(),10007))/10007.0
    for slot in count:
        var run := Run.new()
        run.id = "%s:%d" % [stencil,slot]
        run.corridor = corridor
        run.shift = phase*cycle + float(slot)*cycle/count
        run.cycle = cycle
        run.start_times = starts
        run.legs = legs
        _runs.append(run)
        _runs_by_id[run.id] = run
        _index_run_calls(run)


func _index_run_calls(run: Run) -> void:
    var calls: Array = []
    for i in run.legs.size():
        var leg := run.legs[i]
        if leg.kind != Leg.DWELL: continue
        var station := String(leg.station_id)
        var centre := float(leg.distance)-int(leg.direction)*run.corridor.half_body_centres
        var call_at := {"run":run,"index":i,"has_rail":_rail_covers(run.corridor,centre)}
        if not _calls_by_station.has(station): _calls_by_station[station] = []
        _calls_by_station[station].append(call_at)
        calls.append(call_at)
    _calls_by_run[run.id] = calls


func _terminal(corridor: Corridor, call_at: Dictionary, _incoming: int) -> Dictionary:
    var length := corridor.metres[-1]
    var station := String(call_at.id)
    var desired := float(call_at.distance)
    var center := _fit_stop_center(corridor,desired)
    if not is_finite(center):
        center = clampf(desired,corridor.half_consist,length-corridor.half_consist)
    var has_service_end := station in corridor.terminuses
    return {"center":center,"station_id":station,"is_service_end":has_service_end,
        "has_turnback":has_service_end and _rail_covers(corridor,center)}


func _fit_stop_center(corridor: Corridor, desired: float) -> float:
    # Centre the consist on the modeled deck; shorten the usable door area, not the train,
    # when a terminal buffer or unsupported rail section restricts its stopping point.
    if _rail_covers(corridor,desired): return desired
    var ceiling := corridor.metres[-1]
    var best := INF
    var lower := 0.0
    var stop_adjust := corridor.half_consist*.83
    var deviation := stop_adjust
    for span: Vector2 in corridor.hidden_spans:
        if span.x > desired+stop_adjust+corridor.half_consist: break
        var min_centre := lower+corridor.half_consist+STOP_RAIL_MARGIN
        var max_centre := span.x-corridor.half_consist-STOP_RAIL_MARGIN
        if min_centre <= max_centre:
            var candidate := clampf(desired,min_centre,max_centre)
            if absf(candidate-desired) < deviation:
                deviation = absf(candidate-desired)
                best = candidate
        lower = maxf(lower,span.y)
    var min_centre := lower+corridor.half_consist+STOP_RAIL_MARGIN
    var max_centre := ceiling-corridor.half_consist-STOP_RAIL_MARGIN
    if min_centre <= max_centre:
        var candidate := clampf(desired,min_centre,max_centre)
        if absf(candidate-desired) < deviation and _rail_covers(corridor,candidate):
            best = candidate
    return best if is_finite(best) and _rail_covers(corridor,best) else INF


func _add_direction(corridor: Corridor, legs: Array[Dictionary], calls: Array[Dictionary],
        departure: Dictionary, arrival: Dictionary, direction: int) -> void:
    var destination := _journey_destination(calls,arrival,direction)
    var journey := {"direction":direction,"destination_id":destination,
        "destination_is_terminal":bool(arrival.is_service_end)}
    var from := float(departure.center)+direction*corridor.half_body_centres
    if not String(departure.station_id).is_empty():
        var role := "terminal_departure" if departure.has_turnback else "crop_departure"
        _add_hold(legs,from,String(departure.station_id),journey,DEPARTURE_DWELL,role)
    var to := float(arrival.center)+direction*corridor.half_body_centres
    for i in range(1,calls.size()-1):
        var call_at: Dictionary = calls[i if direction>0 else calls.size()-1-i]
        var wanted := float(call_at.get("directional_distances",{}).get(direction,call_at.distance))
        var centre := _fit_stop_center(corridor,wanted)
        if not is_finite(centre): centre = wanted
        var anchor := centre+direction*corridor.half_body_centres
        if (anchor-from)*direction <= .1 or (to-anchor)*direction <= .1: continue
        _add_motion(legs,from,anchor,direction,destination)
        _add_hold(legs,anchor,String(call_at.id),journey,STATION_DWELL,"arrival")
        from = anchor
    _add_motion(legs,from,to,direction,destination)
    if not String(arrival.station_id).is_empty():
        var role := "terminal_arrival" if arrival.is_service_end else "crop_arrival"
        _add_hold(legs,to,String(arrival.station_id),journey,END_DWELL,role)
    # Unsupported terminals keep the logical turnback hidden between the two roads.
    # A verified turnout allows the train to reverse on one berth and leave on real rails.
    var playable: bool = arrival.has_turnback
    legs.append({"kind":Leg.TURNBACK if playable else Leg.OFFSTAGE,
        "distance":float(arrival.center),"direction":direction,"station_id":String(arrival.station_id),
        "duration":TURN_TIME if playable else OFFSTAGE,"destination_id":destination,
        "reverse_destination_id":_journey_destination(calls,departure,-direction)})


func _journey_destination(calls: Array[Dictionary], endpoint: Dictionary, direction: int) -> String:
    if not String(endpoint.station_id).is_empty(): return String(endpoint.station_id)
    for i in calls.size():
        var call_at := calls[calls.size()-1-i if direction > 0 else i]
        if not String(call_at.id).is_empty(): return String(call_at.id)
    return ""


func _add_hold(legs: Array[Dictionary], distance: float, station: String, journey: Dictionary,
        duration: float, role: String) -> void:
    var hold := journey.duplicate()
    hold.merge({"kind":Leg.DWELL,"distance":distance,"station_id":station,"duration":duration,"call_kind":role})
    legs.append(hold)


func _add_motion(legs: Array[Dictionary], from: float, to: float, direction: int,
        destination: String) -> void:
    var length := (to-from)*direction
    if length <= .1: return
    var peak := minf(CRUISE,sqrt(length*ACCELERATION))
    var ramp := peak/ACCELERATION
    var duration := 2.0*ramp+maxf(0.0,length-peak*ramp)/peak
    legs.append({"kind":Leg.RUNNING,"distance":from,"direction":direction,"length":length,
        "ramp":ramp,"peak":peak,"duration":duration,"station_id":"","destination_id":destination})


func _phase(run: Run) -> float:
    return fposmod(_clock+run.shift-run.delay,run.cycle)


func _segment(run: Run, phase: float) -> int:
    return clampi(run.start_times.bsearch(phase,false)-1,0,run.legs.size()-1)


func _destination_at(leg: Dictionary, direction: int) -> String:
    if leg.kind == Leg.TURNBACK and direction != int(leg.direction):
        return String(leg.get("reverse_destination_id",""))
    return String(leg.get("destination_id",""))


func _refresh_heads() -> void:
    if not _stale: return
    _head_rows.clear()
    _spotted.clear()
    for run in _runs:
        var phase := _phase(run)
        var segment := _segment(run,phase)
        var leg := run.legs[segment]
        if leg.kind == Leg.OFFSTAGE: continue
        var elapsed := phase-run.start_times[segment]
        var distance := float(leg.distance)
        var direction := int(leg.direction)
        var side := _physical_side(run.corridor,direction)
        var velocity := 0.0
        var nominal_speed := 0.0
        var is_turnback: bool = leg.kind == Leg.TURNBACK
        var is_dwell: bool = leg.kind == Leg.DWELL
        var rail_visible := true
        var station_priority := is_dwell
        if leg.kind == Leg.RUNNING:
            station_priority = segment > 0 and elapsed < DEPARTURE_PRIORITY and run.legs[segment-1].kind == Leg.DWELL
            var motion := _running_motion(leg,elapsed)
            distance += direction*motion.x
            nominal_speed = motion.y
            velocity = nominal_speed*run.pace
        elif is_turnback:
            var duration := float(leg.duration)
            var station := String(leg.station_id)
            if _has_terminal_road(run.corridor,station):
                side = float(run.corridor.turnouts_by_station[station].berth_side)
            else:
                side = float(direction)
                var departure_hold := duration-TERMINAL_CLOSED_HOLD
                rail_visible = elapsed<=TERMINAL_CLOSED_HOLD or elapsed>=departure_hold
                side *= 1.0-2.0*smoothstep(TERMINAL_CLOSED_HOLD,departure_hold,elapsed)
            station_priority = rail_visible
            if elapsed >= .5*duration: direction *= -1
            distance += direction*run.corridor.half_body_centres
        var head := {"run":run,"distance":distance,"speed":velocity,"nominal_speed":nominal_speed,
            "station_id":String(leg.station_id),
            "segment":segment,"direction":direction,"track_side":side,"turnaround":is_turnback,"dwell":is_dwell,
            "destination_id":_destination_at(leg,direction),
            "rail_visible":rail_visible,"station_priority":station_priority,
            "call_kind":String(leg.get("call_kind","")),
            "departs_in":float(leg.duration)-elapsed if is_dwell else 0.0,
            "dwell_elapsed":elapsed if is_dwell else 0.0,
            "pose":_pose(run.corridor,distance,direction,side)}
        _head_rows.append(head)
        _spotted[run.id] = head
    _stale = false


func _running_motion(leg: Dictionary, elapsed: float) -> Vector2:
    var remaining := float(leg.duration)-elapsed
    var ramp := float(leg.ramp)
    if elapsed < ramp:
        return Vector2(.5*ACCELERATION*elapsed*elapsed,ACCELERATION*elapsed)
    if remaining < ramp:
        return Vector2(float(leg.length)-.5*ACCELERATION*remaining*remaining,ACCELERATION*remaining)
    var velocity := float(leg.peak)
    return Vector2(velocity*(elapsed-.5*ramp),velocity)


func _sample_center(corridor: Corridor, distance: float) -> Vector3:
    var index := clampi(corridor.metres.bsearch(distance),1,corridor.metres.size()-1)
    var start := corridor.metres[index-1]
    var finish := corridor.metres[index]
    return corridor.points[index-1].lerp(corridor.points[index],(distance-start)/maxf(finish-start,.001))


func _track_point(corridor: Corridor, distance: float, side: float) -> Vector3:
    var i := clampi(corridor.metres.bsearch(distance),1,corridor.metres.size()-1)
    var start := corridor.metres[i-1]
    var travel := (distance-start)/maxf(corridor.metres[i]-start,.001)
    var centre := corridor.points[i-1].lerp(corridor.points[i],travel)
    var mix := clampf(travel,0.0,1.0)
    var right := corridor.track_rights[i-1].lerp(corridor.track_rights[i],mix).normalized()
    var width := lerpf(corridor.track_widths[i-1],corridor.track_widths[i],mix)
    if absf(side)>1.5:
        var turnout := _nearest_turnout_for_movement(corridor,int(signf(side)),distance)
        if turnout.has("departure_road"):
            var road: Dictionary = turnout.departure_road
            var at := distance*int(road.direction)
            if at<=float(road.metres[0]): return centre+right*width*int(road.entry_side)
            if at>=float(road.metres[-1]): return centre-right*width*int(road.entry_side)
            return _crossing_point(road,distance)
        if not turnout.is_empty():
            var position := float(i-1)+mix
            var progress := (position-float(turnout.first))/float(turnout.last-turnout.first)
            if progress<=0.0: return centre-right*width*signf(side)
            if progress>=1.0: return centre+right*width*signf(side)
            var divergence := float(turnout.start_side)*float(turnout.half_width)*(1.0-2.0*smoothstep(0.0,1.0,progress))
            return centre+(turnout.right as Vector3)*divergence
        return centre+right*width*signf(side)
    return centre+right*width*side


func _nearest_turnout_for_movement(corridor: Corridor, direction: int, distance: float) -> Dictionary:
    var best := INF
    var turnout: Dictionary = {}
    for entry: Dictionary in corridor.movements_by_direction.get(direction,[]):
        var separation := absf(distance-float(entry.gate))
        if separation>=best: continue
        best = separation
        turnout = entry
    return turnout


func _pose(corridor: Corridor, distance: float, direction: int, side: float) -> Transform3D:
    var ahead := _track_point(corridor,distance+corridor.half_truck_span,side)
    var behind := _track_point(corridor,distance-corridor.half_truck_span,side)
    var centre := _track_point(corridor,distance,side) if corridor.profile.id == Stock.LEGACY \
        else (ahead+behind)*.5
    var heading := (ahead-behind).normalized()*direction
    if heading.length_squared()<.98: heading = Vector3.FORWARD
    var right := heading.cross(Vector3.UP).normalized()
    var up := right.cross(heading).normalized()
    return Transform3D(Basis(right,up,-heading),centre)


func _bogie_pose(corridor: Corridor, distance: float, direction: int, side: float) -> Transform3D:
    var wheelbase := corridor.bogie_wheelbase
    if wheelbase <= 0.0: return Transform3D(Basis.IDENTITY,Vector3.INF)
    var spread := 0.5*wheelbase
    var ahead := _track_point(corridor,distance+spread,side)
    var behind := _track_point(corridor,distance-spread,side)
    var chord := ahead-behind
    var chord_length := chord.length()
    # Chainage belongs to the centre line; parallel and turnout rails can have
    # a different arc length. Fit the fixed axle spacing on the selected rail.
    for _step: int in 2:
        if absf(chord_length-wheelbase) <= .002 or chord_length < .10: break
        var corrected := clampf(spread*wheelbase/chord_length,.35*wheelbase,.75*wheelbase)
        if is_equal_approx(corrected,spread): break
        spread = corrected
        ahead = _track_point(corridor,distance+spread,side)
        behind = _track_point(corridor,distance-spread,side)
        chord = ahead-behind
        chord_length = chord.length()
    var heading := chord.normalized()*direction
    var right := heading.cross(Vector3.UP).normalized()
    if right.is_zero_approx(): return Transform3D(Basis.IDENTITY,Vector3.INF)
    var up := right.cross(heading).normalized()
    return Transform3D(Basis(right,up,-heading),(ahead+behind)*.5)


func _physical_car_pose(corridor: Corridor, front: float, direction: int, track_side: float,
        car_index: int) -> Transform3D:
    var directional_index := car_index if direction > 0 else corridor.car_count-1-car_index
    return _pose(corridor,front-direction*corridor.car_pitch*directional_index,1,track_side)


func _physical_car_poses(corridor: Corridor, front: float, direction: int,
        track_side: float) -> Array[Transform3D]:
    var cars: Array[Transform3D] = []
    for car_index in corridor.car_count:
        cars.append(_physical_car_pose(corridor,front,direction,track_side,car_index))
    return cars


func _has_rail(head: Dictionary) -> bool:
    var run: Run = head.run
    return _rail_covers(run.corridor,float(head.distance)-int(head.direction)*run.corridor.half_body_centres)


func _rail_covers(corridor: Corridor, centre: float) -> bool:
    return _rail_covers_interval(corridor,centre,centre)


func _rail_covers_interval(corridor: Corridor, start: float, end: float) -> bool:
    var near := minf(start,end)-corridor.half_consist
    var far := maxf(start,end)+corridor.half_consist
    if near < -.1 or far > corridor.metres[-1]+.1: return false
    for span in corridor.hidden_spans:
        if span.x>far: break
        if span.y>=near: return false
    return true


func include_passenger_train(rows: Array[Dictionary], own: Dictionary) -> void:
    # The pinned train may have been culled or held at its last platform.
    for i in range(rows.size()-1,-1,-1):
        if rows[i].id == own.id or _consists_touch(rows[i],own):
            rows.remove_at(i)
    rows.append(own)


func _overlaps_visible_consist(row: Dictionary, rows: Array[Dictionary]) -> bool:
    for other: Dictionary in rows:
        if _consists_touch(row,other): return true
    return false


func _spacing_range(a: Corridor, b: Corridor) -> float:
    return a.half_consist+b.half_consist+156.0


func _consist_reach(a: float,b: float) -> float:
    return 190.0+maxf(0.0,a+b-2.0*HALF_CONSIST)


func _car_reach(pitch_a: float,pitch_b: float) -> float:
    return 18.0+maxf(0.0,.5*(pitch_a+pitch_b)-CAR_PITCH)


func _consists_touch(a: Dictionary, b: Dictionary) -> bool:
    var stock_a := Stock.get_profile(String(a.get("model_id",Stock.LEGACY)))
    var stock_b := Stock.get_profile(String(b.get("model_id",Stock.LEGACY)))
    var pitch_a := float(stock_a.get("car_pitch",CAR_PITCH))
    var pitch_b := float(stock_b.get("car_pitch",CAR_PITCH))
    var half_a := .5*pitch_a*int(a.get("cars",CAR_COUNT))
    var half_b := .5*pitch_b*int(b.get("cars",CAR_COUNT))
    var reach := _consist_reach(half_a,half_b)
    if Vector3(a.consist_center).distance_squared_to(b.consist_center) > reach*reach: return false
    var nearby := _car_reach(pitch_a,pitch_b)
    var envelope_a := _car_envelope(stock_a,pitch_a)
    var envelope_b := _car_envelope(stock_b,pitch_b)
    for car: Dictionary in a.car_samples:
        var at: Vector3 = car.position
        for peer: Dictionary in b.car_samples:
            var delta: Vector3 = peer.position-at
            if delta.length_squared() > nearby*nearby: continue
            if _cars_touch(delta,car.basis,peer.basis,envelope_a,envelope_b): return true
    return false


func _car_envelope(stock: Dictionary, pitch: float) -> Vector3:
    var half_width := maxf(float(stock.get("half_width",HALF_WIDTH)),float(stock.get("threshold_x",HALF_WIDTH)))
    return Vector3(half_width,float(stock.get("car_height",CAR_HEIGHT)),pitch*.5)


# Separating axes for the two car footprints. The lead cars alone say
# little about tail clearance on a curve or the middle of a diamond.
func _cars_touch(delta: Vector3, a: Basis, b: Basis, shape_a: Vector3, shape_b: Vector3) -> bool:
    if delta.y >= shape_a.y or delta.y <= -shape_b.y: return false
    for axis: Vector3 in [a.x,a.z,b.x,b.z]:
        var ax := absf(axis.dot(a.x))
        var bx := absf(axis.dot(b.x))
        var az := absf(axis.dot(a.z))
        var bz := absf(axis.dot(b.z))
        var extent := shape_a.x*ax+shape_b.x*bx+shape_a.z*az+shape_b.z*bz
        if absf(delta.dot(axis)) >= extent: return false
    return true


func _payload(head: Dictionary, include_cars := true) -> Dictionary:
    var run: Run = head.run
    var pose: Transform3D = head.pose
    var direction := int(head.direction)
    var side := float(head.track_side)
    var corridor := run.corridor
    var model_id := String(corridor.profile.id)
    var centre := _pose(corridor,float(head.distance)-direction*corridor.half_body_centres,direction,side).origin
    var cars: Array[Dictionary] = []
    for i in (corridor.car_count if include_cars else 0):
        var car := pose if i==0 else _pose(corridor,float(head.distance)-direction*corridor.car_pitch*i,direction,side)
        var car_index: int = i if direction > 0 else corridor.car_count-1-i
        var reversed := Stock.cab_reversed(model_id,car_index)
        cars.append({"position":car.origin,"forward":-car.basis.z,"basis":car.basis,
            "car_index":car_index,"car_kind":Stock.car_kind(model_id,car_index),
            "serial":Stock.serial_at(model_id,car_index),"cab_reversed":reversed,
            "model_facing":-direction if reversed else direction})
    var station := String(head.station_id)
    var kind := String(head.call_kind)
    var is_dwell := bool(head.dwell)
    var exit_only := is_dwell and _exit_only(kind)
    return {"id":run.id,"route":run.corridor.route,"color":run.corridor.color,
        "path":run.corridor.index,"direction":direction,"position":pose.origin,"destination_id":head.destination_id,
        "forward":-pose.basis.z,"basis":pose.basis,"speed":float(head.speed),
        "signal_hold":not is_dwell and run.pace < .999,
        "station_id":station,"dwell":is_dwell,"turnaround":head.turnaround,
        "call_kind":kind,"departs_in":float(head.departs_in),"dwell_elapsed":float(head.dwell_elapsed),
        "exit_only":exit_only,
        "boards":is_dwell and not exit_only and run.corridor.traffic_source != "overview_only" and _has_rail(head),
        "track_side":side,"consist_center":centre,"traffic_source":run.corridor.traffic_source,
        "lat":CAPE_LAT-centre.z/METRES_LAT,"lon":CAPE_LON+centre.x/METRES_LON,
        "model_id":model_id,"cars":corridor.car_count,"car_samples":cars}
