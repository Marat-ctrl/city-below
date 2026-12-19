extends SceneTree

const CITY := "res://scenes/city_preview.tscn"

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    var main := String(ProjectSettings.get_setting("application/run/main_scene"))
    if main != CITY or change_scene_to_file(main) != OK:
        push_error("F5 does not open the city")
        quit(1)
        return
    await scene_changed
    var city := current_scene
    var deadline := Time.get_ticks_msec() + 45000
    while not city.get("network_built") and Time.get_ticks_msec() < deadline:
        await process_frame
    if not city.get("network_built") or city.get("stops").size() != 499:
        push_error("Main city did not load 499 decks for 496 public stations")
        quit(1)
        return
    var event := InputEventKey.new()
    event.pressed = true
    event.keycode = KEY_F1
    event.physical_keycode = KEY_F1
    Input.parse_input_event(event)
    Input.flush_buffered_events()
    for frame in 8: await process_frame
    if current_scene != city or not city.get("street_active") or not is_instance_valid(city.get("street_entrance")):
        push_error("The city must start outside a walkable entrance; F1 must not switch the player")
        quit(1)
        return
    print("F5 starts outside; F1 does not relocate the player")
    city.queue_free()
    await process_frame
    await process_frame
    quit(0)
