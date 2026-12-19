extends Node3D

const LEAF_PREFIX := "GEO-InteractiveDoor__"
const REACH := 2.45
const MOVE_TIME := 0.48

class Leaf:
    var body: AnimatableBody3D
    var closed: Transform3D
    var collider_center: Vector3
    var clearance: BoxShape3D
    var slide := Vector3.ZERO
    var swing := 0.0

    func pose(progress: float) -> Transform3D:
        var eased := smoothstep(0.0, 1.0, progress)
        var turn := Basis(Vector3.UP, swing * eased)
        return closed * Transform3D(turn, slide * eased)

class Door:
    var leaves: Array[Leaf] = []
    var marker: Node3D
    var centers: Array[Vector3] = []
    var progress := 0.0
    var target := 0.0

    func center() -> Vector3:
        var centroid := Vector3.ZERO
        for point in centers:
            centroid += point
        return marker.to_global(centroid / centers.size())

var _doors: Dictionary[String, Door] = {}
var _registered: Dictionary[int, bool] = {}
var _latch: AudioStreamWAV

static func is_door_mesh(node: Node) -> bool:
    return node is MeshInstance3D and String(node.name).begins_with(LEAF_PREFIX)

func _ready() -> void:
    set_physics_process(false)

func setup(stations: Array) -> void:
    for station in stations:
        for node in station.find_children(LEAF_PREFIX + "*", "MeshInstance3D", true, false):
            var mesh := node as MeshInstance3D
            if mesh.mesh == null or _registered.has(mesh.get_instance_id()):
                continue
            var parts := String(mesh.name).trim_prefix(LEAF_PREFIX).split("__")
            if parts.size() != 2 or parts[1] not in ["P", "N", "SL", "SR"]:
                continue
            var key := "%d:%s" % [station.get_instance_id(), parts[0]]
            if not _doors.has(key):
                var door := Door.new()
                door.marker = station
                _doors[key] = door
            _make_leaf(_doors[key], mesh, parts[1])
            _registered[mesh.get_instance_id()] = true

func _make_leaf(door: Door, mesh: MeshInstance3D, mode: String) -> void:
    var parent := mesh.get_parent_node_3d()
    var bounds := mesh.get_aabb()
    var leaf := Leaf.new()
    var width_axis := Vector3.RIGHT if bounds.size.x >= bounds.size.z else Vector3.BACK
    if mode == "P" or mode == "N":
        leaf.swing = PI * 0.5 * (1.0 if mode == "P" else -1.0)
    else:
        var width := bounds.size.x if width_axis == Vector3.RIGHT else bounds.size.z
        leaf.slide = width_axis * (width + 0.02) * (-1.0 if mode == "SL" else 1.0)
    leaf.closed = mesh.transform
    leaf.collider_center = bounds.get_center()

    var body := AnimatableBody3D.new()
    body.name = "%sCollider" % mesh.name
    body.sync_to_physics = false
    body.collision_layer = 1
    body.collision_mask = 0
    parent.add_child(body)
    body.transform = leaf.closed
    leaf.body = body
    door.leaves.append(leaf)
    door.centers.append(door.marker.to_local(body.to_global(leaf.collider_center)))
    mesh.reparent(body, false)
    mesh.transform = Transform3D.IDENTITY

    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = bounds.size.max(Vector3(0.03, 0.03, 0.03))
    collider.shape = shape
    collider.position = leaf.collider_center
    body.add_child(collider)
    leaf.clearance = BoxShape3D.new()
    leaf.clearance.size = shape.size + Vector3(0.05, 0.04, 0.05)

func hint(eye: Camera3D, actor: CollisionObject3D) -> String:
    var door := _in_reach(eye, actor)
    if door == null:
        return ""
    return "Закрыть дверь" if door.target > 0.5 else "Открыть дверь"

func use(eye: Camera3D, actor: CollisionObject3D) -> bool:
    var door := _in_reach(eye, actor)
    if door == null:
        return false
    door.target = 0.0 if door.target > 0.5 else 1.0
    if is_zero_approx(door.progress) and door.target > 0.5:
        _play_latch(door.center(), 1.1)
    set_physics_process(true)
    return true

func _in_reach(eye: Camera3D, actor: CollisionObject3D) -> Door:
    var pos := eye.global_position
    var forward := -eye.global_basis.z.normalized()
    var ray := PhysicsRayQueryParameters3D.new()
    ray.from = pos
    ray.collision_mask = 3
    ray.exclude = [actor.get_rid()]
    var space := eye.get_world_3d().direct_space_state
    var best: Door
    var best_score := -INF
    for door: Door in _doors.values():
        var target := door.center()
        target.y += clampf(pos.y - target.y, -0.46, 0.46)
        var offset := target - pos
        var distance := offset.length()
        if distance < 0.25 or distance > REACH:
            continue
        var aim := offset / distance
        var alignment := forward.dot(aim)
        if alignment < 0.64:
            continue
        var score := 2.0 * alignment - distance * 0.32
        if score <= best_score:
            continue
        ray.to = target + aim * 0.04
        var hit := space.intersect_ray(ray)
        if not hit.is_empty():
            var visible := false
            for leaf in door.leaves:
                if hit.collider == leaf.body:
                    visible = true
                    break
            if not visible:
                continue
        best = door
        best_score = score
    return best

func _physics_process(delta: float) -> void:
    var moving := false
    for door: Door in _doors.values():
        if is_equal_approx(door.target, door.progress):
            continue
        moving = true
        var next := move_toward(door.progress, door.target, delta / MOVE_TIME)
        if _is_blocked(door, next):
            if door.target < door.progress:
                door.target = 1.0
            continue
        for leaf in door.leaves:
            leaf.body.transform = leaf.pose(next)
        door.progress = next
        if is_zero_approx(next) and door.target == 0.0:
            _play_latch(door.center(), 0.9)
    if not moving:
        set_physics_process(false)

func _is_blocked(door: Door, progress: float) -> bool:
    var query := PhysicsShapeQueryParameters3D.new()
    query.collision_mask = 1
    query.collide_with_areas = false
    for leaf in door.leaves:
        query.shape = leaf.clearance
        var parent := leaf.body.get_parent_node_3d()
        query.transform = parent.global_transform * leaf.pose(progress) * Transform3D(Basis.IDENTITY, leaf.collider_center)
        for hit in leaf.body.get_world_3d().direct_space_state.intersect_shape(query, 24):
            if hit.collider is CharacterBody3D:
                return true
    return false


func _play_latch(at: Vector3, pitch: float) -> void:
    if DisplayServer.get_name() == "headless":
        return
    if _latch == null:
        _latch = _make_latch()
    var voice := AudioStreamPlayer3D.new()
    voice.stream = _latch
    voice.pitch_scale = pitch
    voice.volume_db = -18.0
    voice.unit_size = 1.0
    voice.max_distance = 8.0
    # Match the scene's saved volume and mute controls when present.
    var world := get_parent().get_parent()
    var sound := world.get_node_or_null("Sound") if world != null else null
    if sound != null and sound.get("bus") is StringName:
        var bus: StringName = sound.get("bus")
        if AudioServer.get_bus_index(bus) >= 0:
            voice.bus = bus
    add_child(voice)
    voice.global_position = at
    voice.finished.connect(voice.queue_free)
    voice.play()

func _make_latch() -> AudioStreamWAV:
    const RATE := 24000
    const COUNT := 2640
    var samples := PackedByteArray()
    samples.resize(COUNT * 2)
    var rng := RandomNumberGenerator.new()
    rng.seed = 47219
    var low := 0.0
    for i in COUNT:
        var t := float(i) / RATE
        low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.21)
        var strike := minf(t * 4000.0, 1.0) * exp(-t * 74.0)
        var shell := sin(TAU * 392.0 * t) * 0.25 + sin(TAU * 1140.0 * t) * 0.14
        var sample := clampf((low * 0.72 + shell) * strike, -1.0, 1.0)
        samples.encode_s16(i * 2, int(sample * 32767.0))
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = RATE
    stream.stereo = false
    stream.data = samples
    return stream
