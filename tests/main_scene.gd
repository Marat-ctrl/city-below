extends SceneTree

const CITY := "res://scenes/city_preview.tscn"
const DEMO := "res://scenes/line_1_stations.tscn"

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
    if not city.get("network_built") or city.get("stops").size() != 496:
        push_error("Main city did not load 496 stations")
        quit(1)
        return
    var event := InputEventKey.new()
    event.pressed = true
    event.keycode = KEY_F1
    event.physical_keycode = KEY_F1
    Input.parse_input_event(event)
    Input.flush_buffered_events()
    deadline = Time.get_ticks_msec() + 45000
    while Time.get_ticks_msec() < deadline:
        await process_frame
        if current_scene != null and current_scene.scene_file_path == DEMO:
            var route = current_scene.get_node("FullLine1")
            if not route.built: await route.route_ready
            print("F5 city and F1 Line 1 demo both work")
            current_scene.queue_free()
            await process_frame
            await process_frame
            quit(0)
            return
    push_error("F1 did not open the Line 1 demo from the main city scene")
    quit(1)
