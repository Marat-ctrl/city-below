extends SceneTree

var failed := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, name: String) -> void:
    if not ok:
        printerr(name)
        failed += 1

func run() -> void:
    Engine.max_fps = 0
    var city = load("res://scenes/city_preview.tscn").instantiate()
    root.add_child(city)
    await city.network_ready
    await physics_frame
    expect(city.has_method("toggle_free_camera"), "No detached flight control")
    expect(city.has_method("walk_speed"), "No shared sprint speed")
    var sound = city.get_node("CitySound")
    expect(sound.has_method("foot_travel"), "No distance-driven city footsteps")
    if failed:
        quit(1)
        return
    var home: Vector3 = city.body.global_position
    var event := InputEventKey.new()
    event.physical_keycode = KEY_G
    event.pressed = true
    city._unhandled_input(event)
    expect(city.fly_camera.current, "G does not enter flight")
    await process_frame
    expect(city.terrain.visible and city.street_paving.visible and city.track_mesh.visible and city.members.visible,
        "Street and rail geometry must be present at the same time in flight")
    var first: Vector3 = city.fly_camera.global_position
    city.fly_step(.2,Vector3(0,1,0),false)
    city.fly_step(.6,Vector3(1,0,0),false)
    expect(city.fly_camera.global_position.y > first.y+1.0, "Free camera did not ascend")
    expect(city.body.global_position.is_equal_approx(home), "Free camera moved player before landing")
    var street_eye: Vector3 = city.fly_camera.global_position
    city._unhandled_input(event)
    for frame in 4: await physics_frame
    expect(city.camera.current and city.street_active, "G did not land on the street")
    expect(Vector2(city.body.global_position.x,city.body.global_position.z).distance_to(Vector2(street_eye.x,street_eye.z))<.01,
        "Street landing lost the camera horizontal position")

    city._unhandled_input(event)
    var station: int = city.by_id["139"]
    var deck: Transform3D = city.placements[station]
    var platform: Vector3 = deck*Vector3(5.25,2.72,9.0)
    city.fly_camera.global_position = platform
    for frame in 10: await physics_frame
    expect(city.terrain.visible and city.track_mesh.visible, "Diving into metro hid a world layer")
    city._unhandled_input(event)
    for frame in 6: await physics_frame
    expect(city.camera.current and not city.street_active and city.current_index == station,
        "G did not land inside Rector St")
    expect(Vector2(city.body.global_position.x,city.body.global_position.z).distance_to(Vector2(platform.x,platform.z))<.01,
        "Metro landing lost the camera horizontal position")
    var metro_home: Vector3 = city.body.global_position
    city._unhandled_input(event)
    city.fly_camera.global_position.y -= 70.0
    city._unhandled_input(event)
    for frame in 4: await physics_frame
    expect(city.fly_camera.current and city.body.global_position.is_equal_approx(metro_home),
        "Landing in the void must keep the flight, not move the player")
    expect(city.walk_speed(3.05,true)>city.walk_speed(3.05,false), "Shift speed does not increase")
    var at := Vector3.ZERO
    for i in 18:
        sound.foot_travel(at,at+Vector3(.05,0,0),true,false)
        at.x += .05
    expect(sound._step_index >= 1, "Grounded walking produces no footfalls")
    var count: int = sound._step_index
    for i in 25:
        sound.foot_travel(Vector3.ZERO,Vector3(.1,0,0),false,false)
    expect(sound._step_index == count, "Airborne travel produced a footstep")
    print("Walk and flight failures: ",failed)
    quit(int(failed>0))
