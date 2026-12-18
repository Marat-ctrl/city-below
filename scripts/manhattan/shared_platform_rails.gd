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

var corrections: Dictionary[String,Array] = {}


func configure(stops: Array, placements: Array[Transform3D], project: Callable,
        base_level: Callable, family: Callable) -> void:
    corrections.clear()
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
