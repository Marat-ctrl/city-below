extends Node3D
## Combined NAVD88 ground meshes using the preview's existing CAPE projection.

const TidalWater := preload("res://scripts/manhattan/tidal_water.gd")
const Archive := preload("res://scripts/manhattan/walk_ground_archive.gd")
const Cuts := preload("res://scripts/manhattan/street_cutouts.gd")
const MAX_WALK_STRIDE := 6.0
const OUTER_ARCHIVE := "res://data/nyc_outer_terrain.bin"
const STREET_ARCHIVE := "res://data/nyc_street_centerlines.json"

var _detailed := Archive.new()
var _outer := Archive.new()
var _walking := false
var _holes: Array[Vector4] = []
var _water := TidalWater.new()


func _init() -> void:
    _outer.terrain_archive = OUTER_ARCHIVE
    _outer.walk_chunk_samples = 28


func _ready() -> void:
    _detailed.name = "ManhattanDetail"
    _outer.name = "OuterBoroughs"
    add_child(_detailed)
    add_child(_outer)
    _water.name = "TidalWater"
    add_child(_water)
    _water.build()
    hide()
    set_process(false)


func show_overview() -> bool:
    _stop_walking()
    position = Vector3.ZERO
    var inner_visible := _detailed.show_overview()
    var outer_visible := _outer.show_overview()
    visible = inner_visible or outer_visible
    return visible


func show_walkable(at: Vector3) -> bool:
    if not at.is_finite() or not is_finite(ground_at(at.x,at.z)):
        return false
    position = Vector3.ZERO
    var inner := _detailed.begin_walk(at)
    var outer := _outer.begin_walk(at)
    _walking = inner or outer
    visible = _walking
    set_process(_walking)
    var paving := get_node_or_null("StreetCenterlines")
    if paving != null and paving.has_method("set_walking_streamed"):
        paving.call("set_walking_streamed",_walking)
    return _walking


func stream_walkable_near(at: Vector3, budget := 1) -> void:
    if not _walking:
        return
    _detailed.stream_walk(at,budget)
    _outer.stream_walk(at,budget)


func _process(_delta: float) -> void:
    if not _walking or not is_visible_in_tree():
        return
    var camera := get_viewport().get_camera_3d()
    if camera != null:
        stream_walkable_near(camera.global_position)


func stream_counts() -> Vector2i:
    return Vector2i(_detailed.visible_walk_chunks(),_outer.visible_walk_chunks())


func set_street_holes(holes: Array) -> void:
    _holes = Cuts.normalize(holes)
    _detailed.set_walk_holes(_holes)
    _outer.set_walk_holes(_holes)
    var paving := get_node_or_null("StreetCenterlines")
    if paving != null and paving.has_method("set_street_holes"):
        paving.call("set_street_holes",_holes)


func street_open_at(at: Vector3) -> bool:
    return Cuts.contains(at,_holes)


func walk_height(from: Vector3,target: Vector2) -> float:
    var start := Vector2(from.x,from.z)
    var length := start.distance_to(target)
    var previous := navd88_at(start)
    if not start.is_finite() or not target.is_finite() or not is_finite(previous) or length>MAX_WALK_STRIDE:
        return NAN
    var samples := maxi(1,ceili(length/.41))
    var rise_limit := .044 + length/float(samples)*1.70
    for i in range(1,samples+1):
        var next := navd88_at(start.lerp(target,i/float(samples)))
        if not is_finite(next) or absf(next-previous)>rise_limit:
            return NAN
        previous = next
    return previous


func _stop_walking() -> void:
    if not _walking:
        return
    _walking = false
    set_process(false)
    _detailed.stop_walk()
    _outer.stop_walk()
    set_street_holes([])
    var paving := get_node_or_null("StreetCenterlines")
    if paving != null and paving.has_method("set_walking_streamed"):
        paving.call("set_walking_streamed",false)


func ground_at(world_x: float, world_z: float) -> float:
    var ny := _detailed.ground_at(world_x, world_z)
    return ny if is_finite(ny) else _outer.ground_at(world_x, world_z)


func navd88_at(source_xz: Vector2) -> float:
    return ground_at(source_xz.x, source_xz.y)


func show_public_exit(source_street: Vector3, physical_street: Vector3, approach: Vector3) -> bool:
    _stop_walking()
    var layer := _source_layer(source_street)
    if layer == null or not layer.show_public_exit(source_street, physical_street, approach):
        return false
    _place_stage(layer)
    return true


func show_station_ground(source_street: Vector3, physical_street: Vector3,
        station_frame: Transform3D, half_length: float = 88.0, half_width: float = 5.0) -> bool:
    _stop_walking()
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
    _stop_walking()
    hide()


func geometry_counts() -> Vector3i:
    return _detailed.geometry_counts() + _outer.geometry_counts()
