extends RefCounted

# Public route assignments that share a modeled deck across two trunk families.
# These offsets align the game's rails, not surveyed grades.
const SHARED := {
    "A14":["B"],"A15":["B","D"],"A16":["B"],"A17":["B"],"A18":["B"],
    "A19":["B"],"A20":["B"],"A21":["B"],"A22":["B"],"A24":["B","D"],
    "D14":["B","D"],"F11":["F","FX"],"F12":["F","FX"],
    "M18":["J","Z"],"B08":["Q"],"D26":["FS"],
}
const PLATEAU_M := 112.0
const APPROACH_M := 450.0
const WHITE_PLAINS_CURVE_STOP := "215"
const WPR_DOCK_JOIN := 62.0
const WPR_CLEAR_DECK := 92.0
const WPR_APPROACH_JOIN := 238.0
const CULVER_STATIONS := ["F25","F26"]
const CULVER_DECK_MARGIN_M := 105.0
const CULVER_MAX_OFFSET_M := 12.0
const HOSTOS_MODEL_CLEARANCE_M := 5.35
const HOSTOS_LEVEL_HOLD_M := 175.0
const HOSTOS_BLEND_M := 490.0

var corrections: Dictionary[String,Array] = {}
var _culver_frames: Dictionary[String,Transform3D] = {}
var _hostos_lower := Vector3.INF
var _white_plains_frame := Transform3D.IDENTITY
var _has_white_plains_frame := false


func configure(stops: Array, placements: Array[Transform3D], project: Callable,
        base_level: Callable, family: Callable) -> void:
    corrections.clear()
    _culver_frames.clear()
    _has_white_plains_frame = false
    for i in stops.size():
        var public_id := String(stops[i].id)
        if public_id in CULVER_STATIONS: _culver_frames[public_id] = placements[i]
        if public_id==WHITE_PLAINS_CURVE_STOP:
            _white_plains_frame = placements[i]
            _has_white_plains_frame = true
    for i in stops.size():
        var station: Dictionary = stops[i]
        var id := String(station.id)
        if not SHARED.has(id): continue
        for route: String in SHARED[id]:
            if route not in station.routes: continue
            if not corrections.has(route): corrections[route] = []
            var position: Vector3 = project.call(station.lat,station.lon)
            var deck := placements[i].origin.y
            var raw := float(base_level.call(station.lat,station.lon,route))
            corrections[route].append({"point":Vector2(position.x,position.z),"delta":deck-raw})
    for i in stops.size():
        var station: Dictionary = stops[i]
        var id := String(station.id)
        var matching := _families(station, family)
        for route: String in station.routes:
            if not corrections.has(route) or route in SHARED.get(id,[]) or family.call(route) not in matching:
                continue
            var position: Vector3 = project.call(station.lat,station.lon)
            corrections[route].append({"point":Vector2(position.x,position.z),"delta":0.0})


func configure_149_clearance(stops: Array, project: Callable, base_level: Callable) -> void:
    _hostos_lower = Vector3.INF
    var upper := {}
    var lower := {}
    for station: Dictionary in stops:
        if String(station.id) == "415" and "4" in station.routes: upper = station
        if String(station.id) == "222" and "2" in station.routes and "5" in station.routes: lower = station
    if upper.is_empty() or lower.is_empty(): return
    var deck: Vector3 = project.call(lower.lat,lower.lon)
    var upper_y := float(base_level.call(upper.lat,upper.lon,"4"))
    if not is_finite(upper_y): return
    # NYCT's public 149 St description identifies the 2/5 deck as lower.
    # This clearance is a game minimum, not a published surveyed height.
    _hostos_lower = Vector3(deck.x,upper_y-HOSTOS_MODEL_CLEARANCE_M,deck.z)


func crossing_149_height(point: Vector3, route: String, raw: float) -> float:
    if route not in ["2","5"] or not _hostos_lower.is_finite(): return raw
    var distance := _horizontal_distance(point,_hostos_lower)
    if distance >= HOSTOS_BLEND_M: return raw
    var influence := 1.0-smoothstep(HOSTOS_LEVEL_HOLD_M,HOSTOS_BLEND_M,distance)
    return lerpf(raw,minf(raw,_hostos_lower.y),influence)


func ownership(station: Dictionary, family: Callable) -> Array:
    var families := _families(station,family)
    var id := String(station.id)
    var routes: Array = ["5"] if id==WHITE_PLAINS_CURVE_STOP else SHARED.get(id,[])
    for route: String in routes:
        if route not in station.routes: continue
        var assigned: String = family.call(route)
        if assigned not in families: families.append(assigned)
    return families


func _families(station: Dictionary, family: Callable) -> Array:
    return [family.call(String(station.preview_route))]


func level(point: Vector3, route: String, raw: float) -> float:
    var sample := Vector2(point.x,point.z)
    var nearest := INF
    var best_delta := 0.0
    var total := 0.0
    var weights := 0.0
    for anchor: Dictionary in corrections.get(route,[]):
        var distance := sample.distance_to(anchor.point)
        if distance >= APPROACH_M: continue
        if distance < nearest:
            nearest = distance
            best_delta = float(anchor.delta)
        var weight := (1.0-smoothstep(PLATEAU_M,APPROACH_M,distance))/maxf(10.0,distance-PLATEAU_M)
        total += weight*float(anchor.delta)
        weights += weight
    if weights < .000001: return raw
    var blend := smoothstep(PLATEAU_M,PLATEAU_M+55.0,nearest)
    return raw + lerpf(best_delta,total/weights,blend)*(1.0-smoothstep(PLATEAU_M,APPROACH_M,nearest))

func smooth_approach(route: String, points: PackedVector3Array) -> PackedVector3Array:
    if route in ["2","5"] and _has_white_plains_frame:
        return _white_plains_approach(points)
    if route not in ["F","G"] or _culver_frames.size() != CULVER_STATIONS.size() or points.size()<8:
        return points
    var first := _nearest_vertex(points,_culver_frames[CULVER_STATIONS[0]].origin)
    var last := _nearest_vertex(points,_culver_frames[CULVER_STATIONS[1]].origin)
    if first < 0 or last < 0 or first == last: return points
    var begin := mini(first,last)
    var end := maxi(first,last)
    var walked := 0.0
    while begin < end and walked < CULVER_DECK_MARGIN_M:
        walked += _horizontal_distance(points[begin],points[begin+1])
        begin += 1
    walked = 0.0
    while end > begin and walked < CULVER_DECK_MARGIN_M:
        walked += _horizontal_distance(points[end],points[end-1])
        end -= 1
    if end-begin < 4: return points
    var run := 0.0
    for i in range(begin+1,end+1):
        run += _horizontal_distance(points[i-1],points[i])
    if run < 400.0 or run > 1600.0: return points
    # The game previously interpolated discontinuous terrain projections here;
    # preserve the two existing rail datums, then join them in path chainage.
    var start_y := points[begin].y
    var finish_y := points[end].y
    var result := points.duplicate()
    walked = 0.0
    for i in range(begin+1,end):
        walked += _horizontal_distance(points[i-1],points[i])
        result[i].y = lerpf(start_y,finish_y,smoothstep(0.0,run,walked))
    return result


func _nearest_vertex(points: PackedVector3Array, at: Vector3) -> int:
    var best := CULVER_MAX_OFFSET_M
    var candidate := -1
    for i in points.size():
        var distance := _horizontal_distance(points[i],at)
        if distance >= best: continue
        if absf(points[i].y-at.y)>1.3: continue
        candidate = i
        best = distance
    return candidate


func _horizontal_distance(a: Vector3, b: Vector3) -> float:
    return Vector2(a.x-b.x,a.z-b.z).length()


# Keep the modeled side-platform end clear before rejoining the curved approach.
# Both service and rendered rails consume this fit; the public deck stays fixed.
func _white_plains_approach(points: PackedVector3Array) -> PackedVector3Array:
    var inverse := _white_plains_frame.affine_inverse()
    var dock := _white_plains_gate(points,inverse,WPR_DOCK_JOIN,2.4,1.3)
    var approach := _white_plains_gate(points,inverse,WPR_APPROACH_JOIN,120.0,12.0)
    if dock.is_empty() or approach.is_empty(): return points
    var reversed_path := int(dock.segment)>int(approach.segment)
    var first := mini(int(dock.segment),int(approach.segment))
    var last := maxi(int(dock.segment),int(approach.segment))
    if first==last or last-first>95: return points
    var approach_at: Vector3 = approach.point
    var approach_slope: Vector3 = approach.slope
    if approach_at.x<40.0 or approach_slope.x<0.15 or approach_slope.x>1.10: return points
    var flat := Vector3(0,0,-WPR_CLEAR_DECK)
    var curve := PackedVector3Array()
    _white_plains_curve(curve,dock.point,dock.slope,flat,Vector3(0,0,-1))
    _white_plains_curve(curve,flat,Vector3(0,0,-1),approach_at,approach_slope)
    if reversed_path: curve.reverse()
    var corrected := points.slice(0,first+1)
    for vertex: Vector3 in curve:
        if corrected[-1].distance_squared_to(vertex)>.000001: corrected.append(vertex)
    for i in range(last+1,points.size()):
        if corrected[-1].distance_squared_to(points[i])>.000001: corrected.append(points[i])
    return corrected


func _white_plains_gate(points: PackedVector3Array, inverse: Transform3D, at: float,
        across: float, rise: float) -> Dictionary:
    if points.size()<2: return {}
    var closest := INF
    var gate := {}
    var a := inverse*points[0]
    for i in range(1,points.size()):
        var b := inverse*points[i]
        var run := a.z-b.z
        if absf(run)>.01 and minf(-a.z,-b.z)<=at and maxf(-a.z,-b.z)>=at:
            var point := a.lerp(b,(at+a.z)/run)
            var distance := absf(point.x)+2.0*absf(point.y)
            if absf(point.x)<across and absf(point.y)<rise and distance<closest:
                closest = distance
                gate = {"segment":i-1,"point":point,"slope":(b-a)/run}
        a = b
    return gate


func _white_plains_curve(curve: PackedVector3Array, start: Vector3, start_slope: Vector3,
        finish: Vector3, finish_slope: Vector3) -> void:
    var run := start.z-finish.z
    var count := ceili(run/2.0)
    for i in range(count+1):
        if i==0 and not curve.is_empty(): continue
        var t := float(i)/count
        var t2 := t*t
        var t3 := t2*t
        var t4 := t3*t
        var t5 := t4*t
        var blend := 10.0*t3-15.0*t4+6.0*t5
        var start_weight := t-6.0*t3+8.0*t4-3.0*t5
        var end_weight := -4.0*t3+7.0*t4-3.0*t5
        var point := start.lerp(finish,blend)+run*(start_slope*start_weight+finish_slope*end_weight)
        curve.append(_white_plains_frame*point)
