extends RefCounted

const SOURCE := "res://data/mta_crosstown_north.json"
const QUEENS_DOCK_HOLD := 56.0
const BROOKLYN_DOCK_HOLD := 78.0
const QUEENS_RUNOUT := 122.0
const BROOKLYN_RUNOUT := 105.0
const UNDER_CREEK_DROP := 4.25

var _source := PackedVector3Array()

func fit(points: PackedVector3Array,project: Callable,queens: Transform3D,brooklyn: Transform3D) -> PackedVector3Array:
    if points.size()<30: return points
    if _source.is_empty(): _load(project)
    if _source.size()<100: return points
    var a := _nearest(points,queens.origin)
    var b := _nearest(points,brooklyn.origin)
    if a.distance>1.0 or b.distance>1.0 or a.index==b.index: return points
    var back := int(a.index)>int(b.index)
    var axis := points.duplicate() if back else points
    if back: axis.reverse()
    var start := int(a.index) if not back else axis.size()-1-int(a.index)
    var stop := int(b.index) if not back else axis.size()-1-int(b.index)
    var begin := _walk(axis,start,1,QUEENS_DOCK_HOLD)
    var finish := _walk(axis,stop,-1,BROOKLYN_DOCK_HOLD)
    if finish-begin<12 or begin<1 or finish>=axis.size()-1: return points
    var source_from := _nearest(_source,axis[begin])
    var source_to := _nearest(_source,axis[finish])
    if source_from.distance>17.0 or source_to.distance>17.0 or int(source_to.index)-int(source_from.index)<100:
        return points
    var midline := PackedVector3Array([source_from.point])
    for i in range(int(source_from.index),int(source_to.index)):
        if _plan(midline[-1]-_source[i]).length_squared()>.04: midline.append(_source[i])
    if _plan(midline[-1]-source_to.point).length_squared()>.04: midline.append(source_to.point)
    var measures := PackedFloat64Array([0.0])
    for i in range(1,midline.size()):
        measures.append(measures[-1]+_plan(midline[i]-midline[i-1]).length())
    var run := measures[-1]
    if not (1250.0<run and run<1700.0): return points
    var north := axis[begin]
    var south := axis[finish]
    var enter := _plan(north-axis[begin-1]).normalized()
    var leave := _plan(axis[finish+1]-south).normalized()
    # Public data describes the plan, not an engineering level survey. Keep
    # both modeled dock datums and use a smooth, lower section under the creek.
    var under_creek := minf(north.y,south.y)-UNDER_CREEK_DROP
    var fitted := axis.slice(0,begin+1)
    for i in range(1,midline.size()-1):
        var at := measures[i]
        var point := midline[i]
        var toward_a := 1.0-_smooth(21.0,QUEENS_RUNOUT,at)
        var toward_b := 1.0-_smooth(19.0,BROOKLYN_RUNOUT,run-at)
        point = point.lerp(north+enter*at,toward_a).lerp(south+leave*(at-run),toward_b)
        point.y = lerpf(north.y,under_creek,_smooth(36.0,run*.32,at))
        point.y = lerpf(point.y,south.y,_smooth(run*.59,run-36.0,at))
        fitted.append(point)
    fitted.append_array(axis.slice(finish))
    if back: fitted.reverse()
    return fitted

func _load(project: Callable) -> void:
    var resource: Variant = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
    if not resource is Dictionary: return
    var raw := PackedVector3Array()
    for ll: Array in resource.get("coordinates",[]):
        raw.append(project.call(ll[0],ll[1]))
    for i in raw.size():
        if i<2 or i>=raw.size()-2:
            _source.append(raw[i])
        else:
            _source.append((raw[i-2]+4.0*raw[i-1]+6.0*raw[i]+4.0*raw[i+1]+raw[i+2])/16.0)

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
