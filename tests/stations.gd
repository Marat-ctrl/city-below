extends SceneTree
## godot --headless --path . --script res://tests/stations.gd
var failures := 0
var measurements := 0

func _initialize() -> void:
    call_deferred("_test")

func check(value: float, expected: float, label: String, tolerance := 0.0002) -> void:
    measurements += 1
    if not is_finite(value) or absf(value - expected) > tolerance:
        failures += 1
        push_error("%s measured %.6f m, expected %.6f m" % [label, value, expected])

func hit(node: Node3D, source: Vector3, target: Vector3) -> Vector3:
    var space := node.get_world_3d().direct_space_state
    var ray := PhysicsRayQueryParameters3D.create(node.to_global(source), node.to_global(target), 1)
    var result := space.intersect_ray(ray)
    if result.is_empty():
        return Vector3.INF
    return node.to_local(result.position)

func verify_track(station: Node3D, track_x: float, edge_x: float, level: float, s: float) -> void:
    # Sample the actual triangles at the middle of a one-metre chord through each bend.
    var pivot := 44.0 if s > 0 else -32.0
    var radius := 224.0 if s > 0 else 455.0
    var a := (s - pivot) / radius if station.name == &"SouthFerry" and absf(s) > 44 else 0.0
    var origin := Vector3(radius * (1 - cos(a)), 0, -(pivot + radius * sin(a))) if a != 0 else Vector3(0, 0, -s)
    var right := Vector3(cos(a), 0, sin(a))
    var axis := origin + right * track_x
    var name_tag := "%s, x=%.4f, s=%.2f" % [station.name, track_x, s]
    var center := axis + Vector3.DOWN * 0.016
    var left := hit(station, center, center - right)
    var other := hit(station, center, center + right)
    check(other.distance_to(left), 1.435, name_tag + " gauge")
    for d in [-1, 1]:
        var rail: Vector3 = axis + right * d * 0.752425
        check(hit(station, rail + Vector3.UP * 0.2, rail + Vector3.DOWN * 0.1).y, 0, name_tag + " rail top")
    var shoulder := origin + right * edge_x
    var inward := right * signf(edge_x - track_x)
    var sample_point := shoulder + inward * 0.31
    check(hit(station, sample_point + Vector3.UP * 1.25, sample_point).y, level, name_tag + " platform height")
    # Use the midpoint between measured faces. The arc and the mesh chord differ
    # by the sagitta (up to 0.56 mm here), which is shared by rail and platform.
    var start := (left + other) * 0.5
    start.y = level - 0.08
    check(start.distance_to(hit(station, start, start + inward * 1.6)), absf(edge_x-track_x), name_tag + " platform edge")

func _test() -> void:
    var world: Node3D = load("res://scenes/line_1_stations.tscn").instantiate()
    root.add_child(world)
    var south: Node3D = world.get_node("SouthFerry")
    var rector: Node3D = world.get_node("RectorSt")
    var observer: CharacterBody3D = world.get_node("Observer")
    for f in range(5): await physics_frame
    check(south.global_position.length(), 0, "South Ferry origin")
    check(rector.global_position.x, -10.056215, "Rector longitude")
    check(rector.global_position.z, -604.657489, "Rector latitude")
    check(south.global_position.distance_to(rector.global_position), 604.741107, "stop spacing")
    check(south.rotation_degrees.y, 48.25, "South Ferry yaw")
    check(rector.rotation_degrees.y, -17.506, "Rector yaw")
    for side in [-1,1]:
        for s in [-82.5, -53.5, 0.0, 54.5, 86.5]:
            verify_track(south, side*5.2133, side*3.81, 1.0922, s)
        for s in [-72.5, 0.0, 71.5]:
            verify_track(rector, side*1.905, side*3.3337, 1.076325, s)
    check(world.find_children("NYCBuildingShells", "MeshInstance3D", true, false).size(), 0, "no exterior buildings")
    check(south.get_node("Model").find_children("GEO-Street entrance*", "MeshInstance3D", true, false).size(), 4, "South Ferry entrances")
    check(rector.get_node("Model").find_children("GEO-Street entrance*", "MeshInstance3D", true, false).size(), 6, "Rector Street entrances")
    check(root.scaling_3d_scale, 0.8, "Mac render scale")
    check(int(root.msaa_3d), Viewport.MSAA_DISABLED, "no extra MSAA")
    check(Engine.max_fps, 30, "FPS cap")
    for i in range(1,8):
        observer.jump_to(i)
        for f in range(6): await physics_frame
        if i <= 4:
            check(float(observer.is_on_floor()), 1, "spawn %d" % i)
            check(observer.position.y, 1.0922 if i%2 else 1.076325, "floor %d" % i, 0.005)
        elif i <= 6:
            check(float(observer.flying), 0, "street walking %d" % i)
            for frame in range(45): await physics_frame
            check(float(observer.is_on_floor()), 1, "street floor %d" % i)
            check(observer.position.y, 15.2182 if i == 5 else 8.44, "street grade %d" % i, 0.03)
        else:
            check(float(observer.flying), 1, "aerial %d" % i)
    observer.jump_to(1)
    var safe_position := observer.global_position
    var inspect_key := InputEventKey.new()
    inspect_key.physical_keycode = KEY_F
    inspect_key.pressed = true
    observer._unhandled_input(inspect_key)
    check(float(observer.flying), 0, "plain F does not start noclip")
    inspect_key.shift_pressed = true
    observer._unhandled_input(inspect_key)
    check(float(observer.flying), 1, "Shift+F starts inspection")
    observer.global_position += Vector3(15, 8, 15)
    observer._unhandled_input(inspect_key)
    check(float(observer.flying), 0, "Shift+F returns to walk mode")
    check(observer.global_position.distance_to(safe_position), 0, "return to safe starting point")
    print("Station checks: %d measurements, %d failures." % [measurements, failures])
    await finish(world)

func finish(scene: Node) -> void:
    # Let the sound server retire the active Ogg playbacks before shutdown.
    scene.queue_free()
    for i in 6: await process_frame
    quit(1 if failures else 0)
