extends SceneTree

var failed := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, name: String) -> void:
    if not ok:
        printerr(name)
        failed += 1

func run() -> void:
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
    var first: Vector3 = city.fly_camera.global_position
    city.fly_step(.2,Vector3(0,1,0),false)
    expect(city.fly_camera.global_position.y > first.y+1.0, "Free camera did not ascend")
    expect(city.body.global_position.is_equal_approx(home), "Free camera moved player")
    city._unhandled_input(event)
    expect(city.camera.current and city.body.global_position.is_equal_approx(home), "Returning from flight moved player")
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
