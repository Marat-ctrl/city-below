extends Node3D

const Cuts := preload("res://scripts/manhattan/street_cutouts.gd")

const STREET_SOURCE := "res://data/manhattan_street_centerlines.json"
const CELL_M := 700.0
const VIEW_M := 2100.0
const SAMPLE_M := 10.0
const SURFACE_BIAS_M := .045
const WALK_CELLS := 43
const LONG_SEGMENT_M := 170.0
const PALETTE := [Color("#45484a"), Color("#3d4245"), Color("#736c61")]
const DEFAULT_WIDTHS_M := [9.5, 11.0, 2.8]
const PAVEMENT_SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform bool walking = false;
varying vec3 street_world;

void vertex() {
    // At overview scale a sub-metre gap is below the depth buffer's resolution.
    street_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    float sight_distance = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
    float overhead = walking ? 0.0 : .145;
    VERTEX.y += overhead + 1.5 * smoothstep(110.0, 700.0, sight_distance);
}

void fragment() {
    ALBEDO = COLOR.rgb;
    ROUGHNESS = 0.95;
}
"""

class Strip:
    var start := Vector3.ZERO
    var end := Vector3.ZERO
    var half_width := 0.0
    var tint := Color.WHITE
    var style := 0

var _ground: Callable
var _strips: Dictionary[Vector2i, Array] = {}
var _built: Dictionary[Vector2i,bool] = {}
var _live: Dictionary[Vector2i,MeshInstance3D] = {}
var _wanted: Array[Vector2i] = []
var _walking := false
var _walking_home := Vector2i.MAX
var _holes: Array[Vector4] = []
var _material: ShaderMaterial

func _ready() -> void:
    set_process(false)

func setup(project: Callable, ground_fn: Callable, path := STREET_SOURCE) -> void:
    for old in get_children():
        remove_child(old)
        old.queue_free()
    _strips.clear()
    _built.clear()
    _live.clear()
    _wanted.clear()
    _walking_home = Vector2i.MAX
    _ground = ground_fn
    set_process(false)
    if not FileAccess.file_exists(path):
        push_warning("Manhattan street overlay skipped: missing " + path)
        return
    var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not decoded is Dictionary or int(decoded.get("format", 0)) != 1:
        push_warning("Manhattan street overlay skipped: unrecognized centerline format")
        return
    var shader := Shader.new()
    shader.code = Cuts.shader_source(PAVEMENT_SHADER,"street_world")
    _material = ShaderMaterial.new()
    _material.shader = shader
    _material.set_shader_parameter("walking",_walking)
    Cuts.apply(_material,_holes)
    for row: Array in decoded.get("streets", []):
        var style := int(row[0]) - 1
        var width_m := float(row[1]) * 0.1
        if width_m == 0.0:
            width_m = DEFAULT_WIDTHS_M[style]
        var coordinates: Array = row[2]
        var previous: Vector3 = project.call(float(coordinates[0]) * 0.00001, float(coordinates[1]) * 0.00001)
        for i in range(2, coordinates.size(), 2):
            var next: Vector3 = project.call(float(coordinates[i]) * 0.00001, float(coordinates[i + 1]) * 0.00001)
            _index_strip(previous,next,width_m*.5,style)
            previous = next
    set_process(not _strips.is_empty())

func _index_strip(start: Vector3,end: Vector3,half_width: float,style: int) -> void:
    var length := start.distance_to(end)
    if length < .2:
        return
    var pieces := maxi(1,ceili(length/LONG_SEGMENT_M))
    for i in pieces:
        _store_strip(start.lerp(end,i/float(pieces)),start.lerp(end,(i+1)/float(pieces)),half_width,style)


func _store_strip(start: Vector3,end: Vector3,half_width: float,style: int) -> void:
    var strip := Strip.new()
    strip.start = start
    strip.end = end
    strip.half_width = half_width
    strip.tint = PALETTE[style]
    strip.style = style
    var key := _cell((start + end) * 0.5)
    if not _strips.has(key):
        _strips[key] = []
    _strips[key].append(strip)


func road_clearance(world: Vector3, highway_only := false) -> float:
    if not world.is_finite():
        return -INF
    var local := to_local(world)
    var point := Vector2(local.x,local.z)
    var cell := _cell(local)
    var margin := INF
    for x in range(-1,2):
        for z in range(-1,2):
            for road: Strip in _strips.get(cell+Vector2i(x,z),[]):
                if road.style == 2 or (highway_only and road.style != 1):
                    continue
                var a := Vector2(road.start.x,road.start.z)
                var b := Vector2(road.end.x,road.end.z)
                var closest := Geometry2D.get_closest_point_to_segment(point,a,b)
                margin = minf(margin,point.distance_to(closest)-road.half_width)
    return margin


func set_walking_streamed(enabled: bool) -> void:
    if _walking == enabled:
        return
    _walking = enabled
    _walking_home = Vector2i.MAX
    _wanted.clear()
    if _material != null:
        _material.set_shader_parameter("walking",_walking)


func set_street_holes(cuts: Array[Vector4]) -> void:
    _holes = cuts
    Cuts.apply(_material,_holes)

func _cell(at: Vector3) -> Vector2i:
    return Vector2i(floori(at.x / CELL_M), floori(at.z / CELL_M))

func _cell_origin(cell: Vector2i) -> Vector3:
    return Vector3(float(cell.x) * CELL_M, 0.0, float(cell.y) * CELL_M)

func _process(_delta: float) -> void:
    if not is_visible_in_tree():
        return
    var camera := get_viewport().get_camera_3d()
    if camera != null:
        build_near(to_local(camera.global_position))

func build_near(at: Vector3, budget := 1) -> void:
    if not at.is_finite() or budget <= 0:
        return
    var home := _cell(at)
    if _walking:
        if home != _walking_home:
            _choose_walking_cells(home,at)
        for i in mini(_wanted.size(),budget):
            _build_cell(_wanted.pop_front())
        return
    var radius := ceili(VIEW_M / CELL_M)
    var pending: Array[Vector2i] = []
    for x in range(home.x - radius, home.x + radius + 1):
        for z in range(home.y - radius, home.y + radius + 1):
            var key := Vector2i(x, z)
            if _strips.has(key) and not _built.has(key):
                pending.append(key)
    var focus := Vector2(at.x, at.z) / CELL_M
    pending.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
        var half := Vector2(0.5, 0.5)
        return (Vector2(a) + half).distance_squared_to(focus) < (Vector2(b) + half).distance_squared_to(focus))
    for i in mini(budget, pending.size()):
        _build_cell(pending[i])


func _choose_walking_cells(home: Vector2i,at: Vector3) -> void:
    _walking_home = home
    var radius := ceili(VIEW_M/CELL_M)
    var selected: Array[Vector2i] = []
    for x in range(home.x-radius,home.x+radius+1):
        for y in range(home.y-radius,home.y+radius+1):
            var cell := Vector2i(x,y)
            if _strips.has(cell):
                selected.append(cell)
    var focus := Vector2(at.x,at.z)/CELL_M
    var offset := Vector2(.5,.5)
    selected.sort_custom(func(a: Vector2i,b: Vector2i) -> bool:
        return (Vector2(a)+offset).distance_squared_to(focus)<(Vector2(b)+offset).distance_squared_to(focus))
    if selected.size()>WALK_CELLS:
        selected.resize(WALK_CELLS)
    var keep := {}
    for key in selected:
        keep[key] = true
    for key: Vector2i in _built.keys():
        if keep.has(key):
            continue
        if _live.has(key):
            var old := _live[key]
            remove_child(old)
            old.queue_free()
            _live.erase(key)
        _built.erase(key)
    _wanted.clear()
    for key in selected:
        if not _built.has(key):
            _wanted.append(key)

func _build_cell(cell: Vector2i) -> void:
    _built[cell] = true
    var vertices := PackedVector3Array()
    var colors := PackedColorArray()
    var origin := _cell_origin(cell)
    for road: Strip in _strips[cell]:
        _tessellate(road, origin, vertices, colors)
    if vertices.is_empty():
        return
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_COLOR] = colors
    # Ground grades are modest; up normals make contiguous strips shade consistently.
    var normals := PackedVector3Array()
    normals.resize(vertices.size())
    normals.fill(Vector3.UP)
    arrays[Mesh.ARRAY_NORMAL] = normals
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    mesh.surface_set_material(0, _material)
    var node := MeshInstance3D.new()
    node.name = "StreetCell_%d_%d" % [cell.x, cell.y]
    node.mesh = mesh
    node.position = origin
    node.visibility_range_end = VIEW_M
    node.visibility_range_end_margin = 100.0
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(node)
    _live[cell] = node

func _tessellate(road: Strip, origin: Vector3, vertices: PackedVector3Array, colors: PackedColorArray) -> void:
    var vector := (road.end - road.start)
    var steps := maxi(1, ceili(vector.length() / SAMPLE_M))
    var side := Vector3(vector.z, 0.0, -vector.x).normalized() * road.half_width
    var previous_l := _road_edge(road.start,side)
    var previous_r := _road_edge(road.start,-side)
    for i in range(1, steps + 1):
        var at := road.start.lerp(road.end, float(i) / float(steps))
        var left := _road_edge(at,side)
        var right := _road_edge(at,-side)
        if previous_l.is_finite() and previous_r.is_finite() and left.is_finite() and right.is_finite():
            vertices.append(previous_l - origin)
            vertices.append(right - origin)
            vertices.append(left - origin)
            vertices.append(previous_l - origin)
            vertices.append(previous_r - origin)
            vertices.append(right - origin)
            for vertex_index in 6:
                colors.append(road.tint)
        previous_l = left
        previous_r = right


func _road_edge(center: Vector3,side: Vector3) -> Vector3:
    var edge := _sample(center+side)
    if edge.is_finite():
        return edge
    var inner := _sample(center)
    if not inner.is_finite():
        return inner
    for ratio: float in [.75,.50,.25]:
        edge = _sample(center+side*ratio)
        if edge.is_finite():
            return edge
    return inner

func _sample(at: Vector3) -> Vector3:
    var height: float = _ground.call(at.x, at.z)
    return Vector3(at.x, height + SURFACE_BIAS_M, at.z)
