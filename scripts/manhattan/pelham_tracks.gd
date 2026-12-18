extends RefCounted

const ARCHIVE := "res://data/mta_pelham_running_tracks.json"
const OUTER_APPROACH := "res://data/mta_pelham_outer_approach.json"
const EXPRESS_STOPS := ["619","613","608"]
const STOPS := ["619","618","617","616","615","614","613","612","611","610","609","608"]
const SOUTH_SEAM := [40.812079,-73.928587]
const NORTH_SEAM := [40.834255,-73.851222]
const ORDINARY_SPACING := 1.905
const PLATFORM_STRAIGHT := 109.0

var _outer := Curve3D.new()
var _middle := Curve3D.new()
var _limits := Rect2()
var _distance := PackedFloat64Array()
var _width := PackedFloat32Array()
var _grade_marks := PackedVector2Array()
var _stops := {}
var _frames := {}
var _south := INF
var _north := INF

func configure(lines: Array, stops: Array, project: Callable, rough_level: Callable) -> void:
    var archive: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVE))
    if not archive is Dictionary: return
    _stops = archive.stops
    _outer.bake_interval = 4.0
    _middle.bake_interval = 4.0
    var replacement: Array = []
    for row: Array in archive.local_axis:
        var location := _horizontal(project.call(row[0],row[1]))
        var at := Vector2(location.x,location.z)
        if _outer.point_count==0:
            _limits = Rect2(at,Vector2.ZERO)
            _distance.append(0.0)
        else:
            _limits = _limits.expand(at)
            _distance.append(_distance[-1]+location.distance_to(_outer.get_point_position(_outer.point_count-1)))
        _outer.add_point(location)
        _width.append(row[2])
        replacement.append(row.slice(0,2))
    for row: Array in archive.tracks["IRT-P-M"].vertices:
        _middle.add_point(_horizontal(project.call(row[0],row[1])))
    _limits = _limits.grow(62.0)
    var locations := {}
    for station: Dictionary in stops:
        var id := String(station.id)
        if id not in STOPS: continue
        var location := _horizontal(project.call(station.lat,station.lon))
        locations[id] = _outer.get_closest_offset(location)
        var level: float = rough_level.call(station.lat,station.lon,"6")
        _stops[id]["level"] = level
    for id: String in STOPS:
        var chainage: float = locations[id]
        var level: float = _stops[id].level
        _grade_marks.append(Vector2(chainage-PLATFORM_STRAIGHT,level))
        _grade_marks.append(Vector2(chainage+PLATFORM_STRAIGHT,level))
    _south = locations["619"]
    _north = locations["608"]
    var approach := _outer_approach()
    for line: Dictionary in lines:
        if line.id not in ["6","6X"]: continue
        for i in line.paths.size():
            var path: Array = line.paths[i]
            if not approach.is_empty(): path = _attach_outer_approach(path,approach)
            var a := path.find(SOUTH_SEAM)
            var b := path.find(NORTH_SEAM)
            if a<0 or b<0 or a==b: continue
            var middle := replacement.duplicate()
            if a>b: middle.reverse()
            line.paths[i] = path.slice(0,mini(a,b)+1)+middle+path.slice(maxi(a,b))


static func _outer_approach() -> Array:
    var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUTER_APPROACH))
    if not source is Dictionary or not source.get("path") is Array or source.path.size()<3:
        return []
    return source.path


static func _attach_outer_approach(path: Array, approach: Array) -> Array:
    var south := path.find(approach[0])
    var north := path.find(approach[-1])
    if south<0 or north<0 or south==north: return path
    var middle := approach.slice(1,-1)
    if south>north: middle.reverse()
    return path.slice(0,mini(south,north)+1)+middle+path.slice(maxi(south,north))


static func _horizontal(point: Vector3) -> Vector3:
    return Vector3(point.x,0.0,point.z)

func has_station(id: String) -> bool:
    return _stops.has(id)

func station_width(id: String) -> float:
    return float(_stops[id].width)

func attach_stations(placements: Array[Transform3D], by_id: Dictionary) -> void:
    for id: String in _stops:
        _frames[id] = placements[by_id[id]]

func _chainage(point: Vector3, route: String) -> float:
    if route not in ["6","6X"] or not _limits.has_point(Vector2(point.x,point.z)): return -INF
    var flat := _horizontal(point)
    var chain := _outer.get_closest_offset(flat)
    if _outer.sample_baked(chain).distance_squared_to(flat)>33.0*33.0: return -INF
    return chain

func _corridor_weight(chain: float) -> float:
    if not is_finite(chain): return 0.0
    return smoothstep(0.0,106.0,chain)*(1.0-smoothstep(_distance[-1]-133.0,_distance[-1],chain))

func _express_weight(chain: float) -> float:
    # The source provides rail axes, not a single service-specific switch path.
    return smoothstep(_south-235.0,_south-111.0,chain)*(1.0-smoothstep(_north+113.0,_north+278.0,chain))

func _deck_near(point: Vector3) -> Array:
    for id: String in _frames:
        var frame: Transform3D = _frames[id]
        var local := frame.affine_inverse()*point
        if absf(local.x)<24.0 and absf(local.z)<141.0:
            return [id,frame,local,1.0-smoothstep(PLATFORM_STRAIGHT,140.0,absf(local.z))]
    return []

func level(point: Vector3, route: String, fallback: float) -> float:
    var chain := _chainage(point,route)
    var weight := _corridor_weight(chain)
    if weight<=0.0: return fallback
    var y := _grade_marks[-1].y
    for i in range(1,_grade_marks.size()):
        var high := _grade_marks[i]
        if chain>high.x: continue
        var low := _grade_marks[i-1]
        y = lerpf(low.y,high.y,smoothstep(low.x,high.x,chain))
        break
    return lerpf(fallback,y,weight)

func align(point: Vector3, fitted: Vector3, route: String) -> Vector3:
    var chain := _chainage(point,route)
    var weight := _corridor_weight(chain)
    if weight<=0.0: return fitted
    var local := _outer.sample_baked(chain)
    var target := Vector3(local.x,point.y,local.z)
    if route=="6X":
        var inner := _middle.get_closest_point(local)
        if inner.distance_squared_to(local)<49.0:
            target = target.lerp(Vector3(inner.x,target.y,inner.z),_express_weight(chain))
    var deck := _deck_near(target)
    if not deck.is_empty():
        var frame: Transform3D = deck[1]
        var station := frame*Vector3(0,0,deck[2].z)
        target = target.lerp(Vector3(station.x,target.y,station.z),deck[3])
    return fitted.lerp(target,weight)

func spacing(point: Vector3, route: String) -> float:
    var chain := _chainage(point,route)
    var influence := _corridor_weight(chain)
    if influence<=0.0: return NAN
    var i := clampi(_distance.bsearch(chain),1,_distance.size()-1)
    var mix := inverse_lerp(_distance[i-1],_distance[i],chain)
    var half := lerpf(_width[i-1],_width[i],mix)
    var deck := _deck_near(point)
    if not deck.is_empty(): half = lerpf(half,station_width(deck[0]),deck[3])
    half = lerpf(ORDINARY_SPACING,half,influence)
    if route=="6X": half *= 1.0-_express_weight(chain)
    return half
