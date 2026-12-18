extends RefCounted

const ARCHIVE := "res://data/mta_flatbush_running_tracks.json"
const IRT_STOPS := ["235","236","237","238"]
const BRIGHTON_STOPS := ["D24","D25"]
const DEFAULT_WIDTH := 1.905
const ANCHORS := {"local":[[40.688246,-73.980492],[40.670682,-73.958131]],
    "express":[[40.688246,-73.980492],[40.670682,-73.958131]],
    "brighton":[[40.687437,-73.977522],[40.661614,-73.962246]]}
const TRACKS := {"local":["IRT-E-1","IRT-E-4"],"express":["IRT-E-2","IRT-E-3"],
    "brighton":["BMT-A-3","BMT-A-4"]}

class Axis:
    var points := PackedVector2Array()
    var chain := PackedFloat64Array()
    var bounds := Rect2()
    var bins := {}
    const CELL := 95.0

    func _init(coordinates: Array, project: Callable) -> void:
        for ll: Array in coordinates:
            var p: Vector3 = project.call(ll[0],ll[1])
            var at := Vector2(p.x,p.z)
            if points.is_empty():
                chain.append(0.0)
                bounds = Rect2(at,Vector2.ZERO)
            elif points[-1].distance_squared_to(at)>.005:
                chain.append(chain[-1]+points[-1].distance_to(at))
                bounds = bounds.expand(at)
            else:
                continue
            points.append(at)
        bounds = bounds.grow(110.0)
        for i in range(1,points.size()):
            var a := points[i-1]
            var b := points[i]
            var low := _cell(a.min(b)-Vector2.ONE*102.0)
            var high := _cell(a.max(b)+Vector2.ONE*102.0)
            for x in range(low.x,high.x+1):
                for z in range(low.y,high.y+1):
                    var cell := Vector2i(x,z)
                    if not bins.has(cell): bins[cell] = PackedInt32Array()
                    bins[cell].append(i)

    func _cell(at: Vector2) -> Vector2i:
        return Vector2i(floori(at.x/CELL),floori(at.y/CELL))

    func nearest(at: Vector2, allow_far := false) -> Vector4:
        var closest := Vector4(0.0,0.0,0.0,INF)
        var nearby: Variant = bins.get(_cell(at),null)
        if nearby==null:
            if not allow_far: return closest
            nearby = range(1,points.size())
        for i: int in nearby:
            var a := points[i-1]
            var d := points[i]-a
            var t := clampf((at-a).dot(d)/d.length_squared(),0.0,1.0)
            var hit := a+d*t
            var dist := at.distance_squared_to(hit)
            if dist>=closest.w: continue
            closest = Vector4(hit.x,hit.y,lerpf(chain[i-1],chain[i],t),dist)
        return closest

var _axes := {}
var _native := {}
var _stations := {}
var _frames := {}
var _grade_marks := PackedVector2Array()
var _chain_at := {}
var _brighton_marks := PackedVector2Array()
var _brighton_southeast := 0.0

static func role(route: String, variant: String) -> String:
    if route in ["2","3"] or (route=="4" and variant=="overnight_local_new_lots"): return "local"
    if route in ["4","5"]: return "express"
    if route in ["B","Q"]: return "brighton"
    return ""

func configure(lines: Array, stops: Array, project: Callable, rough_level: Callable) -> void:
    var archive: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVE))
    if not archive is Dictionary: return
    _stations = archive.stations
    for name: String in TRACKS:
        _axes[name] = Axis.new(archive.pairs[name].derived_midline,project)
        for track: String in TRACKS[name]:
            _native[track] = Axis.new(archive.track[track].path,project)
    _apply_centerlines(lines,archive.pairs)
    var local: Axis = _axes.local
    var brighton: Axis = _axes.brighton
    var levels := {}
    for station: Dictionary in stops:
        var id := String(station.id)
        if id not in IRT_STOPS and id not in BRIGHTON_STOPS: continue
        var p: Vector3 = project.call(station.lat,station.lon)
        _chain_at[id] = local.nearest(Vector2(p.x,p.z)).z
        levels[id] = rough_level.call(station.lat,station.lon,"2" if id in IRT_STOPS else "Q")
    for id: String in IRT_STOPS:
        if id=="237": _grade_marks.append(Vector2(_chain_at.D25,levels.D25))
        var mile: float = _chain_at[id]
        _grade_marks.append(Vector2(mile-105.0,levels[id]))
        _grade_marks.append(Vector2(mile+105.0,levels[id]))
    var confluence := local.nearest(Vector2(3172.0,1973.0)).z
    var under_park := local.nearest(Vector2(3734.0,2999.0)).z
    _brighton_southeast = brighton.nearest(Vector2(3734.0,2999.0)).z
    _brighton_marks = PackedVector2Array([
        Vector2(_chain_at.D24-100.0,levels.D24-4.9),Vector2(_chain_at.D24+100.0,levels.D24-4.9),
        Vector2(confluence,_upper(confluence)-6.3),Vector2(_chain_at["236"]-85.0,levels["236"]-6.3),
        Vector2(_chain_at["236"],levels["236"]-6.3),
        Vector2(_chain_at.D25-102.0,levels.D25),Vector2(_chain_at.D25+102.0,levels.D25),
        Vector2(_chain_at["237"],levels["237"]-5.3),Vector2(under_park,_upper(under_park)-12.8),
    ])

func _apply_centerlines(lines: Array, pairs: Dictionary) -> void:
    for line: Dictionary in lines:
        var paths: Array = line.get("paths",[])
        var variants: Array = line.get("path_variants",[])
        for i in mini(paths.size(),variants.size()):
            var name := role(String(line.id),String(variants[i].get("id","")))
            if not ANCHORS.has(name): continue
            var path: Array = paths[i]
            var anchors: Array = ANCHORS[name]
            var first := path.find(anchors[0])
            var last := path.find(anchors[1])
            if first<0 or last<0 or first==last: continue
            var middle: Array = pairs[name].derived_midline.duplicate()
            if first>last: middle.reverse()
            paths[i] = path.slice(0,mini(first,last)+1)+middle+path.slice(maxi(first,last))

func attach_stations(placements: Array[Transform3D], by_id: Dictionary) -> void:
    for stop: String in IRT_STOPS+BRIGHTON_STOPS:
        if by_id.has(stop): _frames[stop] = placements[by_id[stop]]

func station_width(stop: String, name: String) -> float:
    if not _stations.has(stop): return DEFAULT_WIDTH
    return maxf(DEFAULT_WIDTH,.5*float(_stations[stop][name].track_spacing_m))

func _axis_at(point: Vector3, name: String) -> Vector4:
    if not _axes.has(name): return Vector4(0.0,0.0,0.0,INF)
    var axis: Axis = _axes[name]
    var at := Vector2(point.x,point.z)
    return axis.nearest(at) if axis.bounds.has_point(at) else Vector4(0.0,0.0,0.0,INF)

func _weight(sample: Vector4, name: String) -> float:
    if sample.w>3600.0: return 0.0
    var axis: Axis = _axes[name]
    var start := smoothstep(0.0,152.0 if name=="brighton" else 120.0,sample.z)
    var end := 1.0-smoothstep(axis.chain[-1]-185.0,axis.chain[-1],sample.z)
    return start*end*(1.0-smoothstep(20.0,60.0,sqrt(sample.w)))

func _near_deck(point: Vector3, name: String) -> String:
    var choices := BRIGHTON_STOPS if name=="brighton" else IRT_STOPS if name=="local" else ["235"]
    for stop: String in choices:
        if not _frames.has(stop): continue
        var frame: Transform3D = _frames[stop]
        var delta := frame.affine_inverse()*point
        if absf(delta.x)<34.0 and absf(delta.z)<141.0: return stop
    return ""

func align(point: Vector3, fallback: Vector3, route: String, variant: String) -> Vector3:
    var name := role(route,variant)
    var sample := _axis_at(point,name)
    var strength := _weight(sample,name)
    if strength<=0.0: return fallback
    var matched := Vector3(sample.x,point.y,sample.y)
    var stop := _near_deck(matched,name)
    if not stop.is_empty():
        var frame: Transform3D = _frames[stop]
        var local := frame.affine_inverse()*matched
        var amount := 1.0-smoothstep(106.0,139.0,absf(local.z))
        var deck_axis := frame*Vector3(0.0,0.0,local.z)
        matched = matched.lerp(Vector3(deck_axis.x,matched.y,deck_axis.z),amount)
    return fallback.lerp(matched,strength)

func width(point: Vector3, route: String, variant: String) -> float:
    var name := role(route,variant)
    var sample := _axis_at(point,name)
    var strength := _weight(sample,name)
    if strength<=0.0: return NAN
    var native: Array = TRACKS[name]
    var a: Vector4 = _native[native[0]].nearest(Vector2(sample.x,sample.y))
    var b: Vector4 = _native[native[1]].nearest(Vector2(sample.x,sample.y))
    var half := .5*Vector2(a.x-b.x,a.y-b.y).length()
    var stop := _near_deck(point,name)
    if not stop.is_empty():
        var frame: Transform3D = _frames[stop]
        var run := absf((frame.affine_inverse()*point).z)
        half = lerpf(half,station_width(stop,name),1.0-smoothstep(106.0,139.0,run))
    return lerpf(DEFAULT_WIDTH,maxf(DEFAULT_WIDTH,half),strength)

func _sample_profile(marks: PackedVector2Array, mile: float) -> float:
    for i in range(1,marks.size()):
        if mile>marks[i].x: continue
        var a := marks[i-1]
        var b := marks[i]
        return lerpf(a.y,b.y,_grade_ease(inverse_lerp(a.x,b.x,mile)))
    return marks[-1].y

static func _grade_ease(t: float) -> float:
    # Flat platform profiles need zero slope at both ends of a climb.
    const EASE := .20
    t = clampf(t,0.0,1.0)
    if t<EASE: return t*t/(2.0*EASE*(1.0-EASE))
    if t>1.0-EASE:
        var remaining := 1.0-t
        return 1.0-remaining*remaining/(2.0*EASE*(1.0-EASE))
    return (t-.5*EASE)/(1.0-EASE)

func _upper(mile: float) -> float:
    return _sample_profile(_grade_marks,mile)

func level(point: Vector3, route: String, variant: String, fallback: float) -> float:
    var name := role(route,variant)
    var sample := _axis_at(point,name)
    var strength := _weight(sample,name)
    if strength<=0.0: return fallback
    var spine: Axis = _axes.local
    var mile := spine.nearest(Vector2(sample.x,sample.y),true).z
    var height := _upper(mile)
    if name=="express":
        height -= 6.7*smoothstep(_chain_at["236"]+105.0,_chain_at.D25-110.0,mile)
    elif name=="brighton":
        height = _sample_profile(_brighton_marks,mile)
        # Brighton leaves the shared structure south of Grand Army Plaza.
        height = lerpf(height,fallback,smoothstep(_brighton_southeast+72.0,_brighton_southeast+665.0,sample.z))
    return lerpf(fallback,height,strength)
