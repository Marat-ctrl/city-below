extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, label: String) -> bool:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1
    return ok

func run() -> void:
    var scene = (load("res://scenes/manhattan_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    for i in 300:
        if scene.network_built: break
        await process_frame
    if not expect(scene.network_built and scene.has_method("enter_street"),"Manhattan fleet and terrain loaded"):
        quit(1)
        return
    var rows: Array = scene.traffic.map_snapshot()
    var ids := {}
    for value: Dictionary in rows:
        ids[value["route"]] = true
        expect(is_finite(float(value["lat"])) and is_finite(float(value["lon"])),"train has map coordinates")
    expect(ids.size() == scene.lines.size(),"all configured services active")
    expect(scene.camera.far >= 1750.0,"longer rendered distance")
    expect(int(ProjectSettings.get_setting("application/run/max_fps")) == 30,"30 FPS remains")
    expect(scene.borough_map.opened and not scene.terrain.visible,"map overview does not place the player on detached terrain")
    var index: int = scene.by_id["110"]
    scene.select_station(index)
    expect(not scene.terrain.visible,"terrain does not cover underground station")
    if expect(scene.start_exit(scene.public_exits(index)[0]),"191 St exit path starts"):
        var marker: Vector3 = scene.exit_preview.physical_street_position()
        expect(not scene.enter_street(),"street is not reachable through the middle of passage")
        scene.body.global_position = marker+Vector3.UP*.1
        if expect(scene.enter_street(),"street entrance loads island ground"):
            var at: Vector3 = scene.body.global_position
            expect(scene.street_active and scene.terrain.visible,"terrain visible in outdoor walk")
            expect(is_finite(scene.terrain.ground_at(at.x,at.z)),"player standing on land")
            for tick in 50:
                scene.walk_step(1.0/60.0,Vector2(0,-1),false)
            expect(scene.body.global_position.distance_to(at) > .25,"WASD moves on sampled terrain")
            scene._exit_key()
            expect(not scene.street_active and not scene.terrain.visible and scene.current_index == index,
                "return from outdoors preserves active station")
    rows = scene.traffic.map_snapshot()
    scene.traffic.advance(12.0)
    var later: Array = scene.traffic.map_snapshot()
    var moved := 0
    var before_points := {}
    for row: Dictionary in rows:
        before_points[row["id"]] = Vector2(row["lat"],row["lon"])
    for row: Dictionary in later:
        var old := Vector2(before_points.get(row["id"],Vector2.INF))
        if old.is_finite() and old.distance_to(Vector2(row["lat"],row["lon"])) > .00002:
            moved += 1
    expect(moved >= ids.size()/2,"simulated traffic actually moves")
    expect(scene.borough_map.has_method("set_train_positions"),"map receives train positions")
    print("Manhattan fleet and streets: %d services, %d changed markers, %d checks, %d failures." %
        [ids.size(),moved,checks,failures])
    quit(failures)
