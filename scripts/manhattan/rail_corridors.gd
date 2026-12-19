extends RefCounted
## Horizontal midlines from MTA Track LRS. Heights use separate, documented anchors.

const Culver := preload("res://scripts/manhattan/culver_tracks.gd")
const Fourth := preload("res://scripts/manhattan/fourth_avenue_tracks.gd")
const Brighton := preload("res://scripts/manhattan/brighton_tracks.gd")
const ARCHIVE := "res://data/mta_rail_corridors.json"
const LENOX_BRANCH := "res://data/mta_lenox_branch.json"
const HUDSON_CROSSOVER := "res://data/mta_hudson_yards_north_crossover.json"
const PLATFORM_DEPTH_FT := {"138":20.0,"726":125.0}

class Corridor:
    var points := PackedVector2Array()
    var distances := PackedFloat64Array()
    var bounds := Rect2()

    func distance_at(point: Vector2) -> float:
        var best := INF
        var distance := 0.0
        for i in range(1,points.size()):
            var a := points[i-1]
            var step := points[i]-a
            var t := clampf((point-a).dot(step)/maxf(.0001,step.length_squared()),0.0,1.0)
            var gap := point.distance_squared_to(a+t*step)
            if gap >= best: continue
            best = gap
            distance = lerpf(distances[i-1],distances[i],t)
        return distance

var _sections: Dictionary = {}
var _platform_marks: Dictionary = {}
var _railheads: Dictionary = {}
var _project: Callable
var _hudson_diagonals: Array[PackedVector3Array] = []
var _lenox: Corridor

func configure(lines: Array, stops: Array, project: Callable, ground: Dictionary, platform_height: float) -> void:
    _project = project
    _hudson_diagonals.clear()
    var hudson: Variant = JSON.parse_string(FileAccess.get_file_as_string(HUDSON_CROSSOVER))
    if hudson is Dictionary:
        for coordinates: Array in hudson.get("diagonals",{}).values():
            var diagonal := PackedVector3Array()
            for sample: Array in coordinates: diagonal.append(project.call(sample[0],sample[1]))
            if diagonal.size()>=2: _hudson_diagonals.append(diagonal)
    var archive: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVE))
    if not archive is Dictionary: return
    var sections: Dictionary = archive.get("sections",{})
    var lenox := _load_lenox()
    for route: String in ["1","7"]:
        if not sections.has(route): continue
        var corridor := Corridor.new()
        for coordinate: Array in sections[route].coordinates:
            var point := _xz(float(coordinate[0]),float(coordinate[1]))
            if corridor.points.is_empty():
                corridor.bounds = Rect2(point,Vector2.ZERO)
                corridor.distances.append(0.0)
            else:
                corridor.bounds = corridor.bounds.expand(point)
                corridor.distances.append(corridor.distances[-1]+point.distance_to(corridor.points[-1]))
            corridor.points.append(point)
        if corridor.points.size()<2: continue
        corridor.bounds = corridor.bounds.grow(32.0)
        _sections[route] = corridor
    for station: Dictionary in stops:
        var id := String(station.id)
        if not PLATFORM_DEPTH_FT.has(id) or not ground.has(id): continue
        var route := "1" if id=="138" else "7"
        if not _sections.has(route): continue
        var corridor: Corridor = _sections[route]
        _platform_marks[route] = corridor.distance_at(_xz(station.lat,station.lon))
        _railheads[route] = float(ground[id])-float(PLATFORM_DEPTH_FT[id])*.3048-platform_height
    var brighton: Variant = JSON.parse_string(FileAccess.get_file_as_string(Brighton.BRIGHTON_MIDLINE))
    var fourth: Variant = JSON.parse_string(FileAccess.get_file_as_string(Fourth.ARCHIVE))
    var culver: Variant = JSON.parse_string(FileAccess.get_file_as_string(Culver.ARCHIVE))
    for line: Dictionary in lines:
        var route := _physical_route(String(line.id))
        var paths: Array = line.get("paths",[])
        var variants: Array = line.get("path_variants",[])
        for i: int in paths.size():
            var variant: String = variants[i].get("id","") if i<variants.size() else ""
            if sections.has(route) and _sections.has(route):
                paths[i] = _join(paths[i],sections[route])
            elif route in ["2","3"] and not lenox.is_empty():
                paths[i] = _join(paths[i],lenox)
            elif route in ["B","Q"] and brighton is Dictionary:
                paths[i] = _join(paths[i],brighton)
            elif route in Fourth.ROUTES and fourth is Dictionary:
                paths[i] = _join(paths[i],fourth.sections.R31)
                if route!="D": paths[i] = _join(paths[i],fourth.sections.R36)
            elif route in Culver.ROUTES and culver is Dictionary:
                var section: Dictionary = culver.sections.express if route=="FX" else culver.sections.local
                paths[i] = _join(paths[i],section)
            if route == "N" and variant == "late_night_whitehall":
                paths[i] = _canal_local(paths[i])
            elif sections.has("canal_bridge") and is_canal_bridge(route,variant):
                paths[i] = _join(paths[i],sections.canal_bridge)

func passenger_crossover(route: String) -> Dictionary:
    if _physical_route(route)!="7" or _hudson_diagonals.size()!=2: return {}
    return {"station_id":"726","berth_key":"flushing:726","diagonals":_hudson_diagonals}


func level(lat: float, lon: float, route: String, baseline: float) -> float:
    if route in ["2","3"] and _lenox != null:
        var sample := _xz(lat,lon)
        if _lenox.bounds.has_point(sample):
            var at := _lenox.distance_at(sample)
            # Original IRT and Transit Museum sources identify both crossings
            # as lower. These are game clearance grades, not surveyed levels.
            var depth := 6.15*smoothstep(115.0,410.0,at)+12.0*smoothstep(735.0,1310.0,at)
            return baseline-depth*(1.0-smoothstep(1435.0,_lenox.distances[-1]-135.0,at))
    var key := _physical_route(route)
    if not _railheads.has(key): return baseline
    var point := _xz(lat,lon)
    var corridor: Corridor = _sections[key]
    if not corridor.bounds.has_point(point): return baseline
    var distance := corridor.distance_at(point)
    var platform: float = _platform_marks[key]
    var amount := 0.0
    if key == "1":
        amount = 1.0-smoothstep(104.0,275.0,absf(distance-platform))
    else:
        amount = 1.0-smoothstep(platform+104.0,corridor.distances[-1]-104.0,distance)
    return lerpf(baseline,float(_railheads[key]),amount)

static func is_canal_bridge(route: String, variant: String) -> bool:
    return route == "Q" or (route == "N" and variant == "representative_weekday")


func _physical_route(route: String) -> String:
    return "7" if route == "7X" else route

func _xz(lat: float, lon: float) -> Vector2:
    var point: Vector3 = _project.call(lat,lon)
    return Vector2(point.x,point.z)

func _join(path: Array, section: Dictionary) -> Array:
    var first := path.find(section.start)
    var last := path.find(section.end)
    if first < 0 or last < 0 or first == last: return path
    var middle: Array = section.coordinates.duplicate()
    if first>last: middle.reverse()
    return path.slice(0,mini(first,last)) + middle + path.slice(maxi(first,last)+1)


func _load_lenox() -> Dictionary:
    _lenox = null
    var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(LENOX_BRANCH))
    if not source is Dictionary: return {}
    var corridor := Corridor.new()
    for coordinate: Array in source.get("coordinates",[]):
        var point := _xz(float(coordinate[0]),float(coordinate[1]))
        if corridor.points.is_empty():
            corridor.bounds = Rect2(point,Vector2.ZERO)
            corridor.distances.append(0.0)
        else:
            corridor.bounds = corridor.bounds.expand(point)
            corridor.distances.append(corridor.distances[-1]+point.distance_to(corridor.points[-1]))
        corridor.points.append(point)
    if corridor.points.size()<2 or not (1650.0<corridor.distances[-1] and corridor.distances[-1]<2400.0):
        return {}
    corridor.bounds = corridor.bounds.grow(20.0)
    _lenox = corridor
    return source

func _canal_local(path: Array) -> Array:
    # The Whitehall variant shares the R local alignment here, not the bridge approach.
    var canal := path.find([40.719527,-74.001775])
    var prince := path.find([40.724329,-73.997702])
    var bridge := path.find([40.718383,-74.00046])
    if canal<0 or prince<0 or bridge<=mini(canal,prince) or bridge>=maxi(canal,prince):
        return path
    return path.slice(0,mini(canal,prince)+1) + path.slice(maxi(canal,prince))
