extends RefCounted

const ARCHIVE := "res://data/mta_fourth_avenue_midline.json"
const EXPRESS_STOPS := ["R31","R36","R41"]
const LOCAL_STOPS := ["R32","R33","R34","R35","R39","R40"]
const ROUTES := ["D","N","R"]
const STOPS := ["R31","R32","R33","R34","R35","R36","R39","R40","R41"]
const INNER_OFFSET := 1.905
const SIDE_OFFSET := 5.55
const ISLAND_OUTER_OFFSET := 8.05

var _corners := PackedVector2Array()
var _chainage := PackedFloat64Array()
var _bounds := Rect2()

func configure(stops: Array, project: Callable) -> void:
    _corners.clear()
    _chainage.clear()
    var locations := {}
    for station in stops:
        if station.id not in STOPS: continue
        var world: Vector3 = project.call(station.lat,station.lon)
        locations[station.id] = Vector2(world.x,world.z)
    if locations.size()!=STOPS.size(): return
    for id in STOPS:
        var location: Vector2 = locations[id]
        if _corners.is_empty():
            _bounds = Rect2(location,Vector2.ZERO)
            _chainage.append(0.0)
        else:
            _bounds = _bounds.expand(location)
            _chainage.append(_chainage[-1]+location.distance_to(_corners[-1]))
        _corners.append(location)
    _bounds = _bounds.grow(470.0)

static func has_station(id: String) -> bool:
    return id in EXPRESS_STOPS or id in LOCAL_STOPS

static func is_local(route: String, variant: String) -> bool:
    return route=="R" or (route=="N" and variant=="late_night_whitehall")

static func deck_shift(id: String) -> float:
    return SIDE_OFFSET-INNER_OFFSET if id in LOCAL_STOPS else 0.0

func corridor_weight(point: Vector3) -> float:
    var at := Vector2(point.x,point.z)
    if _corners.is_empty() or not _bounds.has_point(at): return 0.0
    var closest := INF
    var miles := 0.0
    for i in range(1,_corners.size()):
        var a := _corners[i-1]
        var delta := _corners[i]-a
        var length := _chainage[i]-_chainage[i-1]
        var low := -380.0/length if i==1 else 0.0
        var high := 1.0+340.0/length if i==_corners.size()-1 else 1.0
        var t := clampf((at-a).dot(delta)/delta.length_squared(),low,high)
        var gap := at.distance_squared_to(a+delta*t)
        if gap>=closest: continue
        closest=gap
        miles=_chainage[i-1]+t*length
    var end := _chainage[-1]
    return smoothstep(-380.0,-116.0,miles)*(1.0-smoothstep(end+119.0,end+340.0,miles))         *(1.0-smoothstep(82.0,170.0,sqrt(closest)))

func width(point: Vector3, route: String, variant: String, stop: String,
        station_distance: float, platform_half: float) -> float:
    if route not in ROUTES: return NAN
    var influence := corridor_weight(point)
    if influence<=0.0: return NAN
    if not is_local(route,variant): return INNER_OFFSET
    var flare := (1.0-smoothstep(platform_half+12.0,platform_half+79.0,station_distance)) if stop in EXPRESS_STOPS else 0.0
    return lerpf(INNER_OFFSET,lerpf(SIDE_OFFSET,ISLAND_OUTER_OFFSET,flare),influence)
