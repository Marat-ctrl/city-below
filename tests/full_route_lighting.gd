extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
    _test.call_deferred()

func _test() -> void:
    var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
    var world := scene.instantiate() as Node3D
    root.add_child(world)
    var route := world.get_node("FullLine1") as Node3D
    var observer := world.get_node("Observer") as CharacterBody3D
    var sun := world.get_node("Sun") as DirectionalLight3D
    var legacy := world.get_node("Daylight").find_children("*", "OmniLight3D", true, false).size()
    var deadline := Time.get_ticks_msec() + 45000
    while not bool(route.get("built")) and Time.get_ticks_msec() < deadline:
        await process_frame
    if not _expect(bool(route.get("built")), "The F5 route did not finish loading"):
        await _finish(world)
        return
    var stops: Array = route.get("stops")
    var frames: Array = route.get("frames")
    var underground := 0
    var open_air := 0
    for i in range(2, 38):
        route.call("go_to", i)
        for frame in 3:
            await process_frame
        var station: Node3D = frames[i]
        var lit := _visible_lights(route)
        var tag: String = stops[i].id
        var is_tunnel := bool(station.has_method("walk_spawn"))
        var keys := 0
        var fills := 0
        for lamp in lit:
            var at := station.to_local(lamp.global_position)
            _expect(absf(at.z) < 45.0 and at.y > 3.4 and at.y < 4.55,
                "%s has a light detached from its fixture row: %s" % [tag, at])
            if lamp.shadow_enabled:
                _expect(lamp is SpotLight3D, "%s casts local shadows from an omni lamp" % tag)
                keys += 1
            if lamp is OmniLight3D:
                fills += 1
        _expect(fills >= 3 and fills <= 10, "%s has %d local fills (expected 3–10)" % [tag, fills])
        _expect(keys == (1 if is_tunnel else 0), "%s shadow light budget: %d" % [tag, keys])
        _expect(sun.visible != is_tunnel, "%s has incorrect outdoor daylight" % tag)
        if is_tunnel:
            underground += 1
        else:
            open_air += 1
    _expect(underground == 28 and open_air == 8, "Unexpected number of covered and open-air stops")

    route.call("go_to", 2)
    for frame in 3:
        await process_frame
    var tunnel_station: Node3D = frames[2]
    observer.global_position = tunnel_station.to_global(Vector3(4.96, 1.15, 58.4))
    for frame in 3:
        await process_frame
    var lit_near_end := 0
    for lamp in _visible_lights(route):
        if absf(tunnel_station.to_local(lamp.global_position).z - 58.4) < 12:
            lit_near_end += 1
    _expect(lit_near_end >= 3, "The lights stay at the spawn point instead of lighting the platform end")
    for index in [0, 1]:
        route.call("go_to", index)
        for frame in 3:
            await process_frame
        _expect(_visible_lights(route).is_empty(), "A preview light stayed active at an original station")
        _expect(world.get_node("Daylight").find_children("*", "OmniLight3D", true, false).size() == legacy,
            "The original South Ferry/Rector station light nodes changed")
    _expect(int(ProjectSettings.get_setting("application/run/max_fps")) == 30, "The F5 FPS cap changed")
    await _finish(world)

func _visible_lights(route: Node3D) -> Array[Light3D]:
    var lamps: Array[Light3D] = []
    for lamp: Light3D in route.find_children("*", "Light3D", true, false):
        if lamp.is_visible_in_tree():
            lamps.append(lamp)
    return lamps

func _expect(condition: bool, message: String) -> bool:
    checks += 1
    if not condition:
        failures += 1
        push_error(message)
    return condition

func _finish(world: Node3D) -> void:
    print("F5 station lighting: %d checks, %d failures." % [checks, failures])
    world.queue_free()
    await process_frame
    quit(1 if failures else 0)
