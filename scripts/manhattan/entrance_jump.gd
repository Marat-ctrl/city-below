extends RefCounted

const COORDINATE_TOLERANCE := .000000001


static func resolve(clicked: Dictionary, entries: Array, stops: Array, by_id: Dictionary,
        project: Callable) -> Dictionary:
    if not project.is_valid(): return {}
    var id: Variant = clicked.get("id")
    if not id is String or id.is_empty(): return {}
    var official := _official_entry(id,entries)
    if official.is_empty() or not _matches_entry(clicked,official): return {}
    var complex := String(official.get("complex",""))
    if complex.is_empty(): return {}
    var point: Vector3 = project.call(float(official.lat),float(official.lon))
    if not point.is_finite(): return {}
    var stop_id := String(official.get("stop_id",""))
    var index := int(by_id.get(stop_id,-1))
    var match_kind := "exact_stop"
    if index < 0 or index >= stops.size() or String(stops[index].id) != stop_id             or String(stops[index].get("complex","")) != complex:
        index = _nearest_member(stops,complex,point,project)
        if index < 0: return {}
        match_kind = "complex_nearest"
    return {"entry":official.duplicate(true),"index":index,"stop_id":String(stops[index].id),
        "position":point,"match":match_kind}


static func _official_entry(id: String, entries: Array) -> Dictionary:
    var official := {}
    for entry: Dictionary in entries:
        if entry.get("id","") != id: continue
        if not official.is_empty(): return {}
        official = entry
    return official


static func _matches_entry(clicked: Dictionary, official: Dictionary) -> bool:
    if clicked.get("complex") != official.get("complex"): return false
    if clicked.has("stop_id") and clicked["stop_id"] != official.get("stop_id",""): return false
    for key: String in ["lat","lon"]:
        var received: Variant = clicked.get(key)
        var assigned: Variant = official.get(key)
        if not (received is float or received is int) or not (assigned is float or assigned is int):
            return false
        if not is_finite(float(received)) or not is_finite(float(assigned))                 or absf(float(received)-float(assigned)) > COORDINATE_TOLERANCE:
            return false
    return true


static func _nearest_member(stops: Array, complex: String, point: Vector3, project: Callable) -> int:
    var index := -1
    var nearest := INF
    var stop_id := ""
    for i in stops.size():
        var stop: Dictionary = stops[i]
        if String(stop.get("complex","")) != complex: continue
        var projected: Vector3 = project.call(float(stop.lat),float(stop.lon))
        if not projected.is_finite(): continue
        var distance := Vector2(projected.x-point.x,projected.z-point.z).length_squared()
        var candidate := String(stop.id)
        if distance < nearest or (distance == nearest and candidate < stop_id):
            index = i
            nearest = distance
            stop_id = candidate
    return index
