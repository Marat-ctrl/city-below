extends SceneTree

const BOROUGH := "res://scenes/manhattan_preview.tscn"
const LINE_ONE := "res://scenes/line_1_stations.tscn"

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    root.size = Vector2i(1200,800)
    var failures := 0
    change_scene_to_file(BOROUGH)
    await scene_changed
    var scene := current_scene
    if not scene.get("network_built"):
        await scene.network_ready
    await process_frame
    _press(KEY_ESCAPE)
    await process_frame
    _press(KEY_F2)
    await process_frame
    var return_button: Button
    for child in scene.selector.find_children("*","Button",true,false):
        if not child is OptionButton and child.text.begins_with("К линии 1"):
            return_button = child
            break
    if return_button == null or not return_button.is_visible_in_tree():
        print("FAIL no visible Line 1 return button in F2")
        quit(1)
        return
    if DisplayServer.get_name() == "headless":
        return_button.pressed.emit()
    else:
        for is_down: bool in [true,false]:
            var click := InputEventMouseButton.new()
            click.position=return_button.get_global_rect().get_center()
            click.global_position=click.position
            click.button_index=MOUSE_BUTTON_LEFT
            click.pressed=is_down
            root.push_input(click,true)
    var until := Time.get_ticks_msec()+16000
    while (current_scene == null or current_scene.scene_file_path != LINE_ONE) and Time.get_ticks_msec() < until:
        await process_frame
    if current_scene == null or current_scene.scene_file_path != LINE_ONE:
        failures += 1
        print("FAIL F2 button did not return to Line 1")
    else:
        var extension = current_scene.get_node("FullLine1")
        if not extension.built:
            await extension.route_ready
        await process_frame
        if extension.borough_map.opened or has_meta("city_below_jump"):
            failures+=1
            print("FAIL Line 1 returned with a stale overlay or queued entrance")
        _press(KEY_M)
        if not extension.borough_map.opened:
            failures+=1
            print("FAIL M no longer opens the map after F2 return")
        _press(KEY_ESCAPE)
        if extension.borough_map.opened:
            failures+=1
            print("FAIL Escape no longer closes the map after F2 return")
    print("Line 1 return button and fresh M/Escape: %d failures." % failures)
    if current_scene != null:
        current_scene.queue_free()
    await process_frame
    await process_frame
    quit(failures)

func _press(key: Key) -> void:
    for is_down: bool in [true,false]:
        var input := InputEventKey.new()
        input.keycode=key
        input.physical_keycode=key
        input.pressed=is_down
        Input.parse_input_event(input)
        Input.flush_buffered_events()
