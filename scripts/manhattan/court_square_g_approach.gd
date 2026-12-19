extends RefCounted

const Source := preload("res://data/mta_court_square_g_approach.json")
const CourtSquare := preload("res://scripts/manhattan/court_square_g.gd")
const MODEL_HALF_WIDTH := 1.905
const COURT_HOLD := 98.0
const COURT_RUNOUT := 130.0
const HORIZONTAL_LOCK_END := 469.0
const TWENTY_FIRST_HOLD := 483.0
const STATION_LEVEL_AT := 473.0
const WIDTH_CAPTURE := 1.5

var _source := PackedVector3Array()
var _stations := PackedFloat64Array()
var _source_widths := PackedFloat64Array()
var _guides := PackedVector3Array()
var _widths := PackedFloat64Array()
var _bounds := Rect2()


func fit(points: PackedVector3Array, project: Callable, court: Transform3D,
        twenty_first: Transform3D, station_width: Callable) -> PackedVector3Array:
    _guides.clear()
    _widths.clear()
    if points.size()<30: return points
    if _source.is_empty(): _load(project)
    if _source.size()<125 or _stations[-1]<550.0 or _stations[-1]>600.0: return points
    var a := _nearest(points,court.origin,0,points.size()-1)
    var b := _nearest(points,twenty_first.origin,0,points.size()-1)
    if a.distance>.85 or b.distance>.85 or a.index==b.index: return points
    var backward := int(a.index)>int(b.index)
    var axis := points
    if backward:
        axis = points.duplicate()
        axis.reverse()
        a = _nearest(axis,court.origin,0,axis.size()-1)
        b = _nearest(axis,twenty_first.origin,0,axis.size()-1)
    var first := _stations.bsearch(COURT_HOLD)-1
    var last := _stations.bsearch(TWENTY_FIRST_HOLD)
    var begin := _nearest(axis,_source[first],int(a.index),int(b.index)+1)
    var end := _nearest(axis,_source[last],int(begin.index),int(b.index)+1)
    if begin.distance>4.0 or end.distance>4.0 or int(end.index)<=int(begin.index): return points
    var y0 := float(begin.point.y)
    var y1 := float(end.point.y)
    # LRS supplies plan only. The existing dock-level approaches are the
    # vertical anchors; interpolate between them with zero end slope.
    if absf(y1-y0)/(_stations[last]-_stations[first])>.023: return points
    var sample_index := int(begin.index)
    for i in range(first,last+1):
        var old := _nearest(axis,_source[i],sample_index,int(end.index)+1)
        if old.distance>4.0 or int(old.index)<sample_index:
            _guides.clear()
            _widths.clear()
            return points
        sample_index = int(old.index)
        var s := float(_stations[i])
        var anchor: Vector3 = old.point
        var strength := _ease(COURT_HOLD,COURT_RUNOUT,s)*(1.0-_ease(HORIZONTAL_LOCK_END,TWENTY_FIRST_HOLD,s))
        var designed := anchor.lerp(_source[i],strength)
        designed.y = lerpf(y0,y1,_ease(_stations[first],STATION_LEVEL_AT,s))
        var fallback := CourtSquare.spacing(court,anchor)
        if not is_finite(fallback) and station_width.is_valid(): fallback = station_width.call(anchor)
        if not is_finite(fallback): fallback = MODEL_HALF_WIDTH
        _guides.append(designed)
        _widths.append(lerpf(fallback,_source_widths[i],strength))
    var result := axis.slice(0,int(begin.index)+1)
    if result[-1].distance_to(_guides[0])<.009:
        result.resize(result.size()-1)
    result.append_array(_guides)
    var finish := int(end.index)+1
    if _guides[-1].distance_to(axis[finish])<.009: finish += 1
    result.append_array(axis.slice(finish))
    if backward: result.reverse()
    _bounds = Rect2(_flat(_guides[0]),Vector2.ZERO)
    for point in _guides:
        _bounds = _bounds.expand(_flat(point))
    _bounds = _bounds.grow(WIDTH_CAPTURE)
    return result


func spacing(point: Vector3) -> float:
    var at := _flat(point)
    if _guides.is_empty() or not _bounds.has_point(at): return NAN
    var best := WIDTH_CAPTURE*WIDTH_CAPTURE
    var width := NAN
    for i in range(1,_guides.size()):
        var from := _flat(_guides[i-1])
        var delta := _flat(_guides[i])-from
        var fraction := clampf((at-from).dot(delta)/maxf(.001,delta.length_squared()),0.0,1.0)
        var distance := at.distance_squared_to(from+delta*fraction)
        if distance>=best: continue
        if absf(point.y-lerpf(_guides[i-1].y,_guides[i].y,fraction))>1.8: continue
        best = distance
        width = lerpf(_widths[i-1],_widths[i],fraction)
    return width


func _load(project: Callable) -> void:
    for row: Array in Source.data.coordinates:
        var point: Vector3 = project.call(row[0],row[1])
        _stations.append(0.0 if _source.is_empty() else _stations[-1]+_flat(_source[-1]-point).length())
        _source.append(point)
        _source_widths.append(float(row[2]))


static func _nearest(points: PackedVector3Array, target: Vector3, first: int, last: int) -> Dictionary:
    var best := INF
    var segment := first
    var position := points[first]
    for i in range(first,mini(last,points.size()-1)):
        var a := points[i]
        var b := points[i+1]
        var delta := _flat(b-a)
        if delta.length_squared()<.001: continue
        var along := clampf(_flat(target-a).dot(delta)/delta.length_squared(),0.0,1.0)
        var fitted := a.lerp(b,along)
        var d := _flat(fitted-target).length_squared()
        if d>=best: continue
        best = d
        position = fitted
        segment = i
    return {"distance":sqrt(best),"index":segment,"point":position}


static func _ease(a: float,b: float,t: float) -> float:
    var u := clampf((t-a)/(b-a),0.0,1.0)
    return u*u*u*(10.0+u*(-15.0+6.0*u))


static func _flat(point: Vector3) -> Vector2:
    return Vector2(point.x,point.z)
