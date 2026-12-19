extends SceneTree
## godot --headless --path . --script res://tests/manhattan_transfers.gd

const NETWORK := "res://data/manhattan_network.json"
const SCENE := "res://scenes/manhattan_preview.tscn"
const MANUAL_PAID := ["142", "R27"]
const TICK := 1.0 / 60.0
var checks := 0
var failures := 0
var walks := 0
var directions := 0


func _initialize() -> void:
    _test.call_deferred()


func expect(condition: bool, msg: String) -> bool:
    checks += 1
    if not condition:
        failures += 1
        push_error(msg)
    return condition


func _test() -> void:
    var packed := load(SCENE) as PackedScene
    if not expect(packed != null, "Cannot load Manhattan preview"):
        await _finish(null)
        return
    var scene := packed.instantiate() as Node3D
    root.add_child(scene)
    var deadline := Time.get_ticks_msec() + 30000
    while not bool(scene.get("network_built")) and Time.get_ticks_msec() < deadline:
        await process_frame
    if not expect(bool(scene.get("network_built")), "Manhattan network did not finish loading"):
        await _finish(scene)
        return
    if not expect(scene.has_method("available_transfers") and scene.has_method("start_transfer")
            and scene.has_method("walk_step"), "Manhattan does not expose its transfer and movement API"):
        await _finish(scene)
        return
    var body := scene.get("body") as CharacterBody3D
    var lookup: Dictionary = scene.get("by_id")
    if not expect(body != null and lookup.size() == 153, "Missing player or official Manhattan stations"):
        await _finish(scene)
        return
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(NETWORK))
    if not expect(data is Dictionary, "Cannot read MTA transfer source"):
        await _finish(scene)
        return
    var expected := _check_graph(scene, lookup, data.transfers)
    scene.set_physics_process(false)
    _check_rejected_transfers(scene, lookup, expected)
    directions = 2*expected.size()
    for contact: Vector2i in expected:
        var a: String = scene.stops[contact.x]["id"]
        var b: String = scene.stops[contact.y]["id"]
        await _walk_transfer(scene, body, lookup, [a,b])
        await _walk_transfer(scene, body, lookup, [b,a])
    await _finish(scene)


func _pair(a: int, b: int) -> Vector2i:
    return Vector2i(mini(a, b), maxi(a, b))


func _check_graph(scene: Node3D, lookup: Dictionary, edges: Array) -> Dictionary:
    var expected := {}
    var excluded := {}
    for edge: Dictionary in edges:
        var a := int(lookup.get(edge.from, -1))
        var b := int(lookup.get(edge.to, -1))
        if not expect(a >= 0 and b >= 0 and a != b, "Invalid Manhattan source edge %s" % str(edge)):
            continue
        if edge.kind == "paid":
            expected[_pair(a, b)] = true
        else:
            excluded[_pair(a, b)] = true
    expect(expected.size() == 49, "Expected 49 direct paid GTFS transfers; got %d" % expected.size())
    expect(excluded.size() == 2, "The source has two street transfer pairs")
    var south := int(lookup.get(MANUAL_PAID[0], -1))
    var whitehall := int(lookup.get(MANUAL_PAID[1], -1))
    if expect(south >= 0 and whitehall >= 0, "Missing documented South Ferry / Whitehall interline pair"):
        expected[_pair(south, whitehall)] = true
    if lookup.has("902") and lookup.has("D16"):
        expected[_pair(int(lookup["902"]), int(lookup["D16"]))] = true

    var seen := {}
    var labels: Array = scene.get("stops")
    for index in labels.size():
        var neighbors: Array = scene.call("available_transfers", index)
        var visited := {}
        for value: Variant in neighbors:
            var other := int(value)
            if not expect(other >= 0 and other < labels.size() and other != index,
                    "Invalid transfer neighbor %s of %s" % [str(value), labels[index].id]):
                continue
            var edge := _pair(index, other)
            expect(not visited.has(other), "Duplicate edge from %s to %s" % [labels[index].id, labels[other].id])
            visited[other] = true
            expect(expected.has(edge) and not excluded.has(edge),
                "%s → %s is not a verified paid transfer" % [labels[index].id, labels[other].id])
            var reverse: Array = scene.call("available_transfers", other)
            expect(index in reverse, "Paid transfer %s → %s is not reachable in reverse" % [labels[index].id, labels[other].id])
            seen[edge] = true
    for edge: Vector2i in expected:
        expect(seen.has(edge), "Missing paid edge %s ↔ %s" % [labels[edge.x].id, labels[edge.y].id])
    for invalid: int in [-1, labels.size()]:
        var neighbors: Array = scene.call("available_transfers", invalid)
        expect(neighbors.is_empty(), "Invalid station index %d exposes transfers" % invalid)
    expect(seen.size() == expected.size(), "Runtime has %d transfer edges; expected %d" % [seen.size(), expected.size()])
    print("Manhattan transfer graph: %d distinct paid edges, %d source pairs excluded." % [seen.size(), excluded.size()])
    return expected


func _check_rejected_transfers(scene: Node3D, lookup: Dictionary, expected: Dictionary) -> void:
    var origin: int = lookup["629"]
    scene.call("select_station", origin)
    var body := scene.get("body") as CharacterBody3D
    var before := body.global_position
    for target: int in [int(lookup["B08"]), int(lookup["142"]), origin, -1, lookup.size()]:
        expect(not expected.has(_pair(origin, target)), "Rejection case unexpectedly in the paid graph")
        var accepted := bool(scene.call("start_transfer", target))
        expect(not accepted and scene.get("active_passage") == null and int(scene.get("current_index")) == origin
            and body.global_position.is_equal_approx(before), "Unpaid or invalid transfer %d started or moved the player" % target)


func _walk_transfer(scene: Node3D, body: CharacterBody3D, lookup: Dictionary, edge: Array) -> void:
    var origin: int = lookup[edge[0]]
    var destination: int = lookup[edge[1]]
    var label := "%s → %s" % edge
    scene.call("select_station", origin)
    await physics_frame
    expect(scene.get("active_passage") == null, "%s corridor active before start" % label)
    var accepted := bool(scene.call("start_transfer", destination))
    expect(accepted, "%s valid direct paid transfer was rejected" % label)
    var corridor := scene.get("active_passage") as Node3D
    if not expect(is_instance_valid(corridor) and corridor.has_method("walk_points"),
            "%s did not instantiate its transfer corridor" % label):
        return
    if not expect(int(scene.get("current_index")) == origin, "%s prematurely changed station" % label):
        return
    var path: PackedVector3Array = corridor.call("walk_points")
    if not expect(path.size() > 1 and path[0].is_finite() and path[-1].is_finite(), "%s has no playable path" % label):
        return
    for frame in range(3):
        await physics_frame
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _walk_ticks(scene, 12)
    expect(body.is_on_floor() and _flat_distance(body.global_position, path[0]) <= 3.0,
        "%s did not spawn at the start on a solid floor: %s" % [label, body.global_position])
    _check_corridor_floor(scene, body, corridor, label + " start")
    var walked := 0.0
    for i in range(1, path.size()):
        var point: Vector3 = path[i]
        var start := body.global_position
        var arrived := _walk_to(scene, body, point)
        walked += start.distance_to(body.global_position)
        if not expect(arrived, "%s player hit a blockage at waypoint %d/%d: actual %s target %s" %
                [label, i, path.size() - 1, body.global_position, point]):
            return
        expect(absf(body.global_position.y - point.y) < 0.30,
            "%s waypoint %d height differs from corridor deck" % [label, i])
        _check_corridor_floor(scene, body, corridor, "%s waypoint %d" % [label, i])

    expect(walked >= 3.0, "%s was skipped instead of walked" % label)
    expect(int(scene.get("current_index")) == origin and scene.get("active_passage") == corridor,
        "%s changed stations without confirming at the far end" % label)
    _key(KEY_E, true)
    await process_frame
    _key(KEY_E, false)
    for frame in range(4):
        await physics_frame
    var confirmed := expect(int(scene.get("current_index")) == destination and scene.get("active_passage") == null,
        "%s did not arrive at the destination on E" % label)
    _walk_ticks(scene, 14)
    var hit := _underfoot(scene, body)
    expect(body.is_on_floor() and not hit.is_empty(), "%s destination spawn has no platform floor" % label)
    if confirmed:
        walks += 1
        print("Walked %s: %.1f m over %d waypoints." % [label, walked, path.size()])


func _flat_distance(a: Vector3, b: Vector3) -> float:
    return Vector2(a.x - b.x, a.z - b.z).length()


func _walk_to(scene: Node3D, body: CharacterBody3D, target: Vector3) -> bool:
    var reached := false
    var ticks := ceili(_flat_distance(body.global_position, target) * 35.0) + 160
    for tick in range(ticks):
        var direction := target - body.global_position
        direction.y = 0
        if direction.length() <= 0.12:
            reached = true
            break
        body.rotation.y = atan2(-direction.x, -direction.z)
        # The dummy display cannot capture the mouse; inject the wish vector
        # directly into the same movement function used after keyboard input.
        scene.call("walk_step", TICK, Vector2(0, -1), false)
    _walk_ticks(scene, 6)
    return reached


func _walk_ticks(scene: Node3D, count: int) -> void:
    for i in range(count):
        scene.call("walk_step", TICK, Vector2.ZERO, false)


func _key(key: Key, pressed: bool) -> void:
    var event := InputEventKey.new()
    event.physical_keycode = key
    event.pressed = pressed
    Input.parse_input_event(event)
    Input.flush_buffered_events()


func _underfoot(scene: Node3D, body: CharacterBody3D) -> Dictionary:
    var feet := body.global_position
    var probe := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.2,
        feet + Vector3.DOWN * 0.50, body.collision_mask, [body.get_rid()])
    return scene.get_world_3d().direct_space_state.intersect_ray(probe)


func _check_corridor_floor(scene: Node3D, body: CharacterBody3D, corridor: Node3D, label: String) -> void:
    var hit := _underfoot(scene, body)
    var collider := hit.get("collider") as Node
    expect(body.is_on_floor() and collider != null and corridor.is_ancestor_of(collider),
        "%s is not standing on the active corridor's collider (%s)" % [label, str(collider)])


func _finish(scene: Node3D) -> void:
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    if scene != null:
        scene.queue_free()
        await process_frame
    print("Manhattan transfers: walked %d/%d pairs; %d checks, %d failures." % [walks, directions, checks, failures])
    quit(0 if failures == 0 else 1)
