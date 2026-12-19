extends RefCounted

const StreetBuilder := preload("res://scripts/manhattan/street_builder.gd")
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


# Place only on a real outward apron, never on a deck manufactured from a map pin.
static func public_approach(city: Node3D, mouth: Node3D, official: Vector3) -> Vector3:
    var point: Vector3 = mouth.street_position()
    var outward: Vector3 = mouth.street_out()
    outward.y = 0
    if not point.is_finite() or not outward.is_finite() or outward.length()<.8: return Vector3.INF
    if Vector2(point.x,point.z).distance_to(Vector2(official.x,official.z))>.075: return Vector3.INF
    outward = outward.normalized()
    var right := Vector3.UP.cross(outward)
    var space := city.get_world_3d().direct_space_state
    var rails := StreetBuilder.RailIndex.new(city.track_mesh)
    var water: Node = city.terrain.get_node_or_null("TidalWater")
    for distance: float in [1.95,2.4,1.45,2.8]:
        for side: float in [0.0,-.44,.44]:
            var at := point+outward*distance+right*side
            var planar := Vector2(at.x,at.z)
            if city._landmark_footprints.contains(planar) or city.terrain.street_open_at(at): continue
            if (water != null and water.has_water(planar)) or rails.blocked(at): continue
            if city.street_paving.road_clearance(at,true)<.26: continue
            var grade: float = city.terrain.ground_at(at.x,at.z)
            if not is_finite(grade) or absf(grade-point.y)>.48: continue
            var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.28,at-Vector3.UP*.32,1,[city.body.get_rid()])
            var hit := space.intersect_ray(ray)
            if hit.is_empty() or (hit.normal as Vector3).y<.85: continue
            var collider := hit.collider as Node
            if collider==null: continue
            var source: Node = mouth
            if mouth.get_parent().has_method("blocks_street"):
                source = mouth.get_parent()
            if not source.is_ancestor_of(collider) and not city.terrain.is_ancestor_of(collider):
                continue
            var feet: Vector3 = hit.position+Vector3.UP*.034
            if city._flight_has_room(feet): return feet
    return Vector3.INF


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
