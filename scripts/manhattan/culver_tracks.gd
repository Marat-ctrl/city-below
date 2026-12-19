extends RefCounted

const ARCHIVE := "res://data/mta_culver_midline.json"
const ROUTES := ["F","FX","G"]
const LOCAL_STOPS := ["F21","F22","F23"]
const ISLAND_STOP := "F24"
const INNER_OFFSET := 1.905
const SIDE_OFFSET := 5.55
const ISLAND_OUTER_OFFSET := 8.05
const BERGEN_CLEARANCE_M := 5.65

var _corners := PackedVector2Array()
var _chainage := PackedFloat64Array()
var _bounds := Rect2()
var _platform_levels := PackedVector2Array()

func configure(stops: Array, project: Callable) -> void:
    _corners.clear()
    _chainage.clear()
    _platform_levels.clear()
    var bergen := Vector2.INF
    for station in stops:
        if station.id!="F20": continue
        var position: Vector3 = project.call(station.lat,station.lon)
        bergen = Vector2(position.x,position.z)
        break
    var archive: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVE))
    if not bergen.is_finite() or not archive is Dictionary: return
    var section: Array = archive.sections.local.coordinates
    if section.size()<6: return
    var carroll: Vector3 = project.call(section[0][0],section[0][1])
    _corners.append(bergen)
    _chainage.append(-bergen.distance_to(Vector2(carroll.x,carroll.z)))
    _bounds = Rect2(bergen,Vector2.ZERO)
    for i in section.size():
        if i%4!=0 and i<section.size()-1: continue
        var projected: Vector3 = project.call(section[i][0],section[i][1])
        var location := Vector2(projected.x,projected.z)
        _chainage.append(_chainage[-1]+location.distance_to(_corners[-1]))
        _corners.append(location)
        _bounds = _bounds.expand(location)
    _bounds = _bounds.grow(420.0)

func configure_platforms(by_id: Dictionary, placements: Array[Transform3D]) -> void:
    _platform_levels.clear()
    if _corners.is_empty(): return
    for id in LOCAL_STOPS+[ISLAND_STOP]:
        if not by_id.has(id): return
        var deck := placements[by_id[id]].origin
        _platform_levels.append(Vector2(offset_at(deck).x,deck.y))

func grade_profile(offset: Vector2) -> Vector2:
    if _platform_levels.size()!=4 or not offset.is_finite(): return Vector2.ZERO
    var first := _platform_levels[0]
    var end := _platform_levels[-1]
    var influence := smoothstep(first.x-175.0,first.x-104.0,offset.x)         *(1.0-smoothstep(end.x+104.0,end.x+210.0,offset.x))         *(1.0-smoothstep(29.0,67.0,offset.y))
    if influence<=0.0: return Vector2.ZERO
    for i in range(1,_platform_levels.size()):
        var a := _platform_levels[i-1]
        var b := _platform_levels[i]
        if offset.x>b.x: continue
        # Keep the existing railhead at the platform. Only the connecting grade is fitted.
        var amount := smoothstep(a.x+105.0,b.x-105.0,offset.x)
        return Vector2(lerpf(a.y,b.y,amount),influence)
    return Vector2(end.y,influence)


static func has_station(id: String) -> bool:
    return id==ISLAND_STOP or id in LOCAL_STOPS

func offset_at(point: Vector3) -> Vector2:
    var p := Vector2(point.x,point.z)
    if _corners.is_empty() or not _bounds.has_point(p): return Vector2.INF
    var best := INF
    var chain := 0.0
    for i in range(1,_corners.size()):
        var a := _corners[i-1]
        var axis := _corners[i]-a
        var length := _chainage[i]-_chainage[i-1]
        var a_limit := -230.0/length if i==1 else 0.0
        var b_limit := 1.0+350.0/length if i==_corners.size()-1 else 1.0
        var t := clampf((p-a).dot(axis)/axis.length_squared(),a_limit,b_limit)
        var gap := p.distance_squared_to(a+axis*t)
        if gap>=best: continue
        best=gap
        chain=lerpf(_chainage[i-1],_chainage[i],t)
    return Vector2(chain,sqrt(best))

func height_blend(offset: Vector2) -> float:
    if not offset.is_finite(): return 0.0
    return smoothstep(_chainage[0]-220.0,_chainage[0]-25.0,offset.x) \
        *(1.0-smoothstep(_chainage[-1]+135.0,_chainage[-1]+330.0,offset.x)) \
        *(1.0-smoothstep(77.0,143.0,offset.y))

func below_local(offset: Vector2) -> float:
    # The express pair climbs out of Bergen's lower level through Carroll.
    return BERGEN_CLEARANCE_M*(1.0-smoothstep(-197.0,70.0,offset.x))

func width(point: Vector3, route: String, stop: String, at_station: float, platform_half: float) -> float:
    if route not in ["F","G"]: return NAN
    var offset := offset_at(point)
    if not offset.is_finite(): return NAN
    var spread := smoothstep(-401.0,-117.0,offset.x) \
        *(1.0-smoothstep(_chainage[-1]+128.0,_chainage[-1]+321.0,offset.x)) \
        *(1.0-smoothstep(59.0,115.0,offset.y))
    if spread<=0.0: return NAN
    var flare := (1.0-smoothstep(platform_half+12.0,platform_half+79.0,at_station)) if stop==ISLAND_STOP else 0.0
    return lerpf(INNER_OFFSET,lerpf(SIDE_OFFSET,ISLAND_OUTER_OFFSET,flare),spread)
