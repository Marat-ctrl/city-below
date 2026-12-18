extends Node3D
## Combined NAVD88 ground meshes using the preview's existing CAPE projection.

const Archive := preload("res://scripts/manhattan/manhattan_terrain.gd")
const OUTER_ARCHIVE := "res://data/nyc_outer_terrain.bin"
const STREET_ARCHIVE := "res://data/nyc_street_centerlines.json"

var _detailed := Archive.new()
var _outer := Archive.new()


func _init() -> void:
    _outer.terrain_archive = OUTER_ARCHIVE


func _ready() -> void:
    _detailed.name = "ManhattanDetail"
    _outer.name = "OuterBoroughs"
    add_child(_detailed)
    add_child(_outer)
    hide()


func show_overview() -> bool:
    position = Vector3.ZERO
    var inner_visible := _detailed.show_overview()
    var outer_visible := _outer.show_overview()
    visible = inner_visible or outer_visible
    return visible


func ground_at(world_x: float, world_z: float) -> float:
    var ny := _detailed.ground_at(world_x, world_z)
    return ny if is_finite(ny) else _outer.ground_at(world_x, world_z)


func navd88_at(source_xz: Vector2) -> float:
    return ground_at(source_xz.x, source_xz.y)


func show_public_exit(source_street: Vector3, physical_street: Vector3, approach: Vector3) -> bool:
    var layer := _source_layer(source_street)
    if layer == null or not layer.show_public_exit(source_street, physical_street, approach):
        return false
    _place_stage(layer)
    return true


func show_station_ground(source_street: Vector3, physical_street: Vector3,
        station_frame: Transform3D, half_length: float = 88.0, half_width: float = 5.0) -> bool:
    var layer := _source_layer(source_street)
    if layer == null or not layer.show_station_ground(
            source_street, physical_street, station_frame, half_length, half_width):
        return false
    _place_stage(layer)
    return true


func _source_layer(at: Vector3) -> Node3D:
    if is_finite(_detailed.ground_at(at.x, at.z)):
        return _detailed
    if is_finite(_outer.ground_at(at.x, at.z)):
        return _outer
    return null


func _place_stage(layer: Node3D) -> void:
    var stage_offset := layer.position
    layer.position = Vector3.ZERO
    var adjacent := _outer if layer == _detailed else _detailed
    adjacent.show_overview()
    position = stage_offset
    show()


func clear_surface() -> void:
    hide()


func geometry_counts() -> Vector3i:
    return _detailed.geometry_counts() + _outer.geometry_counts()
