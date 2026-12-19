extends RefCounted

const SOURCE := "res://data/mta_crosstown_north.json"
const MIDDLE := "res://data/mta_crosstown_middle.json"
const WIDTH_CELL := 18.0
const MODEL_HALF_WIDTH := 1.905
const QUEENS_DOCK_HOLD := 56.0
const BROOKLYN_DOCK_HOLD := 78.0
const QUEENS_RUNOUT := 122.0
const BROOKLYN_RUNOUT := 105.0
const UNDER_CREEK_DROP := 4.25

var _source := PackedVector3Array()
var _middle: Array[Dictionary] = []
var _width_cells := {}

func fit(points: PackedVector3Array,project: Callable,queens: Transform3D,brooklyn: Transform3D) -> PackedVector3Array:
    if points.size()<30: return points
    if _source.is_empty(): _load(project)
    return _fit_section(points,_source,queens,brooklyn,true)

func fit_middle(points: PackedVector3Array,project: Callable,frames: Dictionary) -> PackedVector3Array:
    if _middle.is_empty():
        var payload: Variant = JSON.parse_string(FileAccess.get_file_as_string(MIDDLE))
        if payload is Dictionary:
            for section: Dictionary in payload.get("sections",[]):
                var original := PackedVector3Array()
                var widths := PackedFloat64Array()
                for row: Array in section.coordinates:
                    original.append(project.call(row[0],row[1]))
                    widths.append(float(row[2]))
                _middle.append({"start":section.start,"end":section.end,"axis":_soften(original),"widths":widths})
    _width_cells.clear()
    var result := points
    for section: Dictionary in _middle:
        if frames.has(section.start) and frames.has(section.end):
            result = _fit_section(result,section.axis,frames[section.start],frames[section.end],false,section.widths)
    return result

func spacing(point: Vector3) -> float:
    var center := _plan(point)
    var base := _cell(center)
    var smallest := 1.6*1.6
    var width := NAN
    for dx in range(-1,2):
        for dz in range(-1,2):
            for row: Array in _width_cells.get(base+Vector2i(dx,dz),[]):
                var a: Vector3 = row[0]
                var delta: Vector3 = row[1]-a
                var along := clampf((center-a).dot(delta)/maxf(.001,delta.length_squared()),0.0,1.0)
                var distance := center.distance_squared_to(a+delta*along)
                if distance>=smallest: continue
                smallest = distance
                width = lerpf(row[2],row[3],along)
    return width

func _fit_section(points: PackedVector3Array,reference: PackedVector3Array,queens: Transform3D,
        brooklyn: Transform3D,creek: bool,source_widths := PackedFloat64Array()) -> PackedVector3Array:
    if reference.size()<30: return points
    var a := _nearest(points,queens.origin)
    var b := _nearest(points,brooklyn.origin)
    if a.distance>1.0 or b.distance>1.0 or a.index==b.index: return points
    var back := int(a.index)>int(b.index)
    var axis := points.duplicate() if back else points
    if back: axis.reverse()
    var start := int(a.index) if not back else axis.size()-1-int(a.index)
    var stop := int(b.index) if not back else axis.size()-1-int(b.index)
    var begin := _walk(axis,start,1,QUEENS_DOCK_HOLD if creek else 64.0)
    var finish := _walk(axis,stop,-1,BROOKLYN_DOCK_HOLD if creek else 67.0)
    if finish-begin<12 or begin<1 or finish>=axis.size()-1: return points
    var source_from := _nearest(reference,axis[begin])
    var source_to := _nearest(reference,axis[finish])
    if source_from.distance>24.0 or source_to.distance>24.0 or int(source_to.index)-int(source_from.index)<70:
        return points
    var midline := PackedVector3Array([source_from.point])
    var widths := PackedFloat64Array([MODEL_HALF_WIDTH])
    for i in range(int(source_from.index),int(source_to.index)):
        if _plan(midline[-1]-reference[i]).length_squared()<=.04: continue
        midline.append(reference[i])
        widths.append(_width(source_widths,i))
    if _plan(midline[-1]-source_to.point).length_squared()>.04:
        midline.append(source_to.point)
        widths.append(MODEL_HALF_WIDTH)
    var measures := PackedFloat64Array([0.0])
    for i in range(1,midline.size()):
        measures.append(measures[-1]+_plan(midline[i]-midline[i-1]).length())
    var run := measures[-1]
    if creek and not (1250.0<run and run<1700.0): return points
    if not creek and not (390.0<run and run<1450.0): return points
    var north := axis[begin]
    var south := axis[finish]
    var enter := _plan(north-axis[begin-1]).normalized()
    var leave := _plan(axis[finish+1]-south).normalized()
    # Public data describes the plan, not an engineering level survey. Keep
    # both modeled dock datums and use a smooth, lower section under the creek.
    var under_creek := minf(north.y,south.y)-UNDER_CREEK_DROP
    var fitted := axis.slice(0,begin+1)
    var last_width := MODEL_HALF_WIDTH
    for i in range(1,midline.size()-1):
        var at := measures[i]
        var point := midline[i]
        var toward_a := 1.0-_smooth(21.0,QUEENS_RUNOUT if creek else 143.0,at)
        var toward_b := 1.0-_smooth(19.0,BROOKLYN_RUNOUT if creek else 136.0,run-at)
        point = point.lerp(north+enter*at,toward_a).lerp(south+leave*(at-run),toward_b)
        if creek:
            point.y = lerpf(north.y,under_creek,_smooth(36.0,run*.32,at))
            point.y = lerpf(point.y,south.y,_smooth(run*.59,run-36.0,at))
        else:
            point.y = lerpf(north.y,south.y,_smooth(26.0,run-26.0,at))
            # Keep today's dock road positions. Only adopt the LRS pair
            # separation away from the straight platform approaches.
            var blend := _smooth(48.0,150.0,at)*_smooth(48.0,150.0,run-at)
            var width := lerpf(MODEL_HALF_WIDTH,widths[i],blend)
            _add_width(fitted[-1],point,last_width,width)
            last_width = width
        fitted.append(point)
    if not creek: _add_width(fitted[-1],south,last_width,MODEL_HALF_WIDTH)
    fitted.append_array(axis.slice(finish))
    if back: fitted.reverse()
    return fitted

func _load(project: Callable) -> void:
    var resource: Variant = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
    if not resource is Dictionary: return
    var raw := PackedVector3Array()
    for ll: Array in resource.get("coordinates",[]):
        raw.append(project.call(ll[0],ll[1]))
    _source = _soften(raw)

func _soften(raw: PackedVector3Array) -> PackedVector3Array:
    var softened := PackedVector3Array()
    for i in raw.size():
        if i<2 or i>=raw.size()-2:
            softened.append(raw[i])
        else:
            softened.append((raw[i-2]+4.0*raw[i-1]+6.0*raw[i]+4.0*raw[i+1]+raw[i+2])/16.0)
    return softened

func _add_width(a: Vector3,b: Vector3,w1: float,w2: float) -> void:
    if absf(w1-MODEL_HALF_WIDTH)<.002 and absf(w2-MODEL_HALF_WIDTH)<.002: return
    var key := _cell(a.lerp(b,.5))
    if not _width_cells.has(key): _width_cells[key] = []
    _width_cells[key].append([_plan(a),_plan(b),w1,w2])

static func _cell(point: Vector3) -> Vector2i:
    return Vector2i(floori(point.x/WIDTH_CELL),floori(point.z/WIDTH_CELL))

static func _width(values: PackedFloat64Array,i: int) -> float:
    if values.is_empty(): return MODEL_HALF_WIDTH
    if i<2 or i>=values.size()-2: return values[i]
    return (values[i-2]+4.0*values[i-1]+6.0*values[i]+4.0*values[i+1]+values[i+2])/16.0

func _nearest(points: PackedVector3Array,world: Vector3) -> Dictionary:
    var at := _plan(world)
    var result := {"index":0,"distance":INF,"point":Vector3.INF}
    for i in range(1,points.size()):
        var a := _plan(points[i-1])
        var b := _plan(points[i])
        var on_span := Geometry3D.get_closest_point_to_segment(at,a,b)
        var distance := on_span.distance_to(at)
        if distance<float(result.distance):
            result = {"index":i,"distance":distance,"point":on_span}
    return result

func _walk(points: PackedVector3Array,start: int,step: int,need: float) -> int:
    var distance := 0.0
    var i := start
    while distance<need and i+step>=0 and i+step<points.size():
        distance += _plan(points[i+step]-points[i]).length()
        i += step
    return i

static func _smooth(a: float,b: float,t: float) -> float:
    var u := clampf((t-a)/(b-a),0.0,1.0)
    return u*u*u*(10.0+u*(-15.0+6.0*u))

static func _plan(point: Vector3) -> Vector3:
    return Vector3(point.x,0.0,point.z)
