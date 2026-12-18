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
const CULVER_STATIONS := ["F25","F26"]
const CULVER_DECK_MARGIN_M := 105.0
const CULVER_MAX_OFFSET_M := 12.0
const HOSTOS_MODEL_CLEARANCE_M := 5.35
const HOSTOS_LEVEL_HOLD_M := 175.0
const HOSTOS_BLEND_M := 490.0

var corrections: Dictionary[String,Array] = {}
var _culver_frames: Dictionary[String,Transform3D] = {}
var _hostos_lower := Vector3.INF


func configure(stops: Array, placements: Array[Transform3D], project: Callable,
        base_level: Callable, family: Callable) -> void:
    corrections.clear()
    _culver_frames.clear()
    for i in stops.size():
        var public_id := String(stops[i].id)
        if public_id in CULVER_STATIONS: _culver_frames[public_id] = placements[i]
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
    for route: String in SHARED.get(String(station.id),[]):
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
