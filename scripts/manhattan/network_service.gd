extends RefCounted
## Deterministic game service over schematic GTFS corridors, not an MTA timetable.

const Rails := preload("res://scripts/manhattan/network_tracks.gd")
const CAPE_LAT := 40.70078
const CAPE_LON := -74.01419
const METRES_LAT := 111047.0
const METRES_LON := 111320.0 * cos(deg_to_rad(CAPE_LAT))
const CAR_PITCH := 15.6464
const CAR_COUNT := 4
const ACCELERATION := .92
const CRUISE := 15.6
const STATION_DWELL := 19.0
const END_DWELL := 24.0
const OFFSTAGE := 28.0
const HEADWAY := 390.0
const ANCHOR_RADIUS := 75.0


class Corridor:
    var route: String
    var color: String
    var family: String
    var index: int
    var points := PackedVector3Array()
    var metres := PackedFloat64Array()
    var hidden_spans: Array[Vector2] = []


class Run:
    var id: String
    var corridor: Corridor
    var direction: int
    var shift: float
    var cycle: float
    var start_times := PackedFloat64Array()
    var legs: Array[Dictionary] = []


var _runs: Array[Run] = []
var _spacing_at: Callable
var _clock := 0.0
var _head_rows: Array[Dictionary] = []
var _spotted: Dictionary[String,Dictionary] = {}
var _stale := true


func build(lines: Array, stops: Array, project: Callable, elevation: Callable,
        align_at: Callable = Callable(), spacing_at: Callable = Callable(),
        lead_at: Callable = Callable(), allows_span: Callable = Callable()) -> void:
    _runs.clear()
    _clock = 0.0
    _spacing_at = spacing_at
    _stale = true
    if not project.is_valid(): return
    var sampler := Rails.new()
    for line: Dictionary in lines:
        var route := String(line.get("id",""))
        var paths: Array = line.get("paths",[])
        for index: int in paths.size():
            var corridor := Corridor.new()
            corridor.route = route
            corridor.color = String(line.get("color","808183")).trim_prefix("#")
            corridor.family = sampler._family(route)
            corridor.index = index
            var source: PackedVector3Array = sampler._sample_path(paths[index],route,project,elevation)
            if source.size() < 2: continue
            corridor.points = _aligned_points(source,corridor.family,align_at,lead_at)
            if corridor.points.size() < 2: continue
            _mark_distances(corridor,allows_span)
            var calls := _locate_calls(corridor,stops,project)
            for direction: int in [-1,1]:
                _add_runs(corridor,calls,direction)
    sampler.free()


func advance(delta: float) -> void:
    if is_finite(delta) and delta > 0.0:
        _clock += delta
        _stale = true


func pose_at(id: String, offset_m: float) -> Transform3D:
    _refresh_heads()
    if not _spotted.has(id): return Transform3D.IDENTITY
    var head := _spotted[id]
    var run: Run = head.run
    return _pose(run,float(head.distance)-offset_m*run.direction)


func map_snapshot(include_cars := true) -> Array[Dictionary]:
    _refresh_heads()
    var rows: Array[Dictionary] = []
    for head: Dictionary in _head_rows:
        rows.append(_payload(head,include_cars))
    return rows


func sample_near(world_position: Vector3, radius: float = 420.0, height_range: float = 4.8,
        routes: Array = []) -> Array[Dictionary]:
    _refresh_heads()
    var neighbors: Array[Dictionary] = []
    var radius_squared := radius * radius
    for head: Dictionary in _head_rows:
        if not routes.is_empty() and head.run.corridor.route not in routes: continue
        var pose: Transform3D = head.pose
        var delta := pose.origin-world_position
        if absf(delta.y)>height_range or delta.length_squared()>radius_squared: continue
        if not _has_rail(head): continue
        neighbors.append(head)
    neighbors.sort_custom(func (a: Dictionary,b: Dictionary) -> bool:
        return world_position.distance_squared_to(a.pose.origin)<world_position.distance_squared_to(b.pose.origin))
    var rows: Array[Dictionary] = []
    for head: Dictionary in neighbors:
        if not _overlaps_visible_consist(head,rows):
            rows.append(_payload(head))
    return rows


func _aligned_points(source: PackedVector3Array, family: String, align_at: Callable, lead_at: Callable) -> PackedVector3Array:
    if lead_at.is_valid():
        var start: Vector3 = lead_at.call(source[0],family,source[0]-source[1])
        var finish: Vector3 = lead_at.call(source[-1],family,source[-1]-source[-2])
        if start.distance_to(source[0]) > 1.0: source.insert(0,start)
        if finish.distance_to(source[-1]) > 1.0: source.append(finish)
    if not align_at.is_valid(): return source
    var aligned := PackedVector3Array()
    for i in range(1,source.size()):
        var start := source[i-1]
        var finish := source[i]
        var cuts := maxi(1,ceili(start.distance_to(finish)/8.0))
        for cut in cuts:
            var point: Vector3 = align_at.call(start.lerp(finish,float(cut)/cuts),family)
            if aligned.is_empty() or aligned[-1].distance_squared_to(point)>.0025:
                aligned.append(point)
    var last: Vector3 = align_at.call(source[-1],family)
    if aligned.is_empty() or aligned[-1].distance_squared_to(last)>.0025:
        aligned.append(last)
    return aligned


func _mark_distances(corridor: Corridor, allows_span: Callable) -> void:
    corridor.metres.resize(corridor.points.size())
    for i in range(1,corridor.points.size()):
        var a := corridor.points[i-1]
        var b := corridor.points[i]
        var start := corridor.metres[i-1]
        var finish := start+a.distance_to(b)
        if allows_span.is_valid() and not allows_span.call(a,b,corridor.family):
            corridor.hidden_spans.append(Vector2(start,finish))
        corridor.metres[i] = finish


func _locate_calls(corridor: Corridor, stops: Array, project: Callable) -> Array[Dictionary]:
    var nearest_per_complex := {}
    for stop: Dictionary in stops:
        if corridor.route not in stop.get("routes",[]): continue
        var point: Vector3 = project.call(float(stop["lat"]),float(stop["lon"]))
        var closest := _closest_along(corridor,point)
        if closest.y > ANCHOR_RADIUS*ANCHOR_RADIUS: continue
        var id := String(stop["id"])
        var complex := String(stop.get("complex",id))
        if complex.is_empty(): complex = id
        if nearest_per_complex.has(complex) and float(nearest_per_complex[complex].offset)<=closest.y: continue
        nearest_per_complex[complex] = {"id":id,"distance":closest.x,"offset":closest.y}
    var calls: Array[Dictionary] = []
    for call_at: Dictionary in nearest_per_complex.values(): calls.append(call_at)
    calls.sort_custom(func (a: Dictionary,b: Dictionary) -> bool: return a.distance<b.distance)
    return calls


func _closest_along(corridor: Corridor, point: Vector3) -> Vector2:
    var locate := Vector2(point.x,point.z)
    var best := Vector2(0,INF)
    for i in range(1,corridor.points.size()):
        var previous := corridor.points[i-1]
        var next := corridor.points[i]
        var a := Vector2(previous.x,previous.z)
        var delta := Vector2(next.x,next.z)-a
        var square := delta.length_squared()
        if square < .0001: continue
        var step := clampf((locate-a).dot(delta)/square,0,1)
        var separation := locate.distance_squared_to(a+delta*step)
        if separation<best.y:
            best = Vector2(lerpf(corridor.metres[i-1],corridor.metres[i],step),separation)
    return best


func _add_runs(corridor: Corridor, station_calls: Array[Dictionary], direction: int) -> void:
    var calls := station_calls.duplicate()
    if calls.is_empty() or float(calls[0].distance) > 100.0:
        calls.push_front({"id":"","distance":0.0})
    if float(calls[-1].distance) < corridor.metres[-1]-100.0 or calls.size()==1:
        calls.append({"id":"","distance":corridor.metres[-1]})
    if direction<0: calls.reverse()
    var legs: Array[Dictionary] = []
    var starts := PackedFloat64Array()
    var seconds := 0.0
    for i in calls.size():
        var call_at: Dictionary = calls[i]
        if not String(call_at.id).is_empty():
            starts.append(seconds)
            legs.append({"distance":float(call_at.distance),"station_id":String(call_at.id)})
            seconds += END_DWELL if i==0 or i==calls.size()-1 else STATION_DWELL
        if i==calls.size()-1: continue
        var next: Dictionary = calls[i+1]
        var length := absf(float(next.distance)-float(call_at.distance))
        if length < .1: continue
        var peak := minf(CRUISE,sqrt(length*ACCELERATION))
        var ramp := peak/ACCELERATION
        var duration := 2.0*ramp + maxf(0.0,length-peak*ramp)/peak
        starts.append(seconds)
        legs.append({"distance":float(call_at.distance),"length":length,"ramp":ramp,
            "peak":peak,"duration":duration,"station_id":""})
        seconds += duration
    if starts.is_empty(): return
    var cycle := seconds+OFFSTAGE
    var count := maxi(1,floori(cycle/HEADWAY))
    var stencil := "%s:%d:%d" % [corridor.route,corridor.index,direction]
    var phase := float(posmod(stencil.hash(),10007))/10007.0
    starts.append(seconds)
    for slot in count:
        var run := Run.new()
        run.id = "%s:%d" % [stencil,slot]
        run.corridor = corridor
        run.direction = direction
        run.shift = (phase+slot)*cycle/count
        run.cycle = cycle
        run.start_times = starts
        run.legs = legs
        _runs.append(run)


func _refresh_heads() -> void:
    if not _stale: return
    _head_rows.clear()
    _spotted.clear()
    for run in _runs:
        var phase := fposmod(_clock+run.shift,run.cycle)
        if phase>=run.start_times[-1]: continue
        var segment := clampi(run.start_times.bsearch(phase,false)-1,0,run.legs.size()-1)
        var leg := run.legs[segment]
        var distance := float(leg.distance)
        var velocity := 0.0
        var station := String(leg.station_id)
        if station.is_empty():
            var elapsed := phase-run.start_times[segment]
            var remaining := float(leg.duration)-elapsed
            var ramp := float(leg.ramp)
            var covered: float
            if elapsed<ramp:
                covered = .5*ACCELERATION*elapsed*elapsed
                velocity = ACCELERATION*elapsed
            elif remaining<ramp:
                covered = float(leg.length)-.5*ACCELERATION*remaining*remaining
                velocity = ACCELERATION*remaining
            else:
                velocity = float(leg.peak)
                covered = velocity*(elapsed-.5*ramp)
            distance += run.direction*covered
        var head := {"run":run,"distance":distance,"speed":velocity,"station_id":station,"pose":_pose(run,distance)}
        _head_rows.append(head)
        _spotted[run.id] = head
    _stale = false


func _sample_center(corridor: Corridor, distance: float) -> Vector3:
    var index := clampi(corridor.metres.bsearch(distance),1,corridor.metres.size()-1)
    var start := corridor.metres[index-1]
    var finish := corridor.metres[index]
    return corridor.points[index-1].lerp(corridor.points[index],(distance-start)/maxf(finish-start,.001))


func _pose(run: Run, distance: float) -> Transform3D:
    var corridor := run.corridor
    var center := _sample_center(corridor,distance)
    var heading := (_sample_center(corridor,distance+1.8)-_sample_center(corridor,distance-1.8)).normalized()*run.direction
    if heading.length_squared()<.98: heading = Vector3.FORWARD
    var right := heading.cross(Vector3.UP).normalized()
    var up := right.cross(heading).normalized()
    var offset := 1.905
    if _spacing_at.is_valid(): offset = maxf(offset,float(_spacing_at.call(center,corridor.family)))
    return Transform3D(Basis(right,up,-heading),center+right*offset)


func _has_rail(head: Dictionary) -> bool:
    var run: Run = head.run
    var front := float(head.distance)+run.direction*.5*CAR_PITCH
    var rear := front-run.direction*CAR_PITCH*CAR_COUNT
    var near := minf(front,rear)
    var far := maxf(front,rear)
    if near < -.1 or far > run.corridor.metres[-1]+.1: return false
    for span in run.corridor.hidden_spans:
        if span.x>far: break
        if span.y>=near: return false
    return true


func _overlaps_visible_consist(head: Dictionary, rows: Array[Dictionary]) -> bool:
    var pose: Transform3D = head.pose
    for other: Dictionary in rows:
        var separation := pose.origin-Vector3(other.position)
        if absf(separation.y)>2.9 or separation.length_squared()>4000.0: continue
        if absf(pose.basis.z.dot(Vector3(other.forward)))<.92: continue
        if absf(separation.dot(pose.basis.x)) < 1.8 and absf(separation.dot(pose.basis.z)) < CAR_PITCH*CAR_COUNT:
            return true
    return false


func _payload(head: Dictionary, include_cars := true) -> Dictionary:
    var run: Run = head.run
    var pose: Transform3D = head.pose
    var cars: Array[Dictionary] = []
    for i in (CAR_COUNT if include_cars else 0):
        var car := pose if i==0 else _pose(run,float(head.distance)-run.direction*CAR_PITCH*i)
        cars.append({"position":car.origin,"forward":-car.basis.z,"basis":car.basis})
    var station := String(head.station_id)
    return {"id":run.id,"route":run.corridor.route,"color":run.corridor.color,
        "path":run.corridor.index,"direction":run.direction,"position":pose.origin,
        "forward":-pose.basis.z,"basis":pose.basis,"speed":float(head.speed),
        "station_id":station,"dwell":not station.is_empty(),
        "lat":CAPE_LAT-pose.origin.z/METRES_LAT,"lon":CAPE_LON+pose.origin.x/METRES_LON,
        "cars":CAR_COUNT,"car_samples":cars}
