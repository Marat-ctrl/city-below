extends RefCounted

const ARCHIVE := "res://data/mta_queens_boulevard_tracks.json"
const STOPS := ["G14","G13","G12","G11"]
const ISLAND_STOP := "G14"
const FLAT_DECK := 109.0

class Pair:
    var axis := Curve3D.new()
    var chain := PackedFloat64Array()
    var widths := PackedFloat32Array()
    var bounds := Rect2()

    func _init(rows: Array, project: Callable) -> void:
        axis.bake_interval = 3.0
        for row: Array in rows:
            var point: Vector3 = project.call(row[0],row[1])
            point.y = 0.0
            var at := Vector2(point.x,point.z)
            if axis.point_count==0:
                bounds = Rect2(at,Vector2.ZERO)
                chain.append(0.0)
            else:
                bounds = bounds.expand(at)
                chain.append(chain[-1]+point.distance_to(axis.get_point_position(axis.point_count-1)))
            axis.add_point(point)
            widths.append(float(row[2]))
        bounds = bounds.grow(45.0)

    func locate(point: Vector3) -> float:
        if not bounds.has_point(Vector2(point.x,point.z)): return -INF
        point.y = 0.0
        var distance := axis.get_closest_offset(point)
        if axis.sample_baked(distance).distance_squared_to(point)>38.0*38.0: return -INF
        return distance

    func half_width(distance: float) -> float:
        var i := clampi(chain.bsearch(distance),1,chain.size()-1)
        return lerpf(widths[i-1],widths[i],inverse_lerp(chain[i-1],chain[i],distance))

var _pairs := {}
var _stations := {}
var _frames := {}
var _height_marks := {"local":PackedVector2Array(),"express":PackedVector2Array()}

static func role(route: String, variant: String) -> String:
    if route in ["M","R"] or (route=="F" and variant=="late_night_63rd"): return "local"
    if route in ["E","F","FX"]: return "express"
    return ""

func configure(lines: Array, stops: Array, project: Callable, rough_level: Callable) -> void:
    var archive: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVE))
    if not archive is Dictionary: return
    _stations = archive.stations
    for name: String in archive.pairs:
        _pairs[name] = Pair.new(archive.pairs[name].axis,project)
    var local: Pair = _pairs.local
    var locations := {}
    for station: Dictionary in stops: locations[String(station.id)] = station
    for id: String in STOPS:
        var site: Dictionary = _stations[id]
        var at: Vector3 = project.call(site.centre[0],site.centre[1])
        var distance := local.locate(at)
        var forward := (local.axis.sample_baked(distance+44.0)-local.axis.sample_baked(distance-44.0)).normalized()
        var stop: Dictionary = locations[id]
        at.y = rough_level.call(stop.lat,stop.lon,"R")
        _frames[id] = Transform3D(Basis(forward.cross(Vector3.UP),Vector3.UP,-forward),at)
        for name: String in _pairs:
            var pair: Pair = _pairs[name]
            var chain := pair.locate(at)
            var heights: PackedVector2Array = _height_marks[name]
            heights.append(Vector2(chain-FLAT_DECK,at.y))
            heights.append(Vector2(chain+FLAT_DECK,at.y))
            _height_marks[name] = heights

    for line: Dictionary in lines:
        for i in line.paths.size():
            if i>=line.get("path_variants",[]).size(): continue
            var name := role(String(line.id),String(line.path_variants[i].get("id","")))
            if name.is_empty(): continue
            var record: Dictionary = archive.pairs[name]
            var path: Array = line.paths[i]
            var low := path.find(record.anchors[0])
            var high := path.find(record.anchors[1])
            if low<0 or high<0 or low==high: continue
            var replacement: Array = record.axis.map(func(row: Array) -> Array: return row.slice(0,2))
            if low>high: replacement.reverse()
            line.paths[i] = path.slice(0,mini(low,high)+1)+replacement+path.slice(maxi(low,high))

func has_station(id: String) -> bool:
    return _frames.has(id)

func station_frame(id: String) -> Transform3D:
    return _frames[id]

func station_width(id: String, name: String) -> float:
    return float(_stations[id][name+"_half_spacing_m"])

func _weight(distance: float, pair: Pair, name: String) -> float:
    if not is_finite(distance): return 0.0
    var start := smoothstep(131.0,369.0,distance) if name=="local" else smoothstep(0.0,220.0,distance)
    return start*(1.0-smoothstep(pair.chain[-1]-135.0,pair.chain[-1],distance))

func _near_deck(point: Vector3) -> Array:
    for id: String in STOPS:
        var frame: Transform3D = _frames[id]
        var at := frame.affine_inverse()*point
        if absf(at.x)<22.0 and absf(at.z)<156.0:
            return [id,frame,at,1.0-smoothstep(FLAT_DECK,156.0,absf(at.z))]
    return []

func _height(chain: float, name: String, fallback: float) -> float:
    var heights: PackedVector2Array = _height_marks[name]
    var influence := smoothstep(heights[0].x-345.0,heights[0].x,chain) \
        *(1.0-smoothstep(heights[-1].x,heights[-1].x+212.0,chain))
    if influence<=0.0: return fallback
    var y := heights[-1].y
    for i in range(1,heights.size()):
        var high := heights[i]
        if chain>high.x: continue
        var low := heights[i-1]
        y = lerpf(low.y,high.y,smoothstep(low.x,high.x,chain))
        break
    return lerpf(fallback,y,influence)

func align(point: Vector3, fitted: Vector3, route: String, variant: String) -> Vector3:
    var name := role(route,variant)
    if not _pairs.has(name): return fitted
    var pair: Pair = _pairs[name]
    var distance := pair.locate(point)
    var influence := _weight(distance,pair,name)
    if influence<=0.0: return fitted
    var native := pair.axis.sample_baked(distance)
    var target := Vector3(native.x,_height(distance,name,point.y),native.z)
    var deck := _near_deck(target)
    if not deck.is_empty():
        var frame: Transform3D = deck[1]
        var shift := float(_stations[deck[0]].express_centre_x_m) if name=="express" else 0.0
        var straight := frame*Vector3(shift,0.0,deck[2].z)
        target = target.lerp(straight,deck[3])
    return fitted.lerp(target,influence)

func express_grade_weight(point: Vector3) -> float:
    if not _pairs.has("express"): return 0.0
    var pair: Pair = _pairs.express
    point.y = 0.0
    var end := pair.axis.get_point_position(pair.axis.point_count-1)
    var direction := (end-pair.axis.sample_baked(pair.chain[-1]-61.0)).normalized()
    var offset := point-end
    var east := offset.dot(direction)
    if east>0.0:
        var lateral := (offset-direction*east).length()
        return (1.0-smoothstep(69.0,352.0,east))*(1.0-smoothstep(32.0,60.0,lateral))
    var distance := pair.locate(point)
    return smoothstep(288.0,635.0,distance) if is_finite(distance) else 0.0


func spacing(point: Vector3, route: String, variant: String) -> float:
    var name := role(route,variant)
    if not _pairs.has(name): return NAN
    var pair: Pair = _pairs[name]
    var distance := pair.locate(point)
    var influence := _weight(distance,pair,name)
    if influence<=0.0: return NAN
    var width := pair.half_width(distance)
    var deck := _near_deck(point)
    if not deck.is_empty(): width = lerpf(width,station_width(deck[0],name),deck[3])
    return lerpf(1.905,width,influence)
