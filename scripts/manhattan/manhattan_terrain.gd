extends Node3D
## NYC 2017 bare earth, metres NAVD88. Horizontal coordinates match ManhattanPreview.project().
## This is visual ground only. It never adds collision to a subway station.

const TERRAIN_PATH := "res://data/manhattan_terrain.bin"
const TERRAIN_SHADER := """
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform bool staged_exit = false;
uniform vec3 exit_sill;
uniform vec2 exit_heading = vec2(0, -1);
uniform bool station_cut = false;
uniform vec3 station_rail;
uniform vec2 station_heading = vec2(0, -1);
uniform vec2 station_extent = vec2(5, 88);
varying vec3 terrain_world;

vec2 rail_tile(vec2 p) {
    vec2 local = p - station_rail.xz;
    return abs(vec2(dot(local, vec2(station_heading.y, -station_heading.x)),
        dot(local, station_heading)));
}

float grain(vec2 p) {
    return fract(sin(dot(mod(p, 631.0), vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
    terrain_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    if (staged_exit) {
        float fade = smoothstep(5.0, 27.0, length(terrain_world.xz - exit_sill.xz));
        float flattened = mix(exit_sill.y - 0.075, terrain_world.y, fade);
        VERTEX.y += flattened - terrain_world.y;
        terrain_world.y = flattened;
    } else if (station_cut) {
        vec2 tile = rail_tile(terrain_world.xz);
        vec2 margin = smoothstep(station_extent, station_extent + vec2(19.0, 15.0), tile);
        float lowered = mix(min(station_rail.y - 0.53, terrain_world.y),
            terrain_world.y, max(margin.x, margin.y));
        VERTEX.y += lowered - terrain_world.y;
        terrain_world.y = lowered;
    }
}

void fragment() {
    vec2 p = terrain_world.xz;
    if (staged_exit) {
        vec2 mouth = p - exit_sill.xz;
        float across = dot(mouth, vec2(exit_heading.y, -exit_heading.x));
        float along = dot(mouth, exit_heading);
        if (along < 0.22 && along > -12.0 && abs(across) < 1.65) {
            discard;
        }
    }

    // The sample grid is coarser than the track envelope.
    if (station_cut && all(lessThan(rail_tile(p), station_extent))
            && terrain_world.y > station_rail.y - 0.5) {
        discard;
    }
    float height_tint = smoothstep(3.0, 70.0, terrain_world.y);
    vec3 pavement = mix(vec3(0.315, 0.311, 0.296), vec3(0.380, 0.366, 0.334), height_tint);
    float variation = sin(p.x * 0.0091) * sin(p.y * 0.0076);
    float close_detail = 1.0 - smoothstep(12.0, 90.0, length(VERTEX));
    vec2 block = vec2(p.x / 0.76, p.y / 1.18);
    block.x += mod(floor(block.y), 2.0) * 0.5;
    vec2 joint = abs(fract(block + 0.5) - 0.5);
    float pixel = max(fwidth(block.x), fwidth(block.y));
    float seam = (1.0 - smoothstep(0.010, 0.028 + min(0.09, pixel * 0.7), min(joint.x, joint.y)));
    float slab = (grain(floor(block)) - 0.5) * 0.032;
    float grit = (grain(floor(p * 18.0)) - 0.5) * 0.043 * (1.0 - smoothstep(0.001, 0.055, pixel));
    ALBEDO = 0.65 * (pavement + vec3(variation * 0.020 + close_detail * (slab + grit - 0.037 * seam)));
    ROUGHNESS = 0.93;
}
"""

@export_file("*.bin") var terrain_archive := TERRAIN_PATH

var _origin := Vector2.ZERO
var _pitch := 24.0
var _width := 0
var _height := 0
var _heights := PackedByteArray()
var _land := PackedByteArray()
var _edges: Dictionary[int, PackedByteArray] = {}
var _mesh_offset := 0
var _read_attempted := false
var _meshes_ready := false
var _material: ShaderMaterial
var _chunk_stats := Vector3i.ZERO


func _ready() -> void:
    hide()


func show_overview() -> bool:
    if not _ensure_meshes():
        return false
    position = Vector3.ZERO
    _material.set_shader_parameter("staged_exit", false)
    _material.set_shader_parameter("station_cut", false)
    show()
    return true


func show_public_exit(source_street: Vector3, physical_street: Vector3, approach: Vector3) -> bool:
    if not _stage_ground(source_street, physical_street):
        return false
    var heading := Vector2(approach.x, approach.z).normalized()
    if heading.is_zero_approx():
        heading = Vector2.UP
    _material.set_shader_parameter("exit_sill", physical_street)
    _material.set_shader_parameter("exit_heading", heading)
    _material.set_shader_parameter("staged_exit", true)
    _material.set_shader_parameter("station_cut", false)
    show()
    return true


func show_station_ground(source_street: Vector3, physical_street: Vector3,
        station_frame: Transform3D, half_length: float = 88.0, half_width: float = 5.0) -> bool:
    var heading := Vector2(station_frame.basis.z.x, station_frame.basis.z.z).normalized()
    if heading.is_zero_approx() or not station_frame.is_finite() or not _stage_ground(source_street, physical_street):
        return false
    _material.set_shader_parameter("station_rail", station_frame.origin)
    _material.set_shader_parameter("station_heading", heading)
    _material.set_shader_parameter("station_extent", Vector2(half_width, half_length))
    _material.set_shader_parameter("staged_exit", false)
    _material.set_shader_parameter("station_cut", true)
    show()
    return true


func _stage_ground(source_street: Vector3, physical_street: Vector3) -> bool:
    if not source_street.is_finite() or not physical_street.is_finite():
        return false
    var slab_y := ground_at(source_street.x, source_street.z)
    if not is_finite(slab_y) or not _ensure_meshes():
        return false
    position = physical_street - Vector3(source_street.x, slab_y, source_street.z)
    return true


func clear_surface() -> void:
    hide()


func navd88_at(source_xz: Vector2) -> float:
    return ground_at(source_xz.x, source_xz.y)


func ground_at(world_x: float, world_z: float) -> float:
    if not is_finite(world_x) or not is_finite(world_z) or not _load_grid():
        return NAN
    var p := Vector2(world_x, world_z) - _origin
    var grid := p / _pitch
    var column := floori(grid.x)
    var row := floori(grid.y)
    if column < 0 or row < 0 or column >= _width - 1 or row >= _height - 1:
        return NAN
    var cell := row * (_width - 1) + column
    var classification := _land[cell]
    var cell_fraction := grid - Vector2(column, row)
    if classification == 0:
        return NAN
    if classification == 2 and not _in_clipped_cell(_edges[cell], cell_fraction * _pitch):
        return NAN
    return _interpolate(column, row, cell_fraction)


func geometry_counts() -> Vector3i:
    return _chunk_stats


func _in_clipped_cell(edge: PackedByteArray, point: Vector2) -> bool:
    for offset in range(0, edge.size(), 12):
        var a := Vector2(edge.decode_u16(offset), edge.decode_u16(offset + 2)) * .01
        var b := Vector2(edge.decode_u16(offset + 4), edge.decode_u16(offset + 6)) * .01
        var c := Vector2(edge.decode_u16(offset + 8), edge.decode_u16(offset + 10)) * .01
        if absf((b - a).cross(c - a)) < .00005:
            continue
        if Geometry2D.point_is_inside_triangle(point, a, b, c):
            return true
    return false


func _interpolate(column: int, row: int, fraction: Vector2) -> float:
    var height_00 := _height_at(column, row)
    var height_10 := _height_at(column + 1, row)
    var height_01 := _height_at(column, row + 1)
    if fraction.x + fraction.y <= 1.0:
        return height_00 + fraction.x * (height_10 - height_00) + fraction.y * (height_01 - height_00)
    var height_11 := _height_at(column + 1, row + 1)
    return height_11 + (1.0 - fraction.y) * (height_10 - height_11) + (1.0 - fraction.x) * (height_01 - height_11)


func _height_at(column: int, row: int) -> float:
    return _heights.decode_s16((row * _width + column) * 2) * .01


func _normal_at(x: float, z: float) -> Vector3:
    var cell := (Vector2(x, z) - _origin) / _pitch
    var column := clampi(roundi(cell.x), 0, _width - 1)
    var row := clampi(roundi(cell.y), 0, _height - 1)
    var east := _height_at(maxi(column - 1, 0), row) - _height_at(mini(column + 1, _width - 1), row)
    var south := _height_at(column, maxi(row - 1, 0)) - _height_at(column, mini(row + 1, _height - 1))
    return Vector3(east, 2.0 * _pitch, south).normalized()


func _load_grid() -> bool:
    if _read_attempted:
        return _mesh_offset > 0
    _read_attempted = true
    var file := FileAccess.open(terrain_archive, FileAccess.READ)
    if file == null or file.get_buffer(4).get_string_from_ascii() != "MBT1":
        push_error("Could not read the NYC 2017 terrain grid: %s" % terrain_archive)
        return false
    _origin = Vector2(file.get_float(), file.get_float())
    _pitch = file.get_float()
    _width = file.get_32()
    _height = file.get_32()
    if _width < 2 or _height < 2 or _pitch <= 0.0:
        push_error("Invalid Manhattan terrain grid dimensions.")
        return false
    var cell_count := (_width - 1) * (_height - 1)
    _heights = file.get_buffer(_width * _height * 2)
    _land = file.get_buffer(cell_count)
    if _heights.size() != _width * _height * 2 or _land.size() != cell_count:
        push_error("Incomplete Manhattan terrain grid.")
        return false
    var border_count := file.get_32()
    if border_count > cell_count:
        push_error("Invalid Manhattan terrain shoreline count.")
        return false
    for _border in border_count:
        var index := file.get_32()
        var bytes := file.get_buffer(file.get_16() * 2)
        _edges[index] = bytes
    _mesh_offset = file.get_position()
    return true


func _ensure_meshes() -> bool:
    if _meshes_ready:
        return true
    if not _load_grid():
        return false
    var file := FileAccess.open(terrain_archive, FileAccess.READ)
    if file == null:
        return false
    file.seek(_mesh_offset)
    var count := file.get_32()
    if count < 1 or count > 385:
        push_error("Invalid Manhattan terrain chunk count.")
        return false
    var shader := Shader.new()
    shader.code = TERRAIN_SHADER
    _material = ShaderMaterial.new()
    _material.shader = shader
    for i in count:
        var x := file.get_float()
        var z := file.get_float()
        var vertex_count := file.get_32()
        var index_count := file.get_32()
        var vertices := file.get_buffer(vertex_count * 6)
        var indices := file.get_buffer(index_count * 2)
        if vertices.size() != vertex_count * 6 or indices.size() != index_count * 2:
            push_error("Incomplete Manhattan terrain chunk %d." % i)
            return false
        _add_chunk(Vector2(x, z), vertices, indices)
        _chunk_stats += Vector3i(1, vertex_count, index_count / 3)
    _meshes_ready = true
    return true


func _add_chunk(at: Vector2, vertices: PackedByteArray, indices: PackedByteArray) -> void:
    var verts := PackedVector3Array()
    var normals := PackedVector3Array()
    for i in range(0, vertices.size(), 6):
        var x := vertices.decode_s16(i) * .1
        var z := vertices.decode_s16(i + 2) * .1
        var y := vertices.decode_s16(i + 4) * .01
        verts.append(Vector3(x, y, z))
        normals.append(_normal_at(at.x + x, at.y + z))
    var vertex_ids := PackedInt32Array()
    for i in range(0, indices.size(), 2):
        vertex_ids.append(indices.decode_u16(i))
    var mesh_data := []
    mesh_data.resize(Mesh.ARRAY_MAX)
    mesh_data[Mesh.ARRAY_VERTEX] = verts
    mesh_data[Mesh.ARRAY_NORMAL] = normals
    mesh_data[Mesh.ARRAY_INDEX] = vertex_ids
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh_data)
    var chunk := MeshInstance3D.new()
    chunk.mesh = mesh
    chunk.position = Vector3(at.x, 0.0, at.y)
    chunk.material_override = _material
    chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(chunk)
