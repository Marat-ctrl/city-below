extends Node3D
## Visual tidal surface; it never supplies walkable height or collision.

const ARCHIVE := "res://data/nyc_tidal_water.json"

const WATER_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

varying vec2 water_xy;

void vertex() {
    water_xy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
    float bands = sin(dot(water_xy, vec2(0.19, 0.37)) + TIME * 0.73);
    float cross_bands = sin(dot(water_xy, vec2(-0.34, 0.23)) - TIME * 0.56);
    float fade = 1.0 - smoothstep(90.0, 450.0, length(VERTEX));
    ALBEDO = vec3(0.095, 0.18, 0.21) + vec3(0.022, 0.031, 0.03) * (bands * cross_bands) * fade;
}
"""

var _tile_m := 0.0
var _triangles: Dictionary[Vector2i,PackedVector2Array] = {}


func build() -> void:
    if not _triangles.is_empty(): return
    if not FileAccess.file_exists(ARCHIVE): return
    var archive: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVE))
    if not archive is Dictionary or archive.get("schema") != 1: return
    _tile_m = float(archive.get("tile_m",0))
    if _tile_m <= 0: return
    var shader := Shader.new()
    shader.code = WATER_SHADER
    var material := ShaderMaterial.new()
    material.shader = shader
    for tile: Array in archive.get("tiles",[]):
        _build_tile(tile,material,float(archive.water_y_m))


func _build_tile(tile: Array, material: ShaderMaterial, height: float) -> void:
    if tile.size() != 3 or tile[2].size() % 6 != 0: return
    var cell := Vector2i(int(tile[0]),int(tile[1]))
    var coords: Array = tile[2]
    var planar := PackedVector2Array()
    var vertices := PackedVector3Array()
    for i in range(0,coords.size(),2):
        var x := float(coords[i])
        var z := float(coords[i+1])
        planar.append(Vector2(x,z))
        vertices.append(Vector3(x,0.0,z))
    if vertices.is_empty(): return
    _triangles[cell] = planar
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    mesh.surface_set_material(0,material)
    var instance := MeshInstance3D.new()
    instance.name = "Water_%d_%d" % [cell.x, cell.y]
    instance.mesh = mesh
    instance.position = Vector3(cell.x*_tile_m,height,cell.y*_tile_m)
    instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(instance)


func has_water(at: Vector2) -> bool:
    if not at.is_finite() or _tile_m <= 0: return false
    var tile := Vector2i(floori(at.x/_tile_m),floori(at.y/_tile_m))
    var point := at-Vector2(tile)*_tile_m
    var triangles: PackedVector2Array = _triangles.get(tile,PackedVector2Array())
    for i in range(0,triangles.size(),3):
        if Geometry2D.point_is_inside_triangle(point,triangles[i],triangles[i+1],triangles[i+2]):
            return true
    return false
