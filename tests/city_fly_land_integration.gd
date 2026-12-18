extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL ", label)

func press(key: Key) -> void:
    for is_pressed: bool in [true, false]:
        var event := InputEventKey.new()
        event.physical_keycode = key
        event.keycode = key
        event.pressed = is_pressed
        root.push_input(event, true)

func flat_gap(a: Vector3, b: Vector3) -> float:
    return Vector2(a.x - b.x, a.z - b.z).length()

func street_target(city: Node3D, origin: Vector3) -> Vector3:
    for radius: float in [7.0, 9.0, 13.0]:
        for heading: Vector3 in [Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT, Vector3.BACK]:
            var target := origin + heading * radius
            var y: float = city.terrain.ground_at(target.x, target.z)
            if is_finite(y) and absf(y - origin.y) < .7 and not city.terrain.street_open_at(target):
                return Vector3(target.x, y, target.z)
    return Vector3.INF

func settle_key() -> void:
    for i in 3: await physics_frame

func land_remote_station(scene: Node3D) -> void:
    var remote: int = scene.by_id["R15"]
    var body_before: Transform3D = scene.body.global_transform
    press(KEY_G)
    expect(scene.fly_camera.current, "can enter flight again from the underground platform")
    var frame: Transform3D = scene.placements[remote]
    scene.fly_camera.global_position = frame * Vector3(4.8, 2.85, 0)
    for i in 90:
        await process_frame
        if scene._fly_models.has(remote): break
    expect(scene._fly_models.has(remote), "remote 49 St station streams around the free camera")
    expect(scene.body.global_transform == body_before, "visual station streaming never moves physical actor")
    if not scene._fly_models.has(remote): return
    var ghost: Node3D = scene._fly_models[remote]
    var target := ghost.to_global(ghost.walk_spawn(1))
    scene.fly_camera.global_position = target + Vector3.UP*1.72
    press(KEY_G)
    await settle_key()
    expect(scene.camera.current and scene.current_index == remote and scene.station_nodes.has(remote)
        and flat_gap(scene.body.global_position,target) < .09, "G streams in and lands at remote platform")
    expect(scene._fly_models.is_empty(), "flight-only colliders are removed after actor swaps to actual station")
    for i in 10: await physics_frame
    expect(scene.body.is_on_floor(), "remote physical platform still supports actor after flight geometry is removed")

func run() -> void:
    var scene = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene._spawn_on_city_street()
    await settle_key()
    var home: Transform3D = scene.body.global_transform
    var street := street_target(scene, home.origin)
    expect(scene.street_active and street.is_finite(), "test starts on valid Rector street geometry")
    press(KEY_G)
    expect(scene.fly_camera.current, "actual viewport G enables flight")
    expect(scene.terrain.is_visible_in_tree() and scene.street_paving.is_visible_in_tree()
        and scene.members.is_visible_in_tree() and scene.track_mesh.is_visible_in_tree(),
        "surface and station/rail layers remain visible together in flight")
    if street.is_finite() and scene.fly_camera.current:
        scene.fly_camera.global_position = street + Vector3.UP * 1.8
        scene.fly_camera.rotation = Vector3(-.14, -.86, 0)
        expect(scene.body.global_transform == home, "flying to a different position does not move body")
        press(KEY_M)
        var during_map: Transform3D = scene.body.global_transform
        press(KEY_G)
        expect(scene.borough_map.opened and scene.fly_camera.current
            and scene.body.global_transform == during_map, "map blocks flight-landing shortcut")
        press(KEY_ESCAPE)
        press(KEY_G)
        await settle_key()
        expect(not scene.fly_camera.current and scene.camera.current,
            "second G lands on valid street and switches to actor camera")
        expect(scene.street_active and scene.body.collision_mask == 0
            and flat_gap(scene.body.global_position,street) < .09
            and absf(scene.body.global_position.y-street.y) < .11,
            "street landing uses camera XZ and real grade, not the old player position")
        expect(absf(angle_difference(scene.body.global_rotation.y,-.86)) < .07,
            "street landing preserves camera yaw")

    if scene.fly_camera.current: press(KEY_G)
    var before_invalid: Transform3D = scene.body.global_transform
    press(KEY_G)
    var missing_at := Vector3(50000, 20, -50000)
    expect(not is_finite(scene.terrain.ground_at(missing_at.x, missing_at.z)), "void fixture has no terrain")
    scene.fly_camera.global_position = missing_at
    press(KEY_G)
    await settle_key()
    expect(scene.fly_camera.current and scene.body.global_transform == before_invalid,
        "G over unmodeled void does not drop the observer or exit flight")
    if street.is_finite():
        if not scene.fly_camera.current: press(KEY_G)
        scene.fly_camera.global_position = street - Vector3.UP * 47.0
        press(KEY_G)
        await settle_key()
        expect(scene.fly_camera.current and scene.body.global_transform == before_invalid,
            "camera underneath finite street cannot snap up through terrain")

    scene.select_station(int(scene.by_id["R26"]))
    scene.train_draw.clear()
    await settle_key()
    var model: Node3D = scene.station_nodes[scene.current_index]
    var platform := model.to_global(model.walk_spawn(1) + Vector3(0,0,6.0))
    var ray := PhysicsRayQueryParameters3D.create(platform + Vector3.UP * .4, platform - Vector3.UP * .45, 1, [scene.body.get_rid()])
    var floor: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(ray)
    expect(not floor.is_empty(), "underground fixture has authored station-floor collision")
    if not floor.is_empty():
        platform = floor.position
        var home_station: Vector3 = scene.body.global_position
        press(KEY_G)
        expect(scene.fly_camera.current and scene.terrain.is_visible_in_tree()
            and scene.members.is_visible_in_tree() and scene.track_mesh.is_visible_in_tree(),
            "flight entered underground also exposes street and underground layers")
        scene.fly_camera.global_position = platform + Vector3.UP * 1.8
        scene.fly_camera.rotation = Vector3(-.10, .45, 0)
        expect(home_station.is_equal_approx(scene.body.global_position), "actor remains at original platform until G")
        press(KEY_G)
        await settle_key()
        expect(scene.camera.current and not scene.street_active and scene.body.collision_mask == 1
            and flat_gap(scene.body.global_position, platform) < .09
            and absf(scene.body.global_position.y - platform.y) < .12,
            "underground landing remains on the camera's physical platform, not the street above")
        for i in 12:
            await physics_frame
            scene.walk_step(1.0/60,Vector2.ZERO,false)
        expect(scene.body.is_on_floor(), "landed player is grounded on the next physics ticks")
    await land_remote_station(scene)
    var link: Node3D = scene._authored_link
    expect(is_instance_valid(link),"original South Ferry–Rector passage is available from flight")
    if is_instance_valid(link):
        var layout = link.layout
        var i: int = floori(layout.center.size()*.32)
        var in_tunnel: Vector3 = layout.center[i]+layout.normals[i]*layout.offset[i]+Vector3.UP*1.19
        press(KEY_G)
        scene.fly_camera.global_position = in_tunnel
        press(KEY_G)
        await settle_key()
        expect(scene.camera.current and not scene.street_active
            and flat_gap(scene.body.global_position,in_tunnel)<.09,
            "G lands at the original tunnel floor without snapping to a station")
    print("G flight and landing: %d checks, %d failures." % [checks,failures])
    quit(failures)
