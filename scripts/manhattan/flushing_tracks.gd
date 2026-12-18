extends RefCounted

const ARCHIVE := "res://data/mta_flushing_running_tracks.json"
const STOPS := ["716","715","714","713","712","711","710","709","708","707","706","705","702"]
const ISLAND_STOPS := ["712","707"]
const EXPRESS_STOPS := ["718","712","707","702"]
const WEST := [40.74922,-73.93772]
const EAST := [40.755802,-73.841687]
const DECK_END := 103.0
const FLYOVER := 6.05

var _local := Curve3D.new()
var _middle := Curve3D.new()
var _limits := Rect2()
var _chain := PackedFloat64Array()
var _width := PackedFloat32Array()
var _grade_marks := PackedVector2Array()
var _stations := {}
var _frames := {}
var _marks := {}
var _central_start := 0.0

func configure(lines: Array, stops: Array, project: Callable, rough_level: Callable) -> void:
    var archive: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVE))
    if not archive is Dictionary: return
    _stations = archive.stops
    _local.bake_interval = 3.0
    _middle.bake_interval = 3.0
    var replacement: Array = []
    for row: Array in archive.local_axis:
        var point := _horizontal(project.call(row[0],row[1]))
        var at := Vector2(point.x,point.z)
        if _local.point_count==0:
            _limits = Rect2(at,Vector2.ZERO)
            _chain.append(0.0)
        else:
            _limits = _limits.expand(at)
            _chain.append(_chain[-1]+point.distance_to(_local.get_point_position(_local.point_count-1)))
        _local.add_point(point)
        _width.append(row[2])
        replacement.append(row.slice(0,2))
    for row: Array in archive.tracks["IRT-C-M"].vertices:
        _middle.add_point(_horizontal(project.call(row[0],row[1])))
    _limits = _limits.grow(68.0)
    _central_start = _local.get_closest_offset(_middle.get_point_position(0))

    var by_stop := {}
    for station: Dictionary in stops:
        var id := String(station.id)
        by_stop[id] = station
        if id in STOPS and id not in EXPRESS_STOPS:
            station.routes.erase("7X")
    for id: String in STOPS:
        var row: Dictionary = _stations[id]
        var at := _horizontal(project.call(row.local_midpoint[0],row.local_midpoint[1]))
        var chain := _local.get_closest_offset(at)
        var level: float = rough_level.call(by_stop[id].lat,by_stop[id].lon,"7")
        _marks[id] = chain
        row["model_level"] = level
        var forward := (_local.sample_baked(chain+42.0)-_local.sample_baked(chain-42.0)).normalized()
        _frames[id] = Transform3D(Basis(forward.cross(Vector3.UP),Vector3.UP,-forward),Vector3(at.x,level,at.z))
        _grade_marks.append(Vector2(chain-DECK_END,level))
        _grade_marks.append(Vector2(chain+DECK_END,level))

    for line: Dictionary in lines:
        if line.id not in ["7","7X"]: continue
        for i in line.paths.size():
            var path: Array = line.paths[i]
            var west := path.find(WEST)
            var east := path.find(EAST)
            if west<0 or east<0 or west==east: continue
            var middle := replacement.duplicate()
            if west>east: middle.reverse()
            line.paths[i] = path.slice(0,mini(west,east)+1)+middle+path.slice(maxi(west,east))
            if line.id!="7X": continue
            var variant: Dictionary = line.path_variants[i]
            var calls: Array = variant.stops
            var regular := calls.filter(func(id: String) -> bool:
                return not STOPS.has(id) or EXPRESS_STOPS.has(id))
            variant["stops"] = regular
            line.path_call_ids[i] = regular
            variant["service_note"] = "Regular peak express pattern; construction service not replayed."

static func _horizontal(point: Vector3) -> Vector3:
    return Vector3(point.x,0.0,point.z)

func has_station(id: String) -> bool:
    return _frames.has(id)

func station_frame(id: String) -> Transform3D:
    return _frames[id]

func station_width(id: String) -> float:
    return float(_stations[id].width)

func station_middle(id: String) -> float:
    return float(_stations[id].middle_toward_flushing_m)

func _chainage(point: Vector3, route: String) -> float:
    if route not in ["7","7X"] or not _limits.has_point(Vector2(point.x,point.z)): return -INF
    var flat := _horizontal(point)
    var chain := _local.get_closest_offset(flat)
    if _local.sample_baked(chain).distance_squared_to(flat)>33.0*33.0: return -INF
    return chain

func _corridor_weight(chain: float) -> float:
    if not is_finite(chain): return 0.0
    return smoothstep(0.0,114.0,chain)*(1.0-smoothstep(_chain[-1]-107.0,_chain[-1],chain))

func _express_weight(chain: float) -> float:
    var willets: float = _marks["702"]
    return smoothstep(_central_start-70.0,_central_start+95.0,chain)         *(1.0-smoothstep(willets+120.0,willets+310.0,chain))

func _express_height(chain: float) -> float:
    var south: float = _marks["705"]
    return FLYOVER*(1.0-smoothstep(101.0,360.0,absf(chain-south)))

func _deck_near(point: Vector3) -> Array:
    for id: String in _frames:
        var frame: Transform3D = _frames[id]
        var local := frame.affine_inverse()*point
        if absf(local.x)<24.0 and absf(local.z)<146.0:
            return [id,frame,local,1.0-smoothstep(DECK_END,146.0,absf(local.z))]
    return []

func _height(chain: float, route: String) -> float:
    var y := _grade_marks[-1].y
    for i in range(1,_grade_marks.size()):
        var high := _grade_marks[i]
        if chain>high.x: continue
        var low := _grade_marks[i-1]
        y = lerpf(low.y,high.y,smoothstep(low.x,high.x,chain))
        break
    return y+(_express_height(chain) if route=="7X" else 0.0)

func align(point: Vector3, fitted: Vector3, route: String) -> Vector3:
    var chain := _chainage(point,route)
    var weight := _corridor_weight(chain)
    if weight<=0.0: return fitted
    var local := _local.sample_baked(chain)
    var target := Vector3(local.x,_height(chain,route),local.z)
    var center_blend := _express_weight(chain) if route=="7X" else 0.0
    if center_blend>0.0:
        var inner := _middle.get_closest_point(local)
        if inner.distance_squared_to(local)<21.0*21.0:
            target = target.lerp(Vector3(inner.x,target.y,inner.z),center_blend)
    var deck := _deck_near(target)
    if not deck.is_empty():
        var frame: Transform3D = deck[1]
        var shift := station_middle(deck[0])*center_blend
        var station := frame*Vector3(shift,0,deck[2].z)
        target = target.lerp(Vector3(station.x,target.y,station.z),deck[3])
    return fitted.lerp(target,weight)

func spacing(point: Vector3, route: String) -> float:
    var chain := _chainage(point,route)
    var weight := _corridor_weight(chain)
    if weight<=0.0: return NAN
    var i := clampi(_chain.bsearch(chain),1,_chain.size()-1)
    var mix := inverse_lerp(_chain[i-1],_chain[i],chain)
    var half := lerpf(_width[i-1],_width[i],mix)
    var deck := _deck_near(point)
    if not deck.is_empty(): half = lerpf(half,station_width(deck[0]),deck[3])
    half = lerpf(1.905,half,weight)
    if route=="7X": half *= 1.0-_express_weight(chain)
    return half
