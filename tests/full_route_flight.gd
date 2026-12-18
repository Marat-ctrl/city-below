extends SceneTree

var failures := 0
var checks := 0

func _initialize() -> void:
    _test.call_deferred()

func _test() -> void:
    var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
    var world := scene.instantiate() as Node3D
    root.add_child(world)
    var route := world.get_node("FullLine1") as Node3D
    var observer := world.get_node("Observer") as CharacterBody3D
    var camera := observer.get_node("Camera") as Camera3D
    var fallback := world.get_node("Ground/Surface") as MeshInstance3D
    var collider := world.get_node("Ground/Collider") as CollisionShape3D
    var deadline := Time.get_ticks_msec() + 45000
    while not bool(route.get("built")) and Time.get_ticks_msec() < deadline:
        await process_frame
    _expect(bool(route.get("built")), "The F5 route did not finish loading")
    for index in [0, 1, 21, 31]:
        route.call("go_to", index)
        for i in 8:
            await physics_frame
        var return_pose := observer.global_transform
        var return_angle := camera.rotation.x
        camera.fov = 49
        var before: Vector2 = route.call("position_on_map")
        _shift_f(observer)
        for i in 5:
            await process_frame
        var terrain := route.get_node_or_null("FlightTerrain") as Node3D
        var roads := terrain.get_node_or_null("StreetCenterlines") as Node3D if terrain else null
        _expect(terrain != null and terrain.is_visible_in_tree(), "Fly mode did not reveal the Manhattan DEM")
        _expect(roads != null and roads.is_visible_in_tree() and roads.get_child_count() > 0,
            "No visible street meshes near the fly camera")
        _expect(not fallback.visible, "The old rectangular ground still obscures the city")
        _expect(not collider.disabled, "Entering fly mode removed playable station ground collision")
        _expect(camera.global_position.y > return_pose.origin.y + 21.0 and camera.far >= 2000.0,
            "The aerial view did not rise to show nearby streets")
        _expect((world.get_node("Sun") as DirectionalLight3D).visible, "Fly mode retained underground lighting")
        var after: Vector2 = route.call("position_on_map")
        _expect(before.distance_to(after) < .00055, "Flight started over a different stop")
        observer.global_position += Vector3(130, 23, -210)
        _shift_f(observer)
        _expect(observer.global_transform.is_equal_approx(return_pose), "Fly mode did not return to exact earlier pose")
        _expect(is_equal_approx(camera.rotation.x, return_angle) and is_equal_approx(camera.fov, 49.0),
            "Fly mode forgot previous camera settings")
        _expect(fallback.visible and (terrain == null or not terrain.visible) and not bool(observer.get("flying")),
            "City or fly mode remained active on return to walking")
    route.call("go_to", 0)
    _shift_f(observer)
    observer.call("jump_to", 8)
    var dormant_terrain := route.get_node_or_null("FlightTerrain") as Node3D
    _expect(bool(observer.get("flying")) and (dormant_terrain == null or not dormant_terrain.visible) and fallback.visible,
        "Diagnostic tunnel view in key 8 triggered exterior flight or left the old floor hidden")
    observer.call("jump_to", 1)
    _shift_f(observer)
    var train_key := InputEventKey.new()
    train_key.physical_keycode = KEY_T
    train_key.pressed = true
    observer.call("_unhandled_input", train_key)
    _expect(bool(world.get_node("R62A").get("active")) and not dormant_terrain.visible and fallback.visible,
        "Entering the driver's cab from flight left the aerial terrain rendered")
    observer.call("jump_to", 1)
    await physics_frame
    _expect(int(ProjectSettings.get_setting("application/run/max_fps")) == 30, "The FPS cap changed")
    print("F5 flight: %d checks, %d failures." % [checks, failures])
    world.queue_free()
    await process_frame
    quit(1 if failures else 0)

func _shift_f(observer: Node) -> void:
    var key := InputEventKey.new()
    key.physical_keycode = KEY_F
    key.shift_pressed = true
    key.pressed = true
    observer.call("_unhandled_input", key)

func _expect(condition: bool, message: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        push_error(message)
