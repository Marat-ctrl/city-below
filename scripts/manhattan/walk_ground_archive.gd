extends "res://scripts/manhattan/manhattan_terrain.gd"

const Cuts := preload("res://scripts/manhattan/street_cutouts.gd")
const WALK_RADIUS := 2040.0
const CACHE_CAP := 30
const HOME_SCALE := 205.0
const EVICT_MARGIN := 225.0

var walk_chunk_samples := 40
var _walking_root: Node3D
var _inventory: Array[Rect2] = []
var _headers: Array[Vector3i] = []
var _read_inventory := false
var _stream_material: ShaderMaterial
var _stream_file: FileAccess
var _streaming := false
var _live: Dictionary[int,Node3D] = {}
var _pending: Array[int] = []
var _last_focus := Vector2.INF
var _cuts: Array[Vector4] = []


func begin_walk(at: Vector3) -> bool:
    if not _index_chunks():
        return false
    position = Vector3.ZERO
    if not _streaming:
        for child in get_children():
            if child != _walking_root:
                child.hide()
        _walking_root.show()
        _streaming = true
    show()
    stream_walk(at,4)
    return true


func stream_walk(at: Vector3, budget: int) -> void:
    if not _streaming or budget <= 0 or not at.is_finite():
        return
    var focus := Vector2(at.x,at.z)
    if not _last_focus.is_finite() or focus.distance_squared_to(_last_focus)>=HOME_SCALE*HOME_SCALE:
        _choose_nearby(focus)
        _last_focus = focus
    for i in mini(_pending.size(),budget):
        _load_chunk(_pending.pop_front())


func stop_walk() -> void:
    if not _streaming:
        return
    _walking_root.hide()
    for child in get_children():
        if child != _walking_root:
            child.show()
    _streaming = false


func visible_walk_chunks() -> int:
    return _live.size() if _streaming else 0


func set_walk_holes(data: Array[Vector4]) -> void:
    _cuts = data
    Cuts.apply(_stream_material,_cuts)


func show_overview() -> bool:
    stop_walk()
    return super.show_overview()


func show_public_exit(source_street: Vector3, physical_street: Vector3, approach: Vector3) -> bool:
    stop_walk()
    return super.show_public_exit(source_street,physical_street,approach)


func show_station_ground(source_street: Vector3, physical_street: Vector3,
        station_frame: Transform3D, half_length: float = 88.0, half_width: float = 5.0) -> bool:
    stop_walk()
    return super.show_station_ground(source_street,physical_street,station_frame,half_length,half_width)


func _index_chunks() -> bool:
    if _read_inventory:
        return not _inventory.is_empty()
    _read_inventory = true
    if not _load_grid():
        return false
    _stream_file = FileAccess.open(terrain_archive,FileAccess.READ)
    if _stream_file == null:
        return false
    _stream_file.seek(_mesh_offset)
    var count := _stream_file.get_32()
    if count < 1 or count > 385:
        return false
    var chunk_side := _pitch*walk_chunk_samples
    for i in count:
        var origin := Vector2(_stream_file.get_float(),_stream_file.get_float())
        var vertices := _stream_file.get_32()
        var indices := _stream_file.get_32()
        var offset := _stream_file.get_position()
        var end := offset+vertices*6+indices*2
        if vertices < 3 or indices < 3 or end > _stream_file.get_length():
            _inventory.clear()
            _headers.clear()
            return false
        _inventory.append(Rect2(origin,Vector2.ONE*chunk_side))
        _headers.append(Vector3i(offset,vertices,indices))
        _stream_file.seek(end)
    var shader := Shader.new()
    shader.code = Cuts.shader_source(TERRAIN_SHADER,"terrain_world")
    _stream_material = ShaderMaterial.new()
    _stream_material.shader = shader
    Cuts.apply(_stream_material,_cuts)
    _walking_root = Node3D.new()
    _walking_root.name = "WalkableTerrainChunks"
    add_child(_walking_root)
    return true


func _choose_nearby(at: Vector2) -> void:
    var distances: Dictionary[int,float] = {}
    var selected: Array[int] = []
    for i in _inventory.size():
        var tile := _inventory[i]
        var projected := at.clamp(tile.position,tile.end)
        var distance := at.distance_squared_to(projected)
        var radius := WALK_RADIUS + EVICT_MARGIN if _live.has(i) else WALK_RADIUS
        if distance <= radius*radius:
            distances[i] = distance + .011*at.distance_squared_to(tile.get_center())
            selected.append(i)
    selected.sort_custom(func(a: int,b: int) -> bool: return distances[a]<distances[b])
    if selected.size() > CACHE_CAP:
        selected.resize(CACHE_CAP)
    var keep := {}
    for i in selected:
        keep[i] = true
    for i: int in _live.keys():
        if keep.has(i):
            continue
        var node := _live[i]
        _walking_root.remove_child(node)
        node.queue_free()
        _live.erase(i)
    _pending.clear()
    for i in selected:
        if not _live.has(i):
            _pending.append(i)


func _load_chunk(index: int) -> void:
    var row := _headers[index]
    _stream_file.seek(row.x)
    var vertices := _stream_file.get_buffer(row.y*6)
    var indices := _stream_file.get_buffer(row.z*2)
    var archived := _material
    _material = _stream_material
    _add_chunk(_inventory[index].position,vertices,indices)
    _material = archived
    var node := get_child(-1) as Node3D
    node.name = "WalkGround_%d" % index
    node.reparent(_walking_root,false)
    _live[index] = node
