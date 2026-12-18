extends Node3D

const STREET_SOURCE := "res://data/manhattan_street_centerlines.json"
const CELL_M := 700.0
const VIEW_M := 2100.0
const SAMPLE_M := 10.0
const SURFACE_BIAS_M := 0.19
const PALETTE := [Color("#45484a"), Color("#3d4245"), Color("#736c61")]
const DEFAULT_WIDTHS_M := [9.5, 11.0, 2.8]
const PAVEMENT_SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;

void vertex() {
    // At overview scale a sub-metre gap is below the depth buffer's resolution.
    float sight_distance = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
    VERTEX.y += 1.50 * smoothstep(90.0, 700.0, sight_distance);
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

var _ground: Callable
var _strips: Dictionary[Vector2i, Array] = {}
var _built: Dictionary[Vector2i, bool] = {}
var _material: ShaderMaterial

func _ready() -> void:
    set_process(false)

func setup(project: Callable, ground_fn: Callable, path := STREET_SOURCE) -> void:
    for old in get_children():
        remove_child(old)
        old.queue_free()
    _strips.clear()
    _built.clear()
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
    shader.code = PAVEMENT_SHADER
    _material = ShaderMaterial.new()
    _material.shader = shader
    for row: Array in decoded.get("streets", []):
        var style := int(row[0]) - 1
        var width_m := float(row[1]) * 0.1
        if width_m == 0.0:
            width_m = DEFAULT_WIDTHS_M[style]
        var coordinates: Array = row[2]
        var previous: Vector3 = project.call(float(coordinates[0]) * 0.00001, float(coordinates[1]) * 0.00001)
        for i in range(2, coordinates.size(), 2):
            var next: Vector3 = project.call(float(coordinates[i]) * 0.00001, float(coordinates[i + 1]) * 0.00001)
            _index_strip(previous, next, width_m * 0.5, PALETTE[style])
            previous = next
    set_process(not _strips.is_empty())

func _index_strip(start: Vector3, end: Vector3, half_width: float, tint: Color) -> void:
    if start.distance_squared_to(end) < 0.04:
        return
    var strip := Strip.new()
    strip.start = start
    strip.end = end
    strip.half_width = half_width
    strip.tint = tint
    var key := _cell((start + end) * 0.5)
    if not _strips.has(key):
        _strips[key] = []
    _strips[key].append(strip)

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
    var home := _cell(at)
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

func _tessellate(road: Strip, origin: Vector3, vertices: PackedVector3Array, colors: PackedColorArray) -> void:
    var vector := (road.end - road.start)
    var steps := maxi(1, ceili(vector.length() / SAMPLE_M))
    var side := Vector3(vector.z, 0.0, -vector.x).normalized() * road.half_width
    var previous_l := _sample(road.start + side)
    var previous_r := _sample(road.start - side)
    for i in range(1, steps + 1):
        var at := road.start.lerp(road.end, float(i) / float(steps))
        var left := _sample(at + side)
        var right := _sample(at - side)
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

func _sample(at: Vector3) -> Vector3:
    var height: float = _ground.call(at.x, at.z)
    return Vector3(at.x, height + SURFACE_BIAS_M, at.z)
