extends Node3D
## Sweep schematic GTFS corridors into a single physical rail bed per shared alignment.

const Extrusion := preload("res://scripts/line_1/extrusion.gd")
const GAUGE := 1.435
const HEAD_WIDTH := .06985
const RAIL_OFFSET := (GAUGE + HEAD_WIDTH) * .5
const TRACK_OFFSET := 1.905
const SAMPLE_LENGTH := 5.4
const MERGE_CELL := 12.0
const MESH_CELL := 124.0
const OVERLAP_GRADE := .66
const EXACT_LATERAL := .18
const SAME_FAMILY_LATERAL := 1.42
const LANE_LATERAL := .095
const LANE_GRADE := .055
const LANE_TANGENCY := .997
const HEAD_LATERAL := .063
const HEAD_GRADE := .025
const TIE_SPACING := .6096
const DETAIL_RANGE := 165.0
const RAIL_RANGE := 1920.0
const RAIL_FRAME_REACH := 8.7

const LINING_HEIGHT := 4.43
const LINING_COVER := 5.0
const LINING_RANGE := 270.0
const LINING_SHADER := """
shader_type spatial;
uniform vec3 concrete : source_color = vec3(.23, .216, .196);
varying vec3 world;
void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
    vec2 p = vec2(dot(world.xz, vec2(.58, .8146)) / 5.2, world.y / 1.29);
    vec2 cells = abs(fract(p + .5) - .5);
    float pixels = max(fwidth(p.x), fwidth(p.y));
    float seams = smoothstep(.007, .019 + min(.065,pixels*.32),min(cells.x,cells.y));
    float age = fract(sin(dot(floor(p+.5),vec2(16.33,91.17)))*4142.31);
    float grain = mix(1.0,mix(.67,.89+age*.12,seams),1.0-smoothstep(.15,.55,pixels));
    ALBEDO = concrete * grain;
    ROUGHNESS = .92;
}
"""

class TrackSpan:
    var begin: Vector3
    var end: Vector3
    var right_begin: Vector3
    var right_end: Vector3
    var planar_begin: Vector2
    var planar_end: Vector2
    var heading: Vector2
    var length_xy: float
    var distance: float
    var family: String
    var route: String
    var spacing := Vector2(1.905,1.905)
    var lane_parts: Variant = null
    var lane_sources: Variant = null
    var head_parts: Variant = null
    var order := -1

    func _init(a: Vector3, b: Vector3, ra: Vector3, rb: Vector3, mile: float, trunk: String, service := "") -> void:
        begin = a
        end = b
        right_begin = ra
        right_end = rb
        planar_begin = Vector2(a.x,a.z)
        planar_end = Vector2(b.x,b.z)
        var motion := planar_end-planar_begin
        length_xy = motion.length()
        heading = motion.normalized()
        distance = mile
        family = trunk
        route = service

    func slice(a: float, b: float) -> TrackSpan:
        var part := TrackSpan.new(begin.lerp(end,a),begin.lerp(end,b),
            right_begin.lerp(right_end,a).normalized(),right_begin.lerp(right_end,b).normalized(),
            distance+begin.distance_to(end)*a,family,route)
        part.spacing = Vector2(lerpf(spacing.x,spacing.y,a),lerpf(spacing.x,spacing.y,b))
        return part

    func middle() -> Vector2:
        return (planar_begin+planar_end)*.5

var _merge_grid := {}
var _render_grid := {}
var _streamed := false
var _live_cells: Dictionary[Vector2i, Node3D] = {}
var _wanted_cells: Array[Vector2i] = []
var _stream_home := Vector2i(99999,99999)
const STREAM_CHUNKS := 148
const STREAM_RADIUS := 2420.0
var _palette := {}
var _sleeper: BoxMesh
var _generated: Node3D
var _raw_length := 0.0
var _track_length := 0.0
var _single_track_length := 0.0
var _span_count := 0
var _spacing_at: Callable
var _align_at: Callable
var _lead_at: Callable
var _allows_span: Callable
var _ground_at: Callable
var _clears_station: Callable
var _skip_station_mesh: Callable
var _correct_path: Callable


func replace_station_visuals(replaced: Callable) -> void:
    _skip_station_mesh = replaced


func configure_enclosures(ground_at: Callable, clear_at: Callable = Callable()) -> void:
    _ground_at = ground_at
    _clears_station = clear_at


func build(lines: Array, project: Callable, elevation: Callable = Callable(),
        spacing_at: Callable = Callable(), align_at: Callable = Callable(), lead_at: Callable = Callable(),
        allows_span: Callable = Callable(), stream_chunks := false,
        correct_path: Callable = Callable()) -> void:
    if is_instance_valid(_generated):
        remove_child(_generated)
        _generated.queue_free()
    _generated = Node3D.new()
    _generated.name = "RailCorridors"
    add_child(_generated)
    _merge_grid.clear()
    _render_grid.clear()
    _streamed = stream_chunks
    _live_cells.clear()
    _wanted_cells.clear()
    _stream_home = Vector2i(99999,99999)
    _raw_length = 0
    _track_length = 0
    _span_count = 0
    _spacing_at = spacing_at
    _align_at = align_at
    _lead_at = lead_at
    _allows_span = allows_span
    _correct_path = correct_path
    if project.is_valid():
        for line: Dictionary in lines:
            var route_id := String(line.get("id",""))
            var paths: Array = line.get("paths",[])
            for index in paths.size():
                _add_path(paths[index],route_id,project,elevation_for_path(elevation,line,index),path_variant(line,index))
    set_meta("raw_length_m",_raw_length)
    set_meta("retained_length_m",_track_length)
    set_meta("modeled_track_length_m",2.0*_track_length-_single_track_length)
    set_meta("deduplicated_length_m",_raw_length-_track_length)
    set_meta("retained_segments",_span_count)
    _make_materials()
    if not _streamed:
        for cell: Vector2i in _render_grid:
            _assemble(cell,_render_grid[cell])
        _render_grid.clear()
        _merge_grid.clear()

func add_terminal_crossing(label: String, paths: Array[PackedVector3Array]) -> void:
    if paths.size()<3 or paths[0].is_empty(): return
    # The last two paths are the stock running rails, already rendered.
    var crossing_heads := 2*(paths.size()-2)
    var junction := Node3D.new()
    junction.name=label
    junction.position=paths[0][0]
    _generated.add_child(junction)
    var railheads: Array[PackedVector3Array] = []
    for road in paths:
        var rights := _track_rights(road)
        for side in [-1,1]:
            var head := PackedVector3Array()
            for i in road.size(): head.append(road[i]+rights[i]*side*RAIL_OFFSET-junction.position)
            railheads.append(head)
    var detail := Extrusion.new()
    var afar := Extrusion.new()
    for i in crossing_heads:
        var route := railheads[i]
        var frame := _track_rights(route)
        var start := -1
        for j in route.size():
            var overlaps := false
            for k in range(0 if i>=2 else crossing_heads,railheads.size()):
                if (i >> 1)==(k >> 1) or (k<crossing_heads and k>=i): continue
                if _near_head(route[j],railheads[k],.085):
                    overlaps=true
                    break
            if not overlaps:
                if start<0: start=j
                if j<route.size()-1: continue
            var end := j-int(overlaps)
            if start>=0 and end>start:
                detail.rail(route,frame,0.0,start,end)
                afar.bar("running",route,frame,0.0,HEAD_WIDTH,-.077,0.0,start,end)
            start=-1
    _mesh(junction,"Switch rail profiles",detail,0.0,DETAIL_RANGE)
    _mesh(junction,"Switch railheads",afar,DETAIL_RANGE,RAIL_RANGE)


static func _track_rights(points: PackedVector3Array) -> PackedVector3Array:
    var rights := PackedVector3Array()
    for i in points.size():
        var step := points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]
        rights.append(step.cross(Vector3.UP).normalized())
    return rights


static func _near_head(point: Vector3, rail: PackedVector3Array, limit: float) -> bool:
    var threshold := limit*limit
    for i in range(1,rail.size()):
        if point.distance_squared_to(Geometry3D.get_closest_point_to_segment(point,rail[i-1],rail[i]))<threshold:
            return true
    return false


func stream_view(eye: Vector3, budget := 3) -> void:
    if not _streamed or not is_instance_valid(_generated): return
    var at := Vector2(eye.x,eye.z)
    var home := _cell(at,MESH_CELL)
    if home != _stream_home:
        _stream_home = home
        var cells: Array[Vector2i] = []
        var span := ceili(STREAM_RADIUS/MESH_CELL)
        for x in range(home.x-span,home.x+span+1):
            for z in range(home.y-span,home.y+span+1):
                var cell := Vector2i(x,z)
                if _render_grid.has(cell) and at.distance_squared_to(_tile_center(cell)) < STREAM_RADIUS*STREAM_RADIUS:
                    cells.append(cell)
        cells.sort_custom(func(a: Vector2i,b: Vector2i) -> bool:
            return at.distance_squared_to(_tile_center(a)) < at.distance_squared_to(_tile_center(b))
        )
        cells.resize(mini(cells.size(),STREAM_CHUNKS))
        var keep := {}
        for cell in cells: keep[cell] = true
        for cell in _live_cells.keys():
            if not keep.has(cell):
                var node: Node3D = _live_cells[cell]
                _generated.remove_child(node)
                node.queue_free()
                _live_cells.erase(cell)
        _wanted_cells.clear()
        for cell in cells:
            if not _live_cells.has(cell): _wanted_cells.append(cell)
    for i in mini(_wanted_cells.size(),budget):
        var cell: Vector2i = _wanted_cells.pop_front()
        _assemble(cell,_render_grid[cell])
    set_meta("streamed_chunks",_live_cells.size())

func _tile_center(cell: Vector2i) -> Vector2:
    return (Vector2(cell)+Vector2(.5,.5))*MESH_CELL


func _family(route_id: String) -> String:
    var id := route_id.to_upper().trim_suffix("X")
    match id:
        "1","2","3":
            return "Broadway–7 Av"
        "4","5","6":
            return "Lexington Av"
        "A","C","E":
            return "8 Av"
        "B","D","F","M":
            return "6 Av"
        "N","Q","R","W":
            return "Broadway"
        "J","Z":
            return "Nassau St"
    return id


static func align_point(source: Callable, point: Vector3, family: String, route: String,
        heading := Vector3.ZERO, variant := "") -> Vector3:
    var arguments := source.get_argument_count()
    if arguments>=5: return source.call(point,family,route,heading,variant)
    if arguments>=4: return source.call(point,family,route,heading)
    if arguments>=3: return source.call(point,family,route)
    return source.call(point,family)


static func align_path(points: PackedVector3Array, alignment: Callable, family: String,
        route: String, variant := "") -> PackedVector3Array:
    if not alignment.is_valid(): return points
    var rights := PackedVector3Array()
    if alignment.get_argument_count()>=4:
        var links := PackedByteArray()
        links.resize(points.size()+1)
        links.fill(1)
        rights = rail_frames(points,links,PackedFloat64Array(),14.0)
    var fitted := PackedVector3Array()
    for i in range(1,points.size()):
        var a := points[i-1]
        var b := points[i]
        var cuts := maxi(1,ceili(a.distance_to(b)/8.0))
        for cut in cuts:
            var weight := float(cut)/cuts
            var heading := Vector3.ZERO if rights.is_empty() else Vector3.UP.cross(rights[i-1].lerp(rights[i],weight)).normalized()
            var point := align_point(alignment,a.lerp(b,weight),family,route,heading,variant)
            if fitted.is_empty() or fitted[-1].distance_squared_to(point)>.0025: fitted.append(point)
    var heading := Vector3.ZERO if rights.is_empty() else Vector3.UP.cross(rights[-1])
    var final := align_point(alignment,points[-1],family,route,heading,variant)
    if fitted.is_empty() or fitted[-1].distance_squared_to(final)>.0025: fitted.append(final)
    return fitted


static func width_at(source: Callable, point: Vector3, family: String, route: String, variant := "") -> float:
    if not source.is_valid(): return TRACK_OFFSET
    var arguments := source.get_argument_count()
    if arguments>=4: return maxf(0.0,float(source.call(point,family,route,variant)))
    if arguments>=3: return maxf(TRACK_OFFSET,float(source.call(point,family,route)))
    return maxf(TRACK_OFFSET,float(source.call(point,family)))


func _add_path(path: Array, route_id: String, project: Callable, elevation: Callable, variant := "") -> void:
    var vertices := _sample_path(path,route_id,project,elevation)
    if vertices.size()<2:
        return
    var family := _family(route_id)
    if _lead_at.is_valid():
        var start: Vector3 = _lead_at.call(vertices[0],family,vertices[0]-vertices[1])
        var finish: Vector3 = _lead_at.call(vertices[-1],family,vertices[-1]-vertices[-2])
        if start.distance_to(vertices[0]) > 1.0: vertices.insert(0,start)
        if finish.distance_to(vertices[-1]) > 1.0: vertices.append(finish)
    vertices = align_path(vertices,_align_at,family,route_id,variant)
    if _correct_path.is_valid(): vertices = _correct_path.call(route_id,vertices)
    var has_link := PackedByteArray()
    has_link.resize(vertices.size()+1)
    for i in range(1,vertices.size()):
        has_link[i] = 1 if not _allows_span.is_valid() or _allows_span.call(vertices[i-1],vertices[i],family) else 0
    var rights := rail_frames(vertices,has_link)
    var widths := PackedFloat32Array()
    if _spacing_at.is_valid() and _spacing_at.get_argument_count()>=3:
        widths.resize(vertices.size())
        for i in vertices.size(): widths[i] = width_at(_spacing_at,vertices[i],family,route_id,variant)
    var mileage := 0.
    for i in range(1,vertices.size()):
        var origin := vertices[i-1]
        var target := vertices[i]
        var length := origin.distance_to(target)
        if not has_link[i]:
            mileage += length
            continue
        var cuts := maxi(1,ceili(length/SAMPLE_LENGTH))
        for j in cuts:
            var a := float(j)/cuts
            var b := float(j+1)/cuts
            var span := TrackSpan.new(origin.lerp(target,a),origin.lerp(target,b),
                rights[i-1].lerp(rights[i],a).normalized(),rights[i-1].lerp(rights[i],b).normalized(),
                mileage+length*a,family,route_id)
            if not widths.is_empty():
                span.spacing = Vector2(lerpf(widths[i-1],widths[i],a),lerpf(widths[i-1],widths[i],b))
            _deduplicate(span)
        mileage += length


static func rail_frames(vertices: PackedVector3Array, linked: PackedByteArray,
        chainage: PackedFloat64Array = PackedFloat64Array(), reach := RAIL_FRAME_REACH) -> PackedVector3Array:
    var count := vertices.size()
    var marks := chainage
    if marks.is_empty():
        marks.resize(count)
        for i in range(1,count):
            marks[i] = marks[i-1]+vertices[i-1].distance_to(vertices[i])
    var ends := PackedInt32Array()
    ends.resize(count)
    var end := count-1
    for i in range(count-1,-1,-1):
        if linked[i+1] == 0: end = i
        ends[i] = end
    var first := 0
    var rights := PackedVector3Array()
    for i in count:
        if linked[i] == 0: first = i
        var distance := marks[i]
        var previous := _rail_frame_position(vertices,marks,maxf(marks[first],distance-reach))
        var next := _rail_frame_position(vertices,marks,minf(marks[ends[i]],distance+reach))
        var direction := Vector3(next.x-previous.x,0.0,next.z-previous.z)
        if direction.length_squared()>.00001:
            rights.append(direction.normalized().cross(Vector3.UP))
        else:
            rights.append(rights[-1] if i > 0 else Vector3.RIGHT)
    return rights


static func _rail_frame_position(points: PackedVector3Array, marks: PackedFloat64Array, distance: float) -> Vector3:
    var index := clampi(marks.bsearch(distance),1,marks.size()-1)
    var start := marks[index-1]
    var travel := (distance-start)/maxf(marks[index]-start,.001)
    return points[index-1].lerp(points[index],travel)


static func elevation_for_path(elevation: Callable, line: Dictionary, index: int) -> Callable:
    if not elevation.is_valid() or elevation.get_argument_count() < 4: return elevation
    return elevation.bind(path_variant(line,index))


static func path_variant(line: Dictionary, index: int) -> String:
    var variants: Array = line.get("path_variants",[])
    return String(variants[index].get("id","")) if index<variants.size() else ""


func _sample_path(path: Array, route_id: String, project: Callable, elevation: Callable) -> PackedVector3Array:
    var vertices := PackedVector3Array()
    var previous_latitude := 0.0
    var previous_longitude := 0.0
    var previous_point := Vector3.ZERO
    for coord: Array in path:
        if coord.size()<2:
            continue
        var latitude := float(coord[0])
        var longitude := float(coord[1])
        var point: Vector3 = project.call(latitude,longitude)
        if not point.is_finite():
            continue
        if not vertices.is_empty():
            var run := Vector2(point.x-previous_point.x,point.z-previous_point.z).length()
            if run <= .05:
                continue
            if elevation.is_valid():
                var cuts := maxi(1,ceili(run/SAMPLE_LENGTH))
                for j in range(1,cuts):
                    var blend := float(j)/cuts
                    var intermediate := previous_point.lerp(point,blend)
                    vertices.append(_apply_elevation(intermediate,
                        lerpf(previous_latitude,latitude,blend),lerpf(previous_longitude,longitude,blend),
                        route_id,elevation))
        vertices.append(_apply_elevation(point,latitude,longitude,route_id,elevation))
        previous_latitude = latitude
        previous_longitude = longitude
        previous_point = point
    return vertices


func _apply_elevation(point: Vector3, latitude: float, longitude: float, route_id: String, elevation: Callable) -> Vector3:
    if elevation.is_valid():
        var level := float(elevation.call(latitude,longitude,route_id))
        if is_finite(level):
            point.y = level
    return point


func _cell(point: Vector2, width: float) -> Vector2i:
    return Vector2i(floori(point.x/width),floori(point.y/width))


func _overlap(fresh: TrackSpan, existing: TrackSpan, lane := false) -> Vector2:
    var tolerance := LANE_LATERAL if lane else \
        SAME_FAMILY_LATERAL if fresh.family == existing.family else EXACT_LATERAL
    var grade := LANE_GRADE if lane else OVERLAP_GRADE
    if absf(fresh.heading.dot(existing.heading)) < (LANE_TANGENCY if lane else .984):
        return Vector2.ZERO
    if lane: return _coincident_interval(fresh,existing,tolerance,grade)
    var interval := _center_axis_interval(fresh,existing,tolerance,grade)
    if interval==Vector2.ZERO: return interval
    # Equal axes may carry separate inner and outer pairs. Do not merge them.
    var along := (fresh.planar_begin-existing.planar_begin).dot(existing.heading)
    var advance := fresh.heading.dot(existing.heading)
    var old_rate := (existing.spacing.y-existing.spacing.x)/existing.length_xy
    var new_rate := (fresh.spacing.y-fresh.spacing.x)/fresh.length_xy
    var offset := fresh.spacing.x-existing.spacing.x-along*old_rate
    interval = _clip_interval(interval,offset,new_rate-advance*old_rate,-LANE_LATERAL,LANE_LATERAL)
    return interval if interval.y-interval.x>=.019 else Vector2.ZERO


func _center_axis_interval(fresh: TrackSpan, existing: TrackSpan, tolerance: float, grade: float) -> Vector2:
    var t0 := (existing.planar_begin-fresh.planar_begin).dot(fresh.heading)
    var t1 := (existing.planar_end-fresh.planar_begin).dot(fresh.heading)
    var lo := maxf(0,minf(t0,t1))
    var hi := minf(fresh.length_xy,maxf(t0,t1))
    if hi-lo<.019:
        return Vector2.ZERO
    for at: float in [lo,hi]:
        var a := fresh.planar_begin+fresh.heading*at
        var u := clampf((a-existing.planar_begin).dot(existing.heading)/existing.length_xy,0,1)
        var b := existing.planar_begin.lerp(existing.planar_end,u)
        var delta := a-b
        if absf(delta.cross(fresh.heading))>tolerance:
            return Vector2.ZERO
        var ours := lerpf(fresh.begin.y,fresh.end.y,at/fresh.length_xy)
        var theirs := lerpf(existing.begin.y,existing.end.y,u)
        if absf(ours-theirs)>grade:
            return Vector2.ZERO
    return Vector2(lo,hi)


func _coincident_interval(fresh: TrackSpan, existing: TrackSpan, tolerance: float, grade: float) -> Vector2:
    var relative := fresh.planar_begin-existing.planar_begin
    var advance := fresh.heading.dot(existing.heading)
    var along := relative.dot(existing.heading)
    var interval := _clip_interval(Vector2(0.0,fresh.length_xy),along,advance,0.0,existing.length_xy)
    if interval.y-interval.x < .019: return Vector2.ZERO
    interval = _clip_interval(interval,relative.cross(existing.heading),fresh.heading.cross(existing.heading),
        -tolerance,tolerance)
    if interval.y-interval.x < .019: return Vector2.ZERO
    var old_grade := (existing.end.y-existing.begin.y)/existing.length_xy
    var new_grade := (fresh.end.y-fresh.begin.y)/fresh.length_xy
    interval = _clip_interval(interval,fresh.begin.y-existing.begin.y-along*old_grade,
        new_grade-advance*old_grade,-grade,grade)
    return interval if interval.y-interval.x >= .019 else Vector2.ZERO


func _clip_interval(interval: Vector2, value: float, rate: float, low: float, high: float) -> Vector2:
    if absf(rate)<.000001:
        return interval if value>=low and value<=high else Vector2.ZERO
    var a := (low-value)/rate
    var b := (high-value)/rate
    return Vector2(maxf(interval.x,minf(a,b)),minf(interval.y,maxf(a,b)))


func _deduplicate(span: TrackSpan) -> void:
    if span.length_xy<.023:
        return
    _raw_length += span.begin.distance_to(span.end)
    var indices: Array[Vector2] = []
    var cell := _cell(span.middle(),MERGE_CELL)
    for x in range(-1,2):
        for y in range(-1,2):
            for other: TrackSpan in _merge_grid.get(cell+Vector2i(x,y),[]):
                var found := _overlap(span,other)
                if found.y>found.x:
                    indices.append(found)
    if indices.is_empty():
        _retain(span)
        return
    indices.sort_custom(func (a: Vector2,b: Vector2) -> bool: return a.x<b.x)
    var cursor := 0.
    for overlap in indices:
        if overlap.x>cursor+.047:
            _retain(span.slice(cursor/span.length_xy,overlap.x/span.length_xy))
        cursor = maxf(cursor,overlap.y)
        if cursor >= span.length_xy-.047:
            return
    if span.length_xy>cursor+.047:
        _retain(span.slice(cursor/span.length_xy,1.0))


func _retain(span: TrackSpan) -> void:
    var cell := _cell(span.middle(),MERGE_CELL)
    if not _merge_grid.has(cell):
        _merge_grid[cell] = []
    _merge_grid[cell].append(span)
    var render_cell := _cell(span.middle(),MESH_CELL)
    if not _render_grid.has(render_cell):
        _render_grid[render_cell] = []
    _render_grid[render_cell].append(span)
    var retained := span.begin.distance_to(span.end)
    _track_length += retained
    if span.spacing.length_squared()<.000001: _single_track_length += retained
    span.order = _span_count
    _span_count += 1


func measure_running_lanes() -> Vector2:
    var incoming := 0.0
    var retained := 0.0
    for cell: Vector2i in _render_grid:
        for span: TrackSpan in _render_grid[cell]:
            _prepare_running_lanes(span)
            for i in span.lane_sources.size():
                var lane: TrackSpan = span.lane_sources[i]
                var length := lane.begin.distance_to(lane.end)
                incoming += length
                for part in span.lane_parts[i]:
                    retained += length*(part.y-part.x)
    return Vector2(retained,incoming-retained)


func _lane_sources(span: TrackSpan) -> Array[TrackSpan]:
    if span.lane_sources != null: return span.lane_sources
    var sources: Array[TrackSpan] = []
    if _spacing_at.is_valid() and _spacing_at.get_argument_count()<3:
        span.spacing = Vector2(width_at(_spacing_at,span.begin,span.family,span.route),
            width_at(_spacing_at,span.end,span.family,span.route))
    var hands := [0] if span.spacing.length_squared()<.000001 else [-1,1]
    for hand: int in hands:
        sources.append(TrackSpan.new(span.begin+span.right_begin*span.spacing.x*hand,
            span.end+span.right_end*span.spacing.y*hand,
            span.right_begin,span.right_end,span.distance,span.family))
    span.lane_sources = sources
    return sources


func _prepare_running_lanes(span: TrackSpan) -> void:
    if span.lane_parts != null: return
    var source := _lane_sources(span)
    var occupied: Array[Array] = [[],[]]
    if source.size()==2 and minf(span.spacing.x,span.spacing.y)<LANE_LATERAL:
        var common := _overlap(source[1],source[0],true)
        if common.y>common.x: occupied[1].append(common)
    var bin := _cell(span.middle(),MERGE_CELL)
    for x in range(-1,2):
        for y in range(-1,2):
            for other: TrackSpan in _merge_grid.get(bin+Vector2i(x,y),[]):
                if other.order >= span.order: continue
                if absf(span.heading.dot(other.heading)) < LANE_TANGENCY: continue
                if minf(span.begin.y,span.end.y) > maxf(other.begin.y,other.end.y)+LANE_GRADE \
                        or minf(other.begin.y,other.end.y) > maxf(span.begin.y,span.end.y)+LANE_GRADE:
                    continue
                for candidate in _lane_sources(other):
                    for i in source.size():
                        var hit := _overlap(source[i],candidate,true)
                        if hit.y > hit.x: occupied[i].append(hit)
    var lanes: Array[PackedVector2Array] = []
    for i in source.size():
        lanes.append(_remaining_parts(occupied[i],source[i].length_xy))
    span.lane_parts = lanes


func _remaining_parts(occupied: Array, size: float) -> PackedVector2Array:
    var parts := PackedVector2Array()
    if size <= .009: return parts
    occupied.sort_custom(func(a: Vector2,b: Vector2) -> bool: return a.x<b.x)
    var cursor := 0.0
    for hit: Vector2 in occupied:
        if hit.x > cursor+.009:
            parts.append(Vector2(cursor,hit.x)/size)
        cursor = maxf(cursor,hit.y)
        if cursor >= size-.009: break
    if cursor < size-.009: parts.append(Vector2(cursor/size,1.0))
    return parts


func _shift_lane(lane: TrackSpan, offset: float) -> TrackSpan:
    return TrackSpan.new(lane.begin+lane.right_begin*offset,lane.end+lane.right_end*offset,
        lane.right_begin,lane.right_end,lane.distance,lane.family)


func _prepare_rail_heads(span: TrackSpan) -> void:
    if span.head_parts != null: return
    var active: Array[TrackSpan] = []
    var masks: Array[Array] = [[],[],[],[]]
    var own: Array[TrackSpan] = _lane_sources(span)
    for lane_index in own.size():
        var lane := own[lane_index]
        for side: int in [-1,1]:
            active.append(_shift_lane(lane,side*RAIL_OFFSET) if not span.lane_parts[lane_index].is_empty() else null)
    var bin := _cell(span.middle(),MERGE_CELL)
    for x in range(-1,2):
        for y in range(-1,2):
            for other: TrackSpan in _merge_grid.get(bin+Vector2i(x,y),[]):
                if other.order >= span.order or absf(span.heading.dot(other.heading)) < LANE_TANGENCY: continue
                if minf(span.begin.y,span.end.y) > maxf(other.begin.y,other.end.y)+HEAD_GRADE \
                        or minf(other.begin.y,other.end.y) > maxf(span.begin.y,span.end.y)+HEAD_GRADE:
                    continue
                for lane in _lane_sources(other):
                    for i in active.size():
                        var head := active[i]
                        if head == null or head.length_xy < .009: continue
                        if absf(head.heading.dot(lane.heading)) < LANE_TANGENCY: continue
                        var near := (head.middle()-lane.planar_begin).cross(lane.heading)
                        if absf(absf(near)-RAIL_OFFSET)>HEAD_LATERAL+.32: continue
                        for side: int in [-1,1]:
                            var old := _shift_lane(lane,side*RAIL_OFFSET)
                            var match_at := _coincident_interval(head,old,HEAD_LATERAL,HEAD_GRADE)
                            if match_at.y>match_at.x: masks[i].append(match_at)
    var parts: Array[PackedVector2Array] = []
    for i in active.size():
        var head := active[i]
        var pieces := PackedVector2Array()
        if head != null:
            for free: Vector2 in _remaining_parts(masks[i],head.length_xy):
                for lane_part: Vector2 in span.lane_parts[i >> 1]:
                    var start := maxf(free.x,lane_part.x)
                    var end := minf(free.y,lane_part.y)
                    if end>start+.00001: pieces.append(Vector2(start,end))
        parts.append(pieces)
    span.head_parts = parts


func _inside_lane_part(parts: PackedVector2Array, at: float) -> bool:
    for piece in parts:
        if at >= piece.x-.00001 and at < piece.y+.00001: return true
    return false



func _mat(albedo: String, dullness: float, metal := 0.) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(albedo)
    mat.roughness = dullness
    mat.metallic = metal
    return mat


func _make_materials() -> void:
    if not _palette.is_empty():
        return
    _palette = {
        "running": _mat("a4aeaf",.43,.72),
        "oxide": _mat("574942",.78,.3),
        "ballast": _mat("57544d",.94),
    }
    var lining := Shader.new()
    lining.code = LINING_SHADER
    var mortar := ShaderMaterial.new()
    mortar.shader = lining
    _palette["tunnel"] = mortar
    _sleeper = BoxMesh.new()
    _sleeper.size = Vector3(2.58,.118,.234)
    _sleeper.material = _mat("51433a",.91)


func _assemble(cell: Vector2i, spans: Array) -> void:
    var chunk := Node3D.new()
    chunk.name = "Tracks_%d_%d" % [cell.x,cell.y]
    chunk.position = Vector3((cell.x+.5)*MESH_CELL,0,(cell.y+.5)*MESH_CELL)
    _generated.add_child(chunk)
    if _streamed: _live_cells[cell] = chunk
    var near_rail := Extrusion.new()
    var far_rail := Extrusion.new()
    var bed := Extrusion.new()
    var lining := Extrusion.new()
    var ties: Array[Transform3D] = []
    for span: TrackSpan in spans:
        if _skip_station_mesh.is_valid() and _skip_station_mesh.call(span.begin,span.end,span.family):
            continue
        _prepare_running_lanes(span)
        _prepare_rail_heads(span)
        var axis := PackedVector3Array([span.begin-chunk.position,span.end-chunk.position])
        var rights := PackedVector3Array([span.right_begin,span.right_end])
        var off_a := span.spacing.x
        var off_b := span.spacing.y
        var expanded := absf(off_a - TRACK_OFFSET) > .001 or absf(off_b - TRACK_OFFSET) > .001
        var single: bool = span.lane_sources.size()==1
        var both_lanes := not single and _whole_lane(span.lane_parts[0]) and _whole_lane(span.lane_parts[1])
        var covered := _streamed and _has_cover(span)
        for lane_index: int in span.lane_sources.size():
            var hand: int = 0 if single else lane_index*2-1
            var a := axis[0]+rights[0]*off_a*hand
            var b := axis[1]+rights[1]*off_b*hand
            for side: int in [-1,1]:
                var head := side*RAIL_OFFSET
                for part: Vector2 in span.head_parts[lane_index*2+int(side == 1)]:
                    var road := PackedVector3Array([a.lerp(b,part.x),a.lerp(b,part.y)])
                    var gauge := PackedVector3Array([rights[0].lerp(rights[1],part.x).normalized(),
                        rights[0].lerp(rights[1],part.y).normalized()])
                    near_rail.rail(road,gauge,head,0,1)
                    far_rail.bar("running",road,gauge,head,HEAD_WIDTH,-.077,0,0,1)
            for part: Vector2 in span.lane_parts[lane_index]:
                if not (expanded or not both_lanes): continue
                var road := PackedVector3Array([a.lerp(b,part.x),a.lerp(b,part.y)])
                var gauge := PackedVector3Array([rights[0].lerp(rights[1],part.x).normalized(),
                    rights[0].lerp(rights[1],part.y).normalized()])
                if expanded or not both_lanes:
                    bed.sweep("ballast",road,gauge,PackedVector2Array([
                        Vector2(-1.39,-.52),Vector2(1.39,-.52),Vector2(1.31,-.245),Vector2(-1.31,-.245),
                    ]),0,1)
                if covered and not both_lanes:
                    _line_tunnel(lining,road,gauge,1.80,1.80)
        if both_lanes and not expanded:
            bed.sweep("ballast",axis,rights,PackedVector2Array([
                Vector2(-3.595,-.52),Vector2(3.595,-.52),Vector2(3.205,-.245),Vector2(-3.205,-.245),
            ]),0,1)
        if covered and both_lanes:
            _line_tunnel(lining,axis,rights,off_a+1.70,off_b+1.70)
        var length := axis[0].distance_to(axis[1])
        var at := ceilf((span.distance-.17)/TIE_SPACING)*TIE_SPACING+.17 - span.distance
        while at < length-.016:
            var t := clampf(at/length,0,1)
            var right := rights[0].lerp(rights[1],t).normalized()
            var basis := Basis(right,Vector3.UP,right.cross(Vector3.UP))
            var at_tie := axis[0].lerp(axis[1],t)-Vector3.UP*.201
            for lane_index: int in span.lane_sources.size():
                var hand: int = 0 if single else lane_index*2-1
                if _inside_lane_part(span.lane_parts[lane_index],t):
                    ties.append(Transform3D(basis,at_tie+right*hand*lerpf(off_a,off_b,t)))
            at += TIE_SPACING
    _mesh(chunk,"Rail profile",near_rail,0,DETAIL_RANGE)
    _mesh(chunk,"Railheads",far_rail,DETAIL_RANGE,2580.0 if _streamed else RAIL_RANGE)
    _mesh(chunk,"Track bed",bed,0,2580.0 if _streamed else 1920.0)
    if not lining.batches.is_empty():
        _mesh(chunk,"Tunnel lining",lining,0,LINING_RANGE)
    _tie_batch(chunk,ties)


func _has_cover(span: TrackSpan) -> bool:
    if not _ground_at.is_valid():
        return false
    for point in [span.begin,span.begin.lerp(span.end,.5),span.end]:
        var at: Vector3 = point
        var ground := float(_ground_at.call(Vector2(at.x,at.z)))
        if not is_finite(ground) or ground - at.y < LINING_COVER:
            return false
        if _clears_station.is_valid() and not _clears_station.call(at):
            return false
    return true


func _whole_lane(parts: PackedVector2Array) -> bool:
    return parts.size()==1 and is_equal_approx(parts[0].x,0.0) and is_equal_approx(parts[0].y,1.0)


func _line_tunnel(lining: Extrusion, axis: PackedVector3Array, rights: PackedVector3Array,
        half_width_a: float, half_width_b: float) -> void:
    var section := PackedVector2Array([
        Vector2(1.0,-.55), Vector2(-1.0,-.55), Vector2(-1.0,3.98),
        Vector2(-.86,LINING_HEIGHT), Vector2(.86,LINING_HEIGHT), Vector2(1.0,3.98),
    ])
    # Scale each cross section at its shared vertex so successive spans meet as the track fans out.
    var sides := PackedVector3Array([rights[0]*half_width_a,rights[1]*half_width_b])
    lining.sweep("tunnel",axis,sides,section,0,1)


func _mesh(chunk: Node3D, label: String, surfaces: Extrusion, near: float, far: float) -> void:
    if surfaces.batches.is_empty(): return
    var mesh := ArrayMesh.new()
    for key: String in surfaces.batches:
        surfaces.batches[key].commit(mesh,_palette[key])
    var instance := MeshInstance3D.new()
    instance.name = label
    instance.mesh = mesh
    instance.visibility_range_begin = near
    instance.visibility_range_end = far
    instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    chunk.add_child(instance)


func _tie_batch(chunk: Node3D, ties: Array[Transform3D]) -> void:
    if ties.is_empty():
        return
    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = _sleeper
    batch.instance_count = ties.size()
    for i in ties.size():
        batch.set_instance_transform(i,ties[i])
    var instance := MultiMeshInstance3D.new()
    instance.name = "Sleepers"
    instance.multimesh = batch
    instance.visibility_range_end = DETAIL_RANGE
    instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    chunk.add_child(instance)
